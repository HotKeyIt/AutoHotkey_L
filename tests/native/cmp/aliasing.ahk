; Variables which change behind the back of an expression or loop: by reference, closures, globals, statics, callbacks.
#Include _cmp.ahk
#Requires AutoHotkey v2.0
g := 0
bump() {
	global g += 1
	return g
}
loopG(n) {
	s := ""
	while g < n
		s .= bump() g " "
	return s
}
p("loopG", loopG(3))
loopG2() {
	global g
	g := 0
	loop 3 {
		x := g
		setG(A_Index * 1.5)
		x += g
	}
	return [x, g]
}
setG(v) {
	global g := v
}
p("loopG2", loopG2())
gt() {
	global g
	g := 1
	r_ := g + setTxt() + g
	return r_
}
setTxt() {
	global g := "5"
	return 10
}
p("gt", gt())
gErr() {
	global g
	g := 1
	setTxt2()
	return g + 1
}
setTxt2() {
	global g := "text"
}
t("gErr", gErr)
gUnset() {
	global g
	g := 1
	delG()
	return g
}
delG() {
	global g := unset
}
t("gUnset", gUnset)
g := 0
byref() {
	n := 1
	r_ := &n
	s := n
	%r_% := 2.5, s .= "," n
	chg(r_), s .= "," n
	chg(&n), s .= "," n
	m := n, %r_% := "z", s .= "," m n
	return s
}
chg(&v) => v .= "+"
p("byref", byref())
two(&a, &b) {
	a := 1
	b += 1
	a += b
	return a . b
}
same() {
	x := 5
	return [two(&x, &x), x]
}
p("same", same())
clos() {
	i := 0
	inc() => ++i
	s := ""
	while i < 5
		s .= inc() i + inc() " "
	return s
}
p("clos", clos())
clos2() {
	v := 1
	set(x) => v := x
	a := v + (set("7"), 1) + v
	b := v . (set(2.5), "-") . v
	c := v * 2 + (set([1]), 0) + (v is Array)
	return [a, b, c]
}
p("clos2", clos2())
stat(k) {
	static v := 1
	if k = 1
		return v + stat(2) + v
	v := v * 10.5
	return 0
}
p("stat", [stat(1), stat(1)])
arrs(a) {
	b := a, a := [1], b[1] := "b"
	c := a, c.Push(2), a := a.Length
	return [a, b, c]
}
p("arrs", arrs([0]))
selfRef() {
	o := {v: 1}
	o.self := o, o.self.self.v += 1
	v := o.v, o.self := ""
	return v
}
p("selfRef", selfRef())
param(a, b) {
	a := b, b := a "x"
	swap(&a, &b)
	return a b
}
swap(&x, &y) {
	t_ := x, x := y, y := t_
}
p("param", [param(1, 2), param("a", 1.5)])
loopVar() {
	s := ""
	for x in [1, 2, 3] {
		y := x
		mod_(&x), s .= x y " "
	}
	return s
}
mod_(&v) => v *= 10
p("loopVar", loopVar())
idx() {
	s := ""
	loop 5 {
		skip()
		s .= A_Index
	}
	return s
}
skip() {
	A_Index++
}
p("idx", idx())
strs() {
	a := "abc", b := a, r1 := &a
	a .= "d", b .= %r1%, %r1% := b, a := a . a
	return [a, b]
}
p("strs", strs())
hold(s) {
	first := s . "1", s := "", other := StrRepeat("y", 50)
	return first . StrLen(other)
}
StrRepeat(c, n) {
	loop n
		s := (s ?? "") c
	return s
}
p("hold", hold(StrRepeat("x", 5)))
dynset(n) {
	i := 0
	loop 4 {
		i += 1
		if A_Index = 2
			%n% := 10
	}
	return i
}
p("dynset", dynset("i"))
free() {
	a := "keep" . 1
	b := (a, a := "", a . "new")
	c := f3(a := "x1", a := "x2", a)
	return [a, b, c]
}
f3(x, y, z) => x y z
p("free", free())
cb() {
	n := 0
	Sort("c,b,a", "D,", (a, b, *) => (n += 1, StrCompare(a, b)))
	return n > 0
}
p("cb", cb())
evil(a) {
	s := 0
	for i, v in a
		s += v, a[i] := "used", (i = 1 ? a.RemoveAt(2) : 0)
	return [s, a]
}
p("evil", evil([1, 2, 3, 4]))
class P2 {
	n := 0
	Val {
		get => ++this.n
	}
}
getters(o) => [o.Val + o.Val * o.Val, o.Val = o.Val, o.n]
p("getters", getters(P2()))
delInExpr() {
	x := Killer(&y := "alive")
	z := y . (x := 0) . y
	return z
}
class Killer {
	__New(ref) => this.ref := ref
	__Delete() => (r_ := this.ref, %r_% := "killed")
}
p("delInExpr", delInExpr())
#SingleInstance Off
