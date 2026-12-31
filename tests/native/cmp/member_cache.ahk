; Compiled code remembers at each call site which member was found, and uses strings and objects of properties
; and items without copying them.  Everything here changes such things at the worst time.
#Include _cmp.ahk
class CA {
	x := 1, s := "text", o := {n: 5}
	static count := 0, name := "class A"
	M(v) => "A.M " v
	P {
		get => "A.P get"
		set => this.last := "A.P set " value
	}
	Del => (this.o := "", this.s := "", "gone")
	Chg() => (this.s := "changed " StrLen(this.s), this.s)
	__Item[k] {
		get => "item " k
		set => this.last := k "=" value
	}
}
class CB extends CA {
	M(v) => "B." super.M(v)
	P {
		get => "B>" super.P
		set => super.P := value "!"
	}
}
; Many kinds of objects at the same call sites.
get(o) => o.x
set(o, v) => (o.x := v, o.x)
meth(o) => o.M(1)
item(o) => o["k"]
setitem(o, v) => o["k"] := v
t2(label, fn, a*) => t(label, () => fn(a*))
prop(o) => (o.P := 2, o.P)
class G {
	__Get(n, p) => "G." n p.Length
	__Set(n, p, v) => out("  set " n "=" r(v))
	__Call(n, p) => "call " n p.Length
}
kinds() {
	own := {x: "own", M: (this, v) => "own M" v}, own2 := {}, own2.x := 3
	noncall := {M: 5}, arr := [1, 2], arr.x := "arr", m := Map("x", 1), m.x := 2.5
	for o in [CA(), CB(), own, own2, G(), arr, m, CA, CB, "str", 5, 1.5, noncall, Buffer(4), CA.Prototype, get] {
		i := A_Index
		loop 2 {
			t2("get " i, get, o), t2("meth " i, meth, o), t2("prop " i, prop, o)
			if (i != 15)
				t2("set " i, set, o, "v" i)
			t2("item " i, item, o)
			if IsObject(o) && i != 11 && i != 6
				t2("setitem " i, setitem, o, i)
		}
	}
}
kinds()
; The class changes between two uses of the same call site.
changes() {
	b := CB(), s := ""
	loop 12 {
		i := A_Index
		s .= i ":" meth(b) "|" prop(b) "|" get(b) "|" (b.HasProp("q") ? useq(b) : "-") "`n"
		switch i {
		case 1: CA.Prototype.DefineProp("M", {call: (this, v) => "new A.M"})
		case 2: CB.Prototype.DefineProp("M", {call: (this, v) => "new B.M"})
		case 3: CB.Prototype.DeleteProp("M")
		case 4: CB.Prototype.DeleteProp("P")
		case 5: CA.Prototype.DefineProp("q", {get: (this) => "q1"})
		case 6: CA.Prototype.DefineProp("q", {value: "q value"})
		case 7: CB.Prototype.q := "B q"
		case 8: b.q := "own q"
		case 9: b.DeleteProp("q"), b.DeleteProp("x"), CA.Prototype.x := "proto x"
		case 10: b.Base := {M: (this, v) => "other base", P: 0, x: "base x"}
		case 11: b.Base := CA.Prototype, CA.Prototype.DefineProp("x", {get: (this) => "getter x"})
		}
	}
	CA.Prototype.DeleteProp("x")
	return s
}
useq(b) => b.q
out(changes())
; __Set, accessors and read-only properties which appear after properties were created there.
new_(o, v) => (o.fresh := v, o.fresh)
class S1 {
}
fresh() {
	s := ""
	loop 8 {
		o := S1()
		try
			s .= r(new_(o, A_Index)) " "
		catch Any as e
			s .= Type(e) " "
		switch A_Index {
		case 2: S1.Prototype.DefineProp("__Set", {call: (this, n, p, v) => this.DefineProp(n, {value: "by __Set " v})})
		case 3: S1.Prototype.DeleteProp("__Set")
		case 4: Object.Prototype.DefineProp("fresh", {get: (this) => "read-only"})
		case 5: Object.Prototype.DefineProp("fresh", {get: (this) => "g", set: (this, v) => ""})
		case 6: Object.Prototype.DeleteProp("fresh")
		case 7: S1.Prototype.fresh := "value in the prototype"
		}
	}
	return s
}
p("fresh", fresh())
own__Set() {
	o := {}, o.DefineProp("__Set", {call: (this, n, p, v) => out("  own __Set " n)})
	return new_o(o)
}
new_o(o) {
	loop 2
		o.zz := A_Index
	return o.HasOwnProp("zz")
}
p("own __Set", own__Set())
; Values of properties are changed or deleted after they were read, within the same expression.
loans(a) {
	p("l1", a.s . a.Chg() . a.s), a.s := "text"
	p("l2", [a.s, a.Del, a.s, a.o])
	a := CA(), p("l3", a.s . (a.s := "new") . a.s)
	a := CA(), p("l4", a.o.n + (a.o := {n: 7}).n + a.o.n)
	a := CA(), p("l5", StrLen(a.s) . a.Del . StrLen(a.s))
	a := CA(), a.s := a.s, a.o := a.o, p("l6", [a.s, a.o])
	a := CA(), a.s := SubStr(a.s, 2), p("l7", a.s), a.s .= a.s, p("l8", a.s)
	a := CA(), a := a.o, p("l9", a.n)
	a := CA(), a.o := a.o.n, p("l10", a.o)
	a := CA(), a.o := {s: a.s, a: a}, a := a.o.a.o.s, p("l11", a)
	a := CA(), p("l12", three(a.s, a.Chg(), a.s)), p("l13", a.s = a.Chg() ? "same" : a.s)
	a := CA(), p("l14", (a.s ? a.s : a.Del) . a.s), p("l15", a.s && a.o && a.s)
	a := ["one", "two", {k: "three"}], p("l16", a[1] . (a[1] := "ONE") . a.Pop().k . a.Length . a[2])
	a := ["one"], a[1] := a[1] a[1], p("l17", a), p("l18", a[1] . a.RemoveAt(1) . a.Length)
	m := Map("a", "first"), p("l19", m["a"] . (m["a"] := "second") . m.Delete("a") . m.Count)
	m := Map(), m["o"] := {t: "in map"}, p("l20", m["o"].t . (m["o"] := "x") . m["o"])
	a := [[1, [2, "deep"]]], a := a[1][2][2], p("l21", a)
	a := CA(), a.o.n += a.o.n++, p("l22", a.o.n), a.o.n .= a.o.n, p("l23", a.o.n)
	a := CA(), a.o.n += chgo(a), p("l24", a.o)
}
three(x, y, z) => x "/" y "/" z
chgo(a) => (a.o := {n: 100}, 1)
loans(CA())
gl := {s: "global", o: {s: "inner"}}
globals() {
	global gl
	gl := gl.s, p("g1", gl), gl := {s: "again", o: {s: "inner"}}, gl := gl.o, p("g2", gl)
	gl := gl.s . drop(), p("g3", gl)
}
drop() {
	global gl := ""
	return "."
}
globals()
; An object which is deleted while its method runs, and __Delete at every step.
class CD {
	__New(n) => this.n := n
	__Delete() => out("  delete " this.n)
	Kill() {
		global gl := ""
		return "alive " this.n
	}
	Next() => CD(this.n + 1)
}
deleted() {
	global gl := CD(1)
	p("d1", gl.Kill()), d := CD(2), d := d.Next(), p("d2", d.n), d := CD(5).Next().Next().n, p("d3", d)
	o := {d: CD(20)}, o.d := CD(21), o.d := 1, p("d4", o.d), o.d := CD(22), o.d := "s", p("d5", o.d)
	a := [CD(30)], a[1] := CD(31), a[1] := 0, a.Push(CD(32)), a.Pop(), p("d6", a)
	m := Map(1, CD(40)), m[1] := CD(41), m[1] := "x", p("d7", m)
}
deleted()
; Creating instances.
class N1 {
	a := 1
}
class N2 extends N1 {
	b := this.a + 1
	__New(x, y := "def", z*) => (this.x := x, this.y := y, this.z := z.Length)
}
class N3 extends Map {
	__New(p*) => super.__New("k", "v", p*)
}
class N4 extends N2 {
	static Call(p*) => p.Length ? super.Call(p*) : "no instance"
	static v := 1
}
class N5 {
	__New() => (N5.n++, N5.n > 2 ? this.fail() : 0)
	static n := 0
}
class N6 extends Array {
}
make(c, p*) => c(p*)
make0(c) => c()
make2(c, x, y) => c(x, y)
create() {
	for c in [N1, N2, N3, N4, N5, N6, Map, Array, Object, Buffer, Error, N1, N5, N5]
		t2("make0 " A_Index, make0, c), t2("make2 " A_Index, make2, c, 3, 4), t2("make " A_Index, make, c, 1, 2, 3, 4)
	N1.Prototype.DefineProp("__New", {call: (this, x) => this.late := x}), t("late 1", () => N1(5).late), t("late 2", () => N1())
	N1.Prototype.DeleteProp("__New"), t("late 3", () => N1(5)), t("late 4", () => N1().a)
	N2.Prototype := N1.Prototype, t("other prototype", () => r(make2(N2, 1, 2)))
	N1.DefineProp("Call", {call: (this) => "own Call"}), t("own Call", () => make0(N1)), N1.DeleteProp("Call"), t("without", () => make0(N1).a)
}
create()
class Rec {
	__New(n) {
		if n
			this.child := make1(Mod(n, 2) ? Rec : Rec2, n - 1)
		this.n := n
	}
	Sum() => this.n + (this.HasOwnProp("child") ? this.child.Sum() : 0)
}
class Rec2 {
	z := 100
	__New(n) => (this.n := n, this.child := n ? make1(Rec, n - 1) : {Sum: (this) => 1000})
	Sum() => this.z + this.child.Sum()
}
make1(c, x) => c(x)
p("rec", make1(Rec, 9).Sum())
; Errors in the slow and the quick way, with the same details.
errs(o) {
	t("e1", () => o.nope), t("e2", () => o.nope()), t("e3", () => o.M()), t("e4", () => o.M(1, 2, 3)), t("e5", () => o.Fail()), t("e6", () => o[1, 2])
}
class E1 extends CA {
	Fail() => this.s.Bad()
	M(v) => 1
}
errs(E1()), errs({}), errs([]), errs(Map()), errs("s"), errs(E1)
ErrIn(a) => a.Pop()
t("pop", () => ErrIn([])), t("pop 2", () => ErrIn([1, , 3])), t("unset", () => ErrIn([1, unset])), t("has", () => [1, unset, 3].Has(2))
mapkeys(m) {
	m[1] := "i", m["1"] := "s", m[1.0] := "f", m[m] := "o"
	return [m[1], m["1"], m[1.0], m[m], m.Has(1), m.Has("1"), m.Has(1.5), m.Get(1), m.Get("no", "default"), m.Count]
}
p("map", mapkeys(Map())), t("map get", () => Map().Get("a")), t("map item", () => Map()["a"]), t("map obj", () => mapkeys({}))
cs(m) => (m["Ab"] := 1, m["aB"] := 2, [m["AB"], m.Count])
m := Map(), m.CaseSense := "Off", p("caseless", cs(m)), m := Map(), m.Default := "dflt", p("default", m["none"])
#SingleInstance Off
