; Loop n, While, Until and loop Else: when the count is evaluated, A_Index, nesting, breaks.
#Include _cmp.ahk
note(s, v) => (out("  " s), v)
cnt(n) {
	c := 0
	loop n
		c++
	return c
}
for n in [3, 0, -2, 2.9, "4", "0x5", "2.7"]
	p("cnt " r(n), cnt(n))
t("cnt x", () => cnt("x")), t("cnt empty", () => cnt("")), t("cnt obj", () => cnt({}))
chg(n) {
	c := 0
	loop n
		n := 1, c++
	return [c, n]
}
p("chg", chg(4))
once() {
	s := ""
	loop note("count", 3)
		s .= A_Index
	return s
}
p("once", once())
nest(n) {
	s := ""
	loop n {
		s .= A_Index "["
		loop A_Index
			s .= A_Index
		s .= "]" A_Index
	}
	return s "/" A_Index
}
p("nest", nest(3)), p("A_Index outside", A_Index)
set(n) {
	s := ""
	loop n {
		s .= A_Index " "
		if A_Index = 2
			A_Index := 5
	}
	return s
}
p("set", set(7))
setw() {
	s := ""
	while A_Index < 10 {
		s .= A_Index " "
		A_Index += 2
	}
	return s
}
p("setw", setw())
sett(v) {
	s := ""
	loop 4 {
		if A_Index = 1
			A_Index := v
		s .= A_Index " "
	}
	return s
}
p("sett", [sett("2"), sett("0x2"), sett(2.9), sett(-1 + 3)])
; A_Index of the caller is kept, and a called function sees its own.
callee() {
	i := A_Index
	loop 2
		i .= A_Index
	return i
}
caller() {
	s := ""
	loop 3
		s .= callee() ":" A_Index " "
	return s
}
p("caller", caller())
whl(n) {
	s := ""
	while note("cond " A_Index, n > 0)
		s .= n--
	return s
}
p("whl", whl(2)), p("whl 0", whl(0))
unt(n) {
	i := 0
	loop
		i++
	until note("until " A_Index, i >= n)
	return i
}
p("unt", unt(2)), p("unt 0", unt(0))
untl(n, lim) {
	c := 0
	loop n
		c += 2
	until c >= lim
	return c
}
p("untl", [untl(10, 5), untl(2, 50), untl(0, 0)])
untilCont() {
	s := ""
	loop {
		if A_Index = 2
			continue
		s .= A_Index
	} until A_Index = 4
	return s
}
p("untilCont", untilCont())
els(n) {
	loop n
		x := A_Index
	else
		x := "else"
	return x
}
p("els", [els(2), els(0), els(-1)])
elsw(n, brk) {
	s := ""
	while n > 0 {
		if n = brk
			break
		s .= n--
	} else
		s .= "E" A_Index
	return s
}
p("elsw", [elsw(3, 0), elsw(3, 2), elsw(0, 0), elsw(1, 1)])
elsf(a) {
	s := ""
	for v in a
		s .= v
	else {
		s .= "none"
	}
	return s
}
p("elsf", [elsf([1, 2]), elsf([])])
elsp(x) {
	loop parse x, ","
		return "item " A_LoopField
	else
		return "empty"
}
p("elsp", [elsp("a,b"), elsp("")])
inf() {
	loop
		if A_Index > 5
			return A_Index
}
p("inf", inf())
big() {
	s := 0
	loop 100000
		s += A_Index & 3
	return s
}
p("big", big())
one(n) {
	loop n
		loop n
			if A_Index = 2
				break
			else
				n .= "."
	return n
}
p("one", one("2"))
cond(n) {
	i := 0
	while (i += 1) < n && Mod(i, 4)
		continue
	return i
}
p("cond", [cond(10), cond(3)])
wstr(s) {
	c := 0
	while s
		s := SubStr(s, 2), c++
	return c
}
p("wstr", [wstr("abc"), wstr("0ab"), wstr("ab0")])
idx() {
	a := []
	loop 3
		a.Push(A_Index), a.Push(A_Index * 2)
	return a
}
p("idx", idx())
#SingleInstance Off
