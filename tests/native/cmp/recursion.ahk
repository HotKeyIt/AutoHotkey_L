; Recursion: every call has its own variables; with numbers, strings, objects and mutual recursion.
#Include _cmp.ahk
fib(n) => n < 2 ? n : fib(n - 1) + fib(n - 2)
p("fib", fib(20)), p("fib f", fib(10.0)), p("fib s", fib("10"))
fact(n) {
	if n <= 1
		return 1
	return n * fact(n - 1)
}
p("fact", fact(20)), p("fact over", fact(25)), p("fact f", fact(5.5))
ack(m, n) {
	if m = 0
		return n + 1
	if n = 0
		return ack(m - 1, 1)
	return ack(m - 1, ack(m, n - 1))
}
p("ack", ack(2, 5))
perms(s, prefix := "") {
	if s = ""
		return prefix " "
	res := ""
	loop StrLen(s)
		res .= perms(SubStr(s, 1, A_Index - 1) SubStr(s, A_Index + 1), prefix SubStr(s, A_Index, 1))
	return res
}
p("perms", perms("abcd"))
locals(n) {
	a := n, b := n / 2, c := "c" n, d := [n]
	if n > 0
		sub := locals(n - 1)
	return a "|" b "|" c "|" d[1] "|" d.Length " " (sub ?? "end")
}
p("locals", locals(4))
; Variables which are only assigned in some calls are unset in the others.
some(n) {
	if n = 2
		only := "set"
	inner := n > 0 ? some(n - 1) : ""
	return inner (IsSet(only) ? only : "-")
}
p("some", some(4))
isEven(n) => n = 0 ? 1 : isOdd(n - 1)
isOdd(n) => n = 0 ? 0 : isEven(n - 1)
p("mutual", isEven(50) isOdd(50))
hanoi(n, a, b, c, &moves) {
	if n {
		hanoi(n - 1, a, c, b, &moves)
		moves .= a c " "
		hanoi(n - 1, b, a, c, &moves)
	}
}
mv := "", hanoi(3, "A", "B", "C", &mv), p("hanoi", mv)
tree(d) => d = 0 ? "leaf" : {l: tree(d - 1), r: d}
depth(t_) => t_ is Object ? 1 + depth(t_.l) : 0
p("tree", tree(2)), p("depth", depth(tree(12)))
flat(a, res := []) {
	for v in a
		if v is Array
			flat(v, res)
		else
			res.Push(v)
	return res
}
p("flat", flat([1, [2, [3, "4"], []], [[5.5]]]))
; A recursive call inside an expression which also uses the locals before and after.
mix(n) {
	x := n
	return n = 0 ? "" : x . mix(n - 1) . x . (x := x * 2)
}
p("mix", mix(4))
late(n) => n = 0 ? 0 : n + late(n - 1) + n
p("late", late(10))
loopRec(n) {
	s := ""
	loop n
		s .= A_Index (n > 1 ? "(" loopRec(n - 1) ")" : "")
	return s
}
p("loopRec", loopRec(3))
forRec(o) {
	s := ""
	for k, v in o.OwnProps()
		s .= k "=" (IsObject(v) ? "{" forRec(v) "}" : v) k ";"
	return s
}
p("forRec", forRec({a: 1, b: {c: 2, d: {e: "x"}}, f: 3}))
collatz(n, steps := 0) => n = 1 ? steps : collatz(Mod(n, 2) ? 3 * n + 1 : n // 2, steps + 1)
p("collatz", collatz(27))
deep(n) => n ? 1 + deep(n - 1) : 0
p("deep", deep(300))
qs(a) {
	if a.Length < 2
		return a
	piv := a.RemoveAt(1), l := [], g := []
	for v in a
		(v < piv ? l : g).Push(v)
	l := qs(l), l.Push(piv), l.Push(qs(g)*)
	return l
}
p("qs", qs([5, 3, 9.5, "1", 7, 3, -2]))
ret(n) {
	try {
		if n = 0
			throw ValueError("bottom")
		return ret(n - 1)
	} finally
		out("  finally " n)
}
t("ret", () => ret(3))
#SingleInstance Off
