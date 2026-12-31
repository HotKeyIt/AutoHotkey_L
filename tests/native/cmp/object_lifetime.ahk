; Lifetime of objects: how many exist, and when they are deleted.
#Include _cmp.ahk
live := 0
class K {
	__New(n) {
		global live += 1
		this.n := n
	}
	__Delete() {
		global live -= 1
		out "  del " this.n
	}
	me() => this
	n2 => this.n
}
mk(n) => K(n)
f1() {
	a := K(1), b := K(2)
	a := b
	out "a"
	b := 0
	out "b"
	a := mk(3)
	out "c"
	K(4)
	out "d"
	K(5).me().me()
	x := (K(6), 7)
	out "e"
	if K(7)
		out "f"
	loop K(8).n - 6
		out "loop"
	for i, v in [K(9), K(10)]
		out "for " v.n
	else
		out "else"
	out "g"
	for v in [K(11), K(12)]
		if v.n = 11
			break
	out "h"
	switch K(13) {
	case K(14): out "no"
	default: out "def"
	}
	return K(15)
}
r1 := f1()
out "r1 " live
r1 := 0
f2(a, b := K(20)) {
	a := 1
	out "in f2"
	return b
}
f2(K(21)).n
out "f2 " live
f3(o) {
	try {
		x := K(30)
		throw K(31)
	} catch K as e {
		out "caught " e.n
		e := 0
		out "e"
	}
	try {
		y := K(32)
		z := y . o
	} catch
		out "c2"
	try
		throw K(33)
	catch Any
		out "c3"
	finally
		out "f3"
	return o
}
f3(K(34))
out "f3 " live
f4(n) {
	s := []
	loop n
		s.Push(K(40 + A_Index))
	s.RemoveAt(1)
	out "f4"
	s[1] := 0
	out "f4b"
	t := s, s := 5
	out "f4c"
	t := (t ? K(50) : 0)
	return t.n2
}
out f4(3)
f5(a, b) {
	static keep := K(60)
	c := () => a
	d := {k: K(61), c: c}
	d := (b && d.k) || a
	out "f5 " d.n
	return (b ? a : d)
}
f5(K(62), 1), f5(K(63), 0)
out "f5 " live
g := K(70)
setg(n) {
	global g := K(n)
}
f6() {
	; v2.1 only: return g.n . setg(71)?.x . g.n
}
try f6()
catch as e
	out err(e)
e := 0
f7(o) {
	setg(72)
	return o.n
}
out f7(g)
f8() {
	out f7(g ? g : 0) " " f7((g))
	x := g, setg(73), out(x.n)
	for g2 in [g]
		setg(74), out(g2.n)
	switch g {
	case setg2(75): out "s"
	default: out "nd"
	}
}
setg2(n) {
	setg(n)
	return g
}
f8()
f9(a) {
	a.x := K(80), a.x := K(81)
	a.x := 0
	m := Map(1, K(82)), m[1] := K(83), m.Delete(1)
	out "f9"
	n := K(84), n := unset
	out "f9b"
	L: 
	q := K(85)
	if (++a.i < 3)
		goto L
	out "f9c"
	while (w := K(86)) && A_Index < 2
		out "w"
	return
}
f9({i: 0})
out "f9 " live
f10(n) => n ? f10(n - 1).me() : K(90)
out f10(3).n
f11(p*) {
	p.Push(K(91))
	return p.Length
}
out f11(K(92))
f12() {
	o := {k: K(100)}
	x := o.k.n2 . (o := 1) . out("f12a")
	o := {k: K(101)}
	x := (o.k.me(), o := 1, out("f12b"))
	o := {k: K(102)}
	o.k.n := (o := 1, 5)
	out("f12c")
}
f12()
#SingleInstance Off
