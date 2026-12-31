#SingleInstance Off
; Functions defined between other statements: v2.0 keeps them in the list of lines, where the code around has to pass them.
#Include _cmp.ahk
switch 2 {
case 1: out("one")
case 2:
	Deep(n) => n ? Deep(n - 1) : "deep"
	out("two " Deep(5))
	Block1(a) {
		return a * 2
	}
case 3:
	Never() => out("three")
	Never()
default:
	Last() {
		out("last")
	}
}
out(Block1(4) " " Deep(0))
f(x) {
	out("f " x)
	switch x {
	case 0:
		inner(a) => a "i"
		return inner(x)
	case 1:
		block(a) {
			if a
				return a "b"
			out("no a")
		}
		x := block(x)
	case 2:
		only() => out("only " x)
	default:
		first() => "first"
		second() {
			return first() "second"
		}
		x := second()
		third() => "third"
	}
	loop 2 {
		inLoop(a) => a A_Index
		x .= inLoop("L")
		inLoop2(a) {
			return a
		}
	}
	try {
		inTry(a) => a.b
		inTry(x)
	} catch as e {
		inCatch(m) => "caught " Type(m)
		out(inCatch(e))
		inCatch2() {
		}
	} else {
		inElse() => 1
	} finally {
		inFinally() => out("finally")
		inFinally()
	}
	if x {
		inIf() {
			return "if"
		}
		out(inIf())
		inIf2() => 1
	} else {
		inElse2() => out("else")
		inElse2()
	}
	while A_Index < 3 {
		inWhile() => A_Index
		x .= inWhile()
	}
	for v in [1, 2] {
		inFor(k) => k x
		x .= inFor("v")
		inFor2() => 0
	}
	x .= "."
	goto skip
	between() {
		out("between")
	}
skip:
	after() => x
	return after()
}
for x in [0, 1, 2, 3, ""]
	out(f(x))
