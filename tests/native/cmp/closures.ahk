; Closures: counters, sharing, loops, nesting, objects, recursion, and nested functions which are not closures.
#Include _cmp.ahk
counter(start := 0) {
	n := start
	inc() => ++n
	get() => n
	return [inc, get]
}
a := counter(), b := counter(10)
a[1](), a[1](), b[1](), p("counter", [a[2](), b[2]()])
types(v) {
	set(x) => v := x
	get() => v
	s := Type(get()) " "
	for x in [1.5, "s", [1], 3]
		set(x), s .= Type(v) " "
	v += 1
	return s get()
}
p("types", types(1))
; All closures made in one call share the variables.
loops() {
	fs := []
	for i in [1, 2, 3] {
		x := i * 10
		fs.Push(() => x + (i ?? 0.5))
	}
	x := 1
	s := ""
	for f in fs
		s .= f() " "
	return s
}
t("loops", loops)
mk(i) => () => i
loops2() {
	fs := [], s := ""
	loop 3
		fs.Push(mk(A_Index))
	for f in fs
		s .= f() " "
	return s
}
p("loops2", loops2())
; Nesting over several levels.
l1(a) {
	l2(b) {
		l3(c) {
			a += 1, b .= c
			return a "," b "," c
		}
		return [l3, () => a b]
	}
	return l2
}
f := l1(1)("x"), p("nest", [f[1]("y"), f[1]("z"), f[2]()])
; Nested functions can call each other and themselves; the outer function's variables are per call.
outer(n) {
	even(k) => k = 0 ? true : odd(k - 1)
	odd(k) => k = 0 ? false : even(k - 1)
	fact(k) => k < 2 ? 1 : k * fact(k - 1)
	return [even(n), odd(n), fact(n)]
}
p("outer", outer(5)), p("outer", outer(6))
recur(n) {
	x := n
	show() => x
	if n > 0
		sub := recur(n - 1)
	return show() . (sub ?? "")
}
p("recur", recur(4))
; A parameter captured and changed after the closure is made.
cap(v) {
	f := () => v
	v .= "!"
	r1 := f()
	v := 5
	return [r1, f()]
}
p("cap", cap("a")), p("cap", cap(1))
adder(x) => y => x + y
p("adder", [adder(1)(2), adder("5")(2.5), adder(1.5)(1)])
compose(f, g) => (x*) => f(g(x*))
p("compose", compose(x => x * 2, (a, b) => a + b)(3, 4))
apply(arr, f) {
	res := []
	for v in arr
		res.Push(f(v))
	return res
}
scale(arr, by) => apply(arr, v => v * by)
p("scale", scale([1, 2.5, "3"], 2)), t("scale bad", () => scale([1, "x"], 2))
; By-reference parameter of the outer function.
refOut(&o) {
	set(v) => o := v
	return set
}
useRef() {
	z := "before"
	s := refOut(&z)
	s("after")
	return z
}
p("useRef", useRef())
; Unset captured variables.
uns() {
	get() => IsSet(late) ? late : "unset"
	r1 := get()
	late := 1
	return [r1, get()]
}
p("uns", uns())
unsErr() {
	get() => never
	return get()
	never := 1
}
t("unsErr", unsErr)
; Methods.
class C {
	v := 1
	Make() {
		me := this
		return () => (me.v++, this.v)
	}
	Each(f) {
		loop 3
			f(A_Index)
	}
}
o := C(), m := o.Make(), m(), p("method", [m(), o.v])
sum := 0
summer() {
	total := 0
	C().Each(i => total += i)
	return total
}
p("summer", summer())
; Function definition expressions.
; (v2.1 only)
names() {
	nested() => 1
	static snested() => 1
	arrow := () => n1
	n1 := 1
	return [nested.Name, snested.Name, arrow.Name, Type(nested), Type(arrow), Type(snested)]
}
p("names", names())
; A closure outlives the function and releases its variables.
class D {
	__Delete() => out("  D deleted")
}
life() {
	d_ := D()
	return () => (d_, "alive")
}
x := life(), p("life", x()), x := "", out("after")
#SingleInstance Off
