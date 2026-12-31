; For loops: one and two variables over arrays, maps, objects, functions and custom enumerators; the variables afterwards.
#Include _cmp.ahk
one(e) {
	s := ""
	for x in e
		s .= r(x?) " "
	return s
}
two(e) {
	s := ""
	for x, y in e
		s .= r(x?) "=" r(y?) " "
	return s
}
sec(e) {
	s := ""
	for , y in e
		s .= r(y?) " "
	return s
}
for e in [[1, 2.5, "s", , [1]], Map("b", 1, "a", 2, 10, 3, 2, 4), {b: 1, a: 2}.OwnProps(), []] {
	p("one", one(e))
	p("two", two(e))
	p("sec", sec(e))
}
; The enumerator returned by OwnProps can be used only once.
t("no enum", () => one({})), t("not obj", () => one(5)), t("str", () => one("abc")), t("obj name", () => two({x: 1, y: "z"}.OwnProps()))
; The loop variables get their previous values back.
restore() {
	x := "before", y := [1]
	for x, y in [5, 6]
		z := x y
	return [x, y, z]
}
p("restore", restore())
unsetAfter() {
	for q in [1, 2]
		last := q
	return IsSet(q) last
}
p("unsetAfter", unsetAfter())
restoreBreak(a) {
	i := -1
	for i in a {
		if i = 3
			break
		i := i * 10
		s := (s ?? "") i ","
	}
	return [i, s]
}
p("restoreBreak", restoreBreak([1, 2, 3, 4]))
restoreRet(a) {
	global gx
	for gx in a
		return gx
}
gx := "g", p("restoreRet", restoreRet([7])), p("gx", gx)
for gx in [1, 2]
	seen := gx
p("gx", [gx, seen])
sameVar() {
	s := ""
	for x in [1, 2] {
		for x in ["a", "b"]
			s .= x
		s .= x
	}
	return s
}
p("sameVar", sameVar())
; Items which are added, removed or changed during the loop.
grow(a) {
	for v in a
		if v < 4
			a.Push(v + 2)
	return a
}
p("grow", grow([1, 2]))
shrink(a) {
	s := ""
	for i, v in a {
		s .= v
		if v = 2
			a.RemoveAt(1)
	}
	return s
}
p("shrink", shrink([1, 2, 3, 4]))
mapDel(m) {
	s := ""
	for k, v in m {
		s .= k
		if m.Has("c")
			m.Delete("c")
	}
	return s
}
p("mapDel", mapDel(Map("a", 1, "b", 2, "c", 3, "d", 4)))
; Functions as enumerators; the return value decides.
fe(n) {
	i := 0
	f(&a, &b := 0) {
		if i = n
			return 0
		a := ++i, b := "b" i
		return 1
	}
	return f
}
p("fe", [one(fe(3)), two(fe(2))])
class En {
	__Enum(n) => (out("  enum " n), this.next.Bind(this))
	i := 0
	next(&v, *) {
		out("  next")
		if ++this.i > 2
			return ""
		v := this.i / 2
		return "yes"
	}
}
p("En", one(En()))
errEnum(n) {
	i := 0
	return (&x) => ++i > n ? throwIt(ValueError("enum " i)) : (x := i, 1)
}
errLoop(e) {
	x := "x", s := ""
	try
		for x in e
			s .= x
	catch as err_
		s .= err_.Message
	return [s, x]
}
p("errLoop", errLoop(errEnum(2)))
class Bad {
	__Enum(n) => 5
}
t("bad enum", () => one(Bad()))
; A_Index, continue, until and else.
idx(a) {
	s := ""
	loop 2
		for v in (out("  outer " A_Index), a) {
			if v = "skip"
				continue
			s .= A_Index v
		}
	until A_Index = 1
	else
		s .= "else"
	return s
}
p("idx", idx(["a", "skip", "c"]))
unt(a) {
	s := 0
	for v in a
		s += v
	until s > 4
	return s
}
p("unt", unt([1, 2, 3, 4]))
sums(m) {
	n := 0, k2 := ""
	for k, v in m
		n += v * k, k2 .= k
	return [n, k2]
}
p("sums", sums(Map(2, 3, 4, 0.5))), t("sums bad", () => sums(Map("x", 1)))
clos(a) {
	fs := []
	for v in a
		fs.Push(((x) => () => x)(v))
	s := ""
	for f in fs
		s .= f()
	return s
}
p("clos", clos([1, "b", 2.5]))
refs(a) {
	s := ""
	for v in a
		chg(&v), s .= v
	return s
}
chg(&v) => v .= "!"
p("refs", refs([1, 2])), p("three", three([[1, 2]]))
three(a) {
	for p_ in a
		for i, v in p_
			t_ := (t_ ?? 0) + i * v
	return t_
}
#SingleInstance Off
