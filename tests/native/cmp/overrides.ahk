; Built-in classes, methods and functions which the script replaces or extends: no shortcut may ignore that.
#Include _cmp.ahk
len(a) => a.Length
item(a, i) => a[i]
each(a) {
	s := ""
	for v in a
		s .= v ","
	return s
}
class MyArr extends Array {
	__Item[i] {
		get => "<" (this.Has(i) ? super[i] : "none") ">"
		set => super[i] := value "!"
	}
	Push(v*) {
		out("  push " v.Length)
		super.Push(v*)
	}
	Length => super.Length + 100
}
work(a) {
	a.Push(1, 2), a[1] := "x", a[2] .= "y"
	return [a[1], a[2], a[9], a.Length, each(a)]
}
p("MyArr", work(MyArr())), t("Array", () => work([]))
class MyMap extends Map {
	__Item[k] {
		get => this.Has(k) ? super[k] : (super[k] := "auto " k)
	}
	Has(k) => super.Has(k)
}
mw(m) => [m["a"], m.Count, m["b"] := 2, m["b"], m.Count]
p("MyMap", mw(MyMap())), t("Map", () => mw(Map()))
class Own extends Array {
	__Enum(n) {
		i := 3
		return (&a, &b := 0) => i ? (a := i--, b := "b" a, true) : false
	}
}
p("Own", each(Own(7, 8))), p("Own var", [Own(1)*])
; Methods and properties of a class and of single objects change while a loop runs.
class C {
	v := 1
	Get() => this.v
	P => "class P"
}
chg(o) {
	s := ""
	loop 4 {
		s .= o.Get() " "
		if A_Index = 1
			C.Prototype.DefineProp("Get", {call: (this) => "new" this.v})
		if A_Index = 2
			o.DefineProp("Get", {call: (this) => "own"})
		if A_Index = 3
			o.DeleteProp("Get"), o.v := 2.5
	}
	return s
}
p("chg", chg(C()))
base_(o) {
	s := ""
	loop 3 {
		s .= o.P " "
		if A_Index = 1
			o.Base := {P: "other base"}
		else
			o.DefineProp("P", {get: (this) => "getter"})
	}
	return s
}
p("base", base_(C()))
; Properties for strings, numbers and arrays.
defp(o, n, d) => ({}.DefineProp)(o, n, d)
defp(String.Prototype, "Length", {get: StrLen})
defp(String.Prototype, "__Item", {get: (s, i) => SubStr(s, i, 1)})
defp(Integer.Prototype, "Times", {call: (n, f) => (r_ := "", loopN(n, f))})
loopN(n, f) {
	s := ""
	loop n
		s .= f(A_Index)
	return s
}
p("str", [len("hello"), item("hello", 2)]), p("num", (3).Times(i => i * i))
t("float times", () => (1.5).Times(i => i))
Array.Prototype.DefineProp("Sum", {call: sumOf})
sumOf(a) {
	s := 0
	for v in a
		s += v
	return s
}
p("sum", [[1, 2, 3].Sum(), [1.5, "2"].Sum()])
; Replaced built-in methods and accessors of Array and Map.
old := Array.Prototype.GetOwnPropDesc("Length")
Array.Prototype.DefineProp("Length", {get: (a) => -1})
p("Length", len([1, 2])), Array.Prototype.DefineProp("Length", old), p("Length", len([1, 2]))
oldI := Array.Prototype.GetOwnPropDesc("__Item")
Array.Prototype.DefineProp("__Item", {get: (a, i) => "item " i, set: (a, v, i) => out("  set " v " " i)})
setIt(a) => (a[5] := 6, a[7])
q1 := item(["real"], 1), q2 := setIt([])
Array.Prototype.DefineProp("__Item", oldI)
p("__Item", q1 q2)
oldE := Array.Prototype.GetOwnPropDesc("__Enum")
Array.Prototype.DefineProp("__Enum", {call: (a, n) => (&x) => false})
q1 := each([1, 2, 3])
Array.Prototype.DefineProp("__Enum", oldE)
p("__Enum", [q1, each([1, 2, 3])])
; Functions of the script with the names of built-in ones.
StrLen(s) => "my StrLen"
Max(a, b) => "my Max " a b
p("own functions", [StrLen("abc"), Max(1, 2), "zz".Length])
InStr_(x) => InStr(x, "a")
nested() {
	InStr(a, b) => "local InStr"
	return InStr("x", "y")
}
p("nested", nested())
p("InStr", InStr_("ba"))
class Num {
	__New(n) => this.n := n
	Add(o) => Num(this.n + (o is Num ? o.n : o))
}
p("Num", Num(1).Add(2).Add(Num(3.5)).n)
; Truth of objects and overridden members in conditions.
class Falsy {
	__Item[i] => 0
	Zero => ""
	No() => 0
}
tr(o) => [o ? 1 : 0, o[1] ? 1 : 0, o.Zero ? 1 : 0, o.No() ? 1 : 0, !o.No()]
p("truth", tr(Falsy()))
#SingleInstance Off
