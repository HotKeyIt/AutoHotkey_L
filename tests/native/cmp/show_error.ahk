; Errors reported by the script itself in OnError, with and without a returned value, several handlers and nested errors.
#Include _cmp.ahk
OnError(_cmpOnError, 0)
log_ := ""
h1(e, m) {
	global log_ .= "h1:" (e is Error ? e.Message : r(e)) ":" m " "
}
h2(e, m) {
	global log_ .= "h2 "
	try
		x := ("in handler") + 1
	catch
		log_ .= "caught "
	return m = "Return" ? -1 : 1
}
OnError(h1), OnError(h2)
f(x) {
	y := x + 1
	return IsSet(y) ? y : "y unset"
}
p("f 1", f(1)), p("f a", f("a")), p("log", log_), log_ := ""
loop 3
	f("L" A_Index)
p("log", log_), log_ := ""
rec(n) {
	if n = 0
		return ("deep") * 2
	return n + rec(n - 1)
}
; v2.1 only: t2(fn) => (fn() ?? "nothing")
p("rec", t2(() => rec(2))), p("log", log_), log_ := ""
warn() {
	try
		x := {}.missing
	catch as e
		return e.Message
	return "no error"
}
p("in try", warn()), p("log", log_)
OnError(h1, 0), log_ := ""
OnError(h3, -1)
h3(e, m) {
	global log_ .= "h3 "
	return 0
}
f("b"), p("log", log_)
stat() {
	static n := 0
	n += 1
	x := "abc", x := x * 1
	return [n, x]
}
p("stat", [stat(), stat()])
prop() {
	o := {a: 1}
	o.a := o.b, o.a.c := 5
	o.%"" "a"% := 1 / 0
	return o
}
p("prop", prop())
#SingleInstance Off
