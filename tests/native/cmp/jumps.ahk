; Break and Continue with numbers and labels, Goto forwards, backwards and out of blocks, returns out of loops.
#Include _cmp.ahk
b1() {
	s := ""
	loop 3 {
		i := A_Index
		loop 3 {
			if A_Index = 2 && i = 2
				break 2
			s .= i A_Index " "
		}
		s .= "e" i " "
	}
	return s "end"
}
p("b1", b1())
c1() {
	s := ""
	loop 3 {
		i := A_Index
		for x in [1, 2, 3] {
			if x = i
				continue 2
			s .= i x " "
		}
		s .= "never"
	}
	return s "end"
}
p("c1", c1())
lab() {
	s := ""
	outer:
	loop 3 {
		i := A_Index
		mid:
		while A_Index < 4 {
			j := A_Index
			loop parse "abc" {
				if A_LoopField = "b" && j = 2
					continue mid
				if A_LoopField = "c" && i = 1
					continue outer
				if i = 3
					break outer
				s .= i j A_LoopField " "
			}
			s .= "m "
		}
		s .= "o "
	}
	return s "end"
}
p("lab", lab())
untilCont() {
	s := ""
	x:
	loop {
		i := A_Index
		loop 2
			if i < 3
				continue x
		s .= "i" i
	} until note("until " i, i >= 4)
	return s
}
note(s, v) => (out("  " s), v)
p("untilCont", untilCont())
elseLoop() {
	s := ""
	loop 2 {
		loop 0
			s .= "x"
		else {
			s .= "e" A_Index
			if A_Index = 1
				continue
			break
		}
		s .= "after"
	}
	return s
}
p("elseLoop", elseLoop())
back(n) {
	i := 0
	again:
	i++
	if i < n
		goto again
	return i
}
p("back", [back(5), back(0)])
fwd(x) {
	s := "a"
	if x = 1
		goto done
	s .= "b"
	if x = 2 {
		s .= "c"
		goto done
	}
	s .= "d"
	done:
	s .= "z"
	return s
}
p("fwd", [fwd(1), fwd(2), fwd(3)])
outOf() {
	s := ""
	loop 3 {
		for v in [10, 20, 30]
			if v = 20 && A_Index = 2 {
				s .= "jump " A_Index
				goto out_
			} else
				s .= v " "
	}
	s .= "not here"
	out_:
	return s "|" A_Index
}
p("outOf", outOf())
inBlock() {
	s := "", n := 0
	loop 2 {
		top:
		n++
		if Mod(n, 3)
			goto top
		s .= A_Index ":" n " "
	}
	return s
}
p("inBlock", inBlock())
bodyLabel(n) {
	i := 0
	if n {
		start:
		i++
		if i < n
			goto start
	} else {
		i := "none"
	}
	return i
}
p("bodyLabel", [bodyLabel(3), bodyLabel(0)])
dyn(n) {
	goto("L" n)
	L1:
	return "one"
	L2:
	return "two"
	L3:
	return "three"
}
p("dyn", dyn(1) dyn(3)), t("dyn none", () => dyn(9))
state(s) {
	i := 0, res := ""
	next:
	i++
	switch SubStr(s, i, 1) {
	case "a": res .= "A"
		goto next
	case "b":
		loop 2
			res .= "B"
		goto next
	case "":
		return res
	}
	res .= "?"
	goto next
}
p("state", state("abca"))
ret(n) {
	loop
		for x in [1, 2, 3]
			while true
				if x * A_Index > n
					return [x, A_Index]
				else if A_Index > 3
					break 2
}
p("ret", ret(2))
early(a) {
	for v in a {
		if v is String
			continue
		if v < 0
			return "neg"
		if v > 100
			break
		sum := (sum ?? 0) + v
	} else
		return "empty"
	return sum ?? "nothing"
}
p("early", [early([1, "x", 2]), early([1, -1]), early([500, 1]), early([])])
gotoIf(x) {
	loop 2 {
		if x {
			if A_Index = 1
				goto skip
			x := "second"
		}
		x .= "t"
		skip:
		x .= "s"
	}
	return x
}
p("gotoIf", [gotoIf(1), gotoIf("")])
s := ""
top:
s .= "g"
if StrLen(s) < 3
	goto top
p("top", s)
#SingleInstance Off
