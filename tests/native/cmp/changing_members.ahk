; Values read from properties and items while the objects they are from change; call sites which see changing classes.
#Include _cmp.ahk
class Del {
	__New(n) => this.n := n
	__Delete() => out("del " this.n)
}
class A {
	v := "text of A which is long enough"
	m(x) => "A.m" x
	g => "A.g"
	static s := 1
}
class B extends A {
	m(x) => "B" super.m(x)
}
class C {
	m(x) => "C.m" x
	g {
		get => (this.v := "changed by the getter", 1)
	}
	v := "text of C which is long enough"
}
f1(o) => o.v . o.g . o.v
f2(o) => [o.v, o.v := "new value of the property", o.v]
f3(o, n) {
	return o.v . chg(o) . o.v
}
chg(o) {
	o.v := "changed by a function " StrLen(o.v)
	return " - "
}
f4(list) {
	s := ""
	for o in list
		s .= o.m(A_Index) "," o.g ";"
	return s
}
f5(o) {
	s := ""
	loop 6 {
		s .= o.m(A_Index) " "
		if A_Index = 2
			A.Prototype.DefineProp("m", {call: (this, x) => "new" x})
		else if A_Index = 3
			o.base := C.Prototype
		else if A_Index = 4
			o.DefineProp("m", {call: (this, x) => "own" x})
		else if A_Index = 5
			o.DeleteProp("m")
	}
	return s
}
f6(a) {
	out "in f6"
	a := 1
	out "f6 end"
	return a
}
f7(a) {
	x := a[1]
	a[1] := "replaced"
	y := [x, a[1], (a[1] := "again") . x]
	a.Length := 0
	return [x, y*]
}
f8(a) => a[1] . (a.Length := 0) . "."
f9(o) {
	x := o.d
	o.d := Del("second")
	out "f9 " x.n
	x := 0
	out "f9b"
	(o.d := Del("third"), out("f9c"))
	return o.d.n
}
f10(o) {
	loop 4 {
		; v2.1 only: out o.p?.n ?? "unset"
		switch A_Index {
		case 1: o.p := {n: 1}
		case 2: A.Prototype.p := {n: 2}, o.DeleteProp("p")
		case 3: A.Prototype.DeleteProp("p")
		}
	}
}
f11(o) {
	r := []
	loop 5 {
		try
			o.q := A_Index, r.Push(o.q)
		catch as e
			r.Push(Type(e))
		switch A_Index {
		case 1: o.DeleteProp("q"), A.Prototype.DefineProp("q", {get: (this) => "getter"})
		case 2: A.Prototype.DefineProp("q", {set: (this, v) => this.qq := v})
		case 3: A.Prototype.DeleteProp("q"), A.Prototype.DefineProp("__Set", {call: (this, n, ps, v) => out("__Set " n)})
		case 4: A.Prototype.DeleteProp("__Set")
		}
	}
	return r
}
f12(s) {
	t := SubStr(s, 2, 3), u := t, t .= "x"
	v := SubStr(s, 1, 2) . SubStr(s, 3), w := Trim(SubStr(s, 1, 4))
	return [t, u, v, w, SubStr(s, 2, 2) = "bc", SubStr(s, 2, 2) == "BC", StrLen(SubStr(s, 3))]
}
f13(m) {
	x := m["k"]
	m["k"] := "other text which is long enough"
	return x . m["k"] . (m.Delete("k") . m.Count)
}
f14(&x, y) {
	x := SubStr(y, 2, 2)
	return x
}
f15(cls) => cls().m(1)
f16() {
	static n := 0
	return ++n
}
f17() {
	s := ""
	for f in [StrLen, (x) => x "u", f16.Bind(), Max.Bind(5), "".Base.HasOwnProp.Bind("")]
		try s .= f("3") " "
		catch as e
			s .= Type(e) " "
	return s
}
t "f1", () => f1(A())
t "f1c", () => f1(C())
t "f2", () => f2(A())
t "f3", () => f3(A(), 1)
t "f4", () => f4([A(), B(), C(), A(), {base: B.Prototype}, C()])
t "f5", () => f5(A())
t "f5b", () => f5(B())
t "f4b", () => f4([A(), B()])
t "f6", () => f6([Del("item")])
t "f6b", () => f6(Del("direct"))
t "f7", () => f7(["a string which is long enough to be allocated"])
t "f8", () => f8(["a string which is long enough to be allocated"])
t "f9", () => f9({d: Del("first")})
t "f10", () => f10(A())
t "f11", () => f11(A())
t "f12", () => f12("abcdef")
t "f12b", () => f12("a")
t "f13", () => f13(Map("k", "a string which is long enough to be allocated"))
t "f14", () => [f14(&z, "abcdef"), z]
t "f15", () => f15(A) f15(B) f15(C)
A.DefineProp("Call", {call: (cls, p*) => C()})
t "f15b", () => f15(A) f15(B)
t "f17", f17
#SingleInstance Off
