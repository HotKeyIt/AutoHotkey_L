; Switch: comparison rules, several values, default anywhere, no value, CaseSense, objects, jumps out of it.
#Include _cmp.ahk
note(s, v) => (out("  " s), v)
sw(x) {
	switch x {
	case 1: return "int 1"
	case "1": return "str 1"
	case 2.0: return "float 2"
	case "a", "b": return "a or b"
	case "A": return "A"
	case "": return "empty"
	case 0x10: return "16"
	case "3": return "str 3"
	default: return "default"
	}
}
for x in [1, "1", 1.0, "1.0", 2, "2", "2.0", "a", "B", "A", "b", "", 16, "16", "0x10", 3, "3", " 3", 3.0, 0, [], "zz"]
	p(r(x), sw(x))
ints(x) {
	switch x {
	case 0: s := "zero"
	case 1, 2, 3: s := "few"
	case -1: s := "neg"
	case 4294967296: s := "big"
	default: s := "other"
	}
	return s
}
for x in [0, 2, 3, -1, 4294967296, 7, "2", 2.0, "x"]
	p("ints " r(x), ints(x))
strs(x) {
	switch x {
	case "red": n := 1
	case "Red": n := 2
	case "green", "blue": n := 3
	}
	return n ?? 0
}
for x in ["red", "Red", "RED", "blue", "", 5]
	p("strs " r(x), strs(x))
cs(x, c) {
	switch x, c {
	case "abc": return "low"
	case "ABC": return "up"
	case 1: return "one"
	case "é": return "e"
	default: return "none"
	}
}
for x in ["abc", "ABC", "Abc", 1, "1", 1.0, "01", "É"]
	p("cs " r(x), [cs(x, "On"), cs(x, "Off"), cs(x, "Locale"), cs(x, 1), cs(x, 0)])
t("cs bad", () => cs("a", "x")), t("cs obj", () => cs([], 0)), t("cs case obj", () => csobj("a"))
csobj(x) {
	switch x, 1 {
	case "b", []: return 1
	}
}
; Default at the start or in the middle is still only used if nothing matches.
def(x) {
	switch x {
	default: s := "D"
	case 1: s := "1"
	case 2:
	case 3: s := "3"
	}
	return s ?? "no fall through"
}
for x in [1, 2, 3, 4]
	p("def " x, def(x))
lazy(x) {
	switch note("value", x) {
	case note("c1", 1), note("c2", 2): return "12"
	case note("c3", 3): return "3"
	default: return "d"
	}
}
p("lazy", lazy(1)), p("lazy", lazy(2)), p("lazy", lazy(4))
noval(x) {
	switch {
	case x > 10: return "big"
	case x > 5, x = 0: return "mid or zero"
	case x: return "true"
	default: return "false"
	}
}
for x in [11, 6, 0, 1, -3]
	p("noval " x, noval(x))
t("noval str", () => noval("s"))
o1 := {}, o2 := {}
obj(x) {
	switch x {
	case o1: return "o1"
	case o2: return "o2"
	case "": return "str"
	}
	return "no"
}
p("obj", [obj(o1), obj(o2), obj({}), obj("")])
; Blocks in cases, break and continue of an enclosing loop, nested switches, the value changes.
loopSw(a) {
	s := ""
	for v in a {
		switch v {
		case 1:
			s .= "one "
			if s = "one one "
				continue
			s .= "| "
		case 2:
			break
		case 3:
		{
			s .= "three "
		}
		default:
			switch Type(v) {
			case "String": s .= "str "
			case "Float": s .= "flt "
			}
		}
		s .= "- "
	}
	return s
}
p("loopSw", loopSw([1, 1, 3, "x", 2.5, 2, 1]))
chg(x) {
	switch x {
	case (x := 5): return "changed " x
	case 1: return "one " x
	}
	return "none " x
}
p("chg", chg(1)), p("chg", chg(5))
err_(x) {
	switch x {
	case ("a") + 1: return 1
	default: return "default"
	}
}
t("err case", () => err_(1)), t("err value", () => sw(("a") * 2))
empty(x) {
	switch x {
	}
	switch x {
	default:
	}
	return x
}
p("empty", empty(1))
fn(k, a, b) {
	switch k {
	case "+": return a + b
	case "-": return a - b
	case "*": return a * b
	case "/": return b = 0 ? "div" : a / b
	}
	throw ValueError("bad op", , k)
}
p("fn", [fn("+", 1, 2), fn("-", 1.5, 2), fn("*", "3", 2), fn("/", 1, 0), fn("/", 1, 4)]), t("fn", () => fn("%", 1, 1))
g := 0
switch g {
case 0:
	g := 1
	p("top", g)
case 1:
	p("not here", g)
}
#SingleInstance Off
