// AutoHotkey_H native code: writes a loaded script as C++ (/EmitNative).  See "Native code" in PORTING.md.
//
// Each function is written once per combination of argument types it is called with ("version"), because the types
// of its variables follow from them.  Types only ever widen (integer or float -> number -> anything), so everything
// is generated again until nothing changes.  What can't be written stays with the interpreter, function by function.
#include "stdafx.h"
#if !defined(AUTOHOTKEYSC) && !defined(CONFIG_DLL)
#include "globaldata.h"
#include "script.h"
#include "script_object.h"
#include "script_func_impl.h"
#include "native_rt.h"
#include "native.h"
#include "TextIO.h"
#include <string>
#include <vector>
#include <deque>
#include <map>
#include <set>
#include <tuple>
#include <algorithm>
#include <iterator>
#include "native_official.h"

BIV_DECL_R(BIV_LoopField);

namespace {
using std::string; using std::wstring; using std::vector; using std::map; using std::set;

string S(const char *aFormat, ...)
{
	va_list args;
	va_start(args, aFormat);
	int n = _vscprintf(aFormat, args);
	string s(n, '\0');
	vsnprintf(&s[0], n + 1, aFormat, args);
	va_end(args);
	return s;
}
string CName(LPCTSTR aName)
{
	string s;
	for (; *aName; ++aName)
		s += *aName < 128 && iswalnum(*aName) ? (char)*aName : '_';
	return s;
}
string Utf8(LPCTSTR aText)
{
	CStringA s;
	StringWCharToUTF8(aText, s);
	return string(s.GetString());
}

struct Unsupported { string why; };
void No(string aWhy) { throw Unsupported { aWhy }; }
#ifdef NATIVE_V20
#define RC_UNSET "rBLANK" // The result of a function in v2.0 is "" also if its return expression has failed and OnError ignored the error.
#else
#define RC_UNSET "rUNSET"
#endif

// Types: 'I' integer, 'F' float, 'N' Val which is a number, 'D' Val which can be anything.
char Join(char a, char b)
{
	return !a ? b : !b || a == b ? a : a == 'D' || b == 'D' ? 'D' : 'N';
}

// An operand on the generator's stack.  t: a type, or 'V' variable (read as late as possible, as the interpreter does),
// 'C' concatenation not yet carried out, 'P' a part of another string (not terminated; always a loan), 'X' one of several operands,
// selected at run time, 'U' unset, 'S' super.
struct E
{
	char t = 0;
	string c;             // C++ expression; 'X': index into parts
	Var *var = nullptr;   // 'V': the variable, unless it is dynamic
	bool maybe = false;   // Can be unset
	bool view = false;    // Can point to a variable's string or object without owning it
	bool loan = false;    // Only valid until something is executed (see C::pget and Hold)
	bool constant = false;
	bool str = false;     // 'D': a string which doesn't change
	bool target = false;  // 'V': to be written, so it needn't be set
	bool checked = false; // 'V': it was set when the interpreter would have looked at it
	int guarded = 0;      // 'C': number of parts already known to be valid
	int escape = -1, pops = 0; // If unset, continue after this SYM_MAYBE's target; pops: operands to be removed
	LPCTSTR text = nullptr; int length = 0; // Constant string
	int usage = 0;        // 'V': VARREF_OUTPUT_VAR if it is to be passed as such
	IObject *obj = nullptr; const ExprTokenType *from = nullptr; // Constant object and its token
	vector<E> parts;
	E() {}
	E(char aType, string aCode) : t(aType), c(aCode) {}
};

struct Info // About one function (or a module's top-level code)
{
	string bad;           // Why it can't be written
	bool frame = false;   // Uses the interpreter's variables and prologue
	bool all_real = false;
	set<Var *> real, address, written, arith;
	set<Line *> interpret;
	set<Line *> target;   // Of goto
	int specs = 0;
	int size = 0;         // Number of tokens
};

struct Spec
{
	UserFunc *f = nullptr; ScriptModule *mod = nullptr; int index = 0;
	string types;         // Per parameter; "*" = body only
	char ret = 0; bool unset = false, blank = false, impure = false, risk = false; // risk: can fail with an error which OnError ignores
	map<int, char> var;   // Types of the native variables, by index in mVars
	string code;
	bool dirty = true;
	set<string> callers;
	int chunk = -1;       // Index in chunks
};

// A statement outside of functions, with a loop.  In scripts for other threads, addScript and ahkExec, each of them is compiled by itself and
// found by its hash (see Reuse() in native.cpp), so it doesn't matter which other code comes before or after it.
struct Chunk { Line *l, *end; int first, count; Info info; };

struct Scope
{
	int id; bool barrier, loop; set<Line *> owner; string sv, ix;
	map<int, int> pending; // Code -> depth
};

struct ThreadScript
{
	wstring text; bool added;    // added: not (only) of a thread
	bool marked;                 // By ";@Ahk2Exe-NativeThread"
	wstring full;                // Marked, but only a part of this text; empty: the text itself.  See IsKnownScript.
	bool gaps;
	wstring file;                // From this file (directive NativeThread)
	vector<wstring> unknown;     // Names which this text doesn't define
};
static std::deque<ThreadScript> sThreads; // See Gen::Threads.
static ThreadScript *sThread; static size_t sThreadIndex; // The one which is being loaded
static set<U> sKnown;                 // Hashes of functions and statements which have been compiled
static size_t sCopied;                // Number of tokens in functions which were compiled again for use by other scripts
static string sBatch, sReport; static int sUnits, sFiles, sParts, sFailed;
static bool sGaps;                    // Whether it contains NATIVE_GAP
static bool sStdLib;                  // Whether the main script or a text uses #UseStdLib
static wstring sError;                // Why the script couldn't be loaded

struct Gen
{
	map<string, Spec> specs;
	map<UserFunc *, Info> info; map<ScriptModule *, Info> minfo;
	map<UserFunc *, int> findex; map<Line *, int> lindex; vector<ScriptModule *> modules;
	vector<NRef> refs; map<std::tuple<int, int, int>, int> refmap; map<std::pair<int, Var *>, int> varmap;
	vector<Chunk> chunks; bool gaps = false, is_thread = false;
	map<UserFunc *, bool> callable;
	bool IsCallable(UserFunc *f) // Whether the code can call a compiled version of this function directly
	{
		if (!is_thread)
			return true;
		auto i = callable.find(f);
		if (i != callable.end())
			return i->second;
		bool known = sKnown.count(Hash(f)) != 0, r = true;
		if ((sThread->added && !IsOwn(f) || known) && HasStatic(f)) // Its initializers are removed when they have been executed, so it isn't the same any more.
			r = false;
		else if (known) // This compiles it again.  It is better not to do so if many scripts use the same functions.
			if (sCopied > 300000)
				r = false;
			else
				sCopied += GetInfo(f).size;
		return callable[f] = r;
	}
	static bool IsOwn(UserFunc *f) // Whether the text itself defines it, so that it is loaded and gets its code at the same time
	{
		Line *l = f->BodyBegin(), *first = f->mJumpToLine;
		int lines = 1 + (sThread->added ? 1 : 0);
		for (auto ch : sThread->text)
			lines += ch == '\n';
		return l && first && !_tcsncmp(Line::sSourceFile[l->mFileIndex], _T("*THREAD"), 7) && (int)l->mLineNumber <= lines;
	}
	static bool HasStatic(UserFunc *f)
	{
		if (Line *l = f->BodyBegin())
			while (!(l->mActionType == ACT_BLOCK_END && l->mAttribute == f))
				if ((l = l->mNextLine)->mActionType == ACT_STATIC)
					return true;
		return false;
	}
	Info &InfoOf(Spec &s) { return s.f ? GetInfo(s.f) : s.chunk >= 0 ? chunks[s.chunk].info : minfo[s.mod]; }
	int Owner(int l) // Index of the function or, after them, of the chunk to which line l belongs, or -1
	{
		int count = g_script->mFuncs.mCount, r = all->Owner(l, count);
		if (r < 0 && l >= 0)
			for (size_t lo = 0, hi = chunks.size(); lo < hi;)
			{
				size_t mid = (lo + hi) / 2;
				if (l < chunks[mid].first)
					hi = mid;
				else if (l >= chunks[mid].first + chunks[mid].count)
					lo = mid + 1;
				else
					return count + (int)mid;
			}
		return r;
	}
	map<UserFunc *, U> hashes;
	U Hash(UserFunc *f) { auto i = hashes.find(f); return i != hashes.end() ? i->second : hashes[f] = NativeLines::HashFunc(*f); }
	map<std::pair<int, wstring>, int> strings; vector<NRef> strs;
	int script_size = 0;  // Number of tokens
	NativeLines *all = nullptr;
	int MaxSpecs(Info &in) { return script_size > 50000 ? 2 : in.size < 200 ? 8 : in.size < 400 ? 4 : 2; } // More versions of large functions cost more than they gain.
	bool changed = false, index_written = false; // Whether A_Index is assigned anywhere
	// A built-in function (or class such as Integer) might be modified by the script if it is used for anything else than calling it.
	map<const ExprTokenType *, IObject *> values; set<IObject *> modified;
	void Harmless(const E &e) { if (e.from) values.erase(e.from); }

	int Ref(int l, int a, int t)
	{
		auto key = std::make_tuple(l, a, t);
		auto i = refmap.find(key);
		if (i != refmap.end())
			return i->second;
		refs.push_back({ l, a, t });
		return refmap[key] = (int)refs.size() - 1;
	}

	// ------------------------------------------------------------ first look at a function

	static bool IsAssignment(SymbolType s) { return s >= SYM_ASSIGN && s <= SYM_ASSIGN_CONCAT || s == SYM_POST_INCREMENT || s == SYM_POST_DECREMENT || s == SYM_PRE_INCREMENT || s == SYM_PRE_DECREMENT; }
	static bool SelectsTarget(ExprTokenType *pf) // Whether there may be something like (a ? b : c) := 1, where b isn't marked as written.
	{
		int n = 0;
		for (auto t = pf; t->symbol != SYM_INVALID; ++t)
			n += (t->symbol == SYM_VAR || t->symbol == SYM_DYNAMIC) && VARREF_IS_WRITE(t->var_usage) ? 1 : IsAssignment(t->symbol) ? -1 : 0;
		for (auto t = pf; t->symbol != SYM_INVALID; ++t)
			if (SYM_USES_CIRCUIT_TOKEN(t->symbol) && t->circuit_token)
			{
				auto e = t->circuit_token;
				if ((e->symbol == SYM_VAR || e->symbol == SYM_DYNAMIC) && VARREF_IS_WRITE(e->var_usage) || IsAssignment(e->symbol) && (n < 0 || e[1].symbol == SYM_REF))
					return true;
			}
		return false;
	}
	static bool CallsDll(ExprTokenType *t) // Dll functions can change a string variable which they get.
	{
		IObject *obj = t->symbol == SYM_OBJECT ? t->object : t->symbol == SYM_FUNC ? t->callsite->func
			: t->symbol == SYM_VAR && t->var->mType == VAR_CONSTANT && t->var->IsObject() ? t->var->mObject : nullptr;
		if (!obj) // Perhaps a function of WinApi which doesn't exist in this version of Windows, but in another one.
			return t->symbol == SYM_VAR && t->var->mType == VAR_NORMAL && !t->var->IsNonStaticLocal() && !t->var->IsAssignedSomewhere();
		auto func = dynamic_cast<Func *>(obj);
		return func ? func->IsBuiltIn() && (!_tcsicmp(func->mName, _T("DllCall")) || !_tcsicmp(func->mName, _T("Swap"))) : !_tcsicmp(obj->Type(), _T("DynaCall"));
	}
	void ScanTokens(Info &in, UserFunc *f, Line *l, int a, ExprTokenType *pf)
	{
		if (SelectsTarget(pf))
			for (auto t = pf; t->symbol != SYM_INVALID; ++t)
				if (t->symbol == SYM_VAR)
				{
					in.written.insert(t->var);
					for (auto u = t; u->symbol != SYM_INVALID; ++u)
						if (u->symbol == SYM_REF)
							in.address.insert(t->var);
				}
		for (auto t = pf; t->symbol != SYM_INVALID; ++t)
			if (CallsDll(t))
			{
				for (auto v = pf; v->symbol != SYM_INVALID; ++v)
					if (v->symbol == SYM_VAR && v->var->mType == VAR_NORMAL && v->var->IsNonStaticLocal())
						in.address.insert(v->var), in.written.insert(v->var);
				break;
			}
		for (auto t = pf; t->symbol != SYM_INVALID; ++t, ++in.size)
			switch (t->symbol)
			{
			case SYM_DYNAMIC:
				in.all_real = true;
				break;
			case SYM_VAR:
				if (VARREF_IS_WRITE(t->var_usage))
					in.written.insert(t->var);
				if (t->var->IsVirtual() && t->var->mVV->Get == BIV_LoopIndex && (VARREF_IS_WRITE(t->var_usage) || t[1].symbol == SYM_REF))
					index_written = true;
				if (t[1].symbol == SYM_REF || t->var_usage == VARREF_OUTPUT_VAR || t->var_usage == VARREF_REF)
					in.address.insert(t->var), in.written.insert(t->var);
				break;
			case SYM_REF:
				if (t > pf && t[-1].symbol != SYM_VAR && t[-1].symbol != SYM_DYNAMIC) // &x := y
					for (auto v = pf; v < t; ++v)
						if (v->symbol == SYM_VAR && VARREF_IS_WRITE(v->var_usage))
							in.address.insert(v->var);
				break;
			case SYM_OBJECT: case SYM_FUNC:
			{
				Func *func = t->symbol == SYM_FUNC ? t->callsite->func : dynamic_cast<Func *>(t->object);
				static LPCTSTR sRefCount[] = { _T("ObjPtr"), _T("ObjAddRef"), _T("ObjRelease"), _T("ObjPtrAddRef") }; // The parameters must have their own references.
				if (func && f && func->IsBuiltIn())
					for (auto name : sRefCount)
						if (!_tcsicmp(name, func->mName))
							for (int i = 0; i < f->mParamCount; ++i)
								in.written.insert(f->mParam[i].var);
				static LPCTSTR sUseScope[] = { _T("Alias"), _T("GetVar"), _T("sizeof"), _T("Struct"), _T("CStruct"), _T("ListVars") };
				if (func && !func->IsBuiltIn())
				{
					auto uf = dynamic_cast<UserFunc *>(func);
					if (uf && uf->mIsMacro) // It uses the variables of its caller.
						in.all_real = true;
				}
				if (func && func->IsBuiltIn())
					for (auto name : sUseScope)
						if (!_tcsicmp(name, func->mName))
							in.all_real = true;
				break;
			}
			}
	}
	void ScanLine(Info &in, UserFunc *f, Line *l)
	{
		for (int a = 0; a < l->mArgc; ++a)
		{
			auto &arg = l->mArg[a];
			if (arg.is_expression)
				ScanTokens(in, f, l, a, arg.postfix);
			else if (arg.type == ARG_TYPE_OUTPUT_VAR && VAR(arg))
			{
				in.written.insert(VAR(arg));
				if (VAR(arg)->IsVirtual() && VAR(arg)->mVV->Get == BIV_LoopIndex)
					index_written = true;
			}
		}
		if (l->mActionType == ACT_CATCH && l->mAttribute)
			if (auto v = ((CatchStatementArgs *)l->mAttribute)->output_var)
				in.written.insert(v);
	}
	void MakeReal(Info &in, Line *l) // The interpreter executes l, so its variables must be real ones.
	{
		for (int a = 0; a < l->mArgc; ++a)
		{
			auto &arg = l->mArg[a];
			if (arg.is_expression)
			{
				for (auto t = arg.postfix; t->symbol != SYM_INVALID; ++t)
					if (t->symbol == SYM_VAR && t->var->IsNonStaticLocal())
						in.real.insert(t->var), in.frame = true;
			}
			else if ((arg.type == ARG_TYPE_INPUT_VAR || arg.type == ARG_TYPE_OUTPUT_VAR) && VAR(arg) && VAR(arg)->IsNonStaticLocal())
				in.real.insert(VAR(arg)), in.frame = true;
		}
		if (l->mActionType == ACT_CATCH && l->mAttribute)
			if (auto v = ((CatchStatementArgs *)l->mAttribute)->output_var)
				if (v->IsNonStaticLocal())
					in.real.insert(v), in.frame = true;
	}
	void Scan(Info &in, UserFunc *f, Line *first, Line *end)
	{
		if (f)
		{
			if (f->mIsMacro)
				return (void)(in.bad = "macro");
			if (f->mIsVariadic && f->mParam[f->mParamCount].var || f->mUpVarCount || f->mDownVarCount || f->mClosureCount)
				in.frame = true;
			for (int i = 0; i < f->mParamCount; ++i)
			{
				if (gaps && (f->mParam[i].default_type == PARAM_DEFAULT_STR && NativeIsGap(f->mParam[i].default_str)
					|| (f->mParam[i].default_type == PARAM_DEFAULT_INT || f->mParam[i].default_type == PARAM_DEFAULT_FLOAT) && f->mParam[i].default_int64 == _ttoi64(NATIVE_GAP)))
					return (void)(in.bad = "a value is inserted as the default of a parameter");
				if (f->mParam[i].is_byref) // A local alias of the caller's variable: see C::vbind.
					in.address.insert(f->mParam[i].var), in.written.insert(f->mParam[i].var);
				if (f->mParam[i].default_type == PARAM_DEFAULT_EXPR)
				{
					ScanLine(in, f, f->mParam[i].default_expr);
#ifdef NATIVE_V20 // Default expressions are evaluated with the caller as the current function.
					for (auto t = f->mParam[i].default_expr->mArg[f->mParam[i].default_expr->mArgc - 1].postfix; t->symbol != SYM_INVALID; ++t)
						if (t->symbol == SYM_DYNAMIC || t->symbol == SYM_VAR && t->var->IsVirtual() && !_tcsicmp(t->var->mName, _T("A_ThisFunc")))
							in.all_real = true;
#endif
					in.written.insert(f->mParam[i].var);
				}
			}
		}
		Line *interpret_end = nullptr;
		for (Line *l = first; (l = NativePastFunc(l)); l = l->mNextLine)
		{
			if (l == interpret_end)
				interpret_end = nullptr;
			ScanLine(in, f, l);
			switch (l->mActionType)
			{
			case ACT_GOTO:
			{
				auto label = (Label *)l->mRelatedLine;
				if (!label)
					return (void)(in.bad = "goto a variable label");
				Line *t = label->mJumpToLine, *p = l;
				while (p && p->mParentLine != t->mParentLine)
					p = p->mParentLine;
				if (!p)
					return (void)(in.bad = "goto into a block");
				if (interpret_end)
					return (void)(in.bad = "goto in Loop Files/Reg");
				in.target.insert(t);
				break;
			}
			case ACT_BREAK: case ACT_CONTINUE: case ACT_STATIC:
				if (interpret_end && (l->mArgc || l->mRelatedLine || l->mActionType == ACT_STATIC))
					return (void)(in.bad = "break/continue/static in Loop Files/Reg");
				if (l->mActionType == ACT_STATIC)
					MakeReal(in, l);
				break;
			case ACT_LOOP_FILE: case ACT_LOOP_REG:
				if (!interpret_end)
				{
					in.interpret.insert(l);
					interpret_end = After(l);
				}
				break;
			}
			if (interpret_end)
				MakeReal(in, l);
			if (l == end)
				break;
		}
		if (in.all_real)
			in.frame = true;
	}
	static Line *After(Line *l) // The line after a loop, including Until and Else
	{
		l = l->mRelatedLine;
		if (l->mActionType == ACT_UNTIL)
			l = l->mNextLine;
		if (l->mActionType == ACT_ELSE)
			l = l->mRelatedLine;
		return l;
	}
	Info &GetInfo(UserFunc *f)
	{
		auto i = info.find(f);
		if (i != info.end())
			return i->second;
		Info &in = info[f];
		if (!f->BodyBegin() || !f->mJumpToLine)
			in.bad = "no body";
		else
		{
			Line *end = f->BodyBegin();
			while (!(end->mActionType == ACT_BLOCK_END && end->mAttribute == f))
				end = end->mNextLine;
			Scan(in, f, f->mJumpToLine, end);
		}
		return in;
	}

	string Key(UserFunc *f, const string &aTypes) { return S("f%d_%s_%s", findex[f], CName(f->mName).c_str(), aTypes == "*" ? "body" : aTypes.c_str()); }

	Spec *Want(UserFunc *f, string aTypes, bool aSeed = false)
	{
		Info &in = GetInfo(f);
		if (!in.bad.empty())
			return nullptr;
		if (in.frame != (aTypes == "*"))
			return nullptr;
		if (!aSeed && in.specs >= MaxSpecs(in))
			for (auto &t : aTypes)
				t = 'D';
		string key = Key(f, aTypes);
		auto i = specs.find(key);
		if (i != specs.end())
			return &i->second;
		++in.specs;
		Spec &s = specs[key];
		s.f = f, s.index = findex[f], s.types = aTypes;
		changed = true;
		return &s;
	}
	void Dirty(Spec &s)
	{
		for (auto &k : s.callers)
		{
			auto i = specs.find(k);
			if (i != specs.end())
				i->second.dirty = true;
		}
		changed = true;
	}

	// ------------------------------------------------------------ writing one version

	Spec *sp; string key; UserFunc *fn; Info *in; bool compat, again;
	string out, decl, tail; int depth, next, slots, max_slots, stmt_id; bool err_used, hard_used; string cont;
	vector<string> cleanup; vector<Scope> scopes; set<int> assigned; int line, argi, err_line; Line *cur; set<int> doubt, before, loses;
	ExprTokenType *xpf; bool selects; // The current expression
	bool uses_loop, uses_act, last_op = true; // last_op: nothing else follows in the statement, so temporaries needn't be kept until its end.
	map<string, int> codes;

	void O(const string &s) { out.append(depth, '\t'); out += s; out += '\n'; }
	string Decl(const char *aType, const char *aPrefix, const char *aInit = "")
	{
		string n = S("%s%d", aPrefix, next++);
		decl += S("\t%s %s%s;\n", aType, n.c_str(), aInit);
		return n;
	}
	string Tmp(char t) // A temporary.  'D' ones are released at the end of the statement.
	{
		if (t == 'D')
		{
			max_slots = max(max_slots, slots + 1);
			return S("T[%d]", slots++);
		}
		return Decl(t == 'I' ? "I" : t == 'F' ? "F" : "Val", t == 'I' ? "i" : t == 'F' ? "d" : "n");
	}
	string LineRef() { if (!sp->impure) sp->impure = true, Dirty(*sp); return S("L(%d)", Ref(err_line, -1, 0)); }
	// Case: some errors have the line of the expression, others the line which the interpreter has set last.
	string ThisLine() { LineRef(); return S("L(%d)", Ref(line, -1, 0)); }
	void OtherLine(bool aSet) { if (err_line != line) O(aSet ? S("c->after = L(%d);", Ref(line, -1, 0)) : "c->after = 0;"); }
	void SetLine(Line *l) { err_line = line = lindex[l]; }
	string CallRef(int k) // Call site, followed by its error marker
	{
		auto key1 = std::make_tuple(line, argi, k);
		auto i = refmap.find(key1);
		if (i != refmap.end())
			return S("&L(%d)", i->second);
		refs.push_back({ line, argi, k });
		refs.push_back({ line, argi, 1000000 + k });
		refs.push_back({ line, argi, 3000000 + k });
		return S("&L(%d)", refmap[key1] = (int)refs.size() - 3);
	}
	void Risk() { if (!sp->risk) sp->risk = true, Dirty(*sp); }
	string Fail() { err_used = true; Risk(); return S("goto e%d;", stmt_id); }
	string FailHard() { hard_used = true; return S("goto h%d;", stmt_id); } // Only if the thread exits: the statement is never continued.
	void Check(const string &aCall) { O("if (!" + aCall + ") " + Fail()); }

	size_t stmt_start;
	void Begin(Line *l) { stmt_start = out.size(); cur = l; SetLine(l); before = assigned; argi = 0; stmt_id = next++; err_used = hard_used = false; slots = 0; cont = S("n%d", stmt_id); }
	string Clear() { string s; for (int i = slots; i--;) s += S("clr(c, T[%d]); ", i); return s; }
	void End(bool aLabel = true)
	{
		if (slots)
			O(Clear());
		Compact(out, stmt_start);
		if (hard_used)
			tail += S("h%d: ", stmt_id) + Clear() + UnwindFail() + "\n";
		if (!err_used)
			return;
		// If OnError ignores an error, the statement's variables remain unset.
		for (auto i = assigned.begin(); i != assigned.end();)
			before.count(*i) ? ++i : i = assigned.erase(i);
		tail += S("e%d: ", stmt_id) + Clear() + "if (c->res != 1) { " + UnwindFail() + " } goto " + cont + ";\n";
		if (aLabel)
			O(S("n%d:;", stmt_id));
	}

	// Most statements of most scripts aren't in a loop and spend their time in the runtime.  For these, small code
	// is better than inlined reads of variables.  Only changes the text of the last statement.
	static void CompactClears(string &s) // clr(c, T[n]); ... clr(c, T[0]);
	{
		static const char *sClear = "clr(c, T[";
		for (size_t i = 0; (i = s.find(sClear, i)) != string::npos;)
		{
			int n = atoi(s.c_str() + i + 9) + 1;
			size_t e = i;
			for (int k = n; k--;)
			{
				string x = S("clr(c, T[%d]); ", k);
				if (s.compare(e, x.size(), x))
				{
					e = 0;
					break;
				}
				e += x.size();
			}
			if (e && n > 2)
				s.replace(i, e - i, S("clrs(c, T, %d); ", n));
			i += 9;
		}
	}
	bool Small() // Whether the current statement should rather be small than fast
	{
		for (auto &x : scopes)
			if (x.loop)
				return in->size >= 400; // The speed of large functions rarely depends on this.
		return !fn || in->size >= 200 || script_size > 20000;
	}
	void Compact(string &s, size_t aFrom)
	{
		string t = s.substr(aFrom);
		if (!Small() && t.find("c->call(") == string::npos && t.find("c->set(") == string::npos && t.find("c->cattmp(") == string::npos)
			return;
		for (auto name : { "vrd", "varg", "vwr", "truth", "asg", "getitem", "setitem", "add", "sub", "mul", "lt", "gt", "le", "ge", "eq", "eqc", "ne", "nec", "seq" })
		{
			string x = string(name) + "(c, ";
			for (size_t i = 0; (i = t.find(x, i)) != string::npos; i += x.size())
				if (i && (t[i - 1] == '(' || t[i - 1] == '!' || t[i - 1] == ' ' || t[i - 1] == '\t'))
					t.insert(i, "o_"), i += 2;
		}
		CompactClears(t);
		for (auto name : { "c->call(c, &L(", "c->set(c, &L(", "c->pget(c, &L(", "c->pcall(c, &L(", "c->pset(c, &L(" }) // Leave out the parameters which are 0.
			for (size_t i = 0; (i = t.find(name, i)) != string::npos; ++i)
			{
				size_t n = strlen(name), e = t.find(")) goto", i), l = t.find("), L(", i);
				size_t zeros = name[3] == 'p' ? 3 : 6;
				if (e == string::npos || e > t.find('\n', i) || e < 6 || t.compare(e - zeros, zeros, ", 0, 0", zeros) || l == string::npos || l > e)
					continue;
				size_t r = t.find("), ", l + 5);
				string ln = t.substr(l + 5, r - l - 5), rest = t.substr(r + 3, e - zeros - r - 3);
				if (r > e || ln.find_first_not_of("0123456789") != string::npos)
					continue;
				t.replace(i, e - i, "o_" + string(name + 3, strchr(name, '(') - name - 3) + "(c, " + t.substr(i + n, l - i - n) + ", " + ln + ", " + rest);
			}
		s.replace(aFrom, string::npos, t);
	}

	// ---- leaving scopes
	int Barrier(int aFrom) { for (int i = (int)scopes.size(); i-- > aFrom;) if (scopes[i].barrier) return i; return -1; }
	string LeaveLoops(int aFrom = 0) { for (size_t i = aFrom; i < scopes.size(); ++i) if (scopes[i].loop) return "*loopi = " + scopes[i].sv + "; "; return ""; } // Restore A_Index
	string UnwindFail() { int b = Barrier(0); return b < 0 ? LeaveLoops() + "goto fail;" : (uses_act = true, LeaveLoops(b + 1) + S("act = 1; goto x%d;", scopes[b].id)); }
	string Return() { int b = Barrier(0); return b < 0 ? LeaveLoops() + "goto done;" : (uses_act = true, LeaveLoops(b + 1) + S("act = 2; goto x%d;", scopes[b].id)); }
	string Jump(const string &aLabel, int aDepth, bool aRestoreIndex)
	{
		string pre;
		if (aRestoreIndex)
			for (size_t i = aDepth; i < scopes.size(); ++i)
				if (scopes[i].loop)
				{
					pre = "*loopi = " + scopes[i].sv + "; ";
					break;
				}
		pre += "goto " + aLabel + ";";
		int b = Barrier(aDepth);
		if (b < 0)
			return pre;
		uses_act = true;
		auto c = codes.emplace(pre, (int)codes.size() + 10).first;
		for (size_t i = aDepth; i < scopes.size(); ++i)
			if (scopes[i].barrier)
				scopes[i].pending[c->second] = aDepth;
		return LeaveLoops(b + 1) + S("act = %d; goto x%d;", c->second, scopes[b].id);
	}
	void Dispatch(Scope &s) // After a barrier's clean-up; s was already removed.
	{
		uses_act = true;
		O("if (act) {");
		++depth;
		string f = UnwindFail(), r = Return();
		O("if (act == 1) { " + f + " }");
		O("if (act == 2) { " + r + " }");
		for (auto &p : s.pending)
		{
			int b = Barrier(p.second);
			string code;
			for (auto &c : codes)
				if (c.second == p.first)
					code = c.first;
			if (b < 0)
				O(S("if (act == %d) { act = 0; %s }", p.first, code.c_str()));
			else
				O(S("if (act == %d) goto x%d;", p.first, scopes[b].id));
		}
		--depth;
		O("}");
	}

	// ---- variables
	int VarIndex(Var *v)
	{
		if (!fn || !v->IsNonStaticLocal())
			return -1;
		for (int i = 0; i < fn->mVars.mCount; ++i)
			if (fn->mVars.mItem[i] == v)
				return i;
		return -1;
	}
	int ParamIndex(Var *v) { if (fn) for (int i = 0; i < fn->mParamCount; ++i) if (fn->mParam[i].var == v) return i; return -1; }
	bool IsReal(Var *v, int i) // Whether to use the interpreter's variable
	{
		return i < 0 || in->all_real || in->real.count(v) || v->mType != VAR_NORMAL || (v->Scope() & VAR_DOWNVAR)
			|| in->frame && (in->address.count(v) || v->IsFuncParam()) || IsUpVar(v);
	}
	bool IsUpVar(Var *v) { for (int i = 0; i < fn->mUpVarCount; ++i) if (fn->mUpVar[i] == v) return true; return false; }
	bool IsNative(Var *v) { int i = VarIndex(v); return !IsReal(v, i) && !in->address.count(v); }
	string Name(Var *v) { return S("v%d_", VarIndex(v)) + CName(v->mName); }
	string VarTable(Var *v, int t = -3) // R[] index of a variable
	{
		auto id = std::make_pair(sp->index, v); // Each function has its own references, so that it doesn't depend on others.
		auto i = varmap.find(id);
		if (i != varmap.end())
			return S("L(%d)", i->second);
		int n;
		if (fn && (n = VarIndex(v)) >= 0)
			n = Ref(-1 - findex[fn], n, 0);
		else if (t == -3)
			No("variable");
		else
			n = Ref(line, argi, t);
		varmap[id] = n;
		return S("L(%d)", n);
	}
	string Pointer(E &e) // void * to a real variable
	{
		return e.c;
	}
	E MakeVar(Var *v, int t, bool aMaybe = false)
	{
		E e('V', "");
		e.var = v, e.maybe = aMaybe;
		if (!IsNative(v))
			e.c = IsReal(v, VarIndex(v)) ? VarTable(v, t) : "&s" + Name(v);
		return e;
	}
	char &Type(Var *v) { return sp->var[VarIndex(v)]; }
	static set<int> Both(const set<int> &a, const set<int> &b)
	{
		set<int> r;
		std::set_intersection(a.begin(), a.end(), b.begin(), b.end(), std::inserter(r, r.end()));
		return r;
	}
	set<int> Lasting() // What is still set after statements which are possibly skipped or repeated
	{
		set<int> r = assigned;
		for (int i : loses)
			r.erase(i);
		return r;
	}
	void Loses(int i) { if (loses.insert(i).second) again = true; }
	bool Sure(E &e) { return e.checked || e.var && IsNative(e.var) && assigned.count(VarIndex(e.var)); }
	bool Stale(E &e) // Whether a variable could have become unset since it was checked
	{
		return e.t == 'V' && e.checked && !(e.var && IsNative(e.var) && (assigned.count(VarIndex(e.var)) || !loses.count(VarIndex(e.var))))
			&& !(e.var && e.var->mType == VAR_CONSTANT);
	}
	bool HasStale(E &e)
	{
		for (auto &x : e.parts)
			if (HasStale(x))
				return true;
		return Stale(e);
	}
	bool Changes(Var *v, int k) // Whether v can change after token k.  Only native variables are safe from functions and __Delete.
	{
		if (selects)
			return true;
		bool native = v && IsNative(v);
		for (auto t = xpf + k + 1; t->symbol != SYM_INVALID; ++t)
			if (native ? t->symbol == SYM_VAR && t->var == v && VARREF_IS_WRITE(t->var_usage)
				: t->symbol == SYM_FUNC || t->symbol == SYM_DYNAMIC || t->symbol == SYM_REF || IsAssignment(t->symbol))
				return true;
		return false;
	}
	bool Soon(int k, int hi) // Whether the operand of token k is used before anything else can happen
	{
		int n = 0;
		for (int j = k + 1; j < hi; ++j)
		{
			auto &t = xpf[j];
			if (t.symbol == SYM_DYNAMIC)
				return !n;
			if (IS_OPERAND(t.symbol))
				++n;
			else if (t.symbol == SYM_FUNC)
				return n < t.callsite->param_count + ((t.callsite->flags & EIF_STACK_MEMBER) != 0) + !t.callsite->func;
			else if (SYM_USES_CIRCUIT_TOKEN(t.symbol) || t.symbol == SYM_COMMA || t.symbol == SYM_REF || IS_POSTFIX_OPERATOR(t.symbol) || IS_PREFIX_OPERATOR(t.symbol))
				return !n;
			else
				return n < 2;
		}
		return !n;
	}
	string Flag(Var *v) { return S("u%d", VarIndex(v)); } // Whether a variable which isn't 'D' is unset; only used for those in doubt
	void Doubt(Var *v) { if (doubt.insert(VarIndex(v)).second) again = true; }
	string IsUnset(Var *v)
	{
		if (!Type(v))
			Widen(v, 'D');
		if (Type(v) == 'D')
			return Name(v) + ".sym == sMISSING";
		Doubt(v);
		return Flag(v);
	}
	void Widen(Var *v, char t)
	{
		char &c = Type(v), j = Join(c, t);
		if (c != j)
			c = j, again = true;
	}
	string UnsetVar(E &e) { return S("{ c->err(c, eUNSET, %s, %s); %s }", LineRef().c_str(), e.var && VarIndex(e.var) >= 0 ? VarTable(e.var).c_str() : e.c.c_str(), Fail().c_str()); }
	string Str(LPCTSTR s, size_t n, int l = -1, int a = -1, int t = 0) // Where the string is: see NativeBind
	{
		// Each function has its own strings, so that its code can be used in another script (NativeBindAdded).
		auto i = strings.emplace(std::make_pair(l >= 0 ? Owner(l) : a >= 0 ? -1 - l : -1, wstring(s, n)), (int)strings.size());
		if (i.second)
			strs.push_back({ l, a, t });
		return S("c->K[%d]", i.first->second);
	}

	// Read a value.  maybe: the caller accepts unset.
	E Rd(E e, bool aMaybe = false)
	{
		switch (e.t)
		{
		case 'C':
		{
			string p = Array(e.parts), t = Tmp('D');
			Check(S("c->cattmp(c, %s, &%s, %d, %s)", LineRef().c_str(), t.c_str(), (int)e.parts.size(), p.c_str()));
			E r('D', t);
			r.str = true;
			return r;
		}
		case 'X':
		{
			vector<string> code;
			vector<E> v;
			char t = 0;
			bool maybe = false;
			for (auto &x : e.parts)
			{
				code.push_back(Capture([&] { v.push_back(Rd(x, true)); }));
				t = Join(t, v.back().t);
				maybe |= v.back().maybe;
			}
			E r(t, Tmp(t));
			for (size_t i = 0; i < v.size(); ++i)
			{
				O(S(i + 1 == v.size() ? "%s{" : "%sif (%s == %d) {", i ? "} else " : "", e.c.c_str(), (int)i));
				out += code[i];
				++depth;
				if (v[i].t == 'D')
					O(r.c + " = " + v[i].c + "; " + r.c + ".own = 0;");
				else
					Move(r.c, t, v[i]);
				--depth;
			}
			O("}");
			r.view = t == 'D';
			for (auto &x : v)
				r.loan |= x.loan;
			r.maybe = maybe && e.maybe;
			return r.maybe && !aMaybe ? Rd(r, false) : r;
		}
		case 'P':
			O("hold(c, " + e.c + ");");
			return E('D', e.c);
		case 'U':
			if (!aMaybe)
				O("{ c->err(c, eEXPR, " + ThisLine() + ", 0); " + Fail() + " }");
			{
				string n = Decl("Val", "n", " = mkU()");
				E r('D', n);
				r.maybe = true;
				return r;
			}
		case 'S':
			No("super");
		case 'V':
			break;
		default:
			if (e.maybe && !aMaybe)
			{
				O(S("if (%s.sym == sMISSING) { c->err(c, eEXPR, %s, 0); %s }", e.c.c_str(), ThisLine().c_str(), Fail().c_str()));
				e.maybe = false;
			}
			return e;
		}
		if (e.var && IsNative(e.var))
		{
			int i = VarIndex(e.var);
			char &t = sp->var[i];
			bool sure = Sure(e);
			if (!t) // Never assigned
				Widen(e.var, 'D');
			E r(t, Name(e.var));
			r.var = e.var;
			r.view = r.t == 'D';
			if (Stale(e) && t != 'D')
			{
				string n = Decl("Val", "n");
				O(S("%s = %s; if (%s) %s = mkU();", n.c_str(), t == 'I' ? ("mkI(" + r.c + ")").c_str() : t == 'F' ? ("mkF(" + r.c + ")").c_str() : r.c.c_str(), IsUnset(e.var).c_str(), n.c_str()));
				return E('D', n);
			}
			if (!sure && !e.maybe)
				O("if (" + IsUnset(e.var) + ") " + UnsetVar(e));
			r.maybe = !sure && e.maybe;
			if (r.maybe && t != 'D')
			{
				string n = Decl("Val", "n"), u = IsUnset(e.var);
				O(S("%s = %s; if (%s) %s = mkU();", n.c_str(), t == 'I' ? ("mkI(" + r.c + ")").c_str() : t == 'F' ? ("mkF(" + r.c + ")").c_str() : r.c.c_str(), u.c_str(), n.c_str()));
				r = E('D', n);
				r.maybe = true;
			}
			if (r.maybe && !aMaybe)
				return Rd(r, false);
			return r;
		}
		if (e.var && e.var->IsVirtual())
		{
			if (e.var->mVV->Get == BIV_LoopIndex)
			{
				uses_loop = true;
				if (!index_written)
					for (size_t i = scopes.size(); i--;)
						if (scopes[i].loop)
							return E('I', scopes[i].ix);
				return E('I', "(*loopi)");
			}
			if (e.var->mVV->Get == BIV_LoopField)
			{
				string t = Tmp('D');
				O(t + " = field(c);");
				E r('D', t);
				r.view = r.str = true;
				return r;
			}
		}
		string t = Tmp('D');
		Check(S("vrd(c, %s, %s, %s%s)", Pointer(e).c_str(), LineRef().c_str(), t.c_str(), e.maybe || e.checked ? ", 1" : "")); // If it was unset after the check, operators treat it as empty.
		E r('D', t);
		r.view = true;
		r.maybe = e.maybe;
		return r.maybe && !aMaybe ? Rd(r, false) : r;
	}
	template<class T> string Capture(T aCode) // Code which will be executed conditionally
	{
		string save;
		std::swap(save, out);
		++depth;
		aCode();
		--depth;
		std::swap(save, out);
		return save;
	}
	template<class T> void Each(E &x, T aCode) // For each operand of an 'X'
	{
		auto was = assigned;
		set<int> after;
		for (size_t i = 0; i < x.parts.size(); ++i)
		{
			O(S(i + 1 == x.parts.size() ? "%s{" : "%sif (%s == %d) {", i ? "} else " : "", x.c.c_str(), (int)i));
			assigned = was;
			++depth;
			aCode(x.parts[i]);
			--depth;
			after = i ? Both(after, assigned) : assigned;
		}
		O("}");
		assigned = after;
	}
	void NoVariable() { O("{ c->err(c, eEXPR, " + ThisLine() + ", 0); " + Fail() + " }"); }
	string IsSetCond(E &e) // For any operand
	{
		if (e.t == 'V')
			return e.checked && !e.maybe ? string("1LL") : IsSetCode(e);
		if (e.t != 'X')
			return e.t == 'U' ? string("0LL") : e.maybe ? e.c + ".sym != sMISSING" : string("1LL");
		string r = Tmp('I');
		Each(e, [&](E &x) { string c = IsSetCond(x); O(r + " = " + c + ";"); });
		return r;
	}
	// The interpreter raises errors in the order of the operators, but concatenations are postponed:
	// if one of them has an invalid operand, carry it out now, before something else which may fail.
	void Guard(vector<E> &st)
	{
		for (auto &e : st)
		{
			if (e.t != 'C')
				continue;
			string cond;
			for (; e.guarded < (int)e.parts.size(); ++e.guarded)
			{
				E &p = e.parts[e.guarded];
				if (p.t == 'P')
					continue;
				if (p.t == 'V' && p.var && IsNative(p.var) && Sure(p) && Type(p.var) != 'D')
					continue;
				p = Rd(p);
				if (p.t == 'D' && !p.constant && !p.str)
					cond += (cond.empty() ? "" : " || ") + p.c + ".sym > sFLT";
			}
			if (cond.empty())
				continue;
			string t = Tmp('D');
			O("if (" + cond + ") {");
			++depth;
			string p = Array(e.parts);
			Check(S("c->cattmp(c, %s, &%s, %d, %s)", LineRef().c_str(), t.c_str(), (int)e.parts.size(), p.c_str()));
			--depth;
			O("}");
		}
	}
	char Known(E &e) // The type, or 'D' if reading it could fail
	{
		return e.t == 'V' ? e.var && IsNative(e.var) ? Sure(e) && Type(e.var) ? Type(e.var) : 'D' : e.var && e.var->IsVirtual() && e.var->mVV->Get == BIV_LoopIndex ? 'I' : 'D'
			: e.t == 'I' || e.t == 'F' ? e.t : e.t == 'N' && !e.maybe ? 'N' : 'D';
	}
	// Reading a variable is postponed until it is used, as in the interpreter, which however looks at it first.
	E Look(E e, int k, int hi, vector<E> &st)
	{
		if (e.var && e.var->IsVirtual())
		{
			if (e.var->mVV->Get == BIV_LoopIndex && Soon(k, hi))
				return e;
			Guard(st);
			e = Rd(e, true);
			if (e.t == 'I')
			{
				string t = Tmp('I');
				O(t + " = " + e.c + ";");
				e.c = t;
			}
			return e;
		}
		bool native = e.var && IsNative(e.var);
		if (e.maybe)
		{
			while (xpf[k + 1].symbol == SYM_MAYBE)
				++k;
			if (xpf[k + 1].symbol == SYM_OR_MAYBE || Soon(k, hi) || !Changes(e.var, k))
				return e;
			E x('X', Decl("int", "s"));
			O(x.c + " = !" + IsSetCond(e) + ";");
			x.maybe = true;
			e.maybe = false, e.checked = true;
			x.parts = { e, E('U', "") };
			return x;
		}
		if (Sure(e) || e.var && e.var->mType == VAR_CONSTANT && !e.var->IsUninitialized())
		{
			e.checked = true;
			return e;
		}
		Guard(st);
		if (Soon(k, hi))
			return e;
		if (native)
		{
			O("if (" + IsUnset(e.var) + ") " + UnsetVar(e));
			e.checked = true;
			return e;
		}
		return Taken(e);
	}
	E Taken(E e) // A real variable whose value the interpreter takes here if it is virtual
	{
		string t = Tmp('D');
		Check(S("vrd(c, %s, %s, %s)", Pointer(e).c_str(), LineRef().c_str(), t.c_str()));
		e.checked = true;
		if (!Dynamic(e))
			return e;
		E x('X', Decl("int", "s")), v('D', t); // Possibly an object with a __Value property, which is called here.
		O(x.c + " = isvirt(" + Pointer(e) + ");");
		v.view = true;
		x.parts = { e, v };
		return x;
	}
	bool IsUpOrRef(Var *v)
	{
		if (!fn)
			return false;
		int i = ParamIndex(v);
		return i >= 0 && fn->mParam[i].is_byref || IsUpVar(v);
	}
	string AsVal(E e, bool aMaybe = false) // Name of a Val
	{
		e = Rd(e, aMaybe);
		if (e.t == 'N' || e.t == 'D')
			return e.c;
		string n = Tmp('N');
		O(n + (e.t == 'I' ? " = mkI(" : " = mkF(") + e.c + ");");
		return n;
	}
	string ArgVal(E e) // For passing to the runtime: a real variable is passed as such.
	{
		if (e.t == 'V' && !(e.var && IsNative(e.var)))
		{
			if (e.usage)
			{
				string n = Decl("Val", "n");
				O(S("%s = mkV(%s, %d);", n.c_str(), Pointer(e).c_str(), e.usage));
				return n;
			}
			if (e.var && e.var->IsVirtual() && (e.var->mVV->Get == BIV_LoopIndex || e.var->mVV->Get == BIV_LoopField))
				return AsVal(e);
			string t = Tmp('D');
			Check(S("varg(c, %s, %s, %s%s)", Pointer(e).c_str(), LineRef().c_str(), t.c_str(), e.maybe || e.checked ? ", 1" : "")); // It may have become unset since it was checked.
			return t;
		}
		if (e.t == 'X')
		{
			string t = Tmp('D');
			Each(e, [&](E &x) { string v = ArgVal(x); O(t + " = " + v + "; " + t + ".own = 0;"); });
			return t;
		}
		e = Rd(e, true);
		if (e.t == 'D' && e.view && !e.loan && !e.var && !e.str && e.c[0] == 'T') // The function called could change the variable.
			O(S("if (!%s.own) c->dup(&%s);", e.c.c_str(), e.c.c_str()));
		return AsVal(e, true);
	}
	string Array(vector<E> &aValues)
	{
		string s;
		for (auto &e : aValues)
			s += (s.empty() ? "&" : ", &") + (e.t == 'P' ? e.c : AsVal(e));
		string n = S("p%d", next++);
		decl += S("\tconst Val *%s[%d];\n", n.c_str(), (int)aValues.size());
		int i = 0;
		for (size_t p = 0, q; p < s.size(); p = q + 2)
		{
			q = min(s.find(", ", p), s.size());
			O(S("%s[%d] = %s;", n.c_str(), i++, s.substr(p, q - p).c_str()));
		}
		return n;
	}
	string Cond(E e)
	{
		e = Rd(e);
		return e.t == 'I' || e.t == 'F' ? "(" + e.c + " != 0)" : "truth(c, " + e.c + ")";
	}
	bool Writes(Var *v) // Whether the current expression also changes v
	{
		for (int a = 0; a < cur->mArgc; ++a)
			if (cur->mArg[a].is_expression)
				for (auto t = cur->mArg[a].postfix; t->symbol != SYM_INVALID; ++t)
					if (t->symbol == SYM_VAR && t->var == v && VARREF_IS_WRITE(t->var_usage))
						return true;
		return false;
	}
	// Store e in a temporary or in the result.  'D': d takes over or copies what e has.  aStays: no variable changes as long as d is used.
	void Move(const string &d, char t, E e, bool aStays = false)
	{
		if (t == 'I' || t == 'F')
			O(d + " = " + e.c + ";");
		else if (e.t == 'I' || e.t == 'F')
			O(d + (e.t == 'I' ? " = mkI(" : " = mkF(") + e.c + ");");
		else if (t == 'N' || e.t == 'N')
			O("num(" + d + ", " + e.c + "); " + (t == 'D' ? d + ".own = 0;" : ""));
		else if (e.c[0] == 'T' && e.c[1] == '[')
			O(S("%s = %s; %s.own = 0;%s", d.c_str(), e.c.c_str(), e.c.c_str(), e.view && !aStays ? S(" c->dup(&%s);", d.c_str()).c_str() : ""));
		else
			O(S("%s = %s; %s.own = 0;%s", d.c_str(), e.c.c_str(), d.c_str(), e.view && !aStays && (!e.var || Writes(e.var) || d == "ret") ? S(" c->dup(&%s);", d.c_str()).c_str() : ""));
	}
	void MarkArith(E &e)
	{
		if (e.t == 'V' && e.var && fn && ParamIndex(e.var) >= 0)
			in->arith.insert(e.var);
	}

	void Assign(E &d, E s)
	{
		if (d.t == 'X')
		{
			if (s.t != 'U')
				s = Rd(s, true);
			Each(d, [&](E &x) { if (x.t == 'V') Assign(x, s); else NoVariable(); });
			return;
		}
		if (d.t != 'V')
			return NoVariable();
		if (!d.var || !IsNative(d.var))
		{
			if (s.t == 'V' && s.var && s.var == d.var) // Also raises the error if it is unset.
				Rd(s, true);
			string x = AsVal(s, true);
			Check(S("%s(c, %s, %s, %s)", x[0] == 'v' ? "vwrcopy" : "vwr", Pointer(d).c_str(), LineRef().c_str(), x.c_str()));
			return;
		}
		string n = Name(d.var);
		int i = VarIndex(d.var);
		if (s.t == 'C')
		{
			Widen(d.var, 'D');
			string p = Array(s.parts);
			Check(S("c->cat(c, %s, &%s, 0, %d, %s)", LineRef().c_str(), n.c_str(), (int)s.parts.size(), p.c_str()));
			assigned.insert(i);
			return;
		}
		if (s.t == 'U')
		{
			if (!Type(d.var))
				Widen(d.var, 'D');
			if (Type(d.var) == 'D')
				O(S("clr(c, %s); unset(%s);", n.c_str(), n.c_str()));
			else
				O(IsUnset(d.var) + " = 1;");
			Loses(i);
			assigned.erase(i);
			return;
		}
		if (s.t == 'P')
		{
			Widen(d.var, 'D');
			O(S("asg(c, %s, %s);", n.c_str(), s.c.c_str()));
			assigned.insert(i);
			return;
		}
		s = Rd(s, true);
		Widen(d.var, s.t);
		char t = sp->var[i];
		if (t == 'D')
		{
			string x = AsVal(s, true);
			if (s.maybe)
				O(S("if (%s.sym == sMISSING) { clr(c, %s); unset(%s); } else", x.c_str(), n.c_str(), n.c_str()));
			O(S("%s(c, %s, %s);", x[0] == 'T' ? last_op ? "asg" : "asgkeep" : "asgcopy", n.c_str(), x.c_str())); // Only a temporary may give away its string.
		}
		else if (t == 'N')
			O(s.t == 'N' ? "num(" + n + ", " + s.c + ");" : n + (s.t == 'I' ? " = mkI(" : " = mkF(") + s.c + ");");
		else
			O(n + " = " + s.c + ";");
		if (t != 'D' && doubt.count(i))
			O(Flag(d.var) + " = 0;");
		if (s.maybe)
			Loses(i), assigned.erase(i);
		else
			assigned.insert(i);
	}
	bool Dynamic(E &e) { return e.t == 'V' && (e.var ? IsUpOrRef(e.var) : true); } // Whether it could be an object with a __Value property
	bool want_value = false; // Assigned() must return the value even at the end of the expression.
	E Assigned(E l, E value, int k) // The result of l := value: the variable, or the value if it is an object with a __Value property.
	{
		if (!Dynamic(l) || !want_value && (xpf[k + 1].symbol == SYM_INVALID || xpf[k + 1].symbol == SYM_COMMA))
			return l;
		E x('X', Decl("int", "s"));
		O(x.c + " = isvirt(" + Pointer(l) + ");");
		x.maybe = l.maybe;
		value.view |= value.t == 'D';
		x.parts = { l, value };
		return x;
	}
	void AssignConcat(E &l, vector<E> &parts) // l .= parts
	{
		if (l.t == 'X')
			return Each(l, [&](E &x) { E y = x; AssignConcat(y, parts); });
		if (l.t != 'V')
			return NoVariable();
		if (l.var && IsNative(l.var))
		{
			Widen(l.var, 'D');
			string p = Array(parts);
			Check(S("c->cat(c, %s, &%s, 1, %d, %s)", LineRef().c_str(), Name(l.var).c_str(), (int)parts.size(), p.c_str()));
		}
		else if (l.var && l.var->IsVirtual() || Dynamic(l))
		{
			bool dynamic = Dynamic(l);
			E x('X', "");
			if (dynamic)
			{
				x.c = Decl("int", "s");
				O(x.c + " = isvirt(" + Pointer(l) + ");");
				O("if (" + x.c + ") {");
				++depth;
			}
			E cat('C', "");
			cat.parts = parts;
			cat.parts.insert(cat.parts.begin(), l);
			cat = Rd(cat);
			Assign(l, cat);
			if (dynamic)
			{
				--depth;
				O("} else {");
				++depth;
				string p = Array(parts);
				Check(S("c->vcat(c, %s, %s, %d, %s)", LineRef().c_str(), Pointer(l).c_str(), (int)parts.size(), p.c_str()));
				--depth;
				O("}");
				cat.view = true, l.checked = true;
				x.parts = { l, cat };
				l = x;
			}
			else
				l = cat;
		}
		else
		{
			string p = Array(parts);
			Check(S("c->vcat(c, %s, %s, %d, %s)", LineRef().c_str(), Pointer(l).c_str(), (int)parts.size(), p.c_str()));
		}
	}

	E Operand(E e)
	{
		if (e.t == 'X')
			for (auto &x : e.parts)
				if (Stale(x))
				{
					string n = Decl("Val", "n");
					Each(e, [&](E &x) { string v = AsVal(Operand(x), true); O(n + " = " + v + "; " + n + ".own = 0;"); });
					E r('D', n);
					r.view = true;
					return r;
				}
		E r = Rd(e);
		if (r.t != 'D' || !Stale(e))
			return r;
		string n = Decl("Val", "n"); // If it has become unset since the check, the error message contains its name.
		O(S("%s = %s; %s.own = 0; if (%s.sym == sMISSING) %s = mkV(%s, %d);", n.c_str(), r.c.c_str(), n.c_str(), n.c_str(), n.c_str()
			, e.var && VarIndex(e.var) >= 0 ? VarTable(e.var).c_str() : Pointer(e).c_str(), (int)VARREF_LVALUE));
		r.c = n, r.var = nullptr, r.view = true;
		return r;
	}
	E Binop(SymbolType op, E a, E b)
	{
		if (op != SYM_EQUAL && op != SYM_EQUALCASE && op != SYM_NOTEQUAL && op != SYM_NOTEQUALCASE && op != SYM_IS)
			MarkArith(a), MarkArith(b);
		if ((op == SYM_EQUAL || op == SYM_EQUALCASE || op == SYM_NOTEQUAL || op == SYM_NOTEQUALCASE) && !HasStale(a) && !HasStale(b) && err_line == line)
		{
			bool cs = op == SYM_EQUALCASE || op == SYM_NOTEQUALCASE, neg = op == SYM_NOTEQUAL || op == SYM_NOTEQUALCASE;
			for (E *x : { &a, &b })
				if (x->t != 'P')
					*x = Rd(*x);
			E &k = b.text ? b : a, &v = b.text ? a : b;
			bool strings = (a.t == 'P' || a.t == 'D') && (b.t == 'P' || b.t == 'D');
			if (strings && k.text && !k.length)
			{
				string t = Tmp('I');
				if (v.t != 'P')
					O(S("if (%s.sym == sMISSING) { c->err(c, eEXPR, %s, 0); %s }", v.c.c_str(), LineRef().c_str(), Fail().c_str()));
				O(S("%s = isempty(%s, %d)%s;", t.c_str(), v.c.c_str(), (int)cs, neg ? " ^ 1" : ""));
				return E('I', t);
			}
			if (strings)
			{
				string t = Tmp('I'), hold;
				for (E *x : { &a, &b })
					if (x->t == 'P')
						hold += "hold(c, " + x->c + "); ";
				O(S("if (!seq(c, %s, %s, %s, %d, %d)) { %sif (!%s(c, %s, %s, %s, %s)) %s }", t.c_str(), a.c.c_str(), b.c.c_str(), (int)cs, (int)neg, hold.c_str()
					, cs ? neg ? "nec" : "eqc" : neg ? "ne" : "eq", LineRef().c_str(), t.c_str(), a.c.c_str(), b.c.c_str(), Fail().c_str()));
				return E('I', t);
			}
		}
		a = Operand(a), b = Operand(b);
		const char *cop = nullptr, *name = nullptr;
		bool rel = false, integer = false;
		switch (op)
		{
		case SYM_ADD: cop = "+", name = "add"; break;
		case SYM_SUBTRACT: cop = "-", name = "sub"; break;
		case SYM_MULTIPLY: cop = "*", name = "mul"; break;
		case SYM_DIVIDE: cop = "/"; break;
		case SYM_LT: cop = "<", name = "lt", rel = true; break;
		case SYM_GT: cop = ">", name = "gt", rel = true; break;
		case SYM_LTOE: cop = "<=", name = "le", rel = true; break;
		case SYM_GTOE: cop = ">=", name = "ge", rel = true; break;
		case SYM_EQUAL: cop = "==", name = "eq", rel = true; break;
		case SYM_EQUALCASE: cop = "==", name = "eqc", rel = true; break;
		case SYM_NOTEQUAL: cop = "!=", name = "ne", rel = true; break;
		case SYM_NOTEQUALCASE: cop = "!=", name = "nec", rel = true; break;
		case SYM_BITAND: cop = "&", integer = true; break;
		case SYM_BITOR: cop = "|", integer = true; break;
		case SYM_BITXOR: cop = "^", integer = true; break;
		case SYM_BITSHIFTLEFT: cop = "<<", integer = true; break;
		case SYM_BITSHIFTRIGHT: case SYM_BITSHIFTRIGHT_LOGICAL: cop = ">>", integer = true; break;
		case SYM_INTEGERDIVIDE: cop = "/", integer = true; break;
		}
		bool ii = a.t == 'I' && b.t == 'I';
		if (cop && (a.t == 'I' || a.t == 'F') && (b.t == 'I' || b.t == 'F') && (ii || !integer))
		{
			string x = a.t == 'I' && !ii ? "(F)" + a.c : a.c, y = b.t == 'I' && !ii ? "(F)" + b.c : b.c;
			if (op == SYM_DIVIDE || op == SYM_INTEGERDIVIDE)
			{
				if (!b.constant || atof(b.c.c_str() + (b.c[0] == '(')) == 0)
				{
					string z = Decl(b.t == 'I' ? "I" : "F", "z");
					O(S("%s = %s; if (%s == 0) { c->err(c, eDIV0, %s, 0); %s }", z.c_str(), b.c.c_str(), z.c_str(), ThisLine().c_str(), Fail().c_str()));
					y = op == SYM_DIVIDE ? "(F)" + z : z;
				}
				if (op == SYM_DIVIDE)
					x = "(F)" + a.c, y = "(F)" + (y.compare(0, 3, "(F)") ? y : y.substr(3));
			}
			if ((op == SYM_BITSHIFTLEFT || op == SYM_BITSHIFTRIGHT || op == SYM_BITSHIFTRIGHT_LOGICAL)
				&& !(b.constant && b.c[0] != '(' && atoi(b.c.c_str()) < 64))
			{
				string z = Decl("I", "z");
				O(S("%s = %s; if (!SHOK(%s)) { c->err(c, eEXPR, %s, 0); %s }", z.c_str(), b.c.c_str(), z.c_str(), ThisLine().c_str(), Fail().c_str()));
				y = z;
			}
			char r = rel || ii && op != SYM_DIVIDE ? 'I' : 'F';
			string t = Tmp(r);
			if (op == SYM_INTEGERDIVIDE && !b.constant) // The lowest integer divided by -1 is undefined in C++.
				O(S("%s = %s == -1 ? (I)(0 - (U)%s) : %s / %s;", t.c_str(), y.c_str(), x.c_str(), x.c_str(), y.c_str()));
			else if (op == SYM_INTEGERDIVIDE && b.c == "(-1LL)")
				O(S("%s = (I)(0 - (U)%s);", t.c_str(), x.c_str()));
			else if (ii && (op == SYM_ADD || op == SYM_SUBTRACT || op == SYM_MULTIPLY || op == SYM_BITSHIFTLEFT || op == SYM_BITSHIFTRIGHT_LOGICAL))
				O(S("%s = (I)((U)%s %s (U)%s);", t.c_str(), x.c_str(), cop, y.c_str()));
			else
				O(S("%s = %s %s %s;", t.c_str(), x.c_str(), cop, y.c_str()));
			return E(r, t);
		}
		string x = AsVal(a), y = AsVal(b);
		OtherLine(true);
		if (name)
		{
			string t = Tmp(rel ? 'I' : 'N');
			Check(S("%s(c, %s, %s, %s, %s)", name, LineRef().c_str(), t.c_str(), x.c_str(), y.c_str()));
			OtherLine(false);
			return E(rel ? 'I' : 'N', t);
		}
		string t = Tmp('N');
		Check(S("c->binop(c, %d, %s, &%s, &%s, &%s)", (int)op, LineRef().c_str(), t.c_str(), x.c_str(), y.c_str()));
		OtherLine(false);
		return integer || op == SYM_IS ? E('I', t + ".i") : op == SYM_DIVIDE ? E('F', t + ".d") : E('N', t);
	}
	E Unop(SymbolType op, E a)
	{
		if (op != SYM_BITNOT)
			MarkArith(a);
		a = Operand(a);
		if (a.t == 'I' || a.t == 'F' && op != SYM_BITNOT)
		{
			string t = Tmp(a.t);
			O(t + (op == SYM_POSITIVE ? " = " + a.c : op == SYM_BITNOT ? " = ~" + a.c : a.t == 'I' ? " = (I)(0 - (U)" + a.c + ")" : " = -" + a.c) + ";");
			return E(a.t, t);
		}
		string x = AsVal(a), t = Tmp('N');
		OtherLine(true);
		Check(S("c->unop(c, %d, %s, &%s, &%s)", (int)op, LineRef().c_str(), t.c_str(), x.c_str()));
		OtherLine(false);
		return op == SYM_BITNOT ? E('I', t + ".i") : E('N', t);
	}

	// ---- expressions
	static E Pop(vector<E> &st)
	{
		if (st.empty())
			No("stack");
		E e = st.back();
		st.pop_back();
		return e;
	}
	void Touch(E e) // A variable by itself: reading it may raise an error or initialize a class or module.
	{
		if (e.t == 'C')
		{
			vector<E> v { e };
			Guard(v);
		}
		if (e.t == 'V' && !Sure(e))
			Rd(e, true);
	}
	void Settle(vector<E> &st) // Something is about to change variables: carry out pending concatenations.
	{
		for (auto &e : st)
			if (e.t == 'C')
				e = Rd(e);
	}
	string HoldCode(vector<E> &st, bool aDone = true) // Makes values on the stack independent of the objects they were read from.
	{
		string s;
		for (auto &e : st)
		{
			if (e.loan)
			{
				s += "hold(c, " + e.c + "); ";
				if (aDone)
					e.loan = false;
			}
			s += HoldCode(e.parts, aDone);
		}
		return s;
	}
	void Hold(vector<E> &st, int aExcept = 0) // aExcept: number of values on top to ignore
	{
		vector<E> top(st.end() - min((size_t)aExcept, st.size()), st.end());
		st.resize(st.size() - top.size());
		string s = HoldCode(st);
		if (!s.empty())
			O(s);
		st.insert(st.end(), top.begin(), top.end());
	}
	bool Harmless(ExprTokenType &t) // Whether evaluating the token can't execute script code or change a value.
	{
		switch (t.symbol)
		{
		case SYM_INTEGER: case SYM_FLOAT: case SYM_STRING: case SYM_MISSING: case SYM_SUPER: case SYM_OBJECT: case SYM_COMMA: case SYM_CONCAT:
		case SYM_LOWNOT: case SYM_HIGHNOT: case SYM_NEGATIVE: case SYM_POSITIVE: case SYM_BITNOT:
		case SYM_ADD: case SYM_SUBTRACT: case SYM_MULTIPLY: case SYM_DIVIDE: case SYM_INTEGERDIVIDE: case SYM_POWER:
		case SYM_LT: case SYM_GT: case SYM_LTOE: case SYM_GTOE: case SYM_EQUAL: case SYM_EQUALCASE: case SYM_NOTEQUAL: case SYM_NOTEQUALCASE:
		case SYM_BITAND: case SYM_BITOR: case SYM_BITXOR: case SYM_BITSHIFTLEFT: case SYM_BITSHIFTRIGHT: case SYM_BITSHIFTRIGHT_LOGICAL:
			return true;
		case SYM_VAR:
			return (t.var->mType == VAR_NORMAL && !IsUpOrRef(t.var) || t.var->IsVirtual() && t.var->mVV->Get == BIV_LoopIndex) && VARREF_IS_READ(t.var_usage);
		}
		return false;
	}
	string Sub(ExprTokenType *pf, int lo, int hi, vector<E> &st) // Code of a part which may be skipped
	{
		return Capture([&] { Run(pf, lo, hi, st); });
	}
	bool Late(E &e, int k) // Whether an operand must be read later than after token k
	{
		return e.t == 'X' || e.t == 'V' && !(e.var && e.var->IsVirtual()) && Changes(e.var, k);
	}
	void Alternative(E &x, string &code, E e) // Makes e an operand of x
	{
		code += Capture([&] {
			int base = (int)x.parts.size();
			if (Dynamic(e) && !e.maybe && !e.target)
				e = Taken(e);
			if (e.t == 'X')
			{
				O(S("%s = %d + %s;", x.c.c_str(), base, e.c.c_str()));
				x.parts.insert(x.parts.end(), e.parts.begin(), e.parts.end());
				return;
			}
			if (e.t == 'V' && !(e.var && e.var->IsVirtual()))
			{
				if (e.maybe)
				{
					string set = IsSetCond(e);
					O(S("%s = %s ? %d : %d;", x.c.c_str(), set.c_str(), base, base + 1));
					e.maybe = false, e.checked = true;
					x.parts.push_back(e);
					x.parts.push_back(E('U', ""));
					return;
				}
				if (!e.target && !Sure(e))
					Rd(e), e.checked = true;
			}
			else if (e.t != 'U')
			{
				e = Rd(e, true);
				E v(e.t, Tmp(e.t));
				Move(v.c, e.t, e);
				v.maybe = e.maybe, v.str = e.str;
				e = v;
			}
			O(S("%s = %d;", x.c.c_str(), base));
			x.parts.push_back(e);
		});
	}
	// The result of ?:, &&, || or ??, whose last token is k.  sa, sb: which variables are set at the end of ca and cb.
	E Choice(int k, const string &aIf, string ca, E a, const set<int> &sa, string cb, E b, const set<int> &sb)
	{
		E r;
		if (Late(a, k) || Late(b, k))
		{
			r = E('X', Decl("int", "s"));
			assigned = sa;
			Alternative(r, ca, a);
			assigned = sb;
			Alternative(r, cb, b);
		}
		else
		{
			assigned = sa;
			ca += Capture([&] { a = Rd(a, true); });
			assigned = sb;
			cb += Capture([&] { b = Rd(b, true); });
			r.t = Join(a.t, b.t);
			r.c = Tmp(r.t);
			r.view = r.t == 'D' && (a.view || b.view); // It may be the value of a variable, without a copy.
			r.loan = r.t == 'D' && (a.loan || b.loan);
			ca += Capture([&] { Move(r.c, r.t, a, true); });
			cb += Capture([&] { Move(r.c, r.t, b, true); });
		}
		r.maybe = a.maybe || b.maybe || a.t == 'U' || b.t == 'U';
		if (a.escape >= 0 && b.escape >= 0 && xpf[a.escape].circuit_token != xpf[b.escape].circuit_token)
			No("different targets of ?");
		auto &e = a.escape >= 0 ? a : b;
		r.escape = e.escape, r.pops = e.pops;
		O("if (" + aIf + ") {");
		out += ca;
		O("} else {");
		out += cb;
		O("}");
		assigned = Both(sa, sb);
		return r;
	}
	int Maybe(int m, int aPops, int k, int hi, vector<E> &st) // SYM_MAYBE m, of which k is the last token evaluated
	{
		int c = (int)(xpf[m].circuit_token - xpf);
		if (st.back().t != 'U' && !st.back().maybe || c <= k) // Nothing depends on it.
		{
			st.back().escape = -1;
			return k;
		}
		Settle(st);
		E l = st.back();
		bool escape = c >= hi; // It belongs to an operand of another operator.
		if (escape)
			c = hi - 1;
		string cond = IsSetCond(l);
		st.back().maybe = false, st.back().escape = -1;
		if (l.t == 'V')
			st.back().checked = true;
		auto was = assigned;
		vector<E> s2 = st;
		string code = Sub(xpf, k + 1, c + 1, s2);
		auto after = assigned;
		E v = Pop(s2);
		E r = Choice(c, cond, code, v, after, "", E('U', ""), was);
		st.pop_back();
		if (escape)
		{
			if (v.escape >= 0 && xpf[v.escape].circuit_token != xpf[m].circuit_token)
				No("different targets of ?");
			r.escape = m, r.pops = max(0, aPops - (int)st.size());
		}
		for (int i = escape ? min(aPops, (int)st.size()) : aPops; i-- > 0;)
			Pop(st);
		st.push_back(r);
		return c;
	}
	int Push(E r, int k, int hi, vector<E> &st) // The result of a short-circuit operator, whose last token is k
	{
		st.push_back(r);
		return r.escape >= 0 ? Maybe(r.escape, r.pops, k, hi, st) : k;
	}

	E Gap(int k, bool aString) // A value which isn't known, see NATIVE_GAP
	{
		wchar_t id[64];
		swprintf(id, 64, L"\x1e%d %d %d", line, argi, k);
		E e(aString ? 'D' : 'N', Str(id, wcslen(id), line, argi, k));
		e.str = aString;
		return e;
	}
	void Run(ExprTokenType *pf, int lo, int hi, vector<E> &st) // Tokens lo to hi - 1
	{
		for (int k = lo; k < hi; ++k)
		{
			auto &t = pf[k];
			if (!Harmless(t) && t.symbol != SYM_FUNC)
				Hold(st, t.symbol == SYM_ASSIGN || t.symbol == SYM_ASSIGN_CONCAT || t.symbol == SYM_IFF_THEN || t.symbol == SYM_AND
					|| t.symbol == SYM_OR || t.symbol == SYM_OR_MAYBE ? 1 : 0); // The value on top is used immediately.
			if ((t.symbol == SYM_INTEGER || t.symbol == SYM_STRING) && NativeIsAddress(&t))
			{
				wchar_t id[64];
				swprintf(id, 64, L"\x1f%d %d %d", line, argi, k); // Not a constant: see NativeMarkAddress.
				st.push_back(E('D', Str(id, wcslen(id), line, argi, k)));
				continue;
			}
			if (gaps && NativeIsGap(&t))
			{
				st.push_back(Gap(k, t.symbol == SYM_STRING));
				continue;
			}
			switch (t.symbol)
			{
			case SYM_INTEGER:
			{
				E e('I', t.value_int64 == LLONG_MIN ? string("(-9223372036854775807LL - 1)") : S(t.value_int64 < 0 ? "(%lldLL)" : "%lldLL", t.value_int64));
				e.constant = true;
				st.push_back(e);
				break;
			}
			case SYM_FLOAT:
			{
				double d = t.value_double;
				E e('F', d != d ? string("__builtin_nan(\"\")") : d - d != 0 ? string(d < 0 ? "(-__builtin_inf())" : "__builtin_inf()") : S("(%a)", d));
				e.constant = d == d && d - d == 0;
				st.push_back(e);
				break;
			}
			case SYM_STRING:
				st.push_back(E('D', Str(t.marker, t.marker_length == -1 ? _tcslen(t.marker) : t.marker_length, line, argi, k)));
				st.back().constant = true;
				st.back().text = t.marker, st.back().length = (int)(t.marker_length == -1 ? _tcslen(t.marker) : t.marker_length);
				break;
			case SYM_MISSING:
				st.push_back(E('U', ""));
				break;
			case SYM_SUPER:
				st.push_back(E('S', ""));
				break;
			case SYM_OBJECT:
			{
				E e('D', Decl("Val", "n"));
				O(S("%s = mkO(L(%d));", e.c.c_str(), Ref(line, argi, k)));
				e.obj = t.object;
				if (dynamic_cast<NativeFunc *>(t.object))
					values[e.from = &t] = t.object;
				st.push_back(e);
				break;
			}
			case SYM_DYNAMIC:
			{
				Settle(st);
				string name = AsVal(Pop(st)), p = Decl("void *", "y"), space = Decl("VarL", "ys");
				Check(S("c->dyn(c, &%s, %d, %s, &%s, &%s)", name.c_str(), (int)t.var_usage | argi << 8, LineRef().c_str(), p.c_str(), space.c_str()));
				if (t.var_usage == VARREF_ISSET)
				{
					string r = Tmp('I');
					O(S("%s = %s && visset(c, %s);", r.c_str(), p.c_str(), p.c_str()));
					st.push_back(E('I', r));
					err_line = line;
					++k; // IsSet
					break;
				}
				if (t.var_usage == VARREF_READ_MAYBE)
				{
					string r = Tmp('D');
					if (Changes(nullptr, k))
					{
						E x('X', Decl("int", "s")), v('V', p), w('D', r);
						O(S("%s = !(%s && visset(c, %s)) ? 1 : isvirt(%s) ? 2 : 0;", x.c.c_str(), p.c_str(), p.c_str(), p.c_str()));
						O(S("if (%s == 2 && !vrd(c, %s, %s, %s, 1)) %s", x.c.c_str(), p.c_str(), LineRef().c_str(), r.c_str(), Fail().c_str()));
						v.checked = w.view = w.maybe = x.maybe = true;
						x.parts = { v, E('U', ""), w };
						st.push_back(x);
						break;
					}
					O(S("if (!%s) { %s = mkU(); } else if (!vrd(c, %s, %s, %s, 1)) %s", p.c_str(), r.c_str(), p.c_str(), LineRef().c_str(), r.c_str(), Fail().c_str()));
					E e('D', r);
					e.maybe = e.view = true;
					st.push_back(e);
					break;
				}
				E e('V', p);
				e.maybe = t.var_usage == VARREF_LVALUE_MAYBE;
				if (t.var_usage == VARREF_LVALUE_MAYBE)
				{
					if (pf[k + 1].symbol == SYM_OR_MAYBE)
						k = AssignMaybe(pf, k, st, e, S("!visset(c, %s)", p.c_str()));
					else
						st.push_back(e);
					break;
				}
				e.target = VARREF_IS_WRITE(t.var_usage);
				st.push_back(t.var_usage == VARREF_READ ? Look(e, k, hi, st) : e);
				break;
			}
			case SYM_VAR:
			{
				E e = MakeVar(t.var, k, t.var_usage == VARREF_READ_MAYBE || t.var_usage == VARREF_LVALUE_MAYBE);
				if (t.var_usage == VARREF_OUTPUT_VAR || t.var_usage == VARREF_REF)
					e.usage = t.var_usage;
				if (Converter(e))
					values[e.from = &t] = t.var->mObject;
				if (t.var_usage == VARREF_ISSET)
				{
					st.push_back(E('I', IsSetCode(e)));
					err_line = line; // As if the function were called
					++k;
					break;
				}
				if (t.var_usage == VARREF_LVALUE_MAYBE && pf[k + 1].symbol == SYM_OR_MAYBE)
				{
					string set = Dynamic(e) && !IsNative(e.var) ? S("visset(c, %s)", Pointer(e).c_str()) : IsSetCode(e);
					e.maybe = false;
					k = AssignMaybe(pf, k, st, e, "!" + set);
					break;
				}
				e.target = VARREF_IS_WRITE(t.var_usage);
				st.push_back(VARREF_IS_READ(t.var_usage) ? Look(e, k, hi, st) : e);
				break;
			}
			case SYM_FUNC:
				k = CallSiteCode(pf, k, st);
				break;
			case SYM_COMMA:
				Touch(Pop(st));
				break;
			case SYM_AND: case SYM_OR:
			{
				Settle(st);
				E l = Pop(st);
				int c = min((int)(t.circuit_token - pf), hi - 1); // It is behind hi if an outer operator of the same kind would be skipped as well.
				if (!Late(l, c))
					l = Rd(l);
				string cond = Cond(l);
				if (l.t == 'V')
					l.checked = true;
				auto was = assigned;
				vector<E> s2;
				string code = Sub(pf, k + 1, c + 1, s2);
				auto after = assigned;
				k = Push(Choice(c, t.symbol == SYM_AND ? cond : "!" + cond, code, Pop(s2), after, "", l, was), c, hi, st);
				break;
			}
			case SYM_IFF_THEN:
			{
				Settle(st);
				string cond = Cond(Pop(st));
				int c = (int)(t.circuit_token - pf);
				if (c >= hi || pf[c].symbol != SYM_IFF_ELSE)
					No("ternary");
				int e = min((int)(pf[c].circuit_token - pf), hi - 1); // It is behind an outer ternary's last operand if this is the end of its second one.
				auto was = assigned;
				vector<E> s1, s2;
				string code1 = Sub(pf, k + 1, c, s1);
				auto after1 = assigned;
				assigned = was;
				string code2 = Sub(pf, c + 1, e + 1, s2);
				auto after2 = assigned;
				k = Push(Choice(e, cond, code1, Pop(s1), after1, code2, Pop(s2), after2), e, hi, st);
				break;
			}
			case SYM_OR_MAYBE:
			{
				Settle(st);
				E l = Pop(st);
				int c = min((int)(t.circuit_token - pf), hi - 1); // It is behind hi if an outer operator of the same kind would be skipped as well.
				if (!Late(l, c))
					l = Rd(l, true);
				string is_set = IsSetCond(l);
				auto was = assigned;
				vector<E> s2;
				string code = Sub(pf, k + 1, c + 1, s2);
				auto after = assigned;
				if (!l.maybe) // Can't be unset.
				{
					assigned = was;
					st.push_back(l);
					k = c;
					break;
				}
				l.maybe = false, l.checked = true, l.escape = -1;
				k = Push(Choice(c, "!(" + is_set + ")", code, Pop(s2), after, "", l, was), c, hi, st);
				break;
			}
			case SYM_MAYBE:
				if (t.circuit_token)
					k = Maybe(k, t.pop_count, k, hi, st);
				break;
			case SYM_LOWNOT: case SYM_HIGHNOT:
			{
				E v = Pop(st);
				if (Known(v) == 'D')
					Guard(st);
				string c = Cond(v), r = Tmp('I');
				O(r + " = !" + c + ";");
				st.push_back(E('I', r));
				break;
			}
			case SYM_NEGATIVE: case SYM_POSITIVE: case SYM_BITNOT:
			{
				E v = Pop(st);
				if (Known(v) == 'D' || t.symbol == SYM_BITNOT)
					Guard(st);
				st.push_back(Unop(t.symbol, v));
				break;
			}
			case SYM_POST_INCREMENT: case SYM_POST_DECREMENT: case SYM_PRE_INCREMENT: case SYM_PRE_DECREMENT:
			{
				Settle(st);
				E v = Pop(st);
				if (v.t != 'V' && v.t != 'X')
				{
					NoVariable();
					st.push_back(E('I', "0LL"));
					break;
				}
				bool post = t.symbol == SYM_POST_INCREMENT || t.symbol == SYM_POST_DECREMENT;
				E one('I', "1LL"), old = Unop(SYM_POSITIVE, v);
				one.constant = true;
				if (post && (old.c[0] == 'v' || old.c[0] == '(')) // The variable itself
				{
					string s = Tmp(old.t);
					O(old.t == 'N' ? "num(" + s + ", " + old.c + ");" : s + " = " + old.c + ";");
					old.c = s;
				}
				E r = Binop(t.symbol == SYM_POST_INCREMENT || t.symbol == SYM_PRE_INCREMENT ? SYM_ADD : SYM_SUBTRACT, old, one);
				Assign(v, r);
				v.checked = true;
				st.push_back(post ? old : v.var && v.var->IsVirtual() ? r : Assigned(v, r, k));
				break;
			}
			case SYM_REF:
			{
				Settle(st);
				E v = Pop(st);
				string r = Tmp('D');
				auto ref = [&](E &x) {
					if (x.t != 'V')
						return NoVariable();
					if (x.var && IsNative(x.var))
						No("&");
					Check(S("c->vref(c, %s, L(%d), &%s)", Pointer(x).c_str(), Ref(line, argi, 2000000 + k), r.c_str()));
				};
				if (v.t == 'X')
					Each(v, ref);
				else
					ref(v);
				LineRef();
				st.push_back(E('D', r));
				st.back().view = true;
				break;
			}
			case SYM_ASSIGN:
			{
				Settle(st);
				E r = Pop(st), l = Pop(st);
				bool isset = pf[k - 1].symbol != SYM_INVALID && hi > k + 1 && pf[k + 1].symbol == SYM_FUNC && pf[k + 1].callsite->func
					&& !_tcsicmp(pf[k + 1].callsite->func->mName, _T("IsSet"));
				if (l.t == 'X' || !l.var || l.var->IsVirtual())
				{
					vector<E> v { r };
					Hold(v);
					r = v[0];
				}
				else if (r.loan && Dynamic(l))
					O("if (isvirt(" + Pointer(l) + ")) hold(c, " + r.c + ");"); // __Value could change the object it is from.
				if (l.var && l.var->IsVirtual() || Dynamic(l) && r.t != 'U')
					r = Rd(r, true);
				last_op = pf[k + 1].symbol == SYM_INVALID;
				Assign(l, r);
				last_op = true;
				if (isset)
				{
					l.maybe = true;
					l.checked = false;
					st.push_back(E('I', IsSetCond(l)));
					++k;
				}
				else if (l.var && l.var->IsVirtual())
					st.push_back(r);
				else if (r.t == 'U' && pf[k + 1].symbol != SYM_REF)
					st.push_back(r);
				else
				{
					l.maybe = r.maybe && pf[k + 1].symbol != SYM_REF;
					l.checked = !l.maybe && r.t != 'U';
					st.push_back(r.t == 'U' || pf[k + 1].symbol == SYM_REF ? l : Assigned(l, r, k));
				}
				break;
			}
			case SYM_ASSIGN_CONCAT:
			{
				E r = Pop(st);
				Settle(st);
				E l = Pop(st);
				vector<E> parts = r.t == 'C' ? r.parts : vector<E> { r };
				AssignConcat(l, parts);
				if (l.t != 'X')
					l.checked = true;
				st.push_back(l);
				break;
			}
			case SYM_CONCAT:
			{
				E r = Pop(st), l = Pop(st), e('C', "");
				if (r.t == 'C' && l.t != 'C' && !l.constant && !l.str && Known(l) == 'D') // a . (b . c)
					r = Rd(r);
				if (l.t == 'C')
					e.guarded = l.guarded;
				for (auto &x : { l, r })
					if (x.t == 'C')
						e.parts.insert(e.parts.end(), x.parts.begin(), x.parts.end());
					else
						e.parts.push_back(x);
				st.push_back(e);
				break;
			}
			case SYM_ASSIGN_ADD: case SYM_ASSIGN_SUBTRACT: case SYM_ASSIGN_MULTIPLY: case SYM_ASSIGN_DIVIDE: case SYM_ASSIGN_INTEGERDIVIDE:
			case SYM_ASSIGN_BITOR: case SYM_ASSIGN_BITXOR: case SYM_ASSIGN_BITAND: case SYM_ASSIGN_BITSHIFTLEFT: case SYM_ASSIGN_BITSHIFTRIGHT:
			case SYM_ASSIGN_BITSHIFTRIGHT_LOGICAL:
			{
				static const map<int, SymbolType> ops = { { SYM_ASSIGN_ADD, SYM_ADD }, { SYM_ASSIGN_SUBTRACT, SYM_SUBTRACT }, { SYM_ASSIGN_MULTIPLY, SYM_MULTIPLY }
					, { SYM_ASSIGN_DIVIDE, SYM_DIVIDE }, { SYM_ASSIGN_INTEGERDIVIDE, SYM_INTEGERDIVIDE }, { SYM_ASSIGN_BITOR, SYM_BITOR }, { SYM_ASSIGN_BITXOR, SYM_BITXOR }
					, { SYM_ASSIGN_BITAND, SYM_BITAND }, { SYM_ASSIGN_BITSHIFTLEFT, SYM_BITSHIFTLEFT }, { SYM_ASSIGN_BITSHIFTRIGHT, SYM_BITSHIFTRIGHT }
					, { SYM_ASSIGN_BITSHIFTRIGHT_LOGICAL, SYM_BITSHIFTRIGHT_LOGICAL } };
				Settle(st);
				E r = Pop(st), l = Pop(st);
				r = Rd(r);
				if (r.t == 'D' && (l.t == 'V' && !Sure(l) || l.t == 'X')) // If the variable is unset: the interpreter looks at the right operand first.
				{
					string is_set = IsSetCond(l), x = AsVal(r), z = Tmp('N');
					O(S("if (!%s && !add(c, %s, %s, mkI(0), %s)) %s", is_set.c_str(), LineRef().c_str(), z.c_str(), x.c_str(), Fail().c_str()));
				}
				E v = Binop(ops.at(t.symbol), l, r);
				Assign(l, v);
				l.checked = true;
				st.push_back(l.var && l.var->IsVirtual() ? v : Assigned(l, v, k));
				break;
			}
			case SYM_ADD: case SYM_SUBTRACT: case SYM_MULTIPLY: case SYM_DIVIDE: case SYM_INTEGERDIVIDE: case SYM_POWER:
			case SYM_LT: case SYM_GT: case SYM_LTOE: case SYM_GTOE: case SYM_EQUAL: case SYM_EQUALCASE: case SYM_NOTEQUAL: case SYM_NOTEQUALCASE:
			case SYM_BITAND: case SYM_BITOR: case SYM_BITXOR: case SYM_BITSHIFTLEFT: case SYM_BITSHIFTRIGHT: case SYM_BITSHIFTRIGHT_LOGICAL: case SYM_IS:
			{
				E b = Pop(st), a = Pop(st);
				char ta = Known(a), tb = Known(b);
				if (ta != 'I' && ta != 'F' || tb != 'I' && tb != 'F' || t.symbol == SYM_DIVIDE || t.symbol == SYM_POWER || IS_INTEGER_OPERATOR(t.symbol))
					Guard(st);
				if (t.symbol == SYM_IS)
					Harmless(b);
				st.push_back(Binop(t.symbol, a, b));
				break;
			}
			default:
				No(S("operator %d", (int)t.symbol));
			}
		}
	}
	string IsSetCode(E &e)
	{
		if (e.var && IsNative(e.var))
		{
			int i = VarIndex(e.var);
			if (assigned.count(i))
				return "1LL";
			if (!Type(e.var))
				Widen(e.var, 'D');
			string r = Tmp('I');
			O(r + " = !(" + IsUnset(e.var) + ");");
			return r;
		}
		string r = Tmp('I');
		O(S("%s = visset(c, %s);", r.c_str(), Pointer(e).c_str()));
		LineRef();
		return r;
	}
	int AssignMaybe(ExprTokenType *pf, int k, vector<E> &st, E &v, const string &aUnset) // v ??= value
	{
		Settle(st);
		int c = (int)(pf[k + 1].circuit_token - pf);
		auto was = assigned;
		if (Dynamic(v) && pf[c + 1].symbol != SYM_REF)
		{
			// Possibly an object with a __Value property, which is retrieved once and is then the result.
			E x('X', Decl("int", "s")), w('D', Tmp('D'));
			string p = Pointer(v);
			O(S("%s = isvirt(%s);", x.c.c_str(), p.c_str()));
			O(S("if (%s && !vrd(c, %s, %s, %s, 1)) %s", x.c.c_str(), p.c_str(), LineRef().c_str(), w.c.c_str(), Fail().c_str()));
			bool used = !(pf[c + 1].symbol == SYM_COMMA || pf[c + 1].symbol == SYM_INVALID && cur->mActionType == ACT_EXPRESSION);
			vector<E> s2 { v };
			bool old = std::exchange(want_value, used);
			string code = Sub(pf, k + 2, c + 1, s2);
			want_value = old;
			if (used) code += Capture([&]
			{
				O("if (" + x.c + ") {");
				++depth;
				Move(w.c, 'D', Rd(Pop(s2), true));
				--depth;
				O("}");
			});
			O(S("if (%s ? %s.sym == sMISSING : %s) {", x.c.c_str(), w.c.c_str(), aUnset.c_str()));
			out += code;
			O("}");
			assigned = Both(was, assigned);
			if (!used)
				st.push_back(E('I', "0LL"));
			else
			{
				w.view = true;
				x.parts = { v, w };
				st.push_back(x);
			}
			return c;
		}
		vector<E> s2 { v };
		string code = Sub(pf, k + 2, c + 1, s2);
		O("if (" + aUnset + ") {");
		out += code;
		O("}");
		assigned = Both(was, assigned);
		st.push_back(v);
		return c;
	}

	int CallSiteCode(ExprTokenType *pf, int k, vector<E> &st)
	{
		bool other = err_line != line;
		k = CallSiteCode2(pf, k, st);
		if (other)
			O("c->after = 0;");
		err_line = line;
		return k;
	}
	bool Deletes(int k) // Whether an object may be deleted by what follows in the statement.  Accessors of properties are ignored.
	{
		for (auto t = xpf + k + 1; t->symbol != SYM_INVALID; ++t)
			if (t->symbol == SYM_FUNC ? (t->callsite->flags & IT_BITMASK) != IT_GET && !(t->callsite->func && t->callsite->func->IsBuiltIn()) : t->symbol == SYM_ASSIGN)
				return true;
		return false;
	}
	int CallSiteCode2(ExprTokenType *pf, int k, vector<E> &st)
	{
		auto cs = pf[k].callsite;
		int type = cs->flags & IT_BITMASK, n = cs->param_count;
		Settle(st);
		if ((int)st.size() < n)
			No("stack");
		bool leave = (cs->flags & EIF_LEAVE_PARAMS) != 0;
		auto before = st;
		vector<E> ps(st.end() - n, st.end());
		st.resize(st.size() - n);
		E member, target;
		if (cs->flags & EIF_STACK_MEMBER)
			member = Pop(st);
		bool has_target = !cs->func;
		if (has_target)
			target = Pop(st);
		Func *func = cs->func;
		if (has_target && !cs->member && !member.t)
			func = target.t == 'V' && target.var && target.var->mType == VAR_CONSTANT && target.var->IsObject() && !target.var->IsUninitialized()
				? dynamic_cast<Func *>(target.var->mObject) : dynamic_cast<Func *>(target.obj);
		if (has_target && !member.t && (cs->member ? type != IT_SET && _tcsicmp(cs->member, _T("DefineProp")) && _tcsicmp(cs->member, _T("DeleteProp")) : type == IT_CALL))
			Harmless(target);
		else if (has_target && cs->member) // MyFunc.DefineProp("Call", ...)
		{
			auto obj = target.t == 'V' && target.var && target.var->mType == VAR_CONSTANT && target.var->IsObject() && !target.var->IsUninitialized() ? target.var->mObject : target.obj;
			if (dynamic_cast<UserFunc *>(obj))
				values[&pf[k]] = obj;
		}
		bool last = pf[k + 1].symbol == SYM_INVALID;
		bool discard = (cs->flags & EIF_UNSET_RETURN) && !leave && (pf[k + 1].symbol == SYM_COMMA || last && cur->mActionType == ACT_EXPRESSION);
		bool miss_ok = last && cur->mActionType == ACT_RETURN && fn && fn->IsFatArrow() && type == IT_CALL;
		if (type == IT_CALL && !cs->member && !member.t && !(cs->flags & EIF_VARIADIC) && !leave && err_line == line)
		{
			E r;
			if (Intrinsic(func, has_target ? target : E(), ps, st, k, r))
			{
				st.push_back(r);
				return k;
			}
		}
		bool plain = !member.t && !(cs->flags & EIF_VARIADIC) && err_line == line, get = has_target && plain && type == IT_GET && (n == 0 || n == 1 && !cs->member);
		if (!get) // Everything but the target
		{
			bool loan = target.loan;
			target.loan = false;
			vector<E> m { member, target };
			string done = leave ? HoldCode(before) : "", code;
			for (auto *v : { &st, &m, &ps })
				code += HoldCode(*v);
			if (!leave)
				done = code;
			if (!done.empty())
				O(done);
			member = m[0], target = m[1], target.loan = loan;
		}
		string ln = LineCall();

		if (func && type == IT_CALL && !cs->member && !member.t && !(cs->flags & EIF_VARIADIC))
			if (auto uf = func->IsBuiltIn() ? nullptr : dynamic_cast<UserFunc *>(func))
			{
				E r;
				if (Direct(uf, ps, pf, k, discard, miss_ok || (cs->flags & EIF_UNSET_RETURN), r))
				{
					st = leave ? before : st;
					st.push_back(r);
					return k;
				}
			}

		string T = "0", M, mode;
		if (has_target)
		{
			if (target.t == 'S')
			{
				T = "&" + AsVal(MakeVar(fn->mParam[0].var, -3));
				mode = "mSUPER";
			}
			else
			{
				T = "&" + AsVal(target, true); // The value: a variable's object is found faster.
				if (Stale(target))
				{
					string n = Decl("Val", "n");
					O(S("%s = %s; %s.own = 0; if (%s.sym == sMISSING) %s = %s;", n.c_str(), T.c_str() + 1, n.c_str(), n.c_str(), n.c_str(), Str(_T(""), 0).c_str()));
					T = "&" + n;
				}
			}
		}
		if (miss_ok)
			mode += mode.empty() ? "mMISSOK" : " | mMISSOK";
		if (mode.empty())
			mode = "0";
		vector<string> v;
		int variables = 0; // Strings in native variables which DynaCall must see as variables
		for (auto &e : ps)
		{
			if (has_target && !func && !cs->member && !member.t && type == IT_CALL && !(cs->flags & EIF_VARIADIC) && v.size() < 16 && e.t == 'V' && e.var && IsNative(e.var) && Type(e.var) == 'D')
				variables |= 256 << v.size();
			v.push_back(ArgVal(e));
		}
		if (variables)
			mode = S("%d + %s", variables, mode.c_str());
		M = member.t ? "&" + AsVal(member, true) : "0";
		string csr = CallRef(k);
		ln = LineRef();
		if (target.loan && Deletes(k)) // The interpreter releases a value at the end of the statement.
			O("holdobj(c, " + target.c + ");");
		OtherLine(true);
		string array;
		for (auto &x : v)
			array += (array.empty() ? "&" : ", &") + x;
		if (target.loan && !get)
			O("holdstr(c, " + target.c + ");");
		if (type == IT_SET)
		{
			if (has_target && plain)
			{
				string fast;
				if (!cs->member && n == 2 && target.t != 'S')
					fast = S("if (!setitem(c, %s, %s, %s)) ", T.c_str() + 1, v[1].c_str(), v[0].c_str());
				if (v[n - 1][0] == 'T' && last) // A temporary
				{
					mode += " | mTEMP";
					if (ps.back().c == v[n - 1])
						ps.back().loan = ps.back().view = true;
				}
				O(fast + S("{ Val *p[] = { %s }; if (!c->pset(c, %s, %s, %s, p, %d, %s)) %s }", array.c_str(), csr.c_str(), ln.c_str(), T.c_str(), n, mode.c_str(), Fail().c_str()));
			}
			else
				O(S("{ Val *p[] = { %s }; if (!c->set(c, %s, %s, %s, p, %d, %s, %s)) %s }", array.c_str(), csr.c_str(), ln.c_str(), T.c_str(), n, M.c_str(), mode.c_str(), Fail().c_str()));
			st.push_back(ps.back());
			return k;
		}
		string r = Tmp('D');
		if (get)
		{
			// Values which are still needed must be protected only if a function has to be called.
			vector<E> &rest = leave ? before : st;
			string hold = HoldCode(rest, false) + (leave ? "" : HoldCode(ps, false)), fast;
			if (target.loan && !leave)
				hold += "holdstr(c, " + target.c + "); ";
			if (n)
				fast = target.t != 'S' ? S("if (!getitem(c, %s, %s, %s)) ", r.c_str(), T.c_str() + 1, v[0].c_str()) : "";
			else if (!hold.empty() && target.t != 'S')
				fast = S("if (!c->pown(c, %s, &%s, %s)) ", csr.c_str(), r.c_str(), T.c_str());
			if (fast.empty())
				Hold(rest);
			O(fast + S("{ %sVal *p[] = { %s }; if (!c->pget(c, %s, %s, &%s, %s, p, %d, %s)) %s }", hold.c_str(), array.empty() ? "0" : array.c_str(), csr.c_str(), ln.c_str(), r.c_str(), T.c_str(), n, mode.c_str(), Fail().c_str()));
		}
		else if (has_target && plain)
			O(S("{ Val *p[] = { %s }; if (!c->%s(c, %s, %s, &%s, %s, p, %d, %s)) %s }", array.empty() ? "0" : array.c_str(), type == IT_GET ? "pget" : "pcall", csr.c_str(), ln.c_str(), r.c_str(), T.c_str(), n, mode.c_str(), Fail().c_str()));
		else
			O(S("{ Val *p[] = { %s }; if (!c->call(c, %s, %s, &%s, %s, p, %d, %s, %s)) %s }", array.empty() ? "0" : array.c_str(), csr.c_str(), ln.c_str(), r.c_str(), T.c_str(), n, M.c_str(), mode.c_str(), Fail().c_str()));
		E result('D', r);
		result.loan = result.view = has_target && plain && type == IT_GET;
		result.maybe = miss_ok || (cs->flags & EIF_UNSET_RETURN);
		static const set<wstring> sInteger = { L"StrLen", L"InStr", L"Ord", L"StrCompare", L"IsObject", L"IsNumber", L"IsInteger", L"IsFloat", L"IsAlpha", L"IsAlnum"
			, L"IsDigit", L"IsXDigit", L"IsUpper", L"IsLower", L"IsSpace", L"IsTime", L"IsLabel", L"VerCompare", L"HasProp", L"HasBase", L"HasMethod" };
		if (!result.maybe && func && func->IsBuiltIn() && type == IT_CALL && sInteger.count(func->mName) && !modified.count(func))
			result = E('I', r + ".i");
		if (leave)
		{
			st = before;
			if ((cs->flags & EIF_UNSET_RETURN) && pf[k + 1].symbol == SYM_OR_MAYBE) // x.y ??= z
			{
				int c = (int)(pf[k + 1].circuit_token - pf);
				auto was = assigned;
				vector<E> s2 = st;
				string code = Sub(pf, k + 2, c + 1, s2);
				auto after = assigned;
				result.maybe = false;
				E chosen = Choice(c, r + ".sym == sMISSING", code, Pop(s2), after, "", result, was);
				st.resize(st.size() - n - (member.t ? 1 : 0) - (has_target ? 1 : 0));
				st.push_back(chosen);
				return c;
			}
		}
		st.push_back(result);
		return k;
	}
	string LineCall() { return ""; }

	bool Direct(UserFunc *f, vector<E> &ps, ExprTokenType *pf, int k, bool aDiscard, bool aMaybe, E &r) // Call another native function directly
	{
		int count = f->mParamCount;
		if ((int)ps.size() > count || modified.count(f) || GetInfo(f).frame || !GetInfo(f).bad.empty() || !IsCallable(f))
			return false;
		for (int i = 0; i < count; ++i)
			if (f->mParam[i].is_byref) // The runtime checks the parameters.
				return false;
		vector<E> a;
		for (int i = 0; i < count; ++i)
		{
			if (i < (int)ps.size() && ps[i].t != 'U' && !ps[i].maybe)
			{
				a.push_back(ps[i]);
				continue;
			}
			auto &p = f->mParam[i];
			if (i < (int)ps.size() && ps[i].maybe && p.default_type != PARAM_DEFAULT_UNSET && p.default_type != PARAM_DEFAULT_EXPR)
				return false;
			switch (p.default_type)
			{
			case PARAM_DEFAULT_INT: a.push_back(E('I', p.default_int64 == LLONG_MIN ? string("(-9223372036854775807LL - 1)") : S("(%lldLL)", p.default_int64))); break;
			case PARAM_DEFAULT_FLOAT: a.push_back(E('F', S("(%a)", p.default_double))); break;
			case PARAM_DEFAULT_STR: a.push_back(E('D', Str(p.default_str, _tcslen(p.default_str), -1 - findex[f], i))); break;
			case PARAM_DEFAULT_NONE: return false;
			default:
				a.push_back(i < (int)ps.size() ? ps[i] : E('U', ""));
			}
		}
		string types;
		for (auto &e : a)
			e = Rd(e, true);
		for (auto &e : a) // Nothing may fail from here on, because what arg() copies is released by the function.
		{
			if (e.t == 'N' || e.t == 'D' && !e.constant) // The function called releases or takes over what it gets as owner: see arg().
			{
				string n = Decl("Val", "n");
				if (e.t == 'N' || e.var || e.c[0] != 'T')
					O(S("%s = %s; %s.own = 0;", n.c_str(), e.c.c_str(), n.c_str()));
				else
					O(S("arg(c, %s, %s, %d);", n.c_str(), e.c.c_str(), e.view && !e.str));
				if (e.maybe)
					O(S("if (%s.sym == sMISSING) unset(%s);", n.c_str(), n.c_str()));
				e.c = n;
			}
			types += e.t == 'N' ? 'D' : e.t;
		}
		Spec *s = Want(f, types);
		if (!s)
			No("call"); // The state has changed; can't happen because of the checks above.
		string args;
		for (int i = 0; i < count; ++i)
			args += ", " + (s->types[i] == 'D' && (a[i].t == 'I' || a[i].t == 'F') ? AsVal(a[i]) : a[i].c);
		s->callers.insert(key);
		if (s->impure)
			O("*c->line = " + LineRef() + ";");
		err_line = line;
		char t = s->ret ? s->ret : 'I';
		bool unset = (s->unset || s->blank) && !aDiscard;
		if (unset && (aMaybe || s->blank && compat))
			t = 'D';
		string name = Key(f, s->types);
		string v = Tmp(t), dest = v;
		if (t == 'D' && s->ret && s->ret != 'D')
			dest = Tmp(s->ret);
		else if (t == 'D' && !s->ret)
			dest = Tmp('I');
		if (!unset)
			O(S("if (!%s(c, %s%s)) %s", name.c_str(), dest.c_str(), args.c_str(), (s->risk ? Fail() : FailHard()).c_str()));
		else
		{
			string rc = Decl("int", "r");
			O(S("%s = %s(c, %s%s);", rc.c_str(), name.c_str(), dest.c_str(), args.c_str()));
			string set = dest == v ? "" : s->ret == 'N' ? S("num(%s, %s); %s.own = 0;", v.c_str(), dest.c_str(), v.c_str()) : v + (s->ret == 'F' ? " = mkF(" : " = mkI(") + dest + ");";
			O(S("if (%s == 1) { %s }", rc.c_str(), set.c_str()));
			O(S("else if (!%s) %s", rc.c_str(), (s->risk ? Fail() : FailHard()).c_str()));
			if (compat && s->blank && !(pf[k].callsite->flags & EIF_UNSET_RETURN)) // With ? or ??, it is unset.
				O(S("else if (%s == rBLANK) { %s = %s; }", rc.c_str(), v.c_str(), Str(_T(""), 0).c_str()));
			if (aMaybe)
				O(S("else { %s = mkU(); %s.i = %s != rBLANK;%s }", v.c_str(), v.c_str(), rc.c_str(), cur->mActionType == ACT_RETURN && !(pf[k].callsite->flags & EIF_UNSET_RETURN)
					? S(" if (%s == rUNSET) { c->unsetret(c, %s, %s); %s }", rc.c_str(), CallRef(k).c_str(), LineRef().c_str(), Fail().c_str()).c_str() : ""));
			else
				O(S("else { c->unsetret(c, %s, %s); %s }", CallRef(k).c_str(), LineRef().c_str(), Fail().c_str()));
		}
		r = aDiscard ? E('U', "") : E(t, v);
		r.maybe = !aDiscard && unset && aMaybe;
		return true;
	}

	static BuiltInFunctionType Converter(const E &e) // The function which is called by Integer(x), for instance.
	{
		if (e.t != 'V' || !e.var || e.var->mType != VAR_CONSTANT || !e.var->IsObject() || e.var->IsUninitialized())
			return nullptr;
		auto cls = dynamic_cast<Object *>(e.var->mObject);
		auto f = cls ? dynamic_cast<BuiltInFunc *>(cls->GetOwnPropMethod(_T("Call"))) : nullptr;
		return f ? f->mBIF : nullptr;
	}
	bool Intrinsic(Func *f, E target, vector<E> &ps, vector<E> &st, int k, E &r) // Built-in functions written inline (b_... in native_rt.h)
	{
		static const struct { const wchar_t *name; const char *fn; int min, max; char type; const char *extra; } table[] = {
			{ L"Abs", "abs", 1, 1, 'N', "" }, { L"Mod", "mod", 2, 2, 'N', "" }, { L"Min", "minmax", 1, 6, 'N', "true, " }, { L"Max", "minmax", 1, 6, 'N', "false, " }
			, { L"Floor", "floor", 1, 1, 'I', ", 0" }, { L"Ceil", "floor", 1, 1, 'I', ", 1" }, { L"Round", "floor", 1, 1, 'I', ", 2" }
			, { L"Sqrt", "sqrt", 1, 1, 'F', "" }, { L"Sin", "math", 1, 1, 'F', ", mSIN" }, { L"Cos", "math", 1, 1, 'F', ", mCOS" }, { L"Tan", "math", 1, 1, 'F', ", mTAN" }
			, { L"ASin", "math", 1, 1, 'F', ", mASIN" }, { L"ACos", "math", 1, 1, 'F', ", mACOS" }, { L"ATan", "math", 1, 1, 'F', ", mATAN" }
			, { L"Exp", "math", 1, 1, 'F', ", mEXP" }, { L"Log", "math", 1, 1, 'F', ", mLOG" }, { L"Ln", "math", 1, 1, 'F', ", mLN" }
			, { L"IsInteger", "isnum", 1, 1, 'I', ", 0" }, { L"IsNumber", "isnum", 1, 1, 'I', ", 1" }, { L"IsFloat", "isnum", 1, 1, 'I', ", 2" }, { L"IsObject", "isobj", 1, 1, 'I', "" }
			, { L"StrLen", "strlen", 1, 1, 'I', "" }, { L"SubStr", "substr", 2, 3, 'P', "" }, { L"Ord", "ord", 1, 1, 'I', "" }, { L"Chr", "chr", 1, 1, 'D', "" }
			, { L"InStr", "instr", 2, 4, 'I', "" }, { L"Trim", "trim", 1, 2, 'P', ", 0" }, { L"LTrim", "trim", 1, 2, 'P', ", 1" }, { L"RTrim", "trim", 1, 2, 'P', ", 2" }
			, { L"StrReplace", "replace", 2, 4, 'D', "" }, { L"StrSplit", "split", 1, 3, 'D', "" }, { L"StrUpper", "case", 1, 1, 'D', ", 1" }, { L"StrLower", "case", 1, 1, 'D', ", 0" }
			, { L"Round", "round", 2, 2, 'D', "" }
			, { L"NumGet", "numget", 2, 3, 0, "" }, { L"NumPut", "numput", 3, 4, 'I', "" } };
		static const int integer = _countof(table);
		int n = (int)ps.size(), i = 0;
		string fn, extra;
		char type;
		if (f && f->IsBuiltIn())
		{
			for (; i < _countof(table) && (_tcsicmp(table[i].name, f->mName) || n > table[i].max); ++i);
			if (i == _countof(table) || n < table[i].min || modified.count(f))
				return false;
			fn = table[i].fn, extra = table[i].extra, type = table[i].type;
		}
		else if (!f && n == 1)
		{
			auto b = Converter(target);
			if (b && modified.count(target.var->mObject))
				return false;
			if (b == BIF_Integer) fn = "int", type = 'I';
			else if (b == BIF_Float) fn = "float", type = 'F';
			else if (b == BIF_Number) fn = "num", type = 'N';
			else return false;
		}
		else
			return false;
		for (int a = 0; a < n; ++a)
			if (ps[a].t != 'V' && HasStale(ps[a]) || ps[a].maybe || ps[a].t == 'S' || ps[a].t == 'U' && !(a == 2 && (fn == "instr" || fn == "substr" || fn == "replace") || a == 1 && fn == "split"))
				return false;
		// Constant parameters which decide what is done
		string data;
		bool flt = false;
		int sense = 0;
		if (fn == "numget" || fn == "numput")
		{
			E &e = ps[fn == "numget" ? n - 1 : 0];
			if (!e.text || !*e.text)
				return false;
			LPCTSTR t = e.text;
			bool sign = ctoupper(*t) != 'U';
			t += !sign;
			switch (ctoupper(*t)) // Like ConvertNumGetType
			{
			case 'P': data = sign ? "I" : "U"; if (sizeof(void *) == 4) data = sign ? "int" : "unsigned"; break;
			case 'I': data = _tcschr(t, '6') ? "I" : sign ? "int" : "unsigned"; break;
			case 'S': data = sign ? "short" : "unsigned short"; break;
			case 'C': data = sign ? "signed char" : "unsigned char"; break;
			case 'D': data = "double", flt = true; break;
			case 'F': data = "float", flt = true; break;
			default: return false;
			}
			if (fn == "numget")
				type = flt ? 'F' : 'I';
		}
		if (fn == "round" && (!ps[1].constant || ps[1].t != 'I' || atoi(ps[1].c.c_str()) <= 0)) // Returns a number.
			return false;
		int cs = fn == "instr" ? 2 : 3;
		if ((fn == "instr" || fn == "replace") && n > cs && ps[cs].t != 'U')
		{
			if (!ps[cs].constant || ps[cs].t != 'I')
				return false;
			sense = atoi(ps[cs].c.c_str());
			if (sense != 0 && sense != 1)
				return false;
		}
		vector<string> v;
		string all;
		for (auto &e : ps)
		{
			if (e.t == 'U')
			{
				v.push_back("");
				all += ", mkU()";
				continue;
			}
			if (type == 'I' && fn != "strlen" && fn != "ord" && fn != "isnum" && fn != "isobj" || type == 'F' || type == 'N')
				MarkArith(e);
			if (e.t != 'P' || fn == "instr" || fn == "isobj" || fn == "minmax" || fn == "abs" || fn == "mod" || fn == "math" || fn == "sqrt" || fn == "replace" || fn == "split" || fn == "case" || fn == "round" || fn == "numput" || fn == "numget")
				e = Operand(e); // Like Rd(), but a variable may have become unset.
			v.push_back(e.c);
			all += ", " + (e.t == 'I' && e.constant ? "(I)" + e.c : e.c);
		}
		if (fn == "abs" && (ps[0].t == 'I' || ps[0].t == 'F'))
			type = ps[0].t;
		if (fn == "mod" || fn == "minmax")
		{
			int ni = 0, nf = 0;
			for (auto &e : ps)
				ni += e.t == 'I', nf += e.t == 'F';
			if (ni == n)
				type = 'I';
			else if (nf == n || fn == "mod" && ni + nf == n)
				type = 'F';
		}
		string t = Tmp(type == 'P' ? 'D' : type), call = "b_" + fn;
		auto num = [&](int a) { return a < n && ps[a].t != 'U' ? ps[a].t == 'I' && ps[a].constant ? "(I)" + v[a] : v[a] : string("0LL"); };
		auto val = [&](int a) { return ps[a].t == 'I' || ps[a].t == 'F' ? "mk(" + num(a) + ")" : v[a]; };
		if (fn == "minmax")
			call += "(c, " + extra + t + all + ")";
		else if (fn == "substr")
			call += "(c, " + t + ", " + val(0) + ", " + num(1) + ", " + num(2) + (n < 3 || ps[2].t == 'U' ? ", true)" : ", false)");
		else if (fn == "instr")
			call += "(c, " + t + ", " + val(0) + ", " + val(1) + S(", %d, ", sense) + (n > 3 ? num(3) : "1LL") + ")";
		else if (fn == "replace")
			call += "(c, " + t + ", " + val(0) + ", " + val(1) + ", " + (n > 2 && ps[2].t != 'U' ? val(2) : "c->K[0]") + S(", %d)", sense);
		else if (fn == "split")
		{
			call += "(c, " + t + ", " + val(0);
			for (int a = 1; a < 3; ++a)
				call += a < n && ps[a].t != 'U' ? ps[a].t == 'I' || ps[a].t == 'F' ? string(", &c->K[0]") : ", &" + v[a] : string(", 0");
			call += ")";
			for (int a = 1; a < n; ++a)
				if (ps[a].t == 'I' || ps[a].t == 'F')
					call = "0";
		}
		else if (fn == "case")
			call += "(c, " + t + ", " + val(0) + extra + ")";
		else if (fn == "round")
			call += "(c, " + t + ", " + num(0) + ", " + num(1) + ")";
		else if (fn == "trim")
			call += "(c, " + t + ", " + val(0) + ", " + (n > 1 ? ps[1].t == 'I' || ps[1].t == 'F' ? string("&c->K[0]") : "&" + v[1] : string("0")) + extra + ")";
		else if (fn == "numget")
			call += "<" + data + ">(c, " + t + ", " + num(0) + ", " + (n > 2 ? num(1) : "0LL") + ")";
		else if (fn == "numput")
			call += "<" + data + ">(c, " + t + ", " + num(1) + ", " + num(2) + ", " + (n > 3 ? num(3) : "0LL") + (flt ? ", true)" : ", false)");
		else if (fn == "strlen" || fn == "ord" || fn == "isnum" || fn == "isobj" || fn == "float" || fn == "num")
			call += "(c, " + t + ", " + val(0) + extra + ")";
		else
			call += "(c, " + t + all + extra + ")";
		if (fn == "trim" && n > 1 && (ps[1].t == 'I' || ps[1].t == 'F'))
			call = "0";
		// The general way, for anything unusual
		string save, hold = HoldCode(st, false), g = type == 'D' || type == 'P' ? t : Tmp('D');
		std::swap(save, out);
		++depth;
		if (!hold.empty())
			O(hold);
		for (auto &e : ps)
			if (e.t == 'P' || e.loan)
				O("hold(c, " + e.c + ");");
		string fv = target.t ? "&" + AsVal(target, true) : "0";
		O(S("if (!gcall(c, %s, %s, &%s, %s%s)) %s", CallRef(k).c_str(), LineRef().c_str(), g.c_str(), fv.c_str(), all.c_str(), Fail().c_str()));
#ifdef NATIVE_V20 // The result is "" if OnError ignored an error; the rest of the statement is skipped then.
		if (type == 'I' || type == 'F' || type == 'N')
			O(S("if (!isnum(%s)) { c->res = 1; %s }", g.c_str(), Fail().c_str()));
#endif
		if (type == 'I' || type == 'F')
			O(t + " = " + g + (type == 'I' ? ".i;" : ".d;"));
		else if (type == 'N')
			O("num(" + t + ", " + g + ");");
		--depth;
		std::swap(save, out);
		O(Small() ? string("{") : "if (!" + call + ") {");
		out += save;
		O("}");
		r = E(type, t);
		if (type == 'P' || fn == "replace") // It may be the unchanged parameter.
			r.loan = r.view = true;
		return true;
	}

	E Arg(Line *l, int a)
	{
		argi = a;
		auto &arg = l->mArg[a];
		if (arg.is_expression)
		{
			int n = 0;
			while (arg.postfix[n].symbol != SYM_INVALID)
				++n;
			vector<E> st;
			xpf = arg.postfix, selects = SelectsTarget(arg.postfix);
			Run(arg.postfix, 0, n, st);
			if (st.size() != 1)
				No("stack");
			if (a + 1 < l->mArgc)
				Hold(st);
			return st[0];
		}
		if (arg.type == ARG_TYPE_INPUT_VAR) // x := (y?) is one, too.
			return MakeVar(VAR(arg), -1, arg.postfix && arg.postfix->symbol == SYM_VAR && arg.postfix->var_usage == VARREF_READ_MAYBE);
		if (arg.postfix)
		{
			vector<E> st;
			xpf = arg.postfix, selects = false;
			Run(arg.postfix, 0, 1, st);
			return st[0];
		}
		if (gaps && NativeIsGap(arg.text))
			return Gap(-1, true);
		E e('D', Str(arg.text, _tcslen(arg.text), line, argi, -1));
		e.constant = true;
		return e;
	}

	// ---- statements
	bool ended; // Whether the last statement never continues with the next one

	string CondVar(Line *l, int a = 0) // Evaluates a condition as a statement of its own.
	{
		string b = Decl("I", "b");
		Begin(l);
		O(b + " = 0;");
		string c = Cond(Arg(l, a));
		O(b + " = " + c + ";");
		End();
		return b;
	}
	void PutLabel(Line *l)
	{
		if (in->target.count(l))
		{
			O(S("g%d:;", lindex[l]));
			assigned.clear();
			AssignParams();
		}
	}
	void AssignParams()
	{
		if (fn && !in->frame)
			for (int i = 0; i < fn->mParamCount; ++i)
				if (sp->types[i] != 'D' || fn->mParam[i].default_type != PARAM_DEFAULT_UNSET && fn->mParam[i].default_type != PARAM_DEFAULT_EXPR)
					if (!in->target.size() || !in->written.count(fn->mParam[i].var))
						assigned.insert(VarIndex(fn->mParam[i].var));
	}
	Line *Block(Line *p) // Statements up to the end of the block
	{
		bool e = false;
		while ((p = NativePastFunc(p))->mActionType != ACT_BLOCK_END && p->mActionType != ACT_END_MODULE)
		{
			p = Stmt(p);
			e |= ended;
			if (p && in->target.count(p))
				e = false;
		}
		PutLabel(p);
		ended = e;
		return p;
	}
	void Merge(set<int> a, bool ea, set<int> b, bool eb)
	{
		if (ea)
			assigned = b;
		else if (eb)
			assigned = a;
		else
		{
			assigned.clear();
			std::set_intersection(a.begin(), a.end(), b.begin(), b.end(), std::inserter(assigned, assigned.end()));
		}
	}
	static Line *PastFunc(Line *l) // Nested functions behind a loop are only skipped by some of the references to it.
	{
		while (l->mActionType == ACT_BLOCK_BEGIN && l->mAttribute)
			l = l->mRelatedLine;
		return l;
	}
	int LoopFor(Line *l) // Index of the scope which break or continue refers to
	{
		for (int i = 0; i < (int)scopes.size(); ++i)
			if (scopes[i].loop)
			{
				Line *loop = *scopes[i].owner.begin();
				if (!l->mRelatedLine)
				{
					for (int j = (int)scopes.size(); j--;)
						if (scopes[j].loop)
							return j;
				}
				if (l->mActionType == ACT_CONTINUE ? loop == l->mRelatedLine : After(loop) == PastFunc(l->mRelatedLine) || PastFunc(loop->mRelatedLine) == PastFunc(l->mRelatedLine))
					return i;
			}
		No("loop");
		return 0;
	}
	void Push(int id, bool aBarrier, bool aLoop, Line *aOwner, string sv = "")
	{
		Scope s;
		s.id = id, s.barrier = aBarrier, s.loop = aLoop, s.sv = sv;
		s.owner.insert(aOwner);
		scopes.push_back(s);
	}

	Line *Loop(Line *l)
	{
		uses_loop = true;
		int id = next++;
		int kind = l->mActionType == ACT_FOR ? 0 : l->mActionType == ACT_LOOP_PARSE ? 1 : l->mActionType == ACT_LOOP_READ ? 3 : -1;
		Line *until = l->mRelatedLine, *els = until;
		if (until->mActionType == ACT_UNTIL)
			els = until->mNextLine;
		else
			until = nullptr;
		if (els->mActionType != ACT_ELSE)
			els = nullptr;
		Line *after = After(l);
		string sv = S("sv%d", id), ix = index_written || in->all_real ? "(*loopi)" : S("ix%d", id), limit, it, ran = els ? Decl("int", "ran") : "";
		decl += "\tI " + sv + (ix[0] == 'i' ? ", " + ix : "") + ";\n";
		if (els)
			O(ran + " = 0;");
		vector<string> loc; vector<Var *> lv;
		if (kind < 0)
		{
			if (l->mActionType == ACT_LOOP && l->mArgc)
			{
				limit = Decl("I", "lim");
				Begin(l);
				O(limit + " = 0;");
				E e = Rd(Arg(l, 0));
				if (e.t == 'I')
					O(limit + " = " + e.c + ";");
				else
				{
					string v = AsVal(e);
					Check(S("c->loopn(c, %s, &%s, &%s)", LineRef().c_str(), v.c_str(), limit.c_str()));
				}
				End();
			}
			O(sv + " = *loopi;");
		}
		else
		{
			it = Decl("Iter *", "it");
			int n = kind ? l->mArgc : l->mArgc - 1;
			if (kind == 1 && l->mArgc > 1 && !l->mArg[1].is_expression && l->mArg[1].type == ARG_TYPE_NORMAL && !_tcsicmp(l->mArg[1].text, _T("CSV")))
				kind = 2;
			else if (kind == 1 && l->mArgc > 1 && (l->mArg[1].is_expression || l->mArg[1].type == ARG_TYPE_INPUT_VAR))
				kind = 4; // Decided at run time.
			if (n > 8)
				No("more than 8 loop variables");
			Begin(l);
			vector<string> v;
			if (!kind)
			{
				string en = Decl("Val", "en", ""); // Stays unset if an error is ignored, which causes another one.
				decl += "\t" + en + ".own = 0;\n";
				cleanup.push_back(en);
				O("clr(c, " + en + "); " + en + " = mkU();");
				E e = Rd(Arg(l, l->mArgc - 1), true);
				Move(en, 'D', e);
				End();
				Begin(l);
				v.push_back(en);
			}
			else
			{
				auto constant = [&](int i) { return i >= l->mArgc || !l->mArg[i].is_expression && l->mArg[i].type == ARG_TYPE_NORMAL; };
				for (int i = 0; i < l->mArgc; ++i) // Each one is blank if an error is ignored.
				{
					string a = Decl("Val", "pa", "");
					decl += "\t" + a + ".own = 0;\n";
					cleanup.push_back(a);
					O("clr(c, " + a + "); " + a + " = " + Str(_T(""), 0) + ";");
					Move(a, 'D', Rd(Arg(l, i)), constant(i + 1) && constant(i + 2));
					End();
					Begin(l);
					v.push_back(a);
				}
			}
			cont = S("after%d", id);
			string args, vars, locs;
			for (auto &x : v)
				args += (args.empty() ? "&" : ", &") + x;
			if (!kind)
				for (int i = 0; i < n; ++i)
				{
					argi = i;
					Var *var = l->mArg[i].type == ARG_TYPE_OUTPUT_VAR ? VAR(l->mArg[i]) : nullptr;
					bool native = var && IsNative(var);
					E e = var ? MakeVar(var, -1) : E();
					vars += (i ? ", " : "") + (!var ? string("0") : native ? string("(void *)1") : "(void *)" + Pointer(e));
					locs += (i ? ", " : "") + (native ? "&" + Name(var) : string("0"));
					if (native)
						lv.push_back(var);
				}
			string sk = kind == 4 ? S("(c->binop(c, %d, %s, &T[%d], &%s, &%s), T[%d].i ? 2 : 1)", (int)SYM_EQUAL, LineRef().c_str(), slots, v[1].c_str(), Str(_T("CSV"), 3, -1, -2).c_str(), slots) : S("%d", kind);
			if (kind == 4)
				Tmp('D');
			O(S("{ Val *a[] = { %s }; void *w[] = { %s }; if (!c->iter(c, %s, %s, a, %d, w, &%s)) %s }", args.c_str(), vars.empty() ? "0" : vars.c_str(), LineRef().c_str(), sk.c_str(), n, it.c_str(), Fail().c_str()));
			End(false);
			for (auto &x : v)
				O("clr(c, " + x + ");");
			O(sv + " = *loopi;");
			for (auto var : lv)
			{
				Widen(var, 'D');
				string s = S("fs%d_%d", id, VarIndex(var)), v1 = Name(var);
				decl += "\tLoc " + s + "; " + s + ".own = 0;\n";
				cleanup.push_back(s);
				O(S("%s = %s; %s.own = 0; unset(%s); %s.cap = 0;", s.c_str(), v1.c_str(), v1.c_str(), v1.c_str(), v1.c_str()));
			}
			loc.push_back(locs.empty() ? "0" : locs);
		}
		Push(id, kind >= 0, true, l, sv);
		scopes.back().ix = ix;
		if (ix[0] == 'i')
			O("for (" + ix + " = 1;; ++" + ix + ") { *loopi = " + ix + ";");
		else
			O("for (*loopi = 1;; ++*loopi) {");
		++depth;
		assigned = Lasting();
		auto was = assigned;
		if (in->target.size())
			assigned.clear(), AssignParams(), was = assigned;
		for (auto var : lv)
			assigned.erase(VarIndex(var));
		if (!limit.empty())
			O("if (" + ix + " > " + limit + ") break;");
		if (l->mActionType == ACT_WHILE)
		{
			string b = CondVar(l);
			O("if (!" + b + ") break;");
		}
		else if (kind >= 0)
		{
			SetLine(l);
			string r = Decl("int", "r");
			O("*c->line = " + LineRef() + ";");
			O(S("{ Loc *w[] = { %s }; %s = c->next(c, %s, w); }", loc[0].c_str(), r.c_str(), it.c_str()));
			O(S("if (%s <= 0) { if (%s) { %s } break; }", r.c_str(), r.c_str(), UnwindFail().c_str()));
		}
		if (els)
			O(ran + " = 1;");
		Stmt(l->mNextLine);
		O(S("cont%d:;", id));
		assigned = was;
		for (auto var : lv)
			assigned.erase(VarIndex(var));
		if (until)
		{
			string b = CondVar(until);
			O("if (" + b + ") break;");
		}
		O("POLL { " + UnwindFail() + " }");
		--depth;
		O("}");
		O(S("brk%d:;", id));
		bool inside = els && kind == 3; // PerformLoopReadFile() executes Else itself.
		if (inside && !until)
		{
			int ide = next++; // There, Break and Continue have no other effect than to end Else.
			O("if (!" + ran + ") {");
			++depth;
			O("*loopi = 1;");
			Push(ide, false, true, l, sv);
			scopes.back().ix = ix[0] == 'i' ? "1LL" : ix;
			assigned = was;
			Stmt(els->mNextLine);
			scopes.pop_back();
			O(S("brk%d:; cont%d:;", ide, ide));
			--depth;
			O("}");
		}
		Scope s = scopes.back();
		scopes.pop_back();
		if (kind >= 0)
		{
			uses_act = true;
			O("act = 0;");
			O(S("x%d: c->iterend(c, %s);", id, it.c_str()));
			for (auto var : lv)
			{
				string s1 = S("fs%d_%d", id, VarIndex(var)), v1 = Name(var);
				O(S("clr(c, %s); %s = %s; %s.own = 0;", v1.c_str(), v1.c_str(), s1.c_str(), s1.c_str()));
			}
		}
		O("*loopi = " + sv + ";");
		if (kind >= 0)
			Dispatch(s);
		assigned = was;
		if (els && !inside)
		{
			O("if (!" + ran + ") {");
			++depth;
			Stmt(els->mNextLine);
			--depth;
			O("}");
			assigned = was;
		}
		if (kind >= 0)
			O(S("after%d:;", id));
		ended = false;
		return after;
	}

	Line *Try(Line *l)
	{
		int id = next++, idt = next++;
		string mode = Decl("int", "md"), nc = Decl("int", "nc");
		vector<Line *> catches;
		Line *p = l->mRelatedLine, *els = nullptr, *fin = nullptr;
		for (; p->mActionType == ACT_CATCH; p = p->mRelatedLine)
			catches.push_back(p);
		if (p->mActionType == ACT_ELSE)
			els = p, p = p->mRelatedLine;
		if (p->mActionType == ACT_FINALLY)
			fin = p, p = p->mRelatedLine;
		uses_act = true;
		Risk();
		SetLine(l);
		O(S("%s = c->tryin(c, %s); %s = 0;", mode.c_str(), LineRef().c_str(), nc.c_str()));
		Push(id, true, false, l); // Everything up to Finally
		for (auto c : catches)
			scopes.back().owner.insert(c);
		if (els)
			scopes.back().owner.insert(els);
		Push(idt, true, false, l); // The body
		auto was = Lasting();
		Stmt(l->mNextLine);
		auto merged = assigned;
		bool all_end = ended;
		Scope st = scopes.back();
		scopes.pop_back();
		O("act = 0;");
		O(S("x%d: %s = c->tryout(c, %s);", idt, nc.c_str(), mode.c_str()));
		for (auto &pd : st.pending) // They go on to the outer scope.
			scopes.back().pending.insert(pd);
		O("if (act < 2) {"); // Some built-in functions raise an error without returning failure, so act may be 0.
		++depth;
		vector<int> ids;
		for (auto c : catches)
		{
			ids.push_back(next++);
			SetLine(c);
			O(S("if (c->catchis(c, %s)) goto c%d;", LineRef().c_str(), ids.back()));
		}
		if (catches.empty() && !fin)
			O("if (c->swallow(c)) act = 0;");
		--depth;
		O("}");
		if (els)
		{
			O("if (!act) {");
			++depth;
			O(nc + " = 0;");
			auto body = assigned;
			Stmt(els->mNextLine);
			if (!ended && !all_end)
				merged = assigned;
			all_end |= ended;
			--depth;
			O("}");
		}
		O(S("goto x%d;", id));
		if (catches.empty() && !fin) // An error may have been ignored.
			merged = was, all_end = false;
		for (size_t i = 0; i < catches.size(); ++i)
		{
			Line *c = catches[i];
			string t = Decl("Try", "tr");
			int idc = next++;
			assigned = was;
			O(S("c%d: act = 0;", ids[i]));
			auto args = (CatchStatementArgs *)c->mAttribute;
			Begin(c);
			string v = Tmp('D');
			O(S("c->catchin(c, &%s, &%s);", t.c_str(), v.c_str()));
			Push(idc, true, false, c);
			if (args && args->output_var)
			{
				argi = -2;
				E d = MakeVar(args->output_var, 0);
				Assign(d, E('D', v));
			}
			End();
			Stmt(c->mNextLine);
			Scope sc = scopes.back();
			scopes.pop_back();
			for (auto &pd : sc.pending)
				scopes.back().pending.insert(pd);
			O("act = 0;");
			O(S("x%d: %s = c->catchout(c, &%s, act == 1); goto x%d;", idc, nc.c_str(), t.c_str(), id));
			auto a = merged;
			Merge(a, all_end, assigned, ended);
			merged = assigned;
			all_end &= ended;
		}
		Scope s = scopes.back();
		scopes.pop_back();
		O(S("x%d:;", id));
		assigned = was;
		if (fin)
		{
			int idf = next++;
			string th = Decl("void *", "th"), sa = Decl("int", "sa"), sr = Decl("int", "sr");
			O(S("%s = c->finin(c); %s = act; %s = c->res; act = 0;", th.c_str(), sa.c_str(), sr.c_str()));
			Push(idf, true, false, fin);
			Stmt(fin->mNextLine);
			if (!ended && !all_end)
				for (int i : assigned)
					merged.insert(i);
			scopes.pop_back();
			// If Finally fails, a value which was going to be returned (act = 2) isn't.
			string drop = sp->types == "*" || sp->ret == 'D' ? "if (" + sa + " == 2) { clr(c, ret); ret = " + Str(_T(""), 0) + "; } " : "";
			O(S("x%d: if (!c->finout(c, %s, act != 0)) { %s%s }", idf, th.c_str(), drop.c_str(), UnwindFail().c_str()));
			O(S("act = %s; c->res = %s;", sa.c_str(), sr.c_str()));
		}
		O("if (" + nc + ") c->uncaught(c);");
		Dispatch(s);
		assigned = all_end ? was : merged;
		assigned = Lasting(); // The body or Finally may have unset one.
		ended = all_end;
		return p;
	}

	Line *Switch(Line *l)
	{
		int id = next++;
		string v = Decl("Val", "sw", ""), kind = Decl("int", "k"), cs = Decl("int", "cs"), found = Decl("int", "sel"), end = S("swend%d", id);
		decl += "\t" + v + ".own = 0;\n";
		cleanup.push_back(v);
		E value;
		if (l->mArgc)
		{
			string sense = "0";
			for (int a = 0; a < l->mArgc; ++a)
			{
				string d = v;
				if (a)
				{
					d = Decl("Val", "sn", "");
					decl += "\t" + d + ".own = 0;\n";
					cleanup.push_back(d);
					sense = "&" + d;
				}
				Begin(l);
				O("clr(c, " + d + "); " + d + " = mkU();"); // Remains if an error is ignored.
				value = Rd(Arg(l, a));
				Move(d, 'D', value);
				if (value.t == 'D' && !value.constant)
					O("if (!" + d + ".own) c->dup(&" + d + ");");
				End();
			}
			Begin(l);
			O(S("%s = c->swkind(c, %s, &%s, %s, &%s); if (%s < 0) %s", kind.c_str(), LineRef().c_str(), v.c_str(), sense.c_str(), cs.c_str(), kind.c_str(), Fail().c_str()));
			End();
		}
		O(found + " = -1;");
		int at = lindex[l]; // The interpreter doesn't step to a Case, but calling a function from there has the same effect.
		vector<Line *> cases;
		vector<set<int>> set_at; // Variables set by the values which are compared up to a case
		Line *c = l->mNextLine->mNextLine;
		int def = -1;
		for (; c && c->mActionType == ACT_CASE; c = c->mRelatedLine)
		{
			int i = (int)cases.size();
			cases.push_back(c);
			set_at.push_back(assigned);
			if (!c->mArgc)
			{
				def = i;
				continue;
			}
			for (int a = 0; a < c->mArgc; ++a)
			{
				Begin(c);
				err_line = at;
				if (l->mArgc)
				{
					string r = Decl("int", "r"), x = Decl("Val", "cv", ""); // Released with the temporaries of the comparison
					O(x + " = mkU();");
					E e = Rd(Arg(c, a));
					bool own = e.t == 'D' && !e.constant && e.c[0] == 'T';
					Move(x, 'D', e);
					End();
					at = err_line;
					Begin(c);
					err_line = at;
					cont = end;
					if (own)
					{
						string t = Tmp('D');
						O(t + " = " + x + ";");
						x = t;
					}
					O(S("%s = c->swcase(c, %s, &%s, %s, %s, &%s); if (%s < 0) %s", r.c_str(), LineRef().c_str(), v.c_str(), kind.c_str(), cs.c_str(), x.c_str(), r.c_str(), Fail().c_str()));
					O(S("if (%s) %s = %d;", r.c_str(), found.c_str(), i));
				}
				else
				{
					string x = Cond(Arg(c, a));
					at = err_line;
					O(S("if (%s) %s = %d;", x.c_str(), found.c_str(), i));
				}
				End(!l->mArgc);
				O(S("if (%s >= 0) goto sel%d;", found.c_str(), id));
				set_at[i] = a ? Both(set_at[i], assigned) : assigned;
			}
		}
		if (def >= 0)
			O(S("%s = %d;", found.c_str(), def)), set_at[def] = assigned;
		O(S("sel%d: clr(c, %s);", id, v.c_str()));
		O(S("switch (%s) {", found.c_str()));
		auto was = assigned;
		auto merged = was;
		bool all_end = def >= 0;
		bool first = true;
		if (def < 0)
			first = false;
		for (size_t i = 0; i < cases.size(); ++i)
		{
			O(S("case %d:", (int)i));
			++depth;
			assigned = set_at[i];
			bool e = false;
			Line *p = cases[i]->mNextLine;
			while ((p = NativePastFunc(p))->mActionType != ACT_CASE && p->mActionType != ACT_BLOCK_END)
			{
				p = Stmt(p);
				e |= ended;
				if (in->target.count(p))
					e = false;
			}
			PutLabel(p);
			O(S("goto %s;", end.c_str()));
			--depth;
			if (!e)
			{
				if (first)
					merged = assigned;
				else
				{
					auto a = merged;
					Merge(a, false, assigned, false);
					merged = assigned;
				}
				first = false;
			}
			all_end &= e;
		}
		O("}");
		O(end + ": clr(c, " + v + ");");
		assigned = merged;
		ended = all_end;
		return l->mRelatedLine;
	}

	bool trace = GetEnvironmentVariableA("AHK_NATIVE_TRACE", nullptr, 0) != 0; // To find out where the generator fails

	Line *Stmt(Line *l)
	{
		if (trace)
		{
			string m = S("%s line %d action %d\n", key.c_str(), (int)l->mLineNumber, (int)l->mActionType);
			DWORD w;
			WriteFile(GetStdHandle(STD_ERROR_HANDLE), m.data(), (DWORD)m.size(), &w, NULL);
		}
		PutLabel(l);
		ended = false;
		if (in->interpret.count(l))
		{
			SetLine(l);
			sp->ret = SetRet('D');
			string v = Decl("Val", "n"), r = Decl("int", "r");
			O(S("%s.own = 0; %s = c->exec(c, %s, &%s);", v.c_str(), r.c_str(), LineRef().c_str(), v.c_str()));
			O(S("if (!%s) { %s }", r.c_str(), UnwindFail().c_str()));
			O(S("if (%s == 2) { ret = %s; rc = %s.sym == sMISSING ? (%s.i ? rUNSET : rBLANK) : rOK; %s }", r.c_str(), v.c_str(), v.c_str(), v.c_str(), Return().c_str()));
			Unset(true, true);
			return After(l);
		}
		switch (l->mActionType)
		{
		case ACT_BLOCK_BEGIN:
			return Block(l->mNextLine)->mNextLine;
		case ACT_EXPRESSION:
			Begin(l);
			Touch(Arg(l, 0));
			End();
			return l->mNextLine;
		case ACT_ASSIGNEXPR:
		{
			Begin(l);
			E d = MakeVar(VAR(l->mArg[0]), -1), s = Arg(l, 1);
			Assign(d, s);
			End();
			return l->mNextLine;
		}
		case ACT_STATIC:
		{
			SetLine(l);
			string v = Decl("Val", "n");
			O(S("if (*(unsigned char *)L(%d)) { *c->line = %s; if (!c->exec(c, %s, &%s)) { %s } }", Ref(line, 0, -2), LineRef().c_str(), LineRef().c_str(), v.c_str(), UnwindFail().c_str()));
			return l->mNextLine;
		}
		case ACT_IF:
		{
			string b = CondVar(l);
			O("if (" + b + ") {");
			auto was = assigned;
			++depth;
			Stmt(l->mNextLine);
			--depth;
			bool e1 = ended, e2 = false;
			auto a1 = assigned;
			assigned = was;
			Line *r = l->mRelatedLine;
			if (r->mActionType == ACT_ELSE)
			{
				O("} else {");
				++depth;
				Stmt(r->mNextLine);
				--depth;
				e2 = ended;
				r = r->mRelatedLine;
			}
			O("}");
			auto a2 = assigned;
			Merge(a1, e1, a2, e2);
			ended = e1 && e2;
			return r;
		}
		case ACT_LOOP: case ACT_WHILE: case ACT_FOR: case ACT_LOOP_PARSE: case ACT_LOOP_READ:
			return Loop(l);
		case ACT_BREAK: case ACT_CONTINUE:
		{
			int i = LoopFor(l);
			O(Jump(S(l->mActionType == ACT_BREAK ? "brk%d" : "cont%d", scopes[i].id), i + 1, true));
			ended = true;
			return l->mNextLine;
		}
		case ACT_GOTO:
		{
			Line *t = ((Label *)l->mRelatedLine)->mJumpToLine;
			set<Line *> up;
			for (Line *p = t->mParentLine; p; p = p->mParentLine)
				up.insert(p);
			int d = 0;
			for (; d < (int)scopes.size(); ++d)
			{
				bool inside = false;
				for (auto o : scopes[d].owner)
					inside |= up.count(o) != 0;
				if (!inside)
					break;
			}
			O("*c->line = " + (SetLine(l), LineRef()) + ";");
			O("POLL { " + UnwindFail() + " }");
			O(Jump(S("g%d", lindex[t]), d, true));
			ended = true;
			return l->mNextLine;
		}
		case ACT_TRY:
			return Try(l);
		case ACT_SWITCH:
			return Switch(l);
#ifdef NATIVE_V20 // It is a function in v2.1.
		case ACT_THROW:
		{
			Begin(l);
			string v = l->mArgc ? "&" + AsVal(Arg(l, 0)) : "0";
			O(S("c->thro(c, %s, %s);", LineRef().c_str(), v.c_str()));
			O(Fail());
			End();
			ended = true;
			return l->mNextLine;
		}
#endif
		case ACT_RETURN:
		{
			if (!fn)
			{
				if (l->mArgc)
				{
					Begin(l);
					Rd(Arg(l, 0), true);
					End();
				}
				O((sp->chunk >= 0 ? "rc = rBLANK; " : "") + Return()); // See NativeStatement.
			}
			else if (!l->mArgc)
			{
				O("rc = rBLANK; " + Return());
				Unset(false, true);
			}
			else
			{
				Begin(l);
				size_t start = out.size();
				O("rc = " RC_UNSET ";");
				E e = Arg(l, 0);
				if (e.t == 'U')
					Unset(true, false);
				else
				{
					bool own = e.t == 'V' && e.var && IsNative(e.var) && Barrier(0) < 0;
					Var *var = own ? e.var : nullptr;
					e = Rd(e, true);
					char j = SetRet(e.t);
					if (own && e.t == 'D' && !(ParamIndex(var) >= 0 && !in->written.count(var)))
						O(S("ret = %s; %s.own = 0; %s.sym = sMISSING;", e.c.c_str(), e.c.c_str(), e.c.c_str()));
					else
						Move("ret", j, e);
					O("rc = rOK;");
					if (e.maybe)
					{
						O("if (ret.sym == sMISSING) rc = ret.i ? rUNSET : rBLANK;");
						Unset(true, true);
					}
				}
				End();
				if (err_used) // An error which OnError ignored
					Unset(true, false);
				O(Return());
			}
			ended = true;
			return l->mNextLine;
		}
		default:
			No(S("statement %S", g_act[l->mActionType].Name ? g_act[l->mActionType].Name : L"?"));
		}
		return nullptr;
	}
	char SetRet(char t)
	{
		char j = Join(sp->ret, t);
		if (j != sp->ret)
		{
			sp->ret = j;
			again = true;
			Dirty(*sp);
		}
		return j;
	}
	void Unset(bool aUnset, bool aBlank)
	{
#ifdef NATIVE_V20
		aBlank |= aUnset, aUnset = false;
#endif
		if (aUnset && !sp->unset || aBlank && !sp->blank)
		{
			sp->unset |= aUnset, sp->blank |= aBlank;
			Dirty(*sp);
		}
	}

	static string CType(char t) { return t == 'I' ? "I " : t == 'F' ? "F " : "Val &"; }
	string Signature(Spec &s, const string &k)
	{
		char r = s.types == "*" ? 'D' : s.ret ? s.ret : 'I';
		string t = "static int " + k + "(C *c, " + (r == 'I' || r == 'F' ? string(1, r) + " &ret" : "Val &ret");
		if (s.types != "*")
			for (size_t i = 0; i < s.types.size(); ++i)
				t += ", " + CType(s.types[i]) + S("a%d", (int)i);
		return t + ")";
	}

	void Write(Spec &s, const string &k)
	{
		sp = &s, key = k, fn = s.f;
		in = &InfoOf(s);
		compat = fn ? fn->mBackCompatMode : s.mod->mBackCompatMode;
		doubt.clear(), loses.clear();
		for (int pass = 0;; ++pass)
		{
			if (pass > 200)
				No("types don't settle");
			again = false;
			WriteOnce(s, k);
			if (!again)
				break;
		}
	}
	void WriteOnce(Spec &s, const string &k)
	{
		out.clear(), decl.clear(), tail.clear();
		depth = 1, next = 0, slots = max_slots = 0, uses_loop = uses_act = false;
		cleanup.clear(), scopes.clear(), assigned.clear(), codes.clear();
		bool body = s.types == "*";
		if (body)
			SetRet('D');
		if (fn && !in->frame)
			for (int i = 0; i < fn->mParamCount; ++i)
				if (IsNative(fn->mParam[i].var))
				{
					char &t = s.var[VarIndex(fn->mParam[i].var)];
					t = Join(t, s.types[i]);
				}
		AssignParams();
		if (fn && !in->frame)
			for (int i = 0; i < fn->mParamCount; ++i)
				if (fn->mParam[i].default_type == PARAM_DEFAULT_EXPR && s.types[i] == 'D')
				{
					Var *v = fn->mParam[i].var;
					O("if (" + (IsNative(v) ? Name(v) + ".sym == sMISSING" : "!visset(c, &s" + Name(v) + ")") + ") {");
					++depth;
					auto was = assigned;
					Stmt(fn->mParam[i].default_expr);
					assigned = was;
					--depth;
					O("}");
				}
		Line *p = fn ? fn->mJumpToLine : s.mod->mFirstLine;
		if (s.chunk >= 0)
		{
			if (NativePastFunc(Stmt(chunks[s.chunk].l)) != chunks[s.chunk].end && !ended)
				No("end of the statement");
		}
		else if (fn && fn->IsFatArrow() && p->mActionType == ACT_RETURN)
			Stmt(p);
		else
			Block(p);
		if (!ended)
		{
			if (fn && s.impure && !fn->IsFatArrow()) // As the interpreter does on reaching the end of the block.
			{
				Line *e = fn->BodyBegin();
				while (!(e->mActionType == ACT_BLOCK_END && e->mAttribute == fn))
					e = e->mNextLine;
				O(S("*c->line = L(%d);", Ref(lindex[e], -1, 0)));
			}
			if (!fn)
				;
			else if (fn->mBackCompatMode)
			{
				SetRet('D');
				O("ret = " + Str(_T(""), 0) + ";");
			}
			else
			{
				O(fn->mHasExplicitReturn ? "rc = " RC_UNSET ";" : "rc = rBLANK;");
				Unset(fn->mHasExplicitReturn, !fn->mHasExplicitReturn);
			}
			O("goto done;");
		}

		string head = Signature(s, k) + "\n{\n\tint rc = rOK;\n", frees;
		if (uses_act)
			head += "\tint act = 0;\n";
		if (max_slots)
		{
			head += S("\tVal T[%d];\n", max_slots);
			head += max_slots < 9 ? string("\t") : S("\tinit(T, %d);\n", max_slots);
			if (max_slots < 9)
			{
				for (int i = 0; i < max_slots; ++i)
					head += S("T[%d].own = ", i);
				head += "0;\n";
			}
		}
		if (uses_loop)
		{
			head += "\tI *loopi = (I *)((char *)*c->pg + c->oIter);\n";
		}
		for (auto &c : cleanup)
			frees += "\tclr(c, " + c + ");\n";
		if (fn)
			for (int i = 0; i < fn->mVars.mCount; ++i)
			{
				Var *v = fn->mVars.mItem[i];
				if (IsReal(v, i))
					continue;
				string n = Name(v);
				int pi = ParamIndex(v);
				char pt = pi < 0 ? 0 : s.types[pi];
				string a = S("a%d", pi), value = pt == 'I' ? "mkI(" + a + ")" : pt == 'F' ? "mkF(" + a + ")" : a;
				if (!IsNative(v)) // Its address is taken.
				{
					head += S("\tVarL s%s; c->vinit(&s%s, %s);\n", n.c_str(), n.c_str(), VarTable(v).c_str());
					if (pi >= 0 && fn->mParam[pi].is_byref)
						head += S("\tc->vbind(&s%s, &a%d);\n", n.c_str(), pi);
					else if (pi >= 0)
						head += S("\t{ Val x = %s; %sc->vset(c, &s%s, %s, &x); clr(c, x); }\n", value.c_str(), pt == 'D' ? (a + ".own = 0; ").c_str() : "", n.c_str(), LineRef().c_str());
					frees += S("\tc->vfree(&s%s);\n", n.c_str());
					continue;
				}
				auto ti = s.var.find(i);
				if (ti == s.var.end() || !ti->second)
					continue;
				char t = ti->second;
				if (t != 'D' && doubt.count(i))
					head += S("\tint u%d = %d;\n", i, pi < 0);
				if (t == 'I' || t == 'F')
					head += "\t" + CType(t) + n + " = " + (pi >= 0 ? a : "0") + ";\n";
				else if (t == 'N')
					head += "\tVal " + n + " = " + (pi >= 0 ? value : "mkI(0)") + ";\n";
				else if (pi >= 0 && pt == 'D' && !in->written.count(v))
				{
					head += "\tVal &" + n + " = " + a + ";\n";
					frees += "\tclr(c, " + n + ");\n";
				}
				else
				{
					head += S("\tLoc %s; %s.own = 0; %s.cap = 0; unset(%s);\n", n.c_str(), n.c_str(), n.c_str(), n.c_str());
					if (pi >= 0)
						head += pt == 'D' ? S("\tif (a%d.sym != sMISSING) asg(c, %s, a%d);\n", pi, n.c_str(), pi)
							: S("\t{ Val x = %s; asg(c, %s, x); }\n", value.c_str(), n.c_str());
					if (body) // Let UserFunc::Call() delete objects, in the order of all variables.
						frees += "\tif (" + n + ".sym == sOBJ) c->vset(c, " + VarTable(v) + ", *c->line, &" + n + ");\n";
					frees += "\tclr(c, " + n + ");\n";
				}
			}
		string pf;
		if (s.impure && fn && !body)
		{
			int f = Ref(-1 - s.index, -1, 0), l = Ref(lindex[fn->mJumpToLine], -1, 0);
			head += S("\tUdf udf; void **pf, *prev = enter(c, udf, L(%d), L(%d), pf, %s);\n", f, l, fn->mClass && fn->mParamCount && s.types[0] == 'D' ? "a0.sym == sOBJ ? a0.o : 0" : "0");
			pf = "\tleave(c, pf, prev);\n";
		}
		if (!body)
			decl += "\tPOLLIN goto fail;\n";
		bool dret = s.types == "*" || s.ret == 'D'; // For a number, ret might not be initialized.
		CompactClears(tail);
		if (!uses_loop && out.find("c->call(") + 1 | out.find("o_call(") + 1 | out.find("o_p") + 1)
			head = "SMALL " + head;
		s.code = head + decl + out + tail + "fail:\n\trc = rFAIL;" + (dret ? " clr(c, ret); ret.own = 0;" : "") + "\ndone:\n" + frees + pf + "\treturn rc;\n}\n\n";
	}

	// ------------------------------------------------------------ the whole script

	void Settle()
	{
		do
		{
			changed = false;
			vector<string> keys;
			for (auto &s : specs)
				if (s.second.dirty)
					keys.push_back(s.first);
			for (auto &k : keys)
			{
				auto i = specs.find(k);
				if (i == specs.end())
					continue;
				Spec &s = i->second;
				if (!InfoOf(s).bad.empty())
					continue;
				s.dirty = false;
				try
				{
					Write(s, k);
				}
				catch (Unsupported &u)
				{
					InfoOf(s).bad = u.why;
					for (auto &j : specs)
						if (j.second.f == s.f && s.f)
							Dirty(j.second);
				}
				changed = true;
			}
		} while (changed);
	}

	// ---- finding scripts for other threads

	// What a string can be: constant text, with NATIVE_GAP for each value which isn't known.  More than one because of ?: and ||.
	typedef vector<wstring> Texts;
	static bool IsGapOnly(const wstring &s) { return s == NATIVE_GAP; }
	static Texts Joined(const Texts &a, const Texts &b)
	{
		const size_t n = _tcslen(NATIVE_GAP);
		Texts r;
		for (auto &x : a)
			for (auto &y : b)
				if (r.size() < 16)
					r.push_back(x.size() >= n && y.size() >= n && !x.compare(x.size() - n, n, NATIVE_GAP) && !y.compare(0, n, NATIVE_GAP) ? x + y.substr(n) : x + y); // Not a too large number
		return r;
	}
	template<class F> void TextsOf(ExprTokenType *pf, int lo, int hi, vector<Texts> &st, F &add) // Like Run(); add gets each string whose use isn't followed any further.
	{
		const Texts gap { NATIVE_GAP };
		auto pop = [&] { Texts r = gap; if (st.size()) r = st.back(), st.pop_back(); return r; };
		auto sub = [&](int l, int h) { vector<Texts> s; TextsOf(pf, l, h, s, add); Texts r = gap; if (s.size()) r = s.back(), s.pop_back(); for (auto &x : s) add(x); return r; };
		auto both = [](Texts a, const Texts &b) { for (auto &x : b) if (a.size() < 16) a.push_back(x); return a; };
		for (int k = lo; k < hi; ++k)
		{
			auto &t = pf[k];
			switch (t.symbol)
			{
			case SYM_STRING: st.push_back({ wstring(t.marker, t.marker_length == -1 ? _tcslen(t.marker) : t.marker_length) }); break;
			case SYM_INTEGER: st.push_back({ std::to_wstring(t.value_int64) }); break;
			case SYM_VAR:
				st.push_back(!VARREF_IS_READ(t.var_usage) ? gap : !_tcsicmp(t.var->mName, _T("A_ScriptDir")) ? Texts { L"%A_ScriptDir%" }  // #Include accepts this.
					: !_tcsicmp(t.var->mName, _T("A_Space")) ? Texts { L" " } : !_tcsicmp(t.var->mName, _T("A_Tab")) ? Texts { L"\t" } : gap);
				break;
			case SYM_FLOAT: case SYM_OBJECT: case SYM_MISSING: case SYM_SUPER: st.push_back(gap); break;
			case SYM_CONCAT: { Texts b = pop(), a = pop(); st.push_back(Joined(a, b)); break; }
			case SYM_FUNC:
			{
				for (int i = t.callsite->param_count + (t.callsite->func ? 0 : 1) + (t.callsite->flags & EIF_STACK_MEMBER ? 1 : 0); i--;)
					if (st.size())
						add(pop());
				st.push_back(gap);
				break;
			}
			case SYM_IFF_THEN:
			{
				int c = (int)(t.circuit_token - pf);
				if (c >= hi || pf[c].symbol != SYM_IFF_ELSE)
					break;
				int e = min((int)(pf[c].circuit_token - pf), hi - 1);
				add(pop());
				Texts a = sub(k + 1, c), b = sub(c + 1, e + 1);
				st.push_back(both(a, b)), k = e;
				break;
			}
			case SYM_AND: case SYM_OR: case SYM_OR_MAYBE:
			{
				int c = min((int)(t.circuit_token - pf), hi - 1);
				Texts a = pop(), b = sub(k + 1, c + 1);
				st.push_back(t.symbol == SYM_AND ? b : both(a, b)), k = c;
				break;
			}
			case SYM_ASSIGN: { Texts v = pop(); pop(); st.push_back(v); break; }
			case SYM_COMMA: add(pop()); break;
			case SYM_MAYBE: case SYM_IFF_ELSE: break;
			case SYM_DYNAMIC: case SYM_REF: case SYM_LOWNOT: case SYM_HIGHNOT: case SYM_NEGATIVE: case SYM_POSITIVE: case SYM_BITNOT:
			case SYM_PRE_INCREMENT: case SYM_PRE_DECREMENT: case SYM_POST_INCREMENT: case SYM_POST_DECREMENT:
				add(pop()), st.push_back(gap);
				break;
			default: add(pop()), add(pop()), st.push_back(gap); // Operators with two operands
			}
		}
	}

	static size_t Marker(const wstring &s, size_t aFrom) // The next line ";@Ahk2Exe-NativeThread"
	{
		static const wchar_t *sMark = L";@Ahk2Exe-NativeThread";
		const size_t n = wcslen(sMark);
		for (size_t i = aFrom; i < s.size(); )
		{
			size_t p = i;
			while (p < s.size() && (s[p] == ' ' || s[p] == '\t'))
				++p;
			if (!_wcsnicmp(s.c_str() + p, sMark, n) && (p + n == s.size() || wcschr(L" \t\r\n", s[p + n])))
				return i;
			if ((i = s.find('\n', i)) == wstring::npos)
				break;
			++i;
		}
		return wstring::npos;
	}
	static wstring WithoutInserted(const wstring &s) // Lines which consist only of a value are other parts of the script.
	{
		wstring r;
		for (size_t i = 0; i <= s.size(); )
		{
			size_t e = min(s.find('\n', i), s.size());
			wstring l = s.substr(i, e - i), x = l;
			while (x.size() && iswspace(x.back()))
				x.pop_back();
			while (x.size() && iswspace(x[0]))
				x.erase(0, 1);
			if (!IsGapOnly(x) && !(x.size() && x[0] == '#' && x.find(NATIVE_GAP) != wstring::npos)) // Nor can a file be included whose name isn't known.
				r += l;
			if (e < s.size())
				r += '\n';
			i = e + 1;
		}
		return r;
	}
	static void AddScript(const wstring &aText, bool aAdded, bool aMarked, const wstring &aFull = wstring())
	{
		wstring text = WithoutInserted(aText);
		sThreads.push_back({ text, aAdded, aMarked, aFull, wcsstr(text.c_str(), NATIVE_GAP) != nullptr });
	}

	// Scripts which are passed to NewThread, ThreadObj, addScript or ahkExec, directly or by a variable, and those with the line
	// ";@Ahk2Exe-NativeThread", are added to sThreads, so that NativeEmit() can translate them as well.  Finding too many of them does no
	// harm: at run time, a function or statement uses compiled code only if its hash matches.
	void Threads(NativeLines &aLines)
	{
		set<Var *> vars, seen_vars;
		set<wstring> found;
		wstring prefix;
		bool shared = false;
		auto handle = [&](const wstring &text, bool call, bool added) {
			if (IsGapOnly(text) || !found.insert((call ? L"1" : L"0") + text).second)
				return;
			size_t at = Marker(text, 0);
			bool constant = text.find(NATIVE_GAP) == wstring::npos;
			if (at == wstring::npos)
			{
				if (!call || text.find_first_of(L"\n(=#") == wstring::npos || text == prefix)
					return;
				AddScript(text, added, false);
				if (shared && prefix.size())
					AddScript(prefix + text, added, false);
				return;
			}
			if (at && call && text.find_first_not_of(L" \t\r\n") < at)
				AddScript(text.substr(0, at), added, false);
			for (size_t next; at != wstring::npos; at = next)
			{
				size_t code = text.find('\n', at);
				next = code == wstring::npos ? code : Marker(text, code + 1);
				AddScript(text.substr(at, next == wstring::npos ? next : next - at), true, true, constant ? text : wstring());
			}
		};
		auto starts = [&](LPCTSTR text) {
			bool obj = tcscasestr(text, _T("ThreadObj("));
			shared |= obj;
			return obj || tcscasestr(text, _T("NewThread(")) || tcscasestr(text, _T("addScript(")) || tcscasestr(text, _T("ahkExec("));
		};
		auto collect = [&](ExprTokenType *t, bool call, bool added) {
			auto add = [&](const Texts &texts) { for (auto &x : texts) handle(x, call, added); };
			int n = 0;
			while (t[n].symbol != SYM_INVALID)
				++n;
			vector<Texts> st;
			TextsOf(t, 0, n, st, add);
			for (auto &x : st)
				add(x);
		};
		auto each = [&](auto fn) {
			for (int i = 0; i < aLines.count; ++i)
				for (int a = 0; a < aLines.line[i]->mArgc; ++a)
				{
					auto &arg = aLines.line[i]->mArg[a];
					if (arg.is_expression && arg.postfix)
						fn(arg);
				}
		};
		each([&](ArgStruct &arg) {
			for (auto t = arg.postfix; t->symbol != SYM_INVALID; ++t)
				if (t->symbol == SYM_STRING && !_tcsncmp(t->marker, _T("A_ParentThread:="), 16)) // ThreadObj.ahk puts this before the script.
					prefix = t->marker;
			if (!starts(arg.text))
				return;
			for (auto t = arg.postfix; t->symbol != SYM_INVALID; ++t)
				if (t->symbol == SYM_VAR && t->var->ResolveAlias()->mType == VAR_NORMAL)
					vars.insert(t->var->ResolveAlias());
		});
		each([&](ArgStruct &arg) {
			if (starts(arg.text))
				collect(arg.postfix, true, !tcscasestr(arg.text, _T("ThreadObj(")) && !tcscasestr(arg.text, _T("NewThread(")));
		});
		while (seen_vars.size() < vars.size()) // What these variables get, also from other variables
		{
			auto now = vars;
			auto is_new = [&](Var *v) { v = v->ResolveAlias(); return now.count(v) && !seen_vars.count(v); };
			auto source = [&](ExprTokenType *t) { // x := y
				if (t->symbol == SYM_VAR && t->var->ResolveAlias()->mType == VAR_NORMAL)
					vars.insert(t->var->ResolveAlias());
			};
			each([&](ArgStruct &arg) {
				for (auto t = arg.postfix; t->symbol != SYM_INVALID; ++t)
					if (t->symbol == SYM_VAR && VARREF_IS_WRITE(t->var_usage) && is_new(t->var))
					{
						collect(arg.postfix, true, false);
						if (t[1].symbol == SYM_VAR && (t[2].symbol == SYM_ASSIGN || t[2].symbol == SYM_ASSIGN_CONCAT))
							source(t + 1);
						break;
					}
			});
			for (int i = 0; i < aLines.count; ++i) // var := "text", which isn't an expression, or var := expression
			{
				auto &line = *aLines.line[i];
				if (line.mActionType != ACT_ASSIGNEXPR || line.mArgc < 2 || line.mArg[0].type != ARG_TYPE_OUTPUT_VAR || !line.mArg[0].deref
					|| !is_new((Var *)line.mArg[0].deref))
					continue;
				if (line.mArg[1].is_expression)
				{
					collect(line.mArg[1].postfix, true, false);
					if (line.mArg[1].postfix[1].symbol == SYM_INVALID)
						source(line.mArg[1].postfix);
				}
				else if (line.mArg[1].type == ARG_TYPE_NORMAL)
					handle(line.mArg[1].text, true, false);
				else if (line.mArg[1].type == ARG_TYPE_INPUT_VAR && line.mArg[1].deref && VAR(line.mArg[1])->ResolveAlias()->mType == VAR_NORMAL)
					vars.insert(VAR(line.mArg[1])->ResolveAlias());
			}
			seen_vars = now;
		}
		// Marked texts, wherever they are
		each([&](ArgStruct &arg) {
			for (auto t = arg.postfix; t->symbol != SYM_INVALID; ++t)
				if (t->symbol == SYM_STRING && tcscasestr(t->marker, _T(";@Ahk2Exe-NativeThread")))
				{
					collect(arg.postfix, false, true);
					break;
				}
		});
		for (int i = 0; i < aLines.count; ++i)
			for (int a = 0; a < aLines.line[i]->mArgc; ++a)
			{
				auto &arg = aLines.line[i]->mArg[a];
				if (!arg.is_expression && arg.type == ARG_TYPE_NORMAL && arg.text && tcscasestr(arg.text, _T(";@Ahk2Exe-NativeThread")))
					handle(arg.text, false, true);
			}
	}

	// Which functions the code of each function refers to: by L(n), c->K[n] or a call of f<n>_...
	set<std::pair<int, int>> Dependencies()
	{
		set<std::pair<int, int>> r;
		auto owner = [&](const NRef &x) { return x.line >= 0 ? Owner(x.line) : -1 - x.line; };
		for (auto &x : specs)
		{
			Spec &s = x.second;
			if (!s.f && s.chunk < 0 || !InfoOf(s).bad.empty())
				continue;
			auto &t = s.code;
			for (size_t i = 0; i + 2 < t.size(); ++i)
			{
				if (i && (isalnum((unsigned char)t[i - 1]) || t[i - 1] == '_'))
					continue;
				int d = s.index;
				if (t[i] == 'L' && t[i + 1] == '(' && isdigit((unsigned char)t[i + 2]))
					d = owner(refs[atoi(&t[i + 2])]);
				else if (t[i] == 'K' && t[i + 1] == '[' && isdigit((unsigned char)t[i + 2]))
				{
					auto &k = strs[atoi(&t[i + 2])];
					if (k.line < 0 && k.arg < 0)
						continue; // "" and "CSV"
					d = owner(k);
				}
				else if (t[i] == 'f' && isdigit((unsigned char)t[i + 1]))
				{
					size_t e = i + 1;
					while (isdigit((unsigned char)t[e]))
						++e;
					if (t[e] == '_')
						d = atoi(&t[i + 1]);
				}
				if (d != s.index)
					r.insert({ s.index, d });
			}
		}
		return r;
	}

	void AddChunks(NativeLines &aLines) // The statements outside of functions of a script for another thread, addScript or ahkExec
	{
		Line *start = NativePastFunc(g_script->mFirstModule->mFirstLine);
		if (!start)
			return;
		int at = lindex[start];
		auto next = [](Line *l) { return NativePastFunc(l->mNextLine); };
		for (Line *l = start, *end; l; l = NativePastFunc(end))
		{
			end = NativeStatementEnd(l);
			int first = at;
			for (Line *p = l; p && p != end; p = next(p))
				++at;
			if (!NativeHasLoop(l, end))
				continue;
			NativeHash h;
			NativeLines::HashLines(aLines.line + first, at - first, g_script->mFirstModule->mBackCompatMode, h);
			auto hash = h.Full() ^ 1;
			h.Free();
			if (!sKnown.insert(hash).second && is_thread)
				continue;
			chunks.push_back({ l, end, first, at - first });
		}
		for (size_t i = 0; i < chunks.size(); ++i)
		{
			auto &x = chunks[i];
			Line *last = aLines.line[x.first + x.count - 1];
			Scan(x.info, nullptr, x.l, last);
			for (auto t : x.info.target)
				if (lindex[t] < x.first || lindex[t] >= x.first + x.count)
					x.info.bad = "goto out of the statement";
			Spec &s = specs[S("s%d", (int)i)];
			s.mod = g_script->mFirstModule, s.chunk = (int)i, s.index = g_script->mFuncs.mCount + (int)i, s.types = "*";
		}
	}
	static bool Flush();
	bool AddUnit(const string &aText)
	{
		++sUnits;
		sBatch += aText;
		return sBatch.size() < 200000 || Flush();
	}
	static bool WriteUnit(const string &aText);

	// Whether everything in a marked script has compiled code
	void Report()
	{
		if (!sThread->marked)
			return;
		string why;
		auto name = [&](LPCTSTR s) { if (NativeIsGap(s)) why = "a value is inserted into a name"; };
		for (auto &x : info)
			if (!x.second.bad.empty() && x.second.bad != "no body")
				why = Utf8(x.first->mName) + ": " + x.second.bad;
			else
				name(x.first->mName);
		for (auto &x : chunks)
			if (!x.info.bad.empty())
				why = "statement in line " + S("%d", (int)x.l->mLineNumber - (sThread->added ? 1 : 0)) + ": " + x.info.bad; // LoadScript puts a line in front of it.
		for (int i = 0; i < all->count; ++i)
			for (int a = 0; a < all->line[i]->mArgc; ++a)
			{
				auto &arg = all->line[i]->mArg[a];
				if (arg.is_expression)
					for (auto t = arg.postfix; t->symbol != SYM_INVALID; ++t)
						if (t->symbol == SYM_VAR)
							name(t->var->mName);
						else if (t->symbol == SYM_FUNC)
							name(t->callsite->member);
			}
		if (why.size())
			ReportPart(why);
	}
	static void ReportPart(const string &aWhy) // Shows the file or the beginning of the part, with ... for values
	{
		if (sThread->file.size())
		{
			++sFailed;
			sReport += "part \"" + Utf8(sThread->file.c_str()) + "\": " + aWhy + "\n";
			return;
		}
		wstring s = sThread->text;
		size_t at = Marker(s, 0);
		if (at != wstring::npos)
			at = s.find('\n', at), s = at == wstring::npos ? L"" : s.substr(at + 1);
		s = s.substr(min(s.find_first_not_of(L" \t\r\n"), s.size()));
		s = s.substr(0, min(s.find_first_of(L"\r\n"), s.size()));
		for (size_t i; (i = s.find(NATIVE_GAP)) != wstring::npos;)
			s.replace(i, _tcslen(NATIVE_GAP), L"...");
		if (s.size() > 60)
			s = s.substr(0, 60) + L"...";
		++sFailed;
		sReport += "part \"" + Utf8(s.c_str()) + "\": " + aWhy + "\n";
	}

	int Emit(LPCTSTR aFile, bool aThread)
	{
		Str(_T(""), 0); // Must be the first (see field() in native_rt.h).
		NativeLines lines;
		lines.Collect(*g_script);
		all = &lines;
		for (int i = 0; i < lines.count; ++i)
			lindex[lines.line[i]] = i;
		for (int i = 0; i < lines.count; ++i) // MyFunc.DefineProp(...) in code which stays interpreted
			for (int a = 0; a < lines.line[i]->mArgc; ++a)
				if (lines.line[i]->mArg[a].is_expression)
				{
					IObject *first = nullptr;
					auto pf = lines.line[i]->mArg[a].postfix;
					for (auto t = pf; t->symbol != SYM_INVALID; ++t)
						if (t == pf || t[-1].symbol == SYM_COMMA)
							first = t->symbol == SYM_OBJECT ? t->object : t->symbol == SYM_VAR && t->var->mType == VAR_CONSTANT && t->var->IsObject() ? t->var->mObject : nullptr;
						else if (first && t->symbol == SYM_FUNC && t->callsite->member && (!_tcsicmp(t->callsite->member, _T("DefineProp")) || (t->callsite->flags & IT_BITMASK) == IT_SET))
							modified.insert(first);
				}
		const size_t known = modified.size();
		is_thread = aThread, gaps = aThread && sGaps;
		auto &funcs = g_script->mFuncs;
		for (int i = 0; i < funcs.mCount; ++i)
			findex[funcs.mItem[i]] = i;
		for (auto m = g_script->mFirstModule; m; m = m->mNext)
			modules.push_back(m);

		for (int i = 0; i < funcs.mCount; ++i)
			script_size += GetInfo(funcs.mItem[i]).size;
		for (int i = 0; i < funcs.mCount; ++i)
		{
			auto f = funcs.mItem[i];
			if (!aThread || !sKnown.count(Hash(f)))
				Want(f, GetInfo(f).frame ? string("*") : string(f->mParamCount, 'D'), true);
		}
		// The same for the main script if it is large, so that it doesn't become one huge C++ function.
		int size = 0;
		for (int i = lines.first[funcs.mCount]; i < lines.count; ++i)
			size += lines.line[i]->mArgc + 1;
		if (aThread || size > 4000)
			AddChunks(lines);
		else for (size_t m = 0; m < modules.size(); ++m) // Top-level code is worth it only if it has a loop.
		{
			bool loop = false;
			for (Line *l = modules[m]->mFirstLine; (l = NativePastFunc(l)); l = l->mNextLine)
				loop |= l->mActionType >= ACT_LOOP && l->mActionType <= ACT_WHILE;
			if (!loop)
				continue;
			Info &mi = minfo[modules[m]];
			Scan(mi, nullptr, modules[m]->mFirstLine, nullptr);
			Spec &s = specs[S("m%d", (int)m)];
			s.mod = modules[m], s.index = -1 - (int)m, s.types = "*";
		}
		Settle();
		for (int i = 0; i < funcs.mCount; ++i) // Functions which calculate with their parameters: also a version for integers.
		{
			auto f = funcs.mItem[i];
			if (aThread && sKnown.count(Hash(f)))
				continue;
			Info &fi = GetInfo(f);
			string t(f->mParamCount, 'D');
			for (int p = 0; p < f->mParamCount; ++p)
				if (fi.arith.count(f->mParam[p].var) && !f->mParam[p].is_byref)
					t[p] = 'I';
			if (!fi.frame && fi.bad.empty() && fi.specs < MaxSpecs(fi) && t.find('I') != string::npos)
				Want(f, t, true);
		}
		Settle();
		for (size_t count = known; ; count = modified.size())
		{
			for (auto &v : values)
				modified.insert(v.second);
			if (modified.size() == count)
				break;
			for (auto &s : specs)
				s.second.dirty = true;
			Settle();
		}

		string text = "// Generated by AutoHotkey_H " + Utf8(T_AHK_VERSION) + " /EmitNative\n";
		// Large scripts are compiled in parts at the same time (-DPART=n).  Small functions are in all of them, to be inlined.
		size_t total = 0, written_size = 0;
		for (auto &x : specs)
			total += x.second.code.size();
		const int parts = min(1 + (int)(total / 300000), 16);
		int part = -1;
		if (parts > 1)
			text += S("#define PARTS %d\n#ifdef PART\n#define IN(n) (PART == n)\n#else\n#define IN(n) 1\n#endif\n", parts);
		// UNIT: the script of another thread, in the same module as the main script.
		if (aThread && parts == 1) // Several of them are in one file, see AddUnit.
			text = S("namespace t%d {\n", sUnits + 1);
		else
			text += "#ifdef UNIT\nnamespace UNIT {\n#endif\n#define NATIVE_GENERATED\n#include \"native_rt.h\"\n\n";
		// Compile can belong to another version than the base file, so its native_rt.h may be another one.
		text += S("static_assert(NATIVE_ABI == %d && sizeof(C) == %d, \"This version of AutoHotkey and the compiler don't fit together (interface for native code). Use the compiler which came with it.\");\n", NATIVE_ABI, (int)sizeof(C));
		struct { const char *macro, *name, *op; int symbol; } ops[] = { { "ARITH", "add", "+", SYM_ADD }, { "ARITH", "sub", "-", SYM_SUBTRACT }, { "ARITH", "mul", "*", SYM_MULTIPLY }
			, { "REL", "lt", "<", SYM_LT }, { "REL", "gt", ">", SYM_GT }, { "REL", "le", "<=", SYM_LTOE }, { "REL", "ge", ">=", SYM_GTOE }, { "REL", "eq", "==", SYM_EQUAL }
			, { "REL", "eqc", "==", SYM_EQUALCASE }, { "REL", "ne", "!=", SYM_NOTEQUAL }, { "REL", "nec", "!=", SYM_NOTEQUALCASE } };
		for (auto &x : ops)
			text += S("%s(%s, %s, %d)\n", x.macro, x.name, x.op, x.symbol);
		string code, table;
		int entries = 0, native = 0, interpreted = 0;
		set<UserFunc *> done;
		for (auto &x : specs)
		{
			Spec &s = x.second;
			if (!InfoOf(s).bad.empty())
				continue;
			string head = Signature(s, x.first), linkage = "static ", body = s.code;
			if (parts > 1)
			{
				bool small_code = s.code.size() < 1500;
				if (!small_code)
				{
					linkage = "";
					head.erase(0, 7); // "static "
					body.erase(body.find("static "), 7);
				}
				int p = small_code ? 0 : min((int)(written_size * parts / total), parts - 1);
				written_size += s.code.size();
				if (small_code)
				{
					if (part >= 0)
						code += "#endif\n";
					part = -1;
				}
				else if (p != part)
				{
					code += (part >= 0 ? "#endif\n" : "") + S("#if IN(%d)\n", p);
					part = p;
				}
				if (!small_code)
					text += "int e_" + x.first + "(C *c, Val *r, Val **a);\n";
			}
			text += head + ";\n";
			code += body;
			char r = s.types == "*" ? 'D' : s.ret ? s.ret : 'I';
			string args;
			if (s.types != "*")
				for (size_t i = 0; i < s.types.size(); ++i)
					args += S(s.types[i] == 'I' ? ", a[%d]->i" : s.types[i] == 'F' ? ", a[%d]->d" : ", *a[%d]", (int)i);
			code += linkage + "int e_" + x.first + "(C *c, Val *r, Val **a) { " + (r == 'I' || r == 'F'
				? S("%c x = 0; int rc = %s(c, x%s); *r = mk%c(x); return rc; }\n\n", r, x.first.c_str(), args.c_str(), r)
				: S("return %s(c, *r%s); }\n\n", x.first.c_str(), args.c_str()));
			table += S("\t{ %d, \"%s\", e_%s },\n", s.index, s.types.c_str(), x.first.c_str());
			++entries;
			if (s.f && done.insert(s.f).second)
				++native;
		}
		if (parts > 1)
			code += string(part >= 0 ? "#endif\n" : "") + "#if IN(0)\n";
		text += "\n" + code + "static const NFunc funcs[] = {\n" + table + "\t{ 0, 0, 0 } };\nstatic const NRef refs[] = {\n";
		int column = 0;
		for (auto &r : refs)
		{
			text += S("{%d,%d,%d},", r.line, r.arg, r.tok);
			if (++column % 12 == 0)
				text += '\n';
		}
		text += "{0,0,0} };\nstatic const NRef strs[] = {\n";
		for (auto &r : strs)
			text += S("{%d,%d,%d},", r.line, r.arg, r.tok);
		text += "{0,0,0} };\nstatic const NFn fns[] = {\n";
		string gap_list;
		int gap_count = 0;
		for (int i = 0; i < funcs.mCount + (int)chunks.size(); ++i)
		{
			NativeHash h;
			h.find_gaps = gaps;
			Chunk *x = i < funcs.mCount ? nullptr : &chunks[i - funcs.mCount];
			if (x)
				NativeLines::HashLines(lines.line + x->first, x->count, g_script->mFirstModule->mBackCompatMode, h);
			else
				NativeLines::HashFunc(*funcs.mItem[i], h);
			text += S("{%lluull,%lluull,%d,%d,%d,%d},", h.gaps ? h.h : h.Full(), h.gaps ? h.Literals(h.gap, h.gaps) : 0ull
				, x ? x->first : lines.first[i], x ? x->count : lines.first[i + 1] - lines.first[i], gap_count, h.gaps) + (i % 8 == 7 ? "\n" : "");
			for (int g = 0; g < h.gaps; ++g)
				gap_list += S("%d,", h.gap[g]), ++gap_count;
			h.Free();
		}
		text += "{0,0,0,0,0,0} };\nstatic const int gaps[] = {" + gap_list + "0};\nstatic const int deps[] = {\n";
		auto dependencies = Dependencies();
		column = 0;
		for (auto &d : dependencies)
			text += S("%d,%d, ", d.first, d.second) + (++column % 16 ? "" : "\n");
		text += S("0,0 };\n__attribute__((section(\".ahkn\"), used)) extern const NativeInfo ahk_native = { \"AHKNATV\", NATIVE_ABI, (int)sizeof(C), (int)sizeof(void *), %uu, %d, %d, %d, refs, funcs, strs, %d, %d, fns, deps, %d, gaps };\n"
			, lines.hash, (int)refs.size(), entries, (int)strs.size(), funcs.mCount + (int)chunks.size(), (int)dependencies.size(), (int)chunks.size());
		// "AHKNATV1" without a terminator doesn't fit a C++ string initializer.
		size_t at = text.rfind("\"AHKNATV\"");
		text.replace(at, 9, "{'A','H','K','N','A','T','V','1'}");
		if (parts > 1)
			text += "#endif\n";
		text += aThread && parts == 1 ? "}\n" : "#ifdef UNIT\n}\n#endif\n";
#ifndef NATIVE_OFFICIAL
		Threads(lines);
#endif
		bool ok = true;
		if (aThread)
		{
			// Functions and statements of other scripts which are in the program already are found by Reuse().
			bool any = false;
			for (auto &x : specs)
				any |= InfoOf(x.second).bad.empty() && (x.second.f ? !sKnown.count(Hash(x.second.f)) : true);
			if (any)
				ok = parts == 1 ? AddUnit(text) : (++sUnits, WriteUnit(text));
		}
		else if (FILE *file = _tfopen(aFile, _T("wb")))
		{
			ok = fwrite(text.data(), 1, text.size(), file) == text.size();
			ok &= !fclose(file);
		}
		else
			return CRITICAL_ERROR;
		for (auto &x : specs)
			if (x.second.f && GetInfo(x.second.f).bad.empty())
				sKnown.insert(Hash(x.second.f));
		if (aThread)
			Report();

		string report;
		for (int i = 0; i < funcs.mCount; ++i)
		{
			Info &fi = GetInfo(funcs.mItem[i]);
			if (fi.bad.empty())
				continue;
			++interpreted;
			report += "interpreted: " + Utf8(funcs.mItem[i]->mName) + " (" + fi.bad + ")\n";
		}
		for (auto &x : chunks)
			if (!x.info.bad.empty())
				report += S("interpreted: line %d (", (int)x.l->mLineNumber) + x.info.bad + ")\n";
		for (auto &m : minfo)
			if (!m.second.bad.empty())
				report += "interpreted: top-level code (" + m.second.bad + ")\n";
		report = S("native: %d functions, %d interpreted", native, interpreted) + (chunks.size() ? S(", %d loops", (int)chunks.size()) : "") + "\n" + report;
		if (aThread)
		{
			report.insert(0, "thread "); // Not to be mistaken for the main script's
			for (size_t at = 0; (at = report.find("\ninterpreted", at)) != string::npos; )
				report.insert(++at, "thread ");
		}
		DWORD written;
		WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), report.data(), (DWORD)report.size(), &written, NULL);
		return ok ? 0 : CRITICAL_ERROR;
	}
};
} // namespace

static TCHAR sEmitFile[T_MAX_PATH];
static bool sCollect; // Whether scripts with unknown names have to wait for the others, which may define them
static vector<size_t> sWaiting;
static map<wstring, size_t> sDefined; // Functions and classes -> index in sThreads

bool Gen::WriteUnit(const string &aText)
{
	TCHAR name[T_MAX_PATH];
	sntprintf(name, _countof(name), _T("%s.thread%d.cpp"), sEmitFile, ++sFiles);
	FILE *file = _tfopen(name, _T("wb"));
	if (!file)
		return false;
	bool ok = fwrite(aText.data(), 1, aText.size(), file) == aText.size();
	return !fclose(file) && ok;
}
bool Gen::Flush()
{
	if (sBatch.empty())
		return true;
	string text = "// Generated by AutoHotkey_H " + Utf8(T_AHK_VERSION) + " /EmitNative\n#ifdef UNIT\nnamespace UNIT {\n#endif\n#define NATIVE_GENERATED\n#include \"native_rt.h\"\n\n"
		+ sBatch + "#ifdef UNIT\n}\n#endif\n";
	sBatch.clear();
	return WriteUnit(text);
}

static wstring Lower(LPCTSTR s) { wstring r = s; for (auto &x : r) x = towlower(x); return r; }

void NativeEmitError(LPCTSTR aText, LPCTSTR aExtra) // An error or warning in the script which is being loaded
{
	if (!sThread || sError.size())
		return;
	sError = aText;
	if (aExtra && *aExtra)
		sError += L" (" + wstring(aExtra).substr(0, 60) + L")";
	for (auto &x : sError)
		if (x == '\r' || x == '\n')
			x = ' ';
}

bool NativeEmitThread() // Called by the thread of a script when it has been loaded.  Returns whether it was started by NativeEmit().
{
	if (!sThread)
		return false;
	sError = L"-"; // It could be loaded.
	auto &funcs = g_script->mFuncs;
	const size_t me = sThreadIndex;
	if (sCollect)
	{
		auto text = Lower(sThread->text.c_str());
		for (int i = 0; i < funcs.mCount; ++i)
			if (!funcs.mItem[i]->mClass && !funcs.mItem[i]->mOuterFunc)
			{
				auto name = Lower(funcs.mItem[i]->mName);
				size_t at = text.find(name + L"("); // Not one of the main script
				if (at != wstring::npos && (!at || text[at - 1] == '\n' || text[at - 1] == ' ' || text[at - 1] == '\t'))
					sDefined.emplace(name, me);
			}
		for (size_t at = 0; (at = text.find(L"class ", at)) != wstring::npos; at += 6)
			if (!at || text[at - 1] == '\n' || text[at - 1] == '\t' || text[at - 1] == ' ')
			{
				size_t e = at + 6;
				while (e < text.size() && (iswalnum(text[e]) || text[e] == '_'))
					++e;
				if (e > at + 6)
					sDefined.emplace(text.substr(at + 6, e - at - 6), me);
			}
		auto &vars = g_script->mVars;
		for (int i = 0; i < vars.mCount; ++i)
			if (vars.mItem[i]->mType == VAR_NORMAL && !vars.mItem[i]->IsAssignedSomewhere())
				sThread->unknown.push_back(Lower(vars.mItem[i]->mName));
		if (sThread->unknown.size())
		{
			sWaiting.push_back(me);
			return true;
		}
	}
	Gen gen;
	gen.Emit(sEmitFile, true);
	return true;
}

#ifndef NATIVE_OFFICIAL
static void LoadScript(size_t aIndex, const wstring &aExtra)
{
	ThreadScript script = sThreads[aIndex]; // The list grows meanwhile.
	wstring text = script.text + aExtra;
	if (g_FrozenRecord) // The files of an uncompiled script are in its own folder, but A_ScriptDir of a thread is that of the exe.
		for (size_t at = 0; (at = text.find(L"%A_ScriptDir%", at)) != wstring::npos; at += _tcslen(g_script->mFileDir))
			text.replace(at, 13, g_script->mFileDir);
	if (script.added) // It is loaded into the main script, whose functions it can use.
		text = (sStdLib ? L"#UseStdLib\n" : L"#UseCompiledLib\n") + text;
	sThread = &sThreads[sThreadIndex = aIndex], sError.clear(), sGaps = text.find(NATIVE_GAP) != wstring::npos;
	if (GetEnvironmentVariableA("AHK_NATIVE_TRACE", nullptr, 0))
	{
		string t = "---- script\n" + Utf8(text.c_str()) + "\n";
		DWORD w;
		WriteFile(GetStdHandle(STD_ERROR_HANDLE), t.data(), (DWORD)t.size(), &w, NULL);
	}
	// It isn't executed (see ThreadMain).  A text which isn't a script can't be loaded.
	if (DWORD id = NewThread(&text[0], _T("/ErrorStdOut"), nullptr, FALSE, nullptr, nullptr, 0))
		if (HANDLE thread = OpenThread(SYNCHRONIZE, FALSE, id))
		{
			WaitForSingleObject(thread, INFINITE);
			CloseHandle(thread);
		}
	if (sError != L"-" && script.marked)
		Gen::ReportPart(sError.empty() ? "it isn't a complete script" : Utf8(sError.c_str()));
	sThread = nullptr;
}

static void AddFile(const wstring &aText, const wstring &aName) // A script in a file, for threads or ahkExec
{
	ThreadScript script { aText, true, true };
	script.file = aName;
	sThreads.push_back(script);
}

static void AddFiles(const wstring &aPattern, bool aSubfolders)
{
	wstring dir = aPattern.substr(0, aPattern.find_last_of(L"\\/") + 1);
	WIN32_FIND_DATA found;
	HANDLE search = FindFirstFile(aPattern.c_str(), &found);
	if (search != INVALID_HANDLE_VALUE)
	{
		do
		{
			wstring name = dir + found.cFileName;
			if (found.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY || !_wcsicmp(name.c_str(), g_script->mFileSpec))
				continue;
			TextFile file;
			if (!file.Open(name.c_str(), DEFAULT_READ_FLAGS, g_DefaultScriptCodepage))
				continue;
			wstring text((size_t)file.Length() + 1, 0);
			text.resize(file.Read(&text[0], (DWORD)text.size()));
			AddFile(text, name);
		} while (FindNextFile(search, &found));
		FindClose(search);
	}
	if (!aSubfolders || (search = FindFirstFile((dir + L"*").c_str(), &found)) == INVALID_HANDLE_VALUE)
		return;
	do
		if (found.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY && !(found.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) && wcscmp(found.cFileName, L".") && wcscmp(found.cFileName, L".."))
			AddFiles(dir + found.cFileName + L"\\" + aPattern.substr(dir.size()), true);
	while (FindNextFile(search, &found));
	FindClose(search);
}

// ";@Ahk2Exe-NativeThread file[, R]" in the files of the main script, for /compile.  When a program is made, Compile carries out its directives.
static void FindFileDirectives()
{
	static const wchar_t *sName = L";@Ahk2Exe-NativeThread";
	const size_t n = wcslen(sName);
	for (int i = 0; i < Line::sSourceFileCount; ++i)
	{
		TextFile file;
		if (*Line::sSourceFile[i] == '*' || !file.Open(Line::sSourceFile[i], DEFAULT_READ_FLAGS, g_DefaultScriptCodepage))
			continue;
		wstring text((size_t)file.Length() + 1, 0);
		text.resize(file.Read(&text[0], (DWORD)text.size()));
		bool comment = false, section = false, ignore = false;
		for (size_t at = 0; at < text.size(); )
		{
			size_t e = min(text.find('\n', at), text.size());
			wstring l = text.substr(at, e - at);
			at = e + 1;
			while (l.size() && iswspace(l.back()))
				l.pop_back();
			l.erase(0, min(l.find_first_not_of(L" \t"), l.size()));
			if (comment)
				comment = l.compare(0, 2, L"*/") && (l.size() < 2 || l.compare(l.size() - 2, 2, L"*/"));
			else if (section)
				section = l[0] != ')';
			else if (!_wcsnicmp(l.c_str(), L";@Ahk2Exe-Ignore", 16))
				ignore = !_wcsnicmp(l.c_str() + 16, L"Begin", 5);
			else if (!l.compare(0, 2, L"/*"))
				comment = l.size() < 4 || l.compare(l.size() - 2, 2, L"*/");
			else if (l[0] == '(' && l.find(')') == wstring::npos)
				section = true;
			else if (!ignore && l.size() > n + 1 && !_wcsnicmp(l.c_str(), sName, n) && iswspace(l[n]))
			{
				wstring p;
				bool subfolders = false;
				for (size_t k = l.find_first_not_of(L" \t", n); k < l.size(); ++k)
					if (l[k] == '`' && k + 1 < l.size())
						p += l[++k];
					else if (l[k] == ',')
					{
						subfolders = towupper(l[min(l.find_first_not_of(L" \t", k + 1), l.size() - 1)]) == 'R';
						break;
					}
					else if (l[k] == ';' && iswspace(l[k - 1]))
						break;
					else
						p += l[k];
				while (p.size() && iswspace(p.back()))
					p.pop_back();
				LPTSTR path = nullptr;
				if (p.empty() || !g_script->DerefInclude(path, &p[0]))
					continue;
				p = path, free(path);
				if (p[0] != '\\' && p.find(':') == wstring::npos) // As for Compile, relative to the script's folder
					p = wstring(g_script->mFileDir) + L"\\" + p;
				size_t count = sThreads.size();
				AddFiles(p, subfolders);
				if (sThreads.size() == count)
					sReport += "part \"" + Utf8(p.c_str()) + "\": no such file\n", ++sParts, ++sFailed;
			}
		}
	}
}
#endif

int NativeEmit(LPCTSTR aFile)
// Writes the main script to aFile, and to aFile.thread<n>.cpp everything new in scripts for other threads, or file aFile.thread_<n>.ahk
// (given by the compiler).
{
	tcslcpy(sEmitFile, aFile, _countof(sEmitFile));
	{
		Gen gen;
		if (int result = gen.Emit(aFile, false))
			return result;
	}
#ifndef NATIVE_OFFICIAL // Scripts for other threads, see AutoHotkey_H
	for (int i = 1; ; ++i)
	{
		TCHAR name[T_MAX_PATH];
		sntprintf(name, _countof(name), _T("%s.thread_%d.ahk"), aFile, i);
		TextFile file;
		if (!file.Open(name, DEFAULT_READ_FLAGS, CP_UTF8))
			break;
		wstring text((size_t)file.Length() + 1, 0);
		text.resize(file.Read(&text[0], (DWORD)text.size()));
		wstring from;
		static const wchar_t *sFrom = L";@NativeThreadFile "; // Compile puts this line in front of it.
		if (!text.compare(0, wcslen(sFrom), sFrom))
		{
			size_t e = min(text.find('\n'), text.size());
			from = text.substr(wcslen(sFrom), e - wcslen(sFrom)), text.erase(0, e + 1);
			while (from.size() && iswspace(from.back()))
				from.pop_back();
		}
		AddFile(text, from);
	}
	FindFileDirectives();
	sStdLib = g_script->mUseStdLib;
	set<wstring> seen;
	set<string> known;
	auto know = [&](const wstring &text) { // For IsKnownScript().
		BYTE hash[32];
		HashScript(text.c_str(), hash);
		known.emplace((char *)hash, 32);
	};
	size_t next = 0;
	vector<size_t> either;
	bool modern = false;
	do
	{
		sCollect = true;
		for (size_t i = next; i < sThreads.size(); ++i)
			sStdLib |= tcscasestr(sThreads[i].text.c_str(), _T("#UseStdLib")) != nullptr;
		for (; next < sThreads.size(); ++next)
		{
			auto script = sThreads[next];
#ifndef NATIVE_V20
			for (LPCTSTR p = script.text.c_str(); !modern && (p = tcscasestr(p, _T("#Requires"))); ++p)
			{
				auto found = _tcsstr(p, _T("v2.1")), end = _tcschr(p, '\n');
				modern = found && (!end || found < end);
			}
#endif
			if (!script.gaps)
				know(script.text);
			if (script.full.size())
				know(script.full);
			if (!seen.insert((script.added ? L"1" : L"0") + script.text).second)
				continue;
			sParts += script.marked;
			LoadScript(next, L"");
			if (script.marked && !tcscasestr(script.text.c_str(), _T("#Requires")))
				either.push_back(next);
		}
		if (modern) // Parts can be put together with one which has "#Requires AutoHotkey v2.1-", so they are compiled for both modes.
		{
			for (auto i : either)
			{
				ThreadScript script = sThreads[i];
				script.text = L"#Requires AutoHotkey v2.1-\n" + script.text, script.marked = false, script.gaps = true, script.full.clear(), script.unknown.clear();
				sThreads.push_back(script);
			}
			either.clear();
		}
		sCollect = false;
		auto waiting = sWaiting;
		sWaiting.clear();
		for (auto i : waiting) // Now it is known which of the others define the names.
		{
			wstring extra;
			set<size_t> with { i };
			vector<size_t> todo { i };
			while (todo.size())
			{
				size_t k = todo.back();
				todo.pop_back();
				for (auto &name : sThreads[k].unknown)
				{
					auto d = sDefined.find(name);
					if (d != sDefined.end() && with.insert(d->second).second)
						extra += L"\n" + sThreads[d->second].text, todo.push_back(d->second);
				}
			}
			LoadScript(i, extra);
		}
	} while (next < sThreads.size());
#endif
	if (!Gen::Flush())
		return CRITICAL_ERROR;
#ifndef NATIVE_OFFICIAL // Scripts for other threads, see AutoHotkey_H
	TCHAR name[T_MAX_PATH];
	sntprintf(name, _countof(name), _T("%s.known"), aFile);
	if (FILE *file = _tfopen(name, _T("wb")))
	{
		for (auto &x : known)
			fwrite(x.data(), 1, x.size(), file);
		fclose(file);
	}
#endif
	if (sUnits)
		sReport = S("scripts: %d\n", sUnits) + sReport;
	if (sParts)
		sReport = S("parts: %d, %d not compiled\n", sParts, sFailed) + sReport;
	DWORD written;
	WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), sReport.data(), (DWORD)sReport.size(), &written, NULL);
	return 0;
}
#endif
