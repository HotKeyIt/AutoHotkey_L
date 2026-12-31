; Compile - compiles AutoHotkey scripts to programs.  See README.md.
;@Ahk2Exe-Base            %A_ScriptDir%\..\bin\AutoHotkey64.exe
;@Ahk2Exe-SetName         Compile
;@Ahk2Exe-SetDescription  AutoHotkey Script Compiler (native code)
;@Ahk2Exe-SetCopyright    Copyright (c) since 2004
;@Ahk2Exe-SetCompanyName  AutoHotkey
;@Ahk2Exe-SetOrigFilename Compile.ahk
;@Ahk2Exe-SetVersion      %A_AhkVersion%
;@Ahk2Exe-SetMainIcon     ..\Compiler\Ahk2Exe.ico
;@Ahk2Exe-KeepNames
;@Ahk2Exe-Native
;@Ahk2Exe-AddResource    *10 ..\tools\clang\clang.lzms, CLANG
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
#Warn All, StdOut
#Warn LocalSameAsGlobal, Off
#Include Core.ahk
#Include Settings.ahk
#Include Window.ahk

Main()

Main() {
	if A_Args.Length = 3 && A_Args[1] = "/cc" ; A helper which runs the C++ compiler, see NativeLib.ahk
		Clang.Help(A_Args[2], A_Args[3])
	report := ConsoleReport()
	Crash(e, *) => (report.Error("Error: " e.Message (e.HasOwnProp("Stack") ? "`n" e.Stack : "")), ExitApp(1))
	OnError(Crash)
	SetWorkingDir(A_InitialWorkingDir) ; Relative paths on the command line refer to it.
	if A_Args.Length >= 4 && A_Args[1] = "/CompileModule" { ; Only the C++ part, for Native.ahk (Ahk2Exe)
		HasNativeTools(), sources := A_Args.Clone(), sources.RemoveAt(1, 3), code := 0
		if sources.Length = 1
			sources := EmittedFiles(sources[1])
		try CompileModule(sources, A_Args[3], Integer(A_Args[2]))
		catch as e
			report.Write("Error: " e.Message "`n", true), code := 1
		Cleanup(), ExitApp(code)
	}
	opt := CompileOptions()
	if !A_Args.Length {
		LoadSettings(opt)
		if Settings.Read("LastUseNative") = "" ; Never saved: the window offers native code.  The command line is like Ahk2Exe's.
			opt.Native := HasNativeTools()
		ShowWindow(opt)
		return
	}
	try {
		window := ParseArgs(opt, report)
		LoadSettings(opt)
		if window {
			OnError(Crash, 0), ShowWindow(opt)
			return
		}
		files := CompileScript(opt, report)
	} catch as e {
		if !(e is CompileError)
			e := CompileError(e.Message " (" e.What ", line " e.Line ")", 1)
		text := "Error: " e.Message (e.Details = "" ? "" : "`n`nNamely:`n" e.Details)
		report.Error(text (opt.In = "" ? "" : "`nFailed to compile: " opt.In))
		ExitApp(e.Code)
	}
	text := "Successfully compiled as:"
	for f in files {
		text .= "`n`"" f.File "`"" (f.Native = "" ? "" : "  (native code: " f.Native " functions" (f.Interpreted.Length ? ", " f.Interpreted.Length " interpreted" : "") (f.Threads ? ", " f.Threads " thread scripts" : "") ")")
		for part in f.NotCompiled
			text .= "`n  Not compiled: " part
		for name in f.Kept
			text .= "`n  The window class " name " is kept, because the script uses it."
	}
	report.Print(text "`n")
	ExitApp(0)
}

; Fills opt from the command line.  Returns whether to show the window.
ParseArgs(opt, report) {
	static usage := "Command line parameters:`n [/in infile.ahk]`n [/out outfile.exe]`n [/icon iconfile.ico]`n [/base AutoHotkey64.exe]`n"
		. " [/resourceid #1]`n [/compress 0 (none), 1 (MPRESS), or 2 (UPX)]`n [/cp codepage]`n [/ahk interpreter.exe]`n"
		. " [/native 0 or 1]`n"
		. " [/name program name]`n [/version 1.2.3.4]`n [/description text]`n [/company text]`n [/copyright text]`n"
		. " [/silent [verbose]]`n [/gui]"
	args := A_Args.Clone(), window := false, problems := []
	Bad(message, code := 3, details := "") => problems.Push(CompileError(message, code, details))
	while args.Length {
		name := args.RemoveAt(1), key := StrLower(SubStr(name, 1, 1) = "/" ? SubStr(name, 2) : ""), value := ""
		if key = "gui" {
			window := true
			continue
		} else if key = "silent" {
			report.Silent := 1
			if args.Length && args[1] = "verbose"
				args.RemoveAt(1), report.Silent := 2
			continue
		}
		if !(key ~= "^(in|out|icon|base|bin|resourceid|mpress|compress|ahk|cp|native|nodecompile|name|version|description|company|copyright)$") {
			Bad("Unrecognised parameter: " name)
			continue
		}
		if !args.Length || (value := args.RemoveAt(1)) = "" || SubStr(value, 1, 1) = "/" {
			Bad("Blank or missing parameter for " name ".")
			continue
		}
		switch key {
		case "in":
			opt.In := value
			if !FileExist(value)
				Bad("Source file does not exist.", 0x32, value)
		case "out": opt.Out := value, opt.OutSet := true
		case "icon":
			opt.Icon := value, opt.IconSet := true
			if !FileExist(value)
				Bad("Icon file does not exist.", 0x35, value)
		case "base", "bin":
			opt.BaseFile := value, opt.BaseSet := true
			if !FileExist(value)
				Bad(name " file does not exist.", 0x34, value)
		case "resourceid": opt.ResourceID := value
		case "mpress", "compress":
			if value ~= "^(-1|[012])$"
				opt.Pack := value = -1 ? 2 : Integer(value), opt.PackSet := true
			else
				Bad(name " parameter invalid: " value)
		case "ahk":
			opt.Ahk := FullPath(value)
			if !FileExist(value)
				Bad("/ahk parameter - file not found.", 0x36, value)
		case "cp": opt.CodePage := value ~= "^\d+$" ? "CP" value : value
		case "name", "version", "description", "company", "copyright": opt.%key% := value
		case "native":
			if !(value ~= "^[01]$")
				Bad(name " parameter invalid: " value)
			else
				opt.Native := value = 1, opt.NativeSet := true
		case "nodecompile": ; For command lines written for AutoHotkey_H
			if value != 0
				Bad("The script can only be compressed with AutoHotkey_H.")
		}
	}
	if !problems.Length && report.Silent && window
		Bad("/Silent parameter requires CLI mode.")
	if !problems.Length && opt.In = "" && !window
		Bad("No input file specified.")
	if problems.Length {
		p := problems[1]
		if p.Code = 3 && !report.Silent
			p.Details := usage
		throw p
	}
	return window
}

; Messages of a compilation started from the command line.
class ConsoleReport {
	Silent := 0, last := ""
	Status(text) {
		if this.Silent = 2 && text != "" && text != this.last
			this.Print("Compile Status: " text "`n")
		this.last := text
	}
	Warning(text, extra := "") {
		this.Write("Compile Warning: " text (extra = "" ? "" : "`n" extra) "`n", true)
		return true
	}
	Running(file) => "cancel"
	Error(text) {
		if !this.Write("Compile " text "`n", true) && !this.Silent
			MsgBox(text, "Compile", "Iconx")
	}
	Print(text) => this.Write(text, false)
	Write(text, toStdErr) {
		h := DllCall("GetStdHandle", "int", toStdErr ? -12 : -11, "ptr"), b := Utf8(text)
		return h && h != -1 && DllCall("WriteFile", "ptr", h, "ptr", b, "uint", b.Size, "uint*", 0, "ptr", 0)
	}
}
