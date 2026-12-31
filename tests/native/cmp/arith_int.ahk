; Integer arithmetic: overflow, division, Mod, shifts, bit operators; functions called with integers only.
#Include _cmp.ahk
add(a, b) => a + b
sub(a, b) => a - b
mul(a, b) => a * b
idiv(a, b) => a // b
fdiv(a, b) => a / b
modu(a, b) => Mod(a, b)
band(a, b) => a & b
bor(a, b) => a | b
bxor(a, b) => a ^ b
shl(a, b) => a << b
sar(a, b) => a >> b
shr(a, b) => a >>> b
neg(a) => -a
pos(a) => +a
bnot(a) => ~a
MAXI() => 9223372036854775807
MINI() => -9223372036854775807 - 1

t("max+1", () => add(9223372036854775807, 1))
t("min-1", () => sub(MINI(), 1))
t("max*2", () => mul(9223372036854775807, 2))
t("max*max", () => mul(9223372036854775807, 9223372036854775807))
t("min*-1", () => mul(MINI(), -1))
t("neg min", () => neg(MINI()))
t("neg 0", () => neg(0))
t("pos", () => pos(-5))
t("bnot 0", () => bnot(0))
t("bnot max", () => bnot(9223372036854775807))
for a in [7, -7, 0, 1]
	for b in [2, -2, 7, -8] {
		p(a "//" b, idiv(a, b))
		p(a " mod " b, modu(a, b))
		p(a "/" b, fdiv(a, b))
	}
t("7//0", () => idiv(7, 0))
t("7/0", () => fdiv(7, 0))
t("0/0", () => fdiv(0, 0))
t("mod 0", () => modu(7, 0))
t("6/3", () => fdiv(6, 3))
t("1/3", () => fdiv(1, 3))
t("big/", () => fdiv(9007199254740993, 1))
t("min//2", () => idiv(MINI(), 2))
t("and", () => band(0xFF00FF, -256))
t("or", () => bor(0xF0, 0x0F))
t("xor", () => bxor(-1, 0xFF))
for a in [1, -1, 0x7FFFFFFFFFFFFFFF, 0x80000000, -256]
	for b in [0, 1, 31, 32, 63] {
		p(a "<<" b, shl(a, b))
		p(a ">>" b, sar(a, b))
		p(a ">>>" b, shr(a, b))
	}
for b in [64, 65, -1, 4294967296, -9223372036854775807] {
	t("shl " b, () => shl(1, b))
	t("sar " b, () => sar(1, b))
	t("shr " b, () => shr(1, b))
}
t("lit shl 64", () => 1 << 64)
t("lit 1//0", () => 1 // 0)

; 32-bit boundaries (the compiler must not use 32-bit integers).
b32(x) {
	r1 := x * x, r2 := x + x, r3 := x << 1, r4 := x - -x
	return r1 "," r2 "," r3 "," r4
}
p("b32 a", b32(0x7FFFFFFF)), p("b32 b", b32(0x80000000)), p("b32 c", b32(0xFFFFFFFF)), p("b32 d", b32(-0x80000000))
; Loops which overflow.
lcg(n) {
	x := 12345
	loop n
		x := x * 6364136223846793005 + 1442695040888963407
	return x
}
p("lcg", lcg(1000))
fnv(s) {
	h := 0xCBF29CE484222325
	loop parse s
		h := (h ^ Ord(A_LoopField)) * 0x100000001B3
	return h
}
p("fnv", fnv("hello world"))
xorshift(n) {
	x := 88172645463325252
	loop n
		x ^= x << 13, x ^= x >>> 7, x ^= x << 17
	return x
}
p("xorshift", xorshift(100))
gcd(a, b) {
	while b
		t := Mod(a, b), a := b, b := t
	return a
}
p("gcd", gcd(1071, 462)), p("gcd neg", gcd(-1071, 462))
prec() => 2 + 3 * 4 - 10 // 3 << 2 | 1 & 3 ^ 5
p("prec", prec())
p("chain", (() => 100 - 10 - 5)()), p("chain//", (() => 100 // 7 // 2)())
p("neg pow", (() => -2 ** 2)()), p("pow assoc", (() => 2 ** 3 ** 2)()), p("not prec", (() => !5 + 1)())
p("hex literal", 0xFFFFFFFFFFFFFFFF), p("big literal", 9223372036854775808), p("big hex", 0x1FFFFFFFFFFFFFFFF)
#SingleInstance Off
