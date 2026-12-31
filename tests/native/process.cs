// Runs a process on a desktop of its own, with its output in files, in a job object.  From AutoHotkey_H's tests\run.ps1.
using System;
using System.Collections;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Microsoft.Win32.SafeHandles;
public class TestProcess {
	[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct STARTUPINFO {
		public int cb; public string r1, desktop, title; public int x, y, cx, cy, cxc, cyc, fill, flags; public short show, r2; public IntPtr r3, hIn, hOut, hErr; }
	[StructLayout(LayoutKind.Sequential)] struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int pid, tid; }
	[StructLayout(LayoutKind.Sequential)] struct LIMITS {
		public long a, b; public uint flags; public UIntPtr c, d; public uint e; public UIntPtr f; public uint g, h; public ulong i1, i2, i3, i4, i5, i6; public UIntPtr j, k, l, m; }
	[DllImport("user32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateDesktop(string name, IntPtr dev, IntPtr mode, int flags, uint access, IntPtr sa);
	[DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateProcess(string app, StringBuilder cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags, string env, string dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
	[DllImport("kernel32", SetLastError = true)] static extern IntPtr CreateJobObject(IntPtr sa, string name);
	[DllImport("kernel32", SetLastError = true)] static extern bool SetInformationJobObject(IntPtr job, int cls, ref LIMITS info, int size);
	[DllImport("kernel32", SetLastError = true)] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
	[DllImport("kernel32")] static extern bool TerminateJobObject(IntPtr job, uint code);
	[DllImport("kernel32")] static extern uint ResumeThread(IntPtr h);
	[DllImport("kernel32")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
	[DllImport("kernel32")] static extern bool GetExitCodeProcess(IntPtr h, out uint code);
	[DllImport("kernel32")] static extern bool TerminateProcess(IntPtr h, uint code);
	[DllImport("kernel32")] static extern bool CloseHandle(IntPtr h);
	[DllImport("kernel32")] static extern bool SetHandleInformation(SafeFileHandle h, int mask, int flags);
	[DllImport("kernel32")] static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
	[DllImport("kernel32")] static extern IntPtr GetCurrentProcess();
	[DllImport("advapi32")] static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);
	[DllImport("advapi32")] static extern bool GetTokenInformation(IntPtr token, int cls, out int info, int size, out int needed);
	[DllImport("user32")] static extern IntPtr GetForegroundWindow();
	[DllImport("user32")] static extern int GetWindowThreadProcessId(IntPtr hwnd, out int pid);
	static bool Elevated(IntPtr process) {
		IntPtr token; int elevated = 1, n;
		if (process == IntPtr.Zero || !OpenProcessToken(process, 8, out token)) return true;
		if (!GetTokenInformation(token, 20, out elevated, 4, out n)) elevated = 1;
		CloseHandle(token);
		return elevated != 0;
	}
	// While a window of a program run as administrator is active, Windows ignores input sent by other programs and
	// doesn't pass input to their keyboard and mouse hooks.
	public static bool InputBlocked() {
		int pid;
		if (GetWindowThreadProcessId(GetForegroundWindow(), out pid) == 0 || Elevated(GetCurrentProcess())) return false;
		IntPtr h = OpenProcess(0x1000, false, pid);
		bool blocked = Elevated(h);
		if (h != IntPtr.Zero) CloseHandle(h);
		return blocked;
	}
	[StructLayout(LayoutKind.Sequential)] struct LASTINPUT { public int size, time; }
	[DllImport("user32")] static extern bool GetLastInputInfo(ref LASTINPUT info);
	// Milliseconds since the last keyboard or mouse input, including input sent by programs.
	public static uint InputAge() { var i = new LASTINPUT(); i.size = 8; GetLastInputInfo(ref i); return unchecked((uint)(Environment.TickCount - i.time)); }
	[DllImport("kernel32")] static extern bool QueryInformationJobObject(IntPtr job, int cls, int[] info, int size, IntPtr returned);
	// What only one test on the PC may use at a time is reserved with a mutex, which Windows releases if this process is ended.
	static readonly Dictionary<string, Mutex> reserved = new Dictionary<string, Mutex>();
	static readonly HashSet<string> mine = new HashSet<string>();
	// Returns false if this or another run uses it.
	public static bool Reserve(string name) {
		if (mine.Contains(name)) return false; // The mutex itself would let the same thread have it twice.
		Mutex m; bool ok;
		if (!reserved.TryGetValue(name, out m)) reserved[name] = m = new Mutex(false, "ahktest_" + name);
		try { ok = m.WaitOne(0); } catch (AbandonedMutexException) { ok = true; }
		if (ok) mine.Add(name);
		return ok;
	}
	public static bool Reserved(string name) { return mine.Contains(name); }
	public static void Release(string name) { if (mine.Remove(name)) reserved[name].ReleaseMutex(); }
	const int DesktopCount = 8;
	static readonly IntPtr[] desktops = new IntPtr[DesktopCount];
	// Returns the number of a free hidden desktop, which is reserved until Close(), or -1.
	public static int ReserveDesktop() {
		for (int i = 0; i < DesktopCount; ++i) if (Reserve("desktop_" + i)) return i;
		return -1;
	}
	int slot;
	IntPtr process, job, desktop;
	public TestProcess(string exe, string args, string dir, string outFile, string errFile, string temp, int desktopNumber, string userIdle) {
		var si = new STARTUPINFO(); si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
		slot = desktopNumber; // -1: the visible desktop
		if (slot >= 0) {
			string desktopName = "ahktest_" + slot; // Opens it if another run has created it.  The handle is kept until this process ends.
			if (desktops[slot] == IntPtr.Zero) desktops[slot] = CreateDesktop(desktopName, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero); // GENERIC_ALL
			desktop = desktops[slot];
			if (desktop == IntPtr.Zero) throw new Win32Exception();
			si.desktop = "WinSta0\\" + desktopName;
		}
		var vars = new SortedDictionary<string, string>(StringComparer.OrdinalIgnoreCase);
		foreach (DictionaryEntry e in Environment.GetEnvironmentVariables()) vars[(string)e.Key] = (string)e.Value;
		vars["TEMP"] = vars["TMP"] = temp;
		vars["AHKTEST_USER_IDLE"] = userIdle;
		var env = new StringBuilder();
		foreach (var v in vars) env.Append(v.Key).Append('=').Append(v.Value).Append('\0');
		env.Append('\0');
		job = CreateJobObject(IntPtr.Zero, null);
		var limits = new LIMITS(); limits.flags = 0x2000; // JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
		SetInformationJobObject(job, 9, ref limits, Marshal.SizeOf(typeof(LIMITS)));
		using (var o = new FileStream(outFile, FileMode.Create, FileAccess.Write, FileShare.ReadWrite | FileShare.Delete))
		using (var e = new FileStream(errFile, FileMode.Create, FileAccess.Write, FileShare.ReadWrite | FileShare.Delete)) {
			SetHandleInformation(o.SafeFileHandle, 1, 1); SetHandleInformation(e.SafeFileHandle, 1, 1);
			si.flags = 0x100; si.hOut = o.SafeFileHandle.DangerousGetHandle(); si.hErr = e.SafeFileHandle.DangerousGetHandle();
			PROCESS_INFORMATION pi;
			// CREATE_SUSPENDED | CREATE_UNICODE_ENVIRONMENT, and BELOW_NORMAL_PRIORITY_CLASS on a hidden desktop, so that
			// the tests which send input (and the user) aren't slowed down by the others.
			uint flags = 0x404u | (desktop != IntPtr.Zero ? 0x4000u : 0);
			if (!CreateProcess(exe, new StringBuilder("\"" + exe + "\" " + args), IntPtr.Zero, IntPtr.Zero, true, flags, env.ToString(), dir, ref si, out pi)) throw new Win32Exception();
			AssignProcessToJobObject(job, pi.hProcess);
			ResumeThread(pi.hThread); CloseHandle(pi.hThread); process = pi.hProcess;
		}
	}
	public bool HasExited { get { return WaitForSingleObject(process, 0) == 0; } }
	public uint ExitCode { get { uint c; GetExitCodeProcess(process, out c); return c; } }
	public void Close(bool kill) {
		if (kill) TerminateProcess(process, 1);
		TerminateJobObject(job, 1); WaitForSingleObject(process, 2000);
		// The next test on this desktop must not see windows of this one: wait until its other processes have ended, too.
		var info = new int[12]; // JOBOBJECT_BASIC_ACCOUNTING_INFORMATION; [10]: ActiveProcesses
		for (int i = 0; i < 200 && QueryInformationJobObject(job, 1, info, 48, IntPtr.Zero) && info[10] > 0; ++i) Thread.Sleep(10);
		CloseHandle(job); CloseHandle(process);
		if (slot >= 0) Release("desktop_" + slot);
	}
}
