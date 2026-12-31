; Longer functions of the kind which are worth compiling: hashing, sorting, matrices, parsing, dynamic programming.
#Include _cmp.ahk
crc32(s) {
	static tab := makeTab()
	c := 0xFFFFFFFF
	loop parse s
		c := tab[((c ^ Ord(A_LoopField)) & 0xFF) + 1] ^ (c >> 8)
	return Format("{:08x}", c ^ 0xFFFFFFFF)
}
makeTab() {
	a := []
	loop 256 {
		c := A_Index - 1
		loop 8
			c := c & 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1
		a.Push(c)
	}
	return a
}
p("crc32", [crc32("123456789"), crc32("")])
adler(s) {
	a := 1, b := 0
	loop StrLen(s)
		a := Mod(a + Ord(SubStr(s, A_Index, 1)), 65521), b := Mod(b + a, 65521)
	return b << 16 | a
}
p("adler", adler("Wikipedia"))
matmul(a, b) {
	n := a.Length, m := b[1].Length, c := []
	loop n {
		i := A_Index, row := []
		loop m {
			j := A_Index, s := 0
			for k, v in a[i]
				s += v * b[k][j]
			row.Push(s)
		}
		c.Push(row)
	}
	return c
}
p("matmul", matmul([[1, 2], [3, 4.5]], [["5", 6], [7, 8]]))
lev(a, b) {
	prev := []
	loop StrLen(b) + 1
		prev.Push(A_Index - 1)
	loop parse a {
		ca := A_LoopField, cur := [A_Index]
		loop parse b {
			cost := ca == A_LoopField ? 0 : 1
			cur.Push(Min(cur[A_Index] + 1, prev[A_Index + 1] + 1, prev[A_Index] + cost))
		}
		prev := cur
	}
	return prev[prev.Length]
}
p("lev", [lev("kitten", "sitting"), lev("", "abc"), lev("same", "same")])
heap(a) {
	n := a.Length, i := n // 2
	while i >= 1
		sift(a, i--, n)
	while n > 1 {
		t_ := a[1], a[1] := a[n], a[n] := t_
		sift(a, 1, --n)
	}
	return a
}
sift(a, i, n) {
	v := a[i]
	while (c := i * 2) <= n {
		if c < n && a[c + 1] > a[c]
			c++
		if v >= a[c]
			break
		a[i] := a[c], i := c
	}
	a[i] := v
}
rnd(n) {
	x := 42, a := []
	loop n
		x := Mod(x * 1103515245 + 12345, 2147483648), a.Push(Mod(x, 1000))
	return a
}
p("heap", heap(rnd(40)))
calc(s) {
	pos := 1
	expr() {
		v := term()
		while (c := SubStr(s, pos, 1)) = "+" || c = "-" {
			pos++
			w := term()
			v := c = "+" ? v + w : v - w
		}
		return v
	}
	term() {
		v := fact()
		while (c := SubStr(s, pos, 1)) = "*" || c = "/" {
			pos++
			w := fact()
			v := c = "*" ? v * w : v / w
		}
		return v
	}
	fact() {
		if SubStr(s, pos, 1) = "(" {
			pos++, v := expr(), pos++
			return v
		}
		RegExMatch(s, "\d+(\.\d+)?", &m, pos)
		pos += m.Len
		return m[0] + 0
	}
	return expr()
}
p("calc", [calc("1+2*3"), calc("(1+2)*3-4/2"), calc("2*(3+(4-1))*1.5")])
primes(n) {
	res := "", i := 2, c := 0
	while c < n {
		ok := true, d := 2
		while d * d <= i {
			if !Mod(i, d++) {
				ok := false
				break
			}
		}
		if ok
			res .= i " ", c++
		i++
	}
	return res
}
p("primes", primes(15))
b64(s) {
	static chars := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	res := "", i := 1, len := StrLen(s)
	while i <= len {
		n := 0
		loop 3
			n := n << 8 | (i + A_Index - 1 <= len ? Ord(SubStr(s, i + A_Index - 1, 1)) : 0)
		loop 4
			res .= i + A_Index - 2 > len ? "=" : SubStr(chars, (n >> (24 - A_Index * 6) & 63) + 1, 1)
		i += 3
	}
	return res
}
p("b64", [b64("Man"), b64("Ma"), b64("M"), b64("hello world")])
knap(w, items) {
	dp := []
	loop w + 1
		dp.Push(0)
	for it in items {
		i := w
		while i >= it.w {
			dp[i + 1] := Max(dp[i + 1], dp[i + 1 - it.w] + it.v)
			i--
		}
	}
	return dp[w + 1]
}
p("knap", knap(10, [{w: 5, v: 10}, {w: 4, v: 40}, {w: 6, v: 30}, {w: 3, v: 50.5}]))
queens(n, row := 1, cols := 0, d1 := 0, d2 := 0) {
	if row > n
		return 1
	c := 0
	loop n {
		b := 1 << A_Index - 1
		if cols & b || d1 & (1 << row + A_Index) || d2 & (1 << row - A_Index + n)
			continue
		c += queens(n, row + 1, cols | b, d1 | 1 << row + A_Index, d2 | 1 << row - A_Index + n)
	}
	return c
}
p("queens", queens(6))
integrate(f, a, b, n) {
	h := (b - a) / n, s := 0.5 * (f(a) + f(b))
	loop n - 1
		s += f(a + A_Index * h)
	return s * h
}
p("integrate", [integrate(x => x * x, 0, 3, 100), integrate(Sin, 0, 1.0, 50)])
json(v, ind := "") {
	if v is Array {
		s := ""
		for x in v
			s .= (s = "" ? "" : ",") json(x)
		return "[" s "]"
	} else if v is Map {
		s := ""
		for k, x in v
			s .= (s = "" ? "" : ",") '"' k '":' json(x)
		return "{" s "}"
	}
	return v is Number ? v : '"' StrReplace(v, '"', '\"') '"'
}
p("json", json([1, 2.5, "a`"b", Map("k", [], "z", Map(1, "x"))]))
bf(prog) {
	tape := [0], ptr := 1, ip := 1, out_ := "", len := StrLen(prog)
	while ip <= len {
		switch SubStr(prog, ip, 1) {
		case ">": ptr++
			if ptr > tape.Length
				tape.Push(0)
		case "<": ptr--
		case "+": tape[ptr] := tape[ptr] + 1 & 255
		case "-": tape[ptr] := tape[ptr] - 1 & 255
		case ".": out_ .= Chr(tape[ptr])
		case "[":
			if !tape[ptr] {
				d := 1
				while d
					d += (c := SubStr(prog, ++ip, 1)) = "[" ? 1 : c = "]" ? -1 : 0
			}
		case "]":
			if tape[ptr] {
				d := 1
				while d
					d -= (c := SubStr(prog, --ip, 1)) = "[" ? 1 : c = "]" ? -1 : 0
			}
		}
		ip++
	}
	return out_
}
p("bf", bf("++++++++[>++++++++<-]>+.+.+.<++[>+++++<-]>--."))
#SingleInstance Off
