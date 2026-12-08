<#
  run_cond_select_guard.ps1 -- 1.67 TYU1B T2: the positive control of run_cond_select.ps1's manifest guard
  (lib\ManifestGuard.ps1). INCIDENT 2026-12-05: S20's `index --all` merged the sections of the REAL drag-lint.json
  beside a lane's engine copy and re-indexed 5 real ORM3 databases.

  The runner builds an engine folder of its own (hard links, else copies, of the engine's exe / dlls / castlib and
  rules\ -- never its drag-lint.json) and plants a real-looking manifest beside it: the shape of the dll-win64 one
  (outDir, a project section by include, a registry-libraries section with no db, a section with a db), every path
  inside this runner's temp folder but OUTSIDE the work folder it hands run_cond_select.ps1.

  G* = the guard refuses (RED before TYU1B T2: run_cond_select.ps1 had no guard and ran on).  C* = controls: a
  folder with no manifest, a manifest inside the work folder, DRAGLINT_MANIFEST naming a foreign one, and C4 = the
  whole run_cond_select.ps1 on the folder with no manifest is NOT refused (the guard's wiring cannot refuse always).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_cond_select_guard_$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$savedManifest = $env:DRAGLINT_MANIFEST
try {
$ErrorActionPreference = 'Continue'
$script:nPass = 0; $script:nFail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:nPass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else { $script:nFail++; Write-Host "[FAIL] $Name" -ForegroundColor Red; if ($Detail) { Write-Host "      $Detail" -ForegroundColor DarkGray } }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$env:DRAGLINT_MANIFEST = $null
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir -Force | Out-Null
. (Join-Path $PSScriptRoot 'lib\ManifestGuard.ps1')

# ---- the planted engine folder: the engine's files, never its manifest ----
$Eng = Join-Path $WorkDir 'engine'
New-Item -ItemType Directory $Eng -Force | Out-Null
$srcDir = Split-Path -Parent $Exe
foreach ($f in @(Get-ChildItem -LiteralPath $srcDir -File | Where-Object { $_.Name -match '\.(exe|dll|castlib)$' -and $_.Name -notmatch '\.bak' })) {
  $to = Join-Path $Eng $f.Name
  try { New-Item -ItemType HardLink -Path $to -Target $f.FullName -ErrorAction Stop | Out-Null } catch { Copy-Item -LiteralPath $f.FullName -Destination $to }
}
if (Test-Path (Join-Path $srcDir 'rules')) { Copy-Item (Join-Path $srcDir 'rules') $Eng -Recurse }
$PExe = Join-Path $Eng 'drag-lint.exe'
Check 'I1 planted engine folder built without the source manifest' ((Test-Path $PExe) -and -not (Test-Path (Join-Path $Eng 'drag-lint.json')))

# ---- a real-looking manifest: every path in this runner's folder, none in the run folder handed to cond_select ----
$Fake  = Join-Path $WorkDir 'fake-real'
$Run   = Join-Path $WorkDir 'cs'
$FDb   = Join-Path $Fake '_D-RAG\FakeOrm.sqlite'
$FOut  = Join-Path $Fake '.drag-lint'
$FProj = Join-Path $Fake 'CLIENT\FakeOrm.dproj'
function J([string]$s) { $s.Replace('\', '\\') }
$planted = @"
{ "settings": { "conditionalCopies": "auto" },
  "indexes": { "outDir": "$(J $FOut)", "sections": [
    { "name": "Library", "source": "registry-libraries", "platforms": ["Win32"] },
    { "name": "ORM3-FakeOrm", "include": ["$(J $FProj)"], "useIgnoreFiles": true, "libraryResolve": true },
    { "name": "FakeTester", "db": "$(J $FDb)", "include": ["$(J $FProj)"] } ] } }
"@
[IO.File]::WriteAllText((Join-Path $Eng 'drag-lint.json'), $planted, [Text.Encoding]::ASCII)

$why = @(Get-ForeignManifestFindings -Exe $PExe -WorkDir $Run)
$txt = $why -join "`n"
Check 'G1 the guard names the planted outDir, the section db and the include' `
  (($why.Count -ge 3) -and $txt.Contains("indexes.outDir = $FOut") -and $txt.Contains("db = $FDb") -and $txt.Contains("include = $FProj")) $txt

$o = (& { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'run_cond_select.ps1') -Exe $PExe -WorkDir $Run 2>&1 | ForEach-Object { "$_" } }) -join "`n"
$code = $LASTEXITCODE
Check 'G2 run_cond_select.ps1 REFUSES the planted engine: exit 2, says REFUSED and names the planted db' `
  (($code -eq 2) -and ($o -match 'REFUSED') -and $o.Contains($FDb)) "exit=$code`n$o"
Check 'G3 it refused before anything ran: no run folder, no planted DB, no outDir' `
  ((-not (Test-Path $Run)) -and (-not (Test-Path $FDb)) -and (-not (Test-Path $FOut))) "run=$(Test-Path $Run) db=$(Test-Path $FDb) outDir=$(Test-Path $FOut)"

# ---- controls ----
[IO.File]::Move((Join-Path $Eng 'drag-lint.json'), (Join-Path $Eng 'drag-lint.json.planted'))
$why0 = @(Get-ForeignManifestFindings -Exe $PExe -WorkDir $Run)
Check 'C1 no manifest beside the engine (none resolved): nothing to refuse' ($why0.Count -eq 0) ($why0 -join "`n")

$inside = @"
{ "indexes": { "outDir": "$(J (Join-Path $Run 'all'))", "sections": [
    { "name": "ProjA", "include": ["$(J (Join-Path $Run 'fx\ProjA.dproj'))"] },
    { "name": "Lib", "db": "$(J (Join-Path $Run 'lib.sqlite'))", "include": ["$(J (Join-Path $Run 'fx\lib'))"] } ] } }
"@
[IO.File]::WriteAllText((Join-Path $Eng 'drag-lint.json'), $inside, [Text.Encoding]::ASCII)
$why1 = @(Get-ForeignManifestFindings -Exe $PExe -WorkDir $Run)
Check 'C2 a manifest whose every path lies inside the run folder: nothing to refuse' ($why1.Count -eq 0) ($why1 -join "`n")
[IO.File]::Delete((Join-Path $Eng 'drag-lint.json'))

$env:DRAGLINT_MANIFEST = Join-Path $Eng 'drag-lint.json.planted'
$why2 = @(Get-ForeignManifestFindings -Exe $PExe -WorkDir $Run)
$env:DRAGLINT_MANIFEST = $null
Check 'C3 DRAGLINT_MANIFEST naming the planted manifest (none beside the exe): the guard follows the engine and refuses' `
  (($why2.Count -ge 3) -and (($why2 -join "`n").Contains("db = $FDb"))) ($why2 -join "`n")

$o4 = (& { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'run_cond_select.ps1') -Exe $PExe -WorkDir $Run 2>&1 | ForEach-Object { "$_" } }) -join "`n"
$sum = ([regex]::Match($o4, 'run_cond_select: \d+ passed, \d+ failed')).Value
Check 'C4 the same engine folder with no manifest: run_cond_select.ps1 is NOT refused and runs to its summary line' `
  (($o4 -notmatch 'REFUSED') -and ($sum -ne '')) "summary='$sum'`n$o4"
Write-Host "      (run_cond_select on the planted folder without a manifest: $sum)" -ForegroundColor DarkGray

$env:DRAGLINT_MANIFEST = $savedManifest
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("run_cond_select_guard: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { $env:DRAGLINT_MANIFEST = $savedManifest; Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
