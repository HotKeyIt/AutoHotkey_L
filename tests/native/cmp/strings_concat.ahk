; Concatenation: .= chains, self-append, prefixes, embedded nulls, numbers converted to text, objects.
#Include _cmp.ahk
#Requires AutoHotkey v2.0
app(s, n) {
	loop n
		s .= A_Index
	return s
}
p("app", app("x", 12)), p("app int", app(5, 3)), p("app float", app(1.5, 2))
self(s) {
	s .= s
	s .= s
	return s
}
p("self", self("ab")), p("self num", self(12)), p("self float", self(0.5))
pre(s, n) {
	loop n
		s := A_Index . s
	return s
}
p("pre", pre("x", 11))
mid(s) {
	s := "<" . s . ">" . s
	s := s . s
	s := s . "a" . s . "b"
	return s
}
p("mid", mid("q"))
chain(a, b) {
	x := a, y := b
	z := x .= y .= "!"
	return [x, y, z]
}
p("chain", chain("a", "b")), p("chain int", chain(1, 2))
; The value of a compound assignment is the variable, which is read late.
late(x) => (x .= "a") . (x .= "b") . x
p("late", late("-")), p("late int", late(1))
swap(a, b) => (a := b . a, b := a . b, [a, b])
p("swap", swap("1", "2")), p("swap int", swap(1, 2))
; A number in a variable, then text; the text of a number must not be kept after the number changes.
flush(n) {
	s := n "" , n += 1, s .= n ","
	n .= "", s .= Type(n)
	n += 1, s .= Type(n) n
	x := 0 + 1, x := x . "0"
	return s "/" x "/" Type(x)
}
p("flush", flush(1)), p("flush f", flush(1.5)), p("flush s", flush("7"))
nul(s) {
	s .= Chr(0) "tail"
	n := StrLen(s)
	s := s . Chr(0)
	return [n, StrLen(s), s, s == s . "", (s "") = (s "x")]
}
p("nul", nul("head"))
num(a) => a . ""
for v in [1, -0, 1.0, 0.1, 1e100, 1e-7, 123456789.125, 0x1F, 1/3, 100000000000000000000.0, "0x1F", " 1 ", -0.0]
	p("num " A_Index, num(v))
t("obj r", () => "a" . {}), t("obj l", () => [] . "a")
t("obj .=", () => (x := {}, x .= "a", x)), t("obj .= r", () => (x := "a", x .= {}, x))
keep(x) {
	try x .= []
	return x
}
p("kept", keep("abc")), p("kept int", keep(3))
unsetApp(x?) {
	x .= "a"
	return x
}
t("unset .=", () => unsetApp()), t("set .=", () => unsetApp("z"))
; Implicit concatenation and spaces.
imp(a, b) => a b " " a " " b a - 1
t("imp", () => imp("x", 5)), t("imp2", () => imp(3, 4))
; Many small pieces and one large string.
big(n) {
	s := ""
	loop n
		s .= Chr(65 + Mod(A_Index, 26)) . Mod(A_Index, 10)
	return s
}
s := big(20000), p("big", [StrLen(s), SubStr(s, 1, 10), SubStr(s, -5)])
dbl(s, n) {
	loop n
		s := s . s
	return StrLen(s)
}
p("dbl", dbl("abc", 16))
; Two variables with the same content don't influence each other.
copy(a) {
	b := a, a .= "1", c := b, b .= "2", c .= c
	return [a, b, c]
}
p("copy", copy("k")), p("copy long", StrLen(copy(big(500))[3]))
ret(s) => s
p("ret", ret("a") . ret("b") . ret(1) . ret(2.5) . ret("c"))
cont(s) {
	return s
		. "x"
		. s
}
p("cont", cont("-"))
esc_() => "a`tb`nc`"d``" . 'q"' . "é€"
p("esc", esc_())
#SingleInstance Off
