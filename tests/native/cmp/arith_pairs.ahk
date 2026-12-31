; Every operator with every pair of types; one line per operator and left operand.
#Include _cmp.ahk
#Requires AutoHotkey v2.0
; Not here: the smallest integer // -1, which raises a system exception (integer overflow) in the interpreter.
vals := [0, 1, -1, 7, 64, 9223372036854775807, 0.0, 1.5, -2.5, 1e300, "0", "1", "-3", " 7 ", "0x10", "1.5", "1e2", "", "abc", "12abc", " ", "9223372036854775807", {}, unset]
op_add(a, b) => a + b
op_sub(a, b) => a - b
op_mul(a, b) => a * b
op_div(a, b) => a / b
op_idiv(a, b) => a // b
op_and(a, b) => a & b
op_or(a, b) => a | b
op_xor(a, b) => a ^ b
op_shl(a, b) => a << b
op_sar(a, b) => a >> b
op_shr(a, b) => a >>> b
op_mod(a, b) => Mod(a, b)
op_cat(a, b) => a . b
op_neg(a, b) => -a
op_pos(a, b) => +a
op_bnot(a, b) => ~a
op_not(a, b) => !a

table(name, f) {
	global vals
	for a in vals {
		s := ""
		for b in vals
			s .= (A_Index = 1 ? "" : " | ") q(f, a?, b?)
		out(name " " r(a?) ": " s)
	}
}
unary(name, f) {
	global vals
	s := ""
	for a in vals
		s .= (A_Index = 1 ? "" : " | ") q(f, a?, 0)
	out(name ": " s)
}
table("+", op_add), table("-", op_sub), table("*", op_mul), table("/", op_div), table("//", op_idiv)
table("&", op_and), table("|", op_or), table("^", op_xor), table("<<", op_shl), table(">>", op_sar), table(">>>", op_shr)
table("mod", op_mod), table("cat", op_cat)
unary("neg", op_neg), unary("pos", op_pos), unary("~", op_bnot), unary("!", op_not)

; One operand is a constant, the type of the other is only known at run time.
c1(x) => x + 1
c2(x) => 1 + x
c3(x) => x * 2.5
c4(x) => 10 - x
c5(x) => x & 0xF
c6(x) => ("5") + x
c7(x) => x / 2
c8(x) => x // 2
c9(x) => 100 // x
for i, f in [c1, c2, c3, c4, c5, c6, c7, c8, c9]
	unary("c" i, (a, b) => f(a))
; The first of two bad operands is reported, and the operands are evaluated first.
note(s, v) => (out("eval " s), v)
two() => note("l", "x") + note("r", "y")
t("two bad", two)
t("obj + bad", () => note("l", {}) + note("r", "y"))
t("bad + 1", () => note("l", "x") + note("r", 1))
t("1 + bad", () => note("l", 1) + note("r", "y"))
#SingleInstance Off
