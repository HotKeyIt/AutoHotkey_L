; StrUpper and StrLower convert ASCII characters by themselves, eight at a time, and the rest by Windows.  Compared with Windows for all lengths,
; positions of other characters and kinds of them.
#Include _cmp.ahk
win(s, fn) { ; CharUpperW or CharLowerW up to the first null
	b := Buffer(StrLen(s) * 2 + 2, 0)
	if StrLen(s)
		DllCall("RtlMoveMemory", "ptr", b, "ptr", StrPtr(s), "uptr", StrLen(s) * 2)
	DllCall("user32\" fn, "ptr", b, "ptr")
	return StrGet(b, StrLen(s), "UTF-16")
}
codes(s) {
	t := ""
	loop parse s
		t .= " " Ord(A_LoopField)
	return t
}
same(s) {
	copy := s, u := StrUpper(s), l := StrLower(s)
	return u == win(s, "CharUpperW") && l == win(s, "CharLowerW") && StrLen(u) = StrLen(s) && StrLen(l) = StrLen(s) && s == copy
}
lengths() {
	all := "", bad := 0
	loop 126
		all .= Chr(A_Index)
	loop 60 {
		n := A_Index - 1
		loop 90
			bad += !same(SubStr(all, A_Index, n))
	}
	return bad
}
others() { ; Another character at each position
	bad := "", text := "aZ@[``{zA mixed Text 0123456789 ABCXYZabcxyz"
	for c in [0x7F, 0x80, 0xC4, 0xD7, 0xDF, 0xE4, 0xFF, 0x130, 0x131, 0x3C3, 0x416, 0x1E9E, 0x20AC, 0x7FFF, 0x8000, 0xD83D, 0xDE00, 0xFF21, 0xFF41, 0xFFFF]
		loop StrLen(text)
			if !same(SubStr(text, 1, A_Index - 1) Chr(c) SubStr(text, A_Index))
				bad .= " " Format("{:X}", c) "@" A_Index
	return bad
}
random_() {
	bad := 0, x := 4711
	loop 3000 {
		s := ""
		loop Mod(x >> 8, 45)
			x := (x * 1103515245 + 12345) & 0x7FFFFFFF, s .= Chr(Mod(x >> 7, 9) ? 32 + Mod(x >> 11, 95) : 128 + Mod(x >> 9, 1200))
		x := (x * 1103515245 + 12345) & 0x7FFFFFFF, bad += !same(s)
	}
	return bad
}
long_() {
	s := ""
	loop 20000
		s .= "Some Text " A_Index
	u := StrUpper(s), l := StrLower(s)
	return [StrLen(u), SubStr(u, -9), SubStr(l, 1, 12), StrLower(u) == l, same(s), same(s Chr(0xE4) s)]
}
nulls() { ; A null at each position: what is behind it isn't converted, but stays in the text
	bad := "", text := "abCDefGHijKLmnOPqrST"
	loop 18 {
		s := SubStr(text, 1, A_Index - 1) Chr(0) SubStr(text, A_Index), n := A_Index - 1
		for r in [StrUpper(s), StrLower(s)] {
			want := (A_Index = 1 ? StrUpper(SubStr(text, 1, n)) : StrLower(SubStr(text, 1, n))), got := ""
			if StrLen(r) != 21
				bad .= " length " StrLen(r) "@" n
			loop 21
				got .= NumGet(StrPtr(r), A_Index * 2 - 2, "ushort") " "
			full := ""
			loop parse want
				full .= Ord(A_LoopField) " "
			full .= "0 "
			loop parse SubStr(text, n + 1)
				full .= Ord(A_LoopField) " "
			if got != full
				bad .= " " A_Index "@" n
		}
	}
	return bad
}
p("lengths", lengths())
p("nulls", nulls())
p("others", others())
p("random", random_())
p("long", long_())
p("numbers", [StrUpper(0xFF), StrLower(1.5), StrUpper(""), StrLower("1E5")])
p("codes", codes(StrUpper("a" Chr(0xE4) "b" Chr(0xDF) "z")))
v := "Word", w := StrUpper(v), v := StrLower(v)
p("same variable", [v, w])
