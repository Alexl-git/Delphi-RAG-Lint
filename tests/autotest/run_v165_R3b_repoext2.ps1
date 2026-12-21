# positive-control: repo-key-field-drift
# positive-control: repo-generator-drift
# positive-control: repo-enum-drift
# positive-control: repo-displayformat-drift
# positive-control: repo-visible-drift
# positive-control: repo-field-unused
# positive-control: repo-constraint-without-message
<#
  run_v165_R3b_repoext2.ps1 -- 1.65 lane R3b REPO-EXT2 (PLAN-RULES-165 section A: A11 A12 A13 A15 A16 A17 A19), on tests\fixtures\repo-ext2\form1.
  TRIGGERS (key rule|component-or-name|prop):
    repo-key-field-drift       qryOrd (KeyFields ID2 vs ID)           CONTROLS qryItem (same), qryCust ('B;A' vs 'A;B' = same set), qryExc (DL_EXCEPTIONS)
    repo-generator-drift       qryOrd (GEN_Y vs GEN_X), qryCode (GEN_Z vs key-field SEQUENCE_NAME GEN_Q)   CONTROL qryItem (same)
    repo-enum-drift            qryOrdFSTATE (3 members vs 4 rows)      CONTROLS FSTATE2 (equal), FSTATE3 (enum not in the index)
    repo-displayformat-drift   qryOrdFDISP (DisplayFormat), qryOrdFEDIT (EditFormat), colFmt (Properties.DisplayFormat)  CONTROLS FDISP2, colFmtOk
    repo-visible-drift         qryOrdFVIS1 (repo hidden, field shown; sits on the object line), qryOrdFVIS2 (repo shown, field hidden; sits on Visible), colVisC   CONTROL FVIS3 (both hidden)
    repo-field-unused          ORDERS.UNUSED   CONTROLS PK, FK, lookup key, derived, persistent, grid-column and code uses
    repo-constraint-without-message  UQ_ORD2, CK_ORD, FK_ORD_CUST   CONTROLS UQ_ORD1 (has a message), PK_ORD, UQ_ORD3 (DL_EXCEPTIONS), UQ_OTHER (table not used)
  POSITIVE CONTROLS: without the DL_EXCEPTIONS rows qryExc and UQ_ORD3 fire; --rule narrows; no repository -> silent.
  Needs tests\V165RepoExt2Tests.exe (build\_build_v165_repoext2_tests_local.bat) and tests\V164RepoFactsTests.exe. Parameters: -Exe <engine for
  `index`>, -Rules <ext2 test exe>, -Facts <facts test exe>, -KeepScratch. pwsh 7. Exit 0 only when every check passed.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Rules = '', [string]$Facts = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if ($Rules -eq '') { $Rules = Join-Path $repo 'tests\V165RepoExt2Tests.exe' }
if ($Facts -eq '') { $Facts = Join-Path $repo 'tests\V164RepoFactsTests.exe' }
foreach ($p in @($Exe, $Rules, $Facts)) { if (-not (Test-Path $p)) { Write-Host "missing: $p" -ForegroundColor Red; exit 2 } }
$work = V163-NewWork 'r3b'
$env:PATH = (Split-Path -Parent $Exe) + ';' + $env:PATH
$fixture = Join-Path $repo 'tests\fixtures\repo-ext2\form1'

function Run([string]$Tool, [string[]]$A) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Tool @A 2>&1 }
  return @($out | ForEach-Object { "$_" })
}
function NewCase([string]$Name, [bool]$WithRepo, [string]$DropSpec) {
  $src = Join-Path $work ($Name + '-src')
  Copy-Item -Recurse $fixture $src
  if ($DropSpec -ne '') {
    $sp = Join-Path $src 'repo.spec'
    [IO.File]::WriteAllLines($sp, @(Get-Content $sp | Where-Object { $_ -notmatch $DropSpec }))
  }
  $ix = V163-Index $Exe $src $work $Name
  if ($WithRepo) {
    $cfg = Join-Path $ix.Dir '_D-RAG'
    New-Item -ItemType Directory -Force $cfg | Out-Null
    [IO.File]::WriteAllText((Join-Path $cfg 'drag-lint-project.json'), '{ "fieldRepository": "repo.dlrepo" }')
    Run $Facts @('build-repo', (Join-Path $ix.Dir 'repo.dlrepo'), (Join-Path $ix.Dir 'repo.spec')) | Out-Null
  }
  return $ix
}
# Findings as 'rule|component|prop' (DFM findings) or 'rule|<field or constraint>' (repository findings).
function Found($Ix, [string[]]$Extra) {
  $dfm = @(Get-Content (Join-Path $Ix.Dir 'uExt2.dfm'))
  $o = Run $Rules (@('lint', $Ix.Db, '--project', (Join-Path $Ix.Dir 'RepoExt2.dproj')) + $Extra)
  $err = @($o | Where-Object { $_ -like "error`t*" })
  if ($err.Count -gt 0) { return @("ERROR: $($err -join ' / ')") }
  return @($o | Where-Object { $_ -like "finding`t*" } | ForEach-Object {
    $f = $_ -split "`t"; $line = [int]$f[3]
    if ($f[2] -like '*.dlrepo') {
      $nm = ''
      if ($f[1] -eq 'repo-field-unused' -and $f[6] -match '^(\S+) is in') { $nm = $Matches[1] }
      elseif ($f[6] -match 'constraint (\S+) of') { $nm = $Matches[1] }
      "$($f[1])|$nm"
    } else {
      $comp = ''; $prop = ''
      if ($dfm[$line - 1] -match '^\s*object (\w+):') { $comp = $Matches[1] }
      else {
        if ($dfm[$line - 1] -match '^\s*([\w.]+) =') { $prop = $Matches[1] }
        for ($i = $line - 1; $i -ge 0; $i--) { if ($dfm[$i] -match '^\s*object (\w+):') { $comp = $Matches[1]; break } }
      }
      "$($f[1])|$comp|$prop"
    } } | Sort-Object)
}
function Same([string[]]$Got, [string[]]$Want) { return (($Got -join ';') -ceq (($Want | Sort-Object) -join ';')) }
$expected = @(
  'repo-key-field-drift|qryOrd|UpdateOptions.KeyFields',
  'repo-generator-drift|qryOrd|UpdateOptions.GeneratorName', 'repo-generator-drift|qryCode|UpdateOptions.GeneratorName',
  'repo-enum-drift|qryOrdFSTATE|',
  'repo-displayformat-drift|qryOrdFDISP|DisplayFormat', 'repo-displayformat-drift|qryOrdFEDIT|EditFormat', 'repo-displayformat-drift|colFmt|Properties.DisplayFormat',
  'repo-visible-drift|qryOrdFVIS1|', 'repo-visible-drift|qryOrdFVIS2|Visible', 'repo-visible-drift|colVisC|',
  'repo-field-unused|qryOrd|UpdateOptions.UpdateTableName',   # REPOANCHOR23: repository-only findings sit on the dataset naming the table
  'repo-constraint-without-message|qryOrd|UpdateOptions.UpdateTableName', 'repo-constraint-without-message|qryOrd|UpdateOptions.UpdateTableName', 'repo-constraint-without-message|qryOrd|UpdateOptions.UpdateTableName')   # UQ_ORD2, CK_ORD, FK_ORD_CUST
$expected = @($expected | ForEach-Object { $_ })

try {
  Write-Host '-- T triggers and controls'
  $ix = NewCase 't' $true ''
  V163-Check 'T0 fixture indexed' ($ix.Rc -eq 0) $ix.Summary
  $all = Found $ix @()
  # the rules are default OFF; the test front runs them all when --rule is empty
  V163-Check 'T1 exactly the 14 triggers (every CONTROL silent)' (Same $all $expected) "got [$($all -join ' ; ')]"
  Write-Host '-- P positive controls'
  $ixe = NewCase 'p1' $true 'DL_EXCEPTIONS'
  $pe = Found $ixe @()
  V163-Check 'P1 without DL_EXCEPTIONS qryExc and UQ_ORD3 fire' (Same $pe ($expected + @('repo-key-field-drift|qryExc|UpdateOptions.KeyFields', 'repo-constraint-without-message|qryOrd|UpdateOptions.UpdateTableName'))) "got [$($pe -join ' ; ')]"
  foreach ($r in @('repo-key-field-drift', 'repo-generator-drift', 'repo-enum-drift', 'repo-displayformat-drift', 'repo-visible-drift', 'repo-field-unused', 'repo-constraint-without-message')) {
    $pn = Found $ix @('--rule', $r)
    V163-Check "P2 --rule $r narrows" (Same $pn @($expected | Where-Object { $_ -like "$r|*" })) "got [$($pn -join ' ; ')]"
  }
  $ixn = NewCase 'p4' $false ''
  $pnr = Found $ixn @()
  V163-Check 'P4 no repository configured: silent' ($pnr.Count -eq 0) "got [$($pnr -join ' ; ')]"
}
catch {
  V163-Check "runner exception: $($_.Exception.Message)" $false
}
V163-Finish 'run_v165_R3b_repoext2' $work -Keep:$KeepScratch
