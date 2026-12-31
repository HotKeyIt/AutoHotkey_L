; Timers interrupting busy loops and calls, Critical, Sleep, timers which change globals and call the same function.
#Include _cmp.ahk
flag := 0, ticks := 0
setFlag() {
	global flag := 1
}
; A loop which only ends when a timer has changed a global.
busy() {
	global flag
	flag := 0, n := 0
	SetTimer(setFlag, -20)
	while !flag
		n++
	return n > 100
}
p("busy", busy())
busy2() {
	global flag
	flag := 0, x := 0
	SetTimer(setFlag, -20)
	loop {
		x += work(3)
		if flag
			break
	}
	return x > 0
}
work(n) {
	s := 0
	loop n
		s += A_Index
	return s
}
p("busy2", busy2())
stat() {
	static done := 0
	SetTimer(() => done := "yes", -20)
	loop
		if done
			return done
}
p("stat", stat())
clos() {
	v := 1
	SetTimer(() => v := "changed", -20)
	while v = 1
		continue
	return v
}
p("clos", clos())
prop(o) {
	SetTimer(() => o.stop := true, -20)
	while !o.stop
		o.n += 1
	return o.n > 10
}
p("prop", prop({stop: false, n: 0}))
; The interrupted function is called by the timer: its locals must survive.
re(n, k) {
	global inTimer
	a := n, b := n . "s", c := [n], start := A_TickCount
	if k {
		inTimer := 0
		SetTimer(() => (inTimer := re(100, 0)), -20)
		while !inTimer
			i := A_Index
		return [a, b, c, inTimer, i > 10]
	}
	return a b c[1]
}
inTimer := 0
p("re", re(5, 1))
; Critical: the timer must wait until the thread is interruptible again.
crit() {
	global ticks := 0
	Critical
	SetTimer(tick, 10)
	start := A_TickCount
	while A_TickCount - start < 80
		n := A_Index
	before := ticks
	Critical "Off"
	Sleep 30
	SetTimer(tick, 0)
	return [before, ticks > 0]
}
tick() {
	global ticks += 1
}
p("crit", crit())
; Sleep in a loop, A_Index and A_LoopField are kept while other threads run loops.
slp() {
	s := ""
	SetTimer(loopy, 5)
	loop 3 {
		Sleep 12
		s .= A_Index
	}
	loop parse "xyz" {
		Sleep 12
		s .= A_LoopField
	}
	SetTimer(loopy, 0)
	return s
}
loopy() {
	loop 7
		loop parse "abc"
			q_ := A_LoopField A_Index
}
p("slp", slp())
; Settings of the thread are restored.
sets() {
	SetTimer(() => (A_KeyDelay := 99, SetWinDelay(77)), -1)
	k := A_KeyDelay, w := A_WinDelay
	Sleep 30
	return k = A_KeyDelay && w = A_WinDelay
}
p("sets", sets())
; A timer which throws does not disturb the interrupted loop.
OnError(_cmpOnError, 0), OnError((e, mode) => (out("  timer error " e.Message), 1))
errT() {
	global flag := 0
	SetTimer(() => (flag := 1, throwIt(Error("in timer"))), -10)
	while !flag
		x := A_Index
	return "still running " (x > 1)
}
p("errT", errT())
order() {
	s := ""
	add(c) => s .= c
	SetTimer(add.Bind("1"), -1), SetTimer(add.Bind("2"), -40), SetTimer(add.Bind("3"), -80)
	while StrLen(s) < 3
		Sleep -1
	return s
}
p("order", order())
; Deep recursion is interrupted as well.
fib(n) => n < 2 ? n : fib(n - 1) + fib(n - 2)
rec() {
	global flag := 0
	SetTimer(setFlag, -10)
	while !flag
		x := fib(10)
	return x
}
p("rec", rec())
SetTimer(last, -1)
last() {
	out("last"), ExitApp()
}
#SingleInstance Off
