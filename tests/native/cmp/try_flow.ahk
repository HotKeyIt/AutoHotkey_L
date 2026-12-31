; try, catch, else and finally with return, break, continue and goto; which blocks run and what results.
#Include _cmp.ahk
#Requires AutoHotkey v2.0
class E1 extends Error {
}
class E2 extends E1 {
}
raise(k) {
	switch k {
	case 1: throw E1("e1")
	case 2: throw E2("e2")
	case 3: throw ValueError("value")
	case 4: throw "text"
	case 5: throw 42
	case 6: throw [1]
	case 7: return ("a") + 1
	case 8: return nosuch
	}
	return "ok" k
}
full(k) {
	s := ""
	try {
		s .= "try "
		s .= raise(k) " "
	} catch E2 as e {
		s .= "E2 " e.Message " "
	} catch E1 {
		s .= "E1 "
	} catch TypeError, ValueError as e {
		s .= "TV " Type(e) " "
	} catch Any as e {
		s .= "Any " Type(e) " "
	} else {
		s .= "else "
	} finally {
		s .= "finally "
	}
	return s "end"
}
if 0
	nosuch := 1
loop 9
	p("full " A_Index - 1, full(A_Index - 1))
only(k) {
	s := "a"
	try s .= raise(k)
	try {
		s .= raise(k)
		s .= "not"
	}
	catch
		s .= "c"
	return s
}
loop 4
	t("only " A_Index - 1, () => only(A_Index - 1))
t("only 4", () => only(4)), t("only 5", () => only(5))
retTry(k) {
	try {
		if k = 1
			return note("ret try", "T")
		raise(k)
	} catch as e
		return note("ret catch", "C")
	else
		return note("ret else", "E")
	finally
		note("fin", 0)
	return "after"
}
note(s, v) => (out("  " s), v)
p("retTry", retTry(0)), p("retTry", retTry(1)), p("retTry", retTry(3)), t("retTry 4", () => retTry(4))
; The value is computed before finally runs.
val() {
	x := 1
	try
		return x
	finally
		x := 2
}
p("val", val())
vals() {
	x := "abc"
	try
		return x . "d"
	finally
		x := "zzzzz", y := x . x
}
p("vals", vals())
global gv := 1
glob() {
	global gv
	try
		return gv
	finally
		gv := 5
}
p("glob", glob()), p("gv", gv)
valo() {
	o := {n: 1}
	try
		return o
	finally
		o.n := 2, o := ""
}
p("valo", valo())
loops() {
	s := ""
	loop 6 {
		try {
			if A_Index = 2
				continue
			if A_Index = 5
				break
			if A_Index = 4
				throw Error("four")
			s .= "t" A_Index
		} catch as e {
			s .= "c" e.Message
			continue
		} else
			s .= "e"
		finally
			s .= "f" A_Index " "
		s .= "n "
	}
	return s
}
p("loops", loops())
outer() {
	s := ""
	a:
	loop 3 {
		i := A_Index
		loop 2 {
			try {
				if i = 2
					continue a
				if i = 3
					break a
				s .= i A_Index
			} finally
				s .= "f "
		}
	}
	return s
}
p("outer", outer())
gt() {
	s := "", n := 0
	again:
	n++
	try {
		s .= "t" n
		if n < 3
			goto again
		goto done
	} finally
		s .= "f "
	s .= "no"
	done:
	return s
}
p("gt", gt())
catchLoop() {
	s := ""
	loop 4
		try
			raise(A_Index)
		catch E1 as e {
			if A_Index = 1
				continue
			s .= Type(e) A_Index
		}
		catch Any
			break
	return s A_Index
}
p("catchLoop", catchLoop())
; Without braces, nested, and if/else around.
nob(k) {
	if k
		try raise(k)
		catch
			return "caught"
		else
			return "fine"
	else
		return "zero"
	return "x"
}
p("nob", [nob(0), nob(3), nob(9)])
nest(k) {
	s := ""
	try {
		try
			raise(k)
		catch E1
			s .= "inner "
		finally
			s .= "if "
		s .= "between "
	} catch Any as e
		s .= "outer " (e is Error ? e.Message : e) " "
	finally
		s .= "of "
	return s
}
loop 6
	p("nest " A_Index, nest(A_Index - 1))
fin3() {
	s := ""
	loop 2
		try
			try
				try
					s .= A_Index
				finally
					s .= "a"
			finally
				s .= "b"
		finally
			s .= "c "
	return s
}
p("fin3", fin3())
; The catch variable keeps the error after the block.
after(k) {
	e := "init"
	try raise(k)
	catch Any as e
		s := "c"
	return [Type(e), IsSet(s)]
}
p("after", [after(0), after(3), after(4)])
els(k) {
	s := ""
	try
		s .= raise(0)
	catch
		s .= "no"
	else
		s .= raise(k)
	return s
}
t("els 0", () => els(0)), t("els 3", () => els(3))
whl() {
	n := 0
	while n < 5
		try
			if ++n = 3
				throw Error()
			else
				x := (x ?? "") n
		catch
			x .= "!"
	return x
}
p("whl", whl())
#SingleInstance Off
