; Errors which OnError ignores: what the statement yields then.  Else of Loop Read, operands, loops.
#Include _cmp.ahk
ign := false
OnError((e, m) => ign ? (out("IGN " m " " err(e)), -1) : 0, -1)
f1() {
	loop 3 {
		if A_Index < 2
			continue
		loop read "nofile.txt"
			out "x"
		else {
			p "ai", A_Index
			break
		}
		out "after " A_Index
	}
	p "i", A_Index
}
f2(a) {
	switch 1 // a {
	case 0: out "zero"
	case "": out "empty"
	default: out "def"
	}
	switch {
	case 1 // a: out "c1"
	case 1: out "c2"
	}
	switch 5 {
	case 1 // a: out "c1"
	default: out "def3"
	}
}
f3(a) {
	while 1 // a
		out "body"
	else
		out "else"
	loop 1 // a
		out "body"
	else
		out "else"
	loop 2 {
		out "until " A_Index
	} until 1 // a
	loop parse 1 // a
		out "parse " A_LoopField
	else
		out "parseelse"
	if 1 // a
		out "if"
	else
		out "ifelse"
	x := 5
	x := 1 // a
	p "x", x
	x := 1, x += 1 // a, x := 7
	p "x", x
	y := 1 // a
	p("y", y?)
	z := (y := 3, 1 // a)
	p("y", y?)
	p("z", z?)
	try {
		w := 1 // a
		out "in try"
	}
	try
		out "t"
	finally {
		w := 1 // a
		out "fin"
	}
	return 1 // a
}
f4(a, b := 1 // a, c := "c") {
	p("b", b?)
	p("c", c?)
	throw 5
}
f5(a) {
	g := f4(a)
	p("g", g?)
	throw Error("own")
}
f6(a) {
	try {
		return 1 // a
	} finally {
		out "f6"
	}
}
f7() {
	loop 2 {
		x := A_Index
		try {
			if x = 1
				continue
			return "r"
		} finally
			out "fin " x
	}
}
f8(n) => n ? f8(n - 1) + 1 : 1 // 0
f1()
ign := true
f2(0)
r3 := f3(0)
p("r3", r3?)
r6 := f6(0)
p("r6", r6?)
p "f7", f7()
r8 := f8(3)
p("r8", r8?)
ign := false
f9(s) {
	last := ""
	loop parse s, "," {
		last := A_LoopField
		if A_Index = 2
			break
	}
	return last
}
p "f9", f9("a,b,c")
f10(s) {
	loop parse s, ","
		if A_Index = 2
			return A_LoopField
}
p "f10", f10("a,b,c")
f11(o) {
	loop parse o
		out A_LoopField
	return Type(o)
}
p("f11", f11("ab")), p("f11", f11([1])), p("f11", f11(12)), p("f11", f11(1.5))
f12(b) {
	c := (b .= b), ++c
	return [b, c]
}
p "f12", f12(12)
ign := true
f13(a) {
	switch a, 1 // a {
	case 0: out "zero2"
	default: out "def2"
	}
}
f14(a) {
	switch [], 1 {
	case 0: out "zero2"
	case a: out "a"
	default: out "def2"
	}
}
f14(0), f14([])
f15(a) {
	for x in 1 // a
		out "for"
	else
		out "forelse"
}
; Errors which end the thread
for f in [f13, f15, f4, f5] {
	SetTimer(f.Bind(0), -1)
	Sleep(20)
}
#SingleInstance Off
