; Included by compat20.ahk and compat21.ahk, which set the mode.
nothing() {
	x := 1
}
bare() {
	return
}
some(b) {
	if b
		return b
}
someb(b) {
	if b
		return b
	return
}
expl() {
	; v2.1 only: return unset
}
arrowNone() => nothing()
arrowBuiltin(a) => a.Push(1)
; v2.1 only: arrowExpl() => (expl()?)
empty() {
}
set(x) {
	y := "old"
	y := x()
	return y
}
for f in [nothing, bare, () => some(0), () => some(1), () => someb(0), expl, arrowNone, () => arrowBuiltin([]), arrowExpl, empty] {
	t("call " A_Index, f)
	t("maybe " A_Index, () => f() "default")
	t("concat " A_Index, () => "<" f() ">")
	t("assign " A_Index, () => set(f))
	t("arg " A_Index, () => r(f()))
}
stmt() {
	nothing()
	some(0)
	expl()
	(nothing(), 1)
	return "ok"
}
t("stmt", stmt)
cond(f) {
	if f()
		return "true"
	return "false"
}
t("cond", () => cond(nothing)), t("cond some", () => cond(() => some(0)))
t("map", () => Map()["k"]), t("map get", () => Map().Get("k")), t("arr", () => [1, unset][2])
t("del", () => [1, 2].Delete(1)), t("prop", () => {}.none), t("delprop", () => {}.DeleteProp("x")), t("own", () => {}.GetOwnPropDesc("x"))
rx() {
	RegExMatch("a", "b", &m)
	return IsSet(m) ? r(m) : "unset"
}
t("rx", rx)
class C {
	M() {
		this.x := 1
	}
	N(b) {
		if b
			return b
	}
	P {
		get {
			if this.HasProp("x")
				return this.x
		}
		set {
		}
	}
	__Item[i] {
		get {
		}
	}
	static S() {
	}
}
t("m", () => C().M()), t("n", () => C().N(0)), t("n1", () => C().N(1)), t("p", () => C().P), t("item", () => C()[1]), t("s", () => C.S()), t("n str", () => "a" C().N(0)), t("set", () => C().P := 5)
clos() {
	f() {
		v := 1
	}
	return f()
}
t("clos", clos)
arr() => [nothing(), some(0)]
t("array", arr)
loops() {
	s := ""
	for x in [1, 2]
		s .= some(x = 2) . "-"
	while some(0)
		s .= "w"
	return s
}
t("loops", loops)
tern(b) => b ? nothing() : some(0)
t("tern 1", () => tern(1)), t("tern 0", () => tern(0))
#SingleInstance Off
