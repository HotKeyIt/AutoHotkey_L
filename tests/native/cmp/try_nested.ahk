; Errors inside catch and finally, rethrowing, errors from called functions, methods, callbacks and enumerators.
#Include _cmp.ahk
rethrow(cls) {
	try {
		try
			throw cls("orig")
		catch TypeError as e
			throw
		catch as e
			throw ValueError("replaced " e.Message)
	} catch as e2
		return Type(e2) ":" e2.Message ":" e2.Line
}
p("rethrow", [rethrow(TypeError), rethrow(OSError.Prototype.Base.__Class = "Error" ? MemberError : MemberError)])
rethrowVar() {
	try
		inner()
	catch as e {
		e.Message .= "+"
		throw e
	}
}
inner() {
	throw Error("in", -1, "ex")
}
t("rethrowVar", rethrowVar)
rethrowVal() {
	try
		throw 5
	catch Integer as n
		throw n + 1
}
t("rethrowVal", rethrowVal)
rethrowIf(b) {
	try
		throw Error("x")
	catch {
		if b
			throw
		return "swallowed"
	} finally
		out("  finally")
	return "after"
}
t("rethrowIf 1", () => rethrowIf(1)), t("rethrowIf 0", () => rethrowIf(0))
catchErr() {
	try
		throw Error("first")
	catch as e
		x := e.nosuch
	finally
		out("  finally")
	return 1
}
t("catchErr", catchErr)
finErr() {
	try
		throw Error("first")
	finally
		throw Error("second")
}
t("finErr", finErr)
finErr2() {
	try
		return "value"
	finally
		throw Error("from finally")
}
t("finErr2", finErr2)
finCaught() {
	try
		throw Error("outer error")
	finally {
		try
			throw Error("inner error")
		catch as e
			out("  " e.Message)
	}
}
t("finCaught", finCaught)
finLoop() {
	s := ""
	loop 3
		try {
			if A_Index = 2
				throw Error("two")
			s .= A_Index
		} catch
			s .= "c"
		finally {
			loop 2 {
				if A_Index = 2
					break
				s .= "f"
			}
		}
	return s
}
p("finLoop", finLoop())
deep(n) {
	if n = 0
		throw IndexError("deep", , n)
	try
		return deep(n - 1) "+"
	catch IndexError as e {
		if n < 3
			throw
		return "caught at " n
	}
}
p("deep", deep(5))
; The locals of a function which failed are gone, and it works again afterwards.
again(b) {
	static calls := 0
	calls++
	x := IsSet(y) ? "dirty" : "clean"
	y := 1
	loop 3 {
		if b && A_Index = 2
			throw Error("loop")
	}
	return x calls A_Index
}
t("again", () => again(1)), t("again", () => again(0)), t("again", () => again(1)), t("again", () => again(0))
idx() {
	s := ""
	loop 3 {
		i := A_Index
		loop parse "ab"
			try
				again2(A_LoopField)
			catch as e
				s .= A_Index A_LoopField e.Message i " "
	}
	return s
}
again2(f) {
	loop parse "xyz"
		if A_Index = 2
			throw Error(f A_LoopField A_Index)
}
p("idx", idx())
class C {
	__New(b) {
		if b
			throw Error("ctor")
		this.ok := 1
	}
	P {
		get => throwIt(PropertyError("getter"))
		set {
			if value = 1
				throw ValueError("setter")
			this.v := value
		}
	}
	M() => this.P
	__Delete() => out("  delete " (this.HasOwnProp("ok") ? "ok" : "partial"))
}
t("ctor", () => C(1)), t("getter", () => C(0).M()), t("setter", () => (C(0).P := 1)), t("setter 2", () => (C(0).P := 2))
delErr() {
	o := DE()
	return "returned"
}
class DE {
	static n := 0
	__Delete() {
		DE.n++
		try
			throw Error("in delete")
		catch
			out("  delete caught")
	}
}
t("delErr", delErr)
sortErr() {
	try
		return Sort("c,b,a", "D,", (a, b, *) => throwIt(Error("cmp")))
	catch as e
		return "caught " e.Message
}
p("sortErr", sortErr())
args(a, b, c) => 1
argErr() {
	x := 1
	try
		args(x := 2, ("z") - 1, x := 3)
	return x
}
p("argErr", argErr())
exprErr() {
	x := 1, a := [1]
	try x := 5 + a[9]
	try a[1] := a[1] + ("q") * 1
	try a.Push(a[1], a[7])
	try x .= x . {}
	return [x, a]
}
p("exprErr", exprErr())
condErr(k) {
	s := ""
	try {
		if k = 1 && ("a") > 1
			s := "if"
		else
			s := "else"
		while k = 2 && ("a") > 1
			s := "while"
		loop k = 3 ? ("a") + 1 : 1
			s .= "loop"
		until k = 4 && ("a") > 1
		for x in k = 5 ? 0 : [1]
			s .= "for"
		switch k = 6 ? ("a") + 1 : 1 {
		case 1: s .= "sw"
		}
	} catch TypeError as e
		return s " " e.Line
	return s
}
loop 7
	p("condErr " A_Index, condErr(A_Index))
types() {
	i := 1
	loop 3
		try i := i * (A_Index = 2 ? "z" : 2.5)
		catch
			i := "e" i
	return i
}
t("types", types)
#SingleInstance Off
