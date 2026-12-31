; && || ! ?: with side effects and their value results; what counts as true.
#Include _cmp.ahk
f(n, v) => (out("  f" n), v)
and_(a, b) => f(1, a) && f(2, b)
or_(a, b) => f(1, a) || f(2, b)
vals := [0, 1, -1, 0.0, 0.5, -0.0, "", "0", "0.0", "00", " 0", " ", "a", "false", [], {}]
for a in vals {
	p("and " r(a), and_(a, "R"))
	p("or " r(a), or_(a, "R"))
	p("not " r(a), !a)
	p("tern " r(a), a ? "T" : "F")
	p("notnot " r(a), !!a)
}
cond(x) {
	if x
		return "if"
	else
		return "else"
}
for a in vals
	p("cond " r(a), cond(a)), p("cond2 " r(a), cond(a && 1) cond(!a) cond(a || 0))
andor(a, b, c) => a && b || c
orand(a, b, c) => a || b && c
notand(a, b) => !a && b
for i in [0, 1]
	for j in [0, 1]
		for k in [0, 1]
			p(i j k, [andor(i, j, k), orand(i, j, k), notand(i, j)])
chain3() => f(1, "") || f(2, 0) || f(3, "x") || f(4, "y")
p("chain3", chain3())
chain4() => f(1, 5) && f(2, "0") && f(3, "") && f(4, "y")
p("chain4", chain4())
nested(x) => x > 10 ? "big" : x > 5 ? "mid" : x > 0 ? "small" : "none"
for x in [20, 7, 1, 0, -5.5, "8"]
	p("nested " r(x), nested(x))
mixed(b) {
	v := b ? 1 : "one"
	w := b ? 2.5 : 3
	return [v, w, v w, Type(v), Type(w)]
}
p("mixed", mixed(1)), p("mixed", mixed(0))
side(a) {
	n := 0
	(a 	a && n := 5	a && n := 5 n := 5)
	(a || n := 7)
	(a ? (n += 1) : (n += 2))
	(a ? n : a) := 9
	return [a, n]
}
t("side 1", () => side(1)), t("side 0", () => side(0))
; The words, and their lower precedence.
words(a, b) => not a = b and b or a
p("words", [words(1, 1), words(1, 2), words(0, 0), words("", 3)])
; The result is the operand itself: a variable is passed as the object or text, not as a boolean.
val(a, b) {
	x := a || b, y := a && b
	x .= "x"
	return [a, b, x, y]
}
p("val", val("L", "R")), p("val", val("", "R"))
; Assignments inside conditions.
asg(n) {
	s := ""
	while (m := n - A_Index) && s .= m
		if (k := m // 2) = 1
			s .= "k"
	return s "|" m "|" k
}
p("asg", asg(6))
t("err in cond", () => (("a") + 1) ? 1 : 2), t("err skipped", () => 1 ? 2 : (("a") + 1)), t("err and", () => 0 && (("a") + 1)), t("err or", () => 1 || (("a") + 1))
; v2.1 only: unsetTern(b, x?) => ((b ? x? : "set")?)
t("unsetTern", () => unsetTern(1)), t("unsetTern0", () => unsetTern(0)), t("unsetTern2", () => unsetTern(1, 5))
comma(a) => (a++, a *= 2, a + 1)
p("comma", comma(3)), p("comma f", comma(0.5))
#SingleInstance Off
