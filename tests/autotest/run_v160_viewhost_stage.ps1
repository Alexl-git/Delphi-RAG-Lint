<#
  run_v160_viewhost_stage.ps1 -- v160 VIEWHOST (G77 plan S2 item 5): the viewer host ships.
    S1  stage-engine.ps1, run as a real build runs it (fake repo, no -ToolsSourceDir), copies a freshly built
        src\tools\view-host\Win64\<Config>\drag-lint-view.exe AND third_party\webview2\x64\WebView2Loader.dll
        beside the deployed drag-lint.exe
    S2  a NEWER deployed drag-lint-view.exe is not downgraded (control: the rule is "newer only", as for the tools)
    S3  installer\drag-lint.iss ships drag-lint-view.exe and WebView2Loader.dll to {app}\bin, core component
    S4  installer\Build-Installer.ps1 requires both files before ISCC runs and checks drag-lint-view.exe's C runtime
    S5  the loader in the repo is the x64 PE named in third_party\webview2\README.txt (size + SHA-256)
    S6  installer\licenses\WebView2-LICENSE.txt exists (the .iss ships licenses\*.txt)
    S7  build\build_view_host.bat builds drag-lint-view.dproj Win64
  Usage: pwsh -File run_v160_viewhost_stage.ps1 [-Repo <root>] [-Work <dir>]   Exit 0 = pass, 1 = fail.
#>
[CmdletBinding()]
param([string] $Repo = '', [string] $Work = '')
if (-not $Repo) { $Repo = Join-Path $PSScriptRoot '..\..' }
$Repo = (Resolve-Path $Repo).Path
$script:fail = 0; $script:pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  PASS  $Name"; $script:pass++ } else { Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red; $script:fail++ }
}
$ownWork = -not $Work   # removed at the end when this run made it
if (-not $Work) { $Work = Join-Path ([IO.Path]::GetTempPath()) ('dl-viewstage-' + [guid]::NewGuid().ToString('N')) }
[void](New-Item -ItemType Directory -Force -Path $Work)
$fake = Join-Path $Work 'fakerepo'
try {
[void](New-Item -ItemType Directory -Force -Path "$fake\build", "$fake\src\cli\Win64\Debug", "$fake\src\tools\view-host\Win64\Debug",
  "$fake\third_party\webview2\x64", "$fake\dep", "$fake\dep2")
Copy-Item (Join-Path $Repo 'build\stage-engine.ps1') "$fake\build\"
[IO.File]::WriteAllText("$fake\src\cli\Win64\Debug\drag-lint.exe", 'NEW')   # exe-freshness: absent
[IO.File]::WriteAllText("$fake\src\tools\view-host\Win64\Debug\drag-lint-view.exe", 'VIEWNEW')
[IO.File]::WriteAllText("$fake\third_party\webview2\x64\WebView2Loader.dll", 'LOADER')
function Stage([string]$Dep) {
  [IO.File]::WriteAllText("$Dep\drag-lint.exe", 'OLD')   # exe-freshness: absent
  $null = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File "$fake\build\stage-engine.ps1" -FreshExe "$fake\src\cli\Win64\Debug\drag-lint.exe" -Target "$Dep\drag-lint.exe" 2>&1 | ForEach-Object { "$_" } }   # exe-freshness: absent
  return $LASTEXITCODE
}
$code = Stage "$fake\dep"
$v = "$fake\dep\drag-lint-view.exe"; $l = "$fake\dep\WebView2Loader.dll"
Check 'S1 stage-engine exit 0' ($code -eq 0) "code=$code"
Check 'S1 drag-lint-view.exe staged beside drag-lint.exe' ((Test-Path $v) -and ([IO.File]::ReadAllText($v) -eq 'VIEWNEW'))
Check 'S1 WebView2Loader.dll staged beside drag-lint.exe' ((Test-Path $l) -and ([IO.File]::ReadAllText($l) -eq 'LOADER'))
[IO.File]::WriteAllText("$fake\dep2\drag-lint-view.exe", 'VIEWOLDBUTNEWER')
(Get-Item "$fake\dep2\drag-lint-view.exe").LastWriteTimeUtc = (Get-Date).AddDays(5)
$null = Stage "$fake\dep2"
Check 'S2 a newer deployed drag-lint-view.exe is not downgraded' ([IO.File]::ReadAllText("$fake\dep2\drag-lint-view.exe") -eq 'VIEWOLDBUTNEWER')

$iss = [IO.File]::ReadAllText((Join-Path $Repo 'installer\drag-lint.iss'))
Check 'S3 drag-lint.iss ships drag-lint-view.exe to {app}\bin (core)' ($iss -match '(?m)^Source: "\{#EngineDir\}\\drag-lint-view\.exe";\s+DestDir: "\{app\}\\bin"; Components: core')
Check 'S3 drag-lint.iss ships WebView2Loader.dll to {app}\bin (core)' ($iss -match '(?m)^Source: "\{#EngineDir\}\\WebView2Loader\.dll";\s+DestDir: "\{app\}\\bin"; Components: core')
$bi = [IO.File]::ReadAllText((Join-Path $Repo 'installer\Build-Installer.ps1'))
Check 'S4 Build-Installer requires drag-lint-view.exe and WebView2Loader.dll' (($bi -match '"\$EngineDir\\drag-lint-view\.exe"') -and ($bi -match '"\$EngineDir\\WebView2Loader\.dll"'))
Check 'S4 Build-Installer checks the C runtime of drag-lint-view.exe' ($bi -match "\`$binPe = @\([^)]*'drag-lint-view\.exe'")

$dll = Join-Path $Repo 'third_party\webview2\x64\WebView2Loader.dll'
$readme = Join-Path $Repo 'third_party\webview2\README.txt'
$ok5 = $false; $d5 = 'missing'
if ((Test-Path $dll) -and (Test-Path $readme)) {
  $b = [IO.File]::ReadAllBytes($dll); $pe = [BitConverter]::ToInt32($b, 0x3c); $machine = [BitConverter]::ToUInt16($b, $pe + 4)
  $hash = (Get-FileHash $dll -Algorithm SHA256).Hash; $rt = [IO.File]::ReadAllText($readme)
  $ok5 = ($machine -eq 0x8664) -and $rt.Contains($hash) -and $rt.Contains("$($b.Length) bytes")
  $d5 = "machine=0x{0:X} len={1} hash={2}" -f $machine, $b.Length, $hash
}
Check 'S5 the repo loader is x64 and matches README.txt (size + SHA-256)' $ok5 $d5
Check 'S6 installer\licenses\WebView2-LICENSE.txt exists' (Test-Path (Join-Path $Repo 'installer\licenses\WebView2-LICENSE.txt'))
$bb = Join-Path $Repo 'build\build_view_host.bat'
Check 'S7 build\build_view_host.bat builds drag-lint-view.dproj Win64' ((Test-Path $bb) -and ([IO.File]::ReadAllText($bb) -match 'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 [^\r\n]*drag-lint-view\.dproj'))
} finally {
  if ($ownWork -and (Test-Path -LiteralPath $Work)) { try { [IO.Directory]::Delete($Work, $true) } catch { Write-Host "note: could not remove $Work" } }
}
Write-Host ("run_v160_viewhost_stage: {0} passed, {1} failed" -f $script:pass, $script:fail)
if ($script:fail) { exit 1 }
exit 0
