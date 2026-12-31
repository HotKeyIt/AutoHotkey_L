; Loop Parse with delimiters, omitted characters and CSV; A_LoopField afterwards and in called functions.
#Include _cmp.ahk
ps(s, d := "", o := "") {
	res := []
	loop parse s, d, o
		res.Push(A_LoopField)
	return res
}
for a in [["abc"], ["a,b,,c", ","], ["a b`tc", " `t"], [" a , b ", ",", " "], ["", ","], [",", ","], ["x", ","], ["1,2", ",", "12"], [12345], [1.5, "."], ["a`r`nb`n", "`n", "`r"], ["xaXbx", "x"], ["(a) [b]", " ", "()[]"], ["abc", ""], ["aXYb", "XY"]]
	p("ps " r(a), ps(a*))
csv(s, o := "") {
	res := []
	loop parse s, "CSV", o
		res.Push(A_LoopField)
	return res
}
for s in ['a,b', '"a,b",c', '"say ""hi""",x', '"",', '', 'a"b,c', '"unclosed,1', ' "q" ,z', '"a"b,c', '1,2.5,""""']
	p("csv " r(s), csv(s))
p("csv omit", csv("(a),(b)", "()")), p("csv lower", (s => csv2(s))("a,b"))
csv2(s) {
	loop parse s, "csv"
		n := A_Index
	return n
}
chg(s) {
	res := ""
	loop parse s, "," {
		s := "changed"
		res .= A_LoopField A_Index
	}
	return res s
}
p("chg", chg("a,b,c"))
nest(s) {
	res := ""
	loop parse s, "|" {
		loop parse A_LoopField, ","
			res .= "<" A_LoopField ">"
		res .= "=" A_LoopField ";" sub(A_LoopField)
	}
	return res "[" A_LoopField "]"
}
sub(x) {
	a := A_LoopField
	loop parse "zz"
		a .= A_LoopField
	return a
}
p("nest", nest("1,2|3")), p("outside", A_LoopField)
typ(s) {
	n := 0
	loop parse s, "," {
		n += A_LoopField
		k := Type(A_LoopField)
	}
	return [n, k]
}
p("typ", typ("1,2.5,0x10")), t("typ bad", () => typ("1,b"))
fields(s) {
	f := A_LoopField
	loop parse s
		f := A_LoopField, c := (c ?? 0) + Ord(f) * A_Index
	return [f, c]
}
p("fields", fields("hello"))
brk(s, at) {
	loop parse s, "," {
		if A_LoopField = at
			break
		last := A_LoopField
	}
	else
		return "empty"
	return last ?? "first"
}
p("brk", [brk("a,b,c", "c"), brk("a,b", "a"), brk("", "x"), brk("a,b", "zz")])
unt(s) {
	res := ""
	loop parse s
		res .= A_LoopField
	until A_LoopField = "l"
	return res
}
p("unt", unt("hello"))
kv(s) {
	m := Map()
	loop parse s, ";" {
		if !p_ := InStr(A_LoopField, "=")
			continue
		m[SubStr(A_LoopField, 1, p_ - 1)] := SubStr(A_LoopField, p_ + 1)
	}
	return m
}
p("kv", kv("a=1;b=x=y;junk;c="))
rev(s) {
	res := ""
	loop parse s
		res := A_LoopField res
	return res
}
p("rev", rev("Grüße €")), t("obj", () => ps([]))
big() {
	s := ""
	loop 3000
		s .= A_Index ","
	n := 0, len := 0
	loop parse s, ","
		n++, len += StrLen(A_LoopField)
	return [n, len]
}
p("big", big())
#SingleInstance Off
