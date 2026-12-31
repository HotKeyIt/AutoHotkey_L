; An OnError handler which returns 1 ends the thread: each case runs in its own timer thread.
#Include _cmp.ahk
OnError(_cmpOnError, 0)
OnError(first), OnError(second)
first(e, mode) {
	out("  first [" mode "] " err(e))
	return 0
}
second(e, mode) {
	out("  second")
	return 1
}
class D {
	__Delete() => out("  D deleted")
}
simple() {
	d_ := D()
	x := ("a") + 1
	out("  not reached")
}
nested() {
	loop 3 {
		i := A_Index
		inner(i)
	}
}
inner(i) {
	o := D()
	if i = 2
		return o.none
	out("  inner " i)
}
fin() {
	try {
		x := D()
		throw ValueError("v")
	} finally
		out("  finally")
}
filtered() {
	try
		throw ValueError("not caught by type")
	catch TypeError
		out("  wrong")
	finally
		out("  finally")
}
nonError() {
	throw "text"
}
nonError2() {
	try
		throw {a: 1}
}
inCatch() {
	try
		throw Error("one")
	catch
		throw Error("two")
}
static_() {
	static v := ("s") + 1
}
clean() {
	static n := 0
	n++
	x := IsSet(y) ? "dirty" : "clean"
	y := 1
	out("  " x " " n " " A_Index)
	loop 2
		if n = 1
			y.none()
}
exits() {
	sub() {
		out("  sub")
		Exit
	}
	d2 := D()
	sub()
	out("  not reached")
}
exitFin() {
	try
		Exit
	catch
		out("  caught exit?")
	finally
		out("  finally exit")
}
cases := [simple, nested, fin, filtered, nonError, nonError2, inCatch, static_, static_, clean, clean, exits, exitFin]
next() {
	global cases
	static i := 0
	if ++i > cases.Length {
		SetTimer(next, 0)
		out("all done"), ExitApp(5)
	}
	out(i " " cases[i].Name)
	cases[i]()
	out("  returned normally")
}
OnExit((reason, code) => out("exit " reason " " code))
SetTimer(next, 1)
#SingleInstance Off
