; Array, Map and object access: indexes, missing items, Default, items of every type, nested containers.
#Include _cmp.ahk
get(a, i) => a[i]
set(a, i, v) => (a[i] := v, a)
arr := ["a", 2, 3.5, , {k: 1}, [7]]
for i in [1, 2, 3, 4, 5, 6, 7, 0, -1, -6, -7, "2", 2.0, 2.5, "x", ""]
	t("get " r(i), () => get(arr, i))
for i in [1, 3, 4, 0, -1, "2", 1.0]
	t("set " r(i), () => set([1, 2, 3], i, "v"))
t("get2", () => [1][1, 2]), t("get0", () => [1][])
m := Map("a", 1, 1, "int", 1.5, "flt", "1", "str", "A", "upper")
for k in ["a", "A", 1, "1", 1.5, "1.5", 2, "", 1.0]
	t("map " r(k), () => get(m, k))
keys(m) {
	s := ""
	for k, v in m
		s .= r(k) "=" r(v) " "
	return s
}
p("keys", keys(m))
mset(m) {
	m[5] := 1, m["5"] := 2, m[5.0] := 3, m[-1] := 4, m["z"] := [1], m["Z"] := m["z"]
	m["z"].Push(2)
	m[arr] := "obj"
	return [m.Count, m[5], m["5"], m["Z"], m[arr], m.Has(5), m.Has("6"), m.Get("none", "def"), m.Delete(5), m.Count]
}
p("mset", mset(Map())), t("get none", () => Map().Get("q")), t("del none", () => Map().Delete("q"))
def(m) {
	m.Default := "dflt"
	return [m["nope"], m.Count, m.Get("nope", 1), m["nope"] .= "x", m.Count]
}
t("def", () => def(Map()))
ci(m) {
	m.CaseSense := "Off", m["Key"] := 1, m["KEY"] += 1
	return m
}
p("ci", ci(Map()))
adef() {
	a := [1, , 3]
	a.Default := 0
	s := 0
	loop a.Length
		s += a[A_Index]
	return [s, a[2], a.Has(2)]
}
p("adef", adef())
ops(a) {
	a.Push(4, 5), a.InsertAt(1, 0), x := a.Pop(), y := a.RemoveAt(2), a.Length := 6, a[6] := "end"
	return [a, x, y, a.Length, a.Has(5)]
}
p("ops", ops([1, 2, 3])), t("pop empty", () => [].Pop()), t("len", () => (a => (a.Length := "x", a))([]))
clone(a) {
	b := a.Clone(), b[1] := "changed", b[2].x := "shared"
	return [a, b]
}
p("clone", clone([1, {x: 0}]))
nested(n) {
	g := []
	loop n {
		row := [], i := A_Index
		loop n
			row.Push(i * A_Index)
		g.Push(row)
	}
	g[2][3] += 100, g[n][n] := g[1][1] . g[2][2]
	s := 0
	for row in g
		for v in row
			s += v
	return [s, g[2], g[n][n]]
}
p("nested", nested(4))
objs(o) {
	o.list.Push(o.n), o.map["k"] := o.n + 1, o.sub.deep.v := o.map["k"] * 2, o.new := o.sub.deep.v
	return o
}
p("objs", objs({n: 5, list: [], map: Map(), sub: {deep: {v: 0}}}))
lit(x) => {a: x, b: [x, x + 1], c: Map(x, x), d: {e: x "s"}, %"dyn" x%: 1}
p("lit", lit(1)), p("lit", lit(2.5))
own(o) => [ObjOwnPropCount(o), o.HasOwnProp("a"), o.DeleteProp("a"), o.HasOwnProp("a"), ObjOwnPropCount(o)]
p("own", own({a: 1, b: 2}))
types(a) {
	s := ""
	for v in a
		s .= Type(v) " "
	return s
}
p("types", types([1, 1.0, "1", a => a, {}, [], Map(), Error, Buffer(1)]))
cnt(text) {
	c := Map()
	loop parse text
		c[A_LoopField] := c.Get(A_LoopField, 0) + 1
	return c
}
p("cnt", cnt("mississippi"))
sieve(n) {
	a := [], a.Length := n
	loop n
		a[A_Index] := true
	a[1] := false, c := 0
	loop n
		if a[i := A_Index] {
			c++, j := i * i
			while j <= n
				a[j] := false, j += i
		}
	return c
}
p("sieve", sieve(1000))
sort(a) {
	loop a.Length - 1 {
		i := A_Index + 1, v := a[i]
		while i > 1 && a[i - 1] > v
			a[i] := a[i - 1], i--
		a[i] := v
	}
	return a
}
p("sort", sort([5, 2.5, 9, -1, "3", 0])), t("sort bad", () => sort([1, "x", 2]))
buf(n) {
	b := Buffer(n * 4, 0), s := 0
	loop n
		NumPut("int", A_Index * 1000003 * 977, b, (A_Index - 1) * 4)
	loop n
		s += NumGet(b, (A_Index - 1) * 4, "int"), s += NumGet(b, (A_Index - 1) * 4, "uchar")
	return s
}
p("buf", buf(100)), t("buf bad", () => NumGet(Buffer(4), 4, "int"))
str(o) => o[1]
t("str idx", () => str("abc")), t("int idx", () => str(5)), t("no idx", () => str({}))
prop(o) => o.Length
t("str prop", () => prop("abc")), t("int prop", () => prop(5)), p("arr prop", prop([1, 2]))
self() {
	a := [1], a.Push(a[1] + a.Length, a.Length), a.Push(a*)
	return a
}
p("self", self())
#SingleInstance Off
