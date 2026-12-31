# Compares native code with the interpreter on pseudo-random scripts.
#   python tests\native\fuzz.py [--seed n] [--count n] [--bits 64,32] [--jobs n] [--exe dir] [--out dir] [--no-reduce]
#       writes <count> scripts of 24 functions each, runs them interpreted and compiled and compares output and exit code.
#       Functions which differ are reduced to a few lines and printed; exit code 1.
#   python tests\native\fuzz.py --quick          a fixed set of scripts, in less than a minute
#   python tests\native\fuzz.py script.ahk ...   compares these scripts instead
# The scripts are kept in --out (default %TEMP%\ahk-native-fuzz) if they fail: f<seed>.ahk, r<seed>_<function>.ahk (reduced).
# Needs bin\AutoHotkey{64,32}.exe and tools\clang (see Compiler\Native\clang\build-clang.ps1).
import argparse, concurrent.futures, difflib, os, random, re, shutil, subprocess, sys, tempfile, time

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
FUNCS = 24
WORKERS = 6

# ---------------------------------------------------------------- scripts

HELP = r'''#Requires AutoHotkey v2.0
#NoTrayIcon
#SingleInstance Off
#Warn All, Off
OnError(onErr)
ignore := false, live := 0, notes := "", depth_ := 0
onErr(e, mode) {
	global notes
	if ignore && StrLen(notes) < 4000 {
		notes .= " {" mode ":" err(e) "}"
		return -1
	}
	FileAppend("UNHANDLED " mode " " err(e) "`n", "*")
	ExitApp 3
}
class K { ; Counts how many objects exist, and notes when they are deleted.
	__New(n := 0) {
		global live += 1
		this.n := n
	}
	__Delete() {
		global live -= 1
		global notes .= " -" (this.n is Object ? "K" : SubStr(this.n, 1, 9))
	}
	v => this.n
	pv {
		get => this.n
		set => this.n := value is Object ? 1 : value
	}
	__Item[i := 1] {
		get => i
		set => this.n := i
	}
	add(x := 1) => this.n + x
	me() => this
}
r(v?, d := 0) {
	if !IsSet(v)
		return "<unset>"
	if v is Integer
		return "" v
	if v is Float
		return "f" v
	if v is String
		return '"' (StrLen(v) > 60 ? SubStr(v, 1, 40) ".." StrLen(v) : v) '"'
	if v is Error
		return err(v)
	if d > 2
		return "<" Type(v) ">"
	s := ""
	if v is Array {
		loop Min(v.Length, 12) {
			x := v.Has(A_Index) ? v[A_Index] : unset
			s .= " " r(x?, d + 1)
		}
		return "[" v.Length s "]"
	}
	if v is Map {
		for n, x in v
			s .= " " r(n, d + 1) ":" r(x?, d + 1)
		return "Map(" s ")"
	}
	if v is K
		return "K(" r(v.n, d + 1) ")"
	if v is P1
		return Type(v) "(" r(v.HasProp("a") ? v.a : "none", d + 1) r(v.HasProp("t") ? v.t : "none", d + 1) ObjOwnPropCount(v) ")"
	if Type(v) = "Object" {
		for n, x in v.OwnProps()
			s .= " " n ":" r(x?, d + 1)
		return "{" s "}"
	}
	return "<" Type(v) ">"
}
err(e) => e is Error ? "!" Type(e) "|" SubStr(StrReplace(e.Message, "`n", " "), 1, 80) "|" (e.Extra is String || e.Extra is Number ? SubStr(e.Extra, 1, 40) : Type(e.Extra)) "~" e.What "@" e.Line : "!" r(e)
big(v*) {
	global depth_
	for x in v
		if IsSet(x) && (x is String && StrLen(x) > 3000 || x is Array && x.Length > 200)
			return true
	return ++depth_ > 3000
}
changed := false
u(label, fn) {
	global changed
	if changed
		resetProtos(), changed := false
	global notes := "", ignore := false, live := 0, depth_ := 0, g1 := 1, g2 := "g"
	try
		v := r(fn())
	catch Any as e
		v := err(e)
	FileAppend(label ": " v " " r(g1?) r(g2?) " " live notes "`n", "*"), e := unset
	if changed
		resetProtos(), changed := false
	notes := "", ignore := true, live := 0, depth_ := 0, g1 := 1, g2 := "g"
	try
		v := r(fn())
	catch Any as e
		v := "caught " err(e)
	ignore := false
	FileAppend(label "i: " v " " r(g1?) r(g2?) " " live notes "`n", "*")
}
id(x) => x
add(x, y) => x + y
opt(x?, y?) => IsSet(x) ? IsSet(y) ? x . y : x : y ?? "none"
none(x?) {
}
big1(x) => x . "`n" x . x
inc(&v, n := 1) => v := v is Number ? v + n : n
cat(&v, t) {
	v .= t
	return v
}
unsetIt(&v) {
	v := unset
}
swap(&v, &w) {
	t := v, v := w, w := t
}
setg(v) {
	global g1 := v, g2 .= "."
	return g1
}
note(v) {
	global notes .= " " SubStr(v is Object ? Type(v) : v, 1, 9)
	return v
}
cnt(v*) => v.Length
twice(f) => f() . f()
inc2(&v) => inc(&v) . inc(&v, 2)
opt2(a, &o?, *) {
	had := IsSet(o)
	o := a
	return had
}
refTo(&v) => &v
keep(v) { ; Returns what the previous call got.
	static last := ""
	was := last, last := v is Object ? Type(v) : v
	return was
}
first(a, *) => a
class P1 {
	a := 1, t := "text of P1"
	static sv := 3
	__New(p := 0) {
		if p
			this.a := p
	}
	m(x := 0) => "m" (x is Object ? "" : x)
	pr {
		get => this.t
		set => this.t := value is Object ? "o" : value "!"
	}
	__Item[i] {
		get => i is Object ? 0 : i "i"
		set => this.t := "item"
	}
	me() => this
}
class P2 extends P1 {
	b := 2
	m(x := 0) => super.m(x) "2"
	n(x := 0) => this.a
}
protos := []
for c_ in [P1, P2]
	for n_ in c_.Prototype.OwnProps()
		protos.Push([c_.Prototype, n_, c_.Prototype.GetOwnPropDesc(n_)])
resetProtos() {
	for p in [P1.Prototype, P2.Prototype] {
		names := []
		for n in p.OwnProps()
			names.Push(n)
		for n in names
			if n != "__Class"
				p.DeleteProp(n)
	}
	for x in protos
		x[1].DefineProp(x[2], x[3])
	P2.Prototype.base := P1.Prototype, P1.sv := 3
}
chg(what, o, v := 0) { ; Changes classes and objects
	global g1, changed := true
	n := what is Integer ? Mod(Abs(what), 18) : 17
	p := P1.Prototype
	switch n {
	case 0: p.DefineProp("m", {call: (this, x := 0) => "new" (v is Object ? "" : v)})
	case 1: o.DefineProp("a", {get: (this) => 5})
	case 2: o.DefineProp("a", {value: v})
	case 3: o.DeleteProp("a")
	case 4: o.base := P2.Prototype
	case 5: o.base := P1.Prototype
	case 6: P2.Prototype.DeleteProp("m")
	case 7: p.DefineProp("a", {get: (this) => "pa", set: (this, value) => g1 := value})
	case 8: p.a := v
	case 9: p.DefineProp("__Get", {call: (this, n, *) => "get" n})
	case 10: p.DefineProp("__Set", {call: (this, n, ps, value) => g1 := n})
	case 11: p.DefineProp("__Call", {call: (this, n, ps) => "call" n ps.Length})
	case 12: P2.Prototype.base := {base: Object.Prototype, m: (this, x := 0) => "x"}
	case 13: o.DefineProp("m", {call: (this, x := 0) => "own"})
	case 14: o.DefineProp("pr", {set: (this, value) => this.a := value})
	case 15: p.DefineProp("pr", {get: (this) => this.a})
	case 16: o.a := K(v), o.t := [v, v]
	case 17: P1.sv := v, o.t := "t" (v is Object ? "" : v)
	}
	return n
}
fact(n) => n <= 1 ? 1 : n * fact(n - 1)
'''
ARGS = ['1, 2, 3', '-7, 3, 0', '2.5, 4, "3"', '"6", 1.5, 2', '"ab", 5, ""', '9223372036854775807, 2, 62', '[1, 2], "k", K(1)', 'K(2), K("z"), 0.5']

class Gen:
	def __init__(self, rnd):
		self.r, self.small, self.leaves, self.classes, self.builtins, self.safe = rnd, False, [], False, False, False

	def pick(self, *a): return self.r.choice(a)

	def lit(self):
		return self.r.choice(['0', '1', '2', '7', '(-3)', '1.5', '0.25', '10', '0x1F', '100', '3', '5', '2.0', '63', '("4")', '("2.5")', '("")', '("x")', '(-1)', '("long string for the heap")'])

	def var(self): return self.r.choice(self.vars)

	def e(self, d):
		R, e = self.r, self.e
		if d <= 0 or R.random() < .15:
			return self.pick(*self.leaves) if self.leaves and R.random() < .4 else self.var() if R.random() < .7 else self.lit()
		k = R.random()
		if self.classes and R.random() < .35: # Members of objects whose classes change
			o = self.pick('o1', 'o2', 'o1', 'P1()', self.var())
			return self.pick('$.a', '$.a', '$.t', '$.m(%s)' % e(d - 1), '$.m()', '$.n(1)', '$.pr', '($.pr := %s)' % e(d - 1), '($.a := %s)' % e(d - 1), '($.a += %s)' % e(d - 1), '($.t .= %s)' % e(0), '$.new', '($.new := %s)' % e(d - 1)
				, '(HasProp($, "a") ? $.a : %s)' % self.lit(), '$.me().a', '$.me().m(%s)' % e(0), '$.%%"%s"%%' % self.pick('a', 't', 'm', 'pr'), '$[%s]' % e(d - 1), '($[%s] := %s)' % (e(0), e(d - 1)), 'P1.sv', '(P1.sv := %s)' % e(d - 1), 'ObjOwnPropCount($)', '$.HasOwnProp("a")'
				, '($.a . chg(%d, $, %s) . $.a)' % (R.randrange(18), e(0)), 'cnt($.t, chg(%d, $, %s), $.t)' % (R.randrange(18), e(0)), 'keep($.t)', '($.t . keep($.a) . $.t)', '($ is P2)', 'ObjGetBase($).__Class', '%"P1"%(%s).a' .replace('%s', e(0)), '($.a++)', '(--$.a)', 'chg(%d, $, %s)' % (R.randrange(18), e(d - 1))).replace('$', o)
		if self.builtins and R.random() < .35: # Built-in functions with any parameters: compiled code handles the usual ones itself
			f = self.pick('Abs', 'Floor', 'Ceil', 'Round', 'Sqrt', 'Sin', 'Cos', 'ATan', 'ASin', 'Exp', 'Log', 'Ln', 'IsInteger', 'IsNumber', 'IsFloat', 'IsObject', 'StrLen', 'Ord', 'Chr', 'Trim', 'LTrim', 'RTrim', 'StrUpper', 'StrLower', 'Integer', 'Float', 'Number', 'String')
			n = lambda: self.pick('0', '1', '2', '3', '(-1)', '(-2)', '"1"', '1.5', '10', '100', e(d - 1))
			a, b = e(d - 1), e(d - 1)
			return self.pick('%s(%s)' % (f, a), '%s(%s)' % (f, a), '%s(%s)' % (f, b), 'SubStr(%s, %s)' % (a, n()), 'SubStr(%s, %s, %s)' % (a, n(), n()), 'SubStr(%s, %s, %s)' % (a, n(), n()), 'Round(%s, %s)' % (a, n()), 'Mod(%s, %s)' % (a, b), 'Min(%s, %s)' % (a, b), 'Max(%s, %s, %s)' % (a, b, n())
				, 'InStr(%s, %s)' % (a, b), 'InStr(%s, %s, %s)' % (a, b, self.pick('0', '1', '"On"')), 'InStr(%s, "a", , %s)' % (a, n()), 'InStr(%s, "2", 1, %s, %s)' % (a, n(), n()), '%s(%s, %s)' % (self.pick('Trim', 'LTrim', 'RTrim'), a, self.pick('" "', '"1"', '"wxy"', '5', e(0)))
				, 'StrReplace(%s, %s)' % (a, self.pick('"a"', '"1"', '1', e(0))), 'StrReplace(%s, %s, %s)' % (a, self.pick('"h"', '"2"', e(0)), self.pick('"zz"', '7', e(0))), 'StrReplace(%s, "H", "-", %s)' % (a, self.pick('0', '1')), 'StrSplit(%s, %s).Length' % (a, self.pick('"a"', '"."', '["a", "2"]', e(0))), 'StrSplit(%s)' % a, 'StrSplit(%s, "2", "1")' % a
				, 'NumPut("%s", %s, bf%s)' % (self.pick('int', 'char', 'uchar', 'double', 'float', 'short', 'int64', 'uint'), a, self.pick('', ', 4', ', ' + self.pick('0', '1', '9', '13', '20', '"1"', '1.5', '"x"'))), 'NumGet(bf, %s"%s")' % (self.pick('', '4, ', self.pick('0', '1', '9', '13', '20', '"1"', '1.5', '"x"') + ', '), self.pick('int', 'char', 'uchar', 'double', 'float', 'ushort', 'int64', 'uint', 'ptr'))
				, '(SubStr(%s, 2, 3) = %s)' % (a, self.pick('"hy"', '""', b)), '(SubStr(%s, 1, 2) == %s)' % (a, b), '(SubStr(%s, 2) . SubStr(%s, 1, 1))' % (a, b), 'Trim(SubStr(%s, 2))' % a, 'StrLen(Trim(%s))' % a, 'Ord(SubStr(%s, 2, 1))' % a, 'keep(SubStr(%s, 2, 5))' % a, 'first(%s, %s)' % (a, b)
				, '%%"%s"%%(%s)' % (f, a), '(fv := %s, fv(%s))' % (f, a), 'RegExReplace(%s, "\\d", "#")' % a, 'Format("{1}-{1}", %s)' % a, 'StrCompare(%s, %s)' % (a, b), 'VerCompare(1, %s)' % self.pick('1', '"2"')).replace('NumPut(', '0 * NumPut(')
		if self.small: # Mainly arithmetic, for w<n>() and methods
			k *= .6
		elif k > .93 and R.random() < .6: # Calls with arguments of various types, for which several versions are generated
			return self.pick('w%d(%s)' % (R.randrange(WORKERS), e(d - 1)), 'w%d(%s, %s)' % (R.randrange(WORKERS), e(d - 1), e(d - 1)), 'w%d(%s, 2.5, %s)' % (R.randrange(WORKERS), self.lit(), e(d - 1))
				, 'Cl(%s).m%d(%s)' % (e(d - 1), R.randrange(3), e(d - 1)), 'Dl(%s).m%d(%s)' % (self.lit(), R.randrange(3), e(d - 1)), 'Cl.s(%s)' % e(d - 1), 'Dl(%s).pr' % e(d - 1), '(Dl(%s).pr := %s)' % (self.lit(), e(d - 1)))
		if k < .44:
			x = R.random()
			if x < .40: op = self.pick('+', '-', '*')
			elif x < .56: op = self.pick('<', '>', '<=', '>=', '=', '==', '!=', '!==')
			elif x < .64: op = self.pick('&', '|', '^', '<<', '>>', '>>>')
			elif x < .70: op = self.pick('/', '//', '**')
			elif x < .86: op = '.'
			else: op = self.pick('&&', '||')
			return '(%s %s %s)' % (e(d - 1), op, e(d - 1))
		if k < .49: return self.pick('-', '!', '+', '~') + '(' + e(d - 1) + ')'
		if k < .57: return '(%s ? %s : %s)' % (e(d - 1), e(d - 1), e(d - 1))
		if k < .66:
			op = self.pick(':=', ':=', ':=', '+=', '-=', '*=', '.=', '|=', '//=')
			return '(%s %s %s)' % (self.lval(d), op, e(d - 1))
		if k < .70:
			v = self.lval(0); return '(' + self.pick('++' + v, v + '++', '--' + v, v + '--') + ')'
		if k < .77: # Values which may be unset
			v, x, y = self.var(), e(d - 1), e(d - 1)
			
			return self.pick('(%s ?? %s)' % (v, x), 'IsSet(%s)' % v, '(%s := %s ?? %s)' % (self.wvar(), v, x), 'opt(%s?, %s)' % (v, y), 'opt(%s, %s?)' % (y, v)
				, 'opt(%s?)' % v, 'cnt(%s?, (%s := unset))' % (v, self.wvar())
				, 'cnt(%s ? %s? : %s)' % (y, v, e(0)), 'cnt((%s := %s?))' % (self.wvar(), v), 'none(%s)' % y, '[%s?, %s].Length' % (v, x))
		if k < .84: # Objects
			return self.pick('ob.p', 'ar[1]', 'ar.Length', '[%s, %s]' % (e(d - 1), e(d - 1)), 'K(%s)' % e(d - 1), 'K(%s).n' % e(d - 1), 'ob.k.add(%s)' % e(d - 1), '(ob.p := %s)' % e(d - 1), '(ob.p += %s)' % e(d - 1)
				, '(ob.p .= %s)' % e(d - 1), 'ob.%%%s%%' % self.pick('"p"', '("p" "")', self.var()), 'ar[%s]' % e(d - 1), '(ar[%s] := %s)' % (self.pick('1', '2', e(d - 1)), e(d - 1)), 'mp["k"]', 'mp.Get(%s, %s)' % (e(d - 1), e(d - 1))
				, '(mp["k"] := %s)' % e(d - 1), 'ob.k.me().v', '(ob.k.pv := %s)' % e(d - 1), '(%s is %s)' % (e(d - 1), self.pick('Integer', 'Number', 'String', 'K', 'Array')), '{p: %s}.p' % e(d - 1), '(ob.p++)', '(--ob.p)', '(ar[1] += %s)' % e(d - 1)
				, 'ar.Push(%s)' % e(d - 1), 'ar.Pop()', '(ar := %s)' % e(d - 1), '(ob := %s)' % e(d - 1), '%s.n' % self.var(), 'ar[cnt(ar*)]')
		if k < .90: # References
			return self.pick('inc(&$)', 'inc(&$, ' + e(d - 1) + ')', 'cat(&$, ' + e(d - 1) + ')', 'cnt(unsetIt(&$))', 'swap(&$, &' + self.wvar() + ')', 'inc2(&$)', 'opt2(%s, &$)' % e(d - 1), 'opt2(%s)' % e(d - 1), '(%refTo(&$)% := ' + e(d - 1) + ')', '%refTo(&$)%', '(RegExMatch(' + e(d - 1) + ', "(\\d)", &$) ? $[1] : 0)', '(' + self.lit() + ' . inc(&$))').replace('$', self.wvar())
		if k < .925 and self.closures: return self.pick('twice(() => %s)' % e(d - 1), 'fn1(%s)' % e(d - 1), '((p1) => p1 . %s)(%s)' % (e(d - 1), e(d - 1)), 'nested(%s)' % e(d - 1))
		if k < .945: return '(%s, %s)' % (e(d - 1), e(d - 1))
		return self.pick('StrLen(%s)', 'Abs(%s)', 'Max(%s, 1)', 'Mod(%s, 3)', 'id(%s)', 'add(%s, 1)', '[%s][1]', 'Round(%s)', 'InStr("a1b2.5", %s)', 'SubStr(%s, 2)', 'Integer(%s)', 'Type(%s)', 'setg(%s)', 'note(%s)', 'note(%s)'
			, 'fact(Min(5, %s))', 'big1(SubStr(%s, 1, 9))', '(%s ~= "\\d")', 'String(%s)', 'A_Index . %s', 'self_(%s)', 'Format("{:s}", %s)', 'Chr(65 + Mod(%s, 20))') % e(d - 1)

	def wvar(self): return self.r.choice(self.wvars)

	def lval(self, d):
		if d and self.r.random() < .08: return '(%s ? %s : %s)' % (self.e(d - 1), self.wvar(), self.wvar())
		if self.dyn and self.r.random() < .1: return '%"' + self.r.choice('abcxyz') + '"%'
		return self.wvar()

	def simple(self):
		R, e, k = self.r, self.e, self.r.random()
		if k < .34: s = '%s := %s' % (self.lval(1), e(self.pick(1, 2, 2, 3)))
		elif k < .50: s = '%s %s %s' % (self.lval(1), self.pick('+=', '.=', '-=', '*=', '|=', '//=', '/='), e(1))
		elif k < .56: s = self.wvar() + self.pick('++', '--')
		elif k < .72: s = 's .= r(%s) " "' % e(2)
		elif k < .76: s = '%s := %s' % (self.wvar(), self.pick('unset', '(' + self.var() + '?)', '(%s ? %s? : unset)' % (e(1), self.var())))
		elif k < .80: s = 'x := %s, s .= Type(x) " "' % e(2)
		elif k < .84: s = '%s := %s' % (self.wvar(), self.pick('K(%s)' % e(1), '[%s, %s]' % (e(1), e(1)), '{p: %s}' % e(1), 'ob', 'ar', 'ob.k'))
		elif k < .86: s = 'A_Index += 1'
		elif k < .88: s = '%s := %s := %s' % (self.wvar(), self.wvar(), e(2))
		elif k < .90 and self.closures: s = '%s := %s' % (self.pick('fn1', self.wvar()), '(p1) => %s . p1' % e(2))
		else: s = e(3)
		if s[0] in '(-!+~[{%"' or not re.match(r'[\w.%]+\(.*\)$|[^()]*:=|\S+ [+.*/|-]+= |\w+(\+\+|--)$', s): s = 'note(%s)' % s
		return ('try ' if self.safe or R.random() < .3 else '') + s

	def cond(self, d): # An expression which hardly ever fails, so that the rest of the function is executed
		v = self.var()
		return self.pick(v, '(%s = %s)' % (v, self.var()), '(%s is Integer)' % v, '(A_Index = 1)', '(%s is String && %s)' % (v, v), '(A_Index < 2 || %s)' % v, self.lit(), 'IsSet(%s)' % v, '(%s ? %s : 0)' % (self.lit(), v)) if '?' not in v else '1'

	def stm(self, d, ind, loops, fin=False):
		R, e, t, k = self.r, self.cond if self.safe else self.e, '\t' * ind, self.r.random()
		body = lambda l=loops, f=fin: self.body(d - 1, ind + 1, l, f)
		guard = t + '\tif big(a?, b?, c?, x?, y?, z?, g1?, g2?, s)\n' + t + '\t\tbreak\n'
		if d == 0 or k < .42: return t + self.simple() + '\n'
		if k < .56:
			x = t + 'if ' + e(2) + ' {\n' + body() + t + '}'
			while R.random() < .3: x += ' else if ' + e(1) + ' {\n' + body() + t + '}'
			if R.random() < .5: x += ' else {\n' + body() + t + '}'
			return x + '\n'
		if k < .72:
			q, l = R.random(), 0 if fin else loops + 1
			if q < .45: x = t + 'loop %s {\n' % self.pick('2', '3', 'A_Index + 1', '(a is Integer) + 1', 'Min(3, Integer(%s))' % e(1), '"2"', 'Min(2, %s)' % e(1)) + guard + body(l) + t + '}'
			elif q < .60: x = t + 'n%d := 0\n' % ind + t + 'while n%d++ < 3 && %s {\n' % (ind, e(1)) + guard + body(l) + t + '}'
			elif q < .90:
				x = t + 'for %s in %s {\n' % (self.pick('v1', 'v1', 'k1, v1', 'v1, ' + self.wvar(), self.wvar() + ', v1', ', v1'), self.pick('[1, "2", 3.5]', '[%s, %s]' % (e(1), e(1)), 'Map("k", 1, "l", %s)' % e(1), '[]', 'ar', '[1,,3]', 'ob.OwnProps()', '[K(3), K(4)]', e(1))) + guard
				x += t + '\t%s := %s\n' % (self.wvar(), self.pick('v1', 'v1', 'v1 ?? 1')) + body(l) + t + '}'
			else: x = t + 'loop parse %s, %s {\n' % (self.pick('"a,b,c"', '"1,2"', 'SubStr(%s, 1, 5)' % e(1)), self.pick('","', '""')) + guard + t + '\t%s %s A_LoopField\n' % (self.wvar(), self.pick(':=', '.=')) + body(l) + t + '}'
			if R.random() < .2 and not .45 <= q < .60: x += ' until ' + (lambda c: 'a' if '=>' in c else c)(e(1))
			elif R.random() < .3: x += ' else {\n' + body() + t + '}'
			return x + '\n'
		if k < .78:
			c = R.sample(['1', '2, 3', '"4"', '1.5', '"x", "6"', '""'] + [x if '=>' not in x else 'a' for x in (e(1), e(1))], 3)
			x = t + self.pick('switch %s {\n' % e(1), 'switch %s, %s {\n' % (e(1), self.pick('0', '1', '"On"')), 'switch {\n') + ''.join(t + 'case ' + x + ':\n' + body() for x in c)
			return x + (t + 'default:\n' + body() if R.random() < .5 else '') + t + '}\n'
		if k < .88:
			x, had = t + 'try {\n' + body() + t + '}', False
			for q in range(self.pick(0, 1, 1, 1, 2)):
				x += ' catch %s {\n' % self.pick('as er', 'TypeError as er', 'Error', 'UnsetError, ZeroDivisionError as er', 'Any as er') + (t + '\ts .= "C" (IsSet(er) ? Type(er) : "") " "\n' if R.random() < .7 else '') + body() + t + '}'
				had = True
			if had and R.random() < .3: x += ' else {\n' + body() + t + '}'
			if R.random() < .35: x += ' finally {\n' + t + '\ts .= "f "\n' + body(0, True) + t + '}'
			return x + '\n'
		if k < .91 and not fin: # Forward or backward goto
			self.labels += 1; n = self.labels
			if R.random() < .5: return t + 'if %s\n' % e(1) + t + '\tgoto L%d\n' % n + self.body(d - 1, ind, loops) + t + 'L%d:\n' % n + t + self.simple() + '\n'
			return t + 'm%d := 0\n' % n + t + 'L%d:\n' % n + self.body(d - 1, ind, loops) + t + 'if m%d++ < 2 && !big(a?, b?, c?, x?, y?, z?, s)\n' % n + t + '\tgoto L%d\n' % n
		if loops: return t + 'if ' + e(1) + '\n' + t + '\t' + self.pick('continue', 'break', *(['continue 2', 'break 2'] if loops > 1 else [])) + '\n'
		if fin: return t + 's .= "in finally "\n'
		return t + 'if ' + e(1) + '\n' + t + '\t' + self.pick('return [s, a?, b?, c?, "early"]', 'return a', 'return %s' % e(2), 'return', 'throw ValueError("t", , 5)', 'throw %s' % e(1), 'return %s' % self.var()) + '\n'

	def body(self, d, ind, loops, fin=False): return ''.join(self.stm(d, ind, loops, fin) for _ in range(self.r.randint(1, 3)))

	def workers(self): # Small functions and two classes, which the others call
		R, s = self.r, ''
		self.labels, self.dyn, self.closures, self.small = 0, False, False, True
		def text(depth, ind):
			t = ''
			for _ in range(R.randint(1, 3)):
				k, i = R.random(), '\t' * ind
				v = self.pick(*self.leaves) if self.leaves and R.random() < .5 else self.wvar()
				if k < .5: t += i + '%s %s %s\n' % (v, self.pick(':=', ':=', '+=', '-=', '*=', '.='), self.e(2))
				elif k < .6: t += i + v + self.pick('++', '--') + '\n'
				elif k < .7: t += i + 'loop 3 {\n' + i + '\t%s %s A_Index\n' % (v, self.pick('+=', ':=', '*=')) + text(depth - 1, ind + 1) + i + '}\n' if depth else ''
				elif k < .85: t += i + 'if %s\n' % self.e(1) + i + '\treturn %s\n' % self.e(1)
				elif depth: t += i + 'if %s {\n' % self.e(1) + text(depth - 1, ind + 1) + i + '} else {\n' + text(depth - 1, ind + 1) + i + '}\n'
			return t
		self.wvars = self.vars = ['p', 'q', 'o']
		for n in range(WORKERS):
			s += 'w%d(p, q := %s, o := %s) {\n' % (n, self.pick('1', '0.5', '"7"', 'p'), self.pick('3', '""', '-1.5'))
			if R.random() < .3: s += '\tif p is Integer && p > 0 && p < 5\n\t\treturn %s\n' % self.pick('w%d(p - 1, q)' % n, 'w%d(p - 1) + 1' % n, 'q w%d(p - 1, o)' % n)
			s += text(2, 1) + self.pick('\treturn %s\n' % self.e(2), '\treturn p\n', '\treturn %s\n' % self.e(1), '') + '}\n'
		self.wvars = self.vars = ['p', 'x']
		self.leaves = ['this.f', 'this.g']
		for c in 'class Cl', 'class Dl extends Cl':
			s += c + ' {\n\tf := 1, g := 2.5\n\t__New(p) {\n\t\tthis.f := p\n\t}\n'
			for n in range(3):
				if c == 'class Cl' or R.random() < .7: s += '\tm%d(p, x := 0) {\n' % n + text(1, 2) + '\t\treturn ' + (self.e(2) if c == 'class Cl' or R.random() < .5 else 'super.m%d(%s)' % (n, self.e(1))) + '\n\t}\n'
			s += '\tpr {\n\t\tget => %s\n\t\tset => this.%s := value\n\t}\n' % (self.e(2).replace('x', 'this.f').replace('p', 'this.g') if 0 else '(this.f . this.g)', self.pick('f', 'g'))
			self.leaves = ['this.f', 'this.g']
			s += '\tstatic s(p) => p . "s"\n}\n'
		self.small, self.leaves = False, []
		return s

	def top(self): # Top-level code is compiled if it has a loop
		self.labels, self.dyn, self.closures, self.classes, self.builtins, self.safe = 0, False, False, False, False, True
		self.wvars = self.vars = list('abcxyz')
		s = ''
		for i in range(2):
			s += 'notes := "", live := 0, depth_ := 0, a := %s, b := %s, c := %s, x := 1, y := "why", z := unset, s := "", ob := {p: 1, k: K(5)}, ar := [a, 2], mp := Map("k", 1), ignore := %d\n' % (self.lit(), self.lit(), self.lit(), i)
			s += 'try {\n\tloop 2 {\n' + ''.join(self.stm(2, 2, 1) for _ in range(3)) + '\t}\n} catch Any as err_\n\ts .= err(err_)\n'
			s += ' FileAppend("T%d: " r(s) " " r(a?) r(b?) r(c?) r(x?) r(y?) r(z?) " " A_Index " " live notes "`n", "*")\n' % i
		return s

	def func(self, i):
		R = self.r
		self.labels, self.dyn, self.closures = 0, R.random() < .1, R.random() < .3
		self.classes, self.builtins, self.safe = R.random() < .3, R.random() < .4, R.random() < .6
		self.wvars = R.choice([list('abc'), list('abcxy'), list('abcxyz') + ['g1', 'g2'], list('abcx') + ['st'], list('xyz')])
		self.vars = list(self.wvars) + list('abc') + (['A_Index'] if R.random() < .3 else [])
		params = R.choice(['a, b, c'] * 6 + ['a, b := a, c := 1', 'a, b?, c?', 'a, b, c*', '&a, b, c', 'a, b, c := unset', 'a, b := 5, c := "d"', 'a?, b := a ?? 2, c?'])
		s = 'h%d(%s) {\n\tglobal g1, g2\n\tstatic st := 1\n\tx := 1, y := "why", z := 2.5, s := "", ob := {p: 1, k: K(5)}, ar := [a?, 2, "3"], mp := Map("k", 1)\n' % (i, params)
		if R.random() < .3: s = s.replace('x := 1, y := "why", z := 2.5, ', '')
		if self.closures: s += '\tfn1 := (p2) => p2 . b\n'
		if self.classes: s += '\to1 := P1(), o2 := P2(7)\n'
		if self.builtins: s += '\tbf := Buffer(16, 1)\n'
		s += '\tself_(v) => h%d(v)\n'.replace('h%d(v)', 'v is Integer && v & 1 ? v + 1 : v') if self.closures else ''
		text = ''.join(self.stm(self.pick(1, 2, 2, 2, 3), 1, 0) for _ in range(R.randint(2, 5)))
		if self.closures: text = text + '\tnested(q) {\n\t\ta := q\n\t\treturn %s\n\t}\n' % self.e(2).replace('nested(', 'id(') # Else endless recursion
		else: text = text.replace('self_(', 'id(')
		return s + text + '\t' + R.choice(['return [s, a?, b?, c?, x?, y?, z?]'] * 4 + ['return s', 'return %s' % self.e(2), '']) + '\n}\n', params

def program(seed, only=None):
	g, calls = Gen(random.Random(seed)), ''
	s = HELP + g.workers()
	for i in range(FUNCS):
		text, params = g.func(i)
		s += text
		for j, a in g.r.sample(list(enumerate(ARGS)), 5): calls += call(i, 'abcdefgh'[j], a, params)
	return s + calls + g.top()

def call(i, tag, a, params='', name='h%d'):
	return 'u("%d%s", () => %s(%s))\n' % (i, tag, name % i if '%' in name else name, a if not params.startswith('&') else '&(tmp_ := %s), ' % split(a)[0] + ', '.join(split(a)[1:]))

def split(a): # Arguments of a call in ARGS
	p, n, r = 0, 0, []
	for i, c in enumerate(a + ','):
		n += (c in '([') - (c in ')]')
		if c == ',' and not n: r.append(a[p:i].strip()); p = i + 1
	return r

# ---------------------------------------------------------------- running

class Tools:
	def __init__(self, exe, out, name='AutoHotkey'):
		self.exe, self.out, self.name = exe, out, name
		self.cc = [sys.executable, os.path.join(ROOT, 'tests', 'native', 'cc.py')]
		if not os.path.exists(os.path.join(ROOT, 'tools', 'clang', 'ahkcc.dll')): sys.exit('tools\\clang\\ahkcc.dll not found: run Compiler\\Native\\clang\\build-clang.ps1')
		os.makedirs(out, exist_ok=True)
		self.crt = {}

	def flags(self, bits):
		return (['-target', 'x86_64-windows-gnu', '-march=x86-64'] if bits == '64' else ['-target', 'i686-windows-gnu', '-march=pentium4', '-msse2', '-mfpmath=sse', '-fno-asynchronous-unwind-tables']) \
			+ '-std=c++20 -fms-extensions -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -fno-finite-loops -ffp-contract=off -fno-fast-math -fno-math-errno -fno-exceptions -fno-rtti -fno-threadsafe-statics -fno-stack-protector -nostdinc -fno-ident -fno-color-diagnostics -w'.split()

	def run(self, args, timeout=20):
		env = dict(os.environ, AHK_NATIVE_LOG='1')
		try:
			p = subprocess.run(args, stdin=subprocess.DEVNULL, capture_output=True, timeout=timeout, env=env, cwd=self.out, creationflags=0x08000000)
			return p.returncode & 0xffffffff, p.stdout.decode('utf-8', 'replace').replace('\r', ''), p.stderr.decode('utf-8', 'replace').replace('\r', '')
		except subprocess.TimeoutExpired as x:
			return 'timeout', (x.stdout or b'').decode('utf-8', 'replace').replace('\r', ''), ''

	def prepare(self, bits): # The runtime functions of the compiler, once
		o = os.path.join(self.out, 'crt%s.obj' % bits)
		r = self.run(self.cc + ['clang', '-c', '-O2'] + self.flags(bits) + ['-ffreestanding', '-fno-builtin', '-o', o, os.path.join(ROOT, 'Compiler', 'Native', 'native_crt.cpp')], 120)
		if r[0]: sys.exit(r[1] + r[2])
		self.crt[bits] = o

	def compile(self, cpp, dll, bits, opt='-O2'): # As Native.ahk does
		with open(cpp, encoding='utf-8') as f: m = re.search(r'^#define PARTS (\d+)', f.read(1000), re.M)
		n, objects = int(m.group(1)) if m else 1, []
		try:
			for p in range(n):
				objects.append('%s_%d.obj' % (dll[:-4], p))
				r = self.run(self.cc + ['clang', '-c', opt] + (['-DPART=%d' % p] if n > 1 else []) + self.flags(bits) + ['-I', os.path.join(ROOT, 'source'), '-o', objects[p], cpp], 300)
				if r[0]: return str(r[0]) + r[1] + r[2]
			r = self.run(self.cc + ['lld-link', '/nologo', '/dll', '/noentry', '/nodefaultlib', '/noimplib', '/lldmingw', '/exclude-all-symbols', '/dynamicbase', '/nxcompat', '/timestamp:0', '/opt:noref,noicf'
				, '/machine:' + ('x64' if bits == '64' else 'x86'), '/out:' + dll, *objects, self.crt[bits]], 100)
			return r[1] + r[2] if r[0] else ''
		finally:
			for o in objects:
				if os.path.exists(o): os.remove(o)

	def compare(self, script, bits, opt='-O2', timeout=20): # -> kind ('' = same), detail, output interpreted, output native, functions not compiled
		exe, base = os.path.join(self.exe, '%s%s.exe' % (self.name, bits)), script[:-4] + '_' + bits
		cpp, dll = base + '.cpp', base + '.dll'
		for f in cpp, dll:
			if os.path.exists(f): os.remove(f)
		try:
			i = self.run([exe, '/ErrorStdOut', script], timeout)
			if i[0] == 2 or i[0] == 'timeout': return 'invalid', i[1] + i[2] if i[0] == 2 else 'timeout', '', '', []
			x = self.run([exe, '/ErrorStdOut', '/EmitNative', cpp, script], 60)
			if x[0] or not os.path.exists(cpp): return 'emit', str(x), '', '', []
			skipped = re.findall(r'^interpreted: .*', x[1], re.M)
			e = self.compile(cpp, dll, bits, opt)
			if e: return 'compile', e, '', '', skipped
			n = self.run([exe, '/ErrorStdOut', '/Native', dll, script], timeout)
			if 'native: bound' not in n[2]: return 'unbound', n[2], i[1], n[1], skipped
			if n[0] != i[0]: return 'exit', 'interpreted %s, native %s' % tuple(hex(q[0]) if isinstance(q[0], int) else q[0] for q in (i, n)), i[1], n[1], skipped
			return 'output' if n[1] != i[1] else '', '', i[1], n[1], skipped
		finally:
			for f in cpp, dll:
				if os.path.exists(f):
					try: os.remove(f)
					except OSError: pass

def first(a, b):
	a, b = a.split('\n'), b.split('\n')
	for x, y in zip(a + ['<end>'], b + ['<end>']):
		if x != y: return x, y
	return '', ''

# ---------------------------------------------------------------- reducing

def indent(l): return len(l) - len(l.lstrip('\t'))

def reduce(tools, text, name, calls, bits, file, prefix, limit=240):
	"""text: the function; calls: lines which call it.  Removes statements and parts of expressions as long as there is a difference of the same kind."""
	end = time.time() + limit
	def attempt(body, calls=calls):
		with open(file, 'w', encoding='utf-8-sig', newline='\n') as f: f.write(prefix + '\n'.join(body) + '\n' + '\n'.join(calls) + '\n')
		return tools.compare(file, bits, '-O1', 5)
	body = text.rstrip('\n').split('\n')
	if not re.search(r'\bw\d\(|\b[CD]l\b', text): prefix = HELP
	x = attempt(body)
	if x[0] in ('', 'invalid'): return body, calls, x
	kind = x[0]
	def bad(b, c=None):
		nonlocal calls
		return time.time() < end and attempt(b, c or calls)[0] == kind
	for c in calls:
		if bad(body, [c]): calls = [c]; break
	changed = True
	while changed:
		changed, k = False, 1
		while k < len(body) - 1:
			e = k + 1
			while e < len(body) - 1 and (indent(body[e]) > indent(body[k]) or body[e].lstrip().startswith('}') and indent(body[e]) == indent(body[k])): e += 1
			cands = [body[:k] + body[e:]]
			if e > k + 1: cands.append(body[:k] + [l[1:] for l in body[k + 1:e] if indent(l) > indent(body[k])] + body[e:])
			for c in cands:
				if bad(c): body, changed = c, True; break
			else: k += 1
	changed = True
	while changed:
		changed = False
		for k in range(1, len(body)):
			l, st, groups = body[k], [], []
			for p, ch in enumerate(l):
				if ch in '([': st.append(p)
				elif ch in ')]' and st: groups.append((st.pop(), p))
			for a, b in sorted(groups, key=lambda g: g[0] - g[1]):
				for new in ['1', 'a', 'x'] + ['(' + l[x + 1:y] + ')' for x, y in groups if a < x and y < b] + [l[x:y + 1] for x, y in groups if a < x and y < b]:
					if len(new) <= b - a and bad(body[:k] + [l[:a] + new + l[b + 1:]] + body[k + 1:]): body[k] = l[:a] + new + l[b + 1:]; changed = True; break
				if changed: break
			if not changed and ', ' in l:
				parts = l.split(', ')
				for q in range(len(parts)):
					new = ', '.join(parts[:q] + parts[q + 1:])
					if new.strip() and bad(body[:k] + [new] + body[k + 1:]): body[k] = new; changed = True; break
			if changed: break
	return body, calls, attempt(body)

def functions(text): # name -> text, of the functions written by Gen
	return {m.group(1): m.group(0) for m in re.finditer(r'^(h\d+)\(.*\n(?:\t.*\n|\n)*\}\n', text, re.M)}

def main():
	sys.stdout.reconfigure(errors='replace')
	p = argparse.ArgumentParser()
	p.add_argument('scripts', nargs='*'); p.add_argument('--quick', action='store_true'); p.add_argument('--seed', type=int, default=1); p.add_argument('--count', type=int, default=20)
	p.add_argument('--bits', default='64,32'); p.add_argument('--jobs', type=int, default=4); p.add_argument('--exe', default=os.path.join(ROOT, 'bin')); p.add_argument('--name', default='AutoHotkey', help='name of the exe without 32/64')
	p.add_argument('--out', default=os.path.join(tempfile.gettempdir(), 'ahk-native-fuzz')); p.add_argument('--no-reduce', action='store_true'); p.add_argument('--max', type=int, default=12, help='functions to reduce')
	a = p.parse_args()
	if a.quick: a.seed, a.count = 1, 6
	tools, bits, start = Tools(os.path.abspath(a.exe), os.path.abspath(a.out), a.name), a.bits.split(','), time.time()
	for b in bits: tools.prepare(b)
	jobs, failed, invalid, skipped, reductions = [], 0, 0, {}, []
	if a.scripts: jobs = [(os.path.abspath(f), b) for f in a.scripts for b in bits]
	else:
		for seed in range(a.seed, a.seed + a.count):
			for b in bits: # A file of its own for each process
				f = os.path.join(tools.out, 'f%d_%s.ahk' % (seed, b))
				with open(f, 'w', encoding='utf-8-sig', newline='\n') as o: o.write(program(seed))
				jobs.append((f, b))
	with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
		for (f, b), (kind, detail, i, n, skip) in zip(jobs, pool.map(lambda j: tools.compare(j[0], j[1], timeout=60), jobs)):
			for s in skip:
				s = re.sub(r'^interpreted: \w+ ', '', s); skipped[s] = skipped.get(s, 0) + 1
			name = os.path.basename(f)
			if not kind:
				if not a.scripts: os.remove(f)
				continue
			if kind == 'invalid' and detail == 'timeout': # Can happen with a random script
				print('interpreted: timeout', name); continue
			if kind == 'invalid':
				invalid += 1; print('invalid', name, detail[:400]); continue
			failed += 1
			x, y = first(i, n)
			print('%s %s: %s\n  - %s\n  + %s' % (kind, name, detail[:1500], x[:300], y[:300])); sys.stdout.flush()
			if a.scripts: continue
			text = open(f, encoding='utf-8-sig').read(); funcs = functions(text); seen = []
			if kind == 'output':
				la, lb = i.split('\n'), n.split('\n')
				seen = list(dict.fromkeys('h' + re.match(r'\d+', q).group(0) for q, w in zip(la, lb) if q != w and re.match(r'\d+\w', q)))[:3] if len(la) == len(lb) else []
			if not seen:
				m = re.match(r'(\d+)\w', x if x != '<end>' else y); seen = ['h' + m.group(1)] if m else []
			for h in seen:
				if h in funcs: reductions.append((f, b, h, text[:text.index('\nh0(') + 1], funcs[h], [l for l in text.split('\n') if re.match(r'u\("%s\w"' % h[1:], l)]))
		if reductions and not a.no_reduce:
			if len(reductions) > a.max: print('reducing %d of %d functions' % (a.max, len(reductions)))
			def red(q):
				f, b, h, prefix, t, c = q
				o = os.path.join(tools.out, 'r%s_%s.ahk' % (os.path.basename(f)[1:-4], h))
				return o, reduce(tools, t, h, c, b, o, prefix)
			for o, (body, calls, x) in pool.map(red, reductions[:a.max]):
				print('== %s: %s %s\n%s\n%s' % (o, x[0] or 'not reproduced', x[1][:500], '\n'.join(body), '\n'.join(calls)))
				q = first(x[2], x[3]); print('  - %s\n  + %s' % (q[0][:400], q[1][:400])); sys.stdout.flush()
	for s, c in sorted(skipped.items()): print('left to the interpreter: %d functions %s' % (c, s))
	n = len(jobs) if a.scripts else len(jobs) * FUNCS
	print('%d %s compared, %d scripts failed, %d invalid (%.0f s)' % (n, 'scripts' if a.scripts else 'functions', failed, invalid, time.time() - start))
	sys.exit(1 if failed or invalid else 0)

if __name__ == '__main__': main()
