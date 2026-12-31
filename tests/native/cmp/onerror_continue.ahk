; An OnError handler which returns -1 continues after the error: what the failed expression yields and what runs next.
#Include _cmp.ahk
OnError(_cmpOnError, 0)
OnError(handler)
handler(e, mode) {
	out("  [" mode "] " err(e))
	return -1
}
note(s, v?) => (out("  " s), v ?? s)
bad() => ("x") + 1
asg() {
	x := "old"
	x := note("a", "q") + note("b", 1)
	out("  next")
	x2 := bad()
	return [x, x2 ?? "x2 unset"]
}
p("asg", asg())
ops(k) {
	x := 5
	switch k {
	case 1: x += "a"
	case 2: x := x // 0
	case 3: x .= {}
	case 4: x <<= 99
	case 5: x := never
	case 6: x := {}.none
	case 7: x := [][1]
	case 8: x := Map()["k"]
	case 9: x := {}.m()
	case 10: x := (5)()
	case 11: x := -("s")
	case 12: x := 1, y := ("b") * 1, x := 2
	case 13: x := [1, ("b") * 1, note("after")]
	case 14: x := note("t", 1) ? bad() : 0
	case 15: x := (y := bad(), 7)
	case 16: Mod(1, 0) ; Native code leaves x unchanged, as if the expression had failed, instead of assigning "".
	case 17: StrLen([])
	case 18: x := %"no" "ne"%
	case 19: x := Integer("abc") . "z"
	case 20: x := 1 + bad2()
	}
	out("  done " k)
	return [x, y ?? "-"]
}
if 0
	never := 1
bad2() {
	r_ := ("in bad2") + 1
	out("  bad2 goes on")
	return 10
}
loop 20
	p("ops " A_Index, ops(A_Index))
flow() {
	if ("a") + 1
		out("  if true")
	else
		out("  if false")
	if !(("a") + 1)
		out("  not true")
	while ("a") + 1
		out("  while")
	loop ("a") + 1
		out("  loop")
	loop 3
		out("  body " A_Index)
	until ("u") + 1
	switch ("s") + 1 {
	case 1: out("  case 1")
	case "": out("  case empty")
	default: out("  default")
	}
	switch 1 {
	case ("c") + 1: out("  bad case")
	case 1: out("  good case")
	default: out("  default")
	}
	out("  end of flow")
}
t2("flow", flow)
ret(k) {
	if k = 1
		return ("r") + 1
	if k = 2
		return bad()
	return [1, bad()]
}
t2("ret 1", () => ret(1)), t2("ret 2", () => ret(2)), t2("ret 3", () => ret(3))
throws() {
	x := 1
	throw Error("thrown")
	out("  after throw")
	x := 2
	return x
}
t2(label, fn) => p(label, fn())
args(a, b := "db", c?) => r(a) "," r(b) "," r(c?)
call() {
	x := args(1, bad(), 3)
	out("  after call " (x ?? "unset"))
	args(bad())
	out("  after call 2")
	return note("n", bad())
}
t2("call", call)
top := 1
top := bad()
p("top", top)
top := 5 + ("z"), out("not printed?")
p("top", top)
fin() {
	try
		x := bad()
	finally
		out("  finally")
	return x ?? "unset"
}
t2("fin", fin)
cont(k) {
	s := ""
	loop 3 {
		if A_Index = 2
			s .= k ? {}.none : bad()
		s .= A_Index
	}
	return s
}
t2("cont 0", () => cont(0)), t2("cont 1", () => cont(1))
gl := 5
globs() {
	global gl
	gl := bad(), gl .= {}, gl++
	return gl
}
t2("globs", globs)
; "For" needs a value, so the second error ends the thread.
SetTimer(forErr, -1)
forErr() {
	SetTimer(caller, -1)
	for x in ("a") + 1
		out("  for")
	out("not reached")
}
; An error raised by throw can't be continued: the thread ends here.
caller() {
	SetTimer(() => (out("next thread"), ExitApp(6)), -1)
	t2("caller", () => "got " throws())
	out("not reached")
}
#SingleInstance Off
