; Variables which change their type in loops and branches, where a compiler may have picked one type.
#Include _cmp.ahk
#Requires AutoHotkey v2.0
grow(n) {
	x := 1
	loop n
		x := A_Index = 5 ? x / 2 : x * 3
	return x
}
loop 7
	p("grow " A_Index, grow(A_Index))
sum(a) {
	s := 0
	for v in a
		s += v
	return s
}
p("sum", [sum([1, 2]), sum([1, 2.5]), sum(["1", 2]), sum([0.5, 0.5]), sum([])]), t("sum bad", () => sum([1, "x"]))
mul(a) {
	s := 1
	loop a.Length
		s *= a[A_Index]
	return s
}
p("mul", [mul([2, 3]), mul([2, 0.5]), mul(["0x10", 2])])
br(b) {
	if b = 1
		v := 1
	else if b = 2
		v := 1.0
	else if b = 3
		v := "1"
	else
		v := [1]
	return [Type(v), v is Array ? v[1] : v + 1, v]
}
loop 4
	p("br", br(A_Index))
fl(n) {
	f := 0.0, i := 0
	while i < n
		f += i, i += 1
	i := f
	return [i, f, f = i, i == f]
}
p("fl", fl(4))
; An integer variable stays a float after one float was added.
st(n) {
	a := 0
	loop n {
		if A_Index = 3
			a += 0.5
		a += 1
		if A_Index = 5
			a := Round(a)
	}
	return a
}
loop 6
	p("st " A_Index, st(A_Index))
; "" as the start value.
maxOf(a) {
	m := ""
	for v in a
		if m = "" || v > m
			m := v
	return m
}
p("maxOf", [maxOf([3, 9, 4]), maxOf([]), maxOf([1.5, 1]), maxOf(["5", 7])])
flip(n) {
	x := 0, s := ""
	loop n {
		x := x = 0 ? "a" : x = "a" ? 2.5 : 0
		s .= Type(x) " "
	}
	return s x
}
p("flip", flip(5))
carry(n) {
	prev := unset, s := ""
	loop n {
		s .= (prev ?? "none") ","
		prev := A_Index & 1 ? A_Index : "e" A_Index
	}
	return s
}
p("carry", carry(5))
nested(n) {
	t_ := 0
	loop n {
		i := A_Index
		loop n {
			j := A_Index
			if i = j
				continue
			t_ += i > j ? i : -0.5 * j
		}
	}
	return t_
}
p("nested", nested(4))
; Integer and float division results and comparisons used as numbers.
div(a, b) {
	q := a / b, i := a // b
	m := a - i * b
	return [q, i, m, q = i, (q > i) + 1]
}
p("div", div(7, 2)), p("div", div(8, 2)), p("div", div("9", 4))
cmp(a) {
	n := 0
	n += a = 1, n += a = "1", n -= a > 0, n .= a < 5
	return n
}
p("cmp", [cmp(1), cmp("1"), cmp(1.0), cmp(7)])
strnum(s) {
	n := s + 0
	s .= n
	n .= s
	return [s, n, n + 0]
}
for v in ["12", " 3", "1.5", "0x1F"]
	t("strnum", () => strnum(v))
par(x, y := 0) {
	loop 3
		x := x + y, y := x . ""
	return [x, y, Type(x), Type(y)]
}
p("par", par(1, 1)), p("par", par(1.5)), p("par", par("2", "3"))
ret(n) {
	if n < 0
		return -1
	if n = 0
		return ""
	if n > 100
		return n / 3
	return n ""
}
for n in [-5, 0, 50, 300]
	p("ret", ret(n)), t("ret+", () => ret(n) + 1)
swapTypes(n) {
	a := 1, b := "x", c := 2.5
	loop n
		tmp := a, a := b, b := c, c := tmp
	return [a, b, c]
}
loop 4
	p("swap", swapTypes(A_Index))
obj(x) {
	loop 3
		x := x is Array ? x.Length : [x]
	return x
}
p("obj", obj(5)), p("obj", obj([1, 2]))
avg(a*) {
	s := 0
	for v in a
		s += v
	return a.Length ? s / a.Length : "n/a"
}
p("avg", [avg(), avg(1, 2), avg(1.5, "2")])
#SingleInstance Off
