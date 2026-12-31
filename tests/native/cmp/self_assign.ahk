; A variable assigned to itself, or from an assignment to itself; copies must stay independent.
#Include _cmp.ahk
s1(a) => (a := a, a)
s2(a) => (a := (a := a) , a)
s3(a) => (a := (a .= 1), a)
s4(a) => (a := (a += 1), a)
s5(a) => (a := (1 && a), a)
s6(a) => (a := (a ? a : 0), a)
s7(a) => (a := a ?? 1, a)
s8(a) => (a .= a, a .= (a := a), a)
s9(a) {
	try a := a
	loop 3
		a := a
	return a
}
long(n) {
	loop n
		s := (s ?? "") "0123456789"
	return s
}
vals := [1, 2.5, "text", "12", "", long(100), [1], {x: 1}, Map()]
for i, f in [s1, s2, s3, s4, s5, s6, s7, s8, s9]
	for v in vals
		out(i "." A_Index ": " short(f, v))
short(f, v) {
	try
		x := f(v)
	catch as e
		return err(e)
	return x is String && StrLen(x) > 60 ? StrLen(x) SubStr(x, -8) : r(x)
}
; Two variables with one value.
copies(b) {
	c := (b .= b), c .= "c", b .= "b"
	d := e := b, d .= "d", e .= "e"
	return [b, c, d, e]
}
p("copies", copies("x")), p("copies n", copies(2)), p("copies long", StrLen(copies(long(50))[4]))
inc(b) {
	c := (b .= b), ++c
	d := b, d++, e := (d := "5"), e += 1
	return [b, c, d, e]
}
p("inc", inc(2)), p("inc s", inc("3"))
elem(a) {
	a[1] := a[1], a[2] := a[1], a[1] .= "z"
	x := a[2], x .= "y", a := a[1]
	return [a, x]
}
p("elem", elem(["q", 0])), p("elem n", elem([1, 0]))
objs(o) {
	o := o, o.p := o.p, o := (o.q := o)
	r_ := o.q == o, o.q := ""
	return [r_, o]
}
p("objs", objs({p: "v"}))
hold(o) {
	o := [o], o := o[1], o := [o, o], o := o[2]
	return o
}
p("hold", hold({k: long(3)})), p("hold s", hold("str"))
loopItem(m) {
	s := ""
	for k, v in m {
		b := v
		try b := b
		v := v, k := k, s .= k b v " "
	}
	return s
}
p("loopItem", loopItem(Map("a", 1, "b", "two", 3, 4.5)))
swap(a, b) {
	c := a, a := b, b := c, a := (b := a)
	return [a, b, c]
}
p("swap", swap("one", long(2))), p("swap n", swap(1, 2.5))
ref(&x) => (x := x, x .= x, x := (x := x))
v := "r", ref(&v), p("ref", v), v := 7, ref(&v), p("ref n", v)
global g := "glob"
gl() {
	global g
	g := g, g := (g .= g)
	return g
}
p("gl", gl())
stat() {
	static n := "s"
	return n := (n := n . "s")
}
p("stat", stat() stat())
#SingleInstance Off
