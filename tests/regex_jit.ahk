; Regular expressions: a pattern is interpreted at first and compiled to machine code when it is used the third time (PCRE's JIT).  The
; results must be the same.  Also the changes of PCRE for AutoHotkey, and cases in which PCRE 8.30 or 8.45 crashed.
#Requires AutoHotkey v2.0
#SingleInstance Off
OnError((e, *) => (FileAppend("ERROR " e.Message " " e.Extra " line " e.Line "`n", "*"), ExitApp(2)))
failed := count := 0
check(name, got, want) {
	global count += 1
	if got = want
		return
	global failed += 1
	FileAppend("FAIL " name ": got [" got "] want [" want "]`n", "*")
}
out(t) => FileAppend(t "`n", "*", "UTF-8")
seed := 20301
Rnd(n) { ; 0 .. n-1
	global seed := (seed * 1103515245 + 12345) & 0x7FFFFFFF
	return Mod(seed >> 8, n)
}
Pick(a) => a[Rnd(a.Length) + 1]
Atom(d) {
	switch Rnd(d > 0 ? 16 : 9) {
	case 0, 1, 2: return Pick(["a", "b", "c", "ab", Chr(0xE4), "Z", " ", "1", "x"])
	case 3: return Pick([".", "\w", "\d", "\s", "\W", "\D", "\S", "\R", "\h", "\N"])
	case 4, 5: return Pick(["[abc]", "[^a]", "[a-z0-9]", "[^\w]", "[[:alpha:]]", "[\d ]", "[^\r\n]"])
	case 6: return Pick(["\b", "^", "$", "\B", "\A", "\z", ""])
	case 7: return Pick(["\1", "\2", "\g{-1}", "(?1)", "(?R)?", "(?(1)a|b)", "(?(?=a)\w|b)"])
	case 8: return Pick(["\x{E4}", "\Q.\E", "\t", "\pL"])
	case 9, 10: return "(" Alt(d - 1) ")"
	case 11: return "(?:" Alt(d - 1) ")"
	case 12: return Pick(["(?=", "(?!", "(?>", "(?|"]) Alt(d - 1) ")"
	case 13: return Pick(["(?<=a)", "(?<!b)", "(?<=\w)"])
	case 14: return "(?<n" Rnd(3) ">" Alt(d - 1) ")"
	case 15: return "(?i:" Alt(d - 1) ")"
	}
}
Seq(d) {
	s := ""
	loop 1 + Rnd(4)
		a := Atom(d), s .= a ~= "^(\\[bBAz]|\^|\$||\(\?<?[=!].*)$" ? a : (a = "ab" ? "(?:ab)" : a) Pick(["", "", "", "*", "+", "?", "*?", "+?", "??", "{2}", "{1,3}", "*+"])
	return s
}
Alt(d) => Rnd(3) ? Seq(d) : Seq(d) "|" Seq(d)
Text() {
	s := ""
	loop Rnd(40)
		s .= Pick(["a", "b", "c", "ab", Chr(0xE4), "Z", " ", "1", "x", "`r`n", "`n", "A", "_", "9", "aa", "."])
	return s
}
Result(s, pat) {
	try
		p := RegExMatch(s, pat, &m)
	catch
		return "error"
	t := p
	if p
		loop m.Count + 1
			t .= "|" m.Pos[A_Index - 1] "," m.Len[A_Index - 1]
	return t
}
Same(s, pat) { ; Whether the first and the later uses give the same.  Only PCRE's limits can be exceeded in one case and not in the other.
	a := Result(s, pat)
	loop 4
		b := Result(s, pat)
	return a = b || a = "error" || b = "error"
}
RandomPatterns(count) {
	bad := done := 0
	loop count {
		pat := "J" Pick(["", "", "i", "m", "s", "U", "x"]) ")" Alt(3) "(?#" A_Index ")", s := Text()
		try RegExMatch("", "J)" A_Index "|" pat)
		catch
			continue
		done++
		if !Same(s, pat) {
			bad++
			if bad < 4
				out("  " pat "   text " StrReplace(StrReplace(s, "`r", "``r"), "`n", "``n"))
		}
	}
	return bad
}
check("random patterns", RandomPatterns(4000), 0)

; Line ends: a match doesn't begin with the LF of a CRLF if the pattern contains no CR or LF.
Uses(s, pat, n := 5) { ; The positions which the uses give, once if they are the same
	loop n
		r := RegExMatch(s, pat, &m), t := A_Index = 1 ? r : t = r ? t : t " " r
	return t
}
check("LF of a CRLF", Uses("b`r`na", "\sa") Uses("b`r`na", "(\sa+?)") Uses("b`r`na", "\n(a)") Uses("b`na", "\sa+"), "0032")
check("newline options", Uses("a`r`nb", "m)^b$") Uses("a`nb", "m)^b") Uses("a`nb", "`rm)^b") Uses("a`vb", "a\Rb") Uses("a`r`nb", "a\Rb") Uses("a`r`nb", "a.b"), "430010")

; Groups which refer to themselves
self := 0
for pat in ["U)(?|((\1))?\W|([a]+))+Z", "U)(?|[^\r\n](?<n96>(?=\1*+ ?a{2}))*?\W|c\t??([\d ]{0,2}?(?=[abc]*+c*+[a-z0-9]{2}|a+?)|[^\w]{0,2}?[^a]+?){1,3})+Z{2}", "(?<=\w)(a|\1??)", "((?(1)a|b)|x)+", "(a|b\1)+"]
	loop 60
		self += !Same(Text(), pat)
check("groups which refer to themselves", self, 0)
Ends(pat) {
	loop 5
		t := RegExReplace("ab1", pat, "<$0>")
	return t
}
check("empty match at the end", Ends("(\w??|\1??)"), RegExReplace("ab1", "(\w??|\1??)(?#1)", "<$0>"))

; Callouts.  Patterns which have them are never optimized.
calls := ""
Hit(m, n, pos, h, p) {
	global calls .= n ":" pos ":" NumGet(A_EventInfo, 4, "int") " "
	return 0
}
Nested(m, n, pos, *) { ; Uses the same pattern
	global calls .= pos (depth ? "" : " ")
	if depth
		return 0
	global depth := 1
	RegExMatch("zzXb", "S)X(?CNested)b")
	global depth := 0
	return 0
}
depth := 0, pcre_callout := Hit
for o in ["", "S"]
	loop 4
		calls := "", RegExMatch("aXbXc", o ")X(?CHit)[a-z](?C7)(?C12:Hit)c?(?C)", &m), check("callouts " o A_Index, calls m[0], "0:2:0 7:2:7 12:2:12 0:2:0 Xb")
calls := "", RegExMatch("ab", "C)a(b)", &m), check("auto-callout", calls m[0], "255:1:255 255:1:255 255:1:255 255:1:255 255:1:255 ab")
calls := "", RegExMatch("Xb", "S)X(?CNested)b"), check("callout with the same pattern", calls, "1 3")
Error_(pat) {
	try RegExMatch("ab", pat)
	catch as e
		return e.Message (e is ValueError ? " " e.Extra : "")
}
check("callout errors", Error_("a(?CNope)b") "|" Error_("a(?C300)") "|" Error_("a(?CHit"), "Invalid callout Nope|Compile error 38 at offset 7: number after (?C is > 255|Compile error 39 at offset 7: closing ) for (?C expected")
loop 5
	RegExMatch("abc", "a(*MARK:here)bc", &m), check("mark " A_Index, m.Mark, "here")

; \K in a lookahead or lookbehind
RegExMatch("abcdef", "a(?=bcd\K)", &m), check("\K in a lookahead", m.Pos " " m.Len " <" m[0] ">", "5 0 <>")
loop 5
	t := RegExReplace("abcdef abcdef", "a(?=bcd\K)", "-")
check("\K in a lookahead, replace", t, "abcd-ef abcd-ef")
loop 5
	t := RegExReplace("foobar foobar", "(?<=\Kfoo)bar", "<$0>") RegExReplace("foobar", "foo\Kbar", "<$0>")
check("\K in a lookbehind", t, "<foobar> <foobar>foo<bar>")
check("\K, empty string", StrLen(RegExReplace("aab ab", "(?<=\Ka)", "<$0>")) < 40, 1)

; Others
big := ""
loop 20000
	big .= "ab"
loop 5 { ; More than the machine code's stack
	try r := RegExMatch(big, "^(?:(a)|b)*$", &m)
	catch as e
		r := e.Message
	first := A_Index = 1 ? r : first, check("long text " A_Index, r, first)
}
loop 5
	t := RegExMatch("abc", "(?<1st>b)(?<x>c)", &m)
check("names", m["1st"] m.x m.Name[1], "bc1st")
loop 5
	t := RegExReplace("b1 a2", "J)(?<n>a)|(?<n>b)", "[${n}]")
check("duplicate names", t, "[b]1 [a]2")
; PCRE's machine code compared a reference to a duplicate name without case, but with option i only simple letters
check("reference to a duplicate name", Uses("Aa bb", "J)(?<n>x)?(?<n>\w)\k<n>") Uses("Aa bb", "iJ)(?<n>x)?(?<n>\w)\k<n>") Uses(Chr(0x436) Chr(0x416), "iJ)(?<n>x)?(?<n>\w|\pL)\k<n>"), "411")

; Halves of characters are not valid, so the results are undefined, but nothing may hang or crash.
high := Chr(0xD83D), low := Chr(0xDE00), halves := 0
for pat in [low "+", low "*?x", low "{2,3}", low "\Q\E+", low "(?#c)*", "x)" low " +", "x)" low "#c`n+", high "+", high, "[" high "]+", "a" high, "\Bb*" Chr(0x212A) "+?", ".*?" low, "(.)\1+", "(?<=.)b", "^.*$", "[^a]+b"]
	for s in [low, high, "a" low "b", "a" high "b", low low low "b", high high high, "ab" low high "b", "b" high]
		loop 5
			try RegExMatch(s, pat), RegExReplace(s, pat, "-"), halves++
check("halves of characters", halves > 0, 1)
check("complete character", Uses("a" high low high low "b", high low "+b"), 2)
check("Unicode", Uses("x" Chr(0x1F600) "y", "x.y") Uses(Chr(0xC4), "i)" Chr(0xE4)) Uses(Chr(0x416), "\w") Uses(Chr(0x416), "\pL"), "1101")
loop 5
	t := Error_("x(*FAIL)|" A_Index "y|(?:") ; Not cached
check("compile error", InStr(t, "Compile error 14") = 1, 1)
loop 300 ; More than the cache
	RegExMatch("a" A_Index, "a" A_Index "$") || check("cache", A_Index, 0), RegExMatch("a5", "a5$"), RegExMatch("a5", "a5$")
check("cache", RegExMatch("xa5", "a5$"), 2)
FileAppend(failed ? failed " of " count " FAILED" : "ALL PASSED (" count ")", "*"), ExitApp(failed)
