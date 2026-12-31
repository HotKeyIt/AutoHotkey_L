; Bugs which tests\native\fuzz.py found, reduced.
#Include _cmp.ahk
class S {
	pr {
		set => this.f := value
	}
}
f1(a, b, c) { ; Map.Get returns the variable itself.
	mp := Map("k", 1)
	r1 := r(S().pr := mp.Get(1, b)) mp.Get(2, c)
	n() => b c
	return [r1, n()]
}
f2(a, b := a) { ; IsSet counts as a call for the line of an error.
	switch a {
	case IsSet(b):
	case x:
	}
}
f3(y) {
	global g
	g := 1, g .= "", g .= y ; Appending to a number
	return g
}
f4(y) {
	global g
	g := "ab", g .= SubStr(y, 1, 2) ; Not terminated
	return g
}
f5(a, b) { ; Error without a value of its own
	c := (a + b) * 2
	return c + 1
}
f6(c, z) => (c ? 63 : z) * n0(z := unset)
f7(c, z) => (c ? z : 63) * n0(z := unset)
n0(p*) => p.Length
f8(c, y) => ((c && y) & n0(y := unset))
f9(a, b) => (a . (b . 1)) . (1 // 0)
f11(a) {
	loop 3 {
		loop 3
			if A_Index = a
				break 2
			else
				r2 := A_Index
	}
	nested(q) {
		return q
	}
	return [r2?, nested(3)]
}
f12() => StrSplit(1.5, 2.5).Length StrSplit("a2b", 2).Length
f13(&a) {
	; v2.1 only: return unset
	a := 1
}
class Counted {
	static count := 0
	__New() => Counted.count++
	__Delete() => Counted.count--
}
f14(a, b := "") { ; The value isn't returned if Finally throws an error.
	try {
		try return a
		finally throw Error("x")
	} catch
		b .= "caught"
	if b != "caught"
		return b
}
f15() {
	try return Counted()
	finally throw Error("x")
}
t "f1", () => f1(1, "text", 2.5)
t "f2", () => f2(7, 1)
t "f3", () => f3(5)
t "f4", () => f4("cdef")
t "f5", () => f5(1, "x")
t "f6", () => f6(0, 2.5)
t "f6", () => f6(1, 2.5)
t "f7", () => f7(1, 5)
t "f8", () => f8(1, 5)
t "f9", () => f9({}, [])
t "f9", () => f9("", [])
t "f11", () => f11(2)
t "f12", f12
t "f13", () => f13(&z)
#SingleInstance Off
t "f14", () => f14(Counted()) Counted.count
t "f14", () => f14(StrReplace("abc", "b", "x"), "y") Counted.count
t "f14", () => f14([], 1) Counted.count
t "f15", f15
t "f15", () => Counted.count
