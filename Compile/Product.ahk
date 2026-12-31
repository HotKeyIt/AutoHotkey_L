; The identity of the program: its name replaces "AutoHotkey" in the version information, the manifest, window classes, titles
; and icons, unless the names of AutoHotkey are kept (/KeepNames, directive KeepNames).

; Called after the directives were carried out.  Options given explicitly (window, command line) win over directives.
SetProduct(job) {
	opt := job.Opt, info := job.Info
	Given(value, names*) {
		if value != ""
			for name in names
				info[name] := value
	}
	Given(opt.Name, "ProductName", "InternalName"), Given(opt.Version, "FileVersion", "ProductVersion")
	Given(opt.Description, "FileDescription"), Given(opt.Company, "CompanyName"), Given(opt.Copyright, "LegalCopyright")
	if opt.KeepNamesSet
		job.KeepNames := opt.KeepNames
	SplitPath(job.Out, &file, , , &name)
	name := Info_(info, "ProductName", name)
	job.Name := job.KeepNames ? "" : CleanName(name)
	for key in ["AllowDynamic", "AllowCompiledLib", "AllowFiles", "AllowScript"]
		if opt.%key% != ""
			job.%key% := opt.%key%
	if job.AllowScript && job.BaseFile.Kind != "exe"
		throw CompileError("Only a program with an .exe as Base file can run other scripts with /script (AllowScript).", 0x34, job.BaseFile.Path)
	if job.BaseFile.Kind != "exe" || job.AllowScript && !job.HasNames
		job.AllowScript := "" ; Never / always accepts /script.
	if job.DenyCode && !job.HasNames
		throw CompileError("This base file can't restrict code from other sources (AllowDynamicCode, AllowCompiledLib, AllowFiles, AllowScript).", 0x34, job.BaseFile.Path)
	if job.KeepNames {
		if job.DenyCode
			SetNames(job, "AutoHotkey", "AutoHotkey", "AutoHotkeyGUI", 0)
		return
	}
	info["ProductName"] := name
	info["InternalName"] := Info_(info, "InternalName", name)
	info["FileDescription"] := Info_(info, "FileDescription", name) ; The task manager and the taskbar show it.
	info["OriginalFilename"] := Info_(info, "OriginalFilename", file)
	info["FileVersion"] := Info_(info, "FileVersion", "1.0.0.0") ; Otherwise it would be AutoHotkey's.
	info["ProductVersion"] := Info_(info, "ProductVersion", info["FileVersion"])
	if !job.ManifestAdded {
		args := []
		loop 4
			args.Push(job.ManifestArgs.Has(A_Index) ? job.ManifestArgs[A_Index] : "")
		if args[2] = ""
			args[2] := RegExReplace(name, "[^\w.-]") || "Program"
		if args[3] = ""
			args[3] := VersionText(info["FileVersion"])
		UpdateManifest(job, args*)
	}
	if !job.HasNames {
		if opt.Name != "" || opt.KeepNamesSet
			job.Warn("This base file has the name AutoHotkey built in. Only the version information was changed.", job.BaseFile.Path)
		return
	}
	; A script which looks for AutoHotkey's window classes needs them.
	main := gui := job.Name
	if job.Texts ~= "i)AutoHotkeyGUI"
		gui := "AutoHotkeyGUI", job.Kept.Push(gui)
	else
		gui .= "GUI"
	if job.Texts ~= "i)ahk_class\s+AutoHotkey(?!\w)|[`"']AutoHotkey[`"']"
		main := "AutoHotkey", job.Kept.Push(main)
	SetNames(job, job.Name, main, gui, 1)
}
SetNames(job, name, main, gui, own) { ; See ProductInit() in globaldata.cpp.
	text := name "`n" main "`n" gui "`n" own "`n" job.DenyCode
	names := Buffer(StrLen(text) * 2), StrPut(text, names, StrLen(text), "UTF-16")
	job.Resources.Set(10, "PRODUCT", job.NamesLanguage, names)
}
Info_(info, name, default) => info.Has(name) && info[name] != "" ? info[name] : default
CleanName(name) { ; Also a window class, so its length is limited.
	name := Trim(RegExReplace(name, "[\x00-\x1f]"))
	return SubStr(name, 1, 100) || "Program"
}
VersionText(text) {
	v := VersionNumber(text)
	return (v >> 48 & 0xFFFF) "." (v >> 32 & 0xFFFF) "." (v >> 16 & 0xFFFF) "." (v & 0xFFFF)
}
; "#Requires AutoHotkey v2.1" -> "#Requires v2.1", which the base file understands: the directive also sets the mode.
CleanRequires(line) {
	line := RegExReplace(line, "i)^(#Requires)[ \t]+AutoHotkey(?=[ \t]|$)[ \t]*", "$1 ")
	return line ~= "i)^#Requires\s*$" ? "" : line
}

; Main icon and those for a paused or suspended script.  AutoHotkey's own icons are replaced also if the script has none.
SetProductIcons(job) {
	res := job.Resources
	if job.Icon != ""
		ico := FileRead(job.Icon, "RAW")
	else if res.Groups.Has(159)
		return
	else
		res.SetIcon(DefaultIcon(job.Name), 159), ico := DefaultIcon(job.Name, true)
	for id, state in Map(160, 0, 206, 1, 207, 2, 208, 3)
		if !res.Groups.Has(id)
			res.SetIcon(state ? StateIcon(ico, state) : ico, id)
}

; #Include in scripts which are passed as text to NewThread, addScript or ahkExec: the program finds these files in resources of the
; type INCLUDE, named like the parameter.  #Include lines of the script itself were replaced by the files already.
; Libraries which such a script uses by name with #UseStdLib are put into the program too, unless they are in the script itself.
EmbedIncludes(job, script) {
	static pattern := "im)(?:^|``n|[`"'])[ \t]*#Include(?:Again)?[ \t]*[, \t][ \t]*([^\n]+?)[ \t]*(?=``n|[ \t];|[`"'][ \t]*(?:[,)]|\.? |$)|$)"
	text := RegExReplace(script.Text, "i)[`"'][ \t]*\.?[ \t]*A_ScriptDir[ \t]*\.?[ \t]*[`"']", "%A_ScriptDir%"), pos := 1, done := NameMap(), SplitPath(job.In, , &dir), oldDir := A_WorkingDir
	runs := false, texts := ""
	for name in ["NewThread", "ThreadObj", "addScript", "ahkExec"] ; Unless it is a function of the script itself.
		runs := runs || text ~= "i)\b" name "\(" && !(text ~= "im)^[ \t]*" name "\([^\n]*\)[ \t]*(\{|=>|$)")
	if !runs
		return
	embed(name, file) {
		SplitPath(file, , &fileDir)
		content := Directives.EmbeddedScript(job, file, fileDir, false) ; A part of a script can't be checked alone.
		job.Resources.Set("INCLUDE", StrReplace(StrUpper(name), "\", "/"), 0x409, Utf8(content), file)
		job.Included.Push(file)
		return content
	}
	while pos := RegExMatch(text, pattern, &m, pos) {
		pos += m.Len, name := Trim(RegExReplace(m[1], "i)^[`"']?\*i\s+"), "`"'")
		if name = "" || SubStr(name, 1, 1) = "*" || StrLen(name) >= 240 || done.Has(name)
			continue
		done[name] := true, SetWorkingDir(dir)
		file := RegExMatch(name, "^<(.+)>$", &lib) ? script.Library(lib[1]) : FullPath(Deref(name, job.Vars))
		SetWorkingDir(oldDir)
		if file = "" || !FileExist(file) || InStr(FileExist(file), "D")
			continue ; Perhaps it exists only where the program runs.
		if InStr(name, dir "\") = 1
			name := "%A_ScriptDir%" SubStr(name, StrLen(dir) + 1)
		texts .= "`n" embed(name, file)
	}
	for threadScript in job.ThreadScripts
		texts .= "`n" threadScript
	if !InStr(text texts, "#UseStdLib")
		return
	; Any word of the texts can be the name of a library.  One which isn't used does no harm, so one with errors is left out.
	words := NameMap(), files := NameMap(), text := RegExReplace(text texts, "``.", " ") ; `n isn't a part of the next word.
	for libDir in script.LibraryDirs()
		loop files libDir "\*.ahk"
			if !files.Has(name := SubStr(A_LoopFileName, 1, -4))
				files[name] := A_LoopFileFullPath
	while text != "" {
		pos := 1, found := ""
		while pos := RegExMatch(text, "[A-Za-z_\x{80}-\x{FFFF}][\w\x{80}-\x{FFFF}]*", &m, pos) {
			pos += m.Len
			name := m[]
			if words.Has(name)
				continue
			words[name] := true
			if !files.Has(name) && InStr(name, "_") > 1
				name := SubStr(name, 1, InStr(name, "_") - 1)
			if !files.Has(name) || done.Has("<" name ">") || script.Files.Has(files[name])
				continue
			done["<" name ">"] := true
			try found .= "`n" embed("<" name ">", files[name])
		}
		text := RegExReplace(found, "``.", " ") ; Libraries can use others.
	}
}

; The parts of the base file which can be left out: a Map of names (such as SEVENZIP) to { Size, Resources: Array of [type, name] }.
Libraries(res) {
	static sevenZip := "556EA2A65AE54D58BC52C792B3ED2ED0" ; The dll used by SevenZip.ahk
	list := NameMap()
	for name in res.Names("LIB")
		if name ~= "i)\.AHK$"
			list[SubStr(name, 1, -4)] := { Size: res.Size("LIB", name), Resources: [["LIB", name]] }
	if list.Has("SEVENZIP") && size := res.Size(10, sevenZip)
		list["SEVENZIP"].Size += size, list["SEVENZIP"].Resources.Push([10, sevenZip])
	if size := res.Size(10, "WINAPI")
		list["WINAPI"] := { Size: size, Resources: [[10, "WINAPI"]] }
	return list
}
; Those which the text of a script doesn't mention, also not by another library.
UnusedLibraries(res, text) {
	list := Libraries(res), unused := []
	loop {
		used := ""
		for name in list
			if name != "WINAPI" && InStr(text, name)
				used := name
		if used = ""
			break
		text .= "`n" res.Text("LIB", used ".AHK"), list.Delete(used)
	}
	for name in list
		if name != "WINAPI" ; Which functions of Windows are used can't be told from the text.
			unused.Push(name)
	return unused
}
; Leaves out what the user chose: "all", "unused" or names separated by commas.  By default nothing, because scripts which are created
; while the program runs can use all of them.
RemoveLibraries(job) {
	wanted := job.Opt.RemoveLibraries != "" ? job.Opt.RemoveLibraries : job.RemoveLibraries
	if wanted = "" || wanted = "none"
		return
	res := job.Resources, all := Libraries(res), names := []
	if wanted = "all" {
		for name in all
			names.Push(name)
	} else if wanted = "unused" {
		text := job.Texts
		for script in job.ThreadScripts
			text .= "`n" script
		names := UnusedLibraries(res, text)
	} else
		for name in StrSplit(wanted, ",", " `t")
			if name != "" {
				if !all.Has(name)
					job.Warn("The base file has no library with this name to be left out.", name)
				else
					names.Push(name)
			}
	for name in names {
		for item in all[name].Resources
			res.Remove(item*)
		job.Removed.Push(name)
	}
}

;--------------------------------------------------------------------------------------------------- Icons
; An image is { Size, Bits }: Bits is a Buffer of 32-bit pixels (BGRA) from top to bottom.

class Canvas { ; A bitmap which GDI and GDI+ can draw on
	__New(size) {
		this.Size := size
		bi := Buffer(40, 0), NumPut("uint", 40, "int", size, "int", -size, "ushort", 1, "ushort", 32, bi)
		this.dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
		this.bitmap := DllCall("CreateDIBSection", "ptr", 0, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
		this.old := DllCall("SelectObject", "ptr", this.dc, "ptr", this.bitmap, "ptr"), this.Ptr := bits
	}
	Fill(byte) => DllCall("msvcrt\memset", "ptr", this.Ptr, "int", byte, "uptr", this.Size ** 2 * 4, "cdecl")
	Copy() {
		DllCall("GdiFlush")
		b := Buffer(this.Size ** 2 * 4), DllCall("RtlMoveMemory", "ptr", b, "ptr", this.Ptr, "uptr", b.Size)
		return b
	}
	__Delete() {
		DllCall("SelectObject", "ptr", this.dc, "ptr", this.old), DllCall("DeleteObject", "ptr", this.bitmap), DllCall("DeleteDC", "ptr", this.dc)
	}
}

; A square with the first letter of the program's name.
DefaultIcon(name, small := false) {
	static colors := [0xFF2F6FDE, 0xFF0F8A6D, 0xFFB4531A, 0xFF7A3FC4, 0xFFB0284F, 0xFF1F7F9E, 0xFF5B6B1F, 0xFF4A5568]
	letter := RegExMatch(name, "[\p{L}\p{N}]", &m) ? StrUpper(m[0]) : "#", sum := 0
	loop parse name
		sum := (sum * 31 + Ord(A_LoopField)) & 0xFFFFFF
	color := colors[Mod(sum, colors.Length) + 1], images := []
	input := Buffer(24, 0), NumPut("uint", 1, input)
	module := DllCall("LoadLibraryW", "str", "gdiplus", "ptr")
	if DllCall("gdiplus\GdiplusStartup", "ptr*", &token := 0, "ptr", input, "ptr", 0)
		throw CompileError("The default icon can't be drawn.", 0x42)
	try
		for size in small ? [16, 20, 24, 32, 48] : [16, 20, 24, 32, 48, 64, 256]
			images.Push({ Size: size, Bits: Draw(size) })
	finally
		DllCall("gdiplus\GdiplusShutdown", "ptr", token)
	return IconFile(images)

	Draw(size) {
		bits := Buffer(size * size * 4, 0)
		DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", size, "int", size, "int", size * 4, "int", 0x26200A, "ptr", bits, "ptr*", &bitmap := 0)
		DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bitmap, "ptr*", &g := 0)
		DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4), DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", 4)
		DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
		; Rounded square
		edge := size < 32 ? 0 : size / 24, w := size - 2 * edge, r := size / 2.6
		DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &path := 0)
		for corner in [[edge, edge, 180], [edge + w - r, edge, 270], [edge + w - r, edge + w - r, 0], [edge, edge + w - r, 90]]
			DllCall("gdiplus\GdipAddPathArc", "ptr", path, "float", corner[1], "float", corner[2], "float", r, "float", r, "float", corner[3], "float", 90)
		DllCall("gdiplus\GdipClosePathFigure", "ptr", path)
		DllCall("gdiplus\GdipCreateSolidFill", "uint", color, "ptr*", &brush := 0)
		DllCall("gdiplus\GdipFillPath", "ptr", g, "ptr", brush, "ptr", path)
		; The outline of the letter, centered by its own bounds
		DllCall("gdiplus\GdipResetPath", "ptr", path)
		DllCall("gdiplus\GdipCreateFontFamilyFromName", "str", "Segoe UI", "ptr", 0, "ptr*", &family := 0)
		if !family
			DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "ptr*", &family)
		rect := Buffer(16, 0)
		DllCall("gdiplus\GdipAddPathString", "ptr", path, "wstr", letter, "int", -1, "ptr", family, "int", 1, "float", size * 0.72, "ptr", rect, "ptr", 0)
		DllCall("gdiplus\GdipGetPathWorldBounds", "ptr", path, "ptr", rect, "ptr", 0, "ptr", 0)
		x := NumGet(rect, "float"), y := NumGet(rect, 4, "float"), lw := NumGet(rect, 8, "float"), lh := NumGet(rect, 12, "float")
		DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", g, "float", (size - lw) / 2 - x, "float", (size - lh) / 2 - y, "int", 0)
		DllCall("gdiplus\GdipSetSolidFillColor", "ptr", brush, "uint", 0xFFFFFFFF)
		DllCall("gdiplus\GdipFillPath", "ptr", g, "ptr", brush, "ptr", path)
		DllCall("gdiplus\GdipDeletePath", "ptr", path), DllCall("gdiplus\GdipDeleteBrush", "ptr", brush), DllCall("gdiplus\GdipDeleteFontFamily", "ptr", family)
		DllCall("gdiplus\GdipDeleteGraphics", "ptr", g)
		if size = 256 { ; Large images are PNG files.
			clsid := Buffer(16), file := A_Temp "\~Compile~" ProcessExist() "~" A_TickCount ".png"
			DllCall("ole32\CLSIDFromString", "wstr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", clsid)
			if !DllCall("gdiplus\GdipSaveImageToFile", "ptr", bitmap, "wstr", file, "ptr", clsid, "ptr", 0)
				bits := FileRead(file, "RAW"), FileDelete(file)
		}
		DllCall("gdiplus\GdipDisposeImage", "ptr", bitmap)
		return bits
	}
}

; state: 1 suspended (grey), 2 paused (two bars in the corner), 3 both
StateIcon(ico, state) {
	images := []
	for size in [16, 20, 24, 32, 48]
		if bits := IconPixels(ico, size) {
			if state & 1
				Grey(bits)
			if state & 2
				Bars(bits, size)
			images.Push({ Size: size, Bits: bits })
		}
	return images.Length ? IconFile(images) : ico

	Grey(bits) {
		loop bits.Size // 4 {
			p := NumGet(bits, o := (A_Index - 1) * 4, "uint")
			y := ((p >> 16 & 255) * 77 + (p >> 8 & 255) * 151 + (p & 255) * 28) >> 8
			NumPut("uint", p & 0xFF000000 | y << 16 | y << 8 | y, bits, o)
		}
	}
	Bars(bits, size) {
		s := size * 10 // 16, u := Max(1, size // 16), bar := Max(2, size // 8)
		Rect(size - s, size - s, s, s, 0xFFFFFFFF), Rect(size - s + u, size - s + u, s - 2 * u, s - 2 * u, 0xFFC42B1C)
		top := size - s + 2 * u, h := s - 4 * u, gap := Max(1, size // 12), left := size - s + (s - 2 * bar - gap) // 2
		Rect(left, top, bar, h, 0xFFFFFFFF), Rect(left + bar + gap, top, bar, h, 0xFFFFFFFF)
		Rect(x, y, w, h, color) {
			loop h {
				row := (y + A_Index - 1) * size
				loop w
					NumPut("uint", color, bits, (row + x + A_Index - 1) * 4)
			}
		}
	}
}

; The pixels of an icon file (Buffer) at a size, or "".  It is drawn on black and on white, so that all kinds of icons get
; their transparency.
IconPixels(ico, size) {
	count := NumGet(ico, 4, "ushort"), best := 0, bestSize := 0
	loop count {
		w := NumGet(ico, 6 + (A_Index - 1) * 16, "uchar") || 256, depth := NumGet(ico, 12 + (A_Index - 1) * 16, "ushort")
		rank := (w >= size ? 10000 - w : w) * 64 + Min(depth, 32) ; the next larger one, else the largest
		if rank > bestSize
			best := A_Index, bestSize := rank
	}
	if !best
		return ""
	e := 6 + (best - 1) * 16, offset := NumGet(ico, e + 12, "uint"), length := NumGet(ico, e + 8, "uint")
	if offset + length > ico.Size
		return ""
	if !icon := DllCall("CreateIconFromResourceEx", "ptr", ico.Ptr + offset, "uint", length, "int", 1, "uint", 0x30000, "int", size, "int", size, "uint", 0, "ptr")
		return ""
	canvas_ := Canvas(size), images := []
	for byte in [0, 255] {
		canvas_.Fill(byte)
		DllCall("DrawIconEx", "ptr", canvas_.dc, "int", 0, "int", 0, "ptr", icon, "int", size, "int", size, "uint", 0, "ptr", 0, "uint", 3)
		images.Push(canvas_.Copy())
	}
	DllCall("DestroyIcon", "ptr", icon)
	loop size * size {
		b := NumGet(images[1], o := (A_Index - 1) * 4, "uint"), w := NumGet(images[2], o, "uint")
		if a := Max(0, 255 - ((w >> 8 & 255) - (b >> 8 & 255)))
			b := Min(255, (b >> 16 & 255) * 255 // a) << 16 | Min(255, (b >> 8 & 255) * 255 // a) << 8 | Min(255, (b & 255) * 255 // a)
		NumPut("uint", a << 24 | (a ? b & 0xFFFFFF : 0), images[1], o)
	}
	return images[1]
}

; An .ico file (Buffer) of images.
IconFile(images) {
	total := 6 + images.Length * 16
	for i in images
		total += i.Bits.Size = i.Size ** 2 * 4 ? 40 + i.Bits.Size + (i.Size + 31) // 32 * 4 * i.Size : i.Bits.Size ; else a PNG file
	ico := Buffer(total, 0), NumPut("ushort", 0, "ushort", 1, "ushort", images.Length, ico), at := 6 + images.Length * 16
	for i in images {
		size := i.Size, png := i.Bits.Size != size * size * 4, mask := (size + 31) // 32 * 4 * size, length := png ? i.Bits.Size : 40 + i.Bits.Size + mask
		NumPut("uchar", size & 255, "uchar", size & 255, "ushort", 0, "ushort", 1, "ushort", 32, "uint", length, "uint", at, ico, 6 + (A_Index - 1) * 16)
		if png {
			DllCall("RtlMoveMemory", "ptr", ico.Ptr + at, "ptr", i.Bits, "uptr", length), at += length
			continue
		}
		NumPut("uint", 40, "int", size, "int", size * 2, "ushort", 1, "ushort", 32, "uint", 0, "uint", i.Bits.Size, ico, at)
		loop size ; From bottom to top
			DllCall("RtlMoveMemory", "ptr", ico.Ptr + at + 40 + (size - A_Index) * size * 4, "ptr", i.Bits.Ptr + (A_Index - 1) * size * 4, "uptr", size * 4)
		loop size * size ; The mask: transparent pixels, for drawing without alpha
			if NumGet(i.Bits, (A_Index - 1) * 4 + 3, "uchar") < 128 {
				x := Mod(A_Index - 1, size), y := size - 1 - (A_Index - 1) // size, p := at + 40 + i.Bits.Size + y * ((size + 31) // 32 * 4) + (x >> 3)
				NumPut("uchar", NumGet(ico, p, "uchar") | 0x80 >> (x & 7), ico, p)
			}
		at += length
	}
	return ico
}
