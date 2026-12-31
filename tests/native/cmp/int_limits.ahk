; Overflow and limits which a C++ compiler may treat as undefined, in functions called with integers or floats only.
#Include _cmp.ahk
ovAdd(x) => x + 1 > x
ovSub(x) => x - 1 < x
ovMul(x) => x * 2 // 2 = x
ovNeg(x) => -x < 0
ovAbs(x) => Abs(x) >= 0
p("add", [ovAdd(5), ovAdd(9223372036854775807)]), p("sub", [ovSub(5), ovSub(-9223372036854775807 - 1)])
p("mul", [ovMul(5), ovMul(4611686018427387904)]), p("neg", [ovNeg(5), ovNeg(-9223372036854775807 - 1)])
p("abs", [ovAbs(-5), ovAbs(-9223372036854775807 - 1)])
up(n) {
	c := 0, i := n
	while i > 0
		i++, c++
	return [c, i]
}
p("up", up(9223372036854775800))
down(n) {
	c := 0
	loop {
		n--, c++
		if n > 0
			return [n, c]
	}
}
p("down", down(-9223372036854775800))
lp(n) {
	s := 0, i := n
	loop 5
		s += i * i, i := i * 3 + 1
	return [s, i]
}
p("lp", lp(3037000500)), p("lp", lp(-4000000000000))
shl(n) {
	s := ""
	loop 4
		n := n << 20, s .= n " "
	return s
}
p("shl", shl(1)), p("shl", shl(-3))
sh(x, n) => x << n
sum := 0
loop 64
	sum ^= sh(A_Index, A_Index - 1)
p("sh all", sum), t("sh 64", () => sh(1, 64)), t("sh -1", () => sh(1, -1))
i32(x) => (x & 0xFFFFFFFF) ^ 0x80000000
p("i32", [i32(-1), i32(4294967296), i32(2147483648)])
cmp32(a, b) => [a > b, a = b, a & 0xFFFFFFFF = b & 0xFFFFFFFF]
p("cmp32", [cmp32(4294967296, 0), cmp32(-1, 4294967295)])
; Floats which look like integers must stay floats.
fl(x) => [x, x + 0, x * 1, x / 1, x = Integer(x), x ""]
p("fl", [fl(3.0), fl(-0.0), fl(1e18)])
nanTests(x) {
	n := x - x
	s := ""
	if n != n
		s .= "ne "
	if n = n
		s .= "eq "
	if !(n < 0)
		s .= "!lt "
	if !(n >= 0)
		s .= "!ge "
	s .= n ? "T" : "F"
	loop 3
		if n > A_Index
			s .= "gt"
	return [s, Max(n, 1) = 1, Type(n)]
}
p("nan", nanTests(1e308 * 100))
zero(x) => [x + 0.0, x * 0, 0 - x, 0.0 - x, -x, x - 0.0, x = 0, x == -0.0, 1 / (x + 1)]
p("zero", zero(-0.0)), p("zero", zero(0.0)), p("zero i", zero(0))
assoc(a, b, c) => [(a + b) + c, a + (b + c), (a * b) * c, a * (b * c), a * b + c, a * (b + c)]
p("assoc", assoc(0.1, 0.2, 0.3)), p("assoc", assoc(1e308, 10.0, 0.1))
toInt(x) {
	loop x
		c := A_Index
	return [c ?? 0, Integer(x), Round(x), x | 0 = Integer(x) ? 1 : 0]
}
t("toInt", () => toInt(5)), t("toInt f", () => toInt(5.9))
conv(x) => [x + 0.5, x - 0.5, x > 9007199254740992.5, x / 3, x ** 2, x ** 0.5, x // 7]
p("conv", conv(9007199254740993)), p("conv", conv(9223372036854775807))
modf(a, b) => [Mod(a, b), a - a // b * b]
p("mod", [modf(-9223372036854775807, 10), modf(7, -9223372036854775807), modf(-7, 3)])
acc(n) {
	f := 0.0, i := 0
	loop n
		f += 0.1, i += A_Index & 1 ? A_Index : -A_Index
	return [f, i, f > n / 10, f * 10 = n]
}
p("acc", acc(1000))
flp(a, b) {
	n := 0
	while a < b
		a += 0.1, n++
	return [n, a]
}
p("flp", flp(0.0, 1.0)), p("flp", flp(0, 1))
dead(a) {
	x := a // 0
	return 5
}
t("dead div", () => dead(1))
dead3(a) {
	(a << 64)
	return 6
}
t("dead shift", () => dead3(1))
dead4(o) {
	(o.none)
	return 7
}
t("dead prop", () => dead4({}))
loop0(n) {
	loop n
		if A_Index = n
			return A_Index * n
}
p("loop0", loop0(100000))
#SingleInstance Off
