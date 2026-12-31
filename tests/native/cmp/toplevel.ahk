; Code outside functions: globals of changing type, loops, blocks, functions between the lines, hoisting, class bodies.
#Include _cmp.ahk
p("hoisted", later(2)), p("unset yet", IsSet(g1))
g1 := 1
later(x) => x * 2
g1 += 1.5, g1 .= "x"
p("g1", g1)
i := 0, s := ""
while i < 5 {
	i++
	if i = 3
		continue
	s .= i
	bump()
}
bump() {
	global i
	if i = 4
		i := 10.5
}
p("loop", [i, s])
rd() => [g1, i, s]
p("rd", rd())
wr() {
	global
	g1 := "from wr", newg := 5
	local loc := 1
	i += loc
}
wr(), p("wr", [g1, newg, i])
loop 3 {
	n := A_Index
	loop 2 {
		if n = 2
			break
		s .= n A_Index
	}
	s .= "."
}
p("s", s)
for k, v in Map("a", 1, "b", 2.5)
	s .= k v
p("s", s), p("k", IsSet(k))
sum := 0
loop 1000
	sum += A_Index * 2
p("sum", sum), p("changed", chg(&sum)), p("sum", sum)
chg(&x) => (x := x / 4, x > 100)
try {
	bad := ("x") + 1
} catch as e
	p("err", e)
else
	p("no", 1)
p("e", Type(e)), p("bad", IsSet(bad))
if s
	z := 1
else
	z := "1"
p("z", z)
x := y := 5, x++, y--
p("xy", [x, y, x > y ? "gt" : "le"])
swap(&a, &b) {
	c := a, a := b, b := c
}
swap(&x, &y), p("swap", [x, y])
o := {n: 1}, o.n += 1, o.m := o.n
a := [], a.Push(o, o.n), a[2] .= "t"
p("oa", [o, a])
b0 := 0
{
	inner := "block"
	p("block", inner)
}
f := (q) => q + base_
base_ := 10
p("f", f(1)), base_ := 0.5, p("f", f(1))
goto lbl
p("skipped", 1)
lbl:
m := 7
switch m {
	case 7: m := "seven"
}
p("m", m)
int := 9223372036854775807, int++
p("int", int)
A_Clip := "not builtin", p("A_Clip", A_Clip)
class KK {
	static total := KK.Calc(4)
	static Calc(n) {
		loop n
			t_ := (t_ ?? 0) + A_Index
		return t_
	}
}
p("KK", KK.total)
cnt := 0
timer() {
	global cnt
	cnt++
}
timer2 := () => cnt . "?"
p("timer2", timer2())
timer(), timer(), p("cnt", cnt)
ref := &cnt, %ref% += 5, p("cnt", cnt)
name := "cnt", %name% *= 2, p("dyn", [%name%, cnt])
unset_ := 1, unset_ := unset, p("unset", IsSet(unset_))
return
p("after return", 1)
#SingleInstance Off
