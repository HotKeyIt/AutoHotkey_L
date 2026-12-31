; Pseudo-random functions with loops, branches, switch and try on variables of changing types.
#Include _cmp.ahk
id(x) => x
add(x, y) => x + y
ch(&v) => v := v is Number ? v + 1 : v
; Long results are shortened.
u(label, fn) {
	try
		v := r(fn())
	catch Any as e
		v := err(e)
	out(label ": " (StrLen(v) > 300 ? SubStr(v, 1, 250) "... " StrLen(v) : v))
}
h0(a, b, c) {
	s := ""
	if ((a * ("2.5")) . a) {
		for v2 in [] {
			b := v2
			try c++
		} else {
			if (b // (-3))
				return [s, a, b, c, "early"]
			b++
			for v3 in Map("k", 1) {
				c := v3
				a := (b !== (a++))
				try a := +((0x1F > a))
			}
		}
	} else {
		switch (b ? a : c) {
		case !(b):
			loop 3 {
				b++
			}
			try b := ((c + a) ? (a < c) : (b - 1.5))
		case "":
			x := add(3, 1), s .= Type(x) " "
		case 2, 3:
			loop A_Index + 1 {
				x := a, s .= Type(x) " "
			}
			switch (c * ("")) {
			case "4":
				c++
			case 2, 3:
				s .= r(5) " "
				b *= (c ? a : c)
				b := ((3 * b) . (++b))
			case "x", "6":
				s .= r((a ?? (b + a))) " "
				s .= r(a) " "
				try s .= r(1) " "
			}
			try a := (a += (1.5 !== c))
		}
		x := r((c |= 10)), s .= Type(x) " "
	}
	b++
	return [s, a, b, c]
}
h1(a, b, c) {
	s := ""
	loop (a is Integer) + 1 {
		c++
		a .= !(a)
	} until (b--)
	c -= (b . 7)
	if (c || -(1)) {
		b := (a--)
		try x := ((a // a) - (63 - b)), s .= Type(x) " "
	} else {
		loop 3 {
			if c {
				try b .= (--a)
				a := ~((0x1F = ("x")))
			}
		} until 0x1F
	}
	return [s, a, b, c]
}
h2(a, b, c) {
	s := ""
	if !((a - c)) {
		try a := (c |= -(1))
	} else {
		for v2 in [1, "2", 3.5] {
			a := v2
			for v3 in [a, b] {
				c := v3
				a++
				try c := 1
			}
		}
		switch a {
		case "4":
			s .= r(((0x1F ? b : c) >= Abs(c))) " "
		case 1.5:
			loop A_Index + 1 {
				a += (c . c)
				c -= (c * b)
			}
			switch (c >= 10) {
			case "":
				try s .= r((-(0.25) / (b != b))) " "
				s .= r(!((a . 10))) " "
			case "x", "6":
				a -= (c - ("4"))
				b += (b / 3)
				try a += (c >= 100)
			case (b .= a):
				a := ((63 ** 100) | (c < c))
				a++
			}
			loop (a is Integer) + 1 {
				b .= (("4") // b)
				b++
			}
		case "x", "6":
			for v3 in Map("k", 1) {
				a := v3
				try a++
			}
			for v3 in [1, "2", 3.5] {
				b := v3
				b -= (c * 0.25)
				try s .= r((c && (b . b))) " "
				c := ((a >= 0.25) . (c . c))
			}
		default:
			for v3 in Map("k", 1) {
				b := v3
				x := (c := (c || c)), s .= Type(x) " "
				b := (b := b)
			}
			loop (a is Integer) + 1 {
				a++
			} until 1.5
		}
	}
	n1 := 0
	while n1++ < 3 && (c + c) {
		if ((3 <= 2.0) // (c . c)) {
			if b {
				c -= (b ? b : a)
			} else {
				try s .= r((!(63) == Round(0))) " "
			}
		}
		if a {
			if (-3) {
				b++
				b -= (a !== a)
			} else {
				a++
				a .= 1.5
				try s .= r(((0x1F / ("2.5")) - (("") < a))) " "
			}
			a++
			x := !(+(b)), s .= Type(x) " "
		} else {
			try {
				c := a
				a := ((a += 10) - (a - a))
			} catch as err_ {
				s .= Type(err_) " "
			} else {
				b += (b & b)
			}
		}
	}
	try c := (-(a) . (a .= a))
	n1 := 0
	while n1++ < 3 && (0x1F ** c) {
		for v2 in [1, "2", 3.5] {
			b := v2
			try c := a
			switch (c *= b) {
			case -(0x1F):
				s .= r(((b *= c) ? (b .= 0.25) : (a || (-3)))) " "
				try c++
				s .= r(((c * a) ? (b + a) : (10 * c))) " "
			case "4":
				try b := !((c -= b))
			case "x", "6":
				s .= r(((10 + ("4")) != !(b))) " "
			}
		}
		if InStr("a1b2.5", (b := c) "") {
			loop A_Index + 1 {
				c++
			}
			s .= r((c + -(c))) " "
			x := ((0.25 * 1) + !(c)), s .= Type(x) " "
		} else {
			if ((0 * ("")) > (c ? a : b)) {
				try c++
			}
			n3 := 0
			while n3++ < 3 && (2.0 + a) {
				try a++
				try s .= r(((b >= 2.0) || b)) " "
				c++
			}
		}
	}
	return [s, a, b, c]
}
h3(a, b, c) {
	s := ""
	if (c + a)
		return b
	try c += 1
	try x := ((b -= b) ? (c / 0x1F) : c), s .= Type(x) " "
	return [s, a, b, c]
}
h4(a, b, c) {
	s := ""
	if [(b - ("4"))][1] {
		try b := ((c . b) >= InStr("a1b2.5", b ""))
		loop 3 {
			loop (a is Integer) + 1 {
				x := ((b - a) - c), s .= Type(x) " "
				s .= r(!(a)) " "
				try a++
			}
			switch c {
			case 1.5:
				c++
				b *= c
				b -= (a * a)
			case id((-3)):
				a++
				a := ((b - 5) + (3 ? c : b))
			case 2, 3:
				x := ((c * c) . (c >= c)), s .= Type(x) " "
			default:
				a := ((c | (-3)) == (--a))
				try x := ((c . 2.0) + (a + b)), s .= Type(x) " "
				try x := (a ** (("2.5") . b)), s .= Type(x) " "
			}
			if (0 & (b != 0.25)) {
				try x := c, s .= Type(x) " "
				try a -= (a . a)
			}
		} until (b += b)
	}
	x := b, s .= Type(x) " "
	for v1 in [] {
		b := v1
		try {
			try b := ((b ?? 10) || (c || a))
			try c := -(c)
			if ((10 == 1.5) * (a + c)) {
				a .= (c ?? a)
			} else {
				c .= (b - b)
				a++
				s .= r(0) " "
			}
		} catch as err_ {
			s .= Type(err_) " "
			try b := +(StrLen(b ""))
			try {
				try c .= (a++)
			} catch as err_ {
				s .= Type(err_) " "
				c := ((100 . b) + (c--))
				c := (r(c) <= (a ^ 0))
			}
		} else {
			if (a < c)
				continue
			switch (a - c) {
			case 2, 3:
				c++
				x := ("4"), s .= Type(x) " "
				c := a
			case (0 && a):
				s .= r(((2 . c) || (c !== b))) " "
			case 1:
				b++
				try a := 0.25
			default:
				x := ((("2.5") = 7) <= (a * c)), s .= Type(x) " "
				s .= r(((c || c) . (a ?? a))) " "
				a := ((b ? 1 : b) ? (a = 0.25) : (c ? 0 : 3))
			}
			n3 := 0
			while n3++ < 3 && (c && a) {
				s .= r(((b && b) ? (b ? b : 0.25) : (7 ? 10 : a))) " "
				try c++
				b++
			}
		} finally {
			s .= "f "
			try b := (StrLen(1 "") ? (0x1F ^ b) : c)
		}
		if (c . b)
			continue
	}
	try {
		try a := ("2.5")
	} finally {
		s .= "F "
		try {
			x := (a := (c . 0.25)), s .= Type(x) " "
		} finally {
			s .= "F "
			try {
				x := InStr("a1b2.5", (a++) ""), s .= Type(x) " "
				b := ((c // a) != Mod(0, 3))
				s .= r(((7 && b) + (("4") ? 100 : c))) " "
			} catch as err_ {
				s .= Type(err_) " "
			} else {
				try b .= (b ? c : a)
				c++
			}
			loop 3 {
				x := add((c := c), 1), s .= Type(x) " "
				try c++
			}
		}
		try x := ((b = 5) - (b * b)), s .= Type(x) " "
		a := ((-3) && (b ?? b))
	}
	return [s, a, b, c]
}
h5(a, b, c) {
	s := ""
	c *= (a . b)
	x := ((a |= c) - (2 ? 0.25 : 0x1F)), s .= Type(x) " "
	a++
	if (b .= 0)
		throw ValueError("t", , a)
	return [s, a, b, c]
}
h6(a, b, c) {
	s := ""
	loop A_Index + 1 {
		for v2 in [1, "2", 3.5] {
			b := v2
			s .= r((c -= (c := b))) " "
			try a++
		}
		try a := ((b--) ? (c--) : (b += (-3)))
	} until b
	b++
	s .= r(((("4") = 1.5) . (a ? c : b))) " "
	try {
		n2 := 0
		while n2++ < 3 && SubStr(3 "", 2) {
			try {
				try a++
				c++
			} catch as err_ {
				s .= Type(err_) " "
			}
			if !(10) {
				try s .= r(InStr("a1b2.5", (a | a) "")) " "
			} else {
				try s .= r(+((b . ("2.5")))) " "
			}
			if ((2.0 - 1.5) ** (2.0 ? b : 2.0)) {
				a := ((c * 100) && (b ? a : 0))
				b := ((5 + 5) - (c ?? c))
				try x := (b + SubStr(c "", 2)), s .= Type(x) " "
			}
		}
	} catch as err_ {
		s .= Type(err_) " "
	} else {
		c .= (("2.5") . (""))
		x := ((a <= 100) + (1.5 == 0.25)), s .= Type(x) " "
		try s .= r(((2 . c) || (10 ? 0 : 10))) " "
	} finally {
		s .= "f "
		c++
		loop 3 {
			try {
				s .= r(((b // b) || (7 << a))) " "
				a -= (c != a)
			} catch as err_ {
				s .= Type(err_) " "
			} else {
				x := ((b |= ("4")) < (c // a)), s .= Type(x) " "
				b += !(c)
				s .= r((a . (a + a))) " "
			}
			a -= (c--)
		}
		b := (b ?? (c > 100))
	}
	return [s, a, b, c]
}
h7(a, b, c) {
	s := ""
	for v1 in [] {
		b := v1
		if ((a + ("x")) + r(a)) {
			c++
			loop 2 {
				try x := ((("2.5") ? b : b) ? (100 - ("x")) : (c = a)), s .= Type(x) " "
			}
			try c++
		} else {
			if (--a)
				continue
		}
		switch (c ? a : a) {
		case 1.5:
			try {
				try s .= r((c := (a . a))) " "
				try c += ("4")
				s .= r((-3)) " "
			} catch as err_ {
				s .= Type(err_) " "
			} else {
				s .= r((a .= (c ?? b))) " "
				a++
				try x := (b := SubStr(c "", 2)), s .= Type(x) " "
			} finally {
				s .= "f "
				s .= r((r((-3)) * (("2.5") || 0x1F))) " "
			}
			loop A_Index + 1 {
				try s .= r(((b * a) * (c |= a))) " "
				s .= r(((b -= ("2.5")) + (("") . c))) " "
			} until (c - a)
			loop 3 {
				s .= r((b . (a ^ c))) " "
				try b := (((-3) * c) * [c][1])
				x := (~(("x")) + !(7)), s .= Type(x) " "
			} until (b ^ a)
		case 1:
			if (a - id(b)) {
				try c := ((0x1F >>> 1.5) ? (0x1F < b) : (++a))
				b++
				a++
			} else {
				b -= (b |= 5)
			}
			for v3 in Map("k", 1) {
				a := v3
				try x := ((b * b) ? (c > (-3)) : (("2.5") - c)), s .= Type(x) " "
			}
		case 2, 3:
			loop (a is Integer) + 1 {
				s .= r(~((0x1F / c))) " "
				try c *= (a++)
				b := 5
			} until (c + 0)
			x := ((0 - a) = (1 !== a)), s .= Type(x) " "
			a++
		default:
			s .= r(((0 - 0.25) . 7)) " "
			n3 := 0
			while n3++ < 3 && c {
				x := ((0.25 + c) & (b++)), s .= Type(x) " "
			}
			try {
				x := (-(c) . ((-3) - 1)), s .= Type(x) " "
				x := (c *= (63 && 3)), s .= Type(x) " "
			} finally {
				s .= "F "
				c := b
				b := ((b // (-3)) + (b ? b : b))
			}
		}
	}
	if ((c . ("2.5")) * -(7)) {
		s .= r(((a - c) >= Mod(7, 3))) " "
		x := 3, s .= Type(x) " "
		try c++
	} else {
		try s .= r(-((c < b))) " "
	}
	try {
		loop (a is Integer) + 1 {
			try b := (b := (c == b))
			for v3 in [a, b] {
				c := v3
				b := ~((("4") ? b : 7))
			}
			loop (a is Integer) + 1 {
				c *= ~(a)
				s .= r(b) " "
				b *= (c * c)
			}
		}
		if (a := (b == c)) {
			try s .= r(a) " "
			if (c *= b)
				return a
		} else {
			if (-(a) . (("4") ? a : ("4"))) {
				b *= 2.0
				try x := ((b += 0) ? (c * ("")) : (b++)), s .= Type(x) " "
			} else {
				try s .= r(((c + 2) + b)) " "
				try c++
				try c++
			}
		}
		for v2 in [1, "2", 3.5] {
			b := v2
			if -((--a)) {
				try c := (b++)
				try x := (c ? (a .= (-3)) : (c + c)), s .= Type(x) " "
				s .= r(((("x") && ("2.5")) = (b || 0))) " "
			}
		} else {
			if ((a >>> c) ? (b |= c) : (a + (""))) {
				try c := c
				a++
			}
			try {
				s .= r(+((b - a))) " "
				try a := ((c . ("")) / a)
				c .= (a ? c : 1.5)
			} finally {
				s .= "F "
				b++
			}
			if (Integer(("")) <= (b && c)) {
				a .= (c + a)
			} else {
				try a++
			}
		}
	} catch as err_ {
		s .= Type(err_) " "
	}
	return [s, a, b, c]
}
h8(a, b, c) {
	s := ""
	try a *= (0.25 * a)
	s .= r(((a >= b) > (b - ("")))) " "
	try {
		if !(("x"))
			throw ValueError("t", , a)
	} finally {
		s .= "F "
		c := ((0 . 3) < (b // a))
		s .= "in finally "
		s .= r(((0.25 - c) * (0x1F // 3))) " "
	}
	return [s, a, b, c]
}
h9(a, b, c) {
	s := ""
	if (-(c) ? (b || c) : (a++)) {
		try {
			x := ((a + 0.25) * (7 || (""))), s .= Type(x) " "
			try s .= r(((c + a) || (b . b))) " "
			if (id(0.25) && (b + a)) {
				b *= (b . 5)
				s .= r(63) " "
				a -= (a . c)
			}
		} finally {
			s .= "F "
			try s .= r(((2.0 != a) ? ((-3) . 2.0) : (b >>> c))) " "
			if ((a--) || b) {
				s .= r(c) " "
				try c := ((b .= b) < (a - a))
				c++
			}
		}
		try a := ((++b) >= (10 >= ("2.5")))
		n2 := 0
		while n2++ < 3 && !(a) {
			if (c && b)
				break
			try a++
			if ([a][1] ? Max(c, 1) : (0x1F & 63)) {
				try c := (b || (a . a))
				x := c, s .= Type(x) " "
			}
		}
	} else {
		try b += (c | b)
		switch (a <= b) {
		case (a .= (-3)):
			try {
				s .= r(((c != b) ? a : (b *= b))) " "
			} catch as err_ {
				s .= Type(err_) " "
			} finally {
				s .= "f "
				try s .= r(!((a > c))) " "
				x := ((a / c) - (--c)), s .= Type(x) " "
			}
			s .= r(((a - a) || (c + c))) " "
			loop 2 {
				c := StrLen((a . c) "")
				x := (~((-3)) || (c >> c)), s .= Type(x) " "
			}
		case "4":
			if ((2 * 1.5) + (2 && a)) {
				try a := ((c + 1) + -(0))
				try c := (c := (a && ("2.5")))
			}
			c := ((b * a) - (1.5 ** 0.25))
			switch a {
			case "":
				s .= r(((b + a) !== b)) " "
				try x := (b + (5 ? a : c)), s .= Type(x) " "
				x := b, s .= Type(x) " "
			case 2, 3:
				try a++
				a++
				s .= r((c ?? (b ? b : a))) " "
			case (("2.5") // c):
				b .= (c - b)
				b -= ch(&a) . 1.5
				x := (!(0.25) > c), s .= Type(x) " "
			}
		case 2, 3:
			s .= r(-(2)) " "
			s .= r(((a . c) <= a)) " "
		default:
			if ([a][1] > a) {
				b -= (c >= c)
				c++
				s .= r(((c |= 3) !== (b - c))) " "
			} else {
				try c -= (a !== c)
				try c++
			}
			n3 := 0
			while n3++ < 3 && (a / ("")) {
				c++
			}
		}
	}
	try {
		if 2 {
			b .= (("2.5") >> a)
		} else {
			try x := 5, s .= Type(x) " "
			b := StrLen(b "")
			n3 := 0
			while n3++ < 3 && -(c) {
				try b++
				try x := (b := (1.5 + 10)), s .= Type(x) " "
			}
		}
	} catch as err_ {
		s .= Type(err_) " "
		try {
			try s .= r(((("") << 100) >= (0.25 ? 1.5 : ("4")))) " "
			try {
				x := a, s .= Type(x) " "
			} catch as err_ {
				s .= Type(err_) " "
				b++
			} finally {
				s .= "f "
				c -= (1 + a)
				try a -= (c ? a : c)
				a++
			}
		} finally {
			s .= "F "
			loop A_Index + 1 {
				c *= (("") + b)
				c := 3
				x := ((2.0 * c) && c), s .= Type(x) " "
			}
		}
		try s .= r(((a * b) // (b ? a : b))) " "
	} else {
		x := (a + (c ? c : 3)), s .= Type(x) " "
	}
	if (b += (--b)) {
		c -= (c *= 2)
	}
	return [s, a, b, c]
}
h10(a, b, c) {
	s := ""
	for v1 in [a, b] {
		a := v1
		try {
			c := c
			x := ((1.5 - a) || (b := c)), s .= Type(x) " "
			b++
		} catch as err_ {
			s .= Type(err_) " "
			try {
				try x := ((7 ? c : a) + (3 * a)), s .= Type(x) " "
			} catch as err_ {
				s .= Type(err_) " "
				x := (a := (2 / a)), s .= Type(x) " "
				try x := ((c - b) ? (a - ("x")) : (a + c)), s .= Type(x) " "
			}
			try {
				try s .= r([(a == 7)][1]) " "
			} catch as err_ {
				s .= Type(err_) " "
			} finally {
				s .= "f "
				try x := ((c >= ("x")) !== (--a)), s .= Type(x) " "
				s .= r(c) " "
			}
			try a := (c++)
		} finally {
			s .= "f "
			try x := ((c . ("2.5")) ^ (c * (""))), s .= Type(x) " "
			if ((b . c) | (b != 0)) {
				try b += (a . 3)
				s .= r(((2.0 >= ("")) || (a - c))) " "
				c .= (b && c)
			} else {
				x := (~(b) - (a / 2.0)), s .= Type(x) " "
			}
		}
		x := a, s .= Type(x) " "
		try x := (++a), s .= Type(x) " "
	}
	if b {
		try x := (a++), s .= Type(x) " "
		c++
	}
	s .= r((+(c) - ~(c))) " "
	x := ((c + 7) + (b ? a : 5)), s .= Type(x) " "
	loop 2 {
		try b += (2 - (-3))
		n2 := 0
		while n2++ < 3 && ("4") {
			try s .= r(!(((-3) != 0.25))) " "
			a := ((b * b) + (a += b))
			try {
				a -= -(b)
			} catch as err_ {
				s .= Type(err_) " "
			} finally {
				s .= "f "
				c .= (0.25 ? b : b)
				try x := (3 - (0.25 ? c : c)), s .= Type(x) " "
			}
		}
	} until (a ? c : c)
	return [s, a, b, c]
}
h11(a, b, c) {
	s := ""
	a := (c >= (3 - 5))
	if b {
		n2 := 0
		while n2++ < 3 && c {
			c += [5][1]
			try s .= r(((c + a) - (b - c))) " "
			if (3 . (c * ("x"))) {
				a++
				b := (c + (a <= 10))
			}
		}
		try {
			try s .= r(((b * ("")) ? (c++) : (++c))) " "
		} catch as err_ {
			s .= Type(err_) " "
			try s .= r((a .= (c + 2.0))) " "
			s .= r((b ?? a)) " "
			if [(b--)][1] {
				x := ((63 - 2) - (c >= 10)), s .= Type(x) " "
			}
		}
		loop A_Index + 1 {
			c++
		}
	} else {
		x := InStr("a1b2.5", (c ? 3 : 1.5) ""), s .= Type(x) " "
	}
	x := ((c !== 0x1F) - !(a)), s .= Type(x) " "
	n1 := 0
	while n1++ < 3 && (++b) {
		a++
	}
	n1 := 0
	while n1++ < 3 && (3 ** c) {
		try x := b, s .= Type(x) " "
	}
	return [s, a, b, c]
}
h12(a, b, c) {
	s := ""
	c .= (2 // a)
	if ((c * ("4")) . b) {
		b++
		x := (c := Max(7, 1)), s .= Type(x) " "
		loop 3 {
			c -= (c >= b)
		}
	} else {
		try {
			try {
				s .= r((("x") ** c)) " "
				try x := !((a + b)), s .= Type(x) " "
				c += (0 . a)
			} catch as err_ {
				s .= Type(err_) " "
				a := ((0.25 ? 0.25 : 100) + (c . c))
				try b := r([100][1])
			}
		} catch as err_ {
			s .= Type(err_) " "
			a += (("") * ("2.5"))
			x := (7 >= (b . c)), s .= Type(x) " "
			b := c
		}
		try x := !((c ? b : (""))), s .= Type(x) " "
		try {
			try a += (0.25 . c)
		} finally {
			s .= "F "
			for v3 in [1, "2", 3.5] {
				b := v3
				a -= -(a)
				try c++
			} else {
				x := (c .= (c - a)), s .= Type(x) " "
			}
			s .= "in finally "
		}
	}
	loop 3 {
		x := (a := 2), s .= Type(x) " "
		if (++b) {
			try {
				s .= r(((3 ? 0.25 : a) < (++c))) " "
				s .= r((a ?? (b ?? b))) " "
				try b++
			} finally {
				s .= "F "
				c := ((-3) + (0x1F - (-3)))
				a := (a--)
			}
		} else {
			s .= r(((2 . a) <= ("x"))) " "
			x := ((7 ? 0.25 : 5) - 2), s .= Type(x) " "
		}
	}
	return [s, a, b, c]
}
h13(a, b, c) {
	s := ""
	try c++
	n1 := 0
	while n1++ < 3 && (c - 7) {
		try s .= r((b * c)) " "
	}
	if (--b)
		return a
	try x := ((c - a) != (++c)), s .= Type(x) " "
	return [s, a, b, c]
}
h14(a, b, c) {
	s := ""
	s .= r((a |= ch(&a) . b)) " "
	x := ((b |= a) == (b += c)), s .= Type(x) " "
	a++
	return [s, a, b, c]
}
h15(a, b, c) {
	s := ""
	loop 3 {
		if ((a . a) + (b > a)) {
			n3 := 0
			while n3++ < 3 && (b ?? b) {
				c += (--a)
				try c++
				x := ((b + a) * (c ?? a)), s .= Type(x) " "
			}
		} else {
			s .= r(((b++) << -(c))) " "
			b++
			s .= r(c) " "
		}
	}
	b := (0.25 ** (a - a))
	try b++
	return [s, a, b, c]
}
u("0a", () => h0(1, 2, 3)), u("0b", () => h0(-7, 3, 0)), u("0c", () => h0(2.5, 4, "3")), u("0d", () => h0("6", 1.5, 2)), u("0e", () => h0(0.5, -1.5, 8.0)), u("0f", () => h0("ab", 5, "")), u("0g", () => h0(9223372036854775807, 2, 62))
u("1a", () => h1(1, 2, 3)), u("1b", () => h1(-7, 3, 0)), u("1c", () => h1(2.5, 4, "3")), u("1d", () => h1("6", 1.5, 2)), u("1e", () => h1(0.5, -1.5, 8.0)), u("1f", () => h1("ab", 5, "")), u("1g", () => h1(9223372036854775807, 2, 62))
u("2a", () => h2(1, 2, 3)), u("2b", () => h2(-7, 3, 0)), u("2c", () => h2(2.5, 4, "3")), u("2d", () => h2("6", 1.5, 2)), u("2e", () => h2(0.5, -1.5, 8.0)), u("2f", () => h2("ab", 5, "")), u("2g", () => h2(9223372036854775807, 2, 62))
u("3a", () => h3(1, 2, 3)), u("3b", () => h3(-7, 3, 0)), u("3c", () => h3(2.5, 4, "3")), u("3d", () => h3("6", 1.5, 2)), u("3e", () => h3(0.5, -1.5, 8.0)), u("3f", () => h3("ab", 5, "")), u("3g", () => h3(9223372036854775807, 2, 62))
u("4a", () => h4(1, 2, 3)), u("4b", () => h4(-7, 3, 0)), u("4c", () => h4(2.5, 4, "3")), u("4d", () => h4("6", 1.5, 2)), u("4e", () => h4(0.5, -1.5, 8.0)), u("4f", () => h4("ab", 5, "")), u("4g", () => h4(9223372036854775807, 2, 62))
u("5a", () => h5(1, 2, 3)), u("5b", () => h5(-7, 3, 0)), u("5c", () => h5(2.5, 4, "3")), u("5d", () => h5("6", 1.5, 2)), u("5e", () => h5(0.5, -1.5, 8.0)), u("5f", () => h5("ab", 5, "")), u("5g", () => h5(9223372036854775807, 2, 62))
u("6a", () => h6(1, 2, 3)), u("6b", () => h6(-7, 3, 0)), u("6c", () => h6(2.5, 4, "3")), u("6d", () => h6("6", 1.5, 2)), u("6e", () => h6(0.5, -1.5, 8.0)), u("6f", () => h6("ab", 5, "")), u("6g", () => h6(9223372036854775807, 2, 62))
u("7a", () => h7(1, 2, 3)), u("7b", () => h7(-7, 3, 0)), u("7c", () => h7(2.5, 4, "3")), u("7d", () => h7("6", 1.5, 2)), u("7e", () => h7(0.5, -1.5, 8.0)), u("7f", () => h7("ab", 5, "")), u("7g", () => h7(9223372036854775807, 2, 62))
u("8a", () => h8(1, 2, 3)), u("8b", () => h8(-7, 3, 0)), u("8c", () => h8(2.5, 4, "3")), u("8d", () => h8("6", 1.5, 2)), u("8e", () => h8(0.5, -1.5, 8.0)), u("8f", () => h8("ab", 5, "")), u("8g", () => h8(9223372036854775807, 2, 62))
u("9a", () => h9(1, 2, 3)), u("9b", () => h9(-7, 3, 0)), u("9c", () => h9(2.5, 4, "3")), u("9d", () => h9("6", 1.5, 2)), u("9e", () => h9(0.5, -1.5, 8.0)), u("9f", () => h9("ab", 5, "")), u("9g", () => h9(9223372036854775807, 2, 62))
u("10a", () => h10(1, 2, 3)), u("10b", () => h10(-7, 3, 0)), u("10c", () => h10(2.5, 4, "3")), u("10d", () => h10("6", 1.5, 2)), u("10e", () => h10(0.5, -1.5, 8.0)), u("10f", () => h10("ab", 5, "")), u("10g", () => h10(9223372036854775807, 2, 62))
u("11a", () => h11(1, 2, 3)), u("11b", () => h11(-7, 3, 0)), u("11c", () => h11(2.5, 4, "3")), u("11d", () => h11("6", 1.5, 2)), u("11e", () => h11(0.5, -1.5, 8.0)), u("11f", () => h11("ab", 5, "")), u("11g", () => h11(9223372036854775807, 2, 62))
u("12a", () => h12(1, 2, 3)), u("12b", () => h12(-7, 3, 0)), u("12c", () => h12(2.5, 4, "3")), u("12d", () => h12("6", 1.5, 2)), u("12e", () => h12(0.5, -1.5, 8.0)), u("12f", () => h12("ab", 5, "")), u("12g", () => h12(9223372036854775807, 2, 62))
u("13a", () => h13(1, 2, 3)), u("13b", () => h13(-7, 3, 0)), u("13c", () => h13(2.5, 4, "3")), u("13d", () => h13("6", 1.5, 2)), u("13e", () => h13(0.5, -1.5, 8.0)), u("13f", () => h13("ab", 5, "")), u("13g", () => h13(9223372036854775807, 2, 62))
u("14a", () => h14(1, 2, 3)), u("14b", () => h14(-7, 3, 0)), u("14c", () => h14(2.5, 4, "3")), u("14d", () => h14("6", 1.5, 2)), u("14e", () => h14(0.5, -1.5, 8.0)), u("14f", () => h14("ab", 5, "")), u("14g", () => h14(9223372036854775807, 2, 62))
u("15a", () => h15(1, 2, 3)), u("15b", () => h15(-7, 3, 0)), u("15c", () => h15(2.5, 4, "3")), u("15d", () => h15("6", 1.5, 2)), u("15e", () => h15(0.5, -1.5, 8.0)), u("15f", () => h15("ab", 5, "")), u("15g", () => h15(9223372036854775807, 2, 62))
#SingleInstance Off
