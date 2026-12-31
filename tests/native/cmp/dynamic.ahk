; %name%: dynamic variables, functions, properties and methods, seen from globals and functions.
#Include _cmp.ahk
fa(x) => "fa" x
fb(x) => "fb" x
gA := 1, gB := "two"
call(n, x) => %n%(x)
p("call", call("fa", 1) call("FB", 2)), t("call none", () => call("nosuch", 1)), t("call var", () => call("gA", 1)), t("call empty", () => call("", 1))
rd(n) => %n%
p("rd", [rd("gA"), rd("gB"), rd("n")]), t("rd none", () => rd("nosuch")), t("rd empty", () => rd("")), t("rd space", () => rd("a b"))
loc(n) {
	v1 := 10, v2 := "x", v3 := 1.5
	%n% := "changed"
	s := ""
	loop 3
		s .= v%A_Index% " "
	return s
}
p("loc", loc("v1")), p("loc", loc("V3")), t("loc global", () => loc("gA")), t("loc none", () => loc("v4"))
glob(n) {
	global
	%n% := 5
	%n%++
	%n% .= "z"
	return gA
}
p("glob", glob("gA")), p("gA", gA)
glob1(n) {
	global gA
	return %n%
}
p("glob1", glob1("gA"))
ops(n) {
	a := 5, b := 2.5, c := "7"
	r1 := %n% + 1
	%n% += 10
	r2 := ++%n%
	r3 := %n%--
	return [r1, r2, r3, a, b, c]
}
p("ops", ops("a")), p("ops", ops("b")), p("ops", ops("c"))
; A dynamic assignment changes the type of a variable which is otherwise an integer.
typ(n) {
	i := 0, s := ""
	while i < 3 {
		i++
		if i = 2
			%n% := "2"
		s .= Type(i)
	}
	return s i
}
p("typ", typ("i")), p("typ", typ("s"))
prop(o, n) => [o.%n%, o.x%n%, o.%n%n]
p("prop", prop({a: 1, xa: 2, an: 3}, "a"))
setp(o, n) => (o.%n% := 1, o.%n% += 5, o.%n%++, o)
p("setp", setp({}, "dyn"))
class C {
	static sm(x) => "static" x
	m(x) => "m" x
	P[i] => "P" i
}
meth(o, n, x) => o.%n%(x)
p("meth", [meth(C(), "m", 1), meth(C, "sm", 2)]), t("meth none", () => meth(C(), "zz", 1))
propi(o, n) => o.%n%[3]
p("propi", propi(C(), "P"))
cls(n) => %n%()
p("cls", [Type(cls("C")), Type(cls("Map"))])
bi(n, x*) => %n%(x*)
p("bi", [bi("StrLen", "abc"), bi("Max", 1, 5, 3), bi("SubStr", "hello", 2, 3)])
rdb(n) => %n%
p("builtin var", [rdb("A_PtrSize") > 0, rdb("A_Index")])
wr(n) {
	%n% := 1
}
t("rd const", () => rdb("true")), t("wr const", () => wr("true")), t("wr func", () => wr("fa")), t("wr class", () => wr("C")), t("wr readonly", () => wr("A_PtrSize"))
idx() {
	s := ""
	loop 3
		s .= rdidx("A_Index")
	return s
}
rdidx(n) => %n%
p("idx", idx())
isset_(n) => IsSet(%n%)
p("isset", [isset_("gA"), isset_("nosuch"), isset_("notassigned")])
if 0
	notassigned := 1
ref(n) {
	x := 1, y := 2
	chg(&%n%)
	return [x, y]
}
chg(&v) => v := "ref"
p("ref", ref("x") ), p("ref", ref("y"))
st(n) {
	static cnt := 0, oth := 10
	return %n%++
}
p("st", [st("cnt"), st("cnt"), st("oth"), st("cnt")])
clos(n) {
	cv := "captured"
	f() => (cv, %n%)
	return f()
}
p("clos", clos("cv"))
params(first, second, n) => %n%
p("params", params(1, 2, "second"))
thisdyn(n) => %n% " " A_ThisFunc
p("thisfunc", thisdyn("A_ThisFunc"))
f := "f", s := "a", p("top", [%f s%(1), %"f" "b"%(2), %"g" . "B"%])
#SingleInstance Off
