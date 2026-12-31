; Order of evaluation, and variables which are read late: the operand is the variable, not its value at that time.
#Include _cmp.ahk
#Requires AutoHotkey v2.0
f(n, v?) => (out("  f" n), v ?? n)
bin() => f(1) + f(2) * f(3) - f(4)
p("bin", bin())
par() => (f(1) + f(2)) * (f(3) - f(4)) . f(5)
p("par", par())
l1(x) => x + (x := 5)
l2(x) => (x := 5) + x
l3(x) => x . (x := "b")
l4(x) => x . (x := "b") . x
l5(x) => x * 2 + (x := 10) + x
l6(x) => (x + 0) + (x := 5)
l7(x) => x - (x += 1)
l8(x) => [x, x := 2, x, x += 1]
l9(x) => x = (x := 7)
la(x) => x < ++x
lb(x) => x ? (x := 0) || x : 3
lc(x) => (y := x) + (x := 100) + y
ld(x) => (x := 3) . (x := 4) . (x := 5)
for i, g in [l1, l2, l3, l4, l5, l6, l7, l8, l9, la, lb, lc, ld] {
	t("late" i, () => g(1)), t("late" i "f", () => g(1.5)), t("late" i "s", () => g("7"))
}
; Direct calls with integers only.
i1(x) => x + (x := 5)
i2(x) => x . (x := 6)
i3(x) => x + x++ + x
i4(x) => x++ + x
i5(x) => (x) + (x := 8) + (x := 9)
p("i", [i1(1), i2(1), i3(1), i4(1), i5(1)])
; Parameters: variables are passed as variables and read when the function starts.
g3(a, b, c?) => r(a) "," r(b) "," r(c?)
call1(x) => g3(x, x := 2)
call2(x) => g3(x++, x, x := "z")
call3(x) => g3(++x, ++x, ++x)
call4(x) => g3(x, x .= "b", x)
p("call", [call1(1), call2(1), call3(1), call4("a")])
; Built-in functions and methods.
call5(x) => Max(x, x := 9, x := 3)
call6(x) => SubStr(x, x := 2)
call7(x, a) => (a.Push(x, x := 2, x), a)
call8(x) => Format("{} {} {}", x, x := 7, x)
p("call5", call5(1)), p("call6", call6("abc")), p("call7", call7(1, [])), p("call8", call8(1))
call9(x) => Map(x, x := "k2", x := "k3", x)
p("call9", call9("k1"))
; The object expression, parameters and value of an assignment.
O(n, v) => (out("  obj" n), v)
asg1(o_) => O(1, o_).x := f(2)
asg2(o_) => O(1, o_)[f(2, 1)] := f(3)
asg3(a) => (O(1, a)[f(2, 1)] += f(3), a)
o_ := {}, p("asg1", asg1(o_)), p("o", o_)
a := [0, 0], p("asg2", asg2(a)), p("asg3", asg3(a))
chn(a) => a[f(1)] := a[f(2)] := f(3)
p("chn", chn(a)), p("a", a)
multi(a, b) {
	a := b := a + b
	a += b -= 1
	return [a, b]
}
p("multi", multi(1, 2)), p("multi", multi(1.5, "2"))
self(x) {
	x := x + x * x
	x += x
	x *= x -= 1
	x //= x
	return x
}
p("self", self(3)), t("self f", () => self(2.0)), t("self s", () => self("3"))
; An array literal evaluates in order, an object literal too.
lit() => [f(1), [f(2), f(3)], {b: f(4), a: f(5)}, Map(f(6), f(7))]
p("lit", lit())
tern(x) => f(1, x) ? f(2) : f(3)
p("tern", tern(0) tern(1))
idx(i, a) => a[i] + a[++i] * a[i += 1]
p("idx", idx(1, [10, 20, 30, 40]))
swap(a, b) {
	t_ := a, a := b, b := t_
	return [a, b]
}
p("swap", swap(1, "x"))
glob() {
	global gx
	return gx + chg() + gx
}
chg() {
	global gx := 100
	return 1
}
gx := 1, p("glob", glob())
glob2() => gx . chg2() . gx
chg2() {
	global gx := "c"
	return "-"
}
p("glob2", glob2())
#SingleInstance Off
