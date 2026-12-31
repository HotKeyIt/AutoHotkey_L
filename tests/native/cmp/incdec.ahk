; ++ and -- before and after, on integers, floats, strings, properties, items and by-reference variables.
#Include _cmp.ahk
post(x) => [x++, x, x--, x]
pre(x) => [++x, x, --x, x]
for v in [1, -1, 0, 9223372036854775807, 1.5, -0.5, 1e20, "5", " 6 ", "0x10", "1.5", "1e2"] {
	p("post " r(v), post(v)), p("pre " r(v), pre(v))
}
for v in ["", "abc", {}, "5x"] {
	t("post " r(v), () => post(v)), t("pre " r(v), () => pre(v))
}
kept(x) {
	try x++
	try --x
	return x
}
p("kept", kept("abc")), p("kept", kept(""))
uns(x?) {
	x++
	return x
}
t("unset", () => uns()), t("set", () => uns(1))
; Pre-increment yields the variable, post-increment the old value.
pp(x) => ++x + ++x
pq(x) => x++ + x++
pr(x) => ++x + x++
ps(x) => x++ + ++x
pt(x) => x-- - --x
pu(x) => (++x) . (++x) . x
pv(x) => (x++) . (x++) . x
for v in [1, 1.5, "2"]
	p("mix " r(v), [pp(v), pq(v), pr(v), ps(v), pt(v), pu(v), pv(v)])
asg(x) {
	y := x++, z := ++x, w := y
	x := x++
	y := y++ + 1
	return [x, y, z, w]
}
p("asg", asg(1)), p("asg", asg("1")), p("asg", asg(0.5))
lval(x) => (++x += 5, --x, ++x .= "a", x)
t("lval", () => lval(1))
dblpre(x) => [++(++x), x]
t("dblpre", () => dblpre(1))
; Properties and items; the property is read once and written once.
class C {
	n := 1
	static s := 10
	pv := 5
	P {
		get => (out("  get"), this.pv)
		set => (out("  set " r(value)), this.pv := value)
	}
	__Item[i] {
		get => (out("  get " i), this.pv * i)
		set => (out("  set " i " " r(value)), this.pv := value)
	}
}
props(o) => [o.n++, o.n, ++o.n, o.n--, --o.n, o.n]
p("props", props(C())), p("props obj", props({n: 1.5})), p("props str", props({n: "3"}))
dyn(o) => [o.P++, o.P, ++o.P, o.P]
p("dyn", dyn(C()))
item(o) => [o[2]++, o[2], ++o[3], --o[1]]
p("item", item(C()))
arr(a) => [a[1]++, a[1], ++a[2], --a[2], a]
p("arr", arr([1, 2.5])), p("arr str", arr(["7", "0x8"]))
mp(m) => [m["a"]++, ++m["a"], m]
p("map", mp(Map("a", 1)))
t("missing item", () => mp(Map())), t("missing prop", () => props({})), t("bad prop", () => props({n: "x"}))
stat() => [C.s++, ++C.s, C.s]
p("stat", stat()), p("stat", stat())
idx(a) {
	i := 0
	a[++i] := "one", a[++i] := i++ . i
	return [a, i]
}
p("idx", idx([1, 2, 3]))
once(a) {
	i := 1
	a[i++] += 10
	a[i++]++
	return [a, i]
}
p("once", once([1, 2, 3]))
ref(&x) => (x++, ++x, x)
v := 5, p("ref", ref(&v)), p("v", v)
glob() {
	global gv
	return [gv++, ++gv, gv--]
}
gv := 1, p("glob", glob()), gv := "8", p("glob str", glob()), p("gv", gv)
cnt() {
	static n := 0
	return ++n
}
p("cnt", cnt() cnt() cnt())
down(n) {
	s := ""
	while n--
		s .= n
	return s n
}
p("down", down(5)), p("down str", down("3"))
A_Index_() {
	s := ""
	loop 6
		s .= A_Index++ "," A_Index ";"
	return s
}
t("A_Index++", () => A_Index_())
#SingleInstance Off
