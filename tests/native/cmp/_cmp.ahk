; Helpers for the comparison scripts in this folder, which tests\native.ps1 runs interpreted and compiled.
; Scripts print results to stdout; nothing is checked here, the runner compares the two outputs.
; The output must be deterministic: no addresses, times or paths.
; Error lines end with " @<line>" and "~<what>", so that the runner can leave these parts out (-NoLines).
#Requires AutoHotkey v2.0
#NoTrayIcon
#Warn All, Off
OnError(_cmpOnError)
_cmpOnError(e, mode) {
	out("UNHANDLED " mode " " err(e))
	ExitApp 3
}
out(s) {
	FileAppend(s "`n", "*")
}
; Text of any value: integers as is, floats with f, strings quoted, objects with their type and contents.
r(v?, depth := 0) {
	if !IsSet(v)
		return "<unset>"
	switch Type(v) {
	case "Integer": return "" v
	case "Float": return "f" v
	case "String": return '"' esc(v) '"'
	}
	if depth > 3
		return "<" Type(v) ">"
	s := ""
	if v is Array {
		loop v.Length {
			x := v.Has(A_Index) ? v[A_Index] : unset
			s .= (A_Index = 1 ? "" : ", ") r(x?, depth + 1)
		}
		return "[" s "]"
	}
	if v is Map {
		for k, x in v
			s .= (A_Index = 1 ? "" : ", ") r(k, depth + 1) ":" r(x?, depth + 1)
		return "Map(" s ")"
	}
	if v is Func
		return "<Func " v.Name ">"
	if v is Class
		return "<Class " v.Prototype.__Class ">"
	if v is Error
		return err(v)
	if Type(v) = "Object" {
		for k, x in v.OwnProps()
			s .= (A_Index = 1 ? "" : ", ") k ":" r(x?, depth + 1)
		return "{" s "}"
	}
	return "<" Type(v) ">"
}
esc(s) {
	if !RegExMatch(s, "[^ -~]|``")
		return s
	t := ""
	loop StrLen(s) {
		c := Ord(SubStr(s, A_Index, 1))
		t .= (c < 32 || c > 126 || c = 96) ? Format("``{:X};", c) : Chr(c)
	}
	return t
}
err(e) {
	if !(e is Error)
		return "!" r(e)
	return "!" Type(e) "|" esc(e.Message) "|" esc(String(e.Extra)) " ~" e.What " @" e.Line
}
; Prints a label and a value (or <unset>).
p(label, v?) {
	out(label ": " r(v?))
}
; Calls fn and prints its result or error.
t(label, fn) {
	try
		v := fn()
	catch Any as e {
		out(label ": " err(e))
		return
	}
	out(label ": " r(v?))
}
; Short form of a result for tables: the value or the error class.
q(fn, a?, b?) {
	try
		return r(fn(a?, b?))
	catch Any as e
		return "!" (e is Error ? Type(e) "(" esc(String(e.Extra)) ")" : r(e))
}
; Throw is a statement in v2.0.
throwIt(e) {
	throw e
}
#SingleInstance Off
