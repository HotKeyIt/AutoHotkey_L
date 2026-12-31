; The compilation: CompileScript(opt, report).  See README.md for the interface.
#Include ..\Compiler\Native\NativeLib.ahk
#Include Bases.ahk
#Include Script.ahk
#Include Directives.ahk
#Include Resources.ahk
#Include Product.ahk

; The folder of the program, where MPRESS, UPX and the files for native code are.
CompilerDir(set?) {
	static dir := A_ScriptDir
	if IsSet(set)
		dir := set
	return dir
}

; Finds the files for native code.  Returns whether they are complete.
HasNativeTools() {
	for d in [CompilerDir() "\Native", CompilerDir() "\..\Compiler\Native"]
		if FileExist(d "\native_crt.cpp") {
			NativeDir(FullPath(d))
			return Clang.Find() != "" || Clang.CompileExe() != "" && !A_IsCompiled
		}
	return false
}

class CompileError extends Error {
	__New(message, code := 1, details := "") {
		super.__New(message, -1, details), this.Code := code, this.Details := details
	}
}
class CompileOptions {
	In := "", Out := "", Icon := "", BaseFile := "", ResourceID := "", Pack := 0, CodePage := "", Ahk := ""
	OutSet := false, IconSet := false, BaseSet := false, NativeSet := false
	Zip := false, Encrypt := false, Password := "AutoHotkey", Native := false
	Name := "", Version := "", Description := "", Company := "", Copyright := "", KeepNames := false, KeepNamesSet := false, RemoveLibraries := ""
	AllowDynamic := "", AllowCompiledLib := "", AllowFiles := "" ; "": directive, else allowed
	AllowScript := "" ; Whether the program accepts /script, which needs an .exe as Base file. "": directive, else if AllowDynamic and AllowFiles
}

CompileScript(opt, report) {
	if opt.In = ""
		throw CompileError("Source file not specified.", 0x33)
	oldDir := A_WorkingDir, oldWait := Process_.OnWait, files := []
	Process_.OnWait := (*) => (report.Status(CompileJob.Current), Sleep(-1))
	try {
		file := FullPath(opt.In)
		if !FileExist(file) || InStr(FileExist(file), "D")
			throw CompileError("Script file cannot be opened.", 0x32, file)
		skip := Map()
		for target in Targets(opt, file, skip, report)
			files.Push(CompileJob(opt, report, file, target, skip).Run())
	} catch as e {
		if e is CompileError
			throw e
		if e.HasOwnProp("User") ; From NativeLib.ahk
			throw CompileError(e.Message, 0x48, e.Extra)
		throw CompileError(e.Message (e.Extra = "" ? "" : " (" e.Extra ")"), 1, "Internal error in " e.What ", " e.File ", line " e.Line)
	} finally {
		Process_.OnWait := oldWait, SetWorkingDir(oldDir), CompileJob.Current := ""
		Cleanup(), report.Status("")
	}
	return files
}

; What to compile: the "Base"/"Bin" directives (Base file [, exe name [, code page]]) or the options.
; The lines of these directives are added to skip.
Targets(opt, file, skip, report) {
	list := [], state := 0, SplitPath(file, &name, &dir)
	try text := ReadText(file, opt.CodePage = "" ? "UTF-8" : opt.CodePage)
	catch ValueError
		throw CompileError("Invalid code page.", 0x53, opt.CodePage)
	loop parse text, "`n" { ; The comment character may be another one.
		line := A_LoopField
		if state = 1 && RegExMatch(line, "i)^\s*\S{1,2}@Ahk2Exe-Cont (.*$)", &m)
			list[list.Length] .= RegExReplace(m[1], "\s+;.*$"), skip[A_Index] := true
		else if state != 2 && RegExMatch(line, "i)^\s*\S{1,2}@Ahk2Exe-(?:Bin|Base) (.*$)", &m)
			list.Push(RegExReplace(m[1], "\s+;.*$")), state := 1, skip[A_Index] := true
		else if SubStr(LTrim(line), 1, 2) = "/*"
			state := 2
		else if state != 2
			state := 0
		if state = 2 && line ~= "^\s*\*/|\*/\s*$"
			state := 0
	}
	targets := []
	if !opt.BaseSet && list.Length {
		vars := ScriptVars(file), oldDir := A_WorkingDir
		SetWorkingDir(CompilerDir()) ; Relative names of base files are relative to the compiler.
		for directive in list {
			report.Status("Processing directive: " directive)
			args := DirectiveArgs(directive), added := []
			for i, arg in args {
				if arg = ""
					continue
				arg := Deref(arg, vars, true)
				switch i {
				case 1:
					if !(arg ~= "\.[^\\]*$")
						arg .= ".bin"
					loop files arg
						added.Push({ BaseFile: A_LoopFileFullPath, Out: opt.Out, CodePage: opt.CodePage })
					if !added.Length
						throw CompileError("The selected Base file does not exist.", 0x34, arg)
				case 2:
					SplitPath(opt.Out, , &outDir, , &outName), SplitPath(arg, , &argDir, , &argName)
					for t in added
						t.Out := (argDir = "" ? outDir = "" ? dir : outDir : argDir) "\" (argName = "" ? outName : argName) ".exe"
				case 3:
					for t in added
						t.CodePage := arg ~= "^\d+$" ? "CP" arg : arg
				default: throw CompileError("Wrongly formatted directive.", 0x64, directive)
				}
			}
			targets.Push(added*)
		}
		SetWorkingDir(oldDir)
	}
	if !targets.Length {
		base := opt.BaseFile
		if base = "" {
			bases := FindBases()
			if !bases.Length
				throw CompileError("No Base file was found. Choose one.", 0x34)
			base := bases[1].Path
		}
		targets.Push({ BaseFile: FullPath(base), Out: opt.Out, CodePage: opt.CodePage })
	}
	return targets
}
ScriptVars(file) {
	vars := NameMap(), SplitPath(file, &name, &dir)
	vars["A_IsCompiled"] := true, vars["A_ScriptFullPath"] := file, vars["A_ScriptName"] := name, vars["A_ScriptDir"] := dir
	vars["A_AhkPath"] := A_IsCompiled ? RegRead("HKLM\SOFTWARE\AutoHotkey", "InstallDir", "") : A_AhkPath
	if A_IsCompiled && vars["A_AhkPath"] != ""
		vars["A_AhkPath"] .= "\AutoHotkey.exe"
	return vars
}

class CompileJob {
	static Current := ""
	static ScriptResource := "E4847ED08866458F8DD35F94B37001C0" ; Where AutoHotkey_H looks for the script
	Version := A_AhkVersion, Tmp := "", TempFiles := [], Console := false, Info := NameMap(), PostExec := [], ResourceID := ""
	Preproc := "", Cmd := "", Language := 0x409, Icon := "", NativeAsked := false, NativeExe := "", Embedded := false
	Name := "", KeepNames := false, HasNames := false, NamesLanguage := 0x409, Texts := "", Kept := []
	ManifestArgs := [], ManifestAdded := false, ThreadScripts := [], RemoveLibraries := "", Removed := [], Included := []
	AllowDynamic := true, AllowCompiledLib := true, AllowFiles := true, AllowScript := ""
	DenyCode => (this.AllowDynamic ? 0 : 1) | (this.AllowCompiledLib ? 0 : 2) | (this.AllowFiles ? 0 : 4) | (this.AllowScript = "" ? 0 : this.AllowScript ? 16 : 8) ; See globaldata.h

	__New(opt, report, file, target, skip) {
		this.Opt := opt, this.Report := report, this.In := file, this.SkipLines := skip
		if !FileExist(target.BaseFile)
			throw CompileError("The selected Base file does not exist.", 0x34, target.BaseFile)
		if !IsObject(base := BaseInfo(target.BaseFile))
			throw CompileError("The Base file is not an AutoHotkey .exe, .dll or .bin of version 1.1 or later.", 0x34, target.BaseFile)
		this.BaseFile := base, SplitPath(file, , &dir, , &name)
		SplitPath(target.Out, , &outDir, , &outName)
		this.Out := FullPath((outDir = "" ? dir : outDir) "\" (outName = "" ? name : outName) (base.Kind = "dll" ? ".dll" : ".exe"))
		this.Icon := opt.Icon = "" ? "" : FullPath(opt.Icon)
		this.CodePage := target.CodePage != "" ? target.CodePage : base.Major = 1 ? "CP0" : "UTF-8"
		old := A_FileEncoding
		try FileEncoding(this.CodePage)
		catch
			throw CompileError("Invalid code page.", 0x53, this.CodePage)
		FileEncoding(old) ; It would also affect how other files are written.
		this.ResourceID := opt.ResourceID ~= "i)^\((default|reset list)\)$" ? "" : opt.ResourceID, this.IdSet := this.ResourceID != ""
		this.Zip := opt.Zip && base.IsH, this.Password := opt.Zip && opt.Encrypt ? opt.Password : ""
		this.Native := opt.Native, this.KeepNames := opt.KeepNames
	}

	Status(text) => (CompileJob.Current := text, this.Report.Status(text))
	Warn(text, extra := "") {
		if !this.Report.Warning(text, extra)
			throw CompileError("Cancelled.", 2)
	}
	TempFile(what) {
		static n := 0
		file := A_Temp "\~Compile~" ProcessExist() "~" A_TickCount "~" (++n) "~" what ".tmp", this.TempFiles.Push(file)
		return file
	}
	; Runs a program without a window.  Returns its exit code and output.  error: error code if it can't be started or doesn't end.
	; By default there is no time limit, because an interpreter may show a dialog which waits for the user.
	Execute(cmd, error, dir := "", encoding := "UTF-8", seconds := 0) {
		log := this.TempFile("log"), old := A_WorkingDir
		if dir != ""
			SetWorkingDir(dir)
		try {
			try process := Process_(cmd, log)
			finally SetWorkingDir(old)
			code := process.Wait(seconds)
		} catch as e {
			throw e is CompileError ? e : CompileError(e.Message, error, e.Extra)
		}
		text := FileRead(log, encoding)
		try FileDelete(log)
		return { Code: code, Text: text }
	}

	Run() {
		try {
			this.Prepare()
			script := ScriptReader(this, this.In)
			this.Build(script)
			result := { File: this.Out, BaseFile: this.BaseFile, Native: "", Interpreted: [], Threads: 0, NotCompiled: [], Name: "", Kept: this.Kept, Removed: this.Removed }
			this.Finish(script, result)
			this.Deliver()
			result.Size := FileGetSize(result.File := this.Out), result.Name := this.Name
			return result
		} finally
			for file in this.TempFiles
				try FileDelete(file)
	}

	Prepare() {
		base := this.BaseFile, opt := this.Opt
		SplitPath(this.Out, &name), this.Tmp := this.TempFile(name)
		this.Status("Copying the Base file...")
		try FileCopy(base.Path, this.Tmp, true), FileSetAttrib("-R", this.Tmp)
		catch as e
			throw CompileError("Unable to copy the Base file.", 0x41, this.Tmp "`n" e.Message)
		if opt.Ahk != "" && !FileExist(opt.Ahk)
			throw CompileError("The interpreter does not exist.", 0x36, opt.Ahk)
		this.Ahk := opt.Ahk != "" ? FullPath(opt.Ahk) : FindInterpreter(base)
		if this.Ahk = ""
			this.Warn("AutoHotkey could not be located. Auto-includes from function libraries and 'Obey' directives will not be processed.")
		else {
			if !IsObject(BaseInfo(this.Ahk))
				throw CompileError("The AutoHotkey build used for auto-inclusion of library functions is not recognized.", 0x25, this.Ahk)
			; An interpreter which contains a script needs /script to run another one.
			module := DllCall("LoadLibraryExW", "str", this.Ahk, "ptr", 0, "uint", 2, "ptr")
			this.AhkSwitch := module && DllCall("FindResourceW", "ptr", module, "ptr", 1, "ptr", 10, "ptr") ? " /Script" : ""
			if module
				DllCall("FreeLibrary", "ptr", module)
		}
		vars := this.Vars := ScriptVars(this.In)
		vars["A_AhkVersion"] := base.Version, vars["A_PtrSize"] := base.Bits // 8, vars["A_IsUnicode"] := base.Unicode ? 1 : ""
		vars["A_BasePath"] := base.Path, vars["A_WorkFileName"] := this.Tmp, vars["A_PriorLine"] := ""
	}

	Build(script) {
		base := this.BaseFile, opt := this.Opt, id := this.ResourceID
		; The version information of AutoHotkey itself is removed, unless the script goes into a resource of its own.
		if base.Kind != "bin" && base.Description ~= "^AutoHotkey" && (id = "" || id = "#1") || base.IsH && id = "" && base.Description ~= "^AutoHotkey"
			for name in ["FileDescription", "CompanyName", "ProductName", "InternalName", "LegalCopyright", "OriginalFilename"]
				this.Info[name] := ""
		this.Resources := Resources(this.Tmp)
		if (languages := this.Resources.Languages(10, "PRODUCT")).Length
			this.HasNames := true, this.NamesLanguage := languages[1]
		SplitPath(this.In, , &dir), SetWorkingDir(dir)
		RunDirectives(this, script.Directives)
		if this.Icon != "" {
			this.Status("Changing the main icon...")
			if !FileExist(this.Icon)
				throw CompileError("The icon file does not exist.", 0x35, this.Icon)
			if !this.Resources.SetIcon(this.Icon, 159)
				throw CompileError("The icon cannot be read.", 0x42, this.Icon)
		}
		if base.IsH
			EmbedIncludes(this, script)
		this.Texts .= script.Text, SetProduct(this)
		if this.HasNames && this.Name != ""
			SetProductIcons(this)
		if base.IsH
			RemoveLibraries(this)
		if this.Info.Count {
			this.Status("Changing version information...")
			this.Resources.SetVersionInfo(this.Info)
		}
		if this.Preproc != "" {
			f := FileOpen(this.Preproc, "w", "UTF-8"), f.Write(script.Text), f.Close()
		}
		if this.HasNames && this.Name != ""
			script.CleanNames()
		this.Status("Adding the script...")
		data := Utf8(script.Text)
		id := base.Kind = "bin" ? "" : this.ResourceID ; Also changed by the directive
		id := base.IsH && (id = "" || id = "#1") ? CompileJob.ScriptResource : base.Kind = "bin" ? ">AUTOHOTKEY SCRIPT<" : id = "" ? "#1" : id
		this.Resources.Set(10, id ~= "^#\d+$" ? ResourceId(id) : StrUpper(id), 0x409, data, this.In)
		if !this.Resources.Close()
			throw CompileError("The output file cannot be written. This may be caused by a virus scanner.", 0x31, this.Tmp)
		this.AddKnownScripts(script)
		if this.Console {
			this.Status("Marking the program as a console application...")
			SetSubsystem(this.Tmp, 3)
		}
	}

	Finish(script, result) {
		SetWorkingDir(CompilerDir())
		this.RunCommands("")
		native := this.CheckNative(), unpacked := ""
		pack := this.Opt.Pack, tool := pack ? ["MPRESS", "UPX"][pack] : ""
		if pack {
			exe := ""
			for d in [CompilerDir(), CompilerDir() "\..\Compiler"]
				if exe = "" && FileExist(d "\" tool ".exe")
					exe := FullPath(d "\" tool ".exe")
			if exe = "" {
				this.Warn(tool ".exe was not found in the compiler's folder, so the program is not packed.")
				pack := 9 ; As with Ahk2Exe, PostExec commands for "not packed" aren't run then.
			} else {
				if native { ; The packed resources can't be read when the native code is generated.
					unpacked := this.TempFile("unpacked"), FileCopy(this.Tmp, unpacked, true)
				}
				this.Status("Packing with " tool "...")
				if code := this.Execute(Quote(exe) (pack = 1 ? " -q -x " : " -q --all-methods --compress-icons=0 ") Quote(this.Tmp), 1, , "CP0").Code
					this.Warn(tool " failed with error " code ". The program is not packed.")
			}
		}
		if native
			this.MakeNative(script, unpacked, result)
		this.RunCommands(pack)
	}
	RunCommands(when) {
		for c in this.PostExec {
			if String(c.When) !== String(when)
				continue
			this.Status("PostExec: " c.Cmd)
			try code := RunWait(c.Cmd, c.Dir = "" ? CompilerDir() : c.Dir, c.Hidden ? "Hide" : "")
			catch {
				if !c.Ignore
					throw CompileError("Program not found.", 0x62, c.Cmd)
				continue
			}
			if code && !c.Ignore
				throw CompileError("Command failed with error " code ".", 0x62, c.Cmd)
		}
	}

	CheckNative() { ; Returns the interpreter which generates native code, or "" if none is wanted.
		if !this.Native
			return ""
		if !this.BaseFile.CanNative {
			if this.Opt.NativeSet || this.NativeAsked
				this.Warn("Native code needs a Base file which supports it, such as the AutoHotkey64.exe which belongs to Compile. The official one can't run it. The script is compiled without native code.", this.BaseFile.Path)
			return ""
		}
		exe := FindExactInterpreter(this.BaseFile, this.Ahk)
		if exe = ""
			throw CompileError("Native code needs the AutoHotkey .exe that matches the Base file (" this.BaseFile.Bits "-bit, version " this.BaseFile.Version ").", 0x48, this.BaseFile.Path)
		return this.NativeExe := exe
	}
	; Runs the generator.  Writes the C++ code to cpp, and the hashes of the scripts for other threads to cpp ".known".
	Generate(script, cpp, resources) {
		; The script is parsed exactly as it will be in the program.  Relative names in it (#DllLoad...) need its folder.
		SplitPath(this.In, , &dir), source := ""
		for d in [dir, A_Temp] {
			source := d "\~Compile~" ProcessExist() "~" A_TickCount ".ahk", this.TempFiles.Push(source)
			try {
				f := FileOpen(source, "w", "UTF-8"), text := Utf8(script.Text), f.RawWrite(text), f.Close()
				break
			}
		}
		for text in this.ThreadScripts { ; Files given by the directive NativeThread; other scripts of threads are found in the script.
			f := FileOpen(cpp ".thread_" A_Index ".ahk", "w", "UTF-8"), f.Write(text), f.Close()
		}
		EnvSet("AHK2EXE_NATIVE_BASE", this.BaseFile.Kind)
		try emit := this.Execute(Quote(this.NativeExe) " /force /ErrorStdOut /NativeTarget " Quote(resources)
			. " /EmitNative " Quote(cpp) " " Quote(source), 0x48, dir, , 300)
		finally EnvSet("AHK2EXE_NATIVE_BASE")
		if emit.Code || !FileExist(cpp)
			throw CompileError("The script could not be translated to C++.", 0x48, emit.Text)
		return emit
	}
	; If code from other sources isn't allowed, the program needs to know its own texts.
	AddKnownScripts(script) {
		if !(this.DenyCode & 3)
			return
		exe := this.NativeExe != "" ? this.NativeExe : this.BaseFile.CanNative ? this.NativeExe := FindExactInterpreter(this.BaseFile, this.Ahk) : ""
		if exe = "" {
			this.Warn("The scripts for other threads could not be determined, because the AutoHotkey_H .exe that matches the Base file was not found. The program can't run any code from text.", this.BaseFile.Path)
			return
		}
		this.Status("Looking for the scripts of other threads...")
		cpp := WorkDir() "\known.cpp", this.Generate(script, cpp, this.Tmp), hashes := FileRead(cpp ".known", "RAW")
		if !hashes.Size
			return
		res := Resources(this.Tmp), res.Set(10, "KNOWN", 0x409, hashes)
		if !res.Close()
			throw CompileError("The output file cannot be written. This may be caused by a virus scanner.", 0x31, this.Tmp)
	}
	MakeNative(script, unpacked, result) {
		this.Status("Translating the script to C++...")
		HasNativeTools()
		cpp := WorkDir() "\native.cpp", module := WorkDir() "\native.dll"
		emit := this.Generate(script, cpp, unpacked = "" ? this.Tmp : unpacked)
		if RegExMatch(emit.Text, "m)^native: (\d+) functions", &m)
			result.Native := Integer(m[1])
		loop parse emit.Text, "`n", "`r"
			if RegExMatch(A_LoopField, "^interpreted: (.*)", &m)
				result.Interpreted.Push(m[1])
			else if RegExMatch(A_LoopField, "^scripts: (\d+)", &m)
				result.Threads := Integer(m[1])
			else if RegExMatch(A_LoopField, '^(part ".*)', &m) ; Marked by ";@Ahk2Exe-NativeThread"
				result.NotCompiled.Push(m[1])
		list := EmittedFiles(cpp)
		this.Status("Compiling to native code...")
		CompileModule(list, module, this.BaseFile.Bits)
		this.Status("Adding the native code...")
		MergeModule(this.Tmp, module)
	}

	Deliver() { ; Moves the finished file to its place.
		this.Status("Writing " this.Out "...")
		reload := false, tries := 0
		loop {
			; Copied, so that it gets the permissions of its folder.
			if DllCall("CopyFileW", "str", this.Tmp, "str", this.Out, "int", false)
				break
			error := A_LastError
			if !IsRunning(this.Out) {
				if ++tries < 10 && (error = 32 || error = 5) { ; A virus scanner may be reading the old file.
					Sleep(100)
					continue
				}
				throw CompileError("Could not write the compiled file.", 0x45, this.Out "`n" Trim(OSError(error).Message))
			}
			switch answer := this.Report.Running(this.Out) {
			case "cancel": throw CompileError("The program is running, so it could not be replaced.", 0x45, this.Out)
			case "unload", "reload":
				reload := answer = "reload", CloseProgram(this.Out)
			}
		}
		if reload
			Run(Quote(this.Out), RegExReplace(this.Out, "\\[^\\]*$"))
	}
}

; Returns the ID of a process whose program is file, or 0.
IsRunning(file) {
	ids := Buffer(65536), DllCall("K32EnumProcesses", "ptr", ids, "uint", ids.Size, "uint*", &size := 0)
	path := Buffer(65536)
	loop size // 4 {
		pid := NumGet(ids, (A_Index - 1) * 4, "uint")
		if !process := DllCall("OpenProcess", "uint", 0x1000, "int", false, "uint", pid, "ptr") ; PROCESS_QUERY_LIMITED_INFORMATION
			continue
		found := DllCall("QueryFullProcessImageNameW", "ptr", process, "uint", 0, "ptr", path, "uint*", 32767)
			&& StrGet(path) = file
		DllCall("CloseHandle", "ptr", process)
		if found
			return pid
	}
	return 0
}
CloseProgram(file) {
	old := DetectHiddenWindows(true), end := A_TickCount + 3000
	while (pid := IsRunning(file)) && A_TickCount < end {
		for window in WinGetList("ahk_pid " pid)
			try PostMessage(0x10, 0, 0, , window) ; WM_CLOSE.  The window may be gone already.
		Sleep(150)
	}
	DetectHiddenWindows(old)
}
