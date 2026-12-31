#SingleInstance Off
; Assigning unset: the variable becomes unset, whatever the value went through.
#Include _cmp.ahk
run1(name, f) {
	try out(name " " f())
	catch as e
		out(name " " err(e))
}
run1("a", a1), run1("b", a2), run1("c", a3), run1("d", a4), run1("e", a5), run1("f", a6), run1("g", a7), run1("h", a8), run1("i", a9), run1("j", a10), run1("k", a11), run1("l", a12), run1("m", a13), run1("n", a14)
a1(b := 2) {
	b := x?, 0
	return r(b?)
}
a2(b := 2) {
	b := (x?)
	return r(b?)
}
a3(b := 2) {
	try b := (x?)
	return r(b?)
}
a4(b := 2) {
	b := (1, x?)
	return r(b?)
}
a5(b := 2) {
	b := 1 ? (x?) : 3
	return r(b?)
}
a6(b := 2) {
	c := b := (x?)
	return r(b?) r(c?)
}
a7(b := 2) {
	static s := 5
	s := (x?)
	return r(s?)
}
a8(b := 2) {
	c := 3, b := (x?), c := (b?)
	return r(b?) r(c?)
}
a9(b := 2) {
	global gg := 7
	gg := (x?)
	return r(gg?)
}
a10(b := 2) {
	b := ((x?))
	(b := (x?))
	return r(b?)
}
a11(b := 2) {
	c := [(x?), 1]
	return r(c)
}
a12(b := 2) {
	ref := &b
	%ref% := (x?)
	return r(b?)
}
a13(b := 2) {
	o := {}
	o.p := (x?)
	return r(o.p)
}
a14(b := 2) {
	f := () => b
	b := (x?)
	return r(b?) f()
}
g := 5
try g := (nothing?)
out("global " r(g?))
g := 5
try g := (none?)
out("global " r(g?))
none := unset
a := 1
a := (nothing2?)
out("global " r(a?))
