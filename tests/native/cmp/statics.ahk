; Static variables: initialised once and when, order, recursion, static functions, closures sharing them.
#Include _cmp.ahk
note(s, v?) => (out("  init " s), v ?? s)
cnt() {
	static n := 0, m := note("m", 100)
	n += 1, m -= n
	return n ":" m
}
out("before")
p("cnt", cnt()), p("cnt", cnt()), p("cnt", cnt())
; An initialiser which is not reached is not executed until it is reached.
cond(b) {
	if b {
		static x := note("x", 5)
		x++
	}
	return IsSet(x) ? x : "not yet"
}
p("cond 0", cond(0)), p("cond 1", cond(1)), p("cond 1", cond(1)), p("cond 0", cond(0))
seq() {
	static a := note("a", 1), b := note("b", a + 1), c := a + b
	return [a++, b, c]
}
p("seq", seq()), p("seq", seq())
params(x) {
	static first := x
	return [first, x]
}
p("params", params(1)), p("params", params("2")), p("params", params(3.5))
inLoop() {
	s := ""
	loop 3 {
		static v := note("loop " A_Index, A_Index * 10)
		v += 1
		s .= v " "
	}
	return s
}
p("inLoop", inLoop()), p("inLoop", inLoop())
nosets() {
	static u
	r_ := IsSet(u)
	u := 1
	return r_
}
p("nosets", nosets() nosets())
rec(n) {
	static depth := 0, max := 0
	depth++
	if depth > max
		max := depth
	if n
		rec(n - 1)
	depth--
	return max "/" depth
}
p("rec", rec(4)), p("rec", rec(2))
; The function calls itself from the initialiser.
selfInit(n) {
	static v := n ? selfInit(n - 1) . n : "z"
	return v
}
p("selfInit", selfInit(3)), p("selfInit", selfInit(0))
; An initialiser which throws is tried again.
thr() {
	static tries := 0
	tries++
	static v := tries < 3 ? throwIt(ValueError("t" tries)) : "ok" tries
	return v
}
loop 4
	t("thr", thr)
types() {
	static v := 1
	old := v
	v := v is Integer ? v / 2 : v is Float ? "s" v : v is String && v != "arr" ? "arr" : [v]
	return old
}
loop 5
	p("types", types())
obj() {
	static o := {n: 0}, a := [], m := Map()
	o.n++, a.Push(o.n), m[o.n] := a.Length
	return [o, a, m]
}
obj(), p("obj", obj())
memo(n) {
	static cache := Map()
	if cache.Has(n)
		return cache[n]
	return cache[n] := n < 2 ? n : memo(n - 1) + memo(n - 2)
}
p("memo", memo(80))
outer(k) {
	static total := 0
	add(x) {
		static calls := 0
		calls++, total += x
		return calls
	}
	add(k)
	return [add(k), total]
}
p("outer", outer(1)), p("outer", outer(10))
outer2() {
	static helper(x) => x * 2 + base
	static base := 5
	return helper(4)
}
p("outer2", outer2())
gen(n) {
	static ids := []
	ids.Push(n)
	return () => ids.Push("c" n)
}
g1 := gen(1), g2 := gen(2), p("ids", [g1(), g2()])
class S {
	static a := note("S.a", 1), b := S.a + 1
	static M() {
		static k := note("M.k", 7)
		return ++k
	}
	Inst() {
		static calls := 0
		return ++calls
	}
}
p("S", [S.b, S.M(), S.M()]), p("inst", [S().Inst(), S().Inst()])
arrow() => note("arrow")
p("arrow", arrow())
glb := note("top", 1)
p("top", glb)
#SingleInstance Off
