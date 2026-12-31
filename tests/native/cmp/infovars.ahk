; A_ThisFunc, A_LineNumber, A_LineFile, function objects and names inside every kind of function.
#Include _cmp.ahk
fn() => A_ThisFunc
p("fn", fn())
big() {
	a := A_ThisFunc
	fn()
	inner() {
		return A_ThisFunc
	}
	arrow := () => A_ThisFunc
	named := nm() => A_ThisFunc
	return [a, inner(), arrow(), named(), A_ThisFunc]
}
p("big", big())
class C {
	M() => A_ThisFunc
	static S() => A_ThisFunc
	P => A_ThisFunc
	Q {
		set => out("  " A_ThisFunc)
	}
	__New() => out("  " A_ThisFunc)
	__Item[i] => A_ThisFunc
	x := A_ThisFunc
	class N {
		M() => A_ThisFunc
	}
}
o := C(), o.Q := 1
p("class", [o.M(), C.S(), o.P, o[1], o.x, C.N().M()])
p("outside", A_ThisFunc)
lines(x) {
	a := A_LineNumber
	if x
		b := A_LineNumber
	else b := A_LineNumber
	c := x ? A_LineNumber
		: A_LineNumber
	return [a, b, c]
}
p("lines", [lines(1), lines(0)])
p("line", A_LineNumber)
thisFile() => SubStr(A_LineFile, InStr(A_LineFile, "\", , -1) + 1) " " A_ScriptName
p("file", thisFile())
dflt(a := A_ThisFunc, b := A_LineNumber) => [a, b]
p("dflt", dflt())
stat() {
	static n := A_ThisFunc
	return n
}
p("stat", stat())
idx(f) {
	loop 2
		s := (s ?? "") f() A_Index
	return s
}
p("idx", idx(() => A_Index))
sets() {
	StrCompare("a", "b")
	k := A_KeyDelay, SetKeyDelay(k + 1), r_ := A_KeyDelay - k, SetKeyDelay(k)
	A_FileEncoding := "UTF-8"
	CoordMode("Mouse", "Screen")
	return [r_, A_FileEncoding, A_CoordModeMouse]
}
p("sets", sets()), p("sets after", [A_FileEncoding, A_CoordModeMouse])
consts() => [true, false, true + 1, false . "", A_Space, A_Tab, A_PtrSize = 4 || A_PtrSize = 8, A_IsCompiled]
p("consts", consts())
desc(f) => [f.Name, Type(f), f.IsBuiltIn, f.MinParams, f.MaxParams]
p("desc", [desc(big), desc(StrLen), desc(C.Prototype.M), desc(C.S)])
wd() {
	old := A_WorkingDir
	A_WorkingDir := "C:\"
	r_ := A_WorkingDir
	SetWorkingDir(old)
	return r_
}
p("wd", wd())
err_() {
	try FileRead("Z:\nofile")
	return A_LastError
}
p("lasterror", err_())
#SingleInstance Off
