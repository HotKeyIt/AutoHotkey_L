; Built-in functions which are written inline: the same results and errors as the functions themselves for all kinds of values.
#Include _cmp.ahk
class ToStr {
	ToString() => "obj"
}
obj := {}, cobj := ToStr(), buf := Buffer(16, 0xF5)
vals := [0, 1, -1, 2, 7, -7, 255, 256, 65535, 0x1F600, 0x110000, 9007199254740993, -9007199254740993, 9223372036854775807, -9223372036854775807 - 1
	, 0.0, -0.0, 0.5, -0.5, 1.5, 2.5, -2.5, 0.49999999999999994, 1e15 + 0.5, 4503599627370497.5, 1e19, -1e19, 1e300, 3.7, -3.2
	, "", "0", "5", " 5 ", "-3", "0x10", "2.5", "1e3", ".5", "abc", "a", "Z", " a b ", "`t x `n", "99999999999999999999", Chr(0x20AC) "x", "5a", obj, cobj, [1], buf]
one := Map("Abs", x => Abs(x), "Floor", x => Floor(x), "Ceil", x => Ceil(x), "Round", x => Round(x), "Sqrt", x => Sqrt(x), "Sin", x => Sin(x), "Cos", x => Cos(x), "Tan", x => Tan(x)
	, "ASin", x => ASin(x), "ACos", x => ACos(x), "ATan", x => ATan(x), "Exp", x => Exp(x), "Log", x => Log(x), "Ln", x => Ln(x), "Integer", x => Integer(x), "Float", x => Float(x)
	, "Number", x => Number(x), "String", x => String(x), "IsInteger", x => IsInteger(x), "IsNumber", x => IsNumber(x), "IsFloat", x => IsFloat(x), "IsObject", x => IsObject(x)
	, "StrLen", x => StrLen(x), "Ord", x => Ord(x), "Chr", x => Chr(x), "Trim", x => "<" Trim(x) ">", "LTrim", x => "<" LTrim(x) ">", "RTrim", x => "<" RTrim(x) ">", "Max", x => Max(x), "Min", x => Min(x)
	, "neg", x => -x, "plus", x => +x, "inc", x => (x++, x), "ts", x => Trim(SubStr(x, 2)), "ord2", x => Ord(SubStr(x, 1, 1)), "len2", x => StrLen(SubStr(x, 2, 2)))
for name, f in one {
	s := name ":"
	for v in vals
		s .= " " q(f, v)
	out(s)
}
two := Map("Mod", (a, b) => Mod(a, b), "Min", (a, b) => Min(a, b), "Max", (a, b) => Max(a, b), "Max3", (a, b) => Max(a, 2, b), "Min3", (a, b) => Min(1.5, a, b), "SubStr", (a, b) => SubStr(a, b)
	, "SubStr3", (a, b) => SubStr("Hello world", a, b), "InStr", (a, b) => InStr(a, b), "InStr1", (a, b) => InStr(a, b, true), "Trim", (a, b) => "<" Trim(a, b) ">"
	, "=", (a, b) => a = b, "==", (a, b) => a == b, "!=", (a, b) => a != b, "!==", (a, b) => a !== b, "+", (a, b) => a + b, "-", (a, b) => a - b, "*", (a, b) => a * b, "/", (a, b) => a / b
	, "//", (a, b) => b = -1 ? "" : a // b, "**", (a, b) => b is Number && Abs(b) < 100 ? a ** b : 0, "<", (a, b) => a < b, ">=", (a, b) => a >= b, "&", (a, b) => a & b, "|", (a, b) => a | b, "^", (a, b) => a ^ b
	, "<<", (a, b) => a << b, "is", (a, b) => a is Integer || b is Object, "sub=", (a, b) => SubStr(a, 1, 1) = SubStr(b, 1, 1), "sub==", (a, b) => SubStr(a, 2) == b, "sub num", (a, b) => SubStr(a, 1, 1) = 5
	, "part.", (a, b) => SubStr(a, 2) . Trim(b), "trim=", (a, b) => Trim(a) = "", "swi", (a, b) => sw(a, b))
sw(a, b) {
	switch a {
	case b: return "same"
	case "5": return "five"
	case 1, "a": return "1 a"
	case 0.5: return "half"
	default: return "-"
	}
}
short := [0, 1, -1, 5, -7, 2.5, -0.5, 1e19, "", "5", " 5 ", "0x10", "2.5", "abc", "A", " a b ", "99999999999999999999", obj, 9223372036854775807]
for name, f in two {
	if name = "Mod"
		p("Mod overflow", Mod(-9223372036854775807 - 1, -1))
	for a in short {
		s := name " " r(a) ":"
		for b in short
			s .= " " q(f, a, b)
		out(s)
	}
}
; Text
texts := ["", "a", "Hello World", "a,b;c", " x , y ", "ÄÖü straße É", "aaaa", "AbAb", 12.5, 7, "a`nb`nc", "tab`tsep"]
txt := Map("rep", s => StrReplace(s, "a", "xy"), "rep del", s => StrReplace(s, "b"), "rep cs", s => StrReplace(s, "A", "-", 1), "rep cs0", s => StrReplace(s, "A", "-", 0), "rep on", s => StrReplace(s, "A", "-", "On"), "rep same", s => StrReplace(s, "zz", "y")
	, "rep num", s => StrReplace(s, 1, 2), "rep empty", s => StrReplace(s, "", "x"), "rep count", s => (StrReplace(s, "a", "b", , &n), n), "rep limit", s => StrReplace(s, "a", "b", , , 1), "up", s => StrUpper(s), "low", s => StrLower(s), "title", s => StrTitle(s)
	, "split", s => StrSplit(s, ","), "split chars", s => StrSplit(s), "split omit", s => StrSplit(s, ",", " x"), "split max", s => StrSplit(s, "a", , 2), "split arr", s => StrSplit(s, ["a", ";"]), "split unset", s => StrSplit(s, , "l"), "split num", s => StrSplit(s, 2), "split empty", s => StrSplit(s, "")
	, "nested", s => StrReplace(StrReplace(s, "a", "b"), "b", "a") . StrUpper(StrReplace(s, "a", "q")), "part", s => StrUpper(SubStr(s, 2)) StrReplace(SubStr(s, 1, 3), "a", "o") StrSplit(SubStr(s, 2, 5), "a").Length)
for name, f in txt {
	s := name ":"
	for v in texts
		s .= " " q(f, v)
	out(s)
}
t("rep obj", () => StrReplace(obj, "a")), t("split obj", () => StrSplit(obj)), t("up obj", () => StrUpper([])), t("round obj", () => Round(obj, 2)), t("round str", () => Round("abc", 1))
; Numbers to text and back
for v in [0.0, -0.0, 1.0, -1.0, 0.5, 0.125, -0.375, 0.1, 1/3, 100.25, 123456789.5, 99999999999999.875, 123456789012345.125, 1e14, 1e15, 9007199254740992.0, 1e16, 1e17, 1e22, 1.5e-5, 5e-324, 1.7976931348623157e308, 2**53 + 0.0, 1e14 + 0.5, 0.0625] {
	s := "num " v " " (v . "") " " (v + 0) " " ("" v = v) " |"
	loop 11
		s .= " " Round(v, A_Index)
	s .= " | " Round(v, 1) " " Round(v, 2) " " Round(v, 3) " " Round(v, 9) " " Round(-v, 2) " " q(x => Round(x, 0), v) " " q(x => Round(x, -1), v)
	out(s)
}
for v in [1.005, 2.675, 1.115, 0.285, 1e10 + 0.005, 1234567.891, -0.004, -0.005, -0.006, 0.05, 99.995, 999999.995, 5, -7, "3.14159", "2", 123456789012]
	out("round " v ": " Round(v, 1) " " Round(v, 2) " " Round(v, 3) " " Round(v, 4) " " (Round(v, 2) + 0) " " Round(v * 1.1, 2) * 2)
for v in ["1.5", "-1.5", "0.1", "00012", "-0", "-0.0", "0.30000000000000004", "123456789012345678", "1234567890123456789", "9223372036854775807", "9223372036854775808", "1.", ".5", "+5", "1e5", "1.5e-3", "0x1F", "-0x1F", " 7", "7 ", "1 2", "1.2.3", "1234567890.12345", "0.000000000000001", "12345678.90123456", "-", "", "."]
	out("text " r(v) ": " q(x => x + 0, v) " " q(x => x * 1.0, v) " " q(x => x . "" = x, v) " " q(x => Integer(x), v) " " q(x => Float(x), v) " " q(x => Number(x), v) " " q(x => -x, v) " " q(x => x < 5, v) " " q(x => x = 5, v) " " q(x => 1.5 = x, v))
; Constant and static types
typed(i, d, s) {
	i += 0, d += 0.0
	return [Abs(i), Abs(d), Mod(i, 3), Mod(d, 3), Mod(i, 2.5), Min(i, d), Max(i, 3, 9), Min(d, 0.5), Max(1, 2.0), Min(2, 2.0), Max(2.0, 2), Floor(d), Ceil(d), Round(d), Round(d, 1), Round(i, -1), Floor(i), Sqrt(i * i), Sin(0), Integer(d), Float(i)
		, SubStr(s, i), SubStr(s, -3, 2), SubStr(s, 2, -2), SubStr(s, 100), SubStr(s, -100, 3), SubStr(s, 0), SubStr(s, 2, 0), SubStr(s, i, d), InStr(s, "L"), InStr(s, "L", 1), InStr(s, "l", , 5), InStr(s, "l", , -1), InStr(s, "l", , 1, 2), InStr(s, "l", "On"), InStr(s, "o", 0, 100)
		, Chr(65) Chr(0x20AC), Ord(Chr(0x1F600)), StrLen(Chr(0)), StrLen(s i), IsNumber(i), IsFloat(d), IsInteger("x"), IsObject(s), Trim("xxaxx", "x"), Trim(s, "Hd"), Trim("   "), RTrim("a "), LTrim(" a "), Trim("12", 1), Ord(""), Ord(Chr(0xD83D)), Trim("", "")]
}
p("typed", typed(4, 2.75, "Hello world")), t("mod 0", () => Mod(1, 0)), t("mod 0.0", () => Mod(1, 0.0)), t("sqrt", () => Sqrt(-1)), t("instr empty", () => InStr("a", "")), t("instr 0", () => InStr("a", "a", , 0)), t("chr", () => Chr(-1))
t("asin", () => ASin(2)), t("obj", () => StrLen(obj)), t("obj2", () => SubStr(obj, 1)), t("obj3", () => Trim([])), t("nan pos", () => SubStr("abc", "x")), t("nan len", () => SubStr("abc", 1, "x")), t("str pos", () => SubStr("abc", "2", "1")), t("float pos", () => SubStr("abcdef", 2.9, 1.9))
; Parts of strings are used while the string changes.
parts() {
	x := "Hello world", x := SubStr(x, 1, 5), p("s1", x), x := SubStr(x, 2), p("s2", x), x := Trim(x, "eo"), p("s3", x), x .= SubStr(x, 2), p("s4", x)
	x := "abc", p("s5", SubStr(x, 2) . (x := "XYZ") . SubStr(x, 1, 1)), x := "abcdef", y := SubStr(x, 2, 3), x := "", p("s6", y), p("s7", StrLen(y) SubStr(y, 1, 1) = "3b")
	x := " trim ", p("s8", Trim(x) = "trim" && Trim(x) == "trim" && !(Trim(x) == "TRIM")), m := Map("tr", 1), p("s9", m[SubStr("strong", 2, 2)]), p("s10", m.Has(SubStr("strong", 2, 3)))
	o := {t: "text here"}, p("s11", SubStr(o.t, 6) . (o.t := "") . o.t), o.t := "more", o.t := SubStr(o.t, 2), p("s12", o.t), a := ["item"], a[1] := SubStr(a[1], 2, 2), p("s13", a[1])
	x := "5 6", p("s14", SubStr(x, 1, 1) + SubStr(x, 3)), p("s15", Integer(SubStr(x, 1, 1)) * Float(SubStr("x2.5x", 2, 3))), t("s16", () => Integer(SubStr("ab", 1))), p("s17", IsNumber(SubStr("12x", 1, 2)))
	c := SubStr("[x]", 1, 1)
	switch SubStr("]x", 1, 1) {
	case c: p("s18", "no")
	case "]": p("s18", "yes")
	}
	p("s19", [SubStr("abc", 1, 2)]), p("s20", StrUpper(SubStr("abc", 2, 1)) StrReplace(SubStr("a-b-c", 1, 3), "-", "+")), p("s21", SubStr(SubStr("abcdef", 2), 2, 2)), p("s22", Trim(SubStr("ab  cd", 2, 3)))
	loop parse, "one two" {
		if SubStr(A_LoopField, 1) = "o"
			l := SubStr(A_LoopField, 1)
	}
	return Trim(l)
}
p("parts", parts())
global gs := "global string"
gl() {
	global gs
	gs := SubStr(gs, 8), p("g1", gs), p("g2", SubStr(gs, 1, 3) . chg() . SubStr(gs, 1, 1)), gs := Trim(gs) . "!", p("g3", gs)
	return SubStr(gs, 1, 2)
}
chg() {
	global gs := "changed"
	return "|"
}
p("g4", gl())
; Memory
mem(b) {
	res := []
	for type in ["char", "uchar", "short", "ushort", "int", "uint", "int64", "uint64", "ptr", "uptr", "float", "double", "Int", "UInt", "bad", ""]
		p("dyn " type, q((b, type) => (NumPut("int64", -2, b), NumGet(b, 0, type)), b, type))
	NumPut("char", -1, b), res.Push(NumGet(b, "char"), NumGet(b, "uchar")), NumPut("short", 70000, b, 2), res.Push(NumGet(b, 2, "short"), NumGet(b, 2, "ushort"))
	NumPut("int", 3000000000, b, 4), res.Push(NumGet(b, 4, "int"), NumGet(b, 4, "uint")), NumPut("int64", -5, b, 8), res.Push(NumGet(b, 8, "int64"), NumGet(b, 8, "uint64"))
	NumPut("float", 1.1, b, 8), res.Push(NumGet(b, 8, "float")), NumPut("double", 1.1, b, 8), res.Push(NumGet(b, 8, "double")), NumPut("double", 3, b, 8), res.Push(NumGet(b, 8, "double")), NumPut("int", 7.9, b, 8), res.Push(NumGet(b, 8, "int"))
	NumPut("int", "12", b, 8), res.Push(NumGet(b, 8, "int")), res.Push(NumPut("char", 1, "short", 2, b) - b.Ptr, NumPut("int", 2, b, 4) - b.Ptr, NumGet(b.Ptr, 4, "int"), NumGet(b.Ptr + 4, "int"))
	p("mem", res), t("end", () => NumGet(b, b.Size, "char")), t("end 2", () => NumGet(b, b.Size - 1, "short")), t("null", () => NumGet(0, "char")), t("put end", () => NumPut("int64", 1, b, 9)), t("put str", () => NumPut("int", "x", b)), t("bad obj", () => NumGet({}, 0, "int")), t("ptr obj", () => NumGet({Ptr: b.Ptr, Size: 1}, 0, "short"))
	t("ptr obj 2", () => NumGet({Ptr: b.Ptr, Size: 2}, 0, "short")), t("off str", () => NumGet(b, "4", "int")), t("off neg", () => NumGet(b.Ptr + 8, -4, "int"))
}
mem(Buffer(16, 0))
; Functions which the script changes
StrLen.DefineProp("Call", {call: (f, x) => "my StrLen"})
Integer.DefineProp("Call", {call: (f, x) => "my Integer"})
changed(x) => [StrLen(x), Integer(5.5), Float("1"), Ord("a")]
p("changed", changed("abc"))
#SingleInstance Off
