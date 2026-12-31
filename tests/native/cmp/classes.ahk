; Classes: instance and static members, inheritance, super, properties with parameters, meta-functions, enumerators.
#Include _cmp.ahk
class CA {
	x := 1, y := this.x + 1
	static count := 0, Name := "A!"
	__New(v := 5) {
		CA.count++
		this.v := v
		this.log("new A " v)
	}
	log(s) => out("  " s)
	Get() => this.v
	Who() => "A" this.Get()
	static Make(p*) => this(p*)
	static Create() => Type(this())
	Twice => this.v * 2
	Prop {
		; v2.1 only: get => this.p_ ?? "unset"
		set => this.p_ := value . "+"
	}
	Item[i, j := 10] {
		get => i + j + this.v
		set => this.i_ := [i, j, value]
	}
}
class CB extends CA {
	x := 10, z := this.y
	__New(v) {
		super.__New(v + 1)
		this.log("new B")
	}
	Get() => super.Get() * 100
	Who() => "B" super.Who()
	Prop {
		get => "<" super.Prop ">"
		set => super.Prop := "b" value
	}
	static Make(p*) => super.Make(7)
}
class E extends CB {
	__New(p*) => super.__New(p*)
}
a := CA(), p("a", [a.x, a.y, a.v, a.Get(), a.Who(), a.Twice])
b := CB(3), p("b", [b.x, b.y, b.z, b.v, b.Get(), b.Who(), b.Twice])
p("make", [CA.Make(2).v, CB.Make().v, E.Make().v, CB(1).Who()]), p("count", [CA.count, CB.count])
CB.count := 100, p("count", [CA.count, CB.count]), t("create", () => CA.Create())
use(o) {
	o.Prop := "q"
	s := o.Prop
	o.Item[1] := 5, o.Item[2, 3] := 6
	return [s, o.Item[1], o.Item[1, 2], o.i_]
}
t("use a", () => use(a)), t("use b", () => use(b))
t("readonly", () => a.Twice := 1), t("no method", () => a.nope()), t("no prop", () => a.nope), t("no static", () => CA.nope), t("too many", () => a.Get(1)), t("no super", () => b.%"x"%())
own(o) {
	s := ""
	for k, v in o.OwnProps()
		s .= k " "
	return s
}
p("own", own(b)), p("has", [b.HasOwnProp("Get"), b.HasMethod("Get"), b.HasProp("Prop"), HasBase(b, CA.Prototype)])
; Meta-functions.
class M {
	__Get(name, params) => (out("  __Get " name " " r(params)), name)
	__Set(name, params, value) => out("  __Set " name " " r(params) " " r(value))
	__Call(name, params) => (out("  __Call " name " " r(params)), name "()")
	real := 1
	__Item[i*] {
		get => (out("  item " r(i)), i.Length)
		set => out("  item set " r(i) " " r(value))
	}
}
meta(m) {
	x := m.foo
	y := m.bar[1, 2]
	z := m.baz(3, "4")
	m.qux := 5
	m.qux2[7] := 8
	w := m[1] + m[2, 3] + m[]
	m[4] := "v"
	m.foo2 .= "x"
	return [x, y, z, w, m.real]
}
t("meta", () => meta(M()))
; Enumerators.
class En {
	n := 3
	__Enum(vars) {
		out("  __Enum " vars)
		i := 0
		one(&a) => i++ < this.n ? (a := i, true) : false
		two(&a, &b) => i++ < this.n ? (a := i, b := i * i, true) : false
		return vars = 1 ? one : two
	}
}
en1(o) {
	s := ""
	for a in o
		s .= a " "
	for a, b in o
		s .= a "=" b " "
	return s
}
p("en", en1(En())), p("spread", [En()*])
; Call and __Call through an object, and functions stored in properties.
class F {
	Call(x) => "called " x
	static Call(x) => "static " x
}
inv(f, x) => f(x)
fo := {}, fo.base := F.Prototype, p("inv", [inv(fo, 1), F(2), inv(x => x "!", 3)])
o := {f: (this, x) => [this.k, x], k: "kk"}, p("prop func", o.f(1)), p("get prop func", (o.f)(o, 2))
; Nested classes and __Init.
class N {
	class Inner {
		v := N.K
		static s := "inner static"
	}
	static K := "K"
	inn := N.Inner()
}
p("nested", [N().inn.v, N.Inner.s, N.Inner.Prototype.__Class])
; Properties defined at run time.
dp(o) {
	o.DefineProp("calc", {get: (t) => t.a + 1, set: (t, v) => t.a := v * 2})
	o.DefineProp("m", {call: (t, x) => t.a . x})
	o.calc := 5
	return [o.calc, o.m("z"), o.a]
}
p("dp", dp({a: 0}))
fluent(o) => o.Add(1).Add("b").Add(2.5).s
class Fl {
	s := ""
	Add(x) => (this.s .= x, this)
}
p("fluent", fluent(Fl()))
str(o) => String(o) "!"
class Ts {
	ToString() => "tostring"
}
p("str", str(Ts())), t("str format", () => Format("{}", Ts())), t("str none", () => str({}))
num(o) => o.a + o.b * o.c - o.d
p("num", num({a: 1, b: 2.5, c: "3", d: 0x10})), t("num bad", () => num({a: 1, b: "x", c: 3, d: 1}))
chk(o) => (o is CA) (o is CB) (o is Object)
p("chk", chk(a) chk(b) chk(o) chk(5))
cmp_(o) => o == o && o != {} && !(o = "")
p("same", cmp_(a))
#SingleInstance Off
