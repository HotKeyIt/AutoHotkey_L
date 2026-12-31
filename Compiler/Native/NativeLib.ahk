; The functions of Native.ahk, also used by the program Compile.  Nothing here shows a window or ends the script; errors
; are thrown (e.User is true if the input is wrong, not this code).
#Requires AutoHotkey v2.0

; The folder with native_crt.cpp and native_rt.h.
NativeDir(set?) {
	static dir := A_ScriptDir
	if IsSet(set)
		dir := set
	return dir
}
; An error in the input, as opposed to one in this script.
Fail(message) {
	e := Error(message, -1), e.User := true
	throw e
}
Print(text, toStdErr := false) {
	b := Buffer(StrPut(text, "UTF-8")), StrPut(text, b, "UTF-8")
	Write(b, b.Size - 1, toStdErr)
}
Write(buf, size, toStdErr := false) {
	h := DllCall("GetStdHandle", "int", toStdErr ? -12 : -11, "ptr")
	if size && h && h != -1
		DllCall("WriteFile", "ptr", h, "ptr", buf, "uint", size, "uint*", 0, "ptr", 0)
}
FullPath(path) {
	size := DllCall("GetFullPathNameW", "str", path, "uint", 0, "ptr", 0, "ptr", 0, "uint")
	b := Buffer(size * 2 + 2, 0)
	DllCall("GetFullPathNameW", "str", path, "uint", size, "ptr", b, "ptr", 0, "uint")
	return StrGet(b)
}
; A folder of its own for every run, deleted at exit.
WorkDir() {
	if !Cleanup.HasOwnProp("dir") {
		loop {
			d := A_Temp "\ahk-native-" ProcessExist() "-" A_TickCount "-" Random(0, 0x7fffffff)
			if DllCall("CreateDirectoryW", "str", d, "ptr", 0)
				break
			if A_LastError != 183 || A_Index > 100 ; ERROR_ALREADY_EXISTS
				Fail("Can't create the folder " d)
		}
		Cleanup.dir := d
	}
	return Cleanup.dir
}
Cleanup(*) {
	if !Cleanup.HasOwnProp("dir")
		return
	loop 10 { ; A virus scanner may be reading a file.
		try {
			DirDelete(Cleanup.dir, true)
			break
		}
		Sleep(50)
	}
	Cleanup.DeleteProp("dir")
}

;--------------------------------------------------------------------------------------------------- Processes

Quote(s) => '"' RegExReplace(s, '(\\+)$', "$1$1") '"'

; Starts a program without a window; its output goes to a file.
class Process_ {
	__New(cmd, log) {
		static job := 0
		if !job { ; Ends the programs if this one is killed.
			job := DllCall("CreateJobObjectW", "ptr", 0, "ptr", 0, "ptr")
			info := Buffer(A_PtrSize = 8 ? 144 : 112, 0), NumPut("uint", 0x2000, info, 16) ; KILL_ON_JOB_CLOSE
			DllCall("SetInformationJobObject", "ptr", job, "int", 9, "ptr", info, "uint", info.Size)
		}
		sa := Buffer(A_PtrSize * 3, 0), NumPut("uint", sa.Size, sa), NumPut("int", 1, sa, A_PtrSize * 2)
		out := DllCall("CreateFileW", "str", log, "uint", 0x40000000, "uint", 7, "ptr", sa, "uint", 2, "uint", 0x80, "ptr", 0, "ptr")
		if out = -1
			Fail("Can't write " log)
		nul := DllCall("CreateFileW", "str", "NUL", "uint", 0x80000000, "uint", 7, "ptr", sa, "uint", 3, "uint", 0, "ptr", 0, "ptr")
		si := Buffer(A_PtrSize = 8 ? 104 : 68, 0), pi := Buffer(A_PtrSize * 2 + 8, 0)
		NumPut("uint", si.Size, si)
		NumPut("uint", 0x101, si, A_PtrSize = 8 ? 60 : 44) ; STARTF_USESTDHANDLES | STARTF_USESHOWWINDOW (SW_HIDE)
		NumPut("ptr", nul, "ptr", out, "ptr", out, si, A_PtrSize = 8 ? 80 : 56)
		line := Buffer(StrPut(cmd)), StrPut(cmd, line)
		ok := DllCall("CreateProcessW", "ptr", 0, "ptr", line, "ptr", 0, "ptr", 0, "int", 1
			, "uint", 0x08000004, "ptr", 0, "ptr", 0, "ptr", si, "ptr", pi) ; CREATE_NO_WINDOW | CREATE_SUSPENDED
		err := A_LastError
		DllCall("CloseHandle", "ptr", out), DllCall("CloseHandle", "ptr", nul)
		if !ok
			Fail("Can't start " cmd "`n" Trim(OSError(err).Message))
		this.handle := NumGet(pi, "ptr"), thread := NumGet(pi, A_PtrSize, "ptr")
		DllCall("AssignProcessToJobObject", "ptr", job, "ptr", this.handle)
		DllCall("ResumeThread", "ptr", thread), DllCall("CloseHandle", "ptr", thread)
		this.log := log, this.cmd := cmd
	}
	; Returns the key of one of the processes in the Map which has ended.
	static WaitAny(processes) {
		handles := Buffer(processes.Count * A_PtrSize), keys := []
		for key, process in processes
			NumPut("ptr", process.handle, handles, keys.Length * A_PtrSize), keys.Push(key)
		try loop {
			n := DllCall("WaitForMultipleObjects", "uint", keys.Length, "ptr", handles, "int", 0, "uint", 15, "uint")
			if n < keys.Length
				return keys[n + 1]
			if Process_.OnWait
				Process_.OnWait.Call()
		} catch as e {
			for , process in processes
				process.Kill()
			throw e
		}
	}
	; Returns the exit code.  0 seconds: no time limit.
	Wait(seconds := 600) {
		if !Process_.OnWait
			ended := !DllCall("WaitForSingleObject", "ptr", this.handle, "uint", seconds ? seconds * 1000 : -1, "uint")
		else {
			end := A_TickCount + seconds * 1000
			try while !(ended := !DllCall("WaitForSingleObject", "ptr", this.handle, "uint", 15, "uint")) && (!seconds || A_TickCount < end)
				Process_.OnWait.Call()
			catch as e {
				this.Kill()
				throw e
			}
		}
		if !ended {
			this.Kill()
			this.Show(true)
			Fail("No end after " seconds " seconds: " this.cmd)
		}
		DllCall("GetExitCodeProcess", "ptr", this.handle, "uint*", &code := 0)
		DllCall("CloseHandle", "ptr", this.handle)
		return code
	}
	Kill() {
		DllCall("TerminateProcess", "ptr", this.handle, "uint", 1)
		DllCall("WaitForSingleObject", "ptr", this.handle, "uint", 5000)
	}
	static OnWait := 0 ; Function called repeatedly while waiting, e.g. to keep a window responsive.  It may throw.
	Show(toStdErr) {
		b := FileRead(this.log, "RAW")
		Write(b, b.Size, toStdErr)
	}
}

;--------------------------------------------------------------------------------------------------- Compile

; Clang and its linker lld-link as a 64-bit dll (clang\ahkcc.cpp).  Compile.exe contains it compressed (resource CLANG) and unpacks it
; into its temporary folder, which is deleted at the end.  Helper processes load it.  Each of them compiles one file, because the dll
; can only do one thing at a time.
class Clang {
	; Returns "exe": this program contains it, a path: the dll built by clang\build-clang.ps1, or "": Compile.exe has to do it.
	static Find() {
		if A_IsCompiled && DllCall("FindResourceW", "ptr", 0, "str", "CLANG", "ptr", 10, "ptr")
			return "exe"
		return !A_IsCompiled && this.Exe() != "" && FileExist(dll := FullPath(NativeDir() "\..\..\tools\clang\ahkcc.dll")) ? dll : ""
	}
	; The program Compile, which contains the dll, or "".
	static CompileExe() {
		for path in [NativeDir() "\..\Compile.exe", NativeDir() "\..\..\Compile\Compile.exe"]
			if FileExist(path)
				return FullPath(path)
		return ""
	}
	static Exe() { ; The program for the helpers; the dll is a 64-bit one.
		if A_IsCompiled
			return Quote(A_ScriptFullPath)
		exe := A_PtrSize = 8 ? A_AhkPath : RegExReplace(A_AhkPath, "i)32(?=\.exe$)", "64", &renamed) ; AutoHotkey32.exe -> AutoHotkey64.exe
		return (A_PtrSize = 8 || renamed) && FileExist(exe) ? Quote(exe) " /ErrorStdOut " Quote(NativeDir() "\Native.ahk") : ""
	}
	static Load() { ; Finds or unpacks the dll, once.
		if this.HasOwnProp("name")
			return
		found := this.Find(), decompressor := 0
		if found = "exe" {
			r := DllCall("FindResourceW", "ptr", 0, "str", "CLANG", "ptr", 10, "ptr"), packed := DllCall("SizeofResource", "ptr", 0, "ptr", r, "uint")
			p := DllCall("LockResource", "ptr", DllCall("LoadResource", "ptr", 0, "ptr", r, "ptr"), "ptr")
			DllCall("LoadLibraryW", "str", "cabinet.dll", "ptr") ; Its functions exist since Windows 8.
			if !DllCall("cabinet\CreateDecompressor", "uint", 5, "ptr", 0, "ptr*", &decompressor) ; COMPRESS_ALGORITHM_LZMS
				Fail("The C++ compiler can't be unpacked (error " A_LastError ")")
			DllCall("cabinet\Decompress", "ptr", decompressor, "ptr", p, "uptr", packed, "ptr", 0, "uptr", 0, "uptr*", &size := 0)
		} else {
			this.name := found
			return
		}
		data := Buffer(size), name := WorkDir() "\ahkcc.dll"
		if !DllCall("cabinet\Decompress", "ptr", decompressor, "ptr", p, "uptr", packed, "ptr", data, "uptr", size, "uptr*", 0)
			Fail("The C++ compiler can't be unpacked (error " A_LastError ")")
		DllCall("cabinet\CloseDecompressor", "ptr", decompressor)
		try file := FileOpen(name, "w"), written := file.RawWrite(data), file.Close()
		catch as e
			Fail("The C++ compiler can't be written: " e.Message)
		if written != size
			Fail("There is not enough space for the C++ compiler in " WorkDir())
		this.name := name
	}
	; Starts a helper.  args: Array; the first item is "clang" or "lld-link".  Returns a Process_.
	static Start(args, log) {
		this.Load(), text := ""
		for arg in args
			text .= arg "`n"
		file := FileOpen(log ".args", "w", "UTF-8-RAW"), file.Write(text), file.Close()
		return Process_(this.Exe() " /cc " Quote(this.name) " " Quote(log ".args"), log)
	}
	; Runs in the helper; doesn't return.
	static Help(name, argsFile) {
		code := 1
		try {
			module := DllCall("LoadLibraryW", "str", name, "ptr"), error := A_LastError
			if !(module && run := DllCall("GetProcAddress", "ptr", module, "astr", "AhkCC", "ptr"))
				Fail("The C++ compiler can't be loaded (error " error ")")
			args := FileRead(argsFile, "RAW"), text := Buffer(args.Size + 1, 0), log := Buffer(0x40000, 0)
			DllCall("RtlMoveMemory", "ptr", text, "ptr", args, "uptr", args.Size)
			code := DllCall(run, "ptr", text, "ptr", log, "int", log.Size, "cdecl int")
			Write(log, StrPut(StrGet(log, "UTF-8"), "UTF-8") - 1, true)
		} catch as e
			Print("Error: " e.Message "`n", true)
		DllCall("TerminateProcess", "ptr", -1, "uint", code) ; Nothing has to be cleaned up.
	}
}
FindHeader() {
	for dir in [NativeDir(), NativeDir() "\..\..\source"]
		if FileExist(dir "\native_rt.h")
			return FullPath(dir)
	Fail("native_rt.h was not found in " NativeDir())
}

; The files which the generator has written: cpp itself and one for each script of another thread (NativeEmit in native_gen.cpp)
EmittedFiles(cpp) {
	list := [cpp]
	loop files cpp ".thread*.cpp"
		list.Push(A_LoopFileFullPath)
	return list
}

; source: a file or an Array of files (see EmittedFiles)
CompileModule(source, module, bits) {
	sources := source is Array ? source : [source]
	for file in sources
		if !FileExist(file)
			Fail("File not found: " file)
	dir := WorkDir(), include := FindHeader()
	if Clang.Find() = "" {
		if (exe := Clang.CompileExe()) = "" || A_IsCompiled
			Fail("The C++ compiler was not found. It is a part of Compile.exe, which has to be in the folder " FullPath(NativeDir() "\.."))
		line := Quote(exe) " /CompileModule " bits " " Quote(module) " " Quote(sources[1]) ; It finds the others itself (EmittedFiles).
		compile := Process_(line, dir "\compile.log")
		if compile.Wait() {
			compile.Show(true)
			Fail("The C++ compiler failed")
		}
		return
	}
	options := ["clang", "-c", "-O2"]
	options.Push(StrSplit(bits = 64 ? "-target x86_64-windows-gnu -march=x86-64"
		: "-target i686-windows-gnu -march=pentium4 -msse2 -mfpmath=sse -fno-asynchronous-unwind-tables", " ")*)
	options.Push(StrSplit("-std=c++20 -fms-extensions -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -fno-finite-loops"
		. " -ffp-contract=off -fno-fast-math -fno-math-errno -fno-exceptions -fno-rtti -fno-threadsafe-statics"
		. " -fno-stack-protector -nostdinc -fno-ident -fno-color-diagnostics -w", " ")*)
	; The code of a large script consists of several parts, which can be compiled at the same time.
	jobs := [[options*]], jobs[1].Push("-ffreestanding", "-fno-builtin", "-o", dir "\crt.obj", NativeDir() "\native_crt.cpp"), objects := [dir "\crt.obj"]
	for file in sources {
		unit := A_Index, parts := RegExMatch(FileOpen(file, "r", "UTF-8").Read(1000), "m)^#define PARTS (\d+)", &m) ? Integer(m[1]) : 1
		loop parts {
			obj := dir "\module" unit "_" A_Index ".obj", objects.Push(obj), jobs.Push(job := [options*])
			if unit > 1
				job.Push("-DUNIT=u" unit)
			if parts > 1
				job.Push("-DPART=" A_Index - 1)
			job.Push("-I", include, "-o", obj, file)
		}
	}
	running := Map(), failed := 0, cpus := Min(Max(EnvGet("NUMBER_OF_PROCESSORS") || 1, 2), 60)
	finish() { ; Waits until one of them has ended.
		i := Process_.WaitAny(running)
		if running.Delete(i).Wait()
			failed := failed || i
	}
	for i, job in jobs {
		if running.Count = cpus
			finish()
		running[i] := Clang.Start(job, dir "\clang" i ".log")
	}
	while running.Count ; Wait for all, otherwise their files can't be deleted.
		finish()
	if failed {
		log := FileRead(dir "\clang" failed ".log", "RAW"), Write(log, log.Size, true)
		Fail("The C++ compiler failed")
	}
	args := StrSplit("lld-link /nologo /dll /noentry /nodefaultlib /noimplib /lldmingw /exclude-all-symbols /dynamicbase /nxcompat /timestamp:0 /opt:noref,noicf", " ")
	args.Push("/machine:" (bits = 64 ? "x64" : "x86"), "/out:" dir "\module.dll", objects*)
	link := Clang.Start(args, dir "\link.log")
	if link.Wait() {
		link.Show(true)
		Fail("The linker failed")
	}
	CheckModule(PEFile(dir "\module.dll"))
	Replace(dir "\module.dll", module)
}

BuildNative(target, script, exe, keep) {
	for f in [target, script, exe]
		if !FileExist(f)
			Fail("File not found: " f)
	pe := PEFile(target), CheckTarget(pe)
	if keep != ""
		DirCreate(keep)
	dir := keep = "" ? WorkDir() : keep
	cpp := dir "\native.cpp", dll := dir "\native.dll"
	try FileDelete(cpp), FileDelete(cpp ".thread*.cpp")
	emit := Process_(Quote(exe) " /ErrorStdOut /NativeTarget " Quote(EnvGet("AHK2EXE_NATIVE_RESOURCES") || target) " /EmitNative " Quote(cpp) " " Quote(script), WorkDir() "\emit.log")
	code := emit.Wait(300)
	emit.Show(code != 0)
	if code || !FileExist(cpp)
		Fail("The script could not be translated to C++ (exit code " code ")")
	CompileModule(EmittedFiles(cpp), dll, pe.x64 ? 64 : 32)
	MergeModule(target, dll)
}

; Moves a file over another one, which a virus scanner may be reading at the moment.
Replace(from, to) {
	loop {
		if DllCall("MoveFileExW", "str", from, "str", to, "uint", 11) ; REPLACE_EXISTING | COPY_ALLOWED | WRITE_THROUGH
			return
		if A_Index = 30 {
			err := A_LastError
			try FileDelete(from)
			Fail("Can't write " to ": " Trim(OSError(err).Message))
		}
		Sleep(100)
	}
}

;--------------------------------------------------------------------------------------------------- PE files

Align(x, a) => (x + a - 1) & -a

class PEFile {
	__New(path) {
		this.path := path
		try b := FileRead(path, "RAW")
		catch
			Fail("Can't read " path)
		this.b := b
		pe := b.Size >= 64 && NumGet(b, "ushort") = 0x5A4D ? NumGet(b, 60, "uint") : b.Size
		if pe + 0x108 > b.Size || NumGet(b, pe, "uint") != 0x4550
			Fail("Not an exe or dll: " path)
		this.pe := pe, this.opt := opt := pe + 24
		this.machine := NumGet(b, pe + 4, "ushort"), magic := NumGet(b, opt, "ushort")
		if !(this.machine = 0x8664 && magic = 0x20B || this.machine = 0x14C && magic = 0x10B)
			Fail("Neither x64 nor x86: " path)
		this.x64 := magic = 0x20B
		this.flags := NumGet(b, pe + 22, "ushort"), this.dllFlags := NumGet(b, opt + 70, "ushort")
		this.image := this.x64 ? NumGet(b, opt + 24, "int64") : NumGet(b, opt + 28, "uint")
		this.sa := NumGet(b, opt + 32, "uint"), this.fa := NumGet(b, opt + 36, "uint"), this.headers := NumGet(b, opt + 60, "uint")
		this.dirs := opt + (this.x64 ? 112 : 96), this.dirCount := NumGet(b, this.dirs - 4, "uint")
		this.table := opt + NumGet(b, pe + 20, "ushort"), this.sections := []
		loop NumGet(b, pe + 6, "ushort") {
			h := this.table + (A_Index - 1) * 40
			if h + 40 > b.Size
				Fail("Damaged file: " path)
			s := { name: StrGet(b.Ptr + h, 8, "UTF-8"), head: h, vs: NumGet(b, h + 8, "uint"), va: NumGet(b, h + 12, "uint")
				, size: NumGet(b, h + 16, "uint"), raw: NumGet(b, h + 20, "uint"), flags: NumGet(b, h + 36, "uint"), buf: b, old: 0 }
			if !s.size || !s.raw
				s.size := s.raw := 0
			if s.raw + s.size > b.Size
				Fail("Damaged file: " path)
			s.vs := s.vs || s.size, s.old := s.raw, s.oldSize := s.size
			this.sections.Push(s)
		}
		if !this.sections.Length
			Fail("Damaged file: " path)
	}
	Dir(i) => i < this.dirCount ? { va: NumGet(this.b, this.dirs + i * 8, "uint"), size: NumGet(this.b, this.dirs + i * 8 + 4, "uint") } : { va: 0, size: 0 }
	Find(rva) {
		for s in this.sections
			if rva >= s.va && rva < s.va + s.vs
				return s
	}
	; Address in memory of size bytes at rva.
	At(rva, size) {
		s := this.Find(rva)
		if !s || rva - s.va + size > s.size
			Fail("Address " Format("{:x}", rva) " is not in the file (damaged or packed): " this.path)
		return s.buf.Ptr + s.raw + rva - s.va
	}
}

CheckModule(m) {
	static names := Map(1, "imports", 9, "thread-local variables", 11, "bound imports", 13, "delay-loaded imports", 14, ".NET code")
	if !(m.flags & 0x2000) || m.flags & 1
		Fail("The module is not a relocatable dll: " m.path)
	for i, what in names
		if m.Dir(i).size
			Fail("The module must not have " what ": " m.path)
	info := 0
	for s in m.sections {
		if s.flags & 0xA0000000 = 0xA0000000
			Fail("The section " s.name " of the module is both writable and executable: " m.path)
		if s.name = ".ahkn"
			info := s
	}
	if !info || info.size < 8 || StrGet(info.buf.Ptr + info.raw, 8, "CP0") != "AHKNATV1"
		Fail("The module has no .ahkn section which starts with AHKNATV1: " m.path)
}

CheckTarget(t) {
	for s in t.sections
		if s.name = ".ahkn"
			Fail("The file already contains native code: " t.path)
	if t.dllFlags & 0x4000 ; Windows would refuse calls to functions which are not in the exe's own table.
		Fail("The file uses Control Flow Guard, which is not supported (link it without /guard:cf): " t.path)
	if t.dllFlags & 0x80
		Fail("The file only runs with a valid signature (/integritycheck), which adding code would break: " t.path)
	if t.dirCount < 16
		Fail("The file has an unusual header: " t.path)
}

; Puts the sections of the module behind those of the target. The distances inside of the module stay the same, so only
; absolute addresses (its relocations) and exception data (addresses relative to the image) have to be adjusted.
MergeModule(target, module) {
	t := PEFile(target), m := PEFile(module)
	CheckTarget(t), CheckModule(m)
	if t.machine != m.machine
		Fail("The module is for " (m.x64 ? "x64" : "x86") ", but the file for " (t.x64 ? "x64" : "x86") ": " target)
	if t.sa != m.sa || t.sa < 4096
		Fail("The file has an unusual section alignment: " target)
	b := t.b, all := t.sections.Clone()

	; What follows the last section in the file; a signature becomes invalid and is removed.
	fileEnd := 0
	for s in all
		fileEnd := Max(fileEnd, s.raw + s.size)
	overlay := { raw: fileEnd, size: b.Size - fileEnd }
	cert := t.Dir(4)
	if cert.va && cert.size {
		if cert.va < fileEnd || cert.va + cert.size > b.Size || b.Size - cert.va - cert.size >= 8
			Fail("The file has an unusual signature: " target)
		overlay.size := cert.va - fileEnd
		Print("Note: the signature was removed, sign the file again.`n", true)
	}

	; Resources and relocations stay at the end: UpdateResource needs that to be able to change the file later.
	tail := [], reloc := t.Dir(5), res := t.Dir(2), relocSection := 0
	while all.Length > 1 {
		s := all[-1]
		if !(res.size && s.va = res.va && Alone(t, s, 2) || reloc.size && s.va = reloc.va && Alone(t, s, 5))
			break
		all.Pop()
		if s.va = reloc.va
			relocSection := s
		tail.InsertAt(1, s)
	}
	End() => Align(all[-1].va + all[-1].vs, t.sa)

	; Sections of the module.
	keep := [], mReloc := m.Dir(5), mPdata := m.x64 ? m.Dir(3) : { va: 0, size: 0 }
	for s in m.sections
		if !(mReloc.size && s.va = mReloc.va || mPdata.size && s.va = mPdata.va && s.name = ".pdata")
			keep.Push(s)
	delta := End() - keep[1].va
	relocs := Relocate(m, t.image + delta - m.image, delta)
	pdata := m.x64 ? ExceptionData(m, mPdata, delta) : 0
	for i, s in keep {
		n := { name: s.name = ".ahkn" ? s.name : ".n" (i - 1), va: s.va + delta, vs: s.vs, size: s.size, raw: s.raw, old: 0, buf: s.buf, flags: s.flags }
		if i < keep.Length ; Windows doesn't allow gaps between sections.
			n.vs := Align(s.vs, t.sa) = keep[i + 1].va - s.va ? s.vs : keep[i + 1].va - s.va
		all.Push(n)
	}
	info := "", dirs := Map(4, [0, 0], 11, [0, 0])

	; Exception data: one sorted table for the whole file.
	if pdata && pdata.Size {
		old := t.Dir(3), new := Buffer(old.size + pdata.Size)
		if old.size
			DllCall("RtlMoveMemory", "ptr", new, "ptr", t.At(old.va, old.size), "uptr", old.size)
		DllCall("RtlMoveMemory", "ptr", new.Ptr + old.size, "ptr", pdata, "uptr", pdata.Size)
		s := old.size ? t.Find(old.va) : 0, own := s && s.va = old.va && Alone(t, s, 3)
		if own && new.Size <= Align(s.vs, t.sa) ; It fits behind the old one.
			s.buf := new, s.raw := 0, s.size := s.vs := new.Size, dirs[3] := [s.va, new.Size]
		else {
			if own ; Leave the addresses reserved, but nothing in the file.
				s.raw := s.size := 0, s.name := ".nold"
			all.Push({ name: ".pdata", va: End(), vs: new.Size, size: new.Size, raw: 0, old: 0, buf: new, flags: 0x40000040 })
			dirs[3] := [all[-1].va, new.Size]
		}
	}

	; Resources and relocations.
	hasReloc := reloc.size && !(t.flags & 1)
	if hasReloc && relocs.Size {
		pad := Align(reloc.size, 4), new := Buffer(pad + relocs.Size, 0)
		DllCall("RtlMoveMemory", "ptr", new, "ptr", t.At(reloc.va, reloc.size), "uptr", reloc.size)
		DllCall("RtlMoveMemory", "ptr", new.Ptr + pad, "ptr", relocs, "uptr", relocs.Size)
		if !relocSection
			tail.Push(relocSection := { name: ".reloc", va: 0, old: 0, flags: 0x42000040 })
		relocSection.buf := new, relocSection.raw := 0, relocSection.size := relocSection.vs := new.Size
	}
	for s in tail {
		va := End()
		if s = relocSection
			dirs[5] := [va, s.vs]
		else
			MoveResources(s, res.size, va - s.va), dirs[2] := [va, res.size]
		s.va := va, all.Push(s)
	}

	; Header.
	if all.Length > 96
		Fail("The file has too many sections: " target)
	first := all[1].va
	for s in all
		first := Min(first, s.va)
	headers := Max(t.headers, Align(t.table + all.Length * 40, t.fa))
	if headers > first
		Fail("The header of the file has no room for more sections: " target)
	pos := headers, code := data := bss := 0
	for s in all {
		s.new := s.size ? pos : 0
		pos += Align(s.size, t.fa)
		if s.flags & 0x20
			code += Align(s.size, t.fa)
		else if s.flags & 0x40
			data += Align(s.size, t.fa)
		if s.flags & 0x80
			bss += Align(s.vs, t.fa)
	}
	out := Buffer(pos + overlay.size, 0)
	DllCall("RtlMoveMemory", "ptr", out, "ptr", b, "uptr", t.table)
	for i, s in all {
		h := t.table + (i - 1) * 40
		if s.HasOwnProp("head") ; Keeps what else is there.
			DllCall("RtlMoveMemory", "ptr", out.Ptr + h, "ptr", b.Ptr + s.head, "uptr", 40)
		NumPut("int64", 0, out, h), StrPut(s.name, out.Ptr + h, StrLen(s.name), "CP0")
		NumPut("uint", s.vs, "uint", s.va, "uint", Align(s.size, t.fa), "uint", s.new, out, h + 8)
		NumPut("uint", s.flags, out, h + 36)
		if s.size
			DllCall("RtlMoveMemory", "ptr", out.Ptr + s.new, "ptr", s.buf.Ptr + s.raw, "uptr", s.size)
	}
	if overlay.size
		DllCall("RtlMoveMemory", "ptr", out.Ptr + pos, "ptr", b.Ptr + overlay.raw, "uptr", overlay.size)
	NumPut("ushort", all.Length, out, t.pe + 6)
	if (sym := NumGet(out, t.pe + 12, "uint")) >= fileEnd && fileEnd
		NumPut("uint", sym - fileEnd + pos, out, t.pe + 12)
	NumPut("uint", code, "uint", data, "uint", bss, out, t.opt + 4)
	NumPut("uint", End(), "uint", headers, "uint", 0, out, t.opt + 56)
	for i, d in dirs
		NumPut("uint", d[1], "uint", d[2], out, t.dirs + i * 8)
	FixDebug(t, out, fileEnd, pos)
	DllCall("imagehlp\CheckSumMappedFile", "ptr", out, "uint", out.Size, "uint*", 0, "uint*", &sum := 0, "ptr")
	NumPut("uint", sum, out, t.opt + 64)

	temp := target ".native-" ProcessExist() ".tmp"
	try {
		f := FileOpen(temp, "w-rwd", "CP0"), n := f.RawWrite(out), f.Close()
		if n != out.Size
			throw Error()
	} catch {
		try FileDelete(temp)
		Fail("Can't write " temp)
	}
	Replace(temp, target)
}

; Whether a section has nothing but the data of one directory.
Alone(pe, s, dir) {
	d := pe.Dir(dir)
	if s.vs > Align(d.size, pe.fa) && dir != 2 || NumGet(pe.b, pe.opt + 16, "uint") - s.va < s.vs && NumGet(pe.b, pe.opt + 16, "uint") >= s.va
		return false
	loop 15
		if (i := A_Index - 1) != dir && i != 4 && (d := pe.Dir(i)).size && d.va >= s.va && d.va < s.va + s.vs
			return false
	return true
}

; Adjusts the absolute addresses of the module. Returns its relocation table for the new place.
Relocate(m, add, delta) {
	d := m.Dir(5)
	if !d.size
		return Buffer(0)
	table := Buffer(d.size), DllCall("RtlMoveMemory", "ptr", table, "ptr", m.At(d.va, d.size), "uptr", d.size)
	pos := 0
	while pos + 8 <= table.Size {
		page := NumGet(table, pos, "uint"), size := NumGet(table, pos + 4, "uint")
		if size < 8 || size & 3 || pos + size > table.Size
			Fail("Damaged relocations: " m.path)
		NumPut("uint", page + delta, table, pos)
		loop (size - 8) // 2 {
			e := NumGet(table, pos + 6 + A_Index * 2, "ushort")
			switch e >> 12 {
				case 0:
				case 3: p := m.At(page + (e & 0xFFF), 4), NumPut("uint", (NumGet(p, "uint") + add) & 0xFFFFFFFF, p)
				case 10: p := m.At(page + (e & 0xFFF), 8), NumPut("int64", NumGet(p, "int64") + add, p)
				default: Fail("Unknown type of relocation (" (e >> 12) "): " m.path)
			}
		}
		pos += size
	}
	return table
}

; Adjusts the exception data of the module (x64). Returns its function table for the new place.
ExceptionData(m, d, delta) {
	table := Buffer(d.size)
	if !d.size
		return table
	DllCall("RtlMoveMemory", "ptr", table, "ptr", m.At(d.va, d.size), "uptr", d.size)
	done := Map(), last := 0
	loop d.size // 12 {
		o := (A_Index - 1) * 12
		if (begin := NumGet(table, o, "uint")) < last
			Fail("The function table is not sorted: " m.path)
		last := begin
		Entry(table.Ptr + o)
	}
	return table
	Entry(p) {
		loop 3
			NumPut("uint", (rva := NumGet(p, A_Index * 4 - 4, "uint")) + delta, p, A_Index * 4 - 4)
		if done.Has(rva)
			return
		done[rva] := true
		u := m.At(rva, 4), flags := NumGet(u, "uchar") >> 3, u += 4 + ((NumGet(u, 2, "uchar") + 1) & ~1) * 2
		if flags & 3 ; Its data could contain addresses, too.
			Fail("The module has exception handlers, which is not supported: " m.path)
		if flags & 4
			Entry(u)
	}
}

; Adjusts the resources for a new place of their section.
MoveResources(s, size, delta) {
	if !delta
		return
	done := Map(), base := s.buf.Ptr + s.raw
	Walk(0, 0)
	Walk(dir, level) {
		if level > 8 || dir + 16 > s.size
			Fail("Damaged resources")
		loop NumGet(base, dir + 12, "ushort") + NumGet(base, dir + 14, "ushort") {
			e := NumGet(base, dir + 12 + A_Index * 8, "uint")
			if e & 0x80000000
				Walk(e & 0x7FFFFFFF, level + 1)
			else if !done.Has(e)
				done[e] := true, NumPut("uint", NumGet(base, e, "uint") + delta, base, e)
		}
	}
}

; The debug directory also contains positions in the file.
FixDebug(t, out, fileEnd, newEnd) {
	d := t.Dir(6)
	if !d.size || !(s := t.Find(d.va)) || d.va - s.va + d.size > s.size
		return
	loop d.size // 28 {
		p := out.Ptr + s.new + d.va - s.va + A_Index * 28 - 4, raw := NumGet(p, "uint")
		if raw >= fileEnd
			NumPut("uint", raw - fileEnd + newEnd, p)
		else if raw
			for x in t.sections
				if x.old && raw >= x.old && raw < x.old + x.oldSize && x.size {
					NumPut("uint", raw - x.old + x.new, p)
					break
				}
	}
}
