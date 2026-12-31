; Bugs fixed since v2.0.36, and functions which became faster and must give the same results as before.
#Requires AutoHotkey v2.0
#SingleInstance Off
OnError((e, *) => (FileAppend("ERROR " e.Message " " e.Extra " line " e.Line "`n", "*"), ExitApp(2)))
failed := count := 0
check(name, got, want) {
	global count += 1
	if got == want && Type(got) = Type(want)
		return
	global failed += 1
	FileAppend("FAIL " name ": " Type(got) " " (IsObject(got) ? "" : got) ", expected " want "`n", "*")
}
class Counted {
	static count := 0
	__New() => Counted.count++
	__Delete() => Counted.count--
}
PrivateBytes() {
	counters := Buffer(8 + 9 * A_PtrSize, 0)
	DllCall("psapi\GetProcessMemoryInfo", "ptr", -1, "ptr", counters, "uint", counters.Size)
	return NumGet(counters, 8 + 8 * A_PtrSize, "uptr")
}

; StrSplit with a number as delimiter
check("StrSplit integer", StrSplit("a5b5c", 5).Length, 3)
check("StrSplit float", StrSplit("a1.5b", 1.5).Length, 2)

; Switch: values and cases are released
SwitchValue() {
	switch Counted(), true {
		case 1: return
	}
}
SwitchCase() {
	switch "a", true {
		case Counted(): return
	}
}
Loop 5
	try SwitchValue()
check("Switch value", Counted.count, 0)
Loop 5
	try SwitchCase()
check("Switch case", Counted.count, 0)
text := Format("{:500000}", ""), before := PrivateBytes()
Loop 100
	switch "x" {
		case StrReplace(text, " ", "-"): check("Switch", 1, 0)
	}
check("Switch case text", PrivateBytes() - before < 10000000, true)

; Finally: an error discards the return value
Finally1() {
	try {
		try return {}
		finally throw Error("x")
	} catch
		x := 1
}
Finally2(a, b) {
	try {
		try return StrReplace("a", "a", "b")
		finally throw Error("x")
	} catch
		x := 1
	return a . b
}
Finally3() {
	try return Counted()
	finally throw Error("x")
}
check("Finally object", Finally1(), "")
Loop 200
	s := Finally2("a", "b")
check("Finally text", s, "ab")
Loop 5
	try Finally3()
check("Finally released", Counted.count, 0)

; Numbers as text: the C library's functions give the expected results.
Printf(value) {
	NumPut("double", value, arg := Buffer(8)), buf := Buffer(800)
	DllCall("ucrtbase\__stdio_common_vswprintf", "int64", 0x20, "ptr", buf, "uptr", 400, "str", "%.17g", "ptr", 0, "ptr", arg, "cdecl")
	return StrGet(buf)
}
FloatText(value) => (s := Printf(value), InStr(s, ".") || InStr(s, "n") ? s : InStr(s, "e") ? StrReplace(s, "e", ".0e") : s ".0")
SplitMix() { ; Always the same numbers
	static state := 1
	z := state += 0x9E3779B97F4A7C15
	z := (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9, z := (z ^ (z >>> 27)) * 0x94D049BB133111EB
	return z ^ (z >>> 31)
}
for value in [0.0, 0.125, -0.375, 1.5, -1.0, 99999999999999.875, 100000000000000.125, 1.0e15, 9.0e15, 123456789012345678.0, 0.1, 1.0e300]
	check("Float " A_Index, String(value), FloatText(value))
Loop 3000 {
	n := SplitMix(), places := A_Index & 7, whole := n >> (n & 63), value := whole / (1 << places)
	check("Float " value, String(value), FloatText(value))
	s := (n < 0 ? "-" : "") Abs(whole) "." SubStr(Abs(SplitMix()), 1, 1 + places)
	check("Number " s, Float(s), DllCall("ucrtbase\_wtof", "str", s, "cdecl double"))
}
for a in [[1.005, 2, "1.00"], [2.5, 1, "2.5"], [0.5, 1, "0.5"], [-0.05, 1, "-0.1"], [1234.5678, 3, "1234.568"], [0.001, 2, "0.00"], [-1.25, 1, "-1.3"], [99.995, 2, "100.00"], [3, 2, "3.00"], [1.0e14, 2, "100000000000000.00"]]
	check("Round " a[1] ", " a[2], String(Round(a[1], a[2])), a[3])

; StrUpper and StrLower
chars := "aZ@[``{09 " Chr(0xE4) Chr(0xD6) Chr(0x3B1) Chr(0x416) Chr(0x130) Chr(0xFF21) Chr(0x1F600)
Loop 500 {
	s := "", n := A_Index & 1 ? 9 : StrLen(chars)
	Loop Mod(A_Index, 40)
		s .= SubStr(chars, 1 + Mod(SplitMix() >>> 1, n), 1)
	DllCall("user32\CharUpperW", "ptr", StrPtr(u := s "")), DllCall("user32\CharLowerW", "ptr", StrPtr(l := s ""))
	VarSetStrCapacity(&u, -1), VarSetStrCapacity(&l, -1)
	check("StrUpper " s, StrUpper(s), u), check("StrLower " s, StrLower(s), l)
}

; Map: the same items in the same order as a sorted list
m := Map(), list := []
Loop 2000 {
	n := Mod(SplitMix() >>> 1, 400), key := A_Index & 1 ? n - 200 : "common prefix " Chr(97 + (n & 3)) (n >> 2)
	if A_Index & 4 && m.Has(key)
		m.Delete(key)
	else
		m[key] := A_Index, check("Map item", m[key], A_Index)
	check("Map missing", m.Has(key "x"), false)
}
last := unset, items := 0
for key, value in m {
	items++
	if IsSet(last) && Type(last) = Type(key)
		check("Map order", key is Integer ? key > last : StrCompare(key, last, true) > 0, true)
	check("Map found", m[key], value)
	last := key
}
check("Map count", m.Count, items)

FileAppend((failed ? failed " FAILED" : "ALL PASSED") " (" count ")`n", "*")
ExitApp(!!failed)
