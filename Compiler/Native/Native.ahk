; Native code: compiles the C++ code written by "AutoHotkey.exe /EmitNative" and puts it into a compiled
; script (or AutoHotkey exe/dll). See NATIVE.md.
;   Native.ahk compile <in.cpp> <out.dll> <32|64>
;   Native.ahk merge <target.exe|dll|bin> <module.dll>
;   Native.ahk build <target> <script.ahk> <AhkExe> [/keep dir]
; Exit code 0 = ok, 1 = error (message on stderr). Never shows a window.
;
; The C++ compiler is Clang with its linker, as a dll which Compile.exe contains (clang\ahkcc.cpp).  It uses no other file: no headers
; and libraries. native_crt.cpp has the few functions which the compiler may call by itself.
#Requires AutoHotkey v2.0
#NoTrayIcon
#SingleInstance Off
OnError(Fatal)
OnExit(Cleanup)
#Include NativeLib.ahk

Main()
ExitApp(0)

Main() {
	a := A_Args, n := a.Length, command := n ? a[1] : ""
	if command = "/cc" && n = 3 ; A helper, see NativeLib.ahk
		Clang.Help(a[2], a[3])
	if command = "compile" && n = 4 && (a[4] = 32 || a[4] = 64)
		CompileModule(FullPath(a[2]), FullPath(a[3]), Integer(a[4]))
	else if command = "merge" && n = 3
		MergeModule(FullPath(a[2]), FullPath(a[3]))
	else if command = "build" && (n = 4 || n = 6 && a[5] = "/keep")
		BuildNative(FullPath(a[2]), FullPath(a[3]), FullPath(a[4]), n = 6 ? FullPath(a[6]) : "")
	else
		Fail("Usage:`n"
			. "  Native.ahk compile <in.cpp> <out.dll> <32|64>`n"
			. "  Native.ahk merge <target.exe|dll|bin> <module.dll>`n"
			. "  Native.ahk build <target> <script.ahk> <AhkExe> [/keep dir]")
}

Fatal(e, *) {
	try Print("Error: " e.Message (e.Extra = "" ? "" : ": " e.Extra) (e.HasOwnProp("User") ? "" : " (" e.What ", line " e.Line ")") "`n", true)
	ExitApp(1)
}
