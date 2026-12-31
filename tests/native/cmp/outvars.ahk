; Built-in functions with output variables, called with locals, globals, statics and properties; numbers and strings after them.
#Include _cmp.ahk
split(f) {
	SplitPath(f, &name, , &ext, &nn)
	return [name, ext, nn]
}
p("split", split("C:\a\b.c.txt")), p("split", split(""))
rx(s) {
	m := 5
	if RegExMatch(s, "(?<n>\d+)(x)?", &m)
		return [m.n, m[0], m.Pos, m.Len, m.Count, m["n"] + 1, Type(m[2])]
	return m
}
p("rx", rx("abc12")), p("rx none", rx("abc"))
rxloop(s) {
	pos := 1, sum := 0
	while pos := RegExMatch(s, "\d+", &m, pos)
		sum += m[0], pos += StrLen(m[0])
	return [sum, pos]
}
p("rxloop", rxloop("1 a 22 b 333")), p("rxloop0", rxloop("none"))
repl(s) {
	n := "x"
	s := StrReplace(s, "a", "bb", , &n, 2)
	n += 1
	s2 := RegExReplace(s, "b", "c", &k)
	return [s, n, s2, k]
}
p("repl", repl("banana")), p("repl", repl("zzz"))
buf(v) {
	VarSetStrCapacity(&s, 100)
	c := VarSetStrCapacity(&s) >= 100
	DllCall("wsprintfW", "str", s, "str", "%d-%s", "int", v, "str", "é", "cdecl")
	n := StrLen(s)
	s .= "!"
	return [c, s, n]
}
p("buf", buf(42))
dll(x) {
	DllCall("MulDiv", "int", x, "int", 3, "int", 2)
	r_ := DllCall("QueryPerformanceFrequency", "int64*", &f := 0)
	DllCall("lstrcpyW", "ptr", b := Buffer(20), "str", "hey")
	i := x
	DllCall("ntdll\RtlMoveMemory", "int*", &i, "int*", 77, "uptr", 4)
	d := 1.5
	DllCall("ntdll\RtlMoveMemory", "double*", &d, "double*", 2.25, "uptr", 8)
	str := "abcdef"
	DllCall("CharUpperW", "str", str)
	return [r_, f > 0, StrGet(b), i, d, str]
}
p("dll", dll(5))
fmtt() {
	x := FormatTime("20240229123456", "yyyy|MM|dd HH:mm"), y := DateAdd("20240228", 2, "days"), z := DateDiff("20240301", "20240201", "days")
	return [x, y, z, y + 0]
}
p("time", fmtt())
class C {
	static s := 0
	v := 0
}
props(o) {
	; v2.1 only: RegExMatch("k=v", "=", &o.v), StrReplace("aaa", "a", "b", , &C.s)
	return [o.v[0], C.s]
}
p("props", props(C()))
loops() {
	res := ""
	for s in ["a.b", "c.d.e"] {
		SplitPath(s, , , &e, &n)
		res .= n "|" e " ", e := unset
	}
	return res IsSet(e)
}
p("loops", loops())
stat(s) {
	static n := 0, tot := 0
	StrReplace(s, "x", "", , &n)
	return tot += n
}
stat("xx"), p("stat", stat("xax"))
glob() {
	global gcnt
	StrReplace("ooo", "o", "", , &gcnt)
	return gcnt + 1
}
gcnt := "z", p("glob", [glob(), gcnt])
dyn(n) {
	a := b := 0
	StrReplace("ooo", "o", "", , &%n%)
	return [a, b]
}
p("dyn", dyn("b"))
strs(s) => [StrLen(s), SubStr(s, 2), SubStr(s, -2, 1), InStr(s, "B"), InStr(s, "b", 1), StrUpper(s), Trim(" " s " "), LTrim(s, "a"), StrSplit(s, "b"), Ord(s), Format("{:05}", s), StrCompare(s, "abc")]
p("strs", strs("abcb")), p("strs num", strs(1234)), p("strs f", strs(1.5)), p("strs e", strs(""))
nums(x) => [Max(x, 2), Min(x, "1.5"), Abs(x), Round(x), IsNumber(x), IsInteger(x), IsFloat(x), Type(x + 0)]
p("nums", nums(1)), p("nums f", nums(-2.5)), p("nums s", nums("3")), t("nums bad", () => nums("a"))
sub(s, a, b?) => SubStr(s, a, b?)
for a in [1, 2, 0, -1, 10, -10, "2", 1.9]
	p("sub " r(a), [sub("hello", a), sub("hello", a, 2), sub("hello", a, -1), sub("hello", a, 0)])
ins(h, n, c := 0, s := 1, o := 1) => InStr(h, n, c, s, o)
p("ins", [ins("abcABC", "C"), ins("abcABC", "C", 1), ins("abcABC", "c", 0, 4), ins("abcabc", "c", 0, -1), ins("aaa", "a", 0, 1, 3), ins("aaa", "a", 0, -1, 2), ins("aaa", "x")])
#SingleInstance Off
