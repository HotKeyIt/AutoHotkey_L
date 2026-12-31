; Functions called by built-in functions: CallbackCreate, Sort, RegExReplace, RegEx callouts, EnumWindows-like APIs, bound functions.
#Include _cmp.ahk
cmpNum(a, b, *) => a - b
p("sort", Sort("10,9,2,33,1", "D,", cmpNum))
cmpLen(a, b, offset) {
	if StrLen(a) != StrLen(b)
		return StrLen(a) > StrLen(b) ? 1 : -1
	return -offset
}
p("sort2", Sort("ccc,a,bb,b,aaa", "D,", cmpLen))
p("sort float", Sort("b,a,c", "D,", (a, b, *) => StrCompare(a, b) / 2))
p("sort str", Sort("3,1,2", "D,", (a, b, *) => a - b ""))
up(m) => StrUpper(m[0]) m.Pos
p("rx", RegExReplace("a1b22", "\w\d+", up))
p("rx2", RegExReplace("1-2-3", "\d", m => m[0] * 2.5))
calls := 0
callout(m, n, pos, hay, needle) {
	global calls += 1
	out("  callout " n " " pos " " r(m[0]))
	return calls = 2 ? 1 : 0
}
p("co", RegExMatch("aab", "a(?C1:callout)b(?Ccallout)", &m)), p("m", m)
p("co2", RegExMatch("aab", "a(?C1:callout)b(?Ccallout)", &m)), p("m", m[0])
; Pointers as callbacks, called by DllCall.
add(a, b) => a + b
cb := CallbackCreate(add, "F")
p("cb", [DllCall(cb, "ptr", 5, "ptr", 6, "ptr"), DllCall(cb, "ptr", -5, "ptr", 6, "ptr")])
i32(a) => a * 2
cb2 := CallbackCreate(i32, "CDecl")
p("cb2", DllCall(cb2, "int", 21, "cdecl int"))
ret(a) {
	switch a & 0xFF {
	case 1: return 2.9
	case 2: return "7"
	case 3: return "x"
	case 4: return
	case 5: return -1
	}
}
cb3 := CallbackCreate(ret)
loop 6
	p("ret " A_Index, DllCall(cb3, "ptr", A_Index, "int"))
params(ptr) {
	s := 0
	loop 3
		s += NumGet(ptr, (A_Index - 1) * A_PtrSize, "ptr") * A_Index
	return s
}
cb4 := CallbackCreate(params, "&", 3)
p("params", DllCall(cb4, "ptr", 1, "ptr", 2, "ptr", 3, "ptr"))
; qsort from the CRT calls a function which reads memory.
qs(arr) {
	buf := Buffer(arr.Length * 4)
	for v in arr
		NumPut("int", v, buf, (A_Index - 1) * 4)
	c := CallbackCreate(cmpInt, "CDecl", 2)
	DllCall("msvcrt\qsort", "ptr", buf, "uptr", arr.Length, "uptr", 4, "ptr", c, "cdecl")
	CallbackFree(c)
	res := []
	loop arr.Length
		res.Push(NumGet(buf, (A_Index - 1) * 4, "int"))
	return res
}
cmpInt(a, b) {
	x := NumGet(a, "int"), y := NumGet(b, "int")
	return x < y ? -1 : x > y
}
p("qsort", qs([5, -3, 99, 0, 7, -100, 5]))
enum(limit) {
	n := 0
	each(h, l) {
		n += 1, last := l
		return n < limit
	}
	c := CallbackCreate(each)
	DllCall("EnumSystemLocalesW", "ptr", CallbackCreate((p_) => ++n < limit), "uint", 1)
	CallbackFree(c)
	return n
}
p("enum", enum(5))
; Re-entrance: the callback calls the function which is running.
fact(n) => n < 2 ? 1 : n * DllCall(cbf, "ptr", n - 1, "ptr")
cbf := CallbackCreate(fact)
p("fact", fact(10))
srt(s, d) => d = 0 ? s : Sort(s, "D,", (a, b, *) => StrCompare(srt(a, d - 1), srt(b, d - 1)))
p("srt", srt("c,a,b", 2))
; Errors in a callback.
errCb(a, b, *) {
	throw ValueError("cb " a)
}
t("err sort", () => Sort("a,b", "D,", errCb)), t("err rx", () => RegExReplace("a", "a", errRx))
errRx(m) => m.none
t("sort bad", () => Sort("a,b", "D,", (a, b, *) => "x"))
; Bound functions, ObjBindMethod, methods as callbacks, HasMethod, functions with optional parameters.
class C {
	k := 3
	cmp(a, b, *) => (Mod(a, this.k) - Mod(b, this.k)) || a - b
	Call(x) => x * this.k
}
o := C()
p("method", Sort("1,2,3,4,5,6", "D,", ObjBindMethod(o, "cmp"))), p("object", o(5))
opt(a, b := 10, c*) => a + b + c.Length
p("bound", [opt.Bind(1)(), opt.Bind(1, 2)(3, 4), opt.Bind(, 5)(1)])
hot(cb) => (cb is Func) ":" cb.Name
p("name", hot(add) hot(opt.Bind(1)))
each(a, fn) {
	for v in a
		a[A_Index] := fn(v)
	return a
}
p("each", [each([1, 2], i32), each(["a", "b"], StrUpper), each([1, 2.5], o), each([4, 9], Sqrt), each([1, 2], opt.Bind(5))])
OnExit((*) => out("exit handler"))
#SingleInstance Off
