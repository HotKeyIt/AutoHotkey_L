# Builds the C++ compiler of Compile from the official source code of LLVM: Clang and its linker, only for x86 and x64, as one
# dll. Anybody can build the same one; besides LLVM it only contains ahkcc.cpp in this folder.
#
# usage: powershell -ExecutionPolicy Bypass -File build-clang.ps1 [-Dir folder] [-Source llvm-project-22.1.8.src.tar.xz] [-Out folder]
#                                                                 [-Type Release|MinSizeRel] [-Jobs n] [-ConfigureOnly]
#   -Dir      where the source and the build go (about 3 GB), by default the folder llvm beside the project
#   -Source   a copy of the source to use instead of downloading it (159 MB). Its hash is checked in both cases.
#   -Out      gets ahkcc.dll, clang.lzms (the dll compressed, which tools\build-compile.ps1 puts into Compile.exe) and the
#             license of LLVM; by default tools\clang of the project
# Needs Visual Studio with C++ and its CMake tools, and Python 3.8 or later. It takes about 20 minutes with 8 processors.
param([string]$Dir, [string]$Source, [string]$Out, [string]$Type = 'Release', [int]$Jobs = [Environment]::ProcessorCount, [switch]$ConfigureOnly)
$ErrorActionPreference = 'Stop'
$version = '22.1.8'
$name = "llvm-project-$version.src"
$url = "https://github.com/llvm/llvm-project/releases/download/llvmorg-$version/$name.tar.xz"
$hash = '922f1817a0df7b1489272d18134ee0087a8b068828f87ac63b9861b1a9965888' # shown at https://github.com/llvm/llvm-project/releases/tag/llvmorg-22.1.8
$root = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath("$PSScriptRoot\..\..\..")
if (-not $Dir) { $Dir = "$root\..\llvm" }
if (-not $Out) { $Out = "$root\tools\clang" }
$null = New-Item -ItemType Directory -Force "$Dir\download"; $Dir = (Resolve-Path $Dir).Path

if (-not (Test-Path "$Dir\src\llvm\CMakeLists.txt")) {
	if (-not $Source) {
		$Source = "$Dir\download\$name.tar.xz"
		if (-not (Test-Path $Source)) {
			[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
			Write-Host "Downloading $url (159 MB)"
			(New-Object Net.WebClient).DownloadFile($url, $Source)
		}
	}
	if ((Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash -ne $hash) { throw "$Source is not the official source: wrong SHA-256" }
	$null = New-Item -ItemType Directory -Force "$Dir\src"
	# Without the tests; tar can't create three symbolic links in llvm\utils, which aren't needed.
	& "$env:SystemRoot\System32\tar.exe" -xf $Source -C "$Dir\src" --strip-components=1 --exclude '*/test/*' --exclude '*/unittests/*' --exclude '*/benchmarks/*' `
		"$name/llvm" "$name/clang" "$name/lld" "$name/cmake" "$name/third-party" "$name/libunwind/include" "$name/LICENSE.TXT"
}

$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -prerelease -products * -property installationPath
cmd /c "`"$vs\VC\Auxiliary\Build\vcvars64.bat`" >nul && set" | ForEach-Object { if ($_ -match '^([^=]+)=(.*)$') { Set-Item "env:$($matches[1])" $matches[2] } }
$tools = "$vs\Common7\IDE\CommonExtensions\Microsoft\CMake"
$cmake = "$tools\CMake\bin\cmake.exe"; $ninja = "$tools\Ninja\ninja.exe"
$build = "$Dir\build-$Type"
$settings = @{
	CMAKE_BUILD_TYPE = $Type; CMAKE_MSVC_RUNTIME_LIBRARY = 'MultiThreaded'; CMAKE_MAKE_PROGRAM = $ninja
	LLVM_TARGETS_TO_BUILD = 'X86'; LLVM_ENABLE_PROJECTS = 'clang;lld'; LLVM_DEFAULT_TARGET_TRIPLE = 'x86_64-w64-windows-gnu'
	LLVM_EXTERNAL_PROJECTS = 'ahkcc'; LLVM_EXTERNAL_AHKCC_SOURCE_DIR = $PSScriptRoot
	# Without thread-local variables, so that the dll can be loaded from memory. It must only be used by one thread at a time.
	LLVM_ENABLE_THREADS = 'OFF'; CMAKE_CXX_FLAGS = '/DWIN32 /D_WINDOWS /EHsc /Zc:threadSafeInit-'
	CLANG_ENABLE_STATIC_ANALYZER = 'OFF'; CLANG_ENABLE_OBJC_REWRITER = 'OFF'
}
foreach ($off in 'LLVM_ENABLE_ZLIB', 'LLVM_ENABLE_ZSTD', 'LLVM_ENABLE_LIBXML2', 'LLVM_ENABLE_DIA_SDK', 'LLVM_ENABLE_PLUGINS', 'LLVM_ENABLE_BINDINGS', 'LLVM_ENABLE_BACKTRACES',
	'LLVM_ENABLE_ASSERTIONS', 'LLVM_INCLUDE_TESTS', 'LLVM_INCLUDE_BENCHMARKS', 'LLVM_INCLUDE_EXAMPLES', 'LLVM_INCLUDE_DOCS', 'LLVM_BUILD_TOOLS', 'LLVM_APPEND_VC_REV',
	'CLANG_INCLUDE_TESTS', 'CLANG_INCLUDE_DOCS', 'CLANG_BUILD_TOOLS', 'LLD_BUILD_TOOLS') { $settings[$off] = 'OFF' }
& $cmake -G Ninja -S "$Dir\src\llvm" -B $build ($settings.Keys | Sort-Object | ForEach-Object { "-D$_=$($settings[$_])" })
if ($LASTEXITCODE) { throw 'cmake failed' }
if ($ConfigureOnly) { return }
[Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal' # The PC stays usable, although all processors are used.
& $ninja -C $build -j $Jobs ahkcc
if ($LASTEXITCODE) { throw 'the build failed' }

# --- Compress it with the compression of Windows, which Compile.exe uses to unpack it.
Add-Type @'
using System; using System.IO; using System.Runtime.InteropServices;
public static class Lzms {
	[DllImport("cabinet", SetLastError = true)] static extern bool CreateCompressor(uint algorithm, IntPtr a, out IntPtr h);
	[DllImport("cabinet", SetLastError = true)] static extern bool SetCompressorInformation(IntPtr h, int what, ref uint value, UIntPtr size);
	[DllImport("cabinet", SetLastError = true)] static extern bool Compress(IntPtr h, byte[] data, UIntPtr size, byte[] result, UIntPtr capacity, out UIntPtr used);
	public static void Pack(string from, string to) {
		IntPtr h; UIntPtr used; uint block = 1 << 26; byte[] data = File.ReadAllBytes(from), result = new byte[data.Length];
		if (!CreateCompressor(5, IntPtr.Zero, out h) || !SetCompressorInformation(h, 1, ref block, (UIntPtr)4)
			|| !Compress(h, data, (UIntPtr)data.Length, result, (UIntPtr)result.Length, out used)) throw new System.ComponentModel.Win32Exception();
		Array.Resize(ref result, (int)used); File.WriteAllBytes(to, result);
	}
}
'@
$null = New-Item -ItemType Directory -Force $Out; $Out = (Resolve-Path $Out).Path
Copy-Item "$build\bin\ahkcc.dll" $Out
Copy-Item "$Dir\src\LICENSE.TXT" "$Out\LICENSE-LLVM.TXT"
[Lzms]::Pack("$Out\ahkcc.dll", "$Out\clang.lzms")
Get-ChildItem $Out | ForEach-Object { '{0}  {1:n1} MB' -f $_.FullName, ($_.Length / 1MB) }
