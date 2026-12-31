; Exit in nested calls inside expressions, loops and try; ExitApp from a function with an exit code.
#Include _cmp.ahk
class D {
	__New(n) => this.n := n
	__Delete() => out("  delete " this.n)
}
OnExit(onEx)
onEx(reason, code) {
	out("OnExit " reason " " code)
}
deep(n) {
	d_ := D("deep" n)
	if n = 0
		Exit
	loop 2
		x := 1 + deep(n - 1)
	out("not reached")
}
expr() {
	x := "before"
	x := [1, deep(1), out("not reached")]
}
flow() {
	try {
		for x in [1, 2]
			while true
				if deep(0) = 1
					return
	} catch Any
		out("not caught")
	finally
		out("  finally")
}
finExit() {
	try
		return "value"
	finally
		Exit
}
ret() {
	return
}
steps := [ret, expr, flow, finExit, last]
last() {
	d_ := D("last")
	quit(3)
	out("not reached")
}
quit(code) {
	o := D("quit")
	try
		ExitApp code
	catch
		out("not caught")
	finally
		out("  finally")
}
tick() {
	static i := 0
	global steps
	i++
	out("step " i)
	SetTimer(tick, -1)
	steps[i]()
	out("  returned")
}
SetTimer(tick, -1)
sub() {
	Exit
}
out("exit the auto-execute thread")
sub()
out("not reached")
#SingleInstance Off
