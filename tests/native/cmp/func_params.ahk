; Parameters: constants, expressions and unset as defaults, variadic calls, too few and too many parameters.
#Include _cmp.ahk
d1(a, b := 2, c := "x", d := 1.5, e := -3) => [a, b, c, d, e]
p("d1", d1(1)), p("d1", d1(1, , "y")), p("d1", d1(1, 5, , , 0)), p("d1", d1("s", "", 1, "2", {}))
note(s, v) => (out("  " s), v)
d2(a, b := note("b", a * 2), c := note("c", b + 1)) => [a, b, c]
p("d2", d2(1)), p("d2", d2(1, 10)), p("d2", d2(1, , 5)), p("d2", d2(1.5))
; A default expression can use a later parameter.
d3(a := b + 1, b := 5) => [a, b]
t("d3", () => d3()), t("d3", () => d3(, 7)), t("d3", () => d3(1, 2))
d4(a := [], b := {x: 1}) => (a.Push(1), b.x++, [a, b])
p("d4", d4()), p("d4 again", d4()), p("d4", d4([5]))
d5(a, b := a) => (b .= "!", [a, b])
p("d5", d5("k")), p("d5", d5(3))
gd := 1
d6(a := gd) => a
p("d6", d6()), gd := "changed", p("d6", d6())
va(a, rest*) => [a, rest, rest.Length]
p("va", va(1)), p("va", va(1, 2, "3")), p("va", va(1, , 3)), p("va arr", va([1, 2]*)), p("va mixed", va(0, [1, unset, 3]*))
vb(rest*) {
	n := 0
	for v in rest
		n += v
	return n
}
p("vb", [vb(), vb(1), vb(1, 2, 3), vb([4, 5]*), vb(1.5, "2")])
fwd(args*) => d1(args*)
t("fwd", () => fwd(1, 2)), t("fwd none", () => fwd()), t("fwd many", () => fwd(1, 2, 3, 4, 5, 6))
fwd2(f, args*) => f(args*)
p("fwd2", fwd2(d2, 4)), p("fwd2 builtin", fwd2(Max, 3, 9, 2)), t("fwd2 method", () => fwd2(ObjBindMethod([1, 2], "Push"), 3))
; Direct calls with too many or too few parameters are load-time errors, so call through a variable.
dyn(f, n) {
	switch n {
	case 0: return f()
	case 1: return f(1)
	case 6: return f(1, 2, 3, 4, 5, 6)
	}
}
t("few", () => dyn(d1, 0)), t("one", () => dyn(d1, 1)), t("many", () => dyn(d1, 6))
t("few n", () => dyn(d2, 0)), t("many n", () => dyn(d2, 6))
; Parameters are local copies; objects are shared.
mod_(a, o, s) {
	a := a * 2, s .= "x", o.v := a
	return [a, s]
}
x := 5, ob := {v: 0}, s := "s", p("mod", mod_(x, ob, s)), p("x", [x, ob, s])
; The same function with different types: each call must get its own.
id(x) => x
twice(x) => x + x
many(x) {
	y := x
	loop 3
		y := y + x
	return y
}
for v in [1, 2.5, "3", 9223372036854775807]
	p("id " r(v), [id(v), twice(v), many(v)])
p("direct", [twice(1), twice(1.5), twice("0x10"), many(1), many(0.5), many("2")])
t("twice bad", () => twice("x")), t("many obj", () => many([]))
; Results of different types.
res(k) {
	if k = 1
		return 1
	if k = 2
		return 2.5
	if k = 3
		return "three"
	if k = 4
		return [4]
	return
}
loop 4
	p("res", res(A_Index))
t("res 5", () => res(5)), t("res + 1", () => res(3) + 1), t("res num", () => res(1) + res(2))
; Mandatory parameters after optional ones.
; v2.1 only: after(a := 1, b?, c) => [a, b ?? "nb", c]
p("after", after(, , 3)), t("after miss", () => dyn(after, 1))
props(f) => [f.Name, f.MinParams, f.MaxParams, f.IsVariadic, f.IsOptional(1)]
p("props", [props(d1), props(va), props(after)])
p("bind", d1.Bind(9, , "b")(8)), p("bind2", va.Bind(1, 2)(3))
nest(a) => id(id(a) id(twice(a)))
p("nest", nest(4))
kw(this, that) => this - that
p("this", kw(5, 3))
#SingleInstance Off
