# Runs the scripts in tests\native\cmp interpreted and compiled to native code, and compares their output and exit code.
#
# usage: powershell -File tests\native.ps1 [-Exe bin\AutoHotkey64.exe,bin\AutoHotkey32.exe] [-Filter name[,name]]
#                                          [-Dir dir] [-SelfCheck] [-NoLines] [-Show n] [-Out dir] [-Parallel n] [-TimeoutMs n]
#   -Dir        the folder with the scripts (*.ahk, except _*.ahk), by default tests\native\cmp.
#   -SelfCheck  run the scripts interpreted twice instead (needs no compiler): their output must not vary.
#   -Official   run the scripts with the unmodified official AutoHotkey (AutoHotkey64.exe and AutoHotkey32.exe in the main folder)
#               instead of interpreted by the same .exe.
#   -NoLines    ignore the parts of error lines after the message: "~function" (Error.What) and "@line" (Error.Line).
#   -Show       the number of different lines to print per script (default 10).
#   -Out        where the outputs and the generated .cpp files are kept, by default %TEMP%\ahk-native-cmp:
#               <name>.<bits>.interpreted.txt, <name>.<bits>.native.txt, <name>.<bits>.cpp
# A script starting with ";@skip-native <reason>" (in the first 5 lines) is skipped.
param(
	[string[]]$Exe = @('bin\AutoHotkey64.exe', 'bin\AutoHotkey32.exe'),
	[string[]]$Filter = @('*'),
	[string]$Dir = (Join-Path $PSScriptRoot 'native\cmp'),
	[switch]$SelfCheck,
	[switch]$Official,
	[switch]$NoLines,
	[int]$Show = 10,
	[string]$Out = (Join-Path ([IO.Path]::GetTempPath()) 'ahk-native-cmp'),
	[int]$Parallel = [Math]::Max(4, [Environment]::ProcessorCount),
	[int]$TimeoutMs = 15000
)
. (Join-Path $PSScriptRoot 'native\build.ps1')
$Exe = $Exe -split ','; $Filter = $Filter -split ','
$clock = [Diagnostics.Stopwatch]::StartNew()
$null = New-Item -ItemType Directory -Force $Out
$env:AHK_NATIVE_LOG = '1'
$failed = 0; $jobs = @()

$scripts = Get-ChildItem (Join-Path $Dir '*.ahk') | Where-Object { $n = $_.BaseName; $n -notlike '_*' -and ($Filter | Where-Object { $n -like $_ }) }
foreach ($e in $Exe) {
	$exePath = if ([IO.Path]::IsPathRooted($e)) { $e } else { Join-Path $NativeRoot $e }
	if (-not (Test-Path $exePath)) { Write-Host "missing $e (build first)"; $failed++; continue }
	$bits = ExeBits $exePath
	foreach ($s in $scripts) {
		$skip = Get-Content $s.FullName -TotalCount 5 -Encoding UTF8 | Where-Object { $_ -match '^;@skip-native\s*(.*)' } | Select-Object -First 1
		if ($skip -and -not $SelfCheck) { Write-Host ('SKIP  {0}  {1}  ({2})' -f $bits, $s.BaseName, ($skip -replace '^;@skip-native\s*')); continue }
		$jobs += [pscustomobject]@{ Exe = $exePath; Script = $s.FullName; Name = $s.BaseName; Label = "$bits  $($s.BaseName)"
			Base = Join-Path $Out "$($s.BaseName).$bits"; Cpp = Join-Path $Out "$($s.BaseName).$bits.cpp"; Runs = @{}; Stage = $null }
	}
}

function ExitText([uint32]$code) {
	if ($code -lt 0x10000) { return "$code" }
	$name = @{ 0xC0000374L = ' (heap corruption)'; 0xC0000005L = ' (access violation)'; 0xC00000FDL = ' (stack overflow)' }[[long]$code]
	'0x{0:X8}{1}' -f $code, $name
}

# Compares the two outputs of a job and prints the result.
function Report($j) {
	$a = $j.Runs.interpreted; $b = $j.Runs.native
	$problem = @()
	if ($j.Error) { $problem += $j.Error -split "`n" | Where-Object { $_.Trim() } | Select-Object -First ($Show + 1) }
	foreach ($k in 'interpreted', 'native') { if ($j.Runs[$k].TimedOut) { $problem += "$k`: timeout after $TimeoutMs ms" } }
	if ($a.Err.Trim()) { $problem += "interpreted: $($a.Err.Trim())" }
	if ($b) {
		$errText = $b.Err
		if (-not $SelfCheck) {
			# Once the script's module is bound, "does not match" comes from other scripts in the process (NewThread).
			if ($errText -match '(?m)^native: bound (\d+)') { $errText = $errText -replace '(?m)^native: (bound \d+|(reused|loops) \d+ of \d+|module does not match)\s*$' }
			else { $problem += 'native: the runtime did not report "bound"' }
		}
		if ($errText.Trim()) { $problem += "native: $($errText.Trim())" }
		if ($a.Code -ne $b.Code) { $problem += 'exit code: interpreted {0}, native {1}' -f (ExitText $a.Code), (ExitText $b.Code) }
		$x = $a.Out; $y = $b.Out
		if ($Official) { $y = $y.Replace('+native', '').Replace('\bin\AutoHotkey', '\AutoHotkey') } # The version and A_AhkPath
		if ($NoLines) { $x, $y = $x, $y | ForEach-Object { $_ -replace '(?m) ~[^\r\n]*? @\d+' } }
		if ($x -cne $y) {
			$x = @($x -split "`r?`n"); $y = @($y -split "`r?`n")
			$first = 0; while ($first -lt $x.Count -and $first -lt $y.Count -and $x[$first] -ceq $y[$first]) { $first++ }
			# At most 2000 lines, in case a loop doesn't end.
			$xl = @(if ($first -lt $x.Count) { $x[$first..([Math]::Min($x.Count, $first + 2000) - 1)] })
			$yl = @(if ($first -lt $y.Count) { $y[$first..([Math]::Min($y.Count, $first + 2000) - 1)] })
			$diff = if ($xl.Count -eq $yl.Count) { # Pairs of lines, the usual case.
				0..($xl.Count - 1) | Where-Object { $xl[$_] -cne $yl[$_] } | ForEach-Object { "  - $($xl[$_])"; "  + $($yl[$_])" }
			} else {
				Compare-Object @($xl) @($yl) -CaseSensitive -SyncWindow 50 | ForEach-Object { $(if ($_.SideIndicator -eq '<=') { '  - ' } else { '  + ' }) + $_.InputObject }
			}
			$diff = @($diff)
			$problem += "output differs from line $($first + 1) on; $($diff.Count) lines (- interpreted, + native), see $($j.Base).*.txt"
			$shown = @(0..2 | ForEach-Object { if ($first -ge 3 - $_) { "    $($x[$first - 3 + $_])" } }) # context
			$shown += if ($diff.Count) { $diff | Select-Object -First (2 * $Show) } else { '  (the same lines in another order)' }
			$problem += $shown | ForEach-Object { if ($_.Length -gt 300) { $_.Substring(0, 300) + '...' } else { $_ } }
		}
	}
	$counts = if (-not $SelfCheck -and -not $j.Error) { "  $($j.Compiled) native, $($j.Interpreted) interpreted" }
	Write-Host ('{0}  {1}{2}' -f $(if ($problem) { 'FAIL' } else { 'PASS' }), $j.Label, $counts)
	$problem | ForEach-Object { Write-Host "      $_" }
	if ($problem) { $script:failed++ }
}

# A work item is a job and what to run: interpreted, build (emit and compile) or native.
function Item($j, $kind) { [pscustomobject]@{ Job = $j; Kind = $kind } }
function Done($j) { if ($j.Runs.interpreted -and ($j.Runs.native -or $j.Error)) { Report $j } }
$start = {
	param($i)
	$j = $i.Job
	if ($i.Kind -eq 'build') { return NativeStart $j }
	$temp = Join-Path $Out "$([IO.Path]::GetFileName($j.Base)).$($i.Kind).tmp"
	Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
	$null = New-Item -ItemType Directory -Force $temp
	$module = if ($i.Kind -eq 'native' -and -not $SelfCheck) { "/Native `"$($j.Module)`" " }
	$exe = if ($Official -and $i.Kind -eq 'interpreted') { Join-Path $NativeRoot ([IO.Path]::GetFileName($j.Exe)) } else { $j.Exe }
	@{ Exe = $exe; Args = "/ErrorStdOut $module`"$($j.Script)`""; Dir = Split-Path $j.Script -Parent; Temp = $temp }
}
$finish = {
	param($i, $r)
	$j = $i.Job
	if ($i.Kind -ne 'build') {
		$j.Runs[$i.Kind] = $r
		[IO.File]::WriteAllText("$($j.Base).$($i.Kind).txt", $r.Out)
		Remove-Item -LiteralPath (Join-Path $Out "$([IO.Path]::GetFileName($j.Base)).$($i.Kind).tmp") -Recurse -Force -ErrorAction SilentlyContinue
		Done $j
		return
	}
	$waiting = $script:nativeWaiting[[string]$j.Key]
	if (NativeFinish $j $r) { return $i }
	foreach ($k in @($j) + @($waiting | Where-Object { $_ -and $_.Stage -ne 'compile' })) {
		if ($k.Stage -eq 'done') { Item $k 'native' } elseif ($k.Stage -eq 'failed') { $null = Done $k }
	}
}
NativeInit
$items = foreach ($j in $jobs) { Item $j 'interpreted'; if ($SelfCheck) { Item $j 'native' } else { Item $j 'build' } }
RunPool $items $Parallel ([Math]::Max($TimeoutMs, 15000)) $start $finish

Write-Host ''
if (-not $SelfCheck) { NativeSummary $jobs }
Write-Host ('total: {0} failed of {1}  ({2:0} s)' -f $failed, $jobs.Count, $clock.Elapsed.TotalSeconds)
exit $failed
