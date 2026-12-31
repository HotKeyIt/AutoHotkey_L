; Error objects: message, What, Extra, line and call stack, for errors raised by operators, built-ins and throw.
#Include _cmp.ahk
; The stack without paths: "file (line) : [function] code".
stack(e) {
	s := ""
	loop parse e.Stack, "`n", "`r"
		if A_LoopField != ""
			s .= "`n    " RegExReplace(A_LoopField, "^.*?([^\\]+\.ahk \(\d+\))", "$1")
	return s
}
show(label, fn) {
	try
		fn()
	catch as e
		out(label ": " err(e) " file=" (e.File = A_LineFile ? "main" : "other") stack(e))
	else
		out(label ": no error")
}
add(a, b) {
	c := 1
	return a + b
}
mid(x) {
	y := x
	z := add(y, 1)
	return z
}
show("add", () => mid("x"))
show("direct", () => add("q", 1))
div(a, b) => a // b
callDiv(n) {
	loop n
		x := div(1, 2 - A_Index)
	return x
}
show("div", () => callDiv(5))
manual(k) {
	if k = 1
		throw ValueError("msg", "what", "extra")
	if k = 2
		throw Error("plain")
	if k = 3
		throw Error("level", -1)
	if k = 4
		throw Error("level2", -2, 5)
	if k = 5
		throw Error()
	e := TypeError("made earlier")
	x := 1
	throw e
}
wrap(k) {
	manual(k)
}
wrap2(k) {
	wrap(k)
}
loop 6
	show("manual " A_Index, wrap2.Bind(A_Index))
multi(a,
	b) {
	x := a
		+ 1
		+ b
	return x
}
show("multi 1", () => multi("a", 1)), show("multi 2", () => multi(1, "b"))
blocks(k) {
	if k = 1 {
		loop 2 {
			for v in ["a"] {
				if A_Index = 1
					(v + 1)
			}
		}
	} else if k + ("x")
		return
	else
		return 5
}
show("blocks 1", () => blocks(1)), show("blocks 2", () => blocks(2))
conds(k) {
	while k = 1 ? ("w") + 1 : 0
		k := 0
	loop k = 2 ? ("l") * 1 : 1
		n := 1
	until k = 3 ? ("u") - 1 : 1
	for x in k = 4 ? 4 : []
		n := x
	switch k = 5 ? -("s") : 1 {
	case k = 6 ? ~("c") : 2:
		n := 5
	}
	try
		n := 1
	finally
		n := k = 7 ? !("f") + ("f") : 1
	return k = 8 ? k.none : k = 9 ? nofn.call() : [][1]
}
if 0
	nofn := 1
loop 10
	show("conds " A_Index, conds.Bind(A_Index))
builtin(k) {
	switch k {
	case 1: return SubStr("a", "b")
	case 2: return Mod(1, 0)
	case 3: return InStr("a", "")
	case 4: return [].Pop()
	case 5: return Map()["k"]
	case 6: return NumGet(0, "int")
	case 7: return StrLen([])
	case 8: return Chr("x")
	case 9: return {}.a.b
	case 10: return {}.m()
	case 11: return (5)()
	case 12: return Integer("abc")
	case 13: return FileRead("Z:\no such file")
	case 14: return "a".b
	case 15: return %"abc" "def"%
	}
}
loop 15
	show("builtin " A_Index, builtin.Bind(A_Index))
class C {
	v := 1
	M(x) {
		return this.v + x
	}
	P {
		get {
			return this.M("p")
		}
		set {
			this.v := value
			throw Error("in set")
		}
	}
	static S() => this.none
	I := IndexError.Prototype.Base = Error.Prototype
	__New(b := 0) {
		if b
			this.x.y := 1
	}
	__Item[i] => i / 0
	__Delete() {
		if this.v = 7
			throw Error("in delete")
	}
}
show("method", () => C().M("m")), show("prop", () => C().P), show("set", () => C().P := 2), show("static", () => C.S())
show("new", () => C(1)), show("item", () => C()[3]), show("bound", ObjBindMethod(C(), "M", "bm"))
outer(x) {
	inner(y) {
		return x + y
	}
	arrow := (z) => inner(z)
	return arrow("closure")
}
show("closure", () => outer(1))
rec(n) {
	if n = 0
		return n.bad
	return rec(n - 1)
}
show("rec", () => rec(3))
def(a, b := a + ("d")) {
	return b
}
show("default", () => def(1))
stat() {
	static v := ("st") + 1
	return v
}
show("static init", stat)
show("callback", () => Sort("b,a", "D,", (a, b, *) => a + b))
show("regex", () => RegExReplace("abc", "b(?CcalloutFn)", ""))
calloutFn(m, *) {
	return m[0] + 1
}
unsetArg(a?, b?) {
	c := 1
	return add(a?, b ?? "none")
}
show("unset arg", () => unsetArg()), show("unset arg 2", () => unsetArg(1))
props() {
	e := ValueError("m", "w", "x")
	s := ""
	for k in e.OwnProps()
		s .= k " "
	return s e.Line " " Type(e.Extra)
}
p("props", props())
lines() {
	a := A_LineNumber
	b := A_LineNumber
	return [a, b, A_LineNumber]
}
p("lines", lines())
oneline() {
	x := 1, y := 2, z := x + ("s"), x := 3
}
show("oneline", oneline)
nested(x) => add(add(1, 2), add(x, add(3, 4)))
show("nested", () => nested("n"))
show("top", () => ("t") + 1)
#SingleInstance Off
