; Base files (what a compiled script is made from) and interpreters.

; Information about an AutoHotkey .exe, .dll or .bin, or "" if it isn't one (or older than v1.1).
BaseInfo(path) {
	static cache := Map()
	SplitPath(path, , , &ext)
	if !FileExist(path) || InStr(FileExist(path), "D")
		return ""
	path := FullPath(path), key := path "|" FileGetTime(path) "|" FileGetSize(path)
	if cache.Has(key)
		return cache[key]
	return cache[key] := ReadBaseInfo(path, StrLower(ext))
}
ReadBaseInfo(path, ext) {
	try number := FileGetVersion(path)
	catch
		return ""
	n := StrSplit(number ".0.0.0", ".")
	if n[1] < 1 || n[1] = 1 && n[2] < 1
		return ""
	try data := FileRead(path, "RAW")
	catch
		return ""
	if data.Size < 64 || (pe := NumGet(data, 60, "uint")) + 6 > data.Size
		return ""
	switch NumGet(data, pe + 4, "ushort") {
	case 0x8664: bits := 64
	case 0x14C: bits := 32
	default: return ""
	}
	version := VersionField(path, "FileVersion"), description := VersionField(path, "FileDescription")
	if version = ""
		return ""
	unicode := RegExMatch(StrGet(data, -(data.Size // 2), "UTF-16"), "MsgBox\x00") > 0
		|| data.Size > 1 && RegExMatch(StrGet(data.Ptr + 1, -((data.Size - 1) // 2), "UTF-16"), "MsgBox\x00") > 0
	isH := version ~= "^2\..*[+-]H\d" || description ~= "^AutoHotkey_H"
	SplitPath(path, &name)
	type := bits = 64 ? "U64" : unicode ? "U32" : "A32"
	return { Path: path, Version: version, Major: Integer(SubStr(version, 1, 1)), Bits: bits, Unicode: unicode, Type: type
		, Kind: ext = "dll" ? "dll" : ext = "exe" ? "exe" : "bin", IsH: isH
		, CanNative: RegExMatch(StrGet(data, -data.Size, "CP28591"), "native: bound ") > 0 ; Older versions don't contain what runs native code.
		, Description: description, Label: "v" version " " type " " (name = "AutoHotkeySC.bin" ? "(Default) bin" : name) }
}
VersionField(path, field) {
	if !size := DllCall("version\GetFileVersionInfoSizeW", "str", path, "ptr", 0, "uint")
		return ""
	info := Buffer(size, 0)
	if !DllCall("version\GetFileVersionInfoW", "str", path, "uint", 0, "uint", size, "ptr", info)
		|| !DllCall("version\VerQueryValueW", "ptr", info, "str", "\VarFileInfo\Translation", "ptr*", &p := 0, "uint*", 0)
		return ""
	id := Format("{:04X}{:04X}", NumGet(p, "ushort"), NumGet(p, 2, "ushort"))
	return DllCall("version\VerQueryValueW", "ptr", info, "str", "\StringFileInfo\" id "\" field, "ptr*", &p := 0, "uint*", &n := 0) && n
		? StrGet(p) : ""
}

; Whether the exe can have a script added (older ones can only run scripts, or need a .bin).
IsBase(info) {
	if info.Kind != "exe"
		return info.Kind = "bin" || info.IsH
	if !InStr(info.Description, "AutoHotkey")
		return false
	v := StrSplit(info.Version, [".", "-"]), v.Length := 3, v.Default := ""
	return v[1] = 1 && v[2] = 1 && IsInteger(v[3]) && v[3] >= 34
		|| v[1] >= 2 && (v[2] > 0 || IsInteger(v[3]) || StrCompare(v[3], "a135") >= 0)
}

; All base files in and around the program's folder (dir); a default AutoHotkeySC.bin comes first.
; FindBases.Interpreters is a Map of version and type to the path of the .exe.
FindBases(dir := CompilerDir()) {
	list := [], seen := Map(), seen.CaseSense := false, labels := Map(), interpreters := Map()
	Add(pattern, mode, excludeDefault := true) {
		loop files pattern, mode {
			if !(A_LoopFileName ~= "i)\.bin$|^AutoHotkey.+\.(exe|dll)$") || A_LoopFileName ~= "i)_UIA\.exe$|V[12]\.exe$"
				|| excludeDefault && A_LoopFileName = "AutoHotkeySC.bin" || seen.Has(A_LoopFileFullPath)
				continue
			seen[A_LoopFileFullPath] := true
			if !IsObject(info := BaseInfo(A_LoopFileFullPath))
				continue
			if info.Kind = "exe" && !interpreters.Has(info.Version info.Type)
				interpreters[info.Version info.Type] := info.Path
			if IsBase(info) && !labels.Has(info.Label)
				labels[info.Label] := true, list.Push(info)
		}
	}
	compiler := FullPath(dir "\..\Compiler"), parent := FullPath(dir "\..")
	for d in dir = compiler ? [dir] : [dir, compiler]
		Add(d "\AutoHotkeySC.bin", "F", false)
	for d in dir = compiler ? [dir] : [dir, compiler]
		Add(d "\*", "R")
	Add(parent "\*", "F")
	loop files parent "\*", "D"
		if A_LoopFileName ~= "i)^AutoHotkey|^v|^bin"
			Add(A_LoopFileFullPath "\*", "R")
	FindBases.Interpreters := interpreters
	; Without a default file, the first one has this program's own version, 64-bit if possible, and is a .bin if possible
	; (its code has no "AutoHotkey", see Product.ahk).
	SplitPath(list.Length ? list[1].Path : "", &first)
	if list.Length && first != "AutoHotkeySC.bin"
		for bits in A_Is64bitOS ? [64, 32] : [32]
			for kind in ["bin", "exe"]
				for i, info in list
					if info.Kind = kind && info.Bits = bits && info.Version = A_AhkVersion {
						list.InsertAt(1, list.RemoveAt(i))
						return list
					}
	return list
}

; The interpreter which checks the script and runs "Obey" directives: it should have the version of the base file.
FindInterpreter(base) {
	if !FindBases.HasOwnProp("Interpreters")
		FindBases()
	all := FindBases.Interpreters, SplitPath(base.Path, , &dir)
	if base.IsH {
		if IsObject(info := BaseInfo(dir "\AutoHotkey" base.Bits ".exe")) && info.IsH && info.Version = base.Version
			return info.Path
		if base.Kind = "exe" ; It is one itself.
			return base.Path
	}
	if all.Has(base.Version base.Type)
		return all[base.Version base.Type]
	found := ""
	for key, path in all
		if SubStr(key, 1, 1) = base.Major && (!base.IsH || BaseInfo(path).IsH && BaseInfo(path).Type = base.Type)
			found := path
	if found = "" && base.Kind = "exe"
		found := base.Path
	return found
}
; An interpreter with exactly the version and bitness of the base file, which native code needs.
FindExactInterpreter(base, ahk) {
	if base.Kind = "exe" ; The base file is one itself.  Another one of the same version may be the official one, without native code.
		return base.Path
	for path in [ahk, FindInterpreter(base)]
		if path != "" && IsObject(info := BaseInfo(path)) && info.Kind = "exe" && info.Version = base.Version && info.Bits = base.Bits
			return info.Path
	return ""
}
