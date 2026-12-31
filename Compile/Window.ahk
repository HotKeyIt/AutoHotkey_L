; The window. ShowWindow(opt) opens it, filled from a CompileOptions object, and returns at once; closing it ends the program.
; CompileWindow is also the "report" object of CompileScript() (Status, Warning, Running).

; All texts which the user sees, for translation. {1}, {2}... are filled in by Format().
class Txt {
	static Title := "Compile", WindowTitle := "Compile v{1} - AutoHotkey script to program"

	; Menus. The part after `t is the shortcut.
	static MenuFile := "&File", MenuHelp := "&Help"
	static OpenScript := "&Open script...`tCtrl+O", RecentScripts := "Recent s&cripts", ClearRecent := "&Clear this list"
	static EditSource := "&Edit script`tCtrl+E", Convert := "Co&mpile`tAlt+C"
	static SaveScript := "S&ave script settings as...`tCtrl+S", SaveDefaults := "Save options as &default"
	static Reset := "&Reset all fields`tF5", RefreshIcons := "Refresh Windows &icons`tAlt+I"
	static Shrink := "Allow a smaller &window`tAlt+L", Exit := "E&xit`tAlt+F4"
	static LocalHelp := "&Help`tF1", OnlineHelp := "&Online help`tShift+F1", Updates := "Check for &updates...`tAlt+K"
	static About := "&About"

	; Fields
	static Source := "&Source script", Output := "&Output file", Icon := "Ico&n", BaseFile := "&Base file"
	static Pack := "&Pack program with", PackNone := "(none)", Resource := "Resource I&D"
	static ProductHead := "Program information", Name := "Na&me", Version := "&Version", Description := "&Description", Company := "Compan&y"
	static Copyright := "Copyrig&ht", KeepNames := "&Keep AutoHotkey's names", NameCue := "{1}  (or the script's directive)", NameCueNone := "Name of the output file"
	static VersionCue := "1.0.0.0"
	static DynamicHead := "Code from other sources", AllowDynamic := "Allo&w dynamic code", AllowCompiledLib := "It can &use the program's functions", AllowFiles := "&Load files", AllowScript := "Run ot&her scripts (/script)"
	static TipAllowDynamic := "Whether NewThread, addScript, ahkExec and similar functions can run a text which isn't a constant text of the script, for example one which was read from a file."
	static TipAllowCompiledLib := "Whether such code can use the functions and classes of the program by name, with #UseCompiledLib or #UseStdLib."
	static TipAllowFiles := "Whether scripts which are passed as text can load files with #Include, #UseStdLib or #Import. Files which the compiler put into the program can always be used."
	static TipAllowScript := "Whether the program can run another script file, as AutoHotkey.exe does: program.exe /script file.ahk parameters. It needs an .exe as base file, for example AutoHotkey64.exe; A_AhkPath is then the path of the program itself."
	static Libraries := "Li&braries...", LibrariesTitle := "Leave out libraries"
	static LibrariesText := "The program contains these parts of AutoHotkey_H. Select those which it doesn't need. A script which is created while the program runs can't use them then."
	static LibraryColumns := ["Name", "Size", "In the script"], LibraryUsed := "used", SelectAll := "&All", SelectUnused := "&Unused", SelectNone := "&None"
	static LibrariesLeftOut := "Left out: {1}", TipLibraries := "Makes the program smaller by leaving out libraries of AutoHotkey_H. Nothing is left out unless you choose it."
	static WinApiNote := "functions of Windows by name"
	static OptionsHead := "Program", ScriptHead := "Script", HHead := "Native code", ResultsHead := "Results"
	static Native := "Nati&ve code", Zip := "Co&mpress script", Encrypt := "&Encrypt script", Password := "Pass&word"
	static Browse := "Browse...", Default := "Default"
	static Compile := "&Compile", Cancel := "C&ancel", SaveOptions := "Save options as defa&ult"
	static Run := "&Run", Folder := "&Go to folder", Edit := "Edi&t script", Copy := "Cop&y"
	static ColMessage := "Message", ColFile := "File", ColLine := "Line"
	static UseDirectives := "(Use the script's 'Base' directives)"
	static ResetList := "(reset list)", DefaultID := "(default)" ; also in the settings: keep in sync with Settings.ahk

	; Grey texts in the fields and next to the options
	static SourceCue := "Choose a script, or drop one or more scripts here"
	static OutputCue := "{1}  (or the script's directive)", OutputCueNone := "Same folder and name as the script, or its directive"
	static OutputMany := "(each program next to its script, or as its directive says)"
	static IconCue := "The first letter of the name, or the script's directive"
	static NativeNote := "Runs the script's functions as machine code: faster, but a larger file."
	static ZipNote := "Smaller file, and the script isn't readable as plain text in it."
	static NeedsH := "Needs an AutoHotkey_H base file.", NeedsNative := "Needs a base file which supports it. The official AutoHotkey can't run native code."

	; Tooltips
	static TipSource := "The script to compile (.ahk). Several scripts, separated by |, are compiled one after the other."
	static TipOutput := "The program to create. Leave it empty to put it next to the script, or where a 'Base' or 'ExeName' directive of the script says."
	static TipIcon := "The program's icon (.ico). Leave it empty to use the 'SetMainIcon' directive of the script, or a square with the first letter of the program's name."
	static TipBase := "The AutoHotkey program which runs the compiled script and becomes part of it. It decides the AutoHotkey version, 32 or 64 bit, and whether the result is an .exe or a .dll.`n`n{1}"
	static TipName := "The name of the program. It is used for its version information, windows and icon instead of AutoHotkey."
	static TipVersion := "The version of the program, for example 1.2.0.0. Without one here or in the script, it is 1.0.0.0."
	static TipDescription := "The task manager and the taskbar show this text. Leave it empty to use the name."
	static TipKeepNames := "The program keeps AutoHotkey's window classes, icons and version, as with Ahk2Exe. Needed only if other programs or scripts look for windows of the class AutoHotkey or AutoHotkeyGUI. A script which itself uses these classes keeps them automatically."
	static TipPack := "Makes the finished program smaller with MPRESS or UPX. These are separate, free programs. Virus scanners sometimes distrust packed programs."
	static TipResource := "The name under which the script is stored in the program. Only .exe and .dll base files use it. Change it only if the program contains several scripts, or if you want it to run other scripts with /script."
	static TipNative := "Translates the script to machine code. The first compilation of a large script takes some seconds. What can't be translated runs as usual; the results list says what."
	static TipZip := "Stores the script and the files of FileInstall compressed."
	static TipEncrypt := "Stores the script encrypted, so it can't simply be read from the program. This doesn't guarantee protection: the program itself has to decrypt it."
	static TipPassword := "It must be the password which is built into the base file. Unless you built your own AutoHotkey_H, this is AutoHotkey. It isn't saved with the options."
	static TipSaveOptions := "Uses the icon, base file and options shown here the next time as well, also on the command line."
	static TipCancel := "Stops the compilation. An existing program is left as it was."
	static TipFolder := "Shows the program in the Explorer."
	static TipCopy := "Copies the selected lines, or all if none is selected."

	; Status and results
	static Ready := "Ready", NoSource := "Choose the script to compile first.", SourceMissing := "The script doesn't exist: {1}"
	static ScriptOf := "Script {1} of {2}: {3}", Compiling := "Compiling {1}..."
	static Done := "Compiled: {1}  ({2}, {3})", InFolder := "in {1}", NativeResult := "Native code: {1} functions", NativePart := "Native code: {1} functions, {2} interpreted"
	static NotNative := "Interpreted: {1}", PartNotNative := "Not compiled: {1}", ThreadScripts := "Native code for {1} scripts of other threads", KeptClass := "The window class {1} is kept, because the script uses it."
	static StatusDone := "Finished in {1} s", StatusMany := "{1} of {2} scripts compiled in {3} s", StatusFailed := "Not compiled"
	static Cancelled := "Cancelled", Cancelling := "Cancelling..."
	static Unexpected := "Unexpected error in the compiler: {1} ({2}, line {3})"
	static WarningPrefix := "Warning: ", PackMissing := "{1} was not found, so the program will not be packed. See Help, Check for updates."
	static AddedSource := "Script: {1}", AddedIcon := "Icon: {1}", AddedOutput := "Output file: {1}", AddedBase := "Base file added: {1}"
	static IgnoredFile := "Not a script, icon, base file or program: {1}"
	static DirectivesAdded := "The script has 'Base' directives, which are used now.", DirectivesRemoved := "The script has no 'Base' directives any more."
	static OptionsSaved := "Options saved as default", OptionsNotSaved := "The options could not be saved."
	static ScriptSaved := "Script settings saved: {1}", ScriptNotSaved := "The script settings could not be saved: {1}"
	static IconsRefreshed := "Windows icons refreshed", CopiedLines := "{1} lines copied"
	static CantStart := "Could not start {1}: {2}", NoHelpFile := "The help file {1} was not found. Use the online help."

	; Questions
	static Yes := "&Yes", No := "&No", OK := "OK", Close := "Close"
	static InvalidBase := "This doesn't seem to be a base file:`n{1}`n`nUse it anyway?"
	static Running := "{1} is still running. It has to be ended before the new version can replace it.`n`n'Unload and reload' starts the new version afterwards, without parameters."
	static Unload := "&Unload", Reload := "Unload and &reload"
	static FileExists := "{1} exists already.", Overwrite := "&Overwrite", Append := "&Append"
	static WhichVersion := "Write the script for which AutoHotkey version?", V1 := "v&1", V2 := "v&2"

	; File dialogs
	static OpenTitle := "Open script", OutputTitle := "Save program as", IconTitle := "Open icon", BaseTitle := "Open base file"
	static SaveTitle := "Save script settings as"
	static ScriptFilter := "AutoHotkey scripts (*.ah*)", ExeFilter := "Programs (*.exe; *.dll)", IconFilter := "Icons (*.ico)"
	static BaseFilter := "Base files (*.bin; *.exe; *.dll)", AhkFilter := "AutoHotkey scripts (*.ahk)"

	; "Check for updates"
	static ToolsTitle := "Check for updates"
	static ToolsText := "Compile uses these separate programs if they are installed. 'Web page' opens the page with the current version in the browser; put the program into the folder shown."
	static ToolMissing := "not installed", ToolInstalled := "installed", ToolVersion := "version {1}", WebPage := "Web page"
	static ToolPack := "makes programs smaller", ToolH := "with this compiler"

	static AboutText => "
	(
		Compile - script to program, for AutoHotkey

		Successor of Ahk2Exe, whose behaviour and options it keeps.

		Original version of Ahk2Exe:
		  Copyright ©1999-2003 Jonathan Bennett & AutoIt Team
		  Copyright ©2004-2009 Chris Mallet
		  Copyright ©2008-2011 Steve Gray (Lexikos)

		Script rewrite:
		  Copyright ©2011-2016 fincs

		Script maintenance:
		  Copyright ©2019-
	)" A_Year "
	(
		 TAC109

		Native code and Compile:
		  Copyright ©2012-
	)" A_Year "
	(
		 HotKeyIt

		Special thanks:
		  joedf, benallred, aviaryan

		Note: Compiling does not guarantee source code protection.
	)"
	static AboutLinks := '<a href="https://www.autohotkey.com">www.autohotkey.com</a>'
}

; Pages opened in the browser.
class Url {
	static Help(major, page) => "https://www.autohotkey.com/docs/v" major "/" page
	static MPRESS := "https://github.com/TAC109/Mpress/releases", UPX := "https://github.com/upx/upx/releases"
	static Releases := "https://github.com/AutoHotkey/AutoHotkey/releases"
}

ShowWindow(opt) {
	ShowWindow.Window := w := CompileWindow(opt)
	w.Show()
	return w
}

; The grey text of an empty field.  Official AutoHotkey v2.0 has no method for it.
SetCue(ctrl, text) => DllCall("SendMessageW", "ptr", ctrl.Hwnd, "uint", ctrl.Type = "ComboBox" ? 0x1703 : 0x1501, "ptr", 0, "wstr", text, "ptr") ; CB_SETCUEBANNER, EM_SETCUEBANNER

class CompileWindow {
	static AllowFields := ["AllowDynamic", "AllowCompiledLib", "AllowFiles", "AllowScript"]
	static ProductFields := ["Name", "Version", "Description", "Company", "Copyright"]
	; For options of AutoHotkey_H, which official AutoHotkey doesn't have.  They exist only so that this file stays the same as far as possible.
	static Hidden := ["keepNames", "zip", "noteZip", "encrypt", "lblPassword", "password", "librariesBtn", "headDynamic", "AllowDynamic", "AllowCompiledLib", "AllowFiles", "AllowScript"]
	static MinW := 660, MinH := 640, MaxRecent := 10

	__New(opt) {
		this.opt := opt, this.initial := opt.Clone()
		this.busy := this.cancelled := this.closing := false
		this.built := false, this.shrink := false
		this.many := false, this.oneOutput := "", this.bases := [], this.directives := false, this.lastBase := 0
		this.rows := [], this.output := "", this.watched := "", this.menuOn := true
		this.recent := Settings.ReadRecent()
		this.dirs := { Ahk: Settings.Read("LastAhkDir"), Exe: Settings.Read("LastExeDir")
			, Bin: Settings.Read("LastBinDir"), Ico: Settings.Read("LastIcoDir") }
		this.width := this.height := 0
		this.Build()
		this.LoadBases()
		this.Fill()
		this.built := true
	}

	; --------------------------------------- Creating the window ---------------------------------------
	Build() {
		g := this.gui := Gui("+Resize +MinSize" CompileWindow.MinW "x" CompileWindow.MinH, Format(Txt.WindowTitle, A_AhkVersion))
		g.SetFont("s9", "Segoe UI")
		this.BuildMenu()
		grey := Format("c{:06X}", DllCall("ws2_32\ntohl", "uint", DllCall("GetSysColor", "int", 17, "uint"), "uint") >> 8) ; COLOR_GRAYTEXT

		this.headScript := this.Heading(Txt.ScriptHead)
		this.lblSource := g.AddText("+0x200", Txt.Source)
		this.source := g.AddComboBox("w200 r12", this.recent)
		SetCue(this.source, Txt.SourceCue)
		this.btnSource := g.AddButton(, Txt.Browse)
		this.lblOutput := g.AddText("+0x200", Txt.Output)
		this.out := g.AddEdit("w200 r1")
		this.btnOut := g.AddButton(, Txt.Browse), this.defaultOut := g.AddButton(, Txt.Default)

		this.headOptions := this.Heading(Txt.OptionsHead)
		this.lblIcon := g.AddText("+0x200", Txt.Icon)
		this.icon := g.AddEdit("w200 r1")
		SetCue(this.icon, Txt.IconCue)
		this.btnIcon := g.AddButton(, Txt.Browse), this.defaultIcon := g.AddButton(, Txt.Default)
		this.lblBase := g.AddText("+0x200", Txt.BaseFile)
		this.baseList := g.AddDropDownList("w200 r12")
		this.btnBase := g.AddButton(, Txt.Browse)
		this.lblPack := g.AddText("+0x200", Txt.Pack)
		this.pack := g.AddDropDownList("w90", [Txt.PackNone, "MPRESS", "UPX"])
		this.lblResource := g.AddText("+0x200", Txt.Resource)
		this.resource := g.AddComboBox("w140")

		this.headProduct := this.Heading(Txt.ProductHead)
		for item in [["name", Txt.Name], ["version", Txt.Version], ["description", Txt.Description], ["company", Txt.Company], ["copyright", Txt.Copyright]]
			this.lbl%item[1]% := g.AddText("+0x200", item[2]), this.%item[1]% := g.AddEdit("w200 r1")
		SetCue(this.version, Txt.VersionCue)
		this.keepNames := g.AddCheckbox(, Txt.KeepNames)
		this.headDynamic := this.Heading(Txt.DynamicHead)
		for key in CompileWindow.AllowFields
			this.%key% := g.AddCheckbox("Checked", Txt.%key%)
		this.AllowDynamic.OnEvent("Click", (*) => this.UpdateOptions()), this.AllowFiles.OnEvent("Click", (*) => this.UpdateOptions())
		this.AllowScript.OnEvent("Click", (*) => this.scriptSet := true), this.scriptSet := false
		this.librariesBtn := g.AddButton(, Txt.Libraries), this.removeLibraries := ""
		this.librariesBtn.OnEvent("Click", (*) => this.ChooseLibraries())

		this.headH := this.Heading(Txt.HHead)
		this.native := g.AddCheckbox(, Txt.Native)
		this.noteNative := g.AddText("+0x4200 " grey, Txt.NativeNote)
		this.zip := g.AddCheckbox(, Txt.Zip)
		this.noteZip := g.AddText("+0x4200 " grey, Txt.ZipNote)
		this.encrypt := g.AddCheckbox(, Txt.Encrypt)
		this.lblPassword := g.AddText("+0x200", Txt.Password)
		this.password := g.AddEdit("w160 r1 Password")

		for name in CompileWindow.Hidden
			for ctrl in this.%name% is Array ? this.%name% : [this.%name%]
				ctrl.Visible := false

		this.saveOptions := g.AddButton(, Txt.SaveOptions)
		g.SetFont("w600")
		this.compileBtn := g.AddButton("Default", Txt.Compile)
		g.SetFont("w400")
		this.cancelBtn := g.AddButton("Disabled", Txt.Cancel)
		this.progress := g.AddProgress("w100 h4 +0x8 Hidden") ; PBS_MARQUEE

		this.headResults := this.Heading(Txt.ResultsHead)
		this.list := g.AddListView("w300 h80 +LV0x4000 -LV0x10", [Txt.ColMessage, Txt.ColFile, Txt.ColLine]) ; LVS_EX_LABELTIP, not LVS_EX_HEADERDRAGDROP
		this.icons := IL_Create(4), this.list.SetImageList(this.icons)
		this.iconOf := Map("info", this.AddIcon(32516), "warning", this.AddIcon(32515), "error", this.AddIcon(32513)
			, "done", IL_Add(this.icons, "imageres.dll", -106), "detail", 0)
		this.runBtn := g.AddButton("Disabled", Txt.Run), this.folderBtn := g.AddButton("Disabled", Txt.Folder)
		this.editBtn := g.AddButton("Disabled", Txt.Edit), this.copyBtn := g.AddButton("Disabled", Txt.Copy)
		this.bar := g.AddStatusBar(, Txt.Ready)

		this.Measure()
		this.BuildTips()
		this.inputs := [this.source, this.btnSource, this.out, this.btnOut, this.defaultOut, this.icon, this.btnIcon
			, this.defaultIcon, this.baseList, this.btnBase, this.pack, this.resource, this.native, this.zip, this.encrypt
			, this.password, this.saveOptions, this.compileBtn, this.name, this.version, this.description, this.company, this.copyright, this.keepNames, this.librariesBtn, this.AllowDynamic, this.AllowCompiledLib, this.AllowFiles]

		this.source.OnEvent("Change", (*) => this.SourceChanged())
		this.btnSource.OnEvent("Click", (*) => this.BrowseSource())
		this.btnOut.OnEvent("Click", (*) => this.BrowseOutput())
		this.defaultOut.OnEvent("Click", (*) => (this.out.Value := "", this.SetStatus("")))
		this.btnIcon.OnEvent("Click", (*) => this.BrowseIcon())
		this.defaultIcon.OnEvent("Click", (*) => (this.icon.Value := "", this.SetStatus("")))
		this.baseList.OnEvent("Change", (*) => this.BaseChanged())
		this.btnBase.OnEvent("Click", (*) => this.BrowseBase())
		this.pack.OnEvent("Change", (*) => this.PackChanged())
		this.resource.OnEvent("Change", (*) => this.ResourceChanged())
		this.zip.OnEvent("Click", (*) => this.ZipChanged(false))
		this.encrypt.OnEvent("Click", (*) => this.ZipChanged(true))
		this.saveOptions.OnEvent("Click", (*) => this.SaveAsDefault())
		this.compileBtn.OnEvent("Click", (*) => this.CompileClicked())
		this.cancelBtn.OnEvent("Click", (*) => this.Cancel())
		this.list.OnEvent("DoubleClick", (ctrl, row) => this.EditRow(row))
		this.list.OnEvent("ItemSelect", (*) => this.UpdateButtons())
		this.list.OnEvent("ContextMenu", (ctrl, row, isRightClick, x, y) => this.ListMenu(x, y))
		this.list.OnNotify(-155, (ctrl, l) => this.ListKey(l)) ; LVN_KEYDOWN
		this.runBtn.OnEvent("Click", (*) => this.RunOutput())
		this.folderBtn.OnEvent("Click", (*) => this.OpenFolder())
		this.editBtn.OnEvent("Click", (*) => this.EditRow(this.list.GetNext(0)))
		this.copyBtn.OnEvent("Click", (*) => this.CopyResults())
		g.OnEvent("DropFiles", (g, ctrl, files, x, y) => this.Dropped(files, x, y))
		g.OnEvent("Size", (g, minMax, w, h) => this.Size(minMax, w, h))
		g.OnEvent("Escape", (*) => this.Cancel())
		g.OnEvent("Close", (*) => this.Close())
		OnMessage(0x20, (wParam, lParam, msg, hwnd) => hwnd = this.gui.Hwnd ? this.SetCursor(lParam) : "") ; WM_SETCURSOR
	}
	Heading(text) {
		this.gui.SetFont("s10 w600")
		ctrl := this.gui.AddText("+0x200", text)
		this.gui.SetFont("s9 w400")
		return ctrl
	}
	AddIcon(id) {
		DllCall("comctl32\LoadIconMetric", "ptr", 0, "ptr", id, "int", 0, "ptr*", &h := 0) ; LIM_SMALL
		return h ? IL_Add(this.icons, "HICON:" h) : 0
	}
	BuildMenu() {
		this.menuFile := f := Menu(), this.menuRecent := Menu(), help := Menu(), bar := MenuBar()
		f.Add(Txt.OpenScript, (*) => this.IfIdle() && this.BrowseSource())
		f.Add(Txt.RecentScripts, this.menuRecent)
		f.Add(Txt.EditSource, (*) => this.EditSource())
		f.Add(Txt.SaveScript, (*) => this.SaveScriptSettings())
		f.Add()
		f.Add(Txt.Convert, (*) => this.Compile())
		f.Add(Txt.SaveDefaults, (*) => this.IfIdle() && this.SaveAsDefault())
		f.Add(Txt.Reset, (*) => this.IfIdle() && this.Reset())
		f.Add()
		f.Add(Txt.RefreshIcons, (*) => this.RefreshIcons())
		f.Add(Txt.Shrink, (*) => this.ToggleShrink())
		f.Add()
		f.Add(Txt.Exit, (*) => this.Close())
		help.Add(Txt.LocalHelp, (*) => this.LocalHelp())
		help.Add(Txt.OnlineHelp, (*) => this.Open(Url.Help(this.HelpVersion(), "Scripts.htm#ahk2exe")))
		help.Add()
		help.Add(Txt.Updates, (*) => this.Updates())
		help.Add()
		help.Add(Txt.About, (*) => this.About())
		bar.Add(Txt.MenuFile, f), bar.Add(Txt.MenuHelp, help)
		this.gui.MenuBar := bar
		this.UpdateRecent()
	}

	EnableItem(item, on) {
		if on
			this.menuFile.Enable(item)
		else
			this.menuFile.Disable(item)
	}

	; Column widths depend on the texts, so that a translation needs no changes of the layout.
	Measure() {
		m := this.sizes := { Label: 0, Button: 76, Check: 0, Pack: 0, Resource: 0, Password: 0 }
		for ctrl in [this.lblSource, this.lblOutput, this.lblIcon, this.lblBase, this.lblPack, this.lblName, this.lblDescription, this.lblCopyright]
			m.Label := Max(m.Label, this.WidthOf(ctrl))
		for ctrl in [this.btnSource, this.btnOut, this.defaultOut, this.btnIcon, this.defaultIcon, this.btnBase]
			m.Button := Max(m.Button, this.WidthOf(ctrl))
		for ctrl in [this.native, this.zip, this.encrypt]
			m.Check := Max(m.Check, this.WidthOf(ctrl) + 4)
		m.Right := Max(this.WidthOf(this.lblVersion), this.WidthOf(this.lblCompany)), m.Keep := this.WidthOf(this.keepNames) + 4
		for key in CompileWindow.AllowFields
			m.%key% := this.WidthOf(this.%key%) + 4
		m.Resource := this.WidthOf(this.lblResource), m.Password := this.WidthOf(this.lblPassword)
		m.Save := this.WidthOf(this.saveOptions) + 12, m.Libraries := this.WidthOf(this.librariesBtn) + 12
		m.Compile := Max(110, this.WidthOf(this.compileBtn) + 24), m.Cancel := Max(90, this.WidthOf(this.cancelBtn) + 12)
		m.Bottom := []
		for ctrl in [this.runBtn, this.folderBtn, this.editBtn, this.copyBtn]
			m.Bottom.Push(Max(80, this.WidthOf(ctrl) + 12))
	}
	WidthOf(ctrl) {
		ctrl.GetPos(, , &w)
		return w
	}

	Size(minMax, w, h) {
		if minMax = -1
			return
		if minMax = 0
			this.width := w, this.height := h
		this.Layout(w, h)
	}
	Layout(w, h) {
		m := 14, gap := 6, s := this.sizes
		x := m + s.Label + 12                       ; fields
		right := Max(w - m, x + 260)
		b2 := right - s.Button, b1 := b2 - gap - s.Button ; the two columns of buttons
		field := b1 - gap - x
		Row(label, ctrl, y, buttons*) {
			label.Move(m, y, s.Label, 24), ctrl.Move(x, y, field, 23)
			for button in buttons
				button.Move(A_Index = 1 ? b1 : b2, y - 1, s.Button, 26)
		}
		this.headScript.Move(m, 10, right - m, 20)
		Row(this.lblSource, this.source, 34, this.btnSource)
		Row(this.lblOutput, this.out, 64, this.btnOut, this.defaultOut)
		this.headOptions.Move(m, 98, right - m, 20)
		Row(this.lblIcon, this.icon, 122, this.btnIcon, this.defaultIcon)
		Row(this.lblBase, this.baseList, 152, this.btnBase)
		this.lblPack.Move(m, 182, s.Label, 24), this.pack.Move(x, 182, 100)
		this.lblResource.Move(x + 124, 182, s.Resource, 24)
		this.resource.Move(xr := x + 124 + s.Resource + 10, 182, Max(60, Min(200, x + field - xr)))
		this.headProduct.Move(m, 216, right - m, 20)
		x2 := right - (w2 := Max(150, (right - x) * 2 // 5)), l2 := x2 - s.Right - 10 ; second column
		Pair(y, label, ctrl, label2, ctrl2) {
			label.Move(m, y, s.Label, 24), ctrl.Move(x, y, l2 - 14 - x, 23)
			label2.Move(l2, y, s.Right, 24), ctrl2.Move(x2, y, w2, 23)
		}
		Pair(240, this.lblName, this.name, this.lblVersion, this.version)
		Pair(268, this.lblDescription, this.description, this.lblCompany, this.company)
		this.lblCopyright.Move(m, 296, s.Label, 24), this.copyright.Move(x, 296, l2 - 14 - x, 23)
		this.keepNames.Move(l2, 297, right - l2, 22)
		y := 330
		this.headH.Move(m, y, right - m, 20)
		n := m + s.Check + 12                       ; notes
		this.native.Move(m, y + 24, s.Check, 22), this.noteNative.Move(n, y + 24, right - n, 22)
		this.zip.Move(m, y + 48, s.Check, 22), this.noteZip.Move(n, y + 48, right - n, 22)
		this.encrypt.Move(m, y + 72, s.Check, 22), this.lblPassword.Move(n, y + 72, s.Password, 22)
		this.password.Move(n + s.Password + 10, y + 71, 170), this.librariesBtn.Move(right - s.Libraries, y + 69, s.Libraries, 26)
		this.headDynamic.Move(m, y + 104, right - m, 20), ax := m
		for key in CompileWindow.AllowFields
			this.%key%.Move(ax, y + 127, s.%key%, 22), ax += s.%key% + 14
		y += 58
		this.saveOptions.Move(m, y, s.Save, 28)
		this.cancelBtn.Move(right - s.Cancel, y, s.Cancel, 28)
		this.compileBtn.Move(right - s.Cancel - 8 - s.Compile, y, s.Compile, 28)
		this.progress.Move(m, y + 35, right - m, 4)
		this.headResults.Move(m, y + 44, right - m, 20)
		this.bar.GetPos(, , , &barH)
		bottom := Max(h - barH - 10 - 28, y + 138), top := y + 67
		this.list.Move(m, top, right - m, bottom - top - 8)
		bx := m
		for ctrl in [this.runBtn, this.folderBtn, this.editBtn, this.copyBtn] {
			if A_Index = 4
				ctrl.Move(right - s.Bottom[4], bottom, s.Bottom[4], 28)
			else
				ctrl.Move(bx, bottom, s.Bottom[A_Index], 28), bx += s.Bottom[A_Index] + 8
		}
		this.list.ModifyCol(2, 150), this.list.ModifyCol(3, "50 Integer")
		this.list.ModifyCol(1, Max(100, right - m - 200 - 30))
		this.ShowPathEnds()
		if !this.resource.Focused
			SendMessage(0x142, 0, 0, this.resource) ; CB_SETEDITSEL. A ComboBox selects its text when it is resized.
		DllCall("InvalidateRect", "ptr", this.gui.Hwnd, "ptr", 0, "int", true)
	}

	; Of a path which is too long for its field, the file name is more useful than the drive.
	ShowPathEnds() {
		for ctrl in [this.source, this.out, this.icon] {
			if ctrl.Focused
				continue
			edit := A_Index = 1 ? DllCall("FindWindowExW", "ptr", ctrl.Hwnd, "ptr", 0, "str", "Edit", "ptr", 0, "ptr") : ctrl.Hwnd
			SendMessage(0xB1, 0, 0, edit), SendMessage(0xB1, n := StrLen(ctrl.Text), n, edit), SendMessage(0xB7, 0, 0, edit) ; EM_SETSEL, EM_SCROLLCARET
		}
	}

	Show() {
		MonitorGetWorkArea(, &l, &t, &r, &b)
		w := this.SavedSize("Width", 720), h := this.SavedSize("Height", 730)
		w := Max(CompileWindow.MinW, Min(w, (r - l) * 96 // A_ScreenDPI - 20)), h := Max(CompileWindow.MinH, Min(h, (b - t) * 96 // A_ScreenDPI - 60))
		(this.source.Text = "" ? this.btnSource : this.compileBtn).Focus()
		this.gui.Show("w" Integer(w) " h" Integer(h))
		SetTimer(this.monitor := () => this.CheckScripts(), 400)
	}
	SavedSize(name, default) {
		n := Settings.Read(name)
		return IsInteger(n) && n > 0 && n < 20000 ? Integer(n) : default
	}

	; Tooltips by a tooltip control, which shows and hides them by itself.
	BuildTips() {
		this.tips := DllCall("CreateWindowExW", "uint", 8, "str", "tooltips_class32", "ptr", 0, "uint", 0x80000003 ; TTS_ALWAYSTIP|TTS_NOPREFIX
			, "int", 0, "int", 0, "int", 0, "int", 0, "ptr", this.gui.Hwnd, "ptr", 0, "ptr", 0, "ptr", 0, "ptr")
		SendMessage(0x418, 0, Round(380 * A_ScreenDPI / 96), this.tips) ; TTM_SETMAXTIPWIDTH
		SendMessage(0x403, 2, 30000, this.tips) ; TTM_SETDELAYTIME, TTDT_AUTOPOP
		for item in [[this.source, Txt.TipSource], [this.out, Txt.TipOutput], [this.icon, Txt.TipIcon], [this.pack, Txt.TipPack]
			, [this.resource, Txt.TipResource], [this.native, Txt.TipNative], [this.zip, Txt.TipZip], [this.encrypt, Txt.TipEncrypt]
			, [this.password, Txt.TipPassword], [this.saveOptions, Txt.TipSaveOptions], [this.cancelBtn, Txt.TipCancel]
			, [this.name, Txt.TipName], [this.version, Txt.TipVersion], [this.description, Txt.TipDescription], [this.keepNames, Txt.TipKeepNames], [this.librariesBtn, Txt.TipLibraries]
			, [this.AllowDynamic, Txt.TipAllowDynamic], [this.AllowCompiledLib, Txt.TipAllowCompiledLib], [this.AllowFiles, Txt.TipAllowFiles], [this.AllowScript, Txt.TipAllowScript]
			, [this.folderBtn, Txt.TipFolder], [this.copyBtn, Txt.TipCopy], [this.baseList, Txt.TipBase]] {
			this.Tip(0x432, item[1].Hwnd, item[2]) ; TTM_ADDTOOLW
			if edit := DllCall("FindWindowExW", "ptr", item[1].Hwnd, "ptr", 0, "str", "Edit", "ptr", 0, "ptr") ; in a ComboBox
				this.Tip(0x432, edit, item[2])
		}
	}
	Tip(msg, hwnd, text) {
		ti := Buffer(24 + 6 * A_PtrSize, 0) ; TTTOOLINFOW
		NumPut("uint", ti.Size - A_PtrSize, "uint", 0x11, "ptr", this.gui.Hwnd, "ptr", hwnd, ti) ; TTF_IDISHWND|TTF_SUBCLASS
		NumPut("ptr", StrPtr(text), ti, 24 + 3 * A_PtrSize)
		DllCall("SendMessageW", "ptr", this.tips, "uint", msg, "ptr", 0, "ptr", ti, "ptr")
	}

	; ------------------------------------------- The fields --------------------------------------------
	Fill() {
		o := this.opt
		this.source.Text := o.In = "" ? "" : FullPath(o.In)
		o.Icon := o.Icon = "" ? "" : FullPath(o.Icon)
		this.out.Value := InStr(o.Out, "\") ? FullPath(o.Out) : o.Out, this.icon.Value := o.Icon ; Only a name: in the script's folder.
		this.pack.Choose((o.Pack = 1 || o.Pack = 2 ? o.Pack : 0) + 1)
		this.resourceIDs := Settings.ReadResources()
		this.AddResource(o.ResourceID)
		this.native.Value := !!o.Native, this.encrypt.Value := !!o.Encrypt, this.zip.Value := o.Zip || o.Encrypt
		this.password.Value := o.Password
		for key in CompileWindow.ProductFields
			this.%key%.Value := o.%key%
		for key in CompileWindow.AllowFields
			this.%key%.Value := o.%key% = "" || o.%key%
		this.scriptSet := o.AllowScript != "" ; Otherwise UpdateOptions() shows the default of the base file.
		this.removeLibraries := o.RemoveLibraries, this.keepNames.Value := !!o.KeepNames, this.productOf := ""
		this.lastBase := this.FindBase(o.BaseFile)
		this.directives := this.HasDirectives()
		this.ShowBases(this.directives && !o.BaseSet ? 0 : this.lastBase)
		this.SourceChanged()
		if this.pack.Value > 1
			this.PackChanged()
	}
	LoadBases() {
		this.bases := FindBases(A_ScriptDir)
	}
	; Index of a base file in the list; it is added if it is missing. The first one is the default.
	FindBase(path) {
		if path = ""
			return this.bases.Length ? 1 : 0
		path := FullPath(path)
		for info in this.bases
			if info.Path = path
				return A_Index
		if !IsObject(info := BaseInfo(path)) {
			SplitPath(path, &name, , &ext)
			info := { Path: path, Version: "", Major: 0, Kind: StrLower(ext), IsH: false, CanNative: false, Label: name }
		}
		this.bases.Push(info)
		return this.bases.Length
	}
	; select: index in this.bases, 0 for the script's directives.
	ShowBases(select) {
		names := this.directives ? [Txt.UseDirectives] : []
		for info in this.bases
			names.Push(info.Label)
		this.baseList.Delete(), this.baseList.Add(names)
		if names.Length
			this.baseList.Choose(Max(1, select + this.directives))
		this.BaseChanged()
	}
	; The base file chosen, or "" for the script's directives.
	SelectedBase() {
		i := this.baseList.Value - this.directives
		return i > 0 ? this.bases[i] : ""
	}
	BaseChanged() {
		info := this.SelectedBase()
		if IsObject(info)
			this.lastBase := this.baseList.Value - this.directives
		this.Tip(0x439, this.baseList.Hwnd, Format(Txt.TipBase, IsObject(info) ? info.Path : Txt.UseDirectives)) ; TTM_UPDATETIPTEXTW
		this.UpdateOutput(), this.UpdateOptions()
	}
	UpdateOptions() {
		info := this.SelectedBase(), idle := !this.busy, isH := !IsObject(info) || info.IsH, native := !IsObject(info) || info.CanNative
		this.lblResource.Enabled := this.resource.Enabled := idle && (!IsObject(info) || info.Kind != "bin")
		this.native.Enabled := idle && native, this.zip.Enabled := this.encrypt.Enabled := idle && isH
		this.librariesBtn.Enabled := idle && IsObject(info) && info.IsH
		this.AllowScript.Enabled := idle && native && (!IsObject(info) || info.Kind = "exe")
		this.AllowDynamic.Enabled := this.AllowFiles.Enabled := idle && native, this.AllowCompiledLib.Enabled := idle && native && this.AllowDynamic.Value
		if !this.scriptSet || !this.AllowScript.Enabled && idle
			this.AllowScript.Value := (!IsObject(info) || info.Kind = "exe") && this.AllowDynamic.Value && this.AllowFiles.Value, this.scriptSet := false
		this.lblPassword.Enabled := this.password.Enabled := idle && isH && this.encrypt.Value
		this.SetText(this.noteNative, native ? Txt.NativeNote : Txt.NeedsNative)
		this.SetText(this.noteZip, isH ? Txt.ZipNote : Txt.NeedsH)
		this.btnOut.Enabled := this.defaultOut.Enabled := idle && !this.many
		for key in CompileWindow.ProductFields
			this.%key%.Enabled := this.lbl%key%.Enabled := idle && !this.many
	}
	SetText(ctrl, text) {
		if ctrl.Text != text
			ctrl.Text := text
	}
	ZipChanged(encrypt) { ; Encrypting needs compression.
		if encrypt && this.encrypt.Value
			this.zip.Value := true
		else if !encrypt && !this.zip.Value
			this.encrypt.Value := false
		this.UpdateOptions()
		if encrypt && this.encrypt.Value
			this.password.Focus()
	}
	PackChanged() {
		name := this.PackName(this.pack.Value - 1)
		this.SetStatus(name = "" || FileExist(this.ToolPath(name)) ? "" : Txt.WarningPrefix Format(Txt.PackMissing, name))
	}
	PackName(n) => n = 1 ? "MPRESS" : n = 2 ? "UPX" : ""
	ToolPath(name) {
		file := name ".exe"
		return !FileExist(A_ScriptDir "\" file) && FileExist(A_ScriptDir "\..\Compiler\" file) ? FullPath(A_ScriptDir "\..\Compiler\" file)
			: A_ScriptDir "\" file
	}

	ResourceChanged() {
		if this.resource.Text = Txt.ResetList
			this.resourceIDs := Settings.DefaultResources, this.AddResource("")
	}
	; Puts an ID at the top of the list and selects it; "" selects the first one.
	AddResource(id) {
		if id != "" {
			list := [id]
			for old in this.resourceIDs
				if old != id
					list.Push(old)
			this.resourceIDs := list
		}
		this.resource.Delete(), this.resource.Add(this.resourceIDs), this.resource.Choose(1)
	}

	; The full paths in the source field, separated by "|".
	Scripts() {
		list := []
		for path in StrSplit(this.source.Text, "|", " `t`"")
			if path != ""
				list.Push(FullPath(path))
		return list
	}
	SetScripts(files) {
		text := ""
		for path in files
			text .= (A_Index > 1 ? " | " : "") path
		this.source.Text := text
		this.SetStatus(Format(Txt.AddedSource, text))
		this.SourceChanged()
	}
	SourceChanged() {
		scripts := this.Scripts()
		if this.menuOn != scripts.Length > 0 {
			this.menuOn := !this.menuOn
			this.EnableItem(Txt.SaveScript, this.menuOn), this.EnableItem(Txt.EditSource, this.menuOn)
		}
		this.watched := this.ScriptTimes()
		this.LoadProduct()
		this.UpdateDirectives()
		this.UpdateOutput(), this.UpdateOptions(), this.ShowPathEnds()
	}
	UpdateOutput() {
		scripts := this.Scripts()
		if this.many != scripts.Length > 1 { ; There can't be one output file for several scripts.
			if this.many := !this.many
				this.oneOutput := this.out.Value
			this.out.Value := this.many ? Txt.OutputMany : this.oneOutput
			this.out.Opt(this.many ? "+ReadOnly" : "-ReadOnly")
		}
		if scripts.Length = 1 {
			SplitPath(scripts[1], , &dir, , &name)
			info := this.SelectedBase()
			SetCue(this.out, Format(Txt.OutputCue, dir "\" name (IsObject(info) && info.Kind = "dll" ? ".dll" : ".exe")))
			SetCue(this.name, Format(Txt.NameCue, name))
		} else
			SetCue(this.out, Txt.OutputCueNone), SetCue(this.name, Txt.NameCueNone)
	}
	; The program information is remembered for each script.
	LoadProduct() {
		scripts := this.Scripts(), script := scripts.Length = 1 ? scripts[1] : ""
		if script = this.productOf || !FileExist(script)
			return
		first := this.productOf = "", this.productOf := script
		values := Settings.ReadProduct(script)
		if first && !values.Length ; Given on the command line, or typed before the script was chosen
			return
		for key in CompileWindow.ProductFields
			if !(first && this.opt.%key% != "")
				this.%key%.Value := A_Index <= values.Length ? values[A_Index] : ""
	}
	SaveProduct(script) {
		values := []
		for key in CompileWindow.ProductFields
			values.Push(Trim(this.%key%.Value))
		Settings.WriteProduct(script, values)
	}
	; "Base" directives come and go while the user edits the script.
	CheckScripts() {
		if this.busy || (times := this.ScriptTimes()) = this.watched
			return
		this.watched := times, this.UpdateDirectives()
	}
	ScriptTimes() {
		text := ""
		for path in this.Scripts()
			text .= path "|" (FileExist(path) ? FileGetTime(path) "|" FileGetSize(path) : "") "`n"
		return text
	}
	UpdateDirectives() {
		if (has := this.HasDirectives()) = this.directives
			return
		this.directives := has
		this.ShowBases(has ? 0 : this.lastBase)
		this.SetStatus(has ? Txt.DirectivesAdded : Txt.DirectivesRemoved)
	}
	HasDirectives() {
		for path in this.Scripts()
			if CompileWindow.HasBaseDirective(path)
				return true
		return false
	}
	static HasBaseDirective(path) {
		if !FileExist(path) || InStr(FileExist(path), "D")
			return false
		try text := FileRead(path)
		catch
			return false
		comment := false
		loop parse text, "`n", "`r" {
			if !comment && A_LoopField ~= "i)^\s*\S{1,2}@Ahk2Exe-(?:Bin|Base) "
				return true
			if SubStr(LTrim(A_LoopField), 1, 2) = "/*"
				comment := true
			if comment && A_LoopField ~= "^\s*\*/|\*/\s*$"
				comment := false
		}
		return false
	}

	; The options for a script as shown in the window.
	Options(script) {
		o := this.opt.Clone(), info := this.SelectedBase()
		o.In := script
		o.Out := this.many ? "" : this.CleanPath(this.out.Value), o.OutSet := o.Out != ""
		o.Icon := this.CleanPath(this.icon.Value)
		o.IconSet := o.Icon != "" && (this.opt.IconSet || o.Icon != this.opt.Icon) ; Not just the saved default.
		o.BaseFile := IsObject(info) ? info.Path : this.lastBase ? this.bases[this.lastBase].Path : "", o.BaseSet := IsObject(info)
		o.Pack := this.pack.Value - 1
		o.ResourceID := this.resource.Enabled || this.busy && (!IsObject(info) || info.Kind != "bin") ? this.resource.Text : ""
		isH := !IsObject(info) || info.IsH
		o.Zip := isH && (this.zip.Value || this.encrypt.Value), o.Encrypt := isH && this.encrypt.Value
		o.Password := this.password.Value
		o.Native := (!IsObject(info) || info.CanNative) && this.native.Value
		for key in CompileWindow.ProductFields
			o.%key% := this.many ? "" : Trim(this.%key%.Value)
		o.RemoveLibraries := this.removeLibraries
		for key in CompileWindow.AllowFields ; Allowed: unless the script's directive says something else.
			o.%key% := !this.%key%.Value ? false : this.opt.%key% = "" ? "" : true
		o.AllowScript := this.scriptSet ? !!this.AllowScript.Value : "" ; Its default depends on the others.
		o.KeepNames := this.keepNames.Value, o.KeepNamesSet := o.KeepNamesSet || o.KeepNames != this.opt.KeepNames
		return o
	}
	CleanPath(path) => Trim(path, " `t`"")

	Reset() {
		this.opt := this.initial.Clone()
		this.ClearResults(), this.SetStatus("")
		this.LoadBases(), this.Fill()
	}
	SaveAsDefault() {
		if this.resource.Text != ""
			this.AddResource(this.resource.Text)
		ids := ""
		for id in this.resourceIDs
			ids .= (A_Index > 1 ? "|" : "") id
		info := this.SelectedBase()
		o := this.initial ; Reset goes back to the saved options from now on.
		o.Icon := this.CleanPath(this.icon.Value), o.IconSet := false, o.Pack := this.pack.Value - 1, o.ResourceID := ""
		o.Zip := this.zip.Value, o.Encrypt := this.encrypt.Value, o.Native := this.native.Value, o.KeepNames := this.keepNames.Value
		saved := o.Clone(), saved.BaseFile := IsObject(info) ? info.Path : ""
		if IsObject(info)
			o.BaseFile := info.Path, o.BaseSet := false
		ok := SaveSettings(saved) && Settings.Write("LastResource", ids) && this.SaveDirs()
		this.SetStatus(ok ? Txt.OptionsSaved : Txt.OptionsNotSaved)
	}
	SaveDirs() {
		return Settings.Write("LastAhkDir", this.dirs.Ahk) && Settings.Write("LastExeDir", this.dirs.Exe)
			&& Settings.Write("LastBinDir", this.dirs.Bin) && Settings.Write("LastIcoDir", this.dirs.Ico)
	}

	; --------------------------------------- Browse, drop, recent ---------------------------------------
	SelectFile(options, dir, title, filter) {
		this.gui.Opt("+OwnDialogs")
		return FileSelect(options, dir, title, filter)
	}
	DirOf(path) {
		SplitPath(path, , &dir)
		return dir
	}
	BrowseSource() {
		files := this.SelectFile("M1", this.dirs.Ahk, Txt.OpenTitle, Txt.ScriptFilter)
		if files.Length
			this.dirs.Ahk := this.DirOf(files[1]), this.SetScripts(files)
	}
	BrowseOutput() {
		name := this.CleanPath(this.out.Value), scripts := this.Scripts()
		if name = "" && scripts.Length {
			SplitPath(scripts[1], , &dir, , &name)
			name := (this.dirs.Exe != "" ? this.dirs.Exe : dir) "\" name ".exe"
		}
		path := this.SelectFile("S16", name != "" ? name : this.dirs.Exe, Txt.OutputTitle, Txt.ExeFilter)
		if path != ""
			this.SetOutput(path ~= "\.[^\\/]+$" ? path : path ".exe")
	}
	SetOutput(path) {
		this.dirs.Exe := this.DirOf(path), this.out.Value := path, this.ShowPathEnds()
		this.SetStatus(Format(Txt.AddedOutput, path))
	}
	BrowseIcon() {
		path := this.SelectFile(1, this.dirs.Ico, Txt.IconTitle, Txt.IconFilter)
		if path != ""
			this.SetIcon(path)
	}
	SetIcon(path) {
		this.dirs.Ico := this.DirOf(path), this.icon.Value := path, this.ShowPathEnds()
		this.opt.IconSet := true ; Even if it is the saved one, it was chosen for this script now.
		this.SetStatus(Format(Txt.AddedIcon, path))
	}
	BrowseBase() {
		path := this.SelectFile(1, this.dirs.Bin, Txt.BaseTitle, Txt.BaseFilter)
		if path != ""
			this.dirs.Bin := this.DirOf(path), this.AddBase(path)
	}
	AddBase(path) {
		if !(IsObject(info := BaseInfo(path)) && IsBase(info)) && this.Ask(2, Format(Txt.InvalidBase, path), Txt.Yes, Txt.No) != 1
			return
		this.ShowBases(this.FindBase(path))
		this.SetStatus(Format(Txt.AddedBase, path))
	}
	; An .exe dropped on the upper part of the window is the output file, elsewhere a base file.
	Dropped(files, x, y) {
		if this.busy
			return
		scripts := []
		this.headOptions.GetPos(, &optionsY)
		for path in files {
			SplitPath(path, , , &ext)
			if InStr(FileExist(path), "D")
				ext := ""
			if SubStr(ext, 1, 2) = "ah"
				scripts.Push(path)
			else if ext = "ico"
				this.SetIcon(path)
			else if ext = "exe" && y < optionsY && !this.many
				this.SetOutput(path)
			else if ext = "exe" || ext = "bin" || ext = "dll"
				this.AddBase(path)
			else
				this.SetStatus(Format(Txt.IgnoredFile, path))
		}
		if scripts.Length
			this.SetScripts(scripts)
	}
	AddRecent(scripts) {
		list := [], seen := Map(), seen.CaseSense := false, text := this.source.Text
		for paths in [scripts, this.recent]
			for path in paths
				if !seen.Has(path) && list.Length < CompileWindow.MaxRecent
					seen[path] := true, list.Push(path)
		this.recent := list
		this.source.Delete(), this.source.Add(list), this.source.Text := text, this.ShowPathEnds()
		Settings.WriteRecent(list), this.UpdateRecent()
	}
	UpdateRecent() {
		m := this.menuRecent
		m.Delete()
		for path in this.recent
			this.AddRecentItem(m, A_Index, path)
		m.Add()
		m.Add(Txt.ClearRecent, (*) => this.IfIdle() && this.ClearRecent())
		this.EnableItem(Txt.RecentScripts, this.recent.Length)
	}
	AddRecentItem(m, n, path) {
		name := StrLen(path) > 90 ? SubStr(path, 1, 30) "..." SubStr(path, -57) : path ; Menu items can't be much longer than 260.
		m.Add((n < 10 ? "&" n : n) "  " StrReplace(name, "&", "&&"), (*) => this.IfIdle() && this.SetScripts([path]))
	}
	ClearRecent() {
		text := this.source.Text
		this.recent := [], this.source.Delete(), this.source.Text := text
		Settings.WriteRecent([]), this.UpdateRecent()
	}

	; ------------------------------------------- Compiling ----------------------------------------------
	IfIdle() => !this.busy
	CompileClicked() {
		row := this.list.Focused ? this.list.GetNext(0) : 0 ; Enter in the list presses the default button.
		if row
			this.EditRow(row)
		else
			this.Compile()
	}
	Compile() {
		if this.busy
			return
		scripts := this.Scripts()
		this.ClearResults()
		if !scripts.Length {
			this.Log("error", Txt.NoSource), this.source.Focus()
			return
		}
		this.cancelled := false, this.SetBusy(true), this.AddRecent(scripts)
		if scripts.Length = 1
			this.SaveProduct(scripts[1])
		start := A_TickCount, done := 0
		try {
			for script in scripts {
				if scripts.Length > 1 {
					SplitPath(script, &name)
					this.Log("info", Format(Txt.ScriptOf, A_Index, scripts.Length, name), script)
				}
				this.Status(Format(Txt.Compiling, script))
				done += this.CompileOne(script)
				if this.cancelled
					break
			}
		} catch as e ; Cancelled before the first script.
			this.LogError(e, scripts[1])
		this.SetBusy(false)
		seconds := Format("{:.1f}", (A_TickCount - start) / 1000)
		this.SetStatus(this.cancelled ? Txt.Cancelled : scripts.Length > 1 ? Format(Txt.StatusMany, done, scripts.Length, seconds)
			: done ? Format(Txt.StatusDone, seconds) : Txt.StatusFailed)
		if this.closing {
			this.Quit()
			return
		}
		for row in this.rows ; The first error with a line, for Edit script.
			if row.Line != "" && row.Output = "" {
				this.list.Modify(A_Index, "Select Focus Vis"), this.UpdateButtons()
				break
			}
		if !WinActive("ahk_id " this.gui.Hwnd)
			this.gui.Flash()
	}
	CompileOne(script) {
		try {
			if !FileExist(script) {
				this.Log("error", Format(Txt.SourceMissing, script), script)
				return false
			}
			files := CompileScript(this.Options(script), this)
		} catch as e {
			this.LogError(e, script)
			return false
		}
		for f in files {
			this.output := f.File
			SplitPath(f.File, &name, &dir)
			this.Log("done", Format(Txt.Done, name, this.SizeText(f.Size), f.BaseFile.Label) "`n" Format(Txt.InFolder, dir), script, , f.File)
			if f.Native != "" {
				this.Log("info", Format(f.Interpreted.Length ? Txt.NativePart : Txt.NativeResult, f.Native, f.Interpreted.Length), script, , f.File)
				for text in f.Interpreted
					this.Log("detail", Format(Txt.NotNative, text), script, , f.File)
				if f.Threads
					this.Log("detail", Format(Txt.ThreadScripts, f.Threads), script, , f.File)
				for text in f.NotCompiled
					this.Log("detail", Format(Txt.PartNotNative, text), script, , f.File)
			}
			if f.Removed.Length
				this.Log("info", Format(Txt.LibrariesLeftOut, Join(f.Removed, ", ")), script, , f.File)
			for name in f.Kept
				this.Log("info", Format(Txt.KeptClass, name), script, , f.File)
		}
		this.UpdateButtons()
		return true
	}
	SizeText(size) => size < 1048576 ? Format("{:.0f} KB", size / 1024) : Format("{:.2f} MB", size / 1048576)

	SetBusy(on) {
		if on {
			this.focused := ""
			try this.focused := this.gui.FocusedCtrl
			this.busy := true, this.cancelBtn.Enabled := true, this.cancelBtn.Focus()
			for ctrl in this.inputs
				ctrl.Enabled := false
		} else {
			this.busy := false
			for ctrl in this.inputs
				ctrl.Enabled := true
		}
		this.UpdateOptions(), this.UpdateButtons()
		this.EnableItem(Txt.Convert, !on)
		this.progress.Visible := on
		SendMessage(0x40A, on, 30, this.progress) ; PBM_SETMARQUEE
		if !on {
			(IsObject(this.focused) && this.focused.Enabled ? this.focused : this.compileBtn).Focus()
			this.cancelBtn.Enabled := false
		}
		if DllCall("GetForegroundWindow", "ptr") = this.gui.Hwnd ; Show the other cursor without a movement of the mouse.
			DllCall("PostMessageW", "ptr", this.gui.Hwnd, "uint", 0x20, "ptr", this.gui.Hwnd, "ptr", 0x2000001)
	}
	SetCursor(lParam) {
		if !this.busy || (lParam & 0xFFFF) != 1 ; HTCLIENT
			return "" ; The usual cursor.
		DllCall("SetCursor", "ptr", DllCall("LoadCursorW", "ptr", 0, "ptr", 32650, "ptr")) ; IDC_APPSTARTING
		return true
	}
	Cancel() {
		if this.busy && !this.cancelled
			this.cancelled := true, this.cancelBtn.Enabled := false, this.bar.SetText(Txt.Cancelling)
	}
	SetStatus(text) => this.bar.SetText(text = "" ? Txt.Ready : text)

	; The report object of CompileScript().
	Status(text) {
		if text != "" && !this.cancelled
			this.bar.SetText(text)
		Sleep(-1)
		if this.cancelled && text != ""
			throw CompileError(Txt.Cancelled, 2)
	}
	Warning(text, extra := "") {
		this.Log("warning", text (extra != "" ? "`n" extra : ""))
		return !this.cancelled
	}
	Running(file) {
		SplitPath(file, &name)
		switch this.Ask(2, Format(Txt.Running, name), Txt.Unload, Txt.Reload, Txt.Cancel) {
			case 1: return "unload"
			case 2: return "reload"
			default: return "cancel"
		}
	}

	; -------------------------------------------- Results -----------------------------------------------
	ClearResults() {
		this.list.Delete(), this.rows := [], this.output := ""
		this.UpdateButtons()
	}
	; One row for each line of the text. File and line are taken from the text if it has them.
	Log(kind, text, file := "", line := "", output := "") {
		first := true
		loop parse Trim(text, " `t`r`n"), "`n", "`r" {
			if Trim(A_LoopField) = ""
				continue
			row := CompileWindow.ParseLine(StrReplace(Trim(A_LoopField, " `t"), "`t", "    "), file, line)
			row.Kind := first ? kind : "detail", row.Output := output, first := false
			this.rows.Push(row)
			SplitPath(row.File, &name)
			this.list.Add("Icon" (this.iconOf[row.Kind] || 99), row.Text, name, row.Line)
		}
		if this.rows.Length
			this.list.Modify(this.rows.Length, "Vis")
		this.UpdateButtons()
	}
	LogError(e, script) {
		if this.cancelled && e.HasProp("Code") && e.Code = 2
			this.Log("warning", Txt.Cancelled)
		else if e.HasProp("Code") && e.HasProp("Details")
			this.Log("error", e.Message (e.Details != "" ? "`n" e.Details : ""), script)
		else
			this.Log("error", Format(Txt.Unexpected, e.Message (e.HasProp("Extra") && e.Extra != "" ? ": " e.Extra : ""), e.What, e.Line), script)
	}
	static ParseLine(text, file, line) {
		if RegExMatch(text, "^\s*`"?([A-Za-z]:\\[^`"*?<>|]+?|\\\\[^`"*?<>|]+?)`"? ?\((\d+)\) ?: (?:==> )?(.*)$", &m) ; AutoHotkey's /ErrorStdOut
			|| RegExMatch(text, "^\s*([A-Za-z]:\\[^`"*?<>|:]+):(\d+)(?::\d+)?: (.*)$", &m) ; clang
			return { Text: m[3], File: m[1], Line: m[2] }
		if line = "" && RegExMatch(text, "i)\bline (\d+)", &m)
			line := m[1]
		return { Text: text, File: file, Line: line }
	}
	UpdateButtons() {
		row := this.list.GetNext(0), out := this.SelectedOutput()
		this.runBtn.Enabled := !this.busy && out ~= "i)\.exe$"
		this.folderBtn.Enabled := !this.busy && out != ""
		this.editBtn.Enabled := row && this.rows[row].File != ""
		this.copyBtn.Enabled := this.rows.Length > 0
	}
	; The program of the selected row, else the last one.
	SelectedOutput() {
		row := this.list.GetNext(0)
		return row && this.rows[row].Output != "" ? this.rows[row].Output : this.output
	}
	RunOutput() {
		if !this.runBtn.Enabled
			return
		out := this.SelectedOutput(), this.Start('"' out '"', this.DirOf(out), out)
	}
	OpenFolder() {
		out := this.SelectedOutput(), this.Start('explorer.exe /select,"' out '"', , out)
	}
	Start(command, dir := "", name := "") {
		try Run(command, dir)
		catch as e
			this.Log("error", Format(Txt.CantStart, name != "" ? name : command, e.Message))
	}
	Open(target) => this.Start(target)
	EditRow(row) {
		if row && this.rows[row].File != ""
			this.OpenEditor(this.rows[row].File, this.rows[row].Line)
	}
	EditSource() {
		for script in this.Scripts()
			this.OpenEditor(script, "")
	}
	OpenEditor(file, line) {
		command := ""
		try command := RegRead("HKCR\AutoHotkeyScript\Shell\Edit\Command")
		if command != ""
			this.Start(CompileWindow.EditorCommand(command, file, line), , file)
		else
			try Run('edit "' file '"') ; As Edit(file) of v2.1
			catch {
				try Run('notepad.exe "' file '"')
				catch as e
					this.Log("error", Format(Txt.CantStart, file, e.Message))
			}
	}
	; The command line of the user's editor for .ahk files. Editors have different switches for the line.
	static EditorCommand(command, file, line) {
		command := RegExReplace(command, "%([A-Za-z0-9])%", "%$1") ; not an environment variable
		if line != "" && RegExMatch(command, "i)^\s*(?:`"([^`"]+\.exe)`"|(\S+\.exe))", &m) {
			exe := m[1] != "" ? m[1] : m[2]
			SplitPath(exe, , , , &name)
			switch name, false {
				case "notepad++": return Format('"{1}" -n{3} "{2}"', exe, file, line)
				case "Code", "Code - Insiders", "VSCodium", "Cursor", "Windsurf": return Format('"{1}" -g "{2}:{3}"', exe, file, line)
				case "SciTE": return Format('"{1}" "{2}" -goto:{3}', exe, file, line)
				case "sublime_text": return Format('"{1}" "{2}:{3}"', exe, file, line)
				case "Notepad2", "Notepad3", "Notepad4": return Format('"{1}" /g {3} "{2}"', exe, file, line)
				case "EmEditor": return Format('"{1}" /l {3} "{2}"', exe, file, line)
				case "gvim": return Format('"{1}" +{3} "{2}"', exe, file, line)
			}
		}
		if command ~= "i)%[1L]" {
			command := StrReplace(StrReplace(command, "%1", file), "%L", file)
			return Trim(RegExReplace(command, "%\*"))
		}
		return command ' "' file '"'
	}
	CopyResults() {
		if !this.rows.Length
			return
		text := "", count := 0, row := 0, all := !this.list.GetNext(0)
		loop {
			row := all ? row + 1 : this.list.GetNext(row)
			if !row || row > this.rows.Length
				break
			r := this.rows[row]
			text .= (r.File != "" && r.Line != "" ? r.File " (" r.Line "): " : "") r.Text "`r`n", count++
		}
		A_Clipboard := text
		this.SetStatus(Format(Txt.CopiedLines, count))
	}
	ListMenu(x, y) {
		if !this.rows.Length
			return
		m := Menu()
		m.Add(Txt.Edit, (*) => this.EditRow(this.list.GetNext(0))), m.Add(Txt.Copy, (*) => this.CopyResults())
		if !this.editBtn.Enabled
			m.Disable(Txt.Edit)
		m.Show(x, y)
	}
	ListKey(l) {
		if NumGet(l, 3 * A_PtrSize, "ushort") = 0x43 && GetKeyState("Ctrl") ; NMLVKEYDOWN.wVKey
			SetTimer(() => this.CopyResults(), -1)
	}

	; ------------------------------------------ Menu commands -------------------------------------------
	RefreshIcons() {
		DllCall("shell32\SHChangeNotify", "int", 0x08000000, "uint", 0, "ptr", 0, "ptr", 0) ; SHCNE_ASSOCCHANGED
		this.SetStatus(Txt.IconsRefreshed)
	}
	ToggleShrink() {
		this.shrink := !this.shrink
		this.menuFile.ToggleCheck(Txt.Shrink)
		this.gui.Opt(this.shrink ? "-MinSize" : "+MinSize" CompileWindow.MinW "x" CompileWindow.MinH)
		if !this.shrink && (this.width < CompileWindow.MinW || this.height < CompileWindow.MinH)
			this.gui.Show("NA w" Max(this.width, CompileWindow.MinW) " h" Max(this.height, CompileWindow.MinH))
	}
	SaveScriptSettings() {
		scripts := this.Scripts()
		if this.busy || !scripts.Length
			return
		path := this.SelectFile("S", RegExReplace(scripts[1], "\.[^.\\]+$") "_Compile", Txt.SaveTitle, Txt.AhkFilter)
		if path = ""
			return
		path .= path ~= "i)\.ahk$" ? "" : ".ahk", mode := "w"
		if FileExist(path) {
			answer := this.Ask(3, Format(Txt.FileExists, path), Txt.Overwrite, Txt.Append, Txt.Cancel)
			if answer = 0 || answer = 3
				return
			mode := answer = 1 ? "w" : "a"
		}
		info := this.SelectedBase(), v := IsObject(info) ? info.Major : 0
		if !v && ((v := this.Ask(3, Txt.WhichVersion, Txt.V1, Txt.V2, Txt.Cancel)) = 0 || v = 3)
			return
		text := ""
		for script in scripts
			text .= CompileWindow.ScriptCode(v, this.Options(script), IsObject(info))
		try {
			f := FileOpen(path, mode, "UTF-8"), f.Write(text), f.Close()
			this.SetStatus(Format(Txt.ScriptSaved, path))
		} catch as e
			this.Log("error", Format(Txt.ScriptNotSaved, path) "`n" e.Message)
	}
	; AutoHotkey code (v1 or v2) which runs this program with the options.
	static ScriptCode(v, o, withBase) {
		args := ["/in " Quoted(o.In)]
		if o.Out != ""
			args.Push("/out " Quoted(o.Out))
		if o.Icon != ""
			args.Push("/icon " Quoted(o.Icon))
		if o.ResourceID != "" && o.ResourceID != Txt.DefaultID && o.ResourceID != Txt.ResetList
			args.Push("/ResourceID " Quoted(o.ResourceID))
		if withBase
			args.Push("/base " Quoted(o.BaseFile))
		if o.Zip
			args.Push("/NoDecompile 1" (o.Encrypt ? " /pass " Quoted(o.Password) : ""))
		if o.Native
			args.Push("/Native 1")
		for key in CompileWindow.ProductFields
			if o.%key% != ""
				args.Push("/" key " " Quoted(o.%key%))
		for key in CompileWindow.AllowFields
			if o.%key% != ""
				args.Push("/" (key = "AllowDynamic" ? "AllowDynamicCode" : key) " " (o.%key% ? 1 : 0))
		if o.RemoveLibraries != ""
			args.Push("/RemoveLibraries " Quoted(o.RemoveLibraries))
		args.Push("/compress " o.Pack)
		program := A_IsCompiled ? Quoted(A_ScriptFullPath) : Quoted(A_AhkPath) " " Quoted(A_ScriptFullPath)
		if v = 1 {
			code := "RunWait " EscapeV1(program)
			for arg in args
				code .= "`n  " EscapeV1(arg)
		} else {
			code := "RunWait '" EscapeV2(program) "'"
			for arg in args
				code .= "`n  . ' " EscapeV2(arg) "'"
		}
		return code "`n`n"

		Quoted(text) => '"' text '"'
		EscapeV1(text) => RegExReplace(text, "[``,%;]", "``$0")
		EscapeV2(text) => RegExReplace(text, "[``';]", "``$0")
	}

	; The AutoHotkey version whose help fits the base file.
	HelpVersion() {
		info := this.SelectedBase()
		return IsObject(info) && info.Major ? info.Major : 2
	}
	HelpFile() {
		info := this.SelectedBase(), top := A_ScriptDir "\..", v := this.HelpVersion()
		if IsObject(info) && info.IsH {
			dir := this.DirOf(info.Path)
			for d in [dir, dir "\..", top]
				if FileExist(d "\AutoHotkey_H.chm")
					return FullPath(d "\AutoHotkey_H.chm")
			loop files top "\v*", "D"
				if FileExist(A_LoopFileFullPath "\AutoHotkey_H.chm")
					return FullPath(A_LoopFileFullPath "\AutoHotkey_H.chm")
		}
		file := top "\AutoHotkey.chm", time := v = 1 && FileExist(file) ? FileGetTime(file) : 0
		loop files top "\v" v "*", "D" ; The newest one.
			if FileExist(chm := A_LoopFileFullPath "\AutoHotkey.chm") && FileGetTime(chm) > time
				file := chm, time := FileGetTime(chm)
		return FullPath(file)
	}
	LocalHelp() {
		file := this.HelpFile()
		if FileExist(file)
			this.Start('hh.exe "ms-its:' file '::/docs/search.htm#q=Ahk2Exe"', , file)
		else
			this.Log("warning", Format(Txt.NoHelpFile, file))
	}

	; ------------------------------------------- Other windows ------------------------------------------
	Dialog(title) {
		d := Gui("+Owner" this.gui.Hwnd " -MinimizeBox -MaximizeBox", title)
		d.SetFont("s9", "Segoe UI"), d.MarginX := 16, d.MarginY := 14
		return d
	}
	; Shows a dialog in the middle of the window and waits until done() returns true.
	RunDialog(d, done) {
		owner := this.gui
		d.Show("Hide")
		try {
			WinGetPos(&x, &y, &w, &h, owner), WinGetPos(, , &dw, &dh, d)
			if WinGetMinMax(owner) != -1
				d.Move(x + (w - dw) // 2, Max(0, y + (h - dh) // 3))
		}
		owner.Opt("+Disabled"), d.Show()
		while !done()
			Sleep(20)
		owner.Opt("-Disabled") ; Before the dialog goes, else another program would be activated.
		d.Destroy()
	}
	; Returns the number of the button, 0 if the dialog was closed. icon: of user32.dll, 2 warning, 3 question.
	Ask(icon, text, buttons*) {
		d := this.Dialog(Txt.Title), result := -1
		d.AddPicture("w32 h32 Icon" icon, "user32.dll")
		d.AddText("x+14 yp w360 +0x80", text).GetPos(&x, &y, &w, &h) ; SS_NOPREFIX. A long path makes it wider.
		y += Max(h, 32) + 18, bx := x + w
		loop i := buttons.Length { ; right-aligned, in order for the Tab key
			ctrl := d.AddButton("x" x " y" y (A_Index = 1 ? " Default" : ""), buttons[A_Index])
			ctrl.OnEvent("Click", Choose.Bind(A_Index))
			buttons[A_Index] := ctrl
		}
		loop i {
			ctrl := buttons[i - A_Index + 1], w := Max(80, this.WidthOf(ctrl) + 12), bx -= w
			ctrl.Move(bx, y, w, 28), bx -= 8
		}
		d.AddText("x0 y" (y + 16) " w1 h1") ; bottom margin for the moved buttons
		d.OnEvent("Close", (*) => Choose(0)), d.OnEvent("Escape", (*) => Choose(0))
		this.RunDialog(d, () => result >= 0)
		return result

		Choose(n, *) {
			result := n
			return true
		}
	}
	ChooseLibraries() {
		info := this.SelectedBase(), res := Resources(info.Path, true), all := Libraries(res), text := "", unused := NameMap()
		for script in this.Scripts()
			try text .= ReadText(script, "UTF-8") "`n"
		for name in UnusedLibraries(res, text)
			unused[name] := true
		chosen := NameMap()
		switch this.removeLibraries, false {
			case "all": chosen := all
			case "unused": chosen := unused
			default:
				for name in StrSplit(this.removeLibraries, ",", " `t")
					chosen[name] := true
		}
		d := this.Dialog(Txt.LibrariesTitle), result := 0
		d.AddText("w420", Txt.LibrariesText)
		list := d.AddListView("w420 r16 Checked -LV0x10 Sort", Txt.LibraryColumns)
		for name, item in all
			list.Add(chosen.Has(name) ? "Check" : "", name, Format("{:.1f} KB", item.Size / 1024), name = "WINAPI" ? Txt.WinApiNote : unused.Has(name) ? "" : Txt.LibraryUsed)
		list.ModifyCol(1, 190), list.ModifyCol(2, "70 Right"), list.ModifyCol(3, 130)
		Select(fn) {
			loop list.GetCount()
				list.Modify(A_Index, fn(list.GetText(A_Index)) ? "Check" : "-Check")
		}
		d.AddButton("xm y+10 w80 h28", Txt.SelectAll).OnEvent("Click", (*) => Select(name => true))
		d.AddButton("x+6 yp w80 h28", Txt.SelectUnused).OnEvent("Click", (*) => Select(name => unused.Has(name)))
		d.AddButton("x+6 yp w80 h28", Txt.SelectNone).OnEvent("Click", (*) => Select(name => false))
		d.AddButton("x+10 yp w80 h28 Default", Txt.OK).OnEvent("Click", (*) => result := 1)
		d.AddButton("x+6 yp w76 h28", StrReplace(Txt.Cancel, "&")).OnEvent("Click", (*) => result := -1)
		d.OnEvent("Close", (*) => (result := -1, true)), d.OnEvent("Escape", (*) => result := -1)
		names := ""
		this.RunDialog(d, Done)
		if result = 1 {
			this.removeLibraries := names
			this.SetStatus(names = "" ? "" : Format(Txt.LibrariesLeftOut, names))
		}

		Done() {
			if result = 1 { ; Before the window is destroyed
				row := 0
				while row := list.GetNext(row, "Checked")
					names .= (names = "" ? "" : ", ") list.GetText(row)
			}
			return result != 0
		}
	}
	About() {
		d := this.Dialog(StrReplace(Txt.About, "&")), closed := false
		d.AddPicture("w32 h32", A_IsCompiled ? A_ScriptFullPath : A_AhkPath)
		d.AddText("x+14 yp +0x80", Txt.Title " v" A_AhkVersion "`n`n" Txt.AboutText)
		d.AddLink("y+12", Txt.AboutLinks)
		ok := d.AddButton("y+14 w90 h28 Default", Txt.OK)
		ok.OnEvent("Click", (*) => closed := true), ok.Focus()
		d.OnEvent("Close", (*) => closed := true), d.OnEvent("Escape", (*) => closed := true)
		this.RunDialog(d, () => closed)
	}
	; Nothing is downloaded here: the user gets the programs from their web pages.
	Updates() {
		d := this.Dialog(Txt.ToolsTitle), closed := false
		d.AddText("w560", Txt.ToolsText)
		for tool in [["MPRESS", Txt.ToolPack, this.ToolPath("MPRESS"), Url.MPRESS], ["UPX", Txt.ToolPack, this.ToolPath("UPX"), Url.UPX]
			, ["Compile", Txt.ToolH, "", Url.Releases]] {
			path := tool[3] = "" ? "" : FullPath(tool[3])
			d.SetFont("w600"), d.AddText("xm y+18 w100 Section", tool[1]), d.SetFont("w400")
			d.AddText("x+4 ys w360", tool[2] ", " this.ToolState(path))
			d.AddText("xp y+2 w360 r1 +0x8080", this.DirOf(path)) ; SS_PATHELLIPSIS|SS_NOPREFIX
			this.AddPageButton(d, tool[4])
		}
		d.AddButton("xm y+18 w90 h28 Default", Txt.Close).OnEvent("Click", (*) => closed := true)
		d.OnEvent("Close", (*) => closed := true), d.OnEvent("Escape", (*) => closed := true)
		this.RunDialog(d, () => closed)
	}
	AddPageButton(d, page) => d.AddButton("x+10 ys w86 h28", Txt.WebPage).OnEvent("Click", (*) => this.Open(page))
	ToolState(path) {
		if path = ""
			return Format(Txt.ToolVersion, A_AhkVersion)
		if !FileExist(path)
			return Txt.ToolMissing
		try return Format(Txt.ToolVersion, FileGetVersion(path))
		return Txt.ToolInstalled
	}

	Close() {
		if !this.busy || this.closing ; Closed a second time: don't wait for the compilation.
			this.Quit()
		this.closing := true, this.Cancel()
		return true ; Keeps the window until then.
	}
	Quit() {
		if this.width
			Settings.Write("Width", this.width), Settings.Write("Height", this.height)
		this.SaveDirs()
		ExitApp(0)
	}
}
