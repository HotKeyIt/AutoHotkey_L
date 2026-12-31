; Every compound assignment on variables, properties, items, globals and statics, with their results.
#Include _cmp.ahk
#Requires AutoHotkey v2.0
vr(x, y) {
	a := b := c := d := e := f := g := h := i := j := k := x
	r_ := [a += y, b -= y, c *= y, d .= y]
	try e /= y
	try f //= y
	try g &= y
	try h |= y
	try i ^= y
	try j <<= y
	try k >>= y
	return [r_, e, f, g, h, i, j, k]
}
for x in [12, -7, 2.5, "9"]
	for y in [2, 3, 1.5, "2", 0]
		t(r(x) " " r(y), () => vr(x, y))
shr(x, n) => (x >>>= n, x)
p("shr", [shr(-1, 60), shr(256, 4)])
prop(o, y) {
	o.a += y, o.b -= y, o.c *= y, o.d .= y, o.e /= y
	return [o.a += 1, o]
}
p("prop", prop({a: 1, b: 2.5, c: "3", d: "s", e: 4}, 2))
item(a, y) {
	a[1] += y, a[2] -= y, a[-1] .= y
	return [a[1] *= 2, a]
}
p("item", item([1, 2.5, "z"], 3))
mp(m, y) {
	m["n"] += y, m["s"] .= y, m["n"] |= 8
	return [m["n"] <<= 1, m]
}
p("map", mp(Map("n", 1, "s", ""), 2)), t("map none", () => mp(Map("n", 1), 2))
gl := 1, gs := "g"
glob() {
	global gl, gs
	gl += 4, gl *= gl, gs .= gl
	return gs
}
p("glob", glob()), p("glob", glob()), p("gl", gl)
stat() {
	static n := 1, s := ""
	n *= 2, s .= n ","
	return s
}
stat(), stat(), p("stat", stat())
; The target of a failed assignment is unchanged.
fail(x) {
	try x += "a"
	try x *= {}
	try x //= 0
	try x <<= 64
	try x -= ""
	return x
}
p("fail", [fail(5), fail(1.5), fail("s")])
failp(o) {
	try o.x += "a"
	try o.y += 1
	try o.x //= 0
	return o
}
p("failp", failp({x: 1}))
; Chains and assignments as operands.
chain(x) {
	a := b := x + 1
	a += b += 2
	c := (a -= 1) * (b *= 2)
	return [a, b, c]
}
p("chain", [chain(1), chain(0.5), chain("4")])
asgIn(x) => [(x += 1) + (x += 1), x, -(x *= 2), x]
p("asgIn", [asgIn(1), asgIn(1.5)])
; Compound assignment to an unset variable is an error, except .= and ??=.
uns(k) {
	switch k {
	case 1: a += 1
	case 2: a .= 1
	; v2.1 only: case 3: a ??= 1
	case 4: a := (b ?? 5) + 1
	case 5: a++
	}
	return a
}
loop 5
	t("uns " A_Index, () => uns(A_Index))
; The right side changes the target.
re(x) => (x += (x := 10), x)
re2(x) => (x .= (x := "q") . "r", x)
re3(a) => (a[1] += (a[1] := 10), a)
re4(o) => (o.v += chg(o), o.v)
chg(o) => (o.v := 100, 1)
p("re", [re(1), re(1.5), re2("a"), re2(5), re3([1]), re4({v: 1})])
mulasg(a, b) {
	a[b := 2] := b, a[a[2]] += b
	a[3] := a[1] := a[2]
	return [a, b]
}
p("mulasg", mulasg([0, 0, 0], 0))
logic(x, y) => (x |= y > 1, x &= ~2, x ^= x << 1, x)
p("logic", [logic(5, 2), logic(2, 0), logic("6", 3)])
str(s) {
	s .= 1 + 1, s .= 1.5 * 2, s .= s ? "T" : "F", s .= "", s .= StrLen(s)
	return s
}
p("str", [str(""), str("a"), str(0)])
expr(a, b) {
	a := a * b + b, b := a - b, a := (a + b) // 2
	return a << 1 | b & 1
}
p("expr", [expr(3, 4), expr(-3, 5)])
#SingleInstance Off
