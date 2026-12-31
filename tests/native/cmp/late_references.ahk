#Include _cmp.ahk
; When operands are read which are references, dynamic variables or objects with __Value.
class V {
	__New(v) => this.v := v
	__Value {
		get => this.v ; Not when it is called: see byref.ahk.
		set => (out("set " value), this.v := value)
	}
}
g := "g0"
setg(v) {
	global g := v
	return v
}
f1(&a, &b) => a . "-" . setg("new string value") . "-" . b . "-" . (a := "x") . a
f2(&a, b) => [a, b := 5, a, b]
f3(&a) => (a ? a : 0) . (a := 7)
f4(a, n) => (%n% ?? "none") . (%n% := 3) . a
f5() => (g || 0) . setg("another") . (g && g)
; v2.1 only: f6(o) => (o.x ?? "u") . (o.x := 5) . o.x
f7(a) => (a.x := a.y := a, a.x.y.x == a)
f8(a) => [a++, a, a--, --a, a += 5, a, a := "s", a .= "t", a]
f9(a, b) => (a := b, b := 1, a) . b
f10(a) => a . ((a := a . "1") && (a .= "2")) . a
f11(a) => (x := a) + (x := 5) + x
f12(a) => ((a > 1 ? (y := 1) : (z := 2)), [y?, z?])
f13(p*) => (p.Push(p.Length), p.Length) . (p := 3)
f14(a) => [(a ? &a : 0) is VarRef, a]
u := "u0"
p "f1", f1(&u, &g)
g := "g1", vv := V(3)
p "f1v", f1(vv, &g)
p "f2", f2(&u, 1)
p2 := V("w")
p "f2v", f2(p2, 1)
p "f3", f3(&u)
p2.v := 8
p "f3v", f3(p2)
t "f4", () => f4(1, "a")
p "f5", f5()
t "f6", () => f6({})
p "f6", f6({x: 1})
p "f7", f7({x: 1, y: 2})
for x in [1, 2.5, "3"]
	t "f8", f8.bind(x)
p "f9", f9(1, 2)
p "f10", f10("q")
p "f11", f11(1.5)
p "f12", f12(1)
p "f12", f12(2)
p "f13", f13(1, 2)
p "f14", f14(1)
i := 0
loop 3 { ; top level
	i := (i ? i : 5) + (i := A_Index)
	x := i . (i > 5 ? g : i) . setg(i)
	out i " " x " " g
}
cat(&a, b) => ((a .= b) . "!" . a)
add(&a, b) => ((a += b) + a)
pre(&a) => ++a * 10
dyn(a, n) => (%n% .= "x") . (%n% := 5) . a
q5 := V(5), z := "z", w := 4
t "cat", () => cat(q5, "b")
p "cat", cat(&z, "b")
q5.v := 5
p "add", add(q5, 2)
p "add", add(&w, 2)
p "pre", pre(q5)
p "pre", pre(&w)
p "dyn", dyn("s", "a")
dynv(a, n) => (%n% .= "x") . (%n% := 5) . (%n% += 1)
p "dynv", dynv(1, "a")
#SingleInstance Off
