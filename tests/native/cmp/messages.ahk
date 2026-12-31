; OnMessage with posted and sent messages which interrupt compiled functions; window procedures and Gui events.
#Include _cmp.ahk
got := []
hwnd := A_ScriptHwnd
on1(w, l, msg, h) {
	global got
	got.Push([w, l, msg, h = A_ScriptHwnd])
	return w + l
}
OnMessage(0x5001, on1), OnMessage(0x5002, (w, *) => w = 1 ? "" : w * 2)
p("send", [SendMessage(0x5001, 5, 6, hwnd), SendMessage(0x5002, 1, 0, hwnd), SendMessage(0x5002, 21, 0, hwnd)])
p("got", got)
; A busy loop without Sleep handles posted messages.
posted() {
	global got := []
	PostMessage(0x5001, 1, 2, A_ScriptHwnd)
	PostMessage(0x5001, 3, 4, A_ScriptHwnd)
	n := 0
	while got.Length < 2
		n++
	return got
}
p("posted", posted())
inCall() {
	x := "local", i := 7
	r_ := SendMessage(0x5003, 1, 0, A_ScriptHwnd)
	return [x, i, r_]
}
OnMessage(0x5003, (w, l, *) => (w < 3 ? SendMessage(0x5003, w + 1, 0, A_ScriptHwnd) : 40) + w)
p("nested", inCall())
crit() {
	global got := []
	Critical
	PostMessage(0x5001, 8, 0, A_ScriptHwnd)
	t_ := A_TickCount
	while A_TickCount - t_ < 50
		n := A_Index
	before := got.Length
	Critical "Off"
	while !got.Length
		n := A_Index
	return [before, got.Length]
}
p("crit", crit())
g := Gui()
btn := g.AddButton(, "x"), ed := g.AddEdit("w100")
evts := ""
btn.OnEvent("Click", click)
click(ctrl, info) {
	global evts .= "click " Type(ctrl) " " info ";"
}
ed.OnEvent("Change", (c, *) => evts .= "change " c.Value ";")
events() {
	SendMessage(0xF5, 0, 0, btn.Hwnd) ; BM_CLICK
	ed.Value := "q"
	SendMessage(0x0301, 0, 0, g.Hwnd)
	SendMessage(0xC2, 0, StrPtr("new"), ed.Hwnd) ; EM_REPLACESEL
	i := 0
	while !InStr(evts, "change qnew") && !InStr(evts, "change newq") && i < 300
		Sleep(10), i++
	return RegExReplace(evts, "change q;")
}
p("events", events())
g.OnEvent("Close", (g_) => 1)
g.OnEvent("Escape", esc_)
esc_(g_) {
	out("  escape")
}
g.Show("Hide"), SendMessage(0x111, 2, 0, g.Hwnd), Sleep(30)
sub := CallbackCreate(proc, , 6)
DllCall("comctl32\SetWindowSubclass", "ptr", g.Hwnd, "ptr", sub, "ptr", 1, "ptr", 0)
proc(h, m, w, l, id, ref) {
	if m = 0x5010
		return w * l
	return DllCall("comctl32\DefSubclassProc", "ptr", h, "uint", m, "ptr", w, "ptr", l, "ptr")
}
p("subclass", SendMessage(0x5010, 6, 7, g.Hwnd))
g.Destroy()
ExitApp 4
#SingleInstance Off
