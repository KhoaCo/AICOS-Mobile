<#
.SYNOPSIS
  Builds the AICOS Windows desktop app (Cashier + Barista) and assembles a self-contained bundle folder.

.DESCRIPTION
  1. flutter build windows --release -t lib/main_desktop.dart (with the dart-defines you choose).
  2. Copies the whole Release output (exe, flutter_windows.dll, data/) into dist/aicos-counter-<version>[-demo]/.
  3. Adds the Visual C++ runtime DLLs next to the exe (app-local deployment from the Visual Studio redist folder), so the folder does not
     depend on a Visual C++ Redistributable being installed on the target machine.
  4. Checks the dependencies of the exe and flutter_windows.dll with dumpbin: every DLL must be in the bundle or be a Windows system DLL.
  5. Writes SHA256SUMS.txt and README-BUNDLE.txt, and (with -Zip) a .zip next to the folder.
  6. Runs the bundle from a temporary copy with a minimal environment (no Flutter, Dart or Visual Studio on PATH) and checks that the window
     opens and stays alive for a few seconds.

  It does NOT sign the binaries, build an installer, publish anything or touch any server. A pass here is not a test on a clean machine.

.EXAMPLE
  .\scripts\Build-WindowsBundle.ps1 -Demo
  .\scripts\Build-WindowsBundle.ps1 -Gateway http://counter-server:8081 -Zip
#>
[CmdletBinding()]
param(
  [string]$OutDir = '',
  [string]$Gateway = '',
  [switch]$Demo,
  [switch]$EnablePayments,
  [switch]$Zip,
  [switch]$SkipBuild,
  [int]$SmokeSeconds = 6
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location $root
if (-not $OutDir) { $OutDir = Join-Path $root 'dist' }

function Step($text) { Write-Host "== $text" -ForegroundColor Cyan }
function Fail($text) { Write-Host "FAIL: $text" -ForegroundColor Red; exit 1 }

# ---- version ----
$versionLine = Select-String -Path (Join-Path $root 'pubspec.yaml') -Pattern '^version:\s*(\S+)' | Select-Object -First 1
if (-not $versionLine) { Fail 'pubspec.yaml has no version.' }
$version = $versionLine.Matches[0].Groups[1].Value -replace '\+', '-'
$name = "aicos-counter-$version" + $(if ($Demo) { '-demo' } else { '' })

# ---- build ----
$defines = @()
if ($Demo) { $defines += '--dart-define=AICOS_MAIN_API=false' }
elseif ($Gateway) { $defines += "--dart-define=AICOS_MAIN_BASE_URL=$Gateway" }
if ($EnablePayments) { $defines += '--dart-define=AICOS_DESKTOP_PAYMENTS=true' }
$release = Join-Path $root 'build\windows\x64\runner\Release'
if (-not $SkipBuild) {
  Step "flutter build windows --release $($defines -join ' ')"
  & flutter build windows --release -t lib/main_desktop.dart @defines
  if ($LASTEXITCODE -ne 0) { Fail "flutter build failed (exit $LASTEXITCODE)." }
}
if (-not (Test-Path (Join-Path $release 'aicos_mobile.exe'))) { Fail "No build output in $release." }

# ---- assemble ----
Step "Assembling $name"
$dest = Join-Path $OutDir $name
if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item (Join-Path $release '*') $dest -Recurse

# Visual C++ runtime, app-local (these three are the redistributable files the Flutter Windows runner needs).
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path $vswhere)) { Fail 'vswhere not found: Visual Studio is needed to take the C++ runtime DLLs from.' }
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { Fail 'No Visual Studio with the C++ tools.' }
$crtDir = Get-ChildItem (Join-Path $vs 'VC\Redist\MSVC') -Directory -Recurse -Filter 'Microsoft.VC*.CRT' |
  Where-Object { $_.FullName -match '\\x64\\' } | Sort-Object FullName | Select-Object -Last 1
if (-not $crtDir) { Fail 'The Visual C++ redist folder (Microsoft.VC*.CRT, x64) was not found.' }
foreach ($dll in 'vcruntime140.dll', 'vcruntime140_1.dll', 'msvcp140.dll') {
  $file = Join-Path $crtDir.FullName $dll
  if (-not (Test-Path $file)) { Fail "$dll is missing from $($crtDir.FullName)." }
  Copy-Item $file $dest -Force
}
Write-Host "C++ runtime from $($crtDir.FullName)"

# ---- dependency check ----
Step 'Checking DLL dependencies'
$dumpbin = Get-ChildItem (Join-Path $vs 'VC\Tools\MSVC') -Directory | Sort-Object Name | Select-Object -Last 1 |
  ForEach-Object { Join-Path $_.FullName 'bin\Hostx64\x64\dumpbin.exe' }
if (-not $dumpbin -or -not (Test-Path $dumpbin)) { Fail 'dumpbin.exe not found.' }
$system = Join-Path $env:WINDIR 'System32'
$missing = @()
foreach ($binary in 'aicos_mobile.exe', 'flutter_windows.dll') {
  $deps = & $dumpbin /dependents (Join-Path $dest $binary) |
    Where-Object { $_ -match '^\s+\S+\.dll\s*$' } | ForEach-Object { $_.Trim() }
  foreach ($dep in $deps) {
    $inBundle = Test-Path (Join-Path $dest $dep)
    $isSystem = ($dep -like 'api-ms-win-*') -or (Test-Path (Join-Path $system $dep))
    $where = if ($inBundle) { 'bundle' } elseif ($isSystem) { 'system' } else { 'MISSING' }
    Write-Host ("  {0,-22} {1,-26} {2}" -f $binary, $dep, $where)
    if ($where -eq 'MISSING') { $missing += "$binary -> $dep" }
  }
}
if ($missing.Count -gt 0) { Fail "Unresolved dependencies: $($missing -join '; ')" }

# ---- manifest and readme ----
Step 'Writing SHA256SUMS.txt and README-BUNDLE.txt'
Get-ChildItem $dest -Recurse -File | Sort-Object FullName | ForEach-Object {
  $relative = $_.FullName.Substring($dest.Length + 1)
  '{0}  {1}' -f (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower(), $relative
} | Set-Content (Join-Path $dest 'SHA256SUMS.txt') -Encoding ASCII
$mode = if ($Demo) { 'DEMO (sample data, no server)' } elseif ($Gateway) { "Server mode, gateway $Gateway" } else { 'Server mode, default gateway http://127.0.0.1:8081' }
$readme = @"
AICOS Counter (Windows) $version
Mode: $mode
Payments / cashier shifts on this build: $(if ($EnablePayments) { 'ENABLED' } else { 'OFF (turned on only by a build flag)' })

Run: double-click aicos_mobile.exe. Keep the whole folder together (the DLLs and data/ are required).
The gateway URL is fixed at build time (--dart-define=AICOS_MAIN_BASE_URL=...). localhost works only when the Backend runs on the same PC.

Files this app writes: %LOCALAPPDATA%\AICOS\desktop\pending-commands.json (requests without an answer, so a restart can settle them).
It holds no password and no token. Do not delete it while a payment, order or shift request is unresolved.

Printing: this build has no printer adapter. Receipts can be previewed and copied as HTML; kitchen slips and labels are requested through the Backend.
This bundle is not signed and is not an installer. SHA256SUMS.txt lists every file.
"@
Set-Content (Join-Path $dest 'README-BUNDLE.txt') -Value $readme -Encoding ASCII

# ---- clean-room smoke run ----
Step "Smoke run from a temporary copy with a minimal environment ($SmokeSeconds s)"
$temp = Join-Path ([IO.Path]::GetTempPath()) ("aicos-bundle-smoke-" + [guid]::NewGuid().ToString('N'))
Copy-Item $dest $temp -Recurse
try {
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = Join-Path $temp 'aicos_mobile.exe'
  $psi.WorkingDirectory = $temp
  $psi.UseShellExecute = $false
  $psi.EnvironmentVariables.Clear()
  $psi.EnvironmentVariables['PATH'] = "$env:WINDIR\System32;$env:WINDIR"
  foreach ($key in 'SystemRoot', 'windir', 'TEMP', 'TMP', 'LOCALAPPDATA', 'APPDATA', 'USERPROFILE', 'ProgramData', 'COMPUTERNAME', 'USERNAME') {
    $value = [Environment]::GetEnvironmentVariable($key)
    if ($value) { $psi.EnvironmentVariables[$key] = $value }
  }
  $process = [System.Diagnostics.Process]::Start($psi)
  Start-Sleep -Seconds $SmokeSeconds
  $process.Refresh()
  $alive = -not $process.HasExited
  $title = $process.MainWindowTitle
  if ($alive) { $process.Kill(); $process.WaitForExit(5000) | Out-Null }
  if (-not $alive) { Fail "The app exited within $SmokeSeconds s (exit code $($process.ExitCode))." }
  Write-Host "Window title: $title"
} finally {
  Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($Zip) {
  Step 'Zipping'
  $zipPath = Join-Path $OutDir "$name.zip"
  if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
  Compress-Archive -Path $dest -DestinationPath $zipPath
  Write-Host "Zip: $zipPath ($([math]::Round((Get-Item $zipPath).Length / 1MB, 1)) MB)"
}

$size = (Get-ChildItem $dest -Recurse -File | Measure-Object Length -Sum).Sum / 1MB
Write-Host ("PASS: {0} ({1:N1} MB) at {2}" -f $name, $size, $dest) -ForegroundColor Green
