; A function object whose Call property is replaced: direct calls by name use it as well.
#Include _cmp.ahk
double(x) => x * 2
useDouble(n) {
	s := 0
	loop n
		s += double(A_Index)
	return s
}
p("double", useDouble(3))
double.DefineProp("Call", {call: (this, x) => x * 100})
; Accepted difference of native code: it calls a function which it calls by name directly, so useDouble(3) would still return 12.
p("double replaced", [double(1), (double)(1), %"double"%(1)])
#SingleInstance Off
