# Guard: unused-public-symbol must not call a SHARED unit's API dead.
#
# docs\INBOX-unused-public-symbol-lies-on-shared-units.md.
#
# IsReferenced asks ONE project's index. YADF/YADFOT/YADFSetup are three projects
# over one source folder, so a routine defined in a shared unit and called only
# from a sibling is unreferenced HERE and very much alive. Measured 2026-08-16:
# 5 of 6 YADF findings were false that way (SaveOptionsToIni alone has 10 caller
# refs in sibling DBs).
#
# The rule does NOT suppress on shared units, and that is the point worth
# guarding: the one genuine finding in that set lived in the SAME shared unit as
# the false ones, so skipping shared units would have swapped a false positive
# for a false negative in one file. The finding stands; the message carries the
# caveat and names the siblings from the unit's own dl:shared header; severity
# drops to hint so an unanswerable question cannot block a true-zero run.
#
# BOTH BRANCHES ARE ASSERTED. Checking only the shared case would pass against a
# build that rewrote every unused-public-symbol message unconditionally.
#
# Usage: pwsh -File tests/autotest/run_unused_public_shared_unit.ps1 [-Exe <path>]
[CmdletBinding()]
param(
    [string] $Exe = '',
    [string] $WorkDir = "$env:TEMP\drag-lint-unused-public-shared-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
    $status = if ($Ok) {'PASS'} else {'FAIL'}
    $color  = if ($Ok) {'Green'} else {'Red'}
    Write-Host ("  [{0}] {1} {2}" -f $status, $Name, $Detail) -ForegroundColor $color
    if (-not $Ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
New-Item -ItemType Directory -Force $WorkDir | Out-Null

# uShared: header declares TWO owning projects -> the index cannot prove dead.
# uSolo:   no dl:shared header -> the single-project answer IS authoritative.
# Both export exactly one unreferenced routine, so the ONLY difference between
# the two findings is the shared-unit caveat.
$files = @{
  'uShared.pas' = @'
unit uShared;   // dl:shared AlphaProj, BetaProj
interface
procedure SharedOrphan;
implementation
procedure SharedOrphan;
begin
end;
end.
'@
  'uSolo.pas' = @'
unit uSolo;
interface
procedure SoloOrphan;
implementation
procedure SoloOrphan;
begin
end;
end.
'@
  'AlphaProj.dpr' = @'
program AlphaProj;
uses uShared in 'uShared.pas', uSolo in 'uSolo.pas';
begin
end.
'@
  'AlphaProj.dproj' = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>AlphaProj.dpr</MainSource></PropertyGroup><ItemGroup><DCCReference Include="uShared.pas"/><DCCReference Include="uSolo.pas"/></ItemGroup></Project>'
}
foreach ($k in $files.Keys) {
  [System.IO.File]::WriteAllText((Join-Path $WorkDir $k), (($files[$k] -replace "`r`n","`n") -replace "`n","`r`n"), [System.Text.Encoding]::ASCII)
}

$db = Join-Path $WorkDir 'fx.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $WorkDir --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'index exits 0' ($LASTEXITCODE -eq 0)
$out = & { $ErrorActionPreference = 'Continue'; & $Exe lint-all --project (Join-Path $WorkDir 'AlphaProj.dproj') --db $db 2>&1 | ForEach-Object { "$_" } } | Out-String

$shared = ($out -split "`n" | Where-Object { $_ -match 'SharedOrphan' }) -join ' '
$solo   = ($out -split "`n" | Where-Object { $_ -match 'SoloOrphan'   }) -join ' '
Write-Host ("  shared: {0}" -f $shared.Trim()) -ForegroundColor DarkGray
Write-Host ("  solo  : {0}" -f $solo.Trim())   -ForegroundColor DarkGray

# SHARED-UNIT-SCOPE (1.41, owner ruling 2026-11-02: UNION; spec
# docs\superpowers\specs\2026-11-03-shared-unit-scope-design.md) REPLACED the caveated
# report this guard pinned through 1.40. The header names AlphaProj and BetaProj, and no
# manifest section resolves BetaProj here, so its index cannot be consulted: the verdict
# is UNDECIDED and the conservative answer is NO finding (an unopened index is not
# evidence of absence). The union-reported case is run_shared_unit_scope.ps1.
Check 'the SOLO unit orphan is reported (the rule ran; arms below are not vacuous)' ($solo -ne '')
Check 'shared, sibling index unknown: the orphan is NOT reported (undecided)' ($shared -eq '') $shared
# POSITIVE CONTROL -- a NON-shared unit must keep the original wording and
# severity. Without this arm, a build that rewrote every message unconditionally
# would pass everything above.
Check 'solo: KEEPS the original "possible dead public API" wording' ($solo -match 'possible dead public API')
Check 'solo: severity stays info'                                   ($solo -match '\[info\]')
Check 'solo: carries no shared-unit caveat' (-not ($solo -match 'not referenced within this project'))

Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  # D23: this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  foreach ($d23 in @("$env:TEMP\drag-lint-unused-public-shared-$PID")) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
