; When operands which are variables are read, and variables selected by an expression as the target of an assignment.
#Include _cmp.ahk
f1(a?) {
	a += 1
	return a
}
f2(a?) {
	a++
	return a
}
f3(a?) {
	a .= 1
	return a
}
f4(a, b) {
	return a . (a := b) . a
}
f5(a, b) => (a ? a : b) . (a := b)
f6(a, b) => (a || b) . (a := b)
f7(a, b) => (a && b) . (b := 7) 
f8(a?, b?) => (a ?? b) . (a := 8)
f9(a?, b?) => [a?, a := 5]
f10(a, b) => +a . (a := 5)
f11(a, b) => A_Index . (A_Index := 77)
f12(a, b) => (a ? a : b) := 9
f13(a, b) => (((a ? a : b) := 9), a . b)
f14(a, b) => (((a ? a : b) += 9), a . b)
f15(a, b) => (((a ? a : b)++), a . b)
f16(a, b) => (++(a ? a : b), a . b)
ch(&x) => x := x . "c"
f17(a, b) => (ch(&(a ? a : b)), a . b)
f18(a, b) => (((a ? a : b) .= 9), a . b)
; v2.1 only: f19(b, x?) => ((b ? x? : "y")?)
f20(b, x?) => [1 + (b ? x? : 4)]
f21(a, b) {
	c := 1
	loop 3 {
		if A_Index > 1
			p("x", c?)
		c := unset
	}
}
f22(a?) {
	x := a . side("s")
}
f23(a) {
	o := {}
	x := "a" . o . (1 // 0)
}
side(x) {
	out "side " x
	return x
}
g := 5
f24(a, b) {
	return (a ? g : b) . setg(7) . g
}
setg(x) {
	global g := x
	return "|"
}
f25(a, b) {
	x := -0x7fffffffffffffff - 1
	return (x // a) . " " . Mod(x, a)
}
t "1", f1
t "2", f2
t "3", f3
for f in [f4, f5, f6, f7, f8, f9, f10, f11, f12, f13, f14, f15, f16, f17, f18, f24]
	t f.name, f.bind(1, 2)
for f in [f4, f5, f6, f7, f8, f9, f10, f11, f12, f13, f14, f15, f16, f17, f18, f24]
	t f.name " s", f.bind("a", "b")
for f in [f5, f6, f7, f8, f9, f10, f11, f12, f13, f14, f15, f16, f17, f18, f24]
	t f.name " 0", f.bind(0, "b")
t "19a", () => f19(1)
t "19b", () => f19(1,2)
t "19c", () => f19(0)
t "20a", () => f20(1)
t "20b", () => f20(1,2)
t "20c", () => f20(0)
f21(1, 2)
t "22", f22
t "23", f23.bind(1)
#SingleInstance Off
