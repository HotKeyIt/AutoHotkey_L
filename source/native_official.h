#pragma once
// Native code in official AutoHotkey v2.0, without AutoHotkey_H.  Included by native*.cpp after all other files, so that these files are
// almost the same as those of AutoHotkey_H; differences are marked with NATIVE_OFFICIAL.
#define NATIVE_OFFICIAL

// Pointers in AutoHotkey_H, since each script thread has its own.  A macro isn't expanded inside itself.
#define g_script (&g_script)
#define g_Debugger (&g_Debugger)

static const bool g_ThreadExiting = false; // There is only one script thread.
