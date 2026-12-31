// AutoHotkey_H native code: shortcuts for members of objects and the most used methods.  Part of native.cpp.
//
// What a call site found the last time is kept in its Site.  Everything found in a base object stays valid until a
// base object changes (C::epoch, see NativeWatched in native.h); an object's own properties are looked at every time.
// Whatever isn't handled here, such as any error, goes through Invoke() like in the interpreter.

enum { kGENERAL, kUSER, kNATIVE, kLENGTH, kPUSH, kPOP, kHAS, kMAPGET, kMAPSET, kMAPHAS, kMAPCOUNT, kITEMGET, kITEMSET, kNEW };

const int MORE_SITES = 4;
struct Site
{
	LPTSTR name; int c0;       // The member's name and its first character in lower case
	U4 idx;                    // Where the own property was the last time
	Object *start; U epoch;    // Base object from which was searched, and C::epoch at that time
	Property *prop; bool absent; // Result: a property with accessors or a method; or nothing which prevents a new own property
	IObject *func; int kind; UserFunc *user; NEntry entry; U4 types; // The last function called
	Site *init, *make;         // For creating instances
	Object *proto; U pepoch; IObject *finit, *fnew;
	Site *more; int next;      // For calls with objects of different classes
	void Free();
};

void Site::Free()
{
	if (more)
		for (int i = 0; i < MORE_SITES; ++i)
			more[i].Free();
	if (init)
		init->Free(), make->Free();
	free(more), free(init); // make is in the same block.
}

static void *sVtable[4]; // Of the classes which don't override Object::Invoke, most frequent first.
static void *sVtUser, *sVtMap, *sVtBuiltIn;
static void *sOther[8]; static int sOtherCount; // More such classes which were found

struct NativeFast : NativeAccess
{
	typedef Object::Variant Variant;
	typedef Object::String String;

	static __forceinline bool Plain(const void *o)
	{
		void *v = *(void **)o;
		return v == sVtable[0] || v == sVtable[1] || v == sVtable[2] || v == sVtable[3] || v != sVtUser && v != sVtBuiltIn && PlainOther(o, v);
	}
	static bool PlainOther(const void *o, void *v)
	{
		int n = sOtherCount;
		for (int i = 0; i < n; ++i)
			if (sOther[i] == v)
				return true;
		static void *sNot[8]; static int sNotCount;
		for (int i = 0; i < sNotCount; ++i)
			if (sNot[i] == v)
				return false;
		auto obj = dynamic_cast<Object *>((IObject *)o);
		if (obj && (void *)obj == o && !dynamic_cast<Func *>(obj))
		{
			if (n < _countof(sOther))
				sOther[n] = v, sOtherCount = n + 1;
			return n < _countof(sOther);
		}
		if (sNotCount < _countof(sNot))
			sNot[sNotCount] = v, ++sNotCount;
		return false;
	}
	static __forceinline bool Same(LPCTSTR a, LPCTSTR b)
	{
		for (; *a == *b; ++a, ++b)
			if (!*a)
				return true;
		return false;
	}
	static Field *OwnSlow(Object *o, Site &k)
	{
		Field *f = o->mFields;
		UINT n = o->mFields.Length(), i = 0;
		if (n <= 8)
		{
			bool found = false;
			for (; i < n; ++i)
				if (f[i].key_c == k.c0)
				{
					if (Same(f[i].name, k.name))
					{
						k.idx = i;
						return f + i;
					}
					found = true;
				}
			if (!found)
				return nullptr;
		}
		UINT pos;
		if (f = o->FindField(k.name, pos))
			k.idx = (U4)(f - (Field *)o->mFields);
		return f;
	}
	static __forceinline Field *Own(Object *o, Site &k)
	{
		UINT n = o->mFields.Length();
		if (!n)
			return nullptr;
		Field *f = o->mFields;
		if (k.idx < n && f[k.idx].key_c == k.c0 && Same(f[k.idx].name, k.name))
			return f + k.idx;
		return OwnSlow(o, k);
	}
	static bool HasOwnMeta(Object *o) // Whether it might have __Set, for instance
	{
		Field *f = o->mFields;
		for (UINT i = 0, n = o->mFields.Length(); i < n; ++i)
			if (f[i].key_c == '_')
				return true;
		return false;
	}
	static Site &Init(CallSite *cs, Site &k)
	{
		if (!k.name)
		{
			k.name = cs->member ? cs->member : (cs->flags & IT_BITMASK) == IT_CALL ? _T("Call") : _T("__Item");
			k.c0 = ctolower(*k.name);
		}
		return k;
	}
	static void FindSlow(C *c, Site &k, Object *start, int type)
	{
		k.prop = nullptr, k.absent = false, k.func = nullptr;
		bool found = false;
		for (auto that = start; that; that = that->mBase)
		{
			that->mFlags |= NativeWatched;
			if (auto f = that->FindField(k.name))
			{
				found = true;
				if (f->symbol == SYM_DYNAMIC)
					k.prop = f->prop;
				else
					k.absent = f->symbol != SYM_TYPED_FIELD;
				break;
			}
		}
		if (type == IT_SET && !found)
			k.absent = !start || !start->GetMethod(_T("__Set"));
		k.start = start, k.epoch = c->epoch;
	}
	static __forceinline Site &Find(C *c, Site &k, Object *start, int type)
	{
		return k.start == start && k.epoch == c->epoch ? k : FindOther(c, k, start, type);
	}
	static Site &FindOther(C *c, Site &k, Object *start, int type)
	{
		const int COUNT = MORE_SITES;
		if (!k.start)
		{
			FindSlow(c, k, start, type);
			return k;
		}
		if (!k.more)
		{
			k.more = (Site *)calloc(COUNT, sizeof(Site));
			for (int i = 0; i < COUNT; ++i)
				k.more[i].name = k.name, k.more[i].c0 = k.c0;
		}
		for (int i = 0; i < COUNT; ++i)
			if (k.more[i].start == start && k.more[i].epoch == c->epoch)
				return k.more[i];
		Site &s = k.epoch != c->epoch ? k : k.more[k.next++ % COUNT];
		FindSlow(c, s, start, type);
		return s;
	}

	// ---- calling

	static void Classify(Site &k, IObject *func)
	{
		k.func = func, k.kind = kGENERAL, k.user = nullptr, k.entry = nullptr;
		if (auto u = dynamic_cast<UserFunc *>(func))
			k.user = u, k.kind = u->HasOwnProps() ? kGENERAL : kUSER;
		else if (auto b = dynamic_cast<BuiltInMethod *>(func))
		{
			k.kind = b->HasOwnProps() ? kGENERAL : kNATIVE;
			int type = b->mMIT & IT_BITMASK;
			if (k.kind == kGENERAL)
				;
			else if (b->mClass == Array::sPrototype && b->mBIM == static_cast<ObjectMethod>(&Array::Invoke))
				k.kind = b->mMID == Array::P_Length && b->mParamCount == 1 ? kLENGTH : b->mMID == Array::M_Push && b->mMinParams == 1 ? kPUSH
					: b->mMID == Array::P___Item && b->mParamCount == (type == IT_SET ? 3 : 2) ? (type == IT_SET ? kITEMSET : type == IT_GET ? kITEMGET : kNATIVE)
					: b->mMID == Array::M_Pop ? kPOP : b->mMID == Array::M_Has ? kHAS : kNATIVE;
			else if (b->mClass == Map::sPrototype)
				k.kind = b->mBIM == static_cast<ObjectMethod>(&Map::__Item) ? (type == IT_SET ? kMAPSET : kMAPGET)
					: b->mBIM == static_cast<ObjectMethod>(&Map::Has) ? kMAPHAS : b->mBIM == static_cast<ObjectMethod>(&Map::Count) ? kMAPCOUNT : kNATIVE;
		}
		else if (auto n = dynamic_cast<NativeFunc *>(func))
			k.kind = n->HasOwnProps() ? kGENERAL : kNATIVE;
	}

	// Results: 1 = done, 0 = failed (C::res), -1 = nothing was done, use the general way.
	static int User(C *c, void **csp, void *ln, Val *out, UserFunc *u, Site &k, Val *self, Val **p, int n, int flags, int mode)
	{
		auto code = (NativeCode *)u->mNative;
		int count = u->mParamCount, extra = self ? 1 : 0;
		if (!code || !code->count || n + extra > count && !u->mIsVariadic || count > 16)
			return -1;
#ifdef CONFIG_DEBUGGER
		if (g_Debugger->IsConnected())
			return -1;
#endif
		Val *a[16], t[16];
		U4 types = 0, owned = 0;
		if (self)
			(t[0] = *self).own = 0, a[0] = &t[0], types = self->sym == SYM_INTEGER ? 1 : self->sym == SYM_FLOAT ? 2 : 0;
		for (int i = extra; i < count; ++i)
		{
			Val *x = i - extra < n ? p[i - extra] : nullptr;
			if (x && x->sym == SYM_VAR)
			{
				if (VARREF_IS_WRITE(TOK(x).var_usage))
				{
					if (!u->mParam[i].is_byref)
						goto no;
					a[i] = x;
					continue;
				}
				Var *var = TOK(x).var;
				x = &t[i], x->own = 0;
				var->ToTokenSkipAddRef(TOK(x));
				if (x->sym == SYM_STRING)
					x->len = (Z)var->Length();
				if (x->sym != SYM_INTEGER && x->sym != SYM_FLOAT)
				{
					rDup(x); // The variable may be changed by the function.
					if (x->own)
						owned |= 1 << i;
				}
			}
			if (x && x->sym != SYM_MISSING && u->mParam[i].is_byref && !IsRef(x))
				goto no;
			if (!x || x->sym == SYM_MISSING)
			{
				auto &param = u->mParam[i];
				x = &t[i], x->own = 0, x->i = 1, x->sym = SYM_MISSING;
				switch (param.default_type)
				{
				case PARAM_DEFAULT_STR: x->s = param.default_str, x->len = (Z)_tcslen(param.default_str), x->sym = SYM_STRING; break;
				case PARAM_DEFAULT_INT: x->i = param.default_int64, x->sym = SYM_INTEGER; break;
				case PARAM_DEFAULT_FLOAT: x->d = param.default_double, x->sym = SYM_FLOAT; break;
				case PARAM_DEFAULT_NONE: goto no; // Let the interpreter raise the error.
				}
			}
			if (x->own && x != &t[i]) // The function may take over what it gets as owner.
				(t[i] = *x).own = 0, x = &t[i];
			a[i] = x;
			types |= (x->sym == SYM_INTEGER ? 1 : x->sym == SYM_FLOAT ? 2 : 0) << i * 2;
		}
		if (!k.entry || k.types != types || k.user != u)
		{
			char type[16];
			for (int i = 0; i < count; ++i)
				type[i] = "DIF"[types >> i * 2 & 3];
			k.entry = Choose(*code, count, type), k.types = types, k.user = u;
			if (!k.entry)
				goto no;
		}
		{
			IObject *hold = self && !self->own && self->sym == SYM_OBJECT ? (IObject *)self->o : nullptr;
			if (hold)
				hold->AddRef();
			Val r;
			r.own = 0, r.sym = SYM_MISSING;
			int rc = k.entry(code->c, &r, a);
			if (hold)
				hold->Release();
			while (owned)
			{
				DWORD i;
				_BitScanForward(&i, owned);
				owned &= owned - 1;
				if (t[i].own) // Otherwise the function has released it or taken it over.
					rFree(&t[i]);
			}
			if (rc == rOK)
			{
				*out = r;
				return 1;
			}
			if (rc == rFAIL)
			{
				if (c->res == OK)
					c->res = FAIL;
				return 0;
			}
			SETLINE(c, ln);
			return Missing(c, csp, out, rc == rBLANK ? UnsetKind::Blank : UnsetKind::Unset, flags, mode);
		}
	no:
		while (owned)
		{
			DWORD i;
			_BitScanForward(&i, owned);
			owned &= owned - 1;
				if (t[i].own) // Otherwise the function has released it or taken it over.
					rFree(&t[i]);
		}
		return -1;
	}

	// The function returned without a value.
	static int Missing(C *c, void **csp, Val *out, UnsetKind kind, int flags, int mode)
	{
		out->own = 0;
		if (!(flags & EIF_UNSET_RETURN))
		{
			if (kind == UnsetKind::Blank && g_script->BackCompatMode())
			{
				out->s = _T(""), out->len = 0, out->sym = SYM_STRING;
				return 1;
			}
			if (!((mode & mMISSOK) && kind == UnsetKind::Blank))
				return UnsetReturn(c, csp, (flags & IT_BITMASK) == IT_GET && !((CallSite *)*csp)->member);
		}
		out->sym = SYM_MISSING, out->i = kind == UnsetKind::Blank ? 0 : 1;
		return 1;
	}

	static __forceinline void FromItem(Val *out, Variant &item) // A view: out doesn't own it.
	{
		out->i = item.n_int64, out->sym = item.symbol, out->own = 0;
		if (item.symbol == SYM_STRING)
			out->s = item.string.Value(), out->len = (Z)item.string.Length();
	}
	static Map::Pair *MapItem(Map *m, Val *key) // Only for integer, string and object keys
	{
		SymbolType type;
		Map::Key k;
		UINT pos;
		switch (key->sym)
		{
		case SYM_STRING: k.s = key->s; break;
		case SYM_INTEGER: k.i = key->i; break;
		default: k.i = (IntKeyType)(INT_PTR)key->o; break;
		}
		type = (SymbolType)key->sym;
		return m->FindItem(type, k, pos);
	}

	// Calls a method (or an accessor of a property) with self as "this".
	static int Member(C *c, void **csp, void *ln, Val *out, IObject *func, Site &k, Val *self, Val **p, int n, int flags, int mode)
	{
		if (k.func != func)
			Classify(k, func);
		Val key;
		switch (k.kind)
		{
		case kUSER:
		{
			int r = User(c, csp, ln, out, k.user, k, self, p, n, flags, mode);
			if (r >= 0)
				return r;
			break;
		}
		case kNATIVE:
			break;
		case kLENGTH:
			if (*(void **)self->o != c->vtArray || n)
				break;
			out->i = ((Array *)self->o)->mLength, out->sym = SYM_INTEGER, out->own = 0;
			return 1;
		case kPUSH:
			if (*(void **)self->o != c->vtArray || n != 1 || p[0]->sym == SYM_MISSING || p[0]->sym == SYM_VAR && VARREF_IS_WRITE(TOK(p[0]).var_usage))
				break;
			if (!((Array *)self->o)->Append(TOK(p[0])))
				return Fail(c, MemoryError());
			return Missing(c, csp, out, UnsetKind::Blank, flags, mode);
		case kPOP:
		{
			auto a = (Array *)self->o;
			if (*(void **)a != c->vtArray || n || !a->mLength || a->mItem[a->mLength - 1].symbol == SYM_MISSING)
				break;
			auto &item = a->mItem[a->mLength - 1];
			FromItem(out, item);
			if (item.symbol == SYM_OBJECT)
				out->own = 1, item.Minit();
			else
				rDup(out);
			a->RemoveAt(a->mLength - 1, 1);
			return 1;
		}
		case kITEMGET: case kITEMSET:
		{
			auto a = (Array *)self->o;
			if (*(void **)a != c->vtArray || n != (k.kind == kITEMSET ? 2 : 1))
				break;
			Val *x = p[n - 1]; // The setter's parameters are value, index.
			if (x->sym != SYM_INTEGER || (U)(x->i - 1) >= a->mLength)
				break;
			auto &item = a->mItem[x->i - 1];
			if (k.kind == kITEMSET)
			{
				if (item.symbol == SYM_MISSING && p[0]->sym != SYM_MISSING && p[0]->sym != SYM_VAR)
					item.n_int64 = 0, item.symbol = SYM_INTEGER;
				return Store(item, p[0], mode) ? 1 : -1;
			}
			if (item.symbol == SYM_MISSING)
				break;
			FromItem(out, item);
			return 1;
		}
		case kHAS:
			if (*(void **)self->o != c->vtArray || n != 1 || p[0]->sym != SYM_INTEGER || p[0]->i < 1)
				break;
			out->i = (U)p[0]->i <= ((Array *)self->o)->mLength && ((Array *)self->o)->mItem[p[0]->i - 1].symbol != SYM_MISSING, out->sym = SYM_INTEGER, out->own = 0;
			return 1;
		case kMAPGET: case kMAPHAS: case kMAPSET: case kMAPCOUNT:
		{
			auto m = (Map *)self->o;
			if (*(void **)m != sVtMap)
				break;
			if (k.kind == kMAPCOUNT)
			{
				if (n)
					break;
				out->i = m->mCount, out->sym = SYM_INTEGER, out->own = 0;
				return 1;
			}
			if (n != (k.kind == kMAPSET ? 2 : 1))
				break;
			Val *x = p[n - 1]; // The setter's parameters are value, key.
			if (x->sym == SYM_VAR)
			{
				if (VARREF_IS_WRITE(TOK(x).var_usage))
					break;
				TOK(x).var->ToTokenSkipAddRef(TOK(&key));
				x = &key;
			}
			if (x->sym != SYM_STRING && x->sym != SYM_INTEGER && x->sym != SYM_OBJECT)
				break;
			auto item = MapItem(m, x);
			if (k.kind == kMAPHAS)
			{
				out->i = item != nullptr, out->sym = SYM_INTEGER, out->own = 0;
				return 1;
			}
			if (!item && k.kind == kMAPSET && (p[0]->sym == SYM_INTEGER || p[0]->sym == SYM_FLOAT || p[0]->sym == SYM_STRING || p[0]->sym == SYM_OBJECT))
				return m->SetItem(TOK(x), TOK(p[0])) ? 1 : -1;
			if (!item || item->symbol == SYM_MISSING)
				break;
			if (k.kind == kMAPGET)
			{
				FromItem(out, *item);
				return 1;
			}
			return Store(*item, p[0], mode) ? 1 : -1;
		}
		default:
			return -1;
		}
		// Any other function, by the interpreter's calling convention.
		auto f = static_cast<Func *>(k.kind == kUSER ? (Func *)k.user : dynamic_cast<Func *>(func));
		TCHAR buf[MAX_NUMBER_SIZE];
		ResultToken r;
		r.InitResult(buf);
		auto param = (ExprTokenType **)_alloca((n + 1) * sizeof(ExprTokenType *));
		param[0] = &TOK(self);
		memcpy(param + 1, p, n * sizeof(ExprTokenType *));
		IObject *hold = self->own ? nullptr : (IObject *)self->o;
		if (hold)
			hold->AddRef();
		if (k.kind == kUSER) // Built-in functions are never deleted.
			func->AddRef();
		f->Call(r, param, n + 1);
		if (k.kind == kUSER)
			func->Release();
		SETLINE(c, ln);
		c->tick = ~*(volatile U4 *)(Z)0x7FFE0320;
		auto result = r.Result();
		int done;
		if (result == FAIL || result == EARLY_EXIT)
			done = Fail(c, result);
		else if (r.symbol == SYM_MISSING)
			done = Missing(c, csp, out, r.unset_kind, flags, mode);
		else
			Keep(out, r), done = 1;
		if (hold)
			hold->Release();
		return done;
	}

	// Assigns to a property or an item which has a value.  Returns false if this must be done in the general way.
	static __forceinline bool Store(Variant &d, Val *v, int mode)
	{
		int old = d.symbol;
		if (v->sym == SYM_INTEGER || v->sym == SYM_FLOAT)
		{
			if (old == SYM_STRING)
				d.string.~String();
			else if (old == SYM_OBJECT)
			{
				auto o = d.object;
				d.n_int64 = v->i, d.symbol = (SymbolType)v->sym;
				o->Release();
				return true;
			}
			else if (old != SYM_INTEGER && old != SYM_FLOAT)
				return false;
			d.n_int64 = v->i, d.symbol = (SymbolType)v->sym;
			return true;
		}
		return StoreSlow(d, v, mode);
	}
	static bool StoreSlow(Variant &d, Val *v, int mode)
	{
		if (d.symbol != SYM_INTEGER && d.symbol != SYM_FLOAT && d.symbol != SYM_STRING && d.symbol != SYM_OBJECT)
			return false;
		if (v->sym == SYM_STRING)
		{
			IObject *o = d.symbol == SYM_OBJECT ? d.object : nullptr;
			Val copy;
			copy.own = 0;
			if (d.symbol == SYM_STRING && !v->own && v->s >= d.string.Value() && v->s <= d.string.Value() + d.string.Length()) // A part of the current value
			{
				copy = *v;
				rDup(v = &copy);
			}
			if (o)
				d.Minit();
			bool ok = d.Assign(v->s, v->len);
			if (copy.own)
				rFree(&copy);
			if (o)
				o->Release();
			return ok;
		}
		if (v->sym != SYM_OBJECT)
			return false;
		IObject *o = d.symbol == SYM_OBJECT ? d.object : nullptr;
		if (d.symbol == SYM_STRING)
			d.string.~String();
		d.object = (IObject *)v->o, d.symbol = SYM_OBJECT;
		if (v->own && (mode & mTEMP))
			v->own = 0;
		else
			d.object->AddRef();
		if (o)
			o->Release();
		return true;
	}

	// ---- for-loops over a Map
	static bool DefaultEnum(Map *m)
	{
		if (m->mBase != Map::sPrototype || m->mFields.Length())
			return false;
		auto f = Map::sPrototype->FindField(_T("__Enum"));
		auto method = f && f->symbol == SYM_DYNAMIC ? dynamic_cast<BuiltInMethod *>(f->prop->Method()) : nullptr;
		return method && method->mBIM == static_cast<ObjectMethod>(&Map::__Enum) && !method->HasOwnProps();
	}
	static UINT Count(Map *m) { return m->mCount; }
	static Variant &Item(Map *m, UINT i) { return m->mItem[i]; }
	static void Key(Map *m, UINT i, Val *v)
	{
		auto &key = m->mItem[i].key;
		v->sym = i < m->mKeyOffsetObject ? SYM_INTEGER : i < m->mKeyOffsetString ? SYM_OBJECT : SYM_STRING;
		if (v->sym == SYM_INTEGER)
			v->i = key.i;
		else if (v->sym == SYM_OBJECT)
			v->o = key.p;
		else
			v->s = key.s, v->len = (Z)_tcslen(key.s);
	}

	// ---- what compiled code calls

	static Object *Super() { return g->CurrentFunc->mClass->Base(); }

	static int Get(C *c, void **csp, void *ln, Val *out, Val *target, Val **p, int n, int mode) // target.name or target[p*]
	{
		CallSite *cs = (CallSite *)*csp;
		if (target->sym == SYM_OBJECT && Plain(target->o))
		{
			Site &own = Init(cs, *(Site *)csp[2]);
			Object *o = (Object *)target->o;
			Field *f;
			if (!(mode & mSUPER) && (f = Own(o, own)))
			{
				if (!n && (f->symbol == SYM_INTEGER || f->symbol == SYM_FLOAT || f->symbol == SYM_STRING || f->symbol == SYM_OBJECT))
				{
					FromItem(out, *f);
					return 1;
				}
			}
			else
			{
				Site &k = Find(c, own, mode & mSUPER ? Super() : o->mBase, IT_GET);
				if (k.prop)
					if (auto getter = k.prop->Getter())
						if (!n || !k.prop->NoParamGet)
						{
							SETLINE(c, ln);
							int r = Member(c, csp, ln, out, getter, k, target, p, n, cs->flags, mode);
							if (r >= 0)
								return r;
						}
			}
		}
		return Invoke(c, csp, ln, out, target, p, n, nullptr, mode, false);
	}

	// Only for an own property with a value, so that no script code is executed.
	static int GetOwn(C *c, void **csp, Val *out, Val *target)
	{
		if (target->sym != SYM_OBJECT || !Plain(target->o))
			return 0;
		Field *f = Own((Object *)target->o, Init((CallSite *)*csp, *(Site *)csp[2]));
		if (!f || f->symbol != SYM_INTEGER && f->symbol != SYM_FLOAT && f->symbol != SYM_STRING && f->symbol != SYM_OBJECT)
			return 0;
		FromItem(out, *f);
		return 1;
	}

	static int Set(C *c, void **csp, void *ln, Val *target, Val **p, int n, int mode) // target.name := p[0] or target[p[0], ...] := p[n - 1]
	{
		CallSite *cs = (CallSite *)*csp;
		if (target->sym == SYM_OBJECT && Plain(target->o))
		{
			Site &own = Init(cs, *(Site *)csp[2]);
			Object *o = (Object *)target->o;
			Field *f;
			if (!(mode & mSUPER) && (f = Own(o, own)))
			{
				if (n == 1 && Store(*f, p[0], mode))
					return 1;
			}
			else
			{
				Site &k = Find(c, own, mode & mSUPER ? Super() : o->mBase, IT_SET);
				IObject *setter;
				if (k.prop && (setter = k.prop->Setter()) && (n == 1 || !k.prop->NoParamSet) && n <= 8)
				{
					Val *q[8], r;
					q[0] = p[n - 1]; // The value comes first.
					for (int i = 1; i < n; ++i)
						q[i] = p[i - 1];
					r.own = 0;
					SETLINE(c, ln);
					int done = Member(c, csp, ln, &r, setter, k, target, q, n, cs->flags | EIF_UNSET_RETURN, mode);
					if (done >= 0)
					{
						if (done && r.own)
							rFree(&r);
						return done;
					}
				}
				else if (k.absent && n == 1 && !(mode & mSUPER) && !(cs->flags & IF_NO_NEW_PROPS) && !(o->mFlags & Object::CannotOwnProps)
					&& (p[0]->sym == SYM_INTEGER || p[0]->sym == SYM_FLOAT || p[0]->sym == SYM_STRING || p[0]->sym == SYM_OBJECT) && !HasOwnMeta(o))
				{
					UINT pos = 0;
					if (o->mFields.Length())
						o->FindField(k.name, pos);
					f = o->Insert(k.name, pos);
					if (!f)
						return Fail(c, MemoryError());
					own.idx = pos;
					f->n_int64 = 0, f->symbol = SYM_INTEGER; // Instead of an empty string
					Store(*f, p[0], mode);
					return 1;
				}
			}
		}
		return Invoke(c, csp, ln, nullptr, target, p, n, nullptr, mode, true);
	}

	// Calls a built-in function which has no properties of its own.
	static int BuiltIn(C *c, void **csp, void *ln, Val *out, Func *f, Val **p, int n, int flags, int mode)
	{
		TCHAR buf[MAX_NUMBER_SIZE];
		ResultToken r;
		r.InitResult(buf);
		SETLINE(c, ln);
		f->Call(r, (ExprTokenType **)p, n);
		SETLINE(c, ln);
		c->tick = ~*(volatile U4 *)(Z)0x7FFE0320; // See Invoke.
		auto result = r.Result();
		if (result == FAIL || result == EARLY_EXIT)
			return Fail(c, result);
		if (r.symbol == SYM_MISSING)
			return Missing(c, csp, out, r.unset_kind, flags, mode);
		Keep(out, r);
		return 1;
	}

	static int Call(C *c, void **csp, void *ln, Val *out, Val *target, Val **p, int n, int mode) // target.name(p*) or target(p*)
	{
		CallSite *cs = (CallSite *)*csp;
		if (target && target->sym == SYM_OBJECT)
		{
			Object *o = (Object *)target->o;
			if (Plain(o))
			{
				Site &own = Init(cs, *(Site *)csp[2]);
				Field *f = mode & mSUPER ? nullptr : Own(o, own);
				if (!f || f->symbol == SYM_DYNAMIC && f->prop->Method()) // Built-in classes have a method of their own.
				{
					Site &k = Find(c, own, mode & mSUPER ? Super() : f ? o : o->mBase, IT_CALL);
					if (k.prop)
						if (auto method = k.prop->Method())
						{
							SETLINE(c, ln);
							int r = !cs->member ? New(c, csp, ln, out, method, k, o, p, n) : -1;
							if (r < 0)
								r = Member(c, csp, ln, out, method, k, target, p, n, cs->flags, mode);
							if (r >= 0)
								return r;
						}
				}
			}
			else if (*(void **)o == sVtBuiltIn && !cs->member)
			{
				if (!o->HasOwnProps())
					return BuiltIn(c, csp, ln, out, (Func *)o, p, n, cs->flags, mode);
			}
			else if (!cs->member && *(void **)o == sVtUser && !o->HasOwnProps())
			{
				Site &k = *(Site *)csp[2];
				SETLINE(c, ln);
				int r = User(c, csp, ln, out, (UserFunc *)o, k, nullptr, p, n, cs->flags, mode);
				if (r >= 0)
					return r;
			}
		}
		return Invoke(c, csp, ln, out, target, p, n, nullptr, mode, false);
	}

	// Creates an instance of a class, like Object::NewInstance and CallInitNew.
	static int New(C *c, void **csp, void *ln, Val *out, IObject *method, Site &k, Object *cls, Val **p, int n)
	{
#ifdef NATIVE_V20 // Classes create their instances in another way.
		return -1;
#else
		if (k.func != method)
			Classify(k, method);
		if (k.kind != kNATIVE && k.kind != kNEW)
			return -1;
		auto ctor = (BuiltInFunc *)static_cast<Func *>(method);
		if (k.kind != kNEW)
		{
			auto b = dynamic_cast<BuiltInFunc *>(method);
			if (!b || b->mBIF != Object::NewInstance || b->mMinParams != 1 || !b->mIsVariadic)
				return -1;
			k.kind = kNEW;
			if (!k.init)
			{
				k.init = (Site *)calloc(2, sizeof(Site)), k.make = k.init + 1;
				k.init->name = _T("__Init"), k.make->name = _T("__New"), k.init->c0 = k.make->c0 = '_';
			}
		}
		for (int i = 0; i < n; ++i)
			if (p[i]->sym == SYM_VAR && VARREF_IS_WRITE(TOK(p[i]).var_usage))
				return -1;
		auto native = (Object *)ctor->mData;
		auto nsi = (Object::StructInfo *)(native + 1);
		Object *proto = nullptr;
		if (auto f = cls->FindField(_T("Prototype")))
			proto = f->symbol == SYM_OBJECT && Plain(f->object) ? (Object *)f->object : nullptr;
		if (!proto || *(void **)proto != c->vtObject)
			return -1;
		auto si = proto->CloseStructInfo();
		if (si->ctor != nsi->ctor || si->kind == Object::StructKind::Invalid || si->nested_object_size || si->size)
			return -1;
		if (k.proto != proto || k.pepoch != c->epoch)
		{
			for (auto that = proto; that; that = that->mBase)
				that->mFlags |= NativeWatched;
			k.finit = proto->GetMethod(_T("__Init")), k.fnew = proto->GetMethod(_T("__New"));
			k.proto = proto, k.pepoch = c->epoch;
			k.init->func = k.make->func = nullptr;
			if (auto b = dynamic_cast<BuiltInFunc *>(k.finit)) // Any.Prototype.__Init does nothing.
				if (b->mBIF == Any___Init)
					k.finit = nullptr;
		}
		if (!k.fnew && n)
			return -1;
		Val self, r;
		auto obj = Object::Create(proto, *si);
		self.o = obj, self.sym = SYM_OBJECT, self.own = 1; // It exists as long as this function.
		DEBUGGER_STACK_PUSH(ctor)
		int done = 1;
		auto epoch = c->epoch;
		IObject *init = k.finit, *make = k.fnew; // The following may use the same call site for another class.
		for (int i = 0; i < 2 && done; ++i)
		{
			if (i && epoch != c->epoch) // A prototype was changed by __Init.
				make = proto->GetMethod(_T("__New"));
			auto func = i ? make : init;
			if (!func)
				continue;
			r.own = 0;
			done = Member(c, csp, ln, &r, func, i ? *k.make : *k.init, &self, p, i ? n : 0, IT_CALL | EIF_UNSET_RETURN, 0);
			if (done < 0) // Not a function
			{
				ExprTokenType this_token(obj);
				TCHAR buf[MAX_NUMBER_SIZE];
				ResultToken t;
				t.InitResult(buf);
				auto result = obj->CallAsMethod(ExprTokenType(func), t, this_token, (ExprTokenType **)p, i ? n : 0);
				t.Free();
				done = result == FAIL || result == EARLY_EXIT ? Fail(c, result) : 1;
			}
			else if (!done)
				done = c->res == OK;
			else if (r.own)
				rFree(&r);
		}
		DEBUGGER_STACK_POP()
		if (!done)
		{
			obj->Release();
			return 0;
		}
		out->o = obj, out->sym = SYM_OBJECT, out->own = 1;
		return 1;
#endif
	}
};
