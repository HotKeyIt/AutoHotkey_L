# Builds AutoHotkey with native code (bin\AutoHotkey64.exe and AutoHotkey32.exe) and the program Compile (Compile\Compile.exe).
#   powershell -File tools\build.ps1 [-Platform x64,Win32] [-NoCompile]
# Compile.exe contains the C++ compiler tools\clang\clang.lzms, see Compiler\Native\clang\build-clang.ps1.
param([string[]]$Platform = @('x64', 'Win32'), [switch]$NoCompile)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$Platform = $Platform -split ','
$msbuild = Get-ChildItem "$env:ProgramFiles\Microsoft Visual Studio\*\*\MSBuild\Current\Bin\amd64\MSBuild.exe" | Select-Object -Last 1
if (-not $msbuild) { throw 'MSBuild.exe not found' }
# The version is that of the official AutoHotkey, marked as another build.
$version = '2.0.36'
foreach ($p in $Platform) {
	& $msbuild.FullName "$root\AutoHotkeyx.sln" /m /nologo /v:minimal /p:Configuration=Release /p:Platform=$p "/p:RawAhkVersion=$version+native" "/p:AhkVersionN=$($version -replace '\.', '%2C')%2C0" /p:PreferredUILang=en-US
	if ($LASTEXITCODE) { throw "The $p build failed" }
}
if ($NoCompile) { return }
$ahk = "$root\bin\AutoHotkey64.exe"; $out = "$root\Compile\Compile.exe"
$log = [IO.Path]::GetTempFileName()
$p = Start-Process $ahk -ArgumentList '/ErrorStdOut', "`"$root\Compile\Compile.ahk`"", '/in', "`"$root\Compile\Compile.ahk`"", '/out', "`"$out`"", '/base', "`"$ahk`"", '/native', '1', '/silent' -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$null = $p.Handle; $p.WaitForExit()
Get-Content $log, "$log.err"; Remove-Item $log, "$log.err"
if ($p.ExitCode) { throw "Compile.exe could not be built (exit code $($p.ExitCode))" }
