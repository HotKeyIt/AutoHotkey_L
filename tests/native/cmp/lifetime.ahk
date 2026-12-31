; When objects are released: locals, temporaries, parameters, results, overwritten variables, errors.
#Include _cmp.ahk
class D {
	__New(n) => (this.n := n, out("  +" n))
	__Delete() => out("  -" this.n)
	Self() => this
	Val(x := 0) => this.n
	Prop => this.n
}
locals() {
	a := D("a"), b := D("b"), c := D("c")
	out("  body")
}
locals(), out("locals done")
early() {
	a := D("a")
	a := D("a2")
	out("  replaced")
	a := ""
	out("  cleared")
}
early()
temps() {
	x := D("t1").Val() . D("t2").Val()
	out("  after " x)
	D("t3"), out("  same line")
	D("t4").Self().Self()
	out("  next line")
	y := (D("t5"), D("t6").Prop)
	out("  end " y)
}
temps()
condTemp() {
	if D("if").Val() = "if"
		out("  in if")
	while D("w" A_Index).Val() != "w2"
		out("  in while")
	switch D("sw").Val() {
	case D("c1").Val(): out("  c1")
	case "sw": out("  in case")
	}
	loop D("3").Val() - 2
		out("  in loop")
	for x in [D("e1"), D("e2")]
		out("  in for " x.n)
	out("  end")
}
condTemp()
ret() {
	o := D("r")
	return o
}
ret(), out("discarded"), x := ret(), out("kept"), x := 0
ret2() {
	o := D("r2"), other := D("other")
	return o.Val() "!"
}
p("ret2", ret2())
ret3() {
	return D("r3").Val()
}
p("ret3", ret3())
param(o) {
	o := 5
	out("  param cleared")
	return o
}
param(D("p")), out("--"), k := D("k"), param(k), out("still"), k := ""
param2(o, q) {
	out("  in param2")
}
param2(D("p1"), D("p2")), out("--")
arr() {
	a := [D("i1"), D("i2"), D("i3")]
	a[2] := 0
	out("  item replaced")
	a.Pop()
	out("  popped")
	a.Push(D("i4"))
}
arr(), out("--")
loops() {
	loop 3 {
		o := D("l" A_Index)
		if A_Index = 2
			continue
		out("  iter")
	}
	out("  loop done")
}
loops()
thr() {
	o := D("thr"), q := D("thr2")
	throw ValueError("x")
}
try thr()
catch
	out("caught")
thr2() {
	return f3(D("arg1"), D("arg2"), ("x") + 1)
}
f3(a, b, c) => 0
try thr2()
catch
	out("caught2")
cat() {
	x := "a" . D("c1").Val() . "b" . D("c2").Val()
	out("  " x)
}
cat()
asg() {
	o := {}
	o.p := D("prop")
	o.p := D("prop2")
	out("  prop replaced")
	v := o.p := D("prop3")
	out("  " v.n)
}
asg(), out("--")
clos() {
	c := D("cap")
	return () => c.n
}
f := clos(), out("made"), p("f", f()), f := unset, out("released")
swap() {
	a := D("sa"), b := D("sb")
	tmp := a, a := b, b := tmp
	out("  " a.n b.n)
	a := unset
	out("  a unset")
}
swap()
rec(n) {
	o := D("rec" n)
	if n
		rec(n - 1)
	out("  leave " n)
}
rec(2)
stat() {
	static s := D("static")
	return s.n
}
p("stat", stat())
fin() {
	o := D("fin")
	try
		return o.n
	finally {
		o := ""
		out("  in finally")
	}
}
p("fin", fin())
tern(b) => (b ? D("yes") : D("no")).n
p("tern", tern(1) tern(0))
andor() => (D("l").n && D("r").n)
p("andor", andor())
; __Delete which stores the object elsewhere, throws, or calls the same function.
class Res {
	__Delete() {
		out("  res delete")
		global saved := this
	}
}
mkRes() {
	a := Res()
}
mkRes(), p("saved", Type(saved))
class ReentO {
	n := 0
	__Delete() {
		if this.n < 2
			reent(this.n + 1)
	}
}
reent(n) {
	o := ReentO(), o.n := n, s := "s" n
	out("  reent " s)
}
reent(0)
out("end of script")
#SingleInstance Off
