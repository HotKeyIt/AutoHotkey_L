; Saved options and window data: HKCU\Software\AutoHotkey\CompileNative, with the names Ahk2Exe uses where it has the same
; option. A value which was never saved here is taken from Ahk2Exe's key, which is only read.
; Environment variables for tests: COMPILE_SETTINGS_KEY replaces the key (Ahk2Exe's isn't read then) and
; COMPILE_SETTINGS_OLDKEY Ahk2Exe's.

class Settings {
	static Key => EnvGet("COMPILE_SETTINGS_KEY") || "HKCU\Software\AutoHotkey\CompileNative"
	static OldKey => EnvGet("COMPILE_SETTINGS_KEY") = "" ? "HKCU\Software\AutoHotkey\Ahk2Exe" : EnvGet("COMPILE_SETTINGS_OLDKEY")

	static Read(name, default := "") {
		try return RegRead(Settings.Key, name)
		if Settings.OldKey != ""
			try return RegRead(Settings.OldKey, name)
		return default
	}
	static ReadBool(name) => Settings.Read(name) = "1"
	; Returns false if the registry can't be written.
	static Write(name, value, type := "REG_SZ") {
		try RegWrite(value, type, Settings.Key, name)
		catch
			return false
		return true
	}

	static ReadPack() { ; 0 none, 1 MPRESS, 2 UPX. Old versions of Ahk2Exe saved -1 for UPX.
		value := Settings.Read("LastUseMPRESS")
		return value = "1" || value = "2" ? Integer(value) : value = "-1" ? 2 : 0
	}
	static ReadFile(name) { ; "" if the file doesn't exist any more.
		path := Settings.Read(name)
		return path != "" && FileExist(path) ? path : ""
	}

	; The entries of the resource ID list; the first one is the default.
	static DefaultResources => ["(default)", "#1", "#2", "(reset list)"]
	static ReadResources() {
		list := []
		for id in StrSplit(Settings.Read("LastResource"), "|")
			if id != ""
				list.Push(id)
		return list.Length ? list : Settings.DefaultResources
	}

	; The program information (see CompileWindow.ProductFields) of a script, an empty Array if there is none.
	static ReadProduct(script) {
		try text := RegRead(Settings.Key "\Programs", script)
		return IsSet(text) ? StrSplit(text, "`n", "`r") : []
	}
	static WriteProduct(script, values) {
		text := ""
		for value in values
			text .= (A_Index > 1 ? "`n" : "") value
		try
			if Trim(text, "`n") != ""
				RegWrite(text, "REG_SZ", Settings.Key "\Programs", script)
			else if Settings.ReadProduct(script).Length
				RegDelete(Settings.Key "\Programs", script)
	}

	static ReadRecent() {
		list := []
		for path in StrSplit(Settings.Read("Recent"), "`n", "`r")
			if path != ""
				list.Push(path)
		return list
	}
	static WriteRecent(list) {
		text := ""
		for path in list
			text .= (A_Index > 1 ? "`n" : "") path
		return Settings.Write("Recent", text, "REG_MULTI_SZ")
	}
}

; Fills the options which weren't given explicitly (opt.IconSet, PackSet...).
LoadSettings(opt) {
	if opt.Icon = "" && !opt.IconSet
		opt.Icon := Settings.ReadFile("LastIcon")
	if opt.BaseFile = "" && !opt.BaseSet
		opt.BaseFile := Settings.ReadFile("LastBinFile")
	if !opt.HasOwnProp("PackSet")
		opt.Pack := Settings.ReadPack()
	if !opt.HasOwnProp("ZipSet") && !opt.HasOwnProp("EncryptSet") {
		opt.Zip := Settings.ReadBool("LastUseCompression")
		opt.Encrypt := opt.Zip && Settings.ReadBool("LastUseEncrypt")
	}
	if !opt.NativeSet
		opt.Native := Settings.ReadBool("LastUseNative")
	if !opt.KeepNamesSet
		opt.KeepNames := Settings.ReadBool("LastKeepNames")
}

; Saves the options as defaults, except for the password. An opt.BaseFile of "" keeps the saved one. Returns false if the
; registry can't be written.
SaveSettings(opt) {
	ok := Settings.Write("LastIcon", opt.Icon) && Settings.Write("LastUseMPRESS", opt.Pack ? opt.Pack : 0)
		&& Settings.Write("LastUseCompression", opt.Zip ? 1 : 0) && Settings.Write("LastUseEncrypt", opt.Encrypt ? 1 : 0)
		&& Settings.Write("LastUseNative", opt.Native ? 1 : 0) && Settings.Write("LastKeepNames", opt.KeepNames ? 1 : 0)
	if opt.BaseFile != ""
		ok := Settings.Write("LastBinFile", opt.BaseFile) && ok
	return ok
}
