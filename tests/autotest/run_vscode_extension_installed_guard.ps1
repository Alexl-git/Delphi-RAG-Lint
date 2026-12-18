<#
  run_vscode_extension_installed_guard.ps1 -- the drag-lint VS Code extension must
  actually be INSTALLED, at the current version, in every VS Code profile.

  WHY THIS EXISTS:
    2026-11-11: the VS Code "DL" profile's extensions.json still pointed
    drag-lint.drag-lint at a deleted 1.6.0 folder, so the extension never loaded
    and nothing reported it. The release step (build\install-vsix-all-profiles.ps1,
    called by pack-lint-release.ps1) now installs the vsix everywhere; this guard
    proves the result.

  CHECKS (per run):
    1. dist\drag-lint-<package.json version>.vsix exists (missing -> FAIL), unless dist\ holds
       no drag-lint-*.vsix at all: then checks 1 and 2 SKIP (nothing was built, so nothing can
       be installed; a vsix that exists but is not installed still FAILs).
    2. every profile (default + each userDataProfiles entry of storage.json) whose
       extensions.json lists drag-lint.drag-lint points at an EXISTING folder whose
       version is package.json's. A profile with NO entry is a NOTE (the owner may
       keep a profile extension-free); a stale or missing folder is a FAIL.
    3. (O15, wave 152b) the extension's PRIVATE ENGINE COPY. The language server runs a
       snapshot of the engine under <globalStorage>\drag-lint.drag-lint\engine\b<stamp>\
       (default user dir + every profile), refreshed only when the window activates, so
       after a deploy it keeps serving the OLD engine until the window is reloaded (1.50
       deploy: a 1.49 copy). The newest copy's `--version` must equal the deployed
       engine's (-EngineExe); a different one is a FAIL naming both versions and the fix
       (reload the window / "drag-lint: Update Engine Copy Now"). A user dir with no copy
       is a NOTE (the extension was never activated there).
  SKIP (exit 0, with the reason) when VS Code's user dir is absent.
  SELF-TEST (always runs, builds fake dirs under %TEMP%): RED = entry pointing at a
  deleted 1.6.0 folder, GREEN = current folder, missing vsix = FAIL.

  -UserDir / -ExtRoot / -DistDir are overridable so the check runs on a fake tree;
  the real profiles are only READ, never edited.
#>
[CmdletBinding()]
param(
  [string]$Dir = '',
  [string]$DistDir = '',
  [string]$UserDir = "$env:APPDATA\Code\User",
  [string]$ExtRoot = "$env:USERPROFILE\.vscode\extensions",
  [string]$EngineExe = ''
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Dir) { $Dir = "$PSScriptRoot\..\..\editors\vscode\drag-lint" }
if (-not $DistDir) { $DistDir = "$PSScriptRoot\..\..\dist" }
# The reference is the DEPLOYED engine -- the MAIN tree's third_party\dll-win64 exe the extension copies --
# not this tree's Debug build: on a lane / INT worktree whose version is already bumped (1.64 battery: Debug
# 1.64 vs the deployed 1.63 every VS Code copy runs) the build would fail the check until the next deploy.
# Falls back to DefaultEngineExe (Debug build > tree dll-win64) when no main-tree deployed exe exists.
if (-not $EngineExe) {
  $dlCommon = & { $ErrorActionPreference = 'Continue'; & git -C $PSScriptRoot rev-parse --path-format=absolute --git-common-dir 2>$null }
  if ($dlCommon) { $dlMain = Join-Path (Split-Path -Parent $dlCommon) 'third_party\dll-win64\drag-lint.exe'; if (Test-Path -LiteralPath $dlMain) { $EngineExe = $dlMain } }
  if (-not $EngineExe) { $EngineExe = $(& "$PSScriptRoot\lib\DefaultEngineExe.ps1") }
}
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}

# Returns @{ Fails = <string[]>; Notes = <string[]> } for one tree.
function Test-InstalledTree([string]$pUserDir, [string]$pExtRoot, [string]$pDistDir, [string]$pVersion) {
  $fails = @(); $notes = @()
  # 1.64 TESTINFRA5b: nothing built (dist\ holds no drag-lint-*.vsix at all) means nothing was released to install: SKIP.
  # A vsix that exists but is not the current version, or is not installed, still FAILs below.
  $built = @(Get-ChildItem -LiteralPath $pDistDir -Filter 'drag-lint-*.vsix' -File -ErrorAction SilentlyContinue)
  if ($built.Count -eq 0) { return @{ Fails = @(); Notes = @("SKIP: no built vsix in $pDistDir"); Skipped = $true } }
  $vsix = Join-Path $pDistDir "drag-lint-$pVersion.vsix"
  if (-not (Test-Path -LiteralPath $vsix)) { $fails += "vsix missing: $vsix" }
  $targets = @(@{ Name = '(default)'; Json = (Join-Path $pExtRoot 'extensions.json') })
  $st = Join-Path $pUserDir 'globalStorage\storage.json'
  if (Test-Path -LiteralPath $st) {
    $prof = (Get-Content -LiteralPath $st -Raw | ConvertFrom-Json | ForEach-Object { $_ }).userDataProfiles
    foreach ($p in @($prof)) {
      $id = ([string]$p.location).Split('/')[-1]
      if ($id) { $targets += @{ Name = [string]$p.name; Json = (Join-Path $pUserDir "profiles\$id\extensions.json") } }
    }
  }
  foreach ($t in $targets) {
    if (-not (Test-Path -LiteralPath $t.Json)) { $notes += "$($t.Name): no extensions.json"; continue }
    $e = @((Get-Content -LiteralPath $t.Json -Raw | ConvertFrom-Json | ForEach-Object { $_ }) | Where-Object { $_.identifier.id -eq 'drag-lint.drag-lint' })
    if ($e.Count -eq 0) { $notes += "$($t.Name): drag-lint not installed in this profile"; continue }
    $loc = [string]$e[0].location.path
    $path = $loc.TrimStart('/')
    if (-not (Test-Path -LiteralPath $path)) { $fails += "$($t.Name): points at a missing folder $path (version $($e[0].version))" }
    elseif ([string]$e[0].version -ne $pVersion) { $fails += "$($t.Name): installed $($e[0].version), need $pVersion" }
  }
  return @{ Fails = $fails; Notes = $notes; Skipped = $false }
}

# O15: the "drag-lint <version>" line of an engine exe, or '' when it cannot be run.
function Get-EngineVersion([string]$pExe) {
  try { $l = @(& { $ErrorActionPreference = 'Continue'; & $pExe --version 2>&1 | ForEach-Object { "$_" } }); $v = @($l | Where-Object { $_.Trim() -match '^drag-lint ' } | Select-Object -First 1); if (-not $v) { $v = @($l | Select-Object -First 1) }; return (($v | Select-Object -First 1) -as [string]).Trim() } catch { return '' }   # the engine may print "(loaded defaults from ...)" on stderr first: prefer the "drag-lint " line
}

# O15: Fails/Notes for the private engine copies of one VS Code user dir. A copy dir is
# globalStorage\drag-lint.drag-lint\engine\b<stamp>\<ExeName>; the NEWEST one is what a fresh
# window would start, so it is the one compared with the deployed engine.
function Test-EngineCopies([string]$pUserDir, [string]$pDeployedExe, [string]$pExeName = 'drag-lint.exe') {
  $fails = @(); $notes = @()
  $want = Get-EngineVersion $pDeployedExe
  if ($want -eq '') { return @{ Fails = @("cannot run the deployed engine: $pDeployedExe"); Notes = @() } }
  $roots = @(@{ Name = '(default)'; Dir = (Join-Path $pUserDir 'globalStorage\drag-lint.drag-lint\engine') })
  $profDir = Join-Path $pUserDir 'profiles'
  if (Test-Path -LiteralPath $profDir) {
    foreach ($p in Get-ChildItem -LiteralPath $profDir -Directory) {
      $roots += @{ Name = $p.Name; Dir = (Join-Path $p.FullName 'globalStorage\drag-lint.drag-lint\engine') }
    }
  }
  foreach ($r in $roots) {
    if (-not (Test-Path -LiteralPath $r.Dir)) { continue }
    $exes = @(Get-ChildItem -LiteralPath $r.Dir -Directory | ForEach-Object { Get-Item -LiteralPath (Join-Path $_.FullName $pExeName) -ErrorAction SilentlyContinue } | Where-Object { $_ } | Sort-Object LastWriteTime -Descending)
    if ($exes.Count -eq 0) { $notes += "$($r.Name): no engine copy yet"; continue }
    $have = Get-EngineVersion $exes[0].FullName
    if ($have -ne $want) { $fails += "$($r.Name): private engine copy is '$have', deployed engine is '$want' -- reload the VS Code window or run 'drag-lint: Update Engine Copy Now' ($($exes[0].FullName))" }
  }
  return @{ Fails = $fails; Notes = $notes }
}
$pkgPath = Join-Path $Dir 'package.json'
if (-not (Test-Path $pkgPath)) { Write-Host "FATAL: not found: $pkgPath" -ForegroundColor Red; exit 2 }
$ver = (Get-Content $pkgPath -Raw | ConvertFrom-Json | ForEach-Object { $_ }).version

Write-Host 'Self-test on a fake VS Code tree (RED / GREEN / missing-vsix controls)' -ForegroundColor Cyan
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("vsixguard-" + [Guid]::NewGuid().ToString('N'))
try {
  $u = Join-Path $tmp 'User'; $x = Join-Path $tmp 'ext'; $d = Join-Path $tmp 'dist'
  New-Item -ItemType Directory -Force -Path "$u\globalStorage", "$u\profiles\abc123", $x, $d, "$x\drag-lint.drag-lint-$ver" | Out-Null
  [IO.File]::WriteAllText("$u\globalStorage\storage.json", '{"userDataProfiles":[{"location":"abc123","name":"DL"}]}')
  [IO.File]::WriteAllText("$d\drag-lint-$ver.vsix", 'x')
  $fakeXp = $x.Replace([string][char]92, '/')
  function Write-Entry([string]$pFile, [string]$pVer) {
    $j = '[{"identifier":{"id":"drag-lint.drag-lint"},"version":"' + $pVer + '","location":{"path":"/' + $fakeXp + '/drag-lint.drag-lint-' + $pVer + '"}}]'
    [IO.File]::WriteAllText($pFile, $j)
  }
  Write-Entry "$x\extensions.json" $ver
  Write-Entry "$u\profiles\abc123\extensions.json" '1.6.0'   # the 2026-11-11 state: folder 1.6.0 was deleted
  $r = Test-InstalledTree $u $x $d $ver
  Check 'RED: profile entry pointing at a deleted 1.6.0 folder is reported' (($r.Fails -join ';') -match 'DL: points at a missing folder') ($r.Fails -join ';')
  Write-Entry "$u\profiles\abc123\extensions.json" $ver
  $r = Test-InstalledTree $u $x $d $ver
  Check 'GREEN: every profile at the current version passes' ($r.Fails.Count -eq 0) ($r.Fails -join ';')
  Write-Entry "$u\profiles\abc123\extensions.json" '1.6.0'
  New-Item -ItemType Directory -Force -Path "$x\drag-lint.drag-lint-1.6.0" | Out-Null
  $r = Test-InstalledTree $u $x $d $ver
  Check 'existing folder of an OLD version still FAILs' (($r.Fails -join ';') -match 'installed 1.6.0, need') ($r.Fails -join ';')
  Write-Entry "$u\profiles\abc123\extensions.json" $ver
  # a vsix of ANOTHER version is still a built vsix: the current one missing is a FAIL
  [IO.File]::WriteAllText("$d\drag-lint-1.6.0.vsix", 'x')
  [IO.File]::Delete("$d\drag-lint-$ver.vsix")
  $r = Test-InstalledTree $u $x $d $ver
  Check 'positive control: current-version vsix missing (an old one present) FAILs' (($r.Fails -join ';') -match 'vsix missing') ($r.Fails -join ';')
  # 1.64: dist\ with no vsix at all SKIPs, even though the DL profile still holds the stale 1.6.0 entry
  [IO.File]::Delete("$d\drag-lint-1.6.0.vsix")
  Write-Entry "$u\profiles\abc123\extensions.json" '1.6.0'
  $r = Test-InstalledTree $u $x $d $ver
  Check 'SKIP: dist\ holding no vsix at all is not a failure' ($r.Skipped -and $r.Fails.Count -eq 0) ($r.Fails -join ';')
  # ... and the same stale profile with a built vsix present still FAILs (the skip is not vacuous)
  [IO.File]::WriteAllText("$d\drag-lint-$ver.vsix", 'x')
  [IO.Directory]::Delete("$x\drag-lint.drag-lint-1.6.0", $true)
  $r = Test-InstalledTree $u $x $d $ver
  Check 'positive control: a vsix exists but the profile is not on it still FAILs' ((-not $r.Skipped) -and (($r.Fails -join ';') -match 'DL: points at a missing folder')) ($r.Fails -join ';')

  # O15 controls: fake engines are .cmd files that print a version line.
  function New-FakeEngine([string]$pDir, [string]$pVer) {
    New-Item -ItemType Directory -Force -Path $pDir | Out-Null
    [IO.File]::WriteAllText("$pDir\drag-lint.cmd", "@echo drag-lint $pVer`r`n")
  }
  $depDir = Join-Path $tmp 'deployed'
  New-FakeEngine $depDir '1.50.0-alpha'
  $eng = "$u\globalStorage\drag-lint.drag-lint\engine"
  New-FakeEngine "$eng\b111-1" '1.49.0-alpha'
  $r = Test-EngineCopies $u "$depDir\drag-lint.cmd" 'drag-lint.cmd'
  Check 'O15 RED: a 1.49 private engine copy against a 1.50 deployed engine FAILs' (($r.Fails -join ';') -match "'drag-lint 1.49.0-alpha'.*'drag-lint 1.50.0-alpha'") ($r.Fails -join ';')
  Start-Sleep -Milliseconds 1100
  New-FakeEngine "$eng\b222-2" '1.50.0-alpha'
  $r = Test-EngineCopies $u "$depDir\drag-lint.cmd" 'drag-lint.cmd'
  Check 'O15 GREEN: the NEWEST copy at the deployed version passes (older dir ignored)' ($r.Fails.Count -eq 0) ($r.Fails -join ';')
  New-FakeEngine "$u\profiles\abc123\globalStorage\drag-lint.drag-lint\engine\b333-3" '1.49.0-alpha'
  $r = Test-EngineCopies $u "$depDir\drag-lint.cmd" 'drag-lint.cmd'
  Check 'O15 profile copies are checked too: stale DL-profile copy FAILs' (($r.Fails -join ';') -match 'abc123: private engine copy') ($r.Fails -join ';')
  $r = Test-EngineCopies $u "$tmp\nope\drag-lint.cmd" 'drag-lint.cmd'
  Check 'O15 positive control: an unrunnable deployed engine FAILs (never vacuous)' ($r.Fails.Count -eq 1) ($r.Fails -join ';')} finally {
  if (Test-Path $tmp) { [IO.Directory]::Delete($tmp, $true) }
}

Write-Host 'Real machine' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $UserDir)) {
  Write-Host "  [SKIP] VS Code user dir not found ($UserDir) -- VS Code is not installed here" -ForegroundColor DarkGray
} else {
  $r = Test-InstalledTree $UserDir $ExtRoot $DistDir $ver
  if ($r.Skipped) { Write-Host "  [SKIP] no built vsix in $DistDir -- nothing to be installed" -ForegroundColor DarkGray }
  else { Check "dist vsix for $ver exists and every profile holds drag-lint $ver in an existing folder" ($r.Fails.Count -eq 0) ($r.Fails -join '; ') }
  foreach ($n in $r.Notes) { Write-Host "  [NOTE] $n" -ForegroundColor DarkGray }
  $e = Test-EngineCopies $UserDir $EngineExe
  Check "every private engine copy runs the deployed engine's version" ($e.Fails.Count -eq 0) ($e.Fails -join '; ')
  foreach ($n in $e.Notes) { Write-Host "  [NOTE] $n" -ForegroundColor DarkGray }
}

Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
