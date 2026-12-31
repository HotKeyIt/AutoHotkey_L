; Loop Files and Loop Read on files in the temp folder (the runner gives every process its own).
#Include _cmp.ahk
dir := A_Temp "\cmpfiles"
if DirExist(dir)
	DirDelete dir, true
DirCreate dir "\sub\deep"
for n in ["b.txt", "a.txt", "c.dat", "sub\d.txt", "sub\deep\e.txt"]
	FileAppend "line " n "`nsecond`n`nlast", dir "\" n
ls(pat, mode := "F") {
	res := []
	loop files pat, mode
		res.Push(A_LoopFileName)
	return res
}
for m in ["F", "D", "FD", "R", "DR", "FDR"]
	p(m, ls(dir "\*", m))
p("ext", ls(dir "\*.txt")), p("none", ls(dir "\*.zip")), t("bad mode", () => ls(dir "\*", "X"))
info(pat) {
	s := ""
	loop files pat, "R" {
		s .= A_Index ":" A_LoopFileExt "," A_LoopFileSize "," StrLen(A_LoopFileAttrib) "," StrReplace(A_LoopFilePath, dir) "," StrReplace(A_LoopFileDir, dir) ";"
	} else
		s := "no files"
	return s
}
p("info", info(dir "\*.txt")), p("info", info(dir "\*.nope"))
nest() {
	s := ""
	loop files dir "\*", "D" {
		o := A_LoopFileName
		loop files A_LoopFileFullPath "\*.txt"
			s .= A_LoopFileName " in " o " "
		s .= A_LoopFileName "=" o
	}
	return s "[" A_LoopFileName "]"
}
p("nest", nest())
first(pat) {
	loop files pat
		return A_LoopFileName
	return "nothing"
}
p("first", [first(dir "\a*"), first(dir "\x*")])
rd(f) {
	s := ""
	loop read f
		s .= A_Index "=" A_LoopReadLine "|"
	else
		s := "no lines"
	return s
}
p("rd", rd(dir "\a.txt")), p("rd none", rd(dir "\nofile"))
FileAppend "", dir "\empty"
p("rd empty", rd(dir "\empty"))
copy(f, to) {
	n := 0
	loop read f, to {
		if A_LoopReadLine = ""
			continue
		FileAppend(StrUpper(A_LoopReadLine) "`n")
		n++
	}
	return n
}
p("copy", copy(dir "\a.txt", dir "\out.txt")), p("out", FileRead(dir "\out.txt"))
words(f) {
	c := Map()
	loop read f
		loop parse A_LoopReadLine, " ."
			if A_LoopField != ""
				c[A_LoopField] := c.Get(A_LoopField, 0) + 1
	return c
}
p("words", words(dir "\b.txt"))
unt(f) {
	loop read f
		x := A_LoopReadLine
	until x = "second"
	return x
}
p("unt", unt(dir "\a.txt"))
inFn(f) {
	loop read f
		return sub() . A_LoopReadLine
}
sub() {
	loop read dir "\sub\d.txt"
		x := A_LoopReadLine
	return x A_LoopReadLine "/"
}
p("inFn", inFn(dir "\a.txt"))
nums() {
	f := FileOpen(dir "\n.txt", "w")
	loop 200
		f.WriteLine(A_Index)
	f.Close(), s := 0
	loop read dir "\n.txt"
		s += A_LoopReadLine
	return s
}
p("nums", nums())
DirDelete dir, true
#SingleInstance Off
