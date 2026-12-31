; Carrying out the directives (";@Ahk2Exe-Name parameters") of a script.  Each method is one directive; its parameters
; are checked against the number of the method's parameters.

RunDirectives(job, list) {
	i := 0
	while ++i <= list.Length {
		d := list[i], job.Vars["A_PriorLine"] := d.Prior, cmd := d.Cmd
		while i < list.Length && RegExMatch(next := Deref(list[i + 1].Cmd, job.Vars, true), "i)^(Cont|Nop)( |$)", &m) {
			if m[1] = "Cont"
				cmd .= SubStr(next, 6)
			i++
		}
		job.Status("Processing directive: " (d.Install ? d.Prior : cmd))
		cmd := Deref(cmd, job.Vars, true)
		if !RegExMatch(cmd, "s)^(\w+)(?:\s+(.+))?$", &m)
			throw CompileError("Invalid directive.", 0x63, cmd)
		name := m[1], args := DirectiveArgs(m[2])
		if name ~= "i)^(Base|Bin|Cont|Nop|IgnoreEnd)$" ; Base and Bin are used before the compilation starts (Core.ahk).
			continue
		if !HasMethod(Directives, name) || name ~= "^_|_$" || name = "Call" || ObjHasOwnProp(Any.Prototype, name) || ObjHasOwnProp(Object.Prototype, name)
			throw CompileError("Invalid directive.", 0x63, cmd)
		method := Directives.%name%
		; The parameters "this", job and d come first.
		if method.MinParams - 3 > args.Length || !method.IsVariadic && args.Length > method.MaxParams - 3
			throw CompileError("Wrongly formatted directive.", 0x64, cmd)
		job.Cmd := cmd
		method(Directives, job, d, args*)
	}
}
DirectiveArgs(text) {
	args := []
	if text != ""
		loop parse StrReplace(text, "``,", "`n"), ",", " `t" {
			s := StrReplace(A_LoopField, "`n", ",")
			s := StrReplace(StrReplace(StrReplace(s, "``n", "`n"), "``r", "`r"), "``t", "`t")
			args.Push(StrReplace(s, "````", "``"))
		}
	return args
}
WrongDirective(job) => CompileError("Wrongly formatted directive.", 0x64, job.Cmd)

; Changes the manifest of the base file.  Empty parameters leave it as it is.
UpdateManifest(job, admin, name := "", version := "", uiAccess := "") {
	xml := ComObject("Msxml2.DOMDocument"), xml.async := false
	xml.setProperty("SelectionLanguage", "XPath")
	xml.setProperty("SelectionNamespaces", "xmlns:v1='urn:schemas-microsoft-com:asm.v1' xmlns:v3='urn:schemas-microsoft-com:asm.v3'")
	if !xml.load("res://" job.Tmp "/#24/#1")
		throw CompileError("The manifest of the base file cannot be read.", 0x31, job.Cmd)
	identity := xml.selectSingleNode("/v1:assembly/v1:assemblyIdentity")
	level := xml.selectSingleNode("/v1:assembly/v3:trustInfo/v3:security/v3:requestedPrivileges/v3:requestedExecutionLevel")
	if !identity || !level
		throw CompileError("The manifest of the base file cannot be changed.", 0x31, job.Cmd)
	if version != ""
		identity.setAttribute("version", version)
	if name != ""
		identity.setAttribute("name", name)
	if admin = 1 || admin = 2
		level.setAttribute("level", admin = 1 ? "requireAdministrator" : "highestAvailable")
	if uiAccess
		level.setAttribute("uiAccess", "true")
	job.Resources.Set(24, 1, 1033, Utf8(RTrim(xml.xml, "`r`n")))
}

class Directives {
	static ConsoleApp(job, d) => job.Console := true
	static Debug(job, d, txt*) => job.Warn("Debug: " Join(txt, ", "))
	static ExeName(job, d, name) {
		if job.Opt.OutSet
			return
		SplitPath(job.Out, , &dir, &ext), SplitPath(name, , &newDir, , &newName)
		job.Out := FullPath((newDir = "" ? dir : newDir) "\" (newName = "" ? RegExReplace(job.Out, ".*\\|\.[^.]*$") : newName) "." ext)
	}
	static Let(job, d, txt*) {
		for t in txt {
			s := StrSplit(t, "=", "`t ", 2)
			if s.Length != 2
				throw WrongDirective(job)
			job.Vars[(s[1] ~= "i)^U_" ? "" : "U_") s[1]] := s[2]
		}
	}
	static Obey(job, d, name, txt, extra := 0) {
		if !(extra ~= "^[0-9]$")
			throw WrongDirective(job)
		if job.Ahk = ""
			return
		file := job.TempFile("Obey"), code := (txt ~= "^=" ? name (job.BaseFile.Major = 1 ? ":" : ":") : "") txt
		loop extra + 1
			code .= "`nFileOpen(`"" file A_Index - 1 "`",`"W`",`"UTF-8`").Write(" name (A_Index = 1 ? "" : A_Index - 1) ")"
		FileAppend(code, file, "UTF-8")
		result := job.Execute(Quote(job.Ahk) job.AhkSwitch " /ErrorStdOut " Quote(file), 0x68)
		if result.Code
			throw CompileError("'Obey' directive cannot be executed.", 0x68, job.Cmd "`n" result.Text)
		loop extra + 1 {
			n := A_Index - 1, value := ""
			try value := FileRead(file n, "UTF-8"), FileDelete(file n)
			job.Vars[(name ~= "i)^U_" ? "" : "U_") name (n || "")] := value
		}
		try FileDelete(file)
	}
	static PostExec(job, d, txt, when := "", dir := "", hidden := 0, ignore := 0) {
		if !(when ~= "^[012]?$" && hidden ~= "^[01]?$" && ignore ~= "^[01]?$")
			throw WrongDirective(job)
		job.PostExec.Push({ Cmd: txt, When: when, Dir: dir, Hidden: hidden = 1, Ignore: ignore = 1 })
	}
	static ResourceID(job, d, id) { ; AutoHotkey_H always looks in the same place.
		if !job.IdSet && !job.BaseFile.IsH && !job.Embedded
			job.ResourceID := id
	}
	static Native(job, d, on := 1) {
		if !(on ~= "^[01]$")
			throw WrongDirective(job)
		if !job.Opt.NativeSet
			job.Native := on = 1, job.NativeAsked := on = 1
	}
	; Files with scripts which the program runs in threads or by ahkExec, such as NewThread(FileRead("worker.ahk")): they get native code
	; too.  file can contain * and ?; mode: R = also in subfolders.
	; These are for AutoHotkey_H, so that a script can be compiled for both.
	static NativeThread(job, d, *) => ""
	static AllowDynamicCode(job, d, on := 1) => Directives.NoEffect_(job, on, "AllowDynamicCode")
	static AllowCompiledLib(job, d, on := 1) => Directives.NoEffect_(job, on, "AllowCompiledLib")
	static AllowFiles(job, d, on := 1) => Directives.NoEffect_(job, on, "AllowFiles")
	static AllowScript(job, d, on := 1) => Directives.NoEffect_(job, on, "AllowScript")
	static RemoveLibraries(job, d, *) => ""
	static NoEffect_(job, on, name) => Directives.Bool_(job, on) || name = "AllowScript" ? "" : job.Warn("The directive '" name "' is for AutoHotkey_H and has no effect here.")
	static Bool_(job, on) {
		if !(on ~= "^[01]$")
			throw WrongDirective(job)
		return on = 1
	}
	static OutputPreproc(job, d, file) => job.Preproc := FullPath(file)

	static Set(job, d, name, txt) => job.Info[name] := txt
	static SetCompanyName(job, d, txt) => job.Info["CompanyName"] := txt
	static SetCopyright(job, d, txt) => job.Info["LegalCopyright"] := txt
	static SetDescription(job, d, txt) => job.Info["FileDescription"] := txt
	static SetFileVersion(job, d, txt) => job.Info["FileVersion"] := txt
	static SetInternalName(job, d, txt) => job.Info["InternalName"] := txt
	static SetLanguage(job, d, txt) => job.Info["Language"] := txt
	static SetLegalTrademarks(job, d, txt) => job.Info["LegalTrademarks"] := txt
	static SetName(job, d, txt) => job.Info["InternalName"] := job.Info["ProductName"] := txt
	static SetOrigFilename(job, d, txt) => job.Info["OriginalFilename"] := txt
	static SetProductName(job, d, txt) => job.Info["ProductName"] := txt
	static SetProductVersion(job, d, txt) => job.Info["ProductVersion"] := txt
	static SetVersion(job, d, txt) => job.Info["FileVersion"] := job.Info["ProductVersion"] := txt
	static SetMainIcon(job, d, file := "") {
		if !job.Opt.IconSet
			job.Icon := file
	}

	static UpdateManifest(job, d, admin, name := "", version := "", uiAccess := "") {
		job.ManifestArgs := [admin, name, version, uiAccess]
		UpdateManifest(job, job.ManifestArgs*)
	}
	static KeepNames(job, d, on := 1) { ; Whether the program keeps the names of AutoHotkey (see Product.ahk).
		if !(on ~= "^[01]$")
			throw WrongDirective(job)
		job.KeepNames := on = 1
	}
	static UseResourceLang(job, d, language) {
		if !IsInteger(language) || language < 0 || language > 0xFFFF
			throw CompileError("Resource language must be an integer between 0 and 0xFFFF.", 0x65, job.Cmd)
		job.Language := Integer(language)
	}

	static AddResource(job, d, source, name := "", compress := "") {
		type := "", what := d.Install ? d.Prior : job.Cmd
		if RegExMatch(source, "^\*(\w+)\s+(.+)$", &m)
			type := m[1], source := m[2]
		if !FileExist(source)
			throw CompileError("The resource file does not exist.", 0x36, what)
		file := FullPath(source), SplitPath(file, &fileName, &dir, &ext), defaultName := name = ""
		name := StrUpper(!defaultName ? name : d.Install ? source : fileName)
		if type = ""
			switch ext, false {
			case "bmp", "dib": type := 2
			case "ico": type := 14
			case "cur": throw CompileError("Adding cursors is not supported.", 0x27, job.Cmd)
			case "htm", "html", "mht": type := 23
			case "manifest": type := 24, name := defaultName ? 1 : name
			default: type := 10
			}
		if type = 14 {
			if !job.Resources.SetIcon(file, IsInteger(name) ? Integer(name) : 0)
				throw CompileError("The icon cannot be read.", 0x42, what)
			return
		}
		type := ResourceId(type, false), name := ResourceId(name)
		if type is Integer && (type = 4 || type = 5 || type = 6 || type = 9 || type = 23 || type = 24) ; Text
			data := Utf8(Deref(FileRead(file, job.CodePage), job.Vars, true))
		else if ext = "ahk" && type = 10 && !d.Install {
			text := this.EmbeddedScript(job, file, dir)
			data := Utf8(text)
		} else {
			try data := FileRead(file, "RAW")
			catch
				throw CompileError("The resource cannot be added.", 0x46, what)
		}
		if type = 2 { ; Without the header of the file
			if data.Size < 14
				throw CompileError("Impossible BMP file.", 0x66, job.Cmd)
			data := { Ptr: data.Ptr + 14, Size: data.Size - 14, Owner: data }
		}
		if type = 24 && name = 1
			job.ManifestAdded := true
		job.Resources.Set(type, name, job.Language, data, what)
	}
	; A script used with #Include *NAME can have directives of its own.
	static EmbeddedScript(job, file, dir, check := true) {
		old := Map(), prior := job.Vars["A_PriorLine"], cmd := job.Cmd, icon := job.Icon, skip := job.SkipLines, oldDir := A_WorkingDir, language := job.Language, embedded := job.Embedded
		for name in ["A_ScriptFullPath", "A_ScriptName", "A_ScriptDir"]
			old[name] := job.Vars[name]
		SplitPath(file, &fileName)
		job.Vars["A_ScriptFullPath"] := file, job.Vars["A_ScriptName"] := fileName, job.Vars["A_ScriptDir"] := dir, job.SkipLines := Map(), job.Language := 0x409, job.Embedded := true
		try {
			SetWorkingDir(dir)
			script := ScriptReader(job, file, check)
			job.Texts .= script.Text "`n"
			RunDirectives(job, script.Directives)
		} finally {
			SetWorkingDir(oldDir)
			for name, value in old
				job.Vars[name] := value
			job.Vars["A_PriorLine"] := prior, job.Cmd := cmd, job.Icon := icon, job.SkipLines := skip, job.Language := language, job.Embedded := embedded
		}
		return script.Text
	}
}
