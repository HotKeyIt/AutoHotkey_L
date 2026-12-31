// AutoHotkey_H native code: the interface between generated C++ and the interpreter ("runtime").
// Included by every generated file (/EmitNative) and by native.cpp.  Generated files are compiled for
// Windows x64 or x86 without a C runtime, SDK or import library: everything else is reached through C.
#pragma once
#define NATIVE_ABI 3

typedef long long I;
typedef unsigned long long U;
typedef double F;
typedef unsigned int U4;
#ifdef _WIN64
typedef unsigned long long Z;
typedef long long SP;                                  // INT_PTR
#else
typedef unsigned int Z;
typedef int SP;
#endif

enum { sSTR, sINT, sFLT, sMISSING, sVAR, sOBJ };       // SymbolType
enum { rFAIL, rOK, rUNSET, rBLANK };                   // How a native function returned: rUNSET/rBLANK = without a value
enum { eDIV0 = 1, eEXPR, eUNSET };                     // C::err
enum { mMISSOK = 1, mSUPER = 2, mTEMP = 4 };           // C::call aMode; mTEMP: the value may be given away; 256 << n: parameter n is a local variable

// A value.  Starts like ExprTokenType.  own: this Val holds a reference (object) or memory (string: 1 = malloc, otherwise see StrAlloc()).
// Never set len for a number: on x86 it overlaps the upper half of i and d.
struct Val { union { I i; F d; struct { union { wchar_t *s; void *o; }; Z len; }; }; int sym; int own; };
struct Loc : Val { Z cap; };                           // A local variable which can hold anything

// class Var.
#ifndef _WIN64
#pragma pack(push, 4)
#endif
struct VarL { union { I i; F d; void *o; }; wchar_t *s; union { VarL *alias; Z blen; }; Z bcap; unsigned char how, attrib, scope, type; void *name; };
#ifndef _WIN64
#pragma pack(pop)
#endif
enum { aDIRTY = 1, aUNINIT = 2, aNOTNUM = 8, aINT = 0x10, aFLT = 0x20, aOBJ = 0x40, aOPEN = 0x80 };
enum { tALIAS, tNORMAL, tCONST, tVIRTUAL, tVOBJ };

// DbgStack, UDFCallInfo.
struct Udf { void *func, *backup; int count; void *self; };
struct Ent { void *line; void *u; int type; };
struct Stk { Ent *bottom, *top, *bound; };

struct Try { int mode; void *token; };
struct Iter;

// The context: one per script thread.
struct C
{
	void **pg;                                         // &g (global_struct *)
	void **line;                                       // &g_script->mCurrLine
	Stk *stk;
	Val *K;                                            // Constant strings
	wchar_t *field; Z fieldlen;                        // The last A_LoopField and its length, or 0
	int res;                                           // ResultType of the last failure; OK = continue at the next line
	U4 tick;
	U4 oIter, oFunc, oField;                           // Offsets in global_struct
	U4 oItems, oLength;                                // Offsets in Array
	U4 oBase;                                          // In Object
	void *vtArray, *vtObject, *arrayBase;
	U epoch;                                           // Changed whenever a base object is changed
	void *sites; int sitecount;
	int (*call)(C *c, void **cs, void *ln, Val *out, Val *target, Val **p, int n, Val *member, int mode);
	int (*set)(C *c, void **cs, void *ln, Val *target, Val **p, int n, Val *member, int mode);
	// The same for a named member, or an item or call of the target itself.  pget returns a string or object without a
	// reference (own = 0): it is valid until something else is executed.
	int (*pget)(C *c, void **cs, void *ln, Val *out, Val *target, Val **p, int n, int mode);
	int (*pown)(C *c, void **cs, Val *out, Val *target); // The same if it is an own value, otherwise 0: nothing was done.
	int (*pset)(C *c, void **cs, void *ln, Val *target, Val **p, int n, int mode);
	int (*pcall)(C *c, void **cs, void *ln, Val *out, Val *target, Val **p, int n, int mode);
	int (*binop)(C *c, int op, void *ln, Val *out, const Val *a, const Val *b);
	int (*unop)(C *c, int op, void *ln, Val *out, const Val *a);
	int (*cat)(C *c, void *ln, Loc *dst, int append, int n, const Val **p);
	int (*cattmp)(C *c, void *ln, Val *out, int n, const Val **p);
	int (*vcat)(C *c, void *ln, void *var, int n, const Val **p);
	int (*assign)(Loc *dst, Val *src);
	void (*free)(Val *v);
	void (*dup)(Val *v);
	int (*vget)(C *c, void *var, void *ln, Val *out, int maybe);
	int (*vset)(C *c, void *var, void *ln, Val *src);
	int (*visset)(C *c, void *var);
	void (*vinit)(VarL *v, void *like);
	void (*vfree)(VarL *v);
	void (*vbind)(VarL *v, const Val *a);              // Lets a ByRef parameter refer to the variable which was passed, or assigns the default value
	int (*vref)(C *c, void *var, void *token, Val *out);
	int (*dyn)(C *c, Val *name, int usage, void *ln, void **var, VarL *space);
	int (*tobool)(const Val *v);
	int (*err)(C *c, int code, void *ln, void *var);
	int (*unsetret)(C *c, void **cs, void *ln);           // cs: call site and its error marker
	int (*poll)(C *c, int lines);
	void (*expand)(Stk *s);
	int (*loopn)(C *c, void *ln, Val *v, I *n);
	int (*exec)(C *c, void *ln, Val *ret);
	int (*tryin)(C *c, void *ln);
	int (*tryout)(C *c, int mode);
	int (*catchis)(C *c, void *ln);
	void (*thro)(C *c, void *ln, Val *v);                 // Throw, only used by v2.0 (a function in v2.1)
	int (*catchin)(C *c, Try *t, Val *out);
	int (*catchout)(C *c, Try *t, int failed);
	int (*swallow)(C *c);
	void *(*finin)(C *c);
	int (*finout)(C *c, void *thrown, int failed);
	int (*uncaught)(C *c);
	int (*swkind)(C *c, void *ln, Val *v, Val *sense, int *cs);
	int (*swcase)(C *c, void *ln, Val *v, int kind, int cs, Val *k);
	int (*iter)(C *c, void *ln, int kind, Val **args, int n, void **vars, Iter **it);
	int (*next)(C *c, Iter *it, Loc **locs);
	void (*iterend)(C *c, Iter *it);
	void *after;                                       // Line to be set after the next call or passed to an operator, if not the same
	F (*math[16])(F);                                  // See mSQRT
	F (*fmod)(F, F);
	I (*f2i)(F);
	int (*toint)(const Val *v, I *o);                  // These return 0 if the string isn't numeric; it needn't be terminated.
	int (*tonum)(const Val *v, Val *o);
	int (*todbl)(const Val *v, F *o);
	int (*numeric)(const Val *v, int kind);            // IsInteger (0), IsNumber (1) or IsFloat (2)
	int (*instr)(const Val *h, const Val *n, int cs, I start, I *o); // Returns 0 if the general way is needed.
	void (*trim)(Val *o, const Val *s, const Val *omit, int type);
	int (*replace)(Val *o, const Val *s, const Val *from, const Val *to, int cs);
	int (*split)(Val *o, const Val *s, const Val *delimiter, const Val *omit);
	int (*strcase)(Val *o, const Val *s, int upper);
	int (*round)(Val *o, F x, I places);
	int (*streq)(const Val *a, const Val *b, int cs);  // Equality of strings, which needn't be terminated
	const wchar_t *chars;                              // Strings of one character: 0 to 255
	void *vtBuffer; U4 oData, oSize;
	void *R[1];                                        // Lines, variables, call sites and objects of the script
};

enum { mSIN, mCOS, mTAN, mASIN, mACOS, mATAN, mEXP, mLOG, mLN };
typedef int (*NEntry)(C *c, Val *ret, Val **a);
struct NRef { int line, arg, tok; };                   // see NativeBind
struct NFunc { int func; const char *types; NEntry fn; }; // types: per parameter; "*": body only (called by UserFunc::Call); func -1 - m: code of module m
// A function of the script, or (the last ones, NativeInfo::stmts) a statement with a loop outside of functions: its hash (see NativeHash) and lines.
// If gaps isn't 0, some of its literals are values which are only known at run time, and hash doesn't include any literals; lit is the hash of the others.
struct NFn { U hash, lit; int first, count, gap, gaps; };
struct NativeInfo
{
	char magic[8]; int abi, context, ptrsize; // context: sizeof(C), which detects most changes of the interface
	U4 hash; int refs, funcs, strs;
	const NRef *ref; const NFunc *func; const NRef *str;
	int fns, deps; const NFn *fn; const int *dep;      // All functions; pairs of a compiled function and one which its code refers to (-1: other code)
	int stmts; const int *gap;                         // NFn::gap: index of its first gap; the gaps are indexes of literals
};

#ifdef NATIVE_GENERATED
#define INL static inline __attribute__((always_inline))
#define COLD __builtin_expect
#define L(n) (c->R[n])

INL void clr(C *c, Val &v) { if (COLD(v.own, 0)) c->free(&v); }
INL Val mkI(I x) { Val v; v.i = x; v.sym = sINT; v.own = 0; return v; }
INL Val mkF(F x) { Val v; v.d = x; v.sym = sFLT; v.own = 0; return v; }
INL Val mkO(void *x) { Val v; v.o = x; v.sym = sOBJ; v.own = 0; return v; }
INL Val mkU() { Val v; v.i = 1; v.sym = sMISSING; v.own = 0; return v; }
INL void unset(Val &v) { v.i = 1; v.sym = sMISSING; } // i = 0: a function returned without a value (UnsetKind::Blank)
INL Val mkV(void *x, int usage) { Val v; v.o = x; v.len = usage; v.sym = sVAR; v.own = 0; return v; }
INL void num(Val &d, const Val &s) { d.i = s.i; d.sym = s.sym; }
INL Val mk(I x) { return mkI(x); }
INL Val mk(F x) { return mkF(x); }
INL Val mk(const Val &x) { Val v = x; v.own = 0; return v; }
INL bool isnum(const Val &v) { return (U4)(v.sym - 1) < 2; }
INL F toF(const Val &v) { return v.sym == sINT ? (F)v.i : v.d; }
INL int truth(C *c, const Val &v) { return v.sym == sINT ? v.i != 0 : v.sym == sFLT ? v.d != 0 : c->tobool(&v); }
INL int asg(C *c, Loc &d, Val &s) { if (isnum(s) && !d.own) { num(d, s); return 1; } return c->assign(&d, &s); }
INL int asgcopy(C *c, Loc &d, const Val &s) { if (isnum(s) && !d.own) { num(d, s); return 1; } Val x = s; x.own = 0; return c->assign(&d, &x); }
// Passes a temporary to a native function.  As in the interpreter, a parameter has a reference of its own if it is given
// a variable (view), which ends with the call, but objects which are temporary values exist until the end of the statement.
INL void arg(C *c, Val &n, Val &t, int view) { n = t; if (!t.own) { if (view) c->dup(&n); } else if (t.sym == sOBJ) n.own = 0; else t.own = 0; }
INL int asgkeep(C *c, Loc &d, Val &s) { return s.sym == sOBJ ? asgcopy(c, d, s) : asg(c, d, s); }
INL VarL *var(void *p) { VarL *v = (VarL *)p; while (v->type == tALIAS) v = v->alias; return v; }
INL int isvirt(void *p) { return var(p)->type >= tVIRTUAL; }
INL int vrd(C *c, void *p, void *ln, Val &o, int maybe = 0)
{
	VarL *v = var(p);
	if (COLD(v->type == tNORMAL || v->type == tCONST, 1) && !((v->attrib | ((VarL *)p)->attrib) & aUNINIT))
	{
		o.own = 0;
		if (v->attrib & (aINT | aFLT)) { o.i = v->i; o.sym = v->attrib & aINT ? sINT : sFLT; }
		else if (v->attrib & aOBJ) { o.o = v->o; o.sym = sOBJ; }
		else { o.s = v->s; o.len = v->blen / 2; o.sym = sSTR; }
		return 1;
	}
	return c->vget(c, p, ln, &o, maybe);
}
INL int varg(C *c, void *p, void *ln, Val &o, int maybe = 0) // For passing a variable to the runtime
{
	VarL *v = var(p);
	if (COLD(v->type == tNORMAL || v->type == tCONST, 1) && !((v->attrib | ((VarL *)p)->attrib) & aUNINIT)) { o = mkV(p, 0); return 1; }
	return c->vget(c, p, ln, &o, maybe);
}
INL int vwr(C *c, void *p, void *ln, Val &s)
{
	VarL *v = var(p);
	if (isnum(s) && v->type == tNORMAL && !(v->attrib & aOBJ) && (v == p || !(((VarL *)p)->attrib & aUNINIT)))
	{
		v->i = s.i;
		v->attrib = (v->attrib & ~(aINT | aFLT | aNOTNUM | aUNINIT)) | aDIRTY | (s.sym == sINT ? aINT : aFLT);
		return 1;
	}
	return c->vset(c, p, ln, &s);
}
// For code which isn't in a loop: smaller, but slower than the inline functions.
#define SMALL __attribute__((minsize))
#define OUTL static __attribute__((noinline, unused))
OUTL int o_vrd(C *c, void *p, void *ln, Val &o, int maybe = 0) { return vrd(c, p, ln, o, maybe); }
OUTL int o_varg(C *c, void *p, void *ln, Val &o, int maybe = 0) { return varg(c, p, ln, o, maybe); }
OUTL int o_vwr(C *c, void *p, void *ln, Val &s) { return vwr(c, p, ln, s); }
OUTL int o_truth(C *c, const Val &v) { return truth(c, v); }
OUTL int o_asg(C *c, Loc &d, Val &s) { return asg(c, d, s); }
OUTL void clrs(C *c, Val *v, int n) { while (n--) if (v[n].own) c->free(&v[n]); }
OUTL void init(Val *v, int n) { while (n--) v[n].own = 0; }
OUTL int o_call(C *c, int k, int ln, Val *out, Val *target, Val **p, int n) { return c->call(c, &L(k), L(ln), out, target, p, n, 0, 0); }
OUTL int o_pget(C *c, int k, int ln, Val *out, Val *target, Val **p, int n) { return c->pget(c, &L(k), L(ln), out, target, p, n, 0); }
OUTL int o_pcall(C *c, int k, int ln, Val *out, Val *target, Val **p, int n) { return c->pcall(c, &L(k), L(ln), out, target, p, n, 0); }
OUTL int o_pset(C *c, int k, int ln, Val *target, Val **p, int n) { return c->pset(c, &L(k), L(ln), target, p, n, 0); }
OUTL int o_set(C *c, int k, int ln, Val *target, Val **p, int n) { return c->set(c, &L(k), L(ln), target, p, n, 0, 0); }
INL Val field(C *c) { Val v; v.s = *(wchar_t **)((char *)*c->pg + c->oField); v.len = 0; if (!v.s) v.s = c->K[0].s; else if (v.s == c->field) v.len = c->fieldlen; else while (v.s[v.len]) ++v.len; v.sym = sSTR; v.own = 0; return v; }
INL int vwrcopy(C *c, void *p, void *ln, const Val &s) { Val x = s; x.own = 0; return vwr(c, p, ln, x); }
INL int visset(C *c, void *p) { return !isvirt(p) && !((var(p)->attrib | ((VarL *)p)->attrib) & aUNINIT) || c->visset(c, p); }

#define ARITH(name, op, sy) INL int name(C *c, void *ln, Val &o, const Val &a, const Val &b) { \
	if (a.sym == sINT && b.sym == sINT) { o.i = (I)((U)a.i op (U)b.i); o.sym = sINT; return 1; } \
	if (isnum(a) && isnum(b)) { o.d = toF(a) op toF(b); o.sym = sFLT; return 1; } return c->binop(c, sy, ln, &o, &a, &b); } \
	OUTL int o_##name(C *c, void *ln, Val &o, const Val &a, const Val &b) { return name(c, ln, o, a, b); }
#define REL(name, op, sy) INL int name(C *c, void *ln, I &o, const Val &a, const Val &b) { \
	if (a.sym == sINT && b.sym == sINT) { o = a.i op b.i; return 1; } \
	if (isnum(a) && isnum(b)) { o = toF(a) op toF(b); return 1; } Val t; if (!c->binop(c, sy, ln, &t, &a, &b)) return 0; o = t.i; return 1; } \
	OUTL int o_##name(C *c, void *ln, I &o, const Val &a, const Val &b) { return name(c, ln, o, a, b); }

INL void hold(C *c, Val &v) { if (!v.own && (v.sym == sSTR || v.sym == sOBJ)) c->dup(&v); } // See C::pget.
INL void holdobj(C *c, Val &v) { if (!v.own && v.sym == sOBJ) c->dup(&v); }
INL void holdstr(C *c, Val &v) { if (!v.own && v.sym == sSTR) c->dup(&v); }
INL int getitem(C *c, Val &o, Val &t, Val &k) // Returns 0 if nothing was done.
{
	if (t.sym == sOBJ && k.sym == sINT && *(void **)t.o == c->vtArray && *(void **)((char *)t.o + c->oBase) == c->arrayBase && (U)(k.i - 1) < *(U4 *)((char *)t.o + c->oLength))
	{
		char *it = *(char **)((char *)t.o + c->oItems) + (Z)(k.i - 1) * 16; int s = *(int *)(it + 8);
		if (s == sINT || s == sFLT || s == sOBJ) { o.i = *(I *)it; o.sym = s; o.own = 0; return 1; }
		if (s == sSTR) { Z *d = *(Z **)it; o.s = (wchar_t *)(d + 2); o.len = d[1]; o.sym = s; o.own = 0; return 1; }
	}
	return 0;
}
INL int setitem(C *c, Val &t, Val &v, Val &k)
{
	if (t.sym == sOBJ && k.sym == sINT && isnum(v) && *(void **)t.o == c->vtArray && *(void **)((char *)t.o + c->oBase) == c->arrayBase && (U)(k.i - 1) < *(U4 *)((char *)t.o + c->oLength))
	{
		char *it = *(char **)((char *)t.o + c->oItems) + (Z)(k.i - 1) * 16; int s = *(int *)(it + 8);
		if (s == sINT || s == sFLT || s == sMISSING) { *(I *)it = v.i; *(int *)(it + 8) = v.sym; return 1; }
	}
	return 0;
}
OUTL int o_getitem(C *c, Val &o, Val &t, Val &k) { return getitem(c, o, t, k); }
OUTL int o_setitem(C *c, Val &t, Val &v, Val &k) { return setitem(c, t, v, k); }
// Call stack for Error.Stack and A_ThisFunc.
INL void *enter(C *c, Udf &u, void *fn, void *ln, void **&pf, void *self)
{
	u.func = fn; u.backup = 0; u.count = 0; u.self = self;
	Stk *s = c->stk; if (COLD(s->top == s->bound, 0)) c->expand(s);
	if (s->top >= s->bottom) s->top->line = *c->line;
	Ent *e = ++s->top; e->line = ln; e->u = &u; e->type = 2;
	pf = (void **)((char *)*c->pg + c->oFunc); void *prev = *pf; *pf = fn; return prev;
}
INL void leave(C *c, void **pf, void *prev) { *pf = prev; Stk *s = c->stk; if (--s->top >= s->bottom) *c->line = s->top->line; }
// Messages are checked whenever GetTickCount() has changed (KUSER_SHARED_DATA.TickCount), as the interpreter checks them only
// if some ms have passed since the last time.  The runtime resets c->tick after calling something which may need it earlier.
#define TICK (*(volatile U4 *)(Z)0x7FFE0320)

// ---- Built-in functions.  They return 0 if nothing was done, so that the function itself must be called (gcall).
#ifdef _WIN64
typedef double V2F __attribute__((vector_size(16)));
INL I f2i(C *c, F x) { return __builtin_ia32_cvttsd2si64((V2F){ x, 0 }); }
#else
INL I f2i(C *c, F x) { return c->f2i(x); }
#endif
template<class... A> __attribute__((noinline, cold)) static int gcall(C *c, void **cs, void *ln, Val *out, Val *f, A... a)
{
	Val v[] = { mk(a)... }, *p[sizeof...(a)];
	for (int i = 0; i < (int)sizeof...(a); ++i) p[i] = &v[i];
	return c->call(c, cs, ln, out, f, p, sizeof...(a), 0, 0);
}
INL bool isI(I) { return 1; } INL bool isI(F) { return 0; } INL bool isI(const Val &v) { return v.sym == sINT; }
INL bool isN(I) { return 1; } INL bool isN(F) { return 1; } INL bool isN(const Val &v) { return isnum(v); }
INL I gI(I x) { return x; } INL I gI(F x) { return 0; } INL I gI(const Val &v) { return v.i; }
INL F gF(I x) { return (F)x; } INL F gF(F x) { return x; } INL F gF(const Val &v) { return toF(v); }
INL bool isS(I) { return 0; } INL bool isS(F) { return 0; } INL bool isS(const Val &v) { return v.sym == sSTR; }
INL void put(I &o, I x) { o = x; } INL void put(I &o, F x) {} INL void put(F &o, F x) { o = x; } INL void put(F &o, I x) {}
INL void put(Val &o, I x) { o.i = x; o.sym = sINT; } INL void put(Val &o, F x) { o.d = x; o.sym = sFLT; }
INL Z slen(const Val &v) { Z n = v.len; if (n == (Z)-1) for (n = 0; v.s[n]; ++n); return n; }

template<class R, class A> INL int b_abs(C *c, R &o, const A &a) { if (!isN(a)) return 0; if (isI(a)) put(o, gI(a) < 0 ? (I)(0 - (U)gI(a)) : gI(a)); else put(o, __builtin_fabs(gF(a))); return 1; }
template<class R, class A, class B> INL int b_mod(C *c, R &o, const A &a, const B &b)
{
	if (isI(a) && isI(b)) { I y = gI(b); if (!y) return 0; put(o, y == -1 ? 0 : gI(a) % y); return 1; }
	if (!isN(a) || !isN(b) || gF(b) == 0) return 0;
	put(o, c->fmod(gF(a), gF(b))); return 1;
}
template<class R, class... A> INL int b_minmax(C *c, bool min, R &o, const A &...a)
{
	if (!(isN(a) && ...)) return 0;
	I i = 0; F d = 0; bool ni = 1, nd = 1;
	([&] { if (isI(a)) { if (ni || (min ? gI(a) < i : gI(a) > i)) ni = 0, i = gI(a); } else if (nd || (min ? gF(a) < d : gF(a) > d)) nd = 0, d = gF(a); }(), ...);
	if (nd || !ni && (min ? i < d : i > d)) put(o, i); else put(o, d);
	return 1;
}
template<class A> INL int b_floor(C *c, I &o, const A &a, int kind) // 0 Floor, 1 Ceil, 2 Round
{
	if (isI(a)) { I x = gI(a); if (x > 1LL << 50 || x < -(1LL << 50)) return 0; o = x; return 1; }
	if (!isN(a)) return 0;
	F x = gF(a); if (!(x > -0x1p50 && x < 0x1p50)) return 0;
	if (kind == 2) { kind = !(x >= 0); x += kind ? -0.5 : 0.5; }
	I i = f2i(c, x); if (kind ? (F)i < x : (F)i > x) i += kind ? 1 : -1;
	o = i; return 1;
}
template<class A> INL int b_sqrt(C *c, F &o, const A &a) { if (!isN(a) || gF(a) < 0) return 0; o = __builtin_sqrt(gF(a)); return 1; }
template<class A> INL int b_math(C *c, F &o, const A &a, int f)
{
	if (!isN(a)) return 0;
	F x = gF(a); if ((f == mASIN || f == mACOS) && (x > 1 || x < -1) || f >= mLOG && x < 0) return 0;
	o = c->math[f](x); return 1;
}
INL int b_int(C *c, I &o, I a) { o = a; return 1; }
INL int b_int(C *c, I &o, F a) { o = f2i(c, a); return 1; }
INL int b_int(C *c, I &o, const Val &a) { if (a.sym == sINT) { o = a.i; return 1; } if (a.sym == sFLT) { o = f2i(c, a.d); return 1; } return a.sym == sSTR && c->toint(&a, &o); }
INL int b_num(C *c, Val &o, const Val &a) { if (isnum(a)) { num(o, a); return 1; } return a.sym == sSTR && c->tonum(&a, &o); }
INL int b_float(C *c, F &o, const Val &a) { if (isnum(a)) { o = toF(a); return 1; } return a.sym == sSTR && c->todbl(&a, &o); }
INL int b_isnum(C *c, I &o, const Val &a, int kind) // see C::numeric
{
	switch (a.sym) { case sINT: o = kind < 2; return 1; case sFLT: o = kind > 0; return 1; case sOBJ: o = 0; return 1; case sSTR: o = c->numeric(&a, kind); return 1; } return 0;
}
INL int b_isobj(C *c, I &o, const Val &a) { o = a.sym == sOBJ; return a.sym != sMISSING; }
INL int b_strlen(C *c, I &o, const Val &a) { if (a.sym != sSTR) return 0; o = slen(a); return 1; }
template<class P, class N> INL int b_substr(C *c, Val &o, const Val &s, const P &pos, const N &n, bool all)
{
	if (s.sym != sSTR || !isI(pos) || !isI(n)) return 0;
	SP len = slen(s), at = (SP)gI(pos), x = (SP)gI(n);
	o.sym = sSTR; o.own = 0; o.s = c->K[0].s; o.len = 0;
	if (at > len || !at) return 1;
	if (at < 0) { at += len; if (at < 0) at = 0; } else --at;
	len -= at;
	if (all) x = len; else if (x < 0) x += len; else if (x > len) x = len;
	if (x > 0) { o.s = s.s + at; o.len = (Z)x; }
	return 1;
}
INL int b_ord(C *c, I &o, const Val &s)
{
	if (s.sym != sSTR) return 0;
	Z n = s.len; if (!n) { o = 0; return 1; }
	o = s.s[0];
	if ((o & 0xFC00) == 0xD800 && n > 1 && (s.s[1] & 0xFC00) == 0xDC00) o = ((o - 0xD800) << 10) + (s.s[1] - 0xDC00) + 0x10000;
	return 1;
}
template<class A> INL int b_chr(C *c, Val &o, const A &a) { if (!isI(a) || (U)gI(a) > 255) return 0; o.s = (wchar_t *)c->chars + 2 * gI(a); o.len = 1; o.sym = sSTR; o.own = 0; return 1; }
template<class A> INL int b_instr(C *c, I &o, const Val &h, const Val &n, int cs, const A &start) { return h.sym == sSTR && n.sym == sSTR && isI(start) && (SP)gI(start) > 0 && c->instr(&h, &n, cs, (SP)gI(start), &o); }
INL int b_trim(C *c, Val &o, const Val &s, const Val *omit, int type) { if (s.sym != sSTR || omit && omit->sym != sSTR) return 0; o.own = 0; c->trim(&o, &s, omit, type); return 1; }
template<class A> INL int address(C *c, Z &p, const Val &b, const A &off, int size)
{
	Z end = (Z)-1;
	if (b.sym == sOBJ) { if (*(void **)b.o != c->vtBuffer) return 0; p = *(Z *)((char *)b.o + c->oData); end = p + *(Z *)((char *)b.o + c->oSize); }
	else if (b.sym == sINT) p = (Z)b.i; else return 0;
	if (!isI(off)) return 0;
	p += (Z)gI(off); return p >= 65536 && p + size <= end;
}
template<class T, class R, class B, class A> INL int b_numget(C *c, R &o, const B &b, const A &off) { Z p; if (!address(c, p, mk(b), off, sizeof(T))) return 0; put(o, (R)*(T *)p); return 1; } // T: signed char, not char
template<class T, class V, class B, class A> INL int b_numput(C *c, I &o, const V &v, const B &b, const A &off, bool flt)
{
	Z p; if (!isN(v) || !address(c, p, mk(b), off, sizeof(T))) return 0;
	if (flt) *(T *)p = (T)gF(v); else *(T *)p = (T)(isI(v) ? gI(v) : f2i(c, gF(v)));
	o = p + sizeof(T); return 1;
}
INL int b_replace(C *c, Val &o, const Val &s, const Val &from, const Val &to, int cs) { return s.sym == sSTR && from.sym == sSTR && to.sym == sSTR && c->replace(&o, &s, &from, &to, cs); }
INL int b_split(C *c, Val &o, const Val &s, const Val *d, const Val *omit) { return s.sym == sSTR && (!d || d->sym == sSTR) && (!omit || omit->sym == sSTR) && c->split(&o, &s, d, omit); }
INL int b_case(C *c, Val &o, const Val &s, int upper) { return s.sym == sSTR && c->strcase(&o, &s, upper); }
template<class A> INL int b_round(C *c, Val &o, const A &a, I places) { return isN(a) && c->round(&o, gF(a), places); }
// Equality of two strings, which needn't be terminated.
INL int seq(C *c, I &o, const Val &a, const Val &b, bool cs, bool neg)
{
	if (a.sym != sSTR || b.sym != sSTR) return 0;
	if (cs ? a.len != b.len && a.len != (Z)-1 && b.len != (Z)-1 : (((a.len ? a.s[0] : 0) ^ (b.len ? b.s[0] : 0)) & ~0x20) != 0) o = neg;
	else o = c->streq(&a, &b, cs) != neg;
	return 1;
}
OUTL int o_seq(C *c, I &o, const Val &a, const Val &b, bool cs, bool neg) { return seq(c, o, a, b, cs, neg); }
// Whether it is an empty string.
INL int isempty(const Val &a, bool cs) { return a.sym == sSTR && (!a.len || !cs && !a.s[0] || a.len == (Z)-1 && !a.s[0]); }
#define POLL if (COLD(TICK != c->tick, 0) && !c->poll(c, 1024)) // The number of lines executed since the last time is a guess.
#define POLLIN if (COLD(TICK != c->tick, 0) && !c->poll(c, 100))
#define SHOK(n) ((U)(n) < 64)
#endif
