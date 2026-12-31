#SingleInstance Off
; Unset variables and parameters, IsSet, ? and ??, and functions which return nothing.
#Include _cmp.ahk
#Requires AutoHotkey v2.0
opt(a?, b?) => [IsSet(a), a ?? "da", b ?? (a ?? "none")]
p("opt0", opt()), p("opt1", opt(1)), p("opt2", opt(, 2)), p("opt3", opt("", 0)), p("opt u", opt(unset, unset))
pass(a?) => opt(a?)
p("pass", pass()), p("pass", pass(5)), p("pass", pass(""))
bad(a?) => a + 1
t("bad", () => bad()), t("ok", () => bad(1))
bad2() {
	if x
		return 1
	x := 1
}
t("bad2", () => bad2())
bad3(a?) => (a)
t("bad3", () => bad3())
bad4(a?) => opt(a)
t("bad4", () => bad4())
maybe(b) {
	if b
		return "yes"
}
t("maybe 0", () => maybe(0)), t("maybe 1", () => maybe(1)), t("maybe cat", () => "[" maybe(0) "]" maybe(1))
use(b) {
	x := maybe(b)
	return IsSet(x) ? "set:" x : "unset"
}
t("use", () => use(0) use(1))
none() {
	return
}
t("none", () => none()), t("none + 1", () => none() + 1), t("none.x", () => none().x), t("none()", () => none()())
f(n, v) => (out("  f" n), v)
sc(x?) => x ?? f(1, 5)
p("sc", [sc(), sc(3), sc(0), sc("")])
nest(a?, b?, c?) => a ?? b ?? c ?? "none"
p("nest", [nest(), nest(, , 3), nest(, 2, 3), nest(1)])
clear(a) {
	a := unset
	return [IsSet(a), a ?? "gone"]
}
p("clear", clear(1))
loops() {
	s := ""
	loop 4 {
		s .= (v ?? "-") " "
		if Mod(A_Index, 2)
			v := A_Index
		else
			v := unset
	}
	return s
}
p("loops", loops())
ref(&o, b) {
	if b
		o := b
}
useref(b) {
	ref(&z, b)
	return z ?? "not set"
}
p("ref", [useref(0), useref(7)])
arr := [1, , 3]
t("ar item", () => arr[2]), p("ar", arr), p("has", [arr.Has(1), arr.Has(2), arr.Has(4)])
for x in arr
	p("item " A_Index, x?)
dflt() {
	a := Array(1)
	a.Length := 2, a.Default := "def"
	return a[2]
}
p("default", dflt())
g1 := unset
glob() => IsSet(g1) ? g1 : "g unset"
p("glob", glob()), g1 := 2, p("glob", glob())
t("undefined", () => g2x), t("undefined ??", () => g2x ?? "u")
if false
	g2x := 1
