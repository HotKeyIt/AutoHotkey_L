# Compiles scripts to native modules, for tests\run.ps1 -Native and tests\native.ps1, which dot-source this file.
# NativeBuild takes jobs (objects with Exe and Script), and sets for each of them:
#   Module    the compiled module, or $null if something failed
#   Error     the stage which failed and its output, otherwise $null
#   Compiled, Interpreted   the number of functions; Reasons: one string per function left to the interpreter
# Modules are kept in %TEMP%\ahk-native-cache by the hash of the generated code and of everything else which
# decides the result, so that a repeated run only generates the code.
$NativeRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$NativeCompiler = Join-Path $NativeRoot 'Compiler\Native\Native.ahk'
$NativeCache = Join-Path ([IO.Path]::GetTempPath()) 'ahk-native-cache'

# TestProcess (a process on its own desktop, with its output in files, in a job object) is defined in process.cs.
if (-not ('TestProcess' -as [type])) {
	Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'process.cs')))
}

# 64 or 32, from the exe's header.
function ExeBits([string]$exe) {
	$s = New-Object IO.BinaryReader ([IO.File]::Open($exe, 'Open', 'Read', 'ReadWrite, Delete'))
	try {
		$s.BaseStream.Position = 0x3C; $s.BaseStream.Position = $s.ReadInt32() + 4
		if ($s.ReadUInt16() -eq 0x8664) { 64 } else { 32 }
	} finally { $s.Close() }
}

function ReadOutput([string]$file) {
	if (-not (Test-Path -LiteralPath $file)) { return '' }
	[IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)
}

# Runs processes, at most $parallel at the same time.  $start gets an item and returns a hashtable with Exe, Args, Dir
# and optionally Temp (the TEMP folder of the process) and TimeoutMs, or $null if there is nothing to run.  $finish gets
# the item and a result (Out, Err, Code, TimedOut, Ms) and returns the items to run next, if any (they are started first).
function RunPool($items, [int]$parallel, [int]$timeoutMs, [scriptblock]$start, [scriptblock]$finish) {
	$queue = [Collections.Generic.LinkedList[object]]::new()
	foreach ($i in $items) { $null = $queue.AddLast($i) }
	$running = [Collections.ArrayList]::new()
	$tmp = [IO.Path]::GetTempPath().TrimEnd('\')
	while ($queue.Count -or $running.Count) {
		while ($queue.Count -and $running.Count -lt $parallel) {
			$desktop = [TestProcess]::ReserveDesktop() # At most 8 on the PC, which are used again.
			if ($desktop -lt 0) { break }
			$i = $queue.First.Value; $queue.RemoveFirst()
			$c = & $start $i
			if (-not $c) { [TestProcess]::Release("desktop_$desktop"); continue }
			$id = "ahkn${PID}_$(($script:poolId = 1 + $script:poolId))"
			$temp = if ($c.Temp) { $c.Temp } else { $tmp }
			$r = @{ Item = $i; TimeoutMs = $(if ($c.TimeoutMs) { $c.TimeoutMs } else { $timeoutMs }); Out = "$tmp\$id.out"; Err = "$tmp\$id.err"; Clock = [Diagnostics.Stopwatch]::StartNew() }
			$r.Process = [TestProcess]::new($c.Exe, $c.Args, $c.Dir, $r.Out, $r.Err, $temp, $desktop, '0')
			$null = $running.Add($r)
		}
		foreach ($r in @($running)) {
			$timedOut = $r.Clock.ElapsedMilliseconds -gt $r.TimeoutMs
			if (-not $r.Process.HasExited -and -not $timedOut) { continue }
			$timedOut = -not $r.Process.HasExited; $code = $r.Process.ExitCode
			$r.Process.Close($timedOut)
			$result = @{ Out = ReadOutput $r.Out; Err = ReadOutput $r.Err; Code = $code; TimedOut = $timedOut; Ms = $r.Clock.ElapsedMilliseconds }
			Remove-Item -LiteralPath $r.Out, $r.Err -ErrorAction SilentlyContinue
			$running.Remove($r)
			$next = @(& $finish $r.Item $result | Where-Object { $_ })
			for ($k = $next.Count - 1; $k -ge 0; $k--) { $null = $queue.AddFirst($next[$k]) }
		}
		if ($running.Count -or $queue.Count) { Start-Sleep -Milliseconds 5 }
	}
}

function NativeHash([byte[]]$bytes) {
	$sha = [Security.Cryptography.SHA256]::Create()
	([BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-').Substring(0, 32)
}

# The hash of what is used for every module: the runtime header and the compiler script with its settings.
function NativeToolHash {
	$files = @(Get-ChildItem (Join-Path $NativeRoot 'source') -Recurse -Filter 'native_rt*.h' -ErrorAction SilentlyContinue) +
		@(Get-ChildItem (Join-Path (Split-Path $NativeCompiler -Parent) '*') -Include '*.ahk', '*.cpp', '*.h' -ErrorAction SilentlyContinue)
	NativeHash ([Text.Encoding]::UTF8.GetBytes((($files | Sort-Object FullName | ForEach-Object { NativeHash ([IO.File]::ReadAllBytes($_.FullName)) }) -join ',')))
}

# The steps of building one job, for RunPool.  $j.Stage is emit, then compile.
function NativeStart($j) {
	if (-not $j.Stage) {
		$j | Add-Member -Force -NotePropertyMembers @{ Stage = 'emit'; Module = $null; Error = $null; Compiled = 0; Interpreted = 0; Reasons = @() }
		if (-not $j.Cpp) { $j | Add-Member -Force Cpp (Join-Path $NativeCache ('tmp{0}_{1}.cpp' -f $PID, ($script:nativeId = 1 + $script:nativeId))) }
		Remove-Item -LiteralPath $j.Cpp -ErrorAction SilentlyContinue
	}
	if ($j.Stage -eq 'emit') {
		return @{ Exe = $j.Exe; Args = "/ErrorStdOut /EmitNative `"$($j.Cpp)`" `"$($j.Script)`""; Dir = Split-Path $j.Script -Parent }
	}
	@{ Exe = $j.Exe; Args = "/ErrorStdOut `"$NativeCompiler`" compile `"$($j.Cpp)`" `"$($j.Part)`" $($j.Bits)"; Dir = $NativeCache; TimeoutMs = 180000 }
}

# Returns the jobs which need another step.  When $j.Stage is done or failed, the job is finished.
function NativeFinish($j, $result) {
	$text = ($result.Out.TrimEnd() + "`n" + $result.Err.TrimEnd()).Trim()
	$why = if ($result.TimedOut) { 'timeout' } elseif ($result.Code) { 'exit code {0}' -f $result.Code }
	if ($j.Stage -eq 'emit') {
		if (-not $why -and -not (Test-Path -LiteralPath $j.Cpp)) { $why = 'no .cpp file' }
		if (-not $why -and $result.Out -notmatch '(?m)^native: (\d+) functions?, (\d+) interpreted') { $why = 'no "native:" line' }
		if ($why) { $j.Stage = 'failed'; $j.Error = "emit: $why`n$text"; return }
		$j.Compiled = [int]$matches[1]; $j.Interpreted = [int]$matches[2]
		$j.Reasons = @([regex]::Matches($result.Out, '(?m)^interpreted: .*?\((.*)\)\s*$') | ForEach-Object { $_.Groups[1].Value.Trim() })
		$bits = ExeBits $j.Exe
		$key = NativeHash ([Text.Encoding]::UTF8.GetBytes((NativeHash ([IO.File]::ReadAllBytes($j.Cpp))) + $script:nativeTools + $bits))
		$j | Add-Member -Force -NotePropertyMembers @{ Bits = $bits; Key = $key; Part = "$NativeCache\$key.$PID.dll"; Final = "$NativeCache\$key.dll" }
		if (Test-Path -LiteralPath $j.Final) {
			try { (Get-Item -LiteralPath $j.Final).LastWriteTime = Get-Date } catch {} # Keep it (see NativeInit).
			$j.Module = $j.Final; $j.Stage = 'done'; return
		}
		$j.Stage = 'compile'
		# The same code is only compiled once; the others wait for it.
		if ($script:nativeWaiting.ContainsKey($key)) { $script:nativeWaiting[$key] += $j; return }
		$script:nativeWaiting[$key] = @()
		return $j
	}
	if (-not $why -and -not (Test-Path -LiteralPath $j.Part)) { $why = 'no module' }
	if (-not $why) { Move-Item -LiteralPath $j.Part $j.Final -Force -ErrorAction SilentlyContinue }
	Remove-Item "$NativeCache\$($j.Key).$PID.*" -ErrorAction SilentlyContinue
	foreach ($w in @($j) + $script:nativeWaiting[$j.Key]) {
		if ($why) { $w.Stage = 'failed'; $w.Error = "compile: $why`n$text" } else { $w.Stage = 'done'; $w.Module = $w.Final }
	}
	$script:nativeWaiting.Remove($j.Key)
}

function NativeInit {
	$null = New-Item -ItemType Directory -Force $NativeCache
	Get-ChildItem $NativeCache | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays($(if ($_.Name -like 'tmp*') { -1 } else { -14 })) } | Remove-Item -ErrorAction SilentlyContinue
	$script:nativeTools = NativeToolHash; $script:nativeWaiting = @{}
}

function NativeBuild($jobs, [int]$parallel, [int]$timeoutMs = 30000) {
	NativeInit
	RunPool $jobs $parallel $timeoutMs { param($j) NativeStart $j } { param($j, $r) NativeFinish $j $r }
	foreach ($j in $jobs) { if ($j.Cpp -like "$NativeCache\tmp*") { Remove-Item -LiteralPath $j.Cpp -ErrorAction SilentlyContinue } }
}

# Prints the number of compiled functions and why the others are interpreted.  Each script is counted once per exe.
function NativeSummary($jobs, [int]$top = 12) {
	$c = ($jobs | Measure-Object Compiled -Sum).Sum; $i = ($jobs | Measure-Object Interpreted -Sum).Sum
	$percent = if ($c + $i) { '  ({0:0.0} % native)' -f (100 * $c / ($c + $i)) }
	Write-Host "functions: $c native, $i interpreted$percent"
	$jobs | ForEach-Object { $_.Reasons } | Where-Object { $_ } | Group-Object | Sort-Object Count -Descending | Select-Object -First $top |
		ForEach-Object { Write-Host ('  {0,5}  {1}' -f $_.Count, $_.Name) }
}
