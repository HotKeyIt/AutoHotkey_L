# Native code for official AutoHotkey v2.0.36

The official source (tag v2.0.36, commit 3bad144) with what is needed to run script functions as machine code, and the program Compile. It comes from
AutoHotkey_H's branch `ahkdll-2.0-native`, but contains nothing else of AutoHotkey_H. How to use it: `docs/Compile.htm`.

- `AutoHotkey64.exe`, `AutoHotkey32.exe`, `AutoHotkey.chm`, `UX`: the unmodified official release, which the tests use for comparison.
- `tools\build.ps1` builds `bin\AutoHotkey64.exe`, `bin\AutoHotkey32.exe` (version `2.0.36+native`) and `Compile\Compile.exe`.
- `tests\native.ps1 [-Official]` runs the scripts in `tests\native\cmp` interpreted (or by the official .exe) and as native code and compares the output.

## Changes of the interpreter

Marked with "native code" in the source.
- `native.cpp`, `native_fast.h`, `native_rt.h`: run the compiled code; `native_gen.cpp`: translates a script to C++ (`/EmitNative file`); `qmath.h`: exact
  Exp, Ln and so on. They are almost the same as in AutoHotkey_H; `native_official.h` has the differences and `NATIVE_OFFICIAL` marks what is left out
  (scripts for other threads, since the official version has none).
- Hooks: `UserFunc::mNative` (called by `UserFunc::Call`), `Script::NativeOf` for the code outside of functions, `ACT_NATIVE`, `NativeWatched` for objects
  whose methods are cached, `UDFCallInfo::self`.
- `ACT_NATIVE` must not be put between `ACT_ASSIGNEXPR` and `ACT_EXPRESSION` in `Line::ExecUntil`, where execution falls through.
- `g_ManyThreads` is false until ObjPtr or ObjPtrAddRef is used: reference counts aren't changed by slow interlocked operations in native code until then.
- Native code relies on the fixes of the interpreter in the branch `fixes-v2.0.36` (values which a Switch or Finally leaked), and uses its faster functions (`QuickNumber`,
  `RoundToText`, `StrCaseAscii`). `tests\native.ps1 -Official` therefore shows two scripts which differ from v2.0.36, `intrinsics` and `fuzz_finds`: StrSplit with a number as delimiter, and a
  return value which Finally discards.
- Known difference: text which is a number too small for a float, such as "3.9e-566", is false in a variable but true as the result of an expression. In native code it is always true.

## Compile

Like AutoHotkey_H's `Compile`, without compression, encryption and the options for dynamic code. Official AutoHotkey can't load a dll from memory, therefore the
C++ compiler is unpacked into the temporary folder of the compilation (`Clang.Load` in `Compiler\Native\NativeLib.ahk`).
`tools\clang` (not in git) comes from `Compiler\Native\clang\build-clang.ps1`.
