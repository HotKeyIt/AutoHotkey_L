#pragma once
// ahkdll: Names of AutoHotkey v2.1 which the files for native code use (native*.cpp, native_fast.h, frozen.cpp), with the behaviour of
// v2.0, so that these files are the same in both versions.  Included by defines.h; members of classes are marked with "native_v20.h".
#define NATIVE_V20

// v2.0 has no result which is unset: a function without a return value returns an empty string.
enum class UnsetKind { Blank, Unset };
#define EIF_UNSET_RETURN 0
#define EIF_UNSET_PROP 0
#define IF_NO_NEW_PROPS 0
#define ERR_RETURNED_UNSET _T("No value was returned.") // Never used

// Things which don't exist: these values don't occur in a script.
#define SYM_MAYBE ((SymbolType)250)
#define SYM_TYPED_FIELD ((SymbolType)251)
#define VARREF_LVALUE_MAYBE ((VarRefUsageType)100)
#define ACT_END_MODULE ACT_EXIT // At the end of the main script

// v2.0 waits like this in Pause().
#define MsgWaitUnpause() while (::g->IsPaused && !g_ThreadExiting) MsgSleep(INTERVAL_UNSPECIFIED)

// v2.0's built-in variables need the default type of the result, and don't add a reference to an object.
#define NATIVE_GETVIRTUAL(v, r) (v)->GetValue(r)
