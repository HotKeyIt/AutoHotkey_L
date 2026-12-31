; By-reference parameters with locals, globals, statics, properties, recursion, and references as values.
#Include _cmp.ahk
inc(&x, by := 1) {
	x += by
}
twoRefs(&a, &b) {
	a := 1, b := 2
	return a . b
}
swap(&a, &b) => (tmp := a, a := b, b := tmp, 0)
loc() {
	x := 5, y := "s", z := 1.5
	inc(&x), inc(&z, 2), swap(&x, &y)
	return [x, y, z]
}
p("loc", loc())
same() {
	x := 0
	s := twoRefs(&x, &x)
	return [x, s]
}
p("same var", same())
gl := 10, inc(&gl), inc(&gl, "3"), p("global", gl)
new_(&v) {
	v := "assigned"
}
useNew() {
	new_(&n)
	return n
}
p("new var", useNew())
readUnset(&v) => IsSet(v) ? v : "unset"
p("readUnset", readUnset(&nothing))
t("byval error", () => (f := inc)(5)), t("missing", () => (f := inc)())
st(&x?) {
	static n := 0
	x := ++n
	inc(&n, 10)
	return n
}
p("static", [st(&q1), st(&q2), q1, q2, st()])
; Recursion where a local is passed by reference to the same function.
rec(n, &acc) {
	if n = 0
		return acc
	loc := acc . n
	r_ := rec(n - 1, &loc)
	acc := acc . "<" loc ">"
	return r_
}
a1 := "", p("rec", rec(3, &a1)), p("a1", a1)
fibr(n, &out_) {
	if n < 2
		return (out_ := n, 0)
	fibr(n - 1, &x), fibr(n - 2, &y)
	out_ := x + y
}
fibr(15, &f15), p("fib", f15)
cntr(n, &c) {
	c++
	if n > 0
		cntr(n - 1, &c), cntr(n - 1, &c)
}
c := 0, cntr(6, &c), p("cntr", c)
; The variable changes type by reference while the caller holds it as an integer.
chg(&v, to) {
	v := to
}
types() {
	i := 1, s := ""
	i += 1
	for to in [2.5, "str", [1], 7] {
		chg(&i, to)
		s .= Type(i) " "
	}
	i += 1
	return s i
}
p("types", types())
late(x) => x + (inc(&x, 100), 1) + x
p("late", late(1)), p("late f", late(0.5))
; References as values.
refs() {
	x := 1, r1 := &x, r2 := &x
	%r1% := 5
	%r2% .= "a"
	chg(r1, %r1% "b")
	return [x, %r1% == x, r1 is VarRef]
}
p("refs", refs())
arrRefs() {
	a := []
	loop 3
		v := A_Index, a.Push(&v)
	%a[1]% += 10
	return [v, %a[3]%]
}
p("arrRefs", arrRefs())
retRef() {
	x := "kept"
	return &x
}
rr := retRef(), p("retRef", %rr%), %rr% := 5, p("retRef2", %rr%)
opt(&o?) {
	had := IsSet(o)
	o := "out"
	return had
}
p("opt", opt()), oo := 1, p("opt", [opt(&oo), oo])
; Objects with __Value work as references, and references to properties.
class V {
	val := 3
	__Value {
		get => this.val ; Doesn't show when it is called: for x += n the interpreter calls it twice, native code once (accepted difference).
		set => (out("  set " r(value)), this.val := value)
	}
}
vo := V(), inc(vo, 4), p("virtual", vo.val)
; v2.1 only: ob := {p: 5}, inc(&ob.p, 2), p("prop ref", ob)
; Built-in functions with output variables.
bi() {
	SplitPath("C:\dir\name.ext", &n, &d, &e, &nn, &dr)
	p := RegExMatch("abc123", "(\w)(\d+)", &m)
	s := StrReplace("aXbXc", "X", "-", , &cnt)
	return [n, d, e, nn, dr, p, m[1], m[2], s, cnt]
}
p("bi", bi())
; Variadic with references, and a reference stored in a closure.
allInc(rs*) {
	for x in rs
		%x% += 1
}
va() {
	x := 1, y := 2.5
	allInc(&x, &y, &x)
	return [x, y]
}
p("va", va())
byrefClosure(&x) {
	f() => ++x
	f(), f()
	return f
}
bc() {
	n := 1
	g := byrefClosure(&n)
	g()
	return n
}
p("closure", bc())
for k in ["a", "b"]
	inc(&total := 5), p("inline", total)
nested(&x) => (inner(&x), x)
inner(&x) => x *= 2
nn := 21, p("nested", nested(&nn))
#SingleInstance Off
