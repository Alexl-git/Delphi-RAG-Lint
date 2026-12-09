<#
  run_v163_REVMISC_cyclefix_self.ps1 -- v163 REV-MISC (1.62 INT dogfood): `cycles --fix` on a project
  whose build OUTPUT is the drag-lint.exe running the check.

  1.62 INT ran `cycles --fix` on drag-lint's own LookupLayer cycle with the exe the worktree build had
  just written (src\cli\Win64\Debug\drag-lint.exe). The baseline build then has to overwrite the
  running exe, the linker stops with F2039 "Could not create output file", and the run is refused
  dirty-baseline -- "fix it, then retry", although the project is fine. Reproduced 2026-12-01 on the
  1.62 tip: the same command from a private engine copy is "Verdict: mechanical".

  Needs dcc: SKIPs (exit 0) when rsvars.bat is missing. Everything lives under %TEMP%; the platform library
  is read through a scratch copy only.
  S1  the engine copied AS the demo's output exe (<proj>\Win64\Debug\CircularDemo.exe, companions
      beside it) runs `cycles --fix --unit demogageport --platform win64` -> exit 1, dirty-baseline,
      AND the refusal names the cause: the output file is the exe running the check, run from a copy.
  S2  no source file written.
  C1  CONTROL: the same dry run from the engine's own folder -> exit 0 (the project builds), no
      such hint anywhere (the hint is not a blanket suffix on every dirty-baseline).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v163-cyclefix-self-$PID",
  [string]$Rsvars  = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat',
  [string]$LibraryDb = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite'
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Passed = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $s, $n) -ForegroundColor $c
  if ($ok) { $script:Passed++ } else { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path $Rsvars)) { Write-Host "SKIP: no rsvars.bat ($Rsvars) -- the compile gate needs dcc" -ForegroundColor Yellow; exit 0 }
if (-not (Test-Path $LibraryDb)) { Write-Host "SKIP: no platform library to copy ($LibraryDb)" -ForegroundColor Yellow; exit 0 }
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$EngineDir = Split-Path $Exe
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Demo = Join-Path $Repo 'circular-demo'
$Proj = Join-Path $WorkDir 'proj'
New-Item -ItemType Directory -Force $Proj | Out-Null
Get-ChildItem $Demo -File | Where-Object { $_.Extension -in '.pas', '.dpr', '.dproj' } |
  ForEach-Object { Copy-Item $_.FullName (Join-Path $Proj $_.Name) -Force }
$Dproj = Join-Path $Proj 'CircularDemo.dproj'
$Lib = Join-Path $WorkDir 'library-copy.sqlite'
Copy-Item $LibraryDb $Lib -Force
$Db = Join-Path $WorkDir 'demo.sqlite'
Push-Location $WorkDir
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $Dproj --db $Db *> (Join-Path $WorkDir 'index.log') }
  Check 'setup: demo indexed' (Test-Path $Db)
  function Get-SrcHash {
    ((Get-ChildItem $Proj -File | Where-Object { $_.Extension -in '.pas', '.dpr', '.dproj' } | Sort-Object Name |
      ForEach-Object { '{0}={1}' -f $_.Name, (Get-FileHash $_.FullName -Algorithm SHA256).Hash }) -join ';')
  }
  function Run-Fix([string]$Engine) {
    $o = & { $ErrorActionPreference = 'Continue'; & $Engine cycles --fix --project $Dproj --db $Db --unit demogageport --platform win64 --library-db $Lib --build-timeout 900 2>&1 | ForEach-Object { "$_" } } | Out-String
    return @{ Exit = $LASTEXITCODE; Out = $o }
  }
  $HintRx = 'is the drag-lint running this check'
  $before = Get-SrcHash

  # --- C1 control first: from the engine's own folder the baseline builds -------------------------
  $r = Run-Fix $Exe
  Check 'C1 control: from the engine folder the dry run is exit 0 (the project builds)' ($r.Exit -eq 0) "exit $($r.Exit): $($r.Out)"
  Check 'C1 control: no self-output hint' ($r.Out -notmatch $HintRx) $r.Out

  # --- S1: the engine IS the project's output exe -------------------------------------------------
  $Out = Join-Path $Proj 'Win64\Debug'
  New-Item -ItemType Directory -Force $Out | Out-Null
  Get-ChildItem $EngineDir -File | Where-Object { $_.Extension -eq '.dll' } | ForEach-Object { Copy-Item $_.FullName $Out -Force }
  if (Test-Path (Join-Path $EngineDir 'rules')) { Copy-Item (Join-Path $EngineDir 'rules') (Join-Path $Out 'rules') -Recurse -Force }
  $Self = Join-Path $Out 'CircularDemo.exe'
  Copy-Item $Exe $Self -Force
  $r = Run-Fix $Self
  Check 'S1 exit 1, refused dirty-baseline (F2039 on the running exe)' (($r.Exit -eq 1) -and ($r.Out -match 'dirty-baseline') -and ($r.Out -match 'F2039')) "exit $($r.Exit): $($r.Out)"
  Check 'S1 the refusal names the cause: the output file is the drag-lint running this check' ($r.Out -match $HintRx) $r.Out
  Check 'S1 ... and says what to do (run from a copy)' ($r.Out -match 'copy of the engine') $r.Out
  Check 'S2 no source file written' ((Get-SrcHash) -eq $before)
}
finally {
  Pop-Location
  Set-Location -LiteralPath $env:TEMP
  for ($i = 0; ($i -lt 20) -and (Test-Path -LiteralPath $WorkDir); $i++) {
    try { [IO.Directory]::Delete($WorkDir, $true) } catch { Start-Sleep -Milliseconds 500 }
  }
}
Write-Host ("RESULT: {0} passed, {1}" -f $script:Passed, $(if ($script:Failed) { 'FAILED' } else { 'all green' }))
if ($script:Failed) { exit 1 } else { exit 0 }
