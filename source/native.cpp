// AutoHotkey_H native code: the runtime side.  Generated code (native_gen.cpp) calls the functions in
// struct C (native_rt.h) for everything which is not arithmetic, control flow or simple data access.
#include "stdafx.h"
#include "globaldata.h"
#include "script.h"
#include "script_object.h"
#include "script_func_impl.h"
#include "application.h"
#include "TextIO.h"
#include "Debugger.h"
#include "native_rt.h"
#include "native.h"
#ifndef NATIVE_V20
#define NATIVE_GETVIRTUAL(v, r) (v)->Get(r)
#endif
#include "qmath.h"
#include <algorithm>
#include "native_official.h"

LPTSTR g_NativeModule, g_NativeEmit;
HMODULE g_NativeTarget;

struct AddressList { ExprTokenType **token; int count, capacity; bool sorted; };
thread_local bool g_NativeAdding;
static thread_local AddressList sAddress, sAddedAddress; // sAddedAddress: of the code which was added last at run time (addScript, ahkExec)

void NativeMarkAddress(ExprTokenType *aToken)
{
	auto &list = g_NativeAdding ? sAddedAddress : sAddress;
	list.sorted = false;
	if (list.count == list.capacity)
		list.token = (ExprTokenType **)realloc(list.token, (list.capacity = list.capacity * 2 + 64) * sizeof(ExprTokenType *));
	list.token[list.count++] = aToken;
}
bool NativeIsAddress(ExprTokenType *aToken)
{
	auto compare = [](const void *a, const void *b) { auto x = *(ExprTokenType **)a, y = *(ExprTokenType **)b; return x < y ? -1 : x > y; };
	for (auto list : { &sAddress, &sAddedAddress })
	{
		if (!list->count)
			continue;
		if (!list->sorted)
			qsort(list->token, list->count, sizeof(ExprTokenType *), compare), list->sorted = true;
		if (bsearch(&aToken, list->token, list->count, sizeof(ExprTokenType *), compare))
			return true;
	}
	return false;
}
void NativeAdding(bool aBegin)
{
	if (g_NativeAdding = aBegin)
		sAddedAddress.count = 0;
}
bool g_NativeTargetIsBin;

#define TOK(v) (*(ExprTokenType *)(v))
#define LINE(p) ((Line *)(p))
#define SETLINE(c, ln) (g_script->mCurrLine = LINE(ln))

static_assert(offsetof(Val, sym) == offsetof(ExprTokenType, symbol) && offsetof(Val, len) == offsetof(ExprTokenType, marker_length)
	&& sizeof(Val) == sizeof(ExprTokenType), "Val must match ExprTokenType");
static_assert(sSTR == SYM_STRING && sINT == SYM_INTEGER && sFLT == SYM_FLOAT && sMISSING == SYM_MISSING && sVAR == SYM_VAR && sOBJ == SYM_OBJECT, "");
static_assert(sizeof(Udf) == sizeof(UDFCallInfo) && offsetof(Udf, count) == offsetof(UDFCallInfo, backup_count), "");
#ifdef CONFIG_DEBUGGER
static_assert(sizeof(Ent) == sizeof(DbgStack::Entry) && offsetof(Ent, type) == offsetof(DbgStack::Entry, type) && DbgStack::SE_UDF == 2, "");
static_assert(offsetof(Stk, bound) == offsetof(DbgStack, mTopBound) && offsetof(Stk, top) == offsetof(DbgStack, mTop), "");
#endif
static_assert(aDIRTY == VAR_ATTRIB_CONTENTS_OUT_OF_DATE && aUNINIT == VAR_ATTRIB_UNINITIALIZED && aNOTNUM == VAR_ATTRIB_NOT_NUMERIC && aINT == VAR_ATTRIB_IS_INT64
	&& aFLT == VAR_ATTRIB_IS_DOUBLE && aOBJ == VAR_ATTRIB_IS_OBJECT && tALIAS == VAR_ALIAS && tNORMAL == VAR_NORMAL && tCONST == VAR_CONSTANT, "");

struct NativeVarCheck : Var // Var's layout is private.
{
	static_assert(offsetof(Var, mContentsInt64) == offsetof(VarL, i) && offsetof(Var, mCharContents) == offsetof(VarL, s) && offsetof(Var, mByteLength) == offsetof(VarL, blen)
		&& offsetof(Var, mAttrib) == offsetof(VarL, attrib) && offsetof(Var, mType) == offsetof(VarL, type) && sizeof(Var) == sizeof(VarL), "VarL must match Var");
};

struct NativeCode // UserFunc::mNative, Script::mModuleNative
{
	C *c;
	NEntry body;
	const NFunc **spec; int count;
	void **owner; // The pointer to this
	NativeCode *next, *prev; // Of the same context
};

// What the code of one script (NativeInfo) needs when it runs in this thread.  A script usually has one, but can also use functions
// of others which have the same text.
struct Context
{
	Context *next, **prev; // prev: the pointer to this
	NativeCode *code;
	C c; // Has a variable size.
};
static thread_local Context *sContexts;
static Context *ContextOf(C *aC) { return (Context *)((char *)aC - offsetof(Context, c)); }

struct NativeAccess // friend of Object, Array and Line
{
	static bool CatchThis(Line *l, ExprTokenType &t) { return l->CatchThis(t); }
	static ResultType SwitchCase(Line *l, ExprTokenType &v, SymbolType n, ExprTokenType &k, StringCaseSenseType cs) { return l->EvaluateSwitchCase(v, n, k, cs); }
	typedef Object::FieldType Field;
	static Field *Find(Object *o, LPTSTR n) { return o->FindField(n); }
	static size_t BaseOffset() { return offsetof(Object, mBase); }
	static size_t ItemsOffset() { return offsetof(Array, mItem); }
	static size_t LengthOffset() { return offsetof(Array, mLength); }
	struct Buffer : BufferObject { static size_t Data() { return offsetof(Buffer, mData); } static size_t Size() { return offsetof(Buffer, mSize); } };
	static bool NoOwnProps(Object *o) { return !o->mFields.Length(); }
	static Object::Variant *Items(Array *a) { return a->mItem; }
};
BIF_DECL(Any___Init);

void NativeArrayChanged(IObject *aObject)
{
	for (auto x = sContexts; x; x = x->next)
		if (aObject == Array::sPrototype || *(void **)aObject == x->c.vtArray)
			x->c.vtArray = (void *)1;
}

void NativeBaseChanged()
{
	for (auto x = sContexts; x; x = x->next)
		++x->c.epoch;
}

static inline int Fail(C *c, ResultType r) { c->res = r; return 0; }
#ifdef NATIVE_V20
static inline void Blank(Val *v) { if (v->sym == SYM_MISSING) v->s = _T(""), v->len = 0, v->sym = SYM_STRING; } // An expression whose error OnError ignored yields "".
#endif

// Memory for short strings, which is kept for reuse.  Such strings are never given to the interpreter.
static const size_t sStrSize[] = { 32, 128 }; // For Val::own = 2 and 3
static thread_local void *sStrFree[_countof(sStrSize)];

static __forceinline LPTSTR StrAlloc(size_t aChars, int &aOwn) // Including the terminator
{
	if (aChars > 128)
		return aOwn = 1, tmalloc(aChars);
	int i = aChars > 32;
	aOwn = i + 2;
	void *p = sStrFree[i];
	if (!p)
		return tmalloc(sStrSize[i]);
	sStrFree[i] = *(void **)p;
	return (LPTSTR)p;
}
void NativeFreeStrings()
{
	for (auto &first : sStrFree)
		while (void *p = first)
			first = *(void **)p, free(p);
}
static __forceinline size_t StrRoom(int aOwn, size_t aLength) { return aOwn > 1 ? sStrSize[aOwn - 2] : aLength + 1; }
static __forceinline void StrFree(void *p, int aOwn)
{
	if (aOwn < 2)
		return free(p);
	*(void **)p = sStrFree[aOwn - 2];
	sStrFree[aOwn - 2] = p;
}
static __forceinline void Copy(LPTSTR d, LPCTSTR s, size_t n)
{
	if (n > 12)
		tmemcpy(d, s, n);
	else
		while (n--)
			*d++ = *s++;
}

static void rDup(Val *v);
// Make a result independent of any buffer.
static void Keep(Val *out, ResultToken &r)
{
	out->i = r.value_int64;
	out->own = 0;
	out->sym = r.symbol;
	if (r.symbol == SYM_VAR) // Map.Get(key, var), for instance
	{
		r.var->ToTokenSkipAddRef(TOK(out));
		if (out->sym == SYM_STRING)
			out->len = (Z)r.var->Length();
		rDup(out);
	}
	else if (r.symbol == SYM_OBJECT)
		out->own = 1;
	else if (r.symbol == SYM_STRING)
	{
		size_t n = r.marker_length == -1 ? _tcslen(r.marker) : r.marker_length;
		out->len = (Z)n;
		if (r.mem_to_free)
			out->own = 1;
		else if (!n)
			out->s = _T("");
		else
		{
			LPTSTR p = StrAlloc(n + 1, out->own);
			Copy(p, r.marker, n);
			p[n] = '\0';
			out->s = p;
		}
	}
}

static void rFree(Val *v)
{
	int s = v->sym, own = v->own; void *o = v->o;
	v->own = 0, v->sym = SYM_MISSING, v->i = 1;
	if (s == SYM_OBJECT)
		((IObject *)o)->Release();
	else if (s == SYM_STRING)
		StrFree(o, own);
}

static void rDup(Val *v) // Make v own its value.
{
	if (v->own)
		return;
	if (v->sym == SYM_OBJECT)
		((IObject *)v->o)->AddRef(), v->own = 1;
	else if (v->sym == SYM_STRING)
	{
		size_t n = v->len == (Z)-1 ? _tcslen(v->s) : v->len;
		LPTSTR p = StrAlloc(n + 1, v->own);
		Copy(p, v->s, n);
		p[n] = '\0';
		v->s = p, v->len = (Z)n;
	}
}

static int rAssign(Loc *d, Val *s)
{
	Val old = *d, v = *s;
	Z cap = 0;
	if (v.sym == old.sym && v.o == old.o && old.own && (v.sym != SYM_STRING || v.len == old.len)) // x := x
		return 1;
	if (s->own)
		s->own = 0;
	else if (v.sym == SYM_STRING && old.sym == SYM_STRING && old.own && v.s != old.s) // Reuse the variable's memory.
	{
		size_t n = v.len == (Z)-1 ? _tcslen(v.s) : v.len;
		if (n < d->cap && (n > 100 || d->cap < 4096))
		{
			tmemmove(d->s, v.s, n);
			d->s[n] = '\0';
			d->len = (Z)n;
			return 1;
		}
		rDup(&v);
	}
	else
		rDup(&v);
	if (v.sym == SYM_STRING)
	{
		if (v.len == (Z)-1)
			v.len = (Z)_tcslen(v.s);
		cap = (Z)StrRoom(v.own, v.len);
	}
	*(Val *)d = v; // rDup() or the previous owner has set v.own.
	d->own = v.sym == SYM_STRING || v.sym == SYM_OBJECT ? v.own : 0;
	d->cap = cap;
	if (old.own)
		rFree(&old);
	return 1;
}

static int rErr(C *c, int code, void *ln, void *var)
{
	SETLINE(c, ln);
	switch (code)
	{
	case eDIV0: return Fail(c, g_script->RuntimeError(ERR_DIVIDEBYZERO, nullptr, FAIL_OR_OK, LINE(ln), ErrorPrototype::ZeroDivision));
	case eUNSET: return Fail(c, g_script->VarUnsetError((Var *)var));
	default: return Fail(c, LINE(ln)->LineError(ERR_EXPR_EVAL, FAIL_OR_OK, _T("")));
	}
}

static int TypeErr(C *c, LPCTSTR aExpected, const Val *v)
{
	ResultToken r;
	r.SetResult(OK);
	r.TypeError(aExpected, TOK(v));
	return Fail(c, r.Result());
}

static int UnsetReturn(C *c, void **cs, bool aItem)
{
	ResultToken r;
	r.SetResult(OK);
	r.Error(aItem ? ERR_ITEM_UNSET : ERR_RETURNED_UNSET, (LPCTSTR)cs[1], aItem ? ErrorPrototype::UnsetItem : ErrorPrototype::Unset);
	return Fail(c, r.Result());
}
static int rUnsetRet(C *c, void **cs, void *ln)
{
	SETLINE(c, ln);
	return UnsetReturn(c, cs, false);
}

// What follows a call.
static __forceinline int Result(C *c, void **csp, void *ln, void *after, Val *out, ResultToken &r, ResultType result, IObject *func, ExprTokenType &this_token, int flags, LPTSTR name, int mode, bool aSet)
{
	func->Release();
	c->tick = ~*(volatile U4 *)(Z)0x7FFE0320; // It may have been Critical or Pause, for instance.
	if (result == FAIL || result == EARLY_EXIT)
	{
		SETLINE(c, after);
		return Fail(c, result);
	}
	if (result == INVOKE_NOT_HANDLED)
	{
		if (!(flags & EIF_UNSET_PROP))
		{
			r.UnknownMemberError(this_token, flags, name);
			return Fail(c, r.Result());
		}
		r.Unset();
	}
	SETLINE(c, after);
	if (aSet)
	{
		r.Free();
		return 1;
	}
	if (r.symbol == SYM_MISSING && !(flags & EIF_UNSET_RETURN))
	{
		if (r.unset_kind == UnsetKind::Blank && g_script->BackCompatMode())
			r.SetValue(_T(""), 0);
		else if (!((mode & mMISSOK) && r.unset_kind == UnsetKind::Blank))
			return UnsetReturn(c, csp, (flags & IT_BITMASK) == IT_GET && !name);
	}
	Keep(out, r);
	if (r.symbol == SYM_MISSING)
		out->i = r.unset_kind == UnsetKind::Blank ? 0 : 1;
	return 1;
}

// DynaCall treats a string in a variable differently, so give it variables.  Returns the number of strings.
static int VarParams(IObject *aFunc, ExprTokenType *aParam[], int aCount, int aMask, Val **p, ExprTokenType *aToken, Var *aVar)
{
	int n = 0;
	for (int i = 0; i < aCount && i < 16; ++i)
		if (aMask >> i & 1 && p[i]->sym == SYM_STRING && false)
		{
			auto v = new (&aVar[i]) Var();
			v->Assign(p[i]->s, p[i]->len);
			aToken[i].SetVar(v);
			aParam[i] = &aToken[i];
			++n;
		}
	return n;
}

static int Invoke(C *c, void **csp, void *ln, Val *out, Val *target, Val **p, int n, Val *member, int mode, bool aSet)
{
	CallSite *cs = (CallSite *)*csp;
	int flags = cs->flags & ~(EIF_LEAVE_PARAMS | EIF_STACK_MEMBER);
	void *after = c->after ? c->after : ln;
	c->after = nullptr;
	LPTSTR name = cs->member;
	TCHAR name_buf[MAX_NUMBER_SIZE];
	SETLINE(c, ln);
	if (member && member->sym != SYM_MISSING)
	{
		name = TokenToString(TOK(member), name_buf);
		if (!*name && TokenToObject(TOK(member)))
			return TypeErr(c, _T("String"), member);
	}
	IObject *func = cs->func;
	ExprTokenType this_token;
	if (func)
		this_token.SetValue(func);
	else
	{
		this_token.CopyValueFrom(TOK(target));
		if (mode & mSUPER)
		{
			func = g->CurrentFunc->mClass->Base();
			flags |= IF_SUPER;
		}
		else if (target->sym == SYM_OBJECT)
		{
			func = (IObject *)target->o;
			if (name && *(void **)func == c->vtObject)
			{
				if (!n && (flags & IT_BITMASK) == IT_GET)
				{
					auto f = NativeAccess::Find((Object *)func, name);
					if (f && (f->symbol == SYM_INTEGER || f->symbol == SYM_FLOAT))
					{
						out->i = f->n_int64, out->sym = f->symbol, out->own = 0;
						return 1;
					}
				}
				else if (n == 1 && aSet && (p[0]->sym == SYM_INTEGER || p[0]->sym == SYM_FLOAT))
				{
					auto f = NativeAccess::Find((Object *)func, name);
					if (f && (f->symbol == SYM_INTEGER || f->symbol == SYM_FLOAT))
					{
						f->n_int64 = p[0]->i, f->symbol = (SymbolType)p[0]->sym;
						return 1;
					}
				}
			}
		}
		else if (target->sym == SYM_VAR && (func = TokenToObject(TOK(target))))
			;
		else if (target->sym != SYM_MISSING)
		{
			func = Object::ValueBase(TOK(target));
			flags |= IF_SUBSTITUTE_THIS;
		}
		if (!func)
			return rErr(c, eEXPR, ln, nullptr);
	}

	TCHAR buf[MAX_NUMBER_SIZE];
	ResultToken r;
	r.InitResult(buf);
	func->AddRef();
	if (mode >> 8 && !(flags & EIF_VARIADIC))
	{
		ExprTokenType token[16], *param[16];
		alignas(Var) char vars[16][sizeof(Var)];
		if (n <= 16)
		{
			memcpy(param, p, n * sizeof(*param));
			if (VarParams(func, param, n, mode >> 8, p, token, (Var *)vars))
			{
				auto result = func->Invoke(r, flags, name, this_token, param, n);
				for (int i = 0; i < n; ++i)
					if (param[i] == &token[i])
					{
						auto v = (Var *)vars[i];
						if (p[i]->own && v->Length() <= p[i]->len) // The function may have changed it.
							tmemcpy(p[i]->s, v->Contents(), v->Length() + 1), p[i]->len = (Z)v->Length();
					}
				int ok = Result(c, csp, ln, after, out, r, result, func, this_token, flags, name, mode, aSet);
				for (int i = 0; i < n; ++i) // Not before, since a string returned could be that of a variable.
					if (param[i] == &token[i])
						((Var *)vars[i])->Free(VAR_ALWAYS_FREE);
				return ok;
			}
		}
	}
	ResultType result = (flags & EIF_VARIADIC) ? VariadicCall(func, r, flags, name, this_token, (ExprTokenType **)p, n)
		: func->Invoke(r, flags, name, this_token, (ExprTokenType **)p, n);
	return Result(c, csp, ln, after, out, r, result, func, this_token, flags, name, mode, aSet);
}

static NEntry Choose(NativeCode &nf, int count, const char *type) // The most specific version for these arguments
{
	NEntry entry = nullptr;
	int best = -1;
	for (int s = 0; s < nf.count; ++s)
	{
		int score = 0;
		for (int i = 0; i < count && score >= 0; ++i)
		{
			char t = nf.spec[s]->types[i];
			score = t == type[i] ? score + (t == 'D' ? 1 : 3) : t == 'D' ? score : t == 'N' && type[i] != 'D' ? score + 2 : -1;
		}
		if (score > best)
			best = score, entry = nf.spec[s]->fn;
	}
	return entry;
}

static bool IsRef(const Val *v);
#include "native_fast.h"

static int rCall(C *c, void **cs, void *ln, Val *out, Val *target, Val **p, int n, Val *member, int mode)
{
	auto &site = *(CallSite *)*cs;
	if (c->after) // The following don't use it.
		return Invoke(c, cs, ln, out, target, p, n, member, mode, false);
	if (site.func && !member && (site.flags & (IT_BITMASK | EIF_VARIADIC)) == IT_CALL && site.func->IsBuiltIn() && !site.func->HasOwnProps())
		return NativeFast::BuiltIn(c, cs, ln, out, site.func, p, n, site.flags, mode);
	if (member && !n && member->sym == SYM_STRING && target->sym == SYM_OBJECT && *(void **)target->o == c->vtObject // target.%member%
		&& (((CallSite *)*cs)->flags & (IT_BITMASK | EIF_VARIADIC)) == IT_GET && !(mode & mSUPER))
	{
		auto f = NativeAccess::Find((Object *)target->o, member->s);
		if (f && (f->symbol == SYM_INTEGER || f->symbol == SYM_FLOAT || f->symbol == SYM_STRING || f->symbol == SYM_OBJECT))
		{
			NativeFast::FromItem(out, *f);
			rDup(out);
			return 1;
		}
	}
	return Invoke(c, cs, ln, out, target, p, n, member, mode, false);
}
static int rSet(C *c, void **cs, void *ln, Val *target, Val **p, int n, Val *member, int mode)
{
	if (member && !c->after && n == 1 && member->sym == SYM_STRING && target->sym == SYM_OBJECT && *(void **)target->o == c->vtObject
		&& !(((CallSite *)*cs)->flags & EIF_VARIADIC) && !(mode & mSUPER))
	{
		auto f = NativeAccess::Find((Object *)target->o, member->s);
		if (f && NativeFast::Store(*f, p[0], 0))
			return 1;
	}
	return Invoke(c, cs, ln, nullptr, target, p, n, member, mode, true);
}

// Evaluate an operator with the interpreter's own code, for everything the callers don't handle themselves.
static int Evaluate(C *c, int op, void *ln, Val *out, const Val *a, const Val *b)
{
	ExprTokenType pf[4];
	int n = 0;
	alignas(Var) char unset[sizeof(Var)];
	for (auto v : { a, b })
		if (v && v->sym == SYM_MISSING) // See Piece().
			pf[n++].SetVar(new (unset) Var(), VARREF_LVALUE);
		else if (v)
			pf[n++].CopyValueFrom(TOK(v));
	pf[n].value_int64 = 0;
	pf[n++].symbol = (SymbolType)op;
	pf[n].symbol = SYM_INVALID;
	ArgStruct arg;
	arg.type = ARG_TYPE_NORMAL, arg.is_expression = true, arg.length = 0, arg.text = _T(""), arg.deref = nullptr
		, arg.postfix = pf, arg.max_stack = arg.max_alloc = 4;
	__declspec(align(8)) char copy[sizeof(Line)];
	memcpy(copy, c->after ? c->after : ln, sizeof(Line));
	c->after = nullptr;
	Line *line = (Line *)copy;
	line->mActionType = ACT_RETURN, line->mArg = &arg, line->mArgc = 1;
	SETLINE(c, ln);
	TCHAR buf[MAX_NUMBER_SIZE];
	ResultToken r;
	r.InitResult(buf);
	LPTSTR deref_buf = nullptr;
	size_t deref_size = 0;
	auto result = line->ExpandSingleArg(0, r, deref_buf, deref_size);
	SETLINE(c, ln);
	c->stk->top->line = ln; // An error object may have been created, which stores mCurrLine (&copy) there.
#ifdef NATIVE_V20
	// The interpreter yields "" if the error was ignored by OnError.  Otherwise only SYM_CONCAT, which isn't used with objects, yields a string.
	if (result != OK || r.symbol == SYM_STRING)
#else
	if (result != OK || r.symbol == SYM_MISSING) // Also if the error was ignored by OnError.
#endif
	{
		free(deref_buf);
		return Fail(c, result);
	}
	Keep(out, r);
	free(deref_buf);
	return 1;
}

static __forceinline size_t Length(const Val *v) { return v->len == (Z)-1 ? _tcslen(v->s) : v->len; }

static int rStrEq(const Val *a, const Val *b, int cs)
{
	size_t la = Length(a), lb = Length(b);
	if (cs)
		return la == lb && !tmemcmp(a->s, b->s, la);
	for (size_t i = 0; ; ++i) // Like _tcsicmp() in the "C" locale, which ends at a null character.
	{
		UINT x = i < la ? a->s[i] : 0, y = i < lb ? b->s[i] : 0;
		if (x != y)
		{
			if (x - 'A' < 26)
				x += 32;
			if (y - 'A' < 26)
				y += 32;
			if (x != y)
				return 0;
		}
		if (!x)
			return 1;
	}
}

static inline SymbolType QuickNumber(LPCTSTR s, Val &o)
{
	double d;
	int type = QuickNumber(s, o.i, d);
	if (type == PURE_FLOAT)
		o.d = d;
	return (SymbolType)type;
}

// The text of a string which might not be terminated.
struct Terminated
{
	LPTSTR s, mem = nullptr; TCHAR buf[64];
	Terminated(const Val *v) : s(v->s)
	{
		if (v->len == (Z)-1 || !s[v->len])
			return;
		s = v->len < _countof(buf) ? buf : (mem = tmalloc(v->len + 1));
		tmemcpy(s, v->s, v->len);
		s[v->len] = '\0';
	}
	~Terminated() { free(mem); }
};
static int rToInt(const Val *v, I *o)
{
	Terminated t(v);
	Val n;
	if (QuickNumber(t.s, n) == PURE_INTEGER)
		return *o = n.i, 1;
	if (!IsNumeric(t.s, TRUE, FALSE, TRUE))
		return 0;
	*o = ATOI64(t.s);
	return 1;
}
static int rToNum(const Val *v, Val *o)
{
	Terminated t(v);
	if (auto type = QuickNumber(t.s, *o))
		return o->sym = type, 1;
	ExprTokenType in(t.s);
	return TokenToDoubleOrInt64(in, TOK(o)) ? 1 : 0;
}
static int rToDbl(const Val *v, F *o)
{
	Terminated t(v);
	if (!IsNumeric(t.s, TRUE, FALSE, TRUE))
		return 0;
	*o = ATOF(t.s);
	return 1;
}
static int rNumeric(const Val *v, int kind)
{
	Terminated t(v);
	auto type = IsNumeric(t.s, TRUE, FALSE, kind != 0);
	return kind == 2 ? type == PURE_FLOAT : type != PURE_NOT_NUMERIC;
}
static int rInStr(const Val *h, const Val *n, int cs, I start, I *o)
{
	size_t length = Length(h), at = (size_t)min((U)start - 1, (U)length);
	if (!Length(n))
		return 0;
	LPTSTR found = cs ? _tcsstr(h->s + at, n->s) : tcscasestr(h->s + at, n->s);
	*o = found ? found - h->s + 1 : 0;
	return 1;
}
static void rTrim(Val *o, const Val *s, const Val *omit, int type) // 0 Trim, 1 LTrim, 2 RTrim
{
	size_t length = Length(s);
	LPTSTR result = s->s;
	LPCTSTR list = omit ? omit->s : _T(" \t");
	if (type != 2)
	{
		result = omit_leading_any(result, list, length);
		length -= result - s->s;
	}
	if (length && type != 1)
		length = omit_trailing_any(result, list, result + length - 1);
	o->s = result, o->len = (Z)length, o->sym = SYM_STRING;
}

static int rReplace(Val *o, const Val *s, const Val *from, const Val *to, int cs)
{
	LPTSTR result;
	size_t length = Length(s);
	StrReplace(s->s, from->s, to->s, cs ? SCS_SENSITIVE : SCS_INSENSITIVE, UINT_MAX, -1, &result, &length);
	if (!result)
		return 0;
	o->s = result, o->len = (Z)length, o->sym = SYM_STRING, o->own = result != s->s; // Otherwise it is a view.
	return 1;
}
FResult StrSplit(StrArg aInputString, ExprTokenType *aDelimiters, optl<StrArg> aOmitChars, optl<int> aMaxParts, IObject *&aRetVal);
static int rSplit(Val *o, const Val *s, const Val *delimiter, const Val *omit)
{
	IObject *result = nullptr;
	if (StrSplit(s->s, delimiter ? &TOK(delimiter) : nullptr, omit ? omit->s : nullptr, nullptr, result) != OK)
		return 0;
	o->o = result, o->sym = SYM_OBJECT, o->own = 1;
	return 1;
}
static int rStrCase(Val *o, const Val *s, int upper)
{
	size_t length = Length(s);
	o->s = StrAlloc(length + 1, o->own);
	o->s[length] = '\0';
	o->len = (Z)length, o->sym = SYM_STRING;
	size_t done = StrCaseAscii(o->s, s->s, length, upper != 0);
	if (done < length)
	{
		Copy(o->s + done, s->s + done, length - done);
		upper ? CharUpper(o->s + done) : CharLower(o->s + done);
	}
	return 1;
}
static int rRound(Val *o, F x, I places)
{
	TCHAR buf[64];
	int length = places > 0 && places < 10 ? RoundToText(x, (int)places, buf) : 0;
	if (!length)
		return 0;
	o->s = StrAlloc(length + 1, o->own);
	Copy(o->s, buf, length + 1);
	o->len = length, o->sym = SYM_STRING;
	return 1;
}

static inline SymbolType Number(const Val *v, Val &o) // The value of a number or numeric string
{
	switch (v->sym)
	{
	case SYM_INTEGER: case SYM_FLOAT:
		o.i = v->i, o.sym = v->sym;
		return (SymbolType)v->sym;
	case SYM_STRING:
		if (*v->s > '9') // It can't begin with that.
			return PURE_NOT_NUMERIC;
		if (auto type = QuickNumber(v->s, o))
			return (SymbolType)(o.sym = type);
		auto type = IsNumeric(v->s, TRUE, FALSE, TRUE);
		if (type == PURE_INTEGER)
			o.i = ATOI64(v->s);
		else if (type == PURE_FLOAT)
			o.d = ATOF(v->s);
		o.sym = type;
		return type;
	}
	return PURE_NOT_NUMERIC;
}

// The same results as those of ExpandExpression().  Whatever is an error is left to it.
static int rBinop(C *c, int op, void *ln, Val *out, const Val *a, const Val *b)
{
	if (a->sym == SYM_MISSING || b->sym == SYM_MISSING || a->sym == SYM_VAR || b->sym == SYM_VAR)
		return Evaluate(c, op, ln, out, a, b);
	bool equality = op == SYM_EQUAL || op == SYM_EQUALCASE || op == SYM_NOTEQUAL || op == SYM_NOTEQUALCASE, yes = op == SYM_EQUAL || op == SYM_EQUALCASE;
	Val x, y;
	if (equality)
	{
		out->own = 0, out->sym = SYM_INTEGER;
		if (a->sym == SYM_STRING && b->sym == SYM_STRING)
		{
			out->i = rStrEq(a, b, op == SYM_EQUALCASE || op == SYM_NOTEQUALCASE) == (int)yes;
			return 1;
		}
		if (a->sym == SYM_OBJECT || b->sym == SYM_OBJECT)
		{
			out->i = (a->sym == b->sym && a->o == b->o) == yes;
			return 1;
		}
		if (!Number(a, x) || !Number(b, y))
		{
			const Val *s = a->sym == SYM_STRING ? a : b, *n = s == a ? b : a;
			TCHAR buf[MAX_NUMBER_SIZE];
			if (!*s->s) // Never equal to the text of a number, except for a null character in a "==" comparison, which isn't either.
			{
				out->i = !yes;
				return 1;
			}
			Val text;
			size_t length;
			text.s = TokenToString(TOK(n), buf, &length), text.len = (Z)length;
			out->i = rStrEq(s, &text, op == SYM_EQUALCASE || op == SYM_NOTEQUALCASE) == (int)yes;
			return 1;
		}
	}
	else if (op == SYM_IS)
	{
		if (auto cls = b->sym == SYM_OBJECT ? dynamic_cast<Object *>((IObject *)b->o) : nullptr)
			if (IObject *prototype = cls->ClassGetPrototypeBackwardCompatible())
			{
				out->i = Object::HasBase(TOK(a), prototype), out->sym = SYM_INTEGER, out->own = 0;
				return 1;
			}
		return Evaluate(c, op, ln, out, a, b);
	}
	else if (!Number(a, x) || !Number(b, y))
		return Evaluate(c, op, ln, out, a, b);
	out->own = 0, out->sym = SYM_INTEGER;
	if (x.sym == SYM_INTEGER && y.sym == SYM_INTEGER && op != SYM_DIVIDE)
	{
		I l = x.i, r = y.i;
		switch (op)
		{
		case SYM_ADD: out->i = l + r; return 1;
		case SYM_SUBTRACT: out->i = l - r; return 1;
		case SYM_MULTIPLY: out->i = l * r; return 1;
		case SYM_EQUAL: case SYM_EQUALCASE: out->i = l == r; return 1;
		case SYM_NOTEQUAL: case SYM_NOTEQUALCASE: out->i = l != r; return 1;
		case SYM_GT: out->i = l > r; return 1;
		case SYM_LT: out->i = l < r; return 1;
		case SYM_GTOE: out->i = l >= r; return 1;
		case SYM_LTOE: out->i = l <= r; return 1;
		case SYM_BITAND: out->i = l & r; return 1;
		case SYM_BITOR: out->i = l | r; return 1;
		case SYM_BITXOR: out->i = l ^ r; return 1;
		case SYM_INTEGERDIVIDE:
			if (!r || r == -1)
				break;
			out->i = l / r;
			return 1;
		case SYM_POWER:
			if (r < 0 || !l && !r)
				break;
			out->i = pow_ll(l, r);
			return 1;
		}
	}
	else
	{
		F l = x.sym == SYM_FLOAT ? x.d : a->sym == SYM_STRING ? ATOF(a->s) : (F)x.i, r = y.sym == SYM_FLOAT ? y.d : b->sym == SYM_STRING ? ATOF(b->s) : (F)y.i;
		switch (op)
		{
		case SYM_EQUAL: case SYM_EQUALCASE: out->i = l == r; return 1;
		case SYM_NOTEQUAL: case SYM_NOTEQUALCASE: out->i = l != r; return 1;
		case SYM_GT: out->i = l > r; return 1;
		case SYM_LT: out->i = l < r; return 1;
		case SYM_GTOE: out->i = l >= r; return 1;
		case SYM_LTOE: out->i = l <= r; return 1;
		}
		out->sym = SYM_FLOAT;
		switch (op)
		{
		case SYM_ADD: out->d = l + r; return 1;
		case SYM_SUBTRACT: out->d = l - r; return 1;
		case SYM_MULTIPLY: out->d = l * r; return 1;
		case SYM_DIVIDE:
			if (r == 0.0)
				break;
			out->d = l / r;
			return 1;
		}
	}
	return Evaluate(c, op, ln, out, a, b);
}
static int rUnop(C *c, int op, void *ln, Val *out, const Val *a)
{
	return Evaluate(c, op, ln, out, a, nullptr);
}

// ---------------------------------------------------------------- strings

static __forceinline size_t Piece(const Val *v, TCHAR *buf, LPCTSTR &s)
{
	switch (v->sym)
	{
	case SYM_STRING:
		s = v->s;
		return v->len == (Z)-1 ? _tcslen(s) : v->len;
	case SYM_INTEGER:
	{
		U x = v->i < 0 ? 0 - (U)v->i : v->i;
		TCHAR *end = buf + 30, *q = end;
		*end = '\0'; // For Var::Append().
		do *--q = '0' + (TCHAR)(x % 10); while (x /= 10);
		if (v->i < 0)
			*--q = '-';
		s = q;
		return end - q;
	}
	default:
		s = buf;
		if (v->sym == SYM_MISSING) // A variable which the expression itself has unset after it was checked
			return *buf = '\0', 0;
		return FTOA(v->d, buf, MAX_NUMBER_SIZE);
	}
}

struct Pieces
{
	TCHAR (*num)[MAX_NUMBER_SIZE]; LPCTSTR *s; size_t *len; size_t total;
};
#define PIECES(ps, n, count) \
	Pieces ps; \
	ps.s = (LPCTSTR *)_alloca((n) * sizeof(LPCTSTR)), ps.len = (size_t *)_alloca((n) * sizeof(size_t)); \
	{ int nums = 0; for (int i_ = 0; i_ < (count); ++i_) nums += p[i_]->sym != SYM_STRING; ps.num = (TCHAR (*)[MAX_NUMBER_SIZE])_alloca((nums + 1) * sizeof(TCHAR[MAX_NUMBER_SIZE])); }

static int GetPieces(C *c, void *ln, Pieces &ps, int n, const Val **p)
{
	ps.total = 0;
	for (int i = 0, k = 0; i < n; ++i)
	{
		if (p[i]->sym == SYM_OBJECT)
		{
			SETLINE(c, ln);
			return TypeErr(c, _T("String"), p[i]);
		}
		ps.total += ps.len[i] = Piece(p[i], ps.num[k], ps.s[i]);
		k += p[i]->sym != SYM_STRING;
	}
	return 1;
}
static LPTSTR Join(LPTSTR d, Pieces &ps, int n)
{
	for (int i = 0; i < n; ++i)
		Copy(d, ps.s[i], ps.len[i]), d += ps.len[i];
	*d = '\0';
	return d;
}

static int rCat(C *c, void *ln, Loc *d, int append, int n, const Val **p)
{
	if (d->sym == SYM_MISSING)
		append = 0;
	if (append && n <= 4 && d->sym == SYM_STRING && d->own) // Most common: append strings and integers if there is room
	{
		LPCTSTR s[4]; size_t len[4], total = d->len + 1; TCHAR num[4][32];
		int i = 0;
		for (; i < n && (p[i]->sym == SYM_STRING || p[i]->sym == SYM_INTEGER); ++i)
			total += len[i] = Piece(p[i], num[i], s[i]);
		if (i == n && total <= d->cap)
		{
			LPTSTR t = d->s + d->len;
			for (i = 0; i < n; ++i)
				Copy(t, s[i], len[i]), t += len[i];
			*t = '\0';
			d->len = (Z)(total - 1);
			return 1;
		}
	}
	PIECES(ps, n + 1, n);
	if (append && d->sym == SYM_OBJECT && n == 1) // The left operand is checked first, but see 'C' in native_gen.cpp.
	{
		SETLINE(c, ln);
		return TypeErr(c, _T("String"), d);
	}
	if (append && d->sym == SYM_STRING && d->own)
	{
		if (!GetPieces(c, ln, ps, n, p))
			return 0;
		size_t need = d->len + ps.total + 1;
		LPTSTR old = nullptr;
		int old_own = d->own;
		if (need > d->cap)
		{
			size_t cap = need + need / 2;
			LPTSTR s = StrAlloc(cap, d->own);
			if (!s)
				return d->own = old_own, Fail(c, MemoryError());
			tmemcpy(s, d->s, d->len);
			old = d->s, d->s = s, d->cap = (Z)StrRoom(d->own, cap - 1);
		}
		Join(d->s + d->len, ps, n); // Before freeing old, since a piece may be the variable itself.
		d->len += (Z)ps.total;
		if (old)
			StrFree(old, old_own);
		return 1;
	}
	const Val **q = p;
	if (append)
	{
		if (d->sym == SYM_OBJECT && !GetPieces(c, ln, ps, n, p))
			return 0;
		q = (const Val **)_alloca((n + 1) * sizeof(Val *));
		q[0] = d;
		memcpy(q + 1, p, n++ * sizeof(Val *));
		if (d->sym != SYM_STRING && n > 1) // One more number than PIECES counted.
			ps.num = (TCHAR (*)[MAX_NUMBER_SIZE])_alloca((n + 1) * sizeof(TCHAR[MAX_NUMBER_SIZE]));
	}
	if (!GetPieces(c, ln, ps, n, q))
		return 0;
	size_t cap = append ? ps.total + 16 : ps.total + 1;
	int own;
	LPTSTR s = StrAlloc(cap, own);
	if (!s)
		return Fail(c, MemoryError());
	Join(s, ps, n);
	if (d->own)
		rFree(d);
	d->s = s, d->len = (Z)ps.total, d->cap = (Z)StrRoom(own, cap - 1), d->sym = SYM_STRING, d->own = own;
	return 1;
}

static int rCatTmp(C *c, void *ln, Val *out, int n, const Val **p)
{
	PIECES(ps, n, n);
	if (!GetPieces(c, ln, ps, n, p))
		return 0;
	int own;
	LPTSTR s = StrAlloc(ps.total + 1, own);
	if (!s)
		return Fail(c, MemoryError());
	Join(s, ps, n);
	out->s = s, out->len = (Z)ps.total, out->sym = SYM_STRING, out->own = own;
	return 1;
}

static int rVcat(C *c, void *ln, void *var, int n, const Val **p) // var .= pieces.  var is a normal, initialised variable.
{
	PIECES(ps, n, n);
	Var *v = ((Var *)var)->ResolveAlias();
	if (v->Type() != VAR_NORMAL)
	{
		SETLINE(c, ln);
		ExprTokenType t;
		t.SetVar(v);
		return TypeErr(c, _T("String"), (Val *)&t);
	}
	if (!(v->IsObject() && n == 1) && !GetPieces(c, ln, ps, n, p))
		return 0;
	if (v->IsObject())
	{
		SETLINE(c, ln);
		Val o; v->ToTokenSkipAddRef(TOK(&o));
		return TypeErr(c, _T("String"), &o);
	}
	v->Contents(); // Append() requires that a number has been converted.
	if (n == 1 && !ps.s[0][ps.len[0]]) // It must be terminated, which SubStr's result isn't.
		return v->Append(const_cast<LPTSTR>(ps.s[0]), ps.len[0]) ? 1 : Fail(c, FAIL);
	LPTSTR s = ps.total < 2000 ? (LPTSTR)talloca(ps.total + 1) : tmalloc(ps.total + 1);
	if (!s)
		return Fail(c, MemoryError());
	Join(s, ps, n);
	auto result = v->Append(s, ps.total);
	if (ps.total >= 2000)
		free(s);
	return result ? 1 : Fail(c, FAIL);
}

// ---------------------------------------------------------------- variables

static int rVget(C *c, void *var, void *ln, Val *out, int maybe)
{
	Var *v = (Var *)var;
	SETLINE(c, ln);
	if (v->IsVirtual())
	{
		TCHAR buf[MAX_NUMBER_SIZE];
		ResultToken r;
		r.InitResult(buf);
		NATIVE_GETVIRTUAL(v, r);
		if (r.Exited())
			return Fail(c, r.Result());
		if (r.symbol == SYM_MISSING && !maybe)
			return rErr(c, eUNSET, ln, v);
		Keep(out, r);
		return 1;
	}
	if (v->IsUninitializedSelf() || v->IsUninitialized())
	{
		if (v->CanSelfInitialize())
		{
			auto result = v->SelfInitialize();
			if (result != OK)
				return Fail(c, result);
		}
		if (v->IsUninitialized())
		{
			if (!maybe)
				return rErr(c, eUNSET, ln, v);
			out->sym = SYM_MISSING, out->i = 1, out->own = 0;
			return 1;
		}
	}
	v->ToTokenSkipAddRef(TOK(out));
	if (out->sym == SYM_STRING)
		out->len = (Z)v->Length();
	out->own = 0;
	return 1;
}

// An imported variable is resolved, and its module executed, when it is used for the first time.
static inline bool SelfInit(C *c, Var *v)
{
	if (!v->IsUninitializedSelf() || !v->CanSelfInitialize())
		return true;
	auto result = v->SelfInitialize();
	return result == OK || Fail(c, result);
}

static int rVset(C *c, void *var, void *ln, Val *s)
{
	SETLINE(c, ln);
	Var *v = (Var *)var;
	if (!SelfInit(c, v))
		return 0;
	ResultType result;
	Val copy;
	if (s->sym == SYM_STRING && !s->own && v->IsObject()) // It may belong to the object which is released.
	{
		copy = *s;
		rDup(s = &copy);
	}
	if (s->own == 1 && s->sym == SYM_STRING && s->len > 64 && v->ResolveAlias()->Type() == VAR_NORMAL)
	{
		s->own = 0;
#ifdef NATIVE_V20
		v->AcceptNewMem(s->s, s->len), result = OK;
#else
		result = v->AcceptNewMem(s->s, s->len);
#endif
	}
	else
		result = v->Assign(TOK(s));
	if (s == &copy && s->own)
		rFree(s);
	return result == OK ? 1 : Fail(c, result);
}

static int rVisset(C *c, void *var)
{
	Var *v = (Var *)var;
	if (v->IsVirtual())
	{
		TCHAR buf[MAX_NUMBER_SIZE];
		ResultToken r;
		r.InitResult(buf);
		NATIVE_GETVIRTUAL(v, r);
		bool isset = !r.Exited() && r.symbol != SYM_MISSING;
		r.Free();
		return isset;
	}
	if (v->CanSelfInitialize())
		v->SelfInitialize();
	return !v->IsUninitialized();
}

static void rVinit(VarL *v, void *like)
{
	auto l = (Var *)like;
	new (v) Var();
	auto n = (Var *)v;
	n->mName = l->mName;
	n->Scope() = l->Scope() & ~VAR_DOWNVAR;
}
static bool IsRef(const Val *v) // Whether a ByRef parameter can be bound to it
{
	return v->sym == SYM_VAR ? VARREF_IS_WRITE(TOK(v).var_usage) : v->sym == SYM_OBJECT && ((IObject *)v->o)->Base() == Object::sVarRefPrototype;
}
static void rVbind(VarL *v, const Val *a) // As done by UserFunc::Call
{
	auto var = (Var *)v;
	if (a->sym == SYM_VAR)
		var->UpdateAlias(TOK(a).var);
	else if (a->sym == SYM_OBJECT)
		var->UpdateAlias(static_cast<VarRef *>((IObject *)a->o));
	else if (a->sym != SYM_MISSING)
		var->Assign(TOK(a));
}
static void rVfree(VarL *v)
{
	((Var *)v)->Free(VAR_ALWAYS_FREE | VAR_CLEAR_ALIASES | VAR_REQUIRE_INIT);
}

static IObject *GetRef(Var *v) // The variable owns the reference.
{
	IObject *ref = v->GetRef();
#ifdef NATIVE_V20 // It returns one for the caller, too.
	if (ref)
		ref->Release();
#endif
	return ref;
}

static int rVref(C *c, void *var, void *token, Val *out) // SYM_REF
{
	Var *v = (Var *)var;
	if (!SelfInit(c, v))
		return 0;
	auto &tok = *(ExprTokenType *)token;
	out->own = 0;
	if (tok.var_usage != VARREF_READ && !(v->IsAlias() && v->IsObject()))
	{
		Var *target = v->ResolveAlias();
		if (!target->IsNonStaticLocal() || !tok.object || !((UserFunc *)tok.object)->mInstances)
		{
			TOK(out).SetVarRef(target);
			return 1;
		}
	}
	IObject *ref = GetRef(v);
	if (!ref)
		return Fail(c, MemoryError());
	out->sym = SYM_OBJECT, out->o = ref;
	return 1;
}

static int rDyn(C *c, Val *name, int usage, void *ln, void **var, VarL *space) // SYM_DYNAMIC
{
	int arg = usage >> 8;
	usage &= 0xFF;
	SETLINE(c, ln);
	Var *v;
	if (auto obj = TokenToObject(TOK(name)))
	{
		if (obj->Base() == Object::sVarRefPrototype)
			v = static_cast<VarRef *>(obj);
		else
#ifdef NATIVE_V20
			return TypeErr(c, _T("String or VarRef"), name);
#else
			v = new (space) Var(obj);
#endif
	}
	else
	{
		TCHAR buf[MAX_NUMBER_SIZE];
		size_t length;
		LPTSTR s = TokenToString(TOK(name), buf, &length);
		if (!length)
			return Fail(c, LINE(ln)->LineError(ERR_DYNAMIC_BLANK, FAIL_OR_OK, LINE(ln)->mArg[arg].text));
		if (!(v = g_script->FindVar(s, length, VARREF_IS_WRITE(usage) ? FINDVAR_FOR_WRITE : FINDVAR_FOR_READ)))
		{
			if (usage == VARREF_ISSET || usage == VARREF_READ_MAYBE)
			{
				*var = nullptr;
				return 1;
			}
			return Fail(c, LINE(ln)->LineError(g->CurrentFunc && g_script->FindGlobalVar(s, length) ? ERR_DYNAMIC_BAD_GLOBAL : ERR_DYNAMIC_NOT_FOUND, FAIL_OR_OK, s));
		}
	}
	if (!LINE(ln)->ValidateVarUsage(v, usage))
		return Fail(c, FAIL);
	*var = v;
	return 1;
}

static int rToBool(const Val *v) { return v->sym != SYM_MISSING && TokenToBOOL(TOK(v)); }

static void rExpand(Stk *s)
{
#ifdef CONFIG_DEBUGGER
	((DbgStack *)s)->Expand();
#else // The stack is only used to restore mCurrLine.
	size_t n = s->top - s->bottom + 1;
	s->bottom = (Ent *)realloc(s->bottom, n * 2 * sizeof(Ent));
	s->top = s->bottom + n - 1;
	s->bound = s->bottom + n * 2 - 1;
#endif
}

// ---------------------------------------------------------------- control flow

static int rPoll(C *c, int lines) // As done by ExecUntil() for each line.
{
	global_struct &g = *::g;
	MSG msg;
	U4 tick = *(volatile U4 *)(Z)0x7FFE0320;
	if (c->tick == ~tick) // Only because something was called (see Invoke).
		lines = 10;
	c->tick = tick;
	DWORD tick_now = GetTickCount();
	if (tick_now - g_script->mLastPeekTime > g.PeekFrequency)
	{
		if (PeekMessage(&msg, NULL, 0, 0, PM_NOREMOVE))
			MsgSleep(-1);
		g_script->mLastPeekTime = GetTickCount();
		if (g_ThreadExiting)
			return Fail(c, EARLY_EXIT);
	}
	if (!g.AllowThreadToBeInterrupted && !g.ThreadIsCritical)
	{
		g.UninterruptedLineCount += lines;
		if (g.UninterruptedLineCount > g_script->mUninterruptedLineCountMax && g_script->mUninterruptedLineCountMax > -1)
		{
			g.AllowThreadToBeInterrupted = true;
			g.PeekFrequency = DEFAULT_PEEK_FREQUENCY;
		}
	}
	if (g.IsPaused)
	{
		MsgWaitUnpause();
		if (g_ThreadExiting)
			return Fail(c, EARLY_EXIT);
	}
	return 1;
}

static int rLoopN(C *c, void *ln, Val *v, I *n)
{
#ifdef NATIVE_V20
	Blank(v);
#endif
	if (v->sym == SYM_MISSING)
		return rErr(c, eEXPR, ln, nullptr);
	*n = v->sym == SYM_OBJECT ? 0 : TokenToInt64(TOK(v));
	return 1;
}

static int rExec(C *c, void *ln, Val *ret) // Let the interpreter execute a statement.
{
	TCHAR buf[MAX_NUMBER_SIZE];
	ResultToken r;
	r.InitResult(buf);
	Line *jump = nullptr;
	auto result = LINE(ln)->ExecUntil(ONLY_ONE_LINE, &r, &jump);
	if (result == EARLY_RETURN)
	{
		Keep(ret, r);
		if (r.symbol == SYM_MISSING)
			ret->i = r.unset_kind == UnsetKind::Blank ? 0 : 1;
		return 2;
	}
	return result == FAIL || result == EARLY_EXIT ? Fail(c, result) : 1;
}

#ifdef NATIVE_V20
static void rThrow(C *c, void *ln, Val *v)
{
	SETLINE(c, ln);
	auto &g = *::g;
	Fail(c, FAIL);
	if (!v)
	{
		if (!(g.ExcptMode & EXCPTMODE_CAUGHT)) // Otherwise the exception is thrown again.
			LINE(ln)->ThrowRuntimeException(ERR_EXCEPTION);
		return;
	}
	auto token = new ResultToken;
	token->mem_to_free = nullptr;
	if (v->sym == SYM_VAR)
		TOK(v).var->ToToken(*token);
	else
	{
		token->CopyValueFrom(TOK(v));
		if (v->sym == SYM_OBJECT)
			token->object->AddRef();
	}
	if (token->symbol == SYM_STRING && !token->mem_to_free && !token->Malloc(token->marker, token->marker_length))
	{
		delete token;
		MemoryError();
		return;
	}
	LINE(ln)->SetThrownToken(g, token);
}
#endif

static int rTryIn(C *c, void *ln)
{
	global_struct &g = *::g;
	int mode = g.ExcptMode;
	if (LINE(ln)->mRelatedLine->mActionType != ACT_FINALLY)
	{
		g.ExcptMode |= EXCPTMODE_CATCH;
		g.ExcptMode &= ~EXCPTMODE_CAUGHT;
	}
	return mode;
}
static int rTryOut(C *c, int mode)
{
	int caught = g->ExcptMode & EXCPTMODE_CATCH;
	g->ExcptMode = mode;
	return caught;
}
static int rCatchIs(C *c, void *ln) { return g->ThrownToken && NativeAccess::CatchThis(LINE(ln), *g->ThrownToken); }
static int rCatchIn(C *c, Try *t, Val *out)
{
	global_struct &g = *::g;
	auto token = g.ThrownToken;
	t->token = token;
	t->mode = g.ExcptMode;
	g.ThrownToken = nullptr;
	g.ExcptMode |= EXCPTMODE_CAUGHT;
	out->i = token->value_int64;
	if (sizeof(void *) == 8 || token->symbol == SYM_STRING)
		out->len = (Z)token->marker_length;
	out->sym = token->symbol;
	out->own = 0;
	rDup(out);
	return 1;
}
static int rCatchOut(C *c, Try *t, int failed)
{
	global_struct &g = *::g;
	int caught = g.ExcptMode & EXCPTMODE_CATCH;
	auto token = (ResultToken *)t->token;
	if (failed && c->res == FAIL && !g.ThrownToken) // Re-throw.
	{
		g.ThrownToken = token;
		caught = 1;
	}
	else
		g_script->FreeExceptionToken(token);
	g.ExcptMode = t->mode;
	return caught;
}
static int rSwallow(C *c) // try without catch or finally
{
	if (!g->ThrownToken || !Object::HasBase(*g->ThrownToken, ErrorPrototype::Error))
		return 0;
	g_script->FreeExceptionToken(g->ThrownToken);
	return 1;
}
static void *rFinIn(C *c) { return std::exchange(g->ThrownToken, nullptr); }
static int rFinOut(C *c, void *thrown, int failed)
{
	auto token = (ResultToken *)thrown;
	if (failed)
	{
		if (token)
			g_script->FreeExceptionToken(token);
		return 0;
	}
	g->ThrownToken = token;
	return 1;
}
static int rUncaught(C *c)
{
	if (g->ThrownToken && !(g->ExcptMode & EXCPTMODE_CATCH))
		c->res = g_script->UnhandledException(g_script->mCurrLine);
	return 0;
}

static int rSwKind(C *c, void *ln, Val *v, Val *sense, int *cs) // -> SymbolType of a numeric switch value, or -1
{
	SETLINE(c, ln);
#ifdef NATIVE_V20
	Blank(v);
#endif
	*cs = SCS_INVALID; // v is SYM_MISSING if an error was ignored.
	if (!sense)
		return v->sym == SYM_STRING ? IsNumeric(v->s, TRUE, FALSE, TRUE) : v->sym == SYM_OBJECT ? PURE_NOT_NUMERIC : v->sym;
	*cs = TokenToStringCase(TOK(sense));
	if (*cs >= SCS_INSENSITIVE_LOGICAL)
		return Fail(c, LINE(ln)->LineError(ERR_PARAM2_INVALID)), -1;
	if (v->sym == SYM_OBJECT)
		return TypeErr(c, _T("String"), v), c->res == OK ? PURE_NOT_NUMERIC : -1;
	return PURE_NOT_NUMERIC;
}
static int rSwCase(C *c, void *ln, Val *v, int kind, int cs, Val *k)
{
	SETLINE(c, ln);
#ifdef NATIVE_V20
	Blank(k);
#endif
	if (v->sym == SYM_STRING && k->sym == SYM_STRING && cs == SCS_INVALID)
		return !_tcscmp(v->s, k->s);
	if (v->sym == SYM_INTEGER && k->sym == SYM_INTEGER && cs == SCS_INVALID)
		return v->i == k->i;
	auto result = NativeAccess::SwitchCase(LINE(ln), TOK(v), (SymbolType)kind, TOK(k), (StringCaseSenseType)cs);
	return result == CONDITION_TRUE ? 1 : result == CONDITION_FALSE ? 0 : (Fail(c, result), -1);
}

// ---------------------------------------------------------------- loops

struct Iter
{
	int kind, count;           // 0 = for, 1 = Parse, 2 = Parse CSV, 3 = Read
	bool started;
	LPTSTR prev_field; LoopReadFileStruct *prev_read;
	// for
	IObject *obj; Array *arr; Map *map; UINT index;
	Var *var[8]; VarBkp bkp[8]; VarRef *ref[8];
	// Parse
	LPTSTR buf, field, end; TCHAR saved; TCHAR delimiters[512], omit[512];
	// Read
	TextFile *file; LoopReadFileStruct *read;
};


static void rIterEnd(C *c, Iter *it)
{
	global_struct &g = *::g;
	if (it->kind == 0)
	{
		if (it->obj)
			it->obj->Release();
		for (int i = 0; i < it->count; ++i)
			if (it->var[i])
			{
				if (!it->arr && !it->map)
					it->var[i]->Free(VAR_NEVER_FREE | VAR_CLEAR_ALIASES);
				else
					it->var[i]->Free(VAR_ALWAYS_FREE | VAR_CLEAR_ALIASES);
				it->var[i]->Restore(it->bkp[i]);
			}
			else if (it->ref[i])
				it->ref[i]->Release();
	}
	else
	{
		g.mLoopField = it->prev_field;
		c->field = nullptr; // The memory is reused.
		g.mLoopReadFile = it->prev_read;
		free(it->buf);
		if (it->read)
		{
			if (it->read->mWriteFile)
			{
				it->read->mWriteFile->Close();
				delete it->read->mWriteFile;
			}
			delete it->read;
		}
		delete it->file;
	}
	free(it);
}

static int rIter(C *c, void *ln, int kind, Val **args, int n, void **vars, Iter **out)
{
	SETLINE(c, ln);
	global_struct &g = *::g;
#ifdef NATIVE_V20
	Blank(args[0]);
#endif
	if (args[0]->sym == SYM_MISSING && kind)
		return rErr(c, eEXPR, ln, nullptr);
	IObject *obj = nullptr;
	Array *arr = nullptr;
	Map *map = nullptr;
	if (kind == 0)
	{
		if (n <= 2 && args[0]->sym == SYM_OBJECT && *(void **)args[0]->o == c->vtArray && NativeAccess::NoOwnProps((Array *)args[0]->o)
			&& ((Array *)args[0]->o)->Base() == Array::sPrototype)
			(obj = arr = (Array *)args[0]->o)->AddRef();
		else if (n <= 2 && args[0]->sym == SYM_OBJECT && *(void **)args[0]->o == sVtMap && NativeFast::DefaultEnum((Map *)args[0]->o))
			(obj = map = (Map *)args[0]->o)->AddRef();
		else
		{
			auto result = GetEnumerator(obj, TOK(args[0]), n, true);
			if (result != OK)
				return Fail(c, result);
		}
	}
	else
		for (int i = 0; i < n; ++i)
			if (args[i]->sym == SYM_OBJECT && !args[i]->own) // Objects are treated as blank.
				args[i]->s = _T(""), args[i]->len = 0, args[i]->sym = SYM_STRING;
	Iter *it = (Iter *)calloc(1, sizeof(Iter));
	*out = it;
	it->kind = kind;
	if (kind == 0)
	{
		it->obj = obj, it->arr = arr, it->map = map, it->count = n;
		for (int i = 0; i < n; ++i)
			if (vars[i] && vars[i] != (void *)1)
			{
				it->var[i] = (Var *)vars[i];
				it->var[i]->Backup(it->bkp[i]);
				if (!arr && !map && !(it->ref[i] = (VarRef *)GetRef(it->var[i])))
				{
					it->count = i + 1;
					rIterEnd(c, it);
					return Fail(c, FAIL);
				}
			}
			else if (vars[i] && !arr && !map)
				it->ref[i] = new VarRef();
		return 1;
	}
	it->prev_field = g.mLoopField, it->prev_read = g.mLoopReadFile;
	TCHAR nb[MAX_NUMBER_SIZE];
	if (kind == 3)
	{
		it->file = new TextFile();
		TCHAR nb2[MAX_NUMBER_SIZE];
		LPTSTR name = TokenToString(TOK(args[0]), nb), write = n > 1 ? TokenToString(TOK(args[1]), nb2) : _T("");
		if (!it->file->Open(name, DEFAULT_READ_FLAGS, g.Encoding & CP_AHKCP))
		{
			DWORD error = GetLastError();
			if (!(LINE(ln)->mRelatedLine->mActionType == ACT_ELSE && (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND)))
			{
				rIterEnd(c, it);
				return Fail(c, g_script->Win32Error(error));
			}
			delete it->file;
			it->file = nullptr;
		}
		it->read = new LoopReadFileStruct(_tcsdup(write));
		g.mLoopReadFile = it->read;
		return 1;
	}
	size_t length;
	LPTSTR s = TokenToString(TOK(args[0]), nb, &length);
	if (!*s)
		return 1; // field is null: no iterations.
	it->buf = tmalloc(length + 1);
	_tcscpy(it->buf, s);
	it->field = it->buf;
	tcslcpy(it->delimiters, n > 1 ? TokenToString(TOK(args[1]), nb) : _T(""), _countof(it->delimiters));
	tcslcpy(it->omit, n > 2 ? TokenToString(TOK(args[2]), nb) : _T(""), _countof(it->omit));
	return 1;
}

static void TrimField(Iter *it)
{
	it->field = omit_leading_any(it->field, it->omit, it->end - it->field);
	if (*it->field)
		it->field[omit_trailing_any(it->field, it->omit, it->end - 1)] = '\0';
}

static int rNext(C *c, Iter *it, Loc **locs) // 1 = next item, 0 = end, -1 = failed
{
	switch (it->kind)
	{
	case 0:
		if (it->arr || it->map)
		{
			Array *a = it->arr;
			if (it->index >= (a ? a->Length() : NativeFast::Count(it->map)))
				return 0;
			U4 index = it->index++;
			Val v;
			for (int i = 0; i < it->count; ++i)
			{
				if (!a && i == 0)
					NativeFast::Key(it->map, index, &v);
				else if (i == 0 && it->count > 1)
					v.i = it->index, v.sym = SYM_INTEGER;
				else
				{
					if (index >= (a ? a->Length() : NativeFast::Count(it->map))) // Assigning the first variable has deleted an object, which removed items.
						v.sym = SYM_MISSING;
					else
						NativeFast::FromItem(&v, a ? NativeAccess::Items(a)[index] : NativeFast::Item(it->map, index));
					if (v.sym == SYM_MISSING)
						v.i = 1;
				}
				v.own = 0;
				if (locs[i])
				{
					if (v.sym == SYM_INTEGER || v.sym == SYM_FLOAT)
					{
						if (locs[i]->own)
							rFree(locs[i]);
						locs[i]->i = v.i, locs[i]->sym = v.sym;
					}
					else
						rAssign(locs[i], &v);
				}
				else if (it->var[i] && !it->var[i]->Assign(TOK(&v)))
					return Fail(c, FAIL), -1;
			}
			return 1;
		}
		else
		{
			ExprTokenType token[8], *param[8];
			for (int i = 0; i < it->count; ++i)
			{
				param[i] = &token[i];
				if (it->ref[i])
					token[i].symbol = SYM_OBJECT, token[i].object = it->ref[i];
				else
					token[i].symbol = SYM_MISSING;
			}
			auto result = CallEnumerator(it->obj, param, it->count, true);
			if (result == FAIL || result == EARLY_EXIT)
				return Fail(c, result), -1;
			if (result != CONDITION_TRUE)
				return 0;
			for (int i = 0; i < it->count; ++i)
				if (locs[i])
				{
					Val v;
					it->ref[i]->ToTokenSkipAddRef(TOK(&v));
					if (v.sym == SYM_STRING)
						v.len = (Z)it->ref[i]->Length();
					else if (v.sym == SYM_MISSING)
						v.i = 1;
					v.own = 0;
					rAssign(locs[i], &v);
				}
			return 1;
		}
	case 3:
	{
		if (!it->file)
			return 0;
		auto &info = *it->read;
		size_t length = it->file->ReadLine(info.mCurrentLine, _countof(info.mCurrentLine) - 1);
		if (!length)
			return 0;
		if (info.mCurrentLine[length - 1] == '\n')
			--length;
		info.mCurrentLine[length] = '\0';
		return 1;
	}
	case 1:
		if (it->started)
		{
			if (!it->saved)
				return 0;
			*it->end = it->saved;
			it->field = *it->delimiters ? it->end + 1 : it->end;
		}
		else if (!it->field)
			return 0;
		it->started = true;
		if (*it->delimiters)
		{
			if (!(it->end = StrChrAny(it->field, it->delimiters)))
				it->end = it->field + _tcslen(it->field);
		}
		else
		{
			if (*it->omit)
				while (_tcschr(it->omit, *it->field)) // Also stops at the terminator:
					if (!*it->field++ || !*it->field)
						return it->saved = '\0', 0;
			it->end = it->field + 1;
		}
		it->saved = *it->end;
		*it->end = '\0';
		if (*it->omit && *it->field && *it->delimiters)
			TrimField(it);
		g->mLoopField = c->field = it->field;
		c->fieldlen = (Z)(*it->omit ? _tcslen(it->field) : it->end - it->field);
		return 1;
	default: // CSV
		if (it->started)
		{
			if (!it->saved)
				return 0;
			it->field = it->end + 1;
			if (it->saved != ',')
			{
				if (!*it->field || !(it->field = _tcschr(it->field, ',')))
					return it->saved = '\0', 0;
				++it->field;
			}
		}
		else if (!it->field)
			return 0;
		it->started = true;
		bool quoted = *it->field == '"';
		if (quoted)
			++it->field;
		for (it->end = it->field;;)
		{
			if (!(it->end = _tcschr(it->end, quoted ? '"' : ',')))
			{
				it->end = it->field + _tcslen(it->field);
				break;
			}
			if (quoted && it->end[1] == '"')
			{
				tmemmove(it->end, it->end + 1, _tcslen(it->end + 1) + 1);
				++it->end;
				continue;
			}
			break;
		}
		it->saved = *it->end;
		*it->end = '\0';
		if (*it->omit && *it->field)
			TrimField(it);
		g->mLoopField = c->field = it->field;
		c->fieldlen = (Z)(*it->omit ? _tcslen(it->field) : it->end - it->field);
		return 1;
	}
}

// ---------------------------------------------------------------- calling native functions

bool NativeCall(UserFunc *f, ResultToken &aResult, ExprTokenType *aParam[], int n, bool &aSuccess)
{
	auto &nf = *(NativeCode *)f->mNative;
#ifdef CONFIG_DEBUGGER
	if (g_Debugger->IsConnected())
		return false;
#endif
	int count = f->mParamCount;
	if (!nf.count || n > count && !f->mIsVariadic || count > 16) // Variadic: only without a variable for the other parameters
		return false;
	Val v[16], *a[16];
	char type[16];
	for (int i = 0; i < count; ++i)
	{
		Val &x = v[i];
		a[i] = &x;
		x.own = 0;
		if (i < n && aParam[i]->symbol != SYM_MISSING)
		{
			auto &t = *aParam[i];
			if (t.symbol == SYM_VAR)
			{
				if (VARREF_IS_WRITE(t.var_usage))
				{
					if (f->mParam[i].is_byref)
					{
						TOK(&x).CopyValueFrom(t), type[i] = 'D';
						continue;
					}
					while (i--)
						if (v[i].own)
							rFree(&v[i]);
					return false;
				}
				t.var->ToTokenSkipAddRef(TOK(&x));
				if (x.sym == SYM_STRING)
					x.len = (Z)t.var->Length();
				if (x.sym != SYM_INTEGER && x.sym != SYM_FLOAT)
					rDup(&x); // The variable may be changed by the function.
			}
			else
				TOK(&x).CopyValueFrom(t);
			if (f->mParam[i].is_byref && !IsRef(&x))
			{
				for (++i; i--;)
					if (v[i].own)
						rFree(&v[i]);
				return false;
			}
		}
		else
			x.sym = SYM_MISSING;
		if (x.sym == SYM_MISSING)
		{
			auto &p = f->mParam[i];
			x.i = 1;
			switch (p.default_type)
			{
			case PARAM_DEFAULT_STR: x.s = p.default_str, x.len = (Z)_tcslen(p.default_str), x.sym = SYM_STRING; break;
			case PARAM_DEFAULT_INT: x.i = p.default_int64, x.sym = SYM_INTEGER; break;
			case PARAM_DEFAULT_FLOAT: x.d = p.default_double, x.sym = SYM_FLOAT; break;
			case PARAM_DEFAULT_NONE:
				while (i--)
					if (v[i].own)
						rFree(&v[i]);
				return false; // Let the interpreter raise the error.
			}
		}
		type[i] = x.sym == SYM_INTEGER ? 'I' : x.sym == SYM_FLOAT ? 'F' : 'D';
	}
	NEntry entry = Choose(nf, count, type);
	if (entry)
	{
		Val r;
		r.own = 0, r.sym = SYM_MISSING;
		int rc = entry(nf.c, &r, a);
		aSuccess = rc != rFAIL;
		if (rc == rOK)
		{
			if (r.sym == SYM_STRING)
			{
				if (r.own > 1)
					TokenSetResult(aResult, r.s, r.len), rFree(&r);
				else if (r.own)
					aResult.AcceptMem(r.s, r.len);
				else
					aResult.SetValue(r.s, r.len);
			}
			else
				aResult.value_int64 = r.i, aResult.symbol = (SymbolType)r.sym;
		}
		else if (rc)
			((ExprTokenType &)aResult).Unset(rc == rBLANK ? UnsetKind::Blank : UnsetKind::Unset);
		else
			aResult.SetExitResult((ResultType)nf.c->res == OK ? FAIL : (ResultType)nf.c->res);
	}
	for (int i = 0; i < count; ++i)
		if (v[i].own)
			rFree(&v[i]);
	return entry != nullptr;
}

bool NativeHasBody(void *aNative)
{
	return aNative && ((NativeCode *)aNative)->body
#ifdef CONFIG_DEBUGGER
		&& !g_Debugger->IsConnected()
#endif
		;
}

ResultType NativeStatement(void *aNative)
{
	auto &nf = *(NativeCode *)aNative;
	Val r;
	r.own = 0, r.sym = SYM_MISSING;
	int rc = nf.body(nf.c, &r, nullptr);
	if (!rc)
		return (ResultType)nf.c->res == OK ? FAIL : (ResultType)nf.c->res;
	if (r.own)
		rFree(&r);
	return rc == rBLANK ? EARLY_RETURN : OK;
}

ResultType NativeBody(void *aNative, ResultToken *aResult) // In place of ExecUntil().
{
	auto &nf = *(NativeCode *)aNative;
	Val r;
	r.own = 0, r.sym = SYM_MISSING;
	int rc = nf.body(nf.c, &r, nullptr);
	if (!rc)
		return (ResultType)nf.c->res == OK ? FAIL : (ResultType)nf.c->res;
	if (!aResult)
	{
		if (r.own)
			rFree(&r);
	}
	else if (rc != rOK)
		((ExprTokenType *)aResult)->Unset(rc == rBLANK ? UnsetKind::Blank : UnsetKind::Unset);
	else if (r.sym == SYM_STRING)
	{
		if (r.own > 1)
			TokenSetResult(*aResult, r.s, r.len), rFree(&r);
		else if (r.own)
			aResult->AcceptMem(r.s, r.len);
		else
			aResult->SetValue(r.s, r.len);
	}
	else
		aResult->value_int64 = r.i, aResult->symbol = (SymbolType)r.sym;
	return OK;
}

// ---------------------------------------------------------------- binding

void NativeLines::Mix(const void *aData, size_t aSize)
{
	for (auto p = (const BYTE *)aData; aSize--; ++p)
		hash = (hash ^ *p) * 16777619;
}

void NativeLines::Put(Line *aLine)
{
	if (count == capacity)
		line = (Line **)realloc(line, (capacity = capacity ? capacity * 2 : 64) * sizeof(Line *));
	line[count++] = aLine;
}

void NativeLines::Add(Line *aLine)
{
	Put(aLine);
	Mix(aLine->mActionType);
	Mix(aLine->mArgc);
	for (int i = 0; i < aLine->mArgc; ++i)
	{
		auto &arg = aLine->mArg[i];
		Mix(arg.text);
		Mix(arg.type | arg.is_expression << 8);
		if ((arg.type == ARG_TYPE_INPUT_VAR || arg.type == ARG_TYPE_OUTPUT_VAR) && !arg.is_expression)
		{
			if (arg.deref)
				Mix(((Var *)arg.deref)->mName);
		}
		else if (arg.is_expression)
			for (auto t = arg.postfix; t->symbol != SYM_INVALID; ++t)
			{
				if ((t->symbol == SYM_INTEGER || t->symbol == SYM_STRING) && NativeIsAddress(t))
				{
					Mix(SYM_INVALID);
					continue;
				}
				Mix(t->symbol);
				switch (t->symbol)
				{
				case SYM_INTEGER: case SYM_FLOAT: Mix(&t->value_int64, 8); break;
				case SYM_STRING: Mix(t->marker); break;
				case SYM_VAR: Mix(t->var->mName); break;
				case SYM_FUNC: Mix(t->callsite->member); Mix(t->callsite->param_count); break;
				}
			}
	}
}

void NativeLines::AddFunc(UserFunc &f, bool aMix)
{
	for (int p = 0; p < f.mParamCount; ++p)
	{
		auto &param = f.mParam[p];
		if (aMix)
			Mix(param.default_type | param.is_byref << 8);
		switch (param.default_type)
		{
		case PARAM_DEFAULT_EXPR: aMix ? Add(param.default_expr) : Put(param.default_expr); break;
		case PARAM_DEFAULT_STR: if (aMix) Mix(param.default_str); break;
		case PARAM_DEFAULT_INT: case PARAM_DEFAULT_FLOAT: if (aMix) Mix(&param.default_int64, 8); break;
		}
	}
	if (Line *begin = f.BodyBegin())
		for (Line *line = begin->mNextLine; (line = NativePastFunc(line)); line = line->mNextLine)
		{
			aMix ? Add(line) : Put(line);
			if (line->mActionType == ACT_BLOCK_END && line->mAttribute == &f)
				break;
		}
}

void NativeLines::Collect(Script &aScript)
{
	first = (int *)malloc((aScript.mFuncs.mCount + 1) * sizeof(int));
	for (int i = 0; i < aScript.mFuncs.mCount; ++i)
	{
		first[i] = count;
		UserFunc &f = *aScript.mFuncs.mItem[i];
		Mix(f.mName);
		Mix(f.mParamCount);
		AddFunc(f, true);
	}
	first[aScript.mFuncs.mCount] = count;
	for (auto mod = aScript.mFirstModule; mod; mod = mod->mNext)
	{
		Mix(mod->mName);
		for (Line *line = mod->mFirstLine; (line = NativePastFunc(line)); line = line->mNextLine)
			Add(line);
	}
}

int NativeLines::Owner(int aLine, int aFuncs)
{
	int lo = 0, hi = aFuncs; // Find the last function with first <= aLine.
	if (aLine < 0 || aLine >= first[aFuncs])
		return -1;
	while (hi - lo > 1)
	{
		int mid = (lo + hi) / 2;
		(first[mid] <= aLine ? lo : hi) = mid;
	}
	return lo;
}

// ---- identifying code

bool NativeIsGap(LPCTSTR aText) { return aText && _tcsstr(aText, NATIVE_GAP); }
bool NativeIsGap(const ExprTokenType *aToken)
{
	TCHAR buf[64];
	switch (aToken->symbol)
	{
	case SYM_STRING: return NativeIsGap(aToken->marker);
	case SYM_FLOAT: sntprintf(buf, _countof(buf), _T("%.17g"), aToken->value_double); return NativeIsGap(buf);
	case SYM_INTEGER: sntprintf(buf, _countof(buf), _T("%lld %llx"), aToken->value_int64, aToken->value_int64); return NativeIsGap(buf);
	}
	return false;
}

static void HashBytes(unsigned __int64 &h, const void *p, size_t n) { for (auto b = (const BYTE *)p; n--; ++b) h = (h ^ *b) * 1099511628211ULL; }

void NativeHash::Literal(unsigned __int64 aHash, bool aGap)
{
	if (count == capacity)
		lit = (unsigned __int64 *)realloc(lit, (capacity = capacity * 2 + 16) * sizeof(*lit));
	if (aGap)
	{
		if (!(gaps & gaps - 1))
			gap = (int *)realloc(gap, (gaps * 2 + 1) * sizeof(int));
		gap[gaps++] = count;
	}
	lit[count++] = aHash;
}
unsigned __int64 NativeHash::Literals(const int *aGap, int aGaps) const
{
	unsigned __int64 r = 14695981039346656037ULL;
	for (int i = 0; i < count; ++i)
		if (aGaps && *aGap == i)
			++aGap, --aGaps;
		else
			HashBytes(r, &lit[i], sizeof(*lit));
	return r;
}
unsigned __int64 NativeHash::Full() const
{
	auto r = h, l = Literals();
	HashBytes(r, &l, sizeof(l));
	return r;
}

struct Hasher
{
	NativeHash &o;
	bool top; // A statement outside of functions
	void number(__int64 n) { HashBytes(o.h, &n, sizeof(n)); }
	void text(LPCTSTR s) { if (s) HashBytes(o.h, s, _tcslen(s) * sizeof(TCHAR)); HashBytes(o.h, "", 1); }
	void literal(int aKind, const void *aData, size_t aSize, bool aGap)
	{
		unsigned __int64 h = 14695981039346656037ULL;
		HashBytes(h, &aKind, sizeof(aKind)), HashBytes(h, aData, aSize);
		o.Literal(h, aGap);
	}
	void literal(int aKind, LPCTSTR s) { if (!s) s = _T(""); literal(aKind, s, _tcslen(s) * sizeof(TCHAR), o.find_gaps && NativeIsGap(s)); }
	void object(IObject *obj)
	{
		if (auto func = dynamic_cast<Func *>(obj))
			number(func->IsBuiltIn() ? 1 : 2), text(func->mName);
		else
			number(3), text(obj ? obj->Type() : _T(""));
	}
	void name(LPCTSTR s) // A variable is spelled as where the script mentions it first, which can be in another part of it.
	{
		for (; *s; ++s)
		{
			TCHAR c = ctolower(*s);
			HashBytes(o.h, &c, sizeof(c));
		}
		HashBytes(o.h, "", 1);
	}
	void var(Var *v)
	{
		name(v->mName);
		number(v->mType);
		if (v->mType == VAR_ALIAS)
			return;
		if (v->IsNonStaticLocal())
			number(v->Scope() & (VAR_DOWNVAR | VAR_LOCAL_FUNCPARAM));
		else // Whether a part of a script assigns the variable which another one uses doesn't matter for the code of a statement.
			number(-1 - (v->IsStatic() ? 1 : 0) - (!top && v->mType == VAR_NORMAL && !v->IsAssignedSomewhere() ? 2 : 0));
		if (v->mType == VAR_CONSTANT) // The generator sees classes before their static initializers have run; that makes no difference for the code.
		{
			auto func = !v->IsUninitialized() && v->IsObject() ? dynamic_cast<Func *>(v->mObject) : nullptr;
			if (func)
				object(func);
			else
				number(4);
		}
	}
	void token(ExprTokenType *t)
	{
		if ((t->symbol == SYM_INTEGER || t->symbol == SYM_STRING) && NativeIsAddress(t))
			return number(-1);
		switch (t->symbol)
		{
		case SYM_INTEGER: case SYM_FLOAT: // A value can be either of them.
			number(1000);
			literal(t->symbol, &t->value_int64, 8, o.find_gaps && NativeIsGap(t));
			return;
		case SYM_STRING:
			number(1001);
			literal(t->symbol, t->marker);
			return;
		}
		number(t->symbol);
		switch (t->symbol)
		{
		case SYM_VAR: number(t->var_usage); var(t->var); break;
		case SYM_OBJECT: object(t->object); break;
		case SYM_FUNC:
			text(t->callsite->member), number(t->callsite->param_count), number(t->callsite->flags);
			if (t->callsite->func)
				object(t->callsite->func);
			break;
		}
	}
	void line(Line *l)
	{
		number(l->mActionType), number(l->mArgc);
		for (int i = 0; i < l->mArgc; ++i)
		{
			auto &arg = l->mArg[i];
			literal(1002, arg.text), number(arg.type | arg.is_expression << 8);
			if ((arg.type == ARG_TYPE_INPUT_VAR || arg.type == ARG_TYPE_OUTPUT_VAR) && !arg.is_expression)
			{
				if (arg.deref)
					var((Var *)arg.deref);
			}
			else if (arg.is_expression)
				for (auto t = arg.postfix; t->symbol != SYM_INVALID; ++t)
					token(t);
			else
				number(arg.postfix ? arg.postfix->symbol == SYM_STRING ? 1 : 2 : 0);
		}
	}
};

// Identifies a function by its text and by what the names in it refer to, so that the code which was compiled for a function of one
// script can be used by another script with the same function.  Everything on which the generator's output depends must be
// part of it, except for other functions, which are compared themselves (NativeInfo::dep).
void NativeLines::HashFunc(UserFunc &f, NativeHash &aHash)
{
	Hasher h { aHash, false };
	for (auto o = &f; o; o = o->mOuterFunc)
		h.text(o->mName);
	h.number(f.mParamCount), h.number(f.mMinParams), h.number(f.mIsVariadic), h.number(f.mIsStatic), h.number(f.mBackCompatMode), h.number(f.mHasExplicitReturn);
	h.number(f.mClass != nullptr), h.number(f.mUpVarCount), h.number(f.mDownVarCount), h.number(f.mClosureCount), h.number(f.mIsFuncExpression), h.number(f.mIsMacro);
	for (int p = 0; p < f.mParamCount; ++p)
	{
		auto &param = f.mParam[p];
		h.text(param.var->mName), h.number(param.default_type | param.is_byref << 8);
		switch (param.default_type)
		{
		case PARAM_DEFAULT_EXPR: h.line(param.default_expr); break;
		case PARAM_DEFAULT_STR: h.text(param.default_str); break;
		case PARAM_DEFAULT_INT: case PARAM_DEFAULT_FLOAT: h.number(param.default_int64); break;
		}
	}
	for (int i = 0; i < f.mVars.mCount; ++i)
		h.var(f.mVars.mItem[i]);
	for (int i = 0; i < f.mStaticVars.mCount; ++i)
		h.var(f.mStaticVars.mItem[i]);
	if (Line *begin = f.BodyBegin())
		for (Line *l = begin->mNextLine; (l = NativePastFunc(l)); l = l->mNextLine)
		{
			h.line(l);
			if (l->mActionType == ACT_BLOCK_END && l->mAttribute == &f)
				break;
		}
}
unsigned __int64 NativeLines::HashFunc(UserFunc &f)
{
	NativeHash h;
	HashFunc(f, h);
	auto r = h.Full();
	h.Free();
	return r;
}
void NativeLines::HashLines(Line **aLine, int aCount, bool aCompat, NativeHash &aHash)
{
	Hasher h { aHash, true };
	h.number(aCompat);
	for (int i = 0; i < aCount; ++i)
		h.line(aLine[i]);
}

Line *NativeStatementEnd(Line *l)
{
	Line *p = l->mNextLine;
	while (p && p->mActionType != ACT_END_MODULE && (p->mParentLine != l->mParentLine || p->mActionType == ACT_BLOCK_END || p->mActionType == ACT_ELSE || p->mActionType == ACT_UNTIL
		|| p->mActionType == ACT_CATCH || p->mActionType == ACT_FINALLY))
		p = p->mNextLine;
	return NativePastFunc(p); // Functions are skipped wherever lines are enumerated.
}
bool NativeHasLoop(Line *aLine, Line *aEnd)
{
	Line *skip = nullptr; // Loop Files and Loop Reg are always interpreted.
	for (Line *l = aLine; l && l != aEnd; l = NativePastFunc(l->mNextLine))
	{
		if (l == skip)
			skip = nullptr;
		if (skip)
			continue;
		if (l->mActionType == ACT_LOOP_FILE || l->mActionType == ACT_LOOP_REG)
			skip = l->mRelatedLine;
		else if (ACT_IS_LOOP(l->mActionType))
			return true;
	}
	return false;
}

// Whether other code of the script could change what compiled functions rely on (see Gen::modified and index_written).
static bool ChangesFunctions(NativeLines &aLines, int aFirst = 0)
{
	for (int i = aFirst; i < aLines.count; ++i)
		for (int a = 0; a < aLines.line[i]->mArgc; ++a)
		{
			auto &arg = aLines.line[i]->mArg[a];
			if (!arg.is_expression)
				continue;
			bool constant = false;
			for (auto pf = arg.postfix, t = pf; t->symbol != SYM_INVALID; ++t)
				if (t->symbol == SYM_VAR && t->var->IsVirtual() && VARREF_IS_WRITE(t->var_usage) && !_tcsicmp(t->var->mName, _T("A_Index")))
					return true;
				else if (t == pf || t[-1].symbol == SYM_COMMA)
					constant = t->symbol == SYM_OBJECT || t->symbol == SYM_VAR && t->var->mType == VAR_CONSTANT && t->var->IsObject();
				else if (constant && t->symbol == SYM_FUNC && t->callsite->member)
				{
					if (!_tcsicmp(t->callsite->member, _T("DefineProp")))
						return true;
					if ((t[-1].symbol == SYM_OBJECT || t[-1].symbol == SYM_VAR) && (t - 1 == pf || t[-2].symbol == SYM_COMMA) && !t->callsite->param_count)
						constant = false; // MyClass.Prototype.DefineProp(...)
				}
		}
	return false;
}

// The module has one NativeInfo for the main script and one for each script which it starts in a thread, if known when compiling.
static NativeInfo *NextInfo(HMODULE aModule, NativeInfo *aAfter)
{
	auto base = (BYTE *)aModule;
	auto nt = (IMAGE_NT_HEADERS *)(base + ((IMAGE_DOS_HEADER *)base)->e_lfanew);
	auto section = IMAGE_FIRST_SECTION(nt);
	for (int i = 0; i < nt->FileHeader.NumberOfSections; ++i)
		if (!memcmp(section[i].Name, ".ahkn", 6))
		{
			auto end = base + section[i].VirtualAddress + section[i].SizeOfRawData; // MemoryLoadLibrary overwrites VirtualSize.
			for (auto p = aAfter ? (BYTE *)(aAfter + 1) : base + section[i].VirtualAddress; p + sizeof(NativeInfo) <= end; p += 4) // The linker may leave gaps.
				if (!memcmp(p, "AHKNATV1", 8))
					return (NativeInfo *)p;
			break;
		}
	return nullptr;
}
static bool Fits(NativeInfo *aInfo) { return aInfo->abi == NATIVE_ABI && aInfo->context == sizeof(C) && aInfo->ptrsize == sizeof(void *); }

static void FreeContext(Context *x)
{
	if (*x->prev = x->next)
		x->next->prev = x->prev;
	auto &c = x->c;
#ifndef CONFIG_DEBUGGER
	free(c.stk->bottom), free(c.stk);
#endif
	for (int i = 0; i < c.sitecount; ++i)
		((Site *)c.sites)[i].Free();
	free(c.sites), free(c.K), free(x);
}

void NativeFree(void *aNative)
{
	auto n = (NativeCode *)aNative;
	auto x = ContextOf(n->c);
	*n->owner = nullptr;
	(n->prev ? n->prev->next : x->code) = n->next;
	if (n->next)
		n->next->prev = n->prev;
	free(n->spec), free(n);
	if (!x->code)
		FreeContext(x);
}

static void FreeFuncTable();
void NativeUnbind() // Called by ~Script, so that threads and Reload in a thread don't leak.
{
	free(sAddress.token), sAddress = {};
	free(sAddedAddress.token), sAddedAddress = {};
	FreeFuncTable();
	while (auto x = sContexts)
		if (x->code)
			NativeFree(x->code); // The last one frees the context.
		else
			FreeContext(x);
}

#define MATH(name) static double r##name(double x) { return qmath##name(x); }
MATH(Sin) MATH(Cos) MATH(Tan) MATH(Asin) MATH(Acos) MATH(Atan) MATH(Exp) MATH(Log10) MATH(Log)
static double rFmod(double x, double y) { return qmathFmod(x, y); }
static I rF2I(double x) { return (__int64)x; }

static void Log(LPCSTR aFormat, ...)
{
	char buf[256];
	if (!GetEnvironmentVariableA("AHK_NATIVE_LOG", buf, sizeof(buf)))
		return;
	va_list args;
	va_start(args, aFormat);
	int n = _vsnprintf(buf, sizeof(buf) - 1, aFormat, args);
	va_end(args);
	DWORD written;
	WriteFile(GetStdHandle(STD_ERROR_HANDLE), buf, n, &written, NULL);
}

// ---- code outside of functions

struct Statement // A statement with a loop
{
	Line *first, *end, *before; // before: the statement before it, or nullptr
	Line **line; int count;
	bool bound;
};
struct Statements
{
	Statement *item = nullptr; int count = 0;
	Line *top; // The first line of the code
	Label *label; bool compat;
	void Collect(Line *aFirst, Label *aFirstLabel, bool aCompat)
	{
		top = aFirst, label = aFirstLabel, compat = aCompat;
		int capacity = 0;
		Line *before = nullptr;
		for (Line *l = NativePastFunc(aFirst), *end; l; before = l, l = NativePastFunc(end))
		{
			if (l->mActionType == ACT_NATIVE)
				l = l->mNextLine;
			end = NativeStatementEnd(l);
			if (!NativeHasLoop(l, end))
				continue;
			if (count == capacity)
				item = (Statement *)realloc(item, (capacity = capacity * 2 + 8) * sizeof(Statement));
			auto &s = item[count++];
			s = { l, end, before };
			NativeLines lines;
			for (Line *p = l; p && p != end; p = NativePastFunc(p->mNextLine))
				lines.Put(p);
			s.line = lines.line, s.count = lines.count;
			lines.line = nullptr;
		}
	}
	// Puts a line in front of the statement, which executes the compiled code instead of it.
	void **Mark(Statement &s)
	{
		Line *l = s.first, *n = new Line(l->mFileIndex, l->mLineNumber, ACT_NATIVE, nullptr, 0);
		auto marked = [](Line *p) { return p && p->mPrevLine && p->mPrevLine->mActionType == ACT_NATIVE ? p->mPrevLine : p; };
		n->mParentLine = l->mParentLine, n->mPrevLine = l->mPrevLine, n->mNextLine = l, n->mRelatedLine = marked(s.end);
		if (l->mPrevLine)
			l->mPrevLine->mNextLine = n;
		l->mPrevLine = n;
		if (top == l)
			top = n;
		for (Line *p = s.before ? marked(s.before) : top; p && p != n; p = p->mNextLine) // Where the code before it continues
			if (p->mRelatedLine == l && p->mActionType != ACT_GOTO) // Goto refers to a Label.
				p->mRelatedLine = n;
		for (auto x = label; x; x = x->mNextLabel)
			if (x->mJumpToLine == l)
				x->mJumpToLine = n;
		s.bound = true;
		return (void **)&n->mAttribute;
	}
	~Statements() { for (int i = 0; i < count; ++i) free(item[i].line); free(item); }
};

// map: the script's function (or statement) for each one of info, or -1; part: its lines.  Null if it is exactly the script which was compiled.
struct Binding
{
	NativeInfo *info; NativeLines *lines; const int *map; Line ***part; Statements *top;
	int Funcs() const { return info->fns - info->stmts; }
	UserFunc *Function(int i) const { return map ? map[i] < 0 ? nullptr : g_script->mFuncs.mItem[map[i]] : g_script->mFuncs.mItem[i]; }
	Line *At(int aLine) const
	{
		if (!map)
			return lines->line[aLine];
		int lo = 0, hi = info->fns;
		if (!hi || aLine >= info->fn[hi - 1].first + info->fn[hi - 1].count)
			return nullptr; // Other code
		while (hi - lo > 1)
		{
			int mid = (lo + hi) / 2;
			(info->fn[mid].first <= aLine ? lo : hi) = mid;
		}
		int i = aLine - info->fn[lo].first;
		return map[lo] < 0 || i >= info->fn[lo].count ? nullptr : part[lo][i];
	}
};

static int Bind(const Binding &b, int *aStatements = nullptr)
// Returns the number of functions which use compiled code now.
{
	auto info = b.info;
	// The strings of the script are not in the module, where they would be readable even if the script is encrypted.
	Val *k = (Val *)calloc(info->strs + 1, sizeof(Val));
	for (int i = 0; i < info->strs; ++i)
	{
		auto &r = info->str[i];
		LPCTSTR s = _T("");
		size_t n = -1;
		if (r.line < 0)
		{
			if (r.arg == -2)
				s = _T("CSV");
			else if (r.arg >= 0)
				if (auto f = b.Function(-1 - r.line))
					s = f->mParam[r.arg].default_str;
		}
		else if (auto line = b.At(r.line))
		{
			auto &arg = line->mArg[r.arg];
			if (r.tok < 0)
				s = arg.text;
			else
			{
				auto &t = arg.postfix[r.tok];
				if (t.symbol == SYM_INTEGER || t.symbol == SYM_FLOAT) // See NativeMarkAddress and NATIVE_GAP.
				{
					k[i].i = t.value_int64, k[i].sym = t.symbol;
					continue;
				}
				s = t.marker, n = t.marker_length;
			}
		}
		k[i].s = (LPTSTR)s, k[i].len = (Z)(n == -1 ? _tcslen(s) : n), k[i].sym = SYM_STRING;
	}

	auto x = (Context *)calloc(1, sizeof(Context) + (info->refs + 1) * sizeof(void *));
	if (x->next = sContexts)
		x->next->prev = &x->next;
	x->prev = &sContexts, sContexts = x;
	C *c = &x->c;
	c->K = k;
	c->pg = (void **)&g;
	c->line = (void **)&g_script->mCurrLine;
#ifdef CONFIG_DEBUGGER
	c->stk = (Stk *)&g_Debugger->mStack;
#else
	c->stk = (Stk *)malloc(sizeof(Stk));
	c->stk->bottom = c->stk->top = (Ent *)calloc(128, sizeof(Ent));
	c->stk->bound = c->stk->bottom + 127;
#endif
	c->oIter = offsetof(global_struct, mLoopIteration), c->oFunc = offsetof(global_struct, CurrentFunc), c->oField = offsetof(global_struct, mLoopField);
	c->oItems = (U4)NativeAccess::ItemsOffset(), c->oLength = (U4)NativeAccess::LengthOffset();
	Object *o = Object::Create();
	c->vtObject = *(void **)o;
	o->Release();
	Array *a = Array::Create();
	c->vtArray = *(void **)a;
	a->Release();
	c->oBase = (U4)NativeAccess::BaseOffset(), c->arrayBase = Array::sPrototype;
	c->epoch = 1;
	auto m = Map::Create();
	auto buffer = BufferObject::Create(nullptr, 0);
	sVtable[0] = c->vtObject, sVtable[1] = c->vtArray, sVtable[2] = sVtMap = *(void **)m, sVtable[3] = *(void **)buffer;
	m->Release(), buffer->Release();
	if (g_script->mFuncs.mCount)
		sVtUser = *(void **)g_script->mFuncs.mItem[0];
	sVtBuiltIn = *(void **)Object::sObjectCall;
	c->tick = *(volatile U4 *)(Z)0x7FFE0320;
	c->math[mSIN] = rSin, c->math[mCOS] = rCos, c->math[mTAN] = rTan, c->math[mASIN] = rAsin, c->math[mACOS] = rAcos, c->math[mATAN] = rAtan
		, c->math[mEXP] = rExp, c->math[mLOG] = rLog10, c->math[mLN] = rLog, c->fmod = rFmod, c->f2i = rF2I
		, c->toint = rToInt, c->tonum = rToNum, c->todbl = rToDbl, c->numeric = rNumeric, c->instr = rInStr, c->trim = rTrim, c->streq = rStrEq
		, c->replace = rReplace, c->split = rSplit, c->strcase = rStrCase, c->round = rRound;
	static TCHAR chars[512]; // Strings of one character
	for (int i = 0; i < 256; ++i)
		chars[i * 2] = i;
	c->chars = chars;
	c->vtBuffer = sVtable[3], c->oData = (U4)NativeAccess::Buffer::Data(), c->oSize = (U4)NativeAccess::Buffer::Size();
	c->call = rCall, c->set = rSet, c->pget = NativeFast::Get, c->pown = NativeFast::GetOwn, c->pset = NativeFast::Set, c->pcall = NativeFast::Call, c->binop = rBinop, c->unop = rUnop, c->cat = rCat, c->cattmp = rCatTmp, c->vcat = rVcat
		, c->assign = rAssign, c->free = rFree, c->dup = rDup, c->vget = rVget, c->vset = rVset, c->visset = rVisset, c->vinit = rVinit
		, c->vfree = rVfree, c->vbind = rVbind, c->vref = rVref, c->dyn = rDyn, c->tobool = rToBool, c->err = rErr, c->unsetret = rUnsetRet, c->poll = rPoll
		, c->expand = rExpand, c->loopn = rLoopN, c->exec = rExec, c->tryin = rTryIn, c->tryout = rTryOut, c->catchis = rCatchIs
#ifdef NATIVE_V20
		, c->thro = rThrow
#endif
		, c->catchin = rCatchIn, c->catchout = rCatchOut, c->swallow = rSwallow, c->finin = rFinIn, c->finout = rFinOut
		, c->uncaught = rUncaught, c->swkind = rSwKind, c->swcase = rSwCase, c->iter = rIter, c->next = rNext, c->iterend = rIterEnd;

	int sites = 0;
	for (int i = 0; i < info->refs; ++i)
		sites += info->ref[i].line >= 0 && info->ref[i].tok >= 3000000;
	c->sites = calloc(sites + 1, sizeof(Site));
	for (int i = 0; i < info->refs; ++i)
	{
		auto &r = info->ref[i];
		void *p;
		if (r.line < 0) // Function -1 - line: itself, or its local variable arg (parameter if tok == 1, static if tok == 2)
		{
			auto f = b.Function(-1 - r.line);
			p = !f ? nullptr : r.arg < 0 ? (void *)f : r.tok == 1 ? f->mParam[r.arg].var : r.tok == 2 ? f->mStaticVars.mItem[r.arg] : f->mVars.mItem[r.arg];
		}
		else
		{
			Line *line = b.At(r.line);
			if (!line)
			{
				p = nullptr; // Of a function which this script doesn't have
				if (r.arg >= 0 && r.tok >= 3000000)
					++c->sitecount;
			}
			else if (r.arg == -1) // The line
				p = line;
			else if (r.arg == -2) // The output variable of Catch
				p = ((CatchStatementArgs *)line->mAttribute)->output_var;
			else
			{
				auto &arg = line->mArg[r.arg];
				if (r.tok == -1) // The arg's variable
					p = arg.deref;
				else if (r.tok >= 3000000) // What a call site remembers
					p = (Site *)c->sites + c->sitecount++;
				else if (r.tok == -2) // Whether an initializer must still be executed
					p = &arg.is_expression;
				else if (r.tok >= 2000000) // The token itself
					p = &arg.postfix[r.tok - 2000000];
				else if (r.tok >= 1000000) // The token's position in the script, for errors
					p = (void *)arg.postfix[r.tok - 1000000].error_reporting_marker;
				else
					p = arg.postfix[r.tok].object;
			}
		}
		c->R[i] = p;
	}
	int bound = 0, statements = 0;
	for (int i = 0; i < info->funcs; ++i)
	{
		auto &nf = info->func[i];
		void **native;
		if (nf.func >= b.Funcs())
		{
			if (!b.map || b.map[nf.func] < 0)
				continue;
			native = b.top->Mark(b.top->item[b.map[nf.func]]);
			++statements, --bound;
		}
		else if (nf.func >= 0)
		{
			auto f = b.Function(nf.func);
			if (!f)
				continue;
			native = &f->mNative;
		}
		else
		{
			if (b.map)
				continue;
			auto mod = g_script->mFirstModule;
			for (int m = -1 - nf.func; m--; mod = mod->mNext);
			native = g_script->NativeOf(mod, true);
		}
		auto n = (NativeCode *)*native;
		if (n && n->c != c) // From another script
			continue;
		if (!n)
		{
			*native = n = (NativeCode *)calloc(1, sizeof(NativeCode));
			n->c = c, n->owner = native;
			if (n->next = x->code)
				n->next->prev = n;
			x->code = n;
			++bound;
		}
		if (*nf.types == '*')
			n->body = nf.fn;
		else
		{
			n->spec = (const NFunc **)realloc(n->spec, (n->count + 1) * sizeof(NFunc *));
			n->spec[n->count++] = &nf;
		}
	}
	if (!bound && !statements)
		FreeContext(x);
	if (aStatements)
		*aStatements += statements;
	return bound;
}

static int LogLevel()
{
	char buf[8];
	return GetEnvironmentVariableA("AHK_NATIVE_LOG", buf, sizeof(buf)) ? atoi(buf) : 0;
}

// ---- finding compiled code by its hash

// All functions and statements of the module which have compiled code, sorted.  Shared by all threads.
struct Index
{
	struct Item { unsigned __int64 hash; NativeInfo *info; int i; } *item;
	HMODULE module; int count;
	static int Compare(const void *a, const void *b)
	{
		auto &x = *(Item *)a, &y = *(Item *)b;
		return x.hash != y.hash ? x.hash < y.hash ? -1 : 1 : x.info != y.info ? x.info < y.info ? -1 : 1 : x.i - y.i;
	}
	int Find(unsigned __int64 aHash, NativeInfo *aInfo = nullptr) const // The first one which isn't less
	{
		Item key { aHash, aInfo, -1 };
		int lo = 0, hi = count;
		while (lo < hi)
		{
			int mid = (lo + hi) / 2;
			Compare(&item[mid], &key) < 0 ? lo = mid + 1 : hi = mid;
		}
		return lo;
	}
	static Index *Get(HMODULE aModule)
	{
		static Index *volatile sIndex;
		Index *old = sIndex;
		if (old && old->module == aModule)
			return old;
		auto x = (Index *)calloc(1, sizeof(Index));
		x->module = aModule;
		int capacity = 0;
		for (auto info = NextInfo(aModule, nullptr); info; info = NextInfo(aModule, info))
		{
			if (!Fits(info))
				continue;
			for (int i = 0, last = -1; i < info->funcs; ++i)
			{
				int f = info->func[i].func;
				if (f < 0 || f == last) // The versions of a function follow each other.
					continue;
				last = f;
				if (x->count == capacity)
					x->item = (Item *)realloc(x->item, (capacity = capacity * 2 + 64) * sizeof(Item));
				x->item[x->count++] = { info->fn[f].hash, info, f };
			}
		}
		qsort(x->item, x->count, sizeof(Item), Compare);
		int n = 0;
		for (int i = 0; i < x->count; ++i)
			if (!i || Compare(&x->item[i], &x->item[n - 1]))
				x->item[n++] = x->item[i];
		x->count = n;
		if (InterlockedCompareExchangePointer((void **)&sIndex, x, old) != old) // Another thread was faster.
			if (sIndex->module == aModule)
			{
				free(x->item), free(x);
				return sIndex;
			}
		return x;
	}
};

// The hashes of the script's functions
struct FuncTable
{
	NativeHash *hash; UserFunc **func; int count, capacity;
	struct Item { unsigned __int64 full; int i; } *item, *added; // Sorted: the script's functions, and those of the code which was added last
	int items; // How many are in item
	int scripts; bool changes; // See Changes
	static int Compare(const void *a, const void *b) { auto &x = *(Item *)a, &y = *(Item *)b; return x.full != y.full ? x.full < y.full ? -1 : 1 : x.i - y.i; }
	void Update(int aFirst) // aFirst: the first function of the code which was added
	{
		auto &fns = g_script->mFuncs;
		int keep = min(count, aFirst);
		for (int i = 0; i < keep; ++i)
			if (func[i] != fns.mItem[i])
				keep = i;
		while (count > keep)
			hash[--count].Free();
		if (fns.mCount > capacity)
		{
			capacity = fns.mCount + fns.mCount / 4 + 16;
			hash = (NativeHash *)realloc(hash, capacity * sizeof(NativeHash)), func = (UserFunc **)realloc(func, capacity * sizeof(UserFunc *));
			item = (Item *)realloc(item, capacity * sizeof(Item)), added = (Item *)realloc(added, capacity * sizeof(Item));
		}
		for (int i = count; i < fns.mCount; ++i)
			hash[i] = NativeHash(), NativeLines::HashFunc(*(func[i] = fns.mItem[i]), hash[i]);
		count = fns.mCount;
		if (items != aFirst || keep < aFirst)
		{
			for (int i = 0; i < aFirst; ++i)
				item[i] = { hash[i].Full(), i };
			qsort(item, items = aFirst, sizeof(Item), Compare);
		}
		for (int i = aFirst; i < count; ++i)
			added[i - aFirst] = { hash[i].Full(), i };
		qsort(added, count - aFirst, sizeof(Item), Compare);
	}
	// The aRank-th of the functions with this hash, or -1 if there aren't exactly aTotal.  Functions can be the same, for example (*) => 1 twice in one function.
	int Find(unsigned __int64 aFull, int aRank, int aTotal)
	{
		int n = 0, found = -1;
		auto search = [&](Item *aItem, int aCount) {
			int lo = 0, hi = aCount;
			while (lo < hi)
			{
				int mid = (lo + hi) / 2;
				aItem[mid].full < aFull ? lo = mid + 1 : hi = mid;
			}
			for (; lo < aCount && aItem[lo].full == aFull; ++lo, ++n)
				if (n == aRank)
					found = aItem[lo].i;
		};
		search(item, items), search(added, count - items);
		return n == aTotal ? found : -1;
	}
	int FindGaps(const NFn &fn, const int *aGap) // The same for a function with gaps, of which there can only be one.
	{
		int found = -1;
		for (int i = 0; i < count; ++i)
			if (hash[i].h == fn.hash && hash[i].Literals(aGap, fn.gaps) == fn.lit)
			{
				if (found >= 0)
					return -1;
				found = i;
			}
		return found;
	}
	bool Changes(int aFirst) // Whether the script's own code changes functions, see ChangesFunctions().
	{
		if (scripts != g_script->mAddScriptCount + 1)
		{
			NativeLines lines;
			for (int i = 0; i < aFirst; ++i)
				lines.AddFunc(*g_script->mFuncs.mItem[i], false);
			for (auto mod = g_script->mFirstModule; mod; mod = mod->mNext)
				for (Line *line = mod->mFirstLine; (line = NativePastFunc(line)); line = line->mNextLine)
					lines.Put(line);
			changes = ChangesFunctions(lines), scripts = g_script->mAddScriptCount + 1;
		}
		return changes;
	}
	void Free()
	{
		while (count)
			hash[--count].Free();
		free(hash), free(func), free(item), free(added);
		*this = {};
	}
};
static thread_local FuncTable sFuncs;
static void FreeFuncTable() { sFuncs.Free(); }

// Uses compiled code for functions from aFirst on and for statements which are the same as in the scripts which were compiled.
static int Reuse(HMODULE aModule, int aFirst, Statements &aTop, int &aStatements)
{
	auto index = Index::Get(aModule);
	int funcs = g_script->mFuncs.mCount;
	if (!index->count || aFirst >= funcs && !aTop.count)
		return 0;
	sFuncs.Update(aFirst);

	struct Want { int i; NativeHash *hash; NativeHash own; int at, end; bool gaps, done, tried; }; // i: function, or -1 - statement; at, end: what it could be in index->item
	int count = 0, bound = 0;
	auto want = (Want *)calloc(funcs - aFirst + aTop.count, sizeof(Want));
	auto fits = [&](Want &w, int at) { // Whether it is the same if the hash is the same.
		auto &x = index->item[at];
		auto &fn = x.info->fn[x.i];
		return (fn.gaps != 0) == w.gaps && (x.i >= x.info->fns - x.info->stmts) == (w.i < 0) && (!w.gaps || w.hash->Literals(x.info->gap + fn.gap, fn.gaps) == fn.lit);
	};
	auto next = [&](Want &w) { // Finds the next candidate.
		for (;; ++w.at)
		{
			for (; w.at < w.end; ++w.at)
				if (fits(w, w.at))
					return true;
			if (w.gaps)
				return !(w.done = true);
			w.gaps = true;
			w.at = index->Find(w.hash->h);
			for (w.end = w.at; w.end < index->count && index->item[w.end].hash == w.hash->h; ++w.end);
			--w.at;
		}
	};
	auto add = [&](Want &w) {
		auto full = w.hash->Full();
		w.at = index->Find(full);
		for (w.end = w.at; w.end < index->count && index->item[w.end].hash == full; ++w.end);
		if (next(w))
			++count;
		else
			w.own.Free();
	};
	for (int i = aFirst; i < funcs; ++i)
		if (!g_script->mFuncs.mItem[i]->mNative)
			add(want[count] = { i, &sFuncs.hash[i] });
	for (int i = 0; i < aTop.count; ++i)
	{
		auto &w = want[count] = { -1 - i };
		w.hash = &w.own;
		NativeLines::HashLines(aTop.item[i].line, aTop.item[i].count, aTop.compat, w.own);
		add(w);
	}
	if (count)
	{
		NativeLines lines;
		for (int i = aFirst; i < funcs; ++i)
			lines.AddFunc(*g_script->mFuncs.mItem[i], false);
		for (Line *line = aTop.top; (line = NativePastFunc(line)); line = line->mNextLine)
			lines.Put(line);
		if (ChangesFunctions(lines) || sFuncs.Changes(aFirst))
			for (int i = 0; i < count; ++i)
				want[i].done = true;
	}
	// Those which can use the code of the same info are bound together.  If this fails for one of them, its next candidate is tried.
	auto order = (int *)malloc(count * sizeof(int));
	for (int left = count; left; )
	{
		left = 0;
		for (int i = 0; i < count; ++i)
			if (!want[i].done && !(want[i].i < 0 ? aTop.item[-1 - want[i].i].bound : g_script->mFuncs.mItem[want[i].i]->mNative != nullptr))
				order[left++] = i;
		std::sort(order, order + left, [&](int a, int b) { auto x = index->item[want[a].at].info, y = index->item[want[b].at].info; return x != y ? x < y : a < b; });
		for (int k = 0, group; k < left; k = group)
		{
			auto info = index->item[want[order[k]].at].info;
			for (group = k + 1; group < left && index->item[want[order[group]].at].info == info; ++group);
			const int fns = info->fns, own = fns - info->stmts;
			auto map = (int *)malloc(fns * sizeof(int));
			for (int i = 0; i < fns; ++i)
				map[i] = -1;
			auto find = [&](int i) { // The script's function for one of info
				auto &fn = info->fn[i];
				if (fn.gaps)
					return sFuncs.FindGaps(fn, info->gap + fn.gap);
				int rank = 0, total = 0;
				for (int j = 0; j < own; ++j)
					if (info->fn[j].hash == fn.hash && !info->fn[j].gaps)
						rank += j < i, ++total;
				return sFuncs.Find(fn.hash, rank, total);
			};
			auto todo = (int *)malloc(fns * sizeof(int));
			int todos = 0;
			for (int j = k; j < group; ++j)
			{
				auto &w = want[order[j]];
				auto hash = w.gaps ? w.hash->h : w.hash->Full();
				for (int at = index->Find(hash, info); at < index->count && index->item[at].hash == hash && index->item[at].info == info; ++at)
				{
					int i = index->item[at].i;
					if (map[i] >= 0 || !fits(w, at) || w.i >= 0 && find(i) != w.i)
						continue;
					map[i] = w.i < 0 ? -1 - w.i : w.i, todo[todos++] = i, w.tried = true;
					break;
				}
			}
			auto dep = [&](int i) { // Index of its first dependency
				int lo = 0, hi = info->deps;
				while (lo < hi)
				{
					int mid = (lo + hi) / 2;
					info->dep[mid * 2] < i ? lo = mid + 1 : hi = mid;
				}
				return lo;
			};
			while (todos) // The functions which they need
			{
				int i = todo[--todos];
				for (int d = dep(i); d < info->deps && info->dep[d * 2] == i; ++d)
				{
					int n = info->dep[d * 2 + 1];
					if (n < 0 || n >= own || map[n] >= 0)
						continue;
					if ((map[n] = find(n)) >= 0)
						todo[todos++] = n;
					else if (LogLevel() > 1)
						Log("  not found: function %016llx (%i lines) for %016llx\n", info->fn[n].hash, info->fn[n].count, info->fn[i].hash);
				}
			}
			free(todo);
			auto part = (Line ***)calloc(fns, sizeof(Line **));
			auto parts = (NativeLines *)calloc(fns, sizeof(NativeLines));
			for (int i = 0; i < fns; ++i)
				if (map[i] >= 0)
				{
					if (i >= own)
						part[i] = aTop.item[map[i]].line;
					else
						parts[i].AddFunc(*g_script->mFuncs.mItem[map[i]], false), part[i] = parts[i].line;
					if ((i >= own ? aTop.item[map[i]].count : parts[i].count) != info->fn[i].count)
						map[i] = -1;
				}
			for (bool changed = true; changed; )
			{
				changed = false;
				for (int i = 0; i < info->deps; ++i)
				{
					int f = info->dep[i * 2], d = info->dep[i * 2 + 1];
					if (map[f] >= 0 && (d < 0 || map[d] < 0))
						map[f] = -1, changed = true;
				}
			}
			bool any = false;
			for (int i = 0; i < fns; ++i)
				any |= map[i] >= 0 && (i >= own || map[i] >= aFirst);
			if (any)
				bound += Bind({ info, nullptr, map, part, &aTop }, &aStatements);
			for (int i = 0; i < fns; ++i)
				free(parts[i].line);
			free(map), free(part), free(parts);
			bool progress = false;
			for (int j = k; j < group; ++j)
			{
				auto &w = want[order[j]];
				if (w.i < 0 ? aTop.item[-1 - w.i].bound : g_script->mFuncs.mItem[w.i]->mNative != nullptr)
					w.done = progress = true;
			}
			for (int j = k; j < group; ++j) // The same statement can be there several times: the others use the same candidate again.
			{
				auto &w = want[order[j]];
				if (!w.done && (w.tried || !progress))
					++w.at, next(w);
				w.tried = false;
			}
		}
	}
	free(order);
	for (int i = 0; i < count; ++i)
		want[i].own.Free();
	free(want);
	return bound;
}

static HMODULE NativeModule(HMODULE aModule)
{
	return aModule ? aModule :
#ifdef ENABLE_FROZEN
#endif
#ifdef CONFIG_DLL
		g_hInstance;
#else
		GetModuleHandle(NULL);
#endif
}

static void LogMissing(int aFirst, Statements &aTop)
{
	for (int i = aFirst; i < g_script->mFuncs.mCount; ++i)
		if (!g_script->mFuncs.mItem[i]->mNative)
		{
			NativeHash h;
			NativeLines::HashFunc(*g_script->mFuncs.mItem[i], h);
			Log(" %016llx %016llx %ls%s\n", h.Full(), h.h, g_script->mFuncs.mItem[i]->mName, g_script->mFuncs.mItem[i]->mBackCompatMode ? " (v2.0 mode)" : "");
			h.Free();
		}
	for (int i = 0; i < aTop.count; ++i)
		if (!aTop.item[i].bound)
		{
			NativeHash h;
			NativeLines::HashLines(aTop.item[i].line, aTop.item[i].count, aTop.compat, h);
			Log(" %016llx %016llx line %i, %i lines\n", h.Full(), h.h, (int)aTop.item[i].first->mLineNumber, aTop.item[i].count);
			h.Free();
		}
}

void NativeBind(HMODULE aModule)
{
	if (g_NativeModule && !(aModule = LoadLibrary(g_NativeModule)))
	{
		Log("native: cannot load the module (%u)\n", GetLastError());
		return;
	}
	HMODULE module = NativeModule(aModule);
	auto info = NextInfo(module, nullptr);
	if (!info)
	{
		if (aModule)
			Log("native: not a native module\n");
		return;
	}
	Statements top;
	top.Collect(g_script->mFirstLine, g_script->mFirstLabel, g_script->mFirstModule->mBackCompatMode);
	int exact = 0, loops = 0, n = 0;
	NativeLines lines;
	lines.Collect(*g_script);
	for (; info; info = NextInfo(module, info))
		if (Fits(info) && info->hash == lines.hash)
		{
			exact = Bind({ info, &lines, nullptr });
			break;
		}
	bool rest = !exact || top.count && info->stmts; // Of a large script, only the statements with loops are compiled.
	for (int i = 0; i < g_script->mFuncs.mCount && !rest; ++i)
		rest = !g_script->mFuncs.mItem[i]->mNative; // It is in the code of another script.
	if (rest)
	{
		n = Reuse(module, 0, top, loops);
		g_script->mFirstLine = top.top;
	}
	if (exact)
	{
		Log("native: bound %i\n", exact + n + loops);
		return;
	}
	if (n)
		Log("native: reused %i of %i\n", n, g_script->mFuncs.mCount);
	if (loops)
		Log("native: loops %i of %i\n", loops, top.count);
	if (!n && !loops)
		Log("native: module does not match\n");
	if (n < g_script->mFuncs.mCount || loops < top.count)
	{
		if (LogLevel() > 1) // For a closer look
			LogMissing(0, top);
	}
}

Line *NativeBindAdded(int aFirstFunc, Line *aFirstLine, Label *aFirstLabel, bool aCompat)
{
#ifdef CONFIG_DEBUGGER
	if (g_Debugger->IsConnected())
		return aFirstLine;
#endif
	auto index = Index::Get(NativeModule(g_NativeModule ? GetModuleHandle(g_NativeModule) : NULL));
	if (!index->count)
		return aFirstLine;
	Statements top;
	top.Collect(aFirstLine, aFirstLabel, aCompat);
	int count = g_script->mFuncs.mCount - aFirstFunc, loops = 0;
	int n = Reuse(index->module, aFirstFunc, top, loops);
	if (n)
		Log("native: reused %i of %i\n", n, count);
	if (loops)
		Log("native: loops %i of %i\n", loops, top.count);
	if (n < count || loops < top.count)
	{
		if (LogLevel() > 1)
			LogMissing(aFirstFunc, top);
	}
	return top.top;
}
