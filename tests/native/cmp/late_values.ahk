; The result of && || ?: ?? := .= ++x and parentheses can be the variable itself, which is read only when it is used.
#Include _cmp.ahk
a1(a, b) => (1 && a) - (a := b)
a2(a, b) => (0 || a) . (a := b)
a3(a, b) => (1 ? a : b) . (a := b)
a4(a, b) => (0 ? b : a) + (a := b)
a5(a, b) => (a ?? b) . (a := b)
a6(a, b) => (a) . (a := b)
a7(a, b) => (a := a) . (a := b)
a8(a, b) => (++a) . (a := b)
a9(a, b) => (a += 1) . (a := b)
b1(a, b) => (0, a) . (a := b)
b2(a, b) => (b ? a : a) > (a++)
b3(a, b) => (b ? a : 0x1F) . (a--)
b4(a, b) => [(a && a), a := b, (a || 0)]
b5(a, b) => r(a || b) r(a := b) r(a)
b6(a, b) => ((b ? (a && a) : 0) || 5) . (a := "z")
; v2.1 only: b7(a, b) => (a.b?) ?? (a . (a := b))
b8(a, b) => (a . "") . (a := b)
b9(a, b) => (a++) . (a := b)
c1(a, b) => -a . (a := b)
c2(a, b) => (a is Number) . a . (a := b)
c3(a, b) => pair(1 && a, a := b)
c4(a, b) => pair(a || 1, ch(&a)) . a
c5(a, b) => (b ? a : c) / (a .= b)
pair(x, y) => "<" x "|" y ">"
ch(&v) => v .= "!"
c := 1
for i, f in [a1, a2, a3, a4, a5, a6, a7, a8, a9, b1, b2, b3, b4, b5, b6, b8, b9, c1, c2, c3, c4, c5] {
	t(i " int", () => f(1, 2)), t(i " float", () => f(1.5, 7)), t(i " str", () => f("3", "4")), t(i " mix", () => f(5, "x"))
}
; Direct calls with constants, for versions with known types.
t("d a1", () => a1(1, 2)), t("d a2", () => a2(1, 2)), t("d a3", () => a3(1.5, 2)), t("d a4", () => a4(1, 2.5)), t("d a5", () => a5(1, 2)), t("d a7", () => a7(1, 2))
t("d a8", () => a8(1, 2)), t("d a9", () => a9(1, 2)), t("d b1", () => b1(1, 2)), t("d b2", () => b2(1, 2)), t("d b3", () => b3(3, 2)), t("d b4", () => b4(1, 2)), t("d b6", () => b6(1, 2))
t("d c1", () => c1(1, 2)), t("d c3", () => c3(1, 2)), t("d c4", () => c4(1, 2)), t("d c5", () => c5(3, 7))
; Conditions which change what they return.
cond(a) {
	s := ""
	if (a && a) = (a := 0)
		s .= "same "
	if (a ? a : a) < (a += 5)
		s .= "less "
	while (a || 1) > (a -= 2) && A_Index < 5
		s .= a " "
	return s a
}
t("cond", () => cond(1)), t("cond f", () => cond(2.5)), t("cond s", () => cond("7"))
#SingleInstance Off
