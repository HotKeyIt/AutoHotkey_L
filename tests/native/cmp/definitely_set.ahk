; Variables which are set or unset depending on the path taken: the generator omits checks if it is sure.
#Include _cmp.ahk
f1() {
	x := 1
	try y := 1
	finally x := unset
	return [x?, y]
}
f2() {
	x := 1
	try y := 1
	finally x := unset
	return x + 1
}
f3(a) {
	x := 5, y := 1
	loop 3 {
		y += x
		if A_Index = a
			x := unset
	}
	return y
}
f4(a) {
	x := 5
	switch {
	case (a = 1 && (x := unset, 1)): r1 := "one"
	case (z := 3) = a: r1 := "three" z
	case a = 4: r1 := "four" z
	default: r1 := "d" z
	}
	return [r1, x?, z?]
}
f5(a) {
	x := 5
	; v2.1 only: cnt((a ? (x := unset) : 0) ?? 1)
	return x
}
f6(a) {
	x := 5, n := 0
	L1:
	n++
	if n > 1
		return x
	x := a ? 7 : unset
	goto L1
}
f7(a) {
	b := a && (c := 5)
	return [b, c?]
}
f8(a) {
	if a || (c := 5)
		return c
}
f9(a) {
	while a-- > 0 && (c := a)
		x := c
	else
		return "no"
	return [x?, c?]
}
f10(a) {
	x := 1
	try {
		x := unset
		y := 1 // a
		x := 2
	} catch
		return x
	return x
}
f11(a) {
	x := 3.5
	for i in [1, 2]
		(i = a) && x := unset
	return x * 2
}
for f in [f1, f2]
	t(f.name, f)
for f in [f3, f4, f5, f6, f7, f8, f9, f10, f11]
	loop 5
		t(f.name " " (A_Index - 1), f.Bind(A_Index - 1))
cnt(a*) => a.Length
#SingleInstance Off
