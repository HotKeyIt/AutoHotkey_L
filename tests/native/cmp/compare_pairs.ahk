; Comparison of every pair of types with every comparison operator, also in conditions.
#Include _cmp.ahk
#Requires AutoHotkey v2.0
o1 := {}, o2 := {}
vals := [0, 1, 7, -1, 0.0, 1.0, 1.5, 7.0, "0", "1", "7", " 7", "7.0", "0x7", "07", "", "a", "A", "ab", "1.5", "1.50", " ", o1, o2, 9007199254740993, 9007199254740992.0, "9007199254740993", unset]
eq(a, b) => a = b
eqq(a, b) => a == b
ne(a, b) => a != b
nee(a, b) => a !== b
lt(a, b) => a < b
gt(a, b) => a > b
le(a, b) => a <= b
ge(a, b) => a >= b
for name, f in Map("=", eq, "==", eqq, "!=", ne, "!==", nee, "<", lt, ">", gt, "<=", le, ">=", ge) {
	for i, a in vals {
		s := ""
		for b in vals
			s .= (x := q(f, a?, b?)) " "
		out(name " #" i " " r(a?) ": " s)
	}
}
; As a condition instead of a value.
cond(a, b) {
	s := ""
	if a = b
		s .= "= "
	if a == b
		s .= "== "
	if a != b
		s .= "!= "
	if !(a = b)
		s .= "!(=) "
	if not a == b
		s .= "not== "
	s .= a = b ? "T" : "F"
	return s
}
for i, a in vals {
	if !IsSet(a)
		continue
	s := ""
	for b in vals
		if IsSet(b)
			s .= cond(a, b) "|"
	out("cond " i ": " s)
}
condLt(a, b) {
	if a < b
		return "lt"
	else if a > b
		return "gt"
	return a <= b ? "eq" : "nan?"
}
for a in [1, 2.5, "3", "0x4"]
	for b in [1, 2.5, "3", "0x4"]
		p(a "?" b, condLt(a, b))
t("cond str", () => condLt("a", 1)), t("cond str2", () => condLt(1, "")), t("cond obj", () => condLt({}, {}))
; Only strings and only integers.
str(a, b) => (a = b) (a == b) (a != b) (a !== b)
p("s1", str("abc", "ABC")), p("s2", str("abc", "abc")), p("s3", str("", "")), p("s4", str("10", "10.0")), p("s5", str("é", "É"))
int(a, b) => (a = b) (a == b) (a != b) (a !== b) (a < b) (a > b) (a <= b) (a >= b)
p("i1", int(1, 2)), p("i2", int(2, 2)), p("i3", int(-1, 1)), p("i4", int(-9223372036854775807, 9223372036854775807))
flt(a, b) => (a = b) (a < b) (a > b) (a <= b) (a >= b) (a != b)
p("f1", flt(0.1 + 0.2, 0.3)), p("f2", flt(0.0, -0.0)), p("f3", flt(1e308 * 10, 1e308 * 10))
nan(x) => x - x
p("nan", flt(nan(1e308 * 10), nan(1e308 * 10)))
; String comparison with embedded nulls: == compares the whole string, = up to the null.
z1 := "ab" Chr(0) "c", z2 := "ab" Chr(0) "d"
p("null", str(z1, z2)), p("null len", str(z1, "ab"))
; Results are integers which can be added.
count(a) {
	n := 0
	for x in a
		n += x > 2, n += (x = "3") * 10
	return n
}
p("count", count([1, 2, 3, "3", 4.0]))
is_(a) => (a is Integer) (a is Float) (a is Number) (a is String) (a is Object) (a is Any) (a is Array)
for a in [1, 1.5, "1", {}, []]
	p("is " r(a), is_(a))
t("is bad", () => 1 is 1), t("is str", () => 1 is "Integer")
#SingleInstance Off
