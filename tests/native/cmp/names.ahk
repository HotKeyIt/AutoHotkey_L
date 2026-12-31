; Identifiers and literals which are special in C++: keywords, macros, trigraphs, escapes, long and odd strings.
#Include _cmp.ahk
kw(int, char, auto, register) {
	double := int * 2, float := char, long := auto, static_ := register, void := 1, struct_ := 2
	template := double + void, union := template, sizeof_ := union, bool := sizeof_ ? "y" : "n", nullptr := 0
	NULL_ := nullptr, errno := NULL_, main := 5, I := 6, D := 7, Val := 8, c := 9, rc := 10, ret := 11, T := 12, n1 := 13, L := 14, S0 := 15, goto_ := 16
	return [float, long, static_, bool, errno, main, I, D, Val, c, rc, ret, T, n1, L, S0, goto_]
}
p("kw", kw(1, "c", 2.5, [3]))
delete(new, private) => new - private
operator(namespace) => namespace . "op"
class typename {
	volatile := 1
	const(inline) => this.volatile + inline
	friend => "friend"
}
p("fn", [delete(5, 3), operator("x"), typename().const(2), typename().friend])
grüße(ä, Ö) => ä . Ö
变量 := "中文"
p("unicode", [grüße("ß", 变量), Straße()])
Straße() {
	été := 1, ÉTÉ := été + 1
	return été
}
CaseTest(Abc) => (aBC += 1, ABC)
p("case", casetest(1))
_(_1, __2) => _1 . __2
p("underscore", _("a", "b"))
strs() => ["\", "\n", "a\", "\\", "\x41", "%d %s", "??/", "??=", "/* c */", "// no", '"', "'", '\"', "R`"(x)`"", "a`r`nb", "`a`b`f`v`e", "``", "x`;y", "%", "{", "}", "}`n#define X 1`n", "`t"]
p("strs", strs())
hex() => "`x41" . "é1" . "€ABC" . "ü" "9f" . "🙂" . "`u{1F600}"
t("hex", hex)
uni() => ["é", "€", "🙂", StrLen("🙂"), Ord("🙂"), Ord(SubStr("🙂", 1, 1)), "ab" . Chr(0xD83D) . "cd", "﻿x", " "]
p("uni", uni())
nul() => ["a" Chr(0) "b", StrLen("a" Chr(0) "b")]
p("nul", nul())
sect() {
	return "
	(
		first line
		  second "quoted" \ line `t tab
		;not a comment
		100% {braces} ??/ end
	)"
}
p("sect", sect())
sect2 := "
(LTrim Join|
	a
	b``c
	"d"
)"
p("sect2", sect2)
nums() => [0x7FFFFFFFFFFFFFFF, 0x8000000000000000, 0xffffffff, 1e3, .5, 1.e2, 007, 1E-3, 123456789012345678901234567890, 0.1e1, 1.7976931348623157e308, 4.9e-324, 1e400]
t("nums", nums)
t("nums txt", () => numTxt())
numTxt() {
	s := ""
	for v in nums()
		s .= v " "
	return s
}
text() => 1.50 "" 0x10 "" 007 "" 1e3
p("literal text", text())
lit(x) => x = "0x10" ? "hex string" : x = 16 ? "sixteen" : "other"
p("lit", [lit(16), lit("0x10"), lit("16"), lit(0x10)])
big() => StrLen("0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789"
	. "0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789")
p("big", big())
long_() {
	v1 := 1, v2 := v1 + 1, v3 := v2 + v1, v4 := v3 * v2, v5 := v4 - v1, v6 := v5 "a", v7 := v6 . v5, v8 := [v7], v9 := v8[1], v10 := StrLen(v9)
	a := v1 + v2 + v3 + v4 + v5 + v10 + v1 * v2 * v3 * v4 * v5 * v10 - (v1 + (v2 * (v3 + (v4 * (v5 + (v10 - (v1 + (v2 * (v3 + v4)))))))))
	return a ":" v1 v2 v3 v4 v5 v6 v7 v9 v10 (v1 ? v2 ? v3 ? v4 ? v5 ? "deep" : 1 : 2 : 3 : 4 : 5)
}
p("long", long_())
many(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20 := "d", rest*) => a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 rest.Length
p("many", [many(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19), many(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22)])
props(o) => [o.int, o.%"class"%, o.delete := 1, o.new(5)]
p("props", props({int: 1, class: 2, new: (this, x) => x * 2}))
labels() {
	case_ := 0
	default_:
	case_++
	if case_ < 3
		goto default_
	while_:
	loop 2
		continue while_
	return case_
}
p("labels", labels())
emptyFn() {
}
p("empty", emptyFn()), p("empty str", ("") . "")
#SingleInstance Off
