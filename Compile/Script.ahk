; Reading a script: comments are removed, #Include files are inserted, and FileInstall and directives are collected.

class ScriptReader {
	; job: see Core.ahk.  .Text is the result, .Directives an Array of {Cmd, Prior (line before it), Install}.
	__New(job, file, autoInclude := true) {
		this.Job := job, this.Vars := job.Vars, this.Major := job.BaseFile.Major
		this.Comment := ";", this.Escape := "``", this.Lines := [], this.Requires := [], this.Directives := [], this.Prior := ""
		this.Files := Map(), this.Files.CaseSense := false, this.Files[file] := true
		SplitPath(file, , &dir), this.Dir := dir
		oldDir := A_WorkingDir
		try {
			SetWorkingDir(dir)
			this.Lines.Push("; <COMPILER: v" job.Version ">")
			this.Read(file, true)
			if autoInclude
				this.AutoInclude(file)
		} finally
			SetWorkingDir(oldDir)
		this.Text := Join(this.Lines, "`n")
	}
	Add(line) => this.Lines.Push(line)
	; Lines outside of continuation sections, which may need a change after the directives were carried out.
	CleanNames() {
		for i in this.Requires
			this.Lines[i] := CleanRequires(this.Lines[i])
		this.Text := Join(this.Lines, "`n")
	}

	Read(file, first := false, optional := false) {
		job := this.Job, vars := this.Vars, oldLineFile := vars.Get("A_LineFile", ""), oldDir := A_WorkingDir
		if !FileExist(file) {
			if optional
				return
			throw CompileError((first ? "Script" : "#Include") " file cannot be opened.", 0x32, file)
		}
		try text := ReadText(file, job.CodePage)
		catch as e
			throw CompileError((first ? "Script" : "#Include") " file cannot be opened.", 0x32, file "`n" e.Message)
		SplitPath(file, , &dir)
		vars["A_LineFile"] := file
		if this.Major != 1
			SetWorkingDir(dir)
		try
			this.ReadLines(text, first)
		finally
			vars["A_LineFile"] := oldLineFile, SetWorkingDir(oldDir)
	}

	ReadLines(text, first) {
		job := this.Job, inComment := 0, inSection := false, ignoring := false, v1 := this.Major = 1
		text := RTrim(text, "`n") = "" ? "" : SubStr(text, -1) = "`n" ? SubStr(text, 1, -1) : text
		if text = ""
			return
		loop parse text, "`n" {
			raw := A_LoopField, line := Trim(raw)
			if inComment = 1 {
				if line ~= "^\*/" || !v1 && line ~= "\*/$"
					inComment := 0
				continue
			}
			if ignoring {
				ignoring := !StartsWith(line, this.Comment "@Ahk2Exe-IgnoreEnd")
				continue
			}
			if !inSection {
				if StartsWith(line, this.Comment) {
					line := SubStr(line, StrLen(this.Comment) + 1)
					if !StartsWith(line, "@Ahk2Exe-")
						continue
					line := SubStr(line, 10)
					if StartsWith(line, "IgnoreBegin")
						ignoring := true
					else if Trim(line) != "" && !(first && job.SkipLines.Has(A_Index))
						this.Directives.Push({ Cmd: RegExReplace(line, "\s+" RegExEscape(this.Comment) ".*$"), Prior: this.Prior, Install: false })
					continue
				}
				if line = ""
					continue
				if StartsWith(line, "/*") {
					if StartsWith(line, "/*@Ahk2Exe-Keep")
						inComment := 2
					else if v1 || !(line ~= "\*/$")
						inComment := 1
					continue
				}
				if inComment = 2 && StartsWith(line, "*/") {
					inComment := 0
					continue
				}
			}
			if StartsWith(line, "(") && !IsFakeSection(SubStr(line, 2))
				inSection := true
			else if StartsWith(line, ")")
				inSection := false
			this.Prior := line ; For %A_PriorLine% of a directive below it
			if inSection {
				this.Add(raw)
				continue
			}
			line := RegExReplace(line, "\s+" RegExEscape(this.Comment) ".*$")
			if RegExMatch(line, "i)^#Include(Again)?[ \t]*[, \t]\s*(.*)$", &m)
				this.Include(line, m[2], m[1] != "")
			else if line ~= "i)^FileInstall[(, \t]"
				this.Install(line, raw)
			else {
				if RegExMatch(line, "i)^#CommentFlag\s+(.+)$", &m)
					this.Comment := m[1]
				else if RegExMatch(line, "i)^#EscapeChar\s+(.+)$", &m)
					this.Escape := m[1]
				else if line ~= "i)^#DerefChar\s+(.+)$"
					throw CompileError("#DerefChar is not supported.", 0x21)
				else if line ~= "i)^#Delimiter\s+(.+)$"
					throw CompileError("#Delimiter is not supported.", 0x22)
				this.Add(line)
				if line ~= "i)^#Requires\s"
					this.Requires.Push(this.Lines.Length)
			}
		}
	}

	Include(line, name, again) {
		name := Trim(name, "`"'"), optional := false
		if RegExMatch(name, "i)\*i\s+?(.*)", &m)
			optional := true, name := Trim(m[1])
		if SubStr(name, 1, 1) = "*" { ; A script which is a resource of the program: left to the interpreter
			this.Add(line)
			return
		}
		if RegExMatch(name, "^<(.+)>$", &m) {
			file := this.Library(m[1])
			if file = "" {
				if optional
					return
				throw CompileError("Script library not found: " name, 0x32, "Searched in:`n" Join(this.LibraryDirs(), "`n"))
			}
		} else {
			file := Deref(name, this.Vars)
			if InStr(FileExist(file), "D") {
				SetWorkingDir(file)
				return
			}
		}
		file := FullPath(file)
		if this.Files.Has(file) && !again
			return
		this.Files[file] := true
		this.Read(file, , optional)
	}
	LibraryDirs() {
		SplitPath(this.Job.In, , &main), main := FullPath(main) ; this.Dir differs in a part which is embedded, see Product.ahk.
		dirs := [this.Dir "\Lib"], path := this.Job.BaseFile.Version ~= "^2\.1\b" ? EnvGet("AhkLibPath") : ""
		if main != this.Dir
			dirs.Push(main "\Lib")
		if path != "" { ; It replaces the default folders of v2.1.
			loop parse path, ";", " `t"
				if A_LoopField != ""
					dirs.Push(FullPath(Deref(A_LoopField, this.Vars)))
			return dirs
		}
		dirs.Push(A_MyDocuments "\AutoHotkey\Lib")
		if this.Job.Ahk != "" {
			dirs.Push(FullPath(this.Job.Ahk "\..\Lib"))
			if this.Job.BaseFile.IsH && (target := LinkTarget(FullPath(this.Job.Ahk "\..\Lib.lnk"))) != "" ; Searched by the interpreter
				dirs.Push(target)
		}
		; Lib.lnk beside the script: a script often has a copy of AutoHotkey in its folder, which finds it there.  The interpreter
		; which is used here is another one, so it is told where to search (see AutoInclude).
		if this.Job.BaseFile.IsH && (target := LinkTarget(main "\Lib.lnk")) != ""
			dirs.Push(target)
		return dirs
	}
	Library(name) {
		for dir in this.LibraryDirs()
			for n in InStr(name, "_") ? [name, SubStr(name, 1, InStr(name, "_") - 1)] : [name]
				if FileExist(dir "\" n ".ahk")
					return dir "\" n ".ahk"
		return ""
	}

	Install(line, raw) {
		if line ~= "^\w+\s+(:=|\+=|-=|\*=|/=|//=|\.=|\|=|&=|\^=|>>=|<<=)"
			return ; An assignment to a variable of this name.  As Ahk2Exe does, it is left out.
		e := this.Escape
		s := StrReplace(StrReplace(line, e e, Chr(3)), e ",", Chr(2)) ; So that "`," doesn't end the parameter
		if !RegExMatch(s, "i)^FileInstall[ \t]*[(, \t][ \t]*([^,]+?)[ \t]*(,|$)", &m) || m[1] ~= "[^``]%"
			throw CompileError("Invalid `"FileInstall`" syntax found. Note that the first parameter must not be specified using a continuation section.", 0x12, Trim(raw))
		name := StrReplace(StrReplace(m[1], e "%", "%"), e e, e)
		name := StrReplace(StrReplace(name, Chr(2), ","), Chr(3), e)
		this.Directives.Push({ Cmd: "AddResource *10 " Trim(StrReplace(name, ",", "``,"), "`"'"), Prior: Trim(raw), Install: true })
		this.Add(line)
	}

	; Lets the interpreter check the script.  AutoHotkey v1.1 and AutoHotkey_H (for #UseStdLib) also write which library files it uses.
	AutoInclude(file) {
		job := this.Job
		if job.Ahk = ""
			return
		job.Status("Checking the script...")
		old := EnvGet("AhkLibPath")
		if job.BaseFile.IsH && old = "" && LinkTarget(this.Dir "\Lib.lnk") != "" {
			dirs := this.LibraryDirs(), dirs.RemoveAt(1)
			EnvSet("AhkLibPath", Join(dirs, ";")), EnvSet("AHK2EXE_LIB", LinkTarget(this.Dir "\Lib.lnk")) ; The second one is for v2.0.
		}
		try
			out := job.TempFile("ilib"), result := job.Execute(Quote(job.Ahk) job.AhkSwitch " /iLib " Quote(out) " /ErrorStdOut " Quote(file), 0x51, this.Dir)
		finally
			if old = ""
				EnvSet("AhkLibPath")
			EnvSet("AHK2EXE_LIB")
		if result.Code = 2
			throw CompileError("The script contains syntax errors.", 0x11, result.Text)
		if result.Code
			throw CompileError("Call for `"" job.Ahk "`" has failed.`nError code is " result.Code, 0x51, result.Text)
		if result.Text != ""
			job.Report.Warning(Trim(result.Text, "`r`n "))
		if !FileExist(out) || FileGetSize(out) <= 3
			return
		if this.Major != 1 && !job.BaseFile.IsH { ; The functions must not be reached by the script's flow.  The random prefix prevents a warning.
			label := ""
			loop 4
				label .= Chr(Random(97, 122))
			this.Add(label "_This_and_next_line_added_by_Ahk2Exe:"), this.Add("Exit")
		} ; AutoHotkey_H runs the code of a library after that of the script, also if it isn't compiled.
		this.Read(out)
	}
}

LinkTarget(link) { ; The folder which a shortcut points to, or ""
	try if FileExist(link) && (FileGetShortcut(link, &target), InStr(FileExist(target), "D"))
		return target
	return ""
}
StartsWith(s, start) => SubStr(s, 1, StrLen(start)) = start ; Case-insensitive, like Ahk2Exe
; The text of a file with "`n" as line ends.
ReadText(file, codePage) => StrReplace(StrReplace(FileRead(file, codePage), "`r`n", "`n"), "`r", "`n")
Join(lines, by) {
	s := ""
	for line in lines
		s .= (A_Index > 1 ? by : "") line
	return s
}
IsFakeSection(options) { ; "(" can also start an expression.
	loop parse options, " `t"
		if !StartsWith(A_LoopField, "Join") && InStr(A_LoopField, ")")
			return true
	return false
}
RegExEscape(s) => RegExReplace(s, "[\\.*?+[{|()^$]", "\$0")

NameMap(from := "") { ; A Map which ignores case
	m := Map(), m.CaseSense := false
	if from
		for k, v in from
			m[k] := v
	return m
}

; Replaces %Name% with variables of the compilation (vars) and some built-in ones.  In directives, %Name~regex~new% also
; edits the value; "``~" is a literal ~ there.
Deref(text, vars, editing := false) {
	static builtIn := Map("A_AppData", A_AppData, "A_AppDataCommon", A_AppDataCommon, "A_ComputerName", A_ComputerName
		, "A_ComSpec", A_ComSpec, "A_Desktop", A_Desktop, "A_DesktopCommon", A_DesktopCommon, "A_MyDocuments", A_MyDocuments
		, "A_ProgramFiles", A_ProgramFiles, "A_Programs", A_Programs, "A_ProgramsCommon", A_ProgramsCommon, "A_Space", A_Space
		, "A_StartMenu", A_StartMenu, "A_StartMenuCommon", A_StartMenuCommon, "A_Startup", A_Startup, "A_StartupCommon", A_StartupCommon
		, "A_Tab", A_Tab, "A_Temp", A_Temp, "A_UserName", A_UserName, "A_WinDir", A_WinDir)
	static names := NameMap(builtIn)
	p := StrSplit(text, "%"), text := p.Length ? p[1] : "", n := 2
	while n < p.Length {
		part := p[n], regex := new := ""
		if editing {
			s := StrSplit(StrReplace(StrReplace(part, "````", Chr(2)), "``~", Chr(3)), "~", , 3)
			name := s.Length ? s[1] : "" ; "%%"
			if s.Length > 1
				regex := StrReplace(StrReplace(s[2], Chr(2), "``"), Chr(3), "~")
			if s.Length > 2
				new := StrReplace(StrReplace(s[3], Chr(2), "``"), Chr(3), "~")
		} else name := part
		if vars.Has(name) || names.Has(name) {
			value := vars.Has(name) ? vars[name] : names[name]
			if regex != ""
				try value := RegExReplace(value, regex, new) ; An invalid expression changes nothing.
			text .= value p[++n]
		} else text .= "%" part
		++n
	}
	return n = p.Length ? text "%" p[n] : text
}
