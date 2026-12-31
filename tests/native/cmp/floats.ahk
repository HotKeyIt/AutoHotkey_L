; Floating point: text of floats, rounding, ** with every kind of operand, infinity, NaN, -0.0, conversions.
#Include _cmp.ahk
txt(x) => x ""
for v in [0.1, 0.1 + 0.2, 1/3, 2/3, 100.0, 1e15, 1e16, 1e17, 123456789012345678.0, 1e21, 1e-4, 1e-5, 5e-324, 1.7976931348623157e308, -0.0, 0.5e-10, 3.0e2]
	p("txt" A_Index, [txt(v), txt(-v)])
inf() => 1e308 * 10
nan() => inf() - inf()
p("inf", [txt(inf()), txt(-inf()), inf() = inf(), inf() > 1e308, -inf() < 0])
p("nan", [nan() = nan(), nan() != nan(), nan() < 1, nan() > 1, nan() <= 1, !nan(), nan() ? 1 : 0])
p("neg0", [-0.0 = 0, -0.0 = 0.0, txt(0.0 * -1), 0 * -1.0, txt(-0.0 + 0), !(-0.0), 1 / 1e-320 > 1])
pow(a, b) => a ** b
for a in [0, 1, 2, -2, 10, 0.5, -1.5, 0.0, "3"]
	for b in [0, 1, 3, -1, -2, 0.5, 2.0, 63, 64, "2"]
		t(r(a) "**" r(b), () => pow(a, b))
ipow(n) => 3 ** n
p("ipow", [ipow(0), ipow(5), ipow(39), ipow(40), ipow(41)])
sum(n) {
	s := 0.0
	loop n
		s += 1 / A_Index
	return s
}
p("sum", sum(1000))
ar(i, f) => [i + f, i - f, f - i, i * f, i / f, f / i, i > f, f = i, -f, +f]
p("ar", ar(3, 1.5)), p("ar", ar(-7, 7.0)), p("ar big", ar(9007199254740993, 1.0)), p("ar str", ar("3", "1.5"))
idivf(a, b) => a // b
t("idivf", () => idivf(7.5, 2)), t("idivf", () => idivf(7, 2.0)), t("idivf0", () => idivf(7.5, 0))
modf(a, b) => Mod(a, b)
t("modf", () => modf(7.5, 2)), t("modf", () => modf(-7.5, 2)), t("modf", () => modf(5, 0.0)), t("modf", () => modf("7", "2.5"))
bits(a, b) => a & b
t("bits", () => bits(1.0, 1)), t("bits", () => bits(1, 1.5)), t("shift", () => (a => a << 1)(1.0)), t("bnot", () => (a => ~a)(1.5)), t("bits s", () => bits("1.0", 1))
fn(x) => [Round(x), Round(x, 1), Round(x, -1), Floor(x), Ceil(x), Integer(x), Abs(x), Sqrt(Abs(x)), Float(x), String(x), Number(x)]
for v in [2.5, -2.5, 3.5, 0.49999999999999994, 1234.5678, 7, "8.25"]
	p("fn " r(v), fn(v))
t("integer big", () => Integer(1e30)), t("integer nan", () => Integer(nan())), t("sqrt neg", () => Sqrt(-1)), t("ln0", () => Ln(0)), t("exp", () => [Exp(1), Log(1000), Sin(1), ATan(1)])
fmt(x) => Format("{:.2f} {:d} {:s} {:g} {:5.1f}|{:x}", x, x, x, x, x, Integer(x))
p("fmt", fmt(3.14159)), p("fmt", fmt(10)), p("fmt", fmt("2.5"))
newton(x) {
	g := x
	while Abs(g * g - x) > 1e-12
		g := (g + x / g) / 2
	return g
}
p("newton", newton(2)), p("newton", newton(2.0)), p("newton", newton("9"))
mandel(cr, ci) {
	x := 0, y := 0, n := 0
	while x * x + y * y <= 4 && n < 200
		t_ := x * x - y * y + cr, y := 2 * x * y + ci, x := t_, n++
	return n
}
p("mandel", [mandel(-0.5, 0.5), mandel(0.3, 0.5), mandel(1, 1), mandel(0, 0)])
det() {
	a := [[2.0, 1], [1, 3.5]], b := [1, 2]
	d := a[1][1] * a[2][2] - a[1][2] * a[2][1]
	return [(b[1] * a[2][2] - a[1][2] * b[2]) / d, (a[1][1] * b[2] - b[1] * a[2][1]) / d]
}
p("det", det())
idiv(a, b) => (a / b = a // b) (a / b == Float(a // b))
p("eq", idiv(8, 2) idiv(7, 2))
bigcmp(i, f) => [i = f, i < f, i > f, i + 0.0 = f]
p("bigcmp", bigcmp(9007199254740993, 9007199254740992.0)), p("bigcmp", bigcmp(9223372036854775807, 9223372036854775808.0))
acc(x) {
	x += 0.1, x -= 1, x *= 3, x /= 4
	return x
}
p("acc", [acc(1), acc(1.5), acc("2")])
t("acc bad", () => acc("")), t("div 0.0", () => (a => a / 0.0)(1)), t("div s0", () => (a => a / "0")(1)), t("0/0.0", () => (a => a / a)(0.0))
#SingleInstance Off
