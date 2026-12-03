# positive-control: repo-lookup-keyfields-drift
# positive-control: repo-lookup-dataset-missing
<#
  run_v164_R2_repolookup.ps1 -- 1.64 lane R2 REPO-LOOKUP (PLAN-RULES-165 section A, A6 and A7), on tests\fixtures\repo-lookup\form1:
    repo-lookup-keyfields-drift   DFM lookup TField KeyFields / LookupKeyFields / LookupResultField <> SOURCEKEY / DESTKEY / DESTVALUE
    repo-lookup-dataset-missing   the repository's LOOKUP_DATASET names a component no form of the project declares
  RULES: TRIGGER fields qryOrdSTATA (KeyFields), qryOrdSTATB (LookupKeyFields), qryOrdSTATC (LookupResultField) -> drift at that
    property; qryOrdGONE (repo names dsGone) -> missing at the field. CONTROL fields stay silent: CUSTNAME (all equal, repository
    value in another case), MULTI (key list in another case / spacing), EXC (drift silenced by DL_EXCEPTIONS), NOSRC (DFM does not
    state KeyFields), PLAIN (repository row is no lookup), EMPTYSRC (repository SOURCEKEY empty), DMQ (LOOKUP_DATASET dm.qryCust, qryCust declared).
  POSITIVE CONTROLS: without the DL_EXCEPTIONS row EXC fires (the exception, not a dead rule, kept it quiet); with a dsGone
    component declared GONE goes quiet; --rule narrows to one rule; no repository configured -> silent.
  Needs tests\V164RepoLookupTests.exe (build\_build_v164_repolookup_tests_local.bat) and tests\V164RepoFactsTests.exe
  (build\_build_v164_repofacts_tests_local.bat; its build-repo verb makes the fixture repository). Parameters: -Exe <engine for `index`>,
  -Rules <lookup test exe>, -Facts <facts test exe>, -KeepScratch. pwsh 7. Exit 0 only when every check passed.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Rules = '', [string]$Facts = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if ($Rules -eq '') { $Rules = Join-Path $repo 'tests\V164RepoLookupTests.exe' }
if ($Facts -eq '') { $Facts = Join-Path $repo 'tests\V164RepoFactsTests.exe' }
foreach ($p in @($Exe, $Rules, $Facts)) { if (-not (Test-Path $p)) { Write-Host "missing: $p" -ForegroundColor Red; exit 2 } }
$work = V163-NewWork 'r2'
$env:PATH = (Split-Path -Parent $Exe) + ';' + $env:PATH   # the test exes load sqlite3.dll from the engine folder
$fixture = Join-Path $repo 'tests\fixtures\repo-lookup\form1'

function Run([string]$Tool, [string[]]$A) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Tool @A 2>&1 }
  return @($out | ForEach-Object { "$_" })
}
# One fixture copy: indexed, repository built from repo.spec (minus lines matching $DropSpec) and wired through the project config.
function NewCase([string]$Name, [bool]$WithRepo, [string]$DropSpec, [scriptblock]$EditDfm) {
  $src = Join-Path $work ($Name + '-src')
  Copy-Item -Recurse $fixture $src
  if ($DropSpec -ne '') {
    $sp = Join-Path $src 'repo.spec'
    [IO.File]::WriteAllLines($sp, @(Get-Content $sp | Where-Object { $_ -notmatch $DropSpec }))
  }
  if ($EditDfm) { $p = Join-Path $src 'uLook.dfm'; [IO.File]::WriteAllText($p, (& $EditDfm ([IO.File]::ReadAllText($p)))) }
  $ix = V163-Index $Exe $src $work $Name
  if ($WithRepo) {
    $cfg = Join-Path $ix.Dir '_D-RAG'
    New-Item -ItemType Directory -Force $cfg | Out-Null
    [IO.File]::WriteAllText((Join-Path $cfg 'drag-lint-project.json'), '{ "fieldRepository": "repo.dlrepo" }')
    Run $Facts @('build-repo', (Join-Path $ix.Dir 'repo.dlrepo'), (Join-Path $ix.Dir 'repo.spec')) | Out-Null
  }
  return $ix
}
# Findings as 'rule|component|prop': the DFM line a finding sits on is either `object <name>: <class>` or a property line of the nearest object above.
# Both rules are OFF by default: the logic checks run with both --enable'd; -DefaultConfig runs the default config (G).
function Found($Ix, [string[]]$Extra, [switch]$DefaultConfig) {
  $dfm = @(Get-Content (Join-Path $Ix.Dir 'uLook.dfm'))
  $en = if ($DefaultConfig) { @() } else { @('--enable', 'repo-lookup-keyfields-drift', '--enable', 'repo-lookup-dataset-missing') }
  $o = Run $Rules (@('lint', $Ix.Db, '--project', (Join-Path $Ix.Dir 'RepoLook.dproj')) + $en + $Extra)
  $err = @($o | Where-Object { $_ -like "error`t*" })
  if ($err.Count -gt 0) { return @("ERROR: $($err -join ' / ')") }
  return @($o | Where-Object { $_ -like "finding`t*" } | ForEach-Object {
    $f = $_ -split "`t"; $line = [int]$f[3]
    $comp = ''; $prop = ''
    if ($dfm[$line - 1] -match '^\s*object (\w+):') { $comp = $Matches[1] }
    else {
      if ($dfm[$line - 1] -match '^\s*([\w.]+) =') { $prop = $Matches[1] }
      for ($i = $line - 1; $i -ge 0; $i--) { if ($dfm[$i] -match '^\s*object (\w+):') { $comp = $Matches[1]; break } }
    }
    "$($f[1])|$comp|$prop" } | Sort-Object)
}
function Same([string[]]$Got, [string[]]$Want) { return (($Got -join ';') -ceq (($Want | Sort-Object) -join ';')) }
$drift = 'repo-lookup-keyfields-drift'
$miss = 'repo-lookup-dataset-missing'
$expected = @("$drift|qryOrdSTATA|KeyFields", "$drift|qryOrdSTATB|LookupKeyFields", "$drift|qryOrdSTATC|LookupResultField", "$miss|qryOrdGONE|")

try {
  Write-Host '-- T triggers and controls'
  $ix = NewCase 't' $true '' $null
  V163-Check 'T0 fixture indexed' ($ix.Rc -eq 0) $ix.Summary
  $all = Found $ix @()
  V163-Check 'T1 exactly the 3 drifts and the missing dataset (every CONTROL field silent)' (Same $all $expected) "got [$($all -join ' ; ')]"

  Write-Host '-- P positive controls'
  $ixe = NewCase 'p1' $true 'DL_EXCEPTIONS' $null
  $pe = Found $ixe @()
  V163-Check 'P1 without the DL_EXCEPTIONS row the EXC drift fires (the exception silenced it)' (Same $pe ($expected + @("$drift|qryOrdEXC|KeyFields"))) "got [$($pe -join ' ; ')]"
  $ixg = NewCase 'p2' $true '' { param($t) $t.Replace("  object qryStat: TFDQuery`r`n", "  object dsGone: TFDQuery`r`n  end`r`n  object qryStat: TFDQuery`r`n") }
  $pg = Found $ixg @()
  V163-Check 'P2 with a dsGone component declared the missing-dataset finding is gone, the drifts stay' (Same $pg @($expected | Where-Object { $_ -notlike "$miss*" })) "got [$($pg -join ' ; ')]"
  $pn = Found $ix @('--rule', $miss)
  V163-Check 'P3 --rule narrows to repo-lookup-dataset-missing' (Same $pn @("$miss|qryOrdGONE|")) "got [$($pn -join ' ; ')]"
  $pd = Found $ix @('--rule', $drift)
  V163-Check 'P4 --rule narrows to repo-lookup-keyfields-drift' (Same $pd @($expected | Where-Object { $_ -like "$drift*" })) "got [$($pd -join ' ; ')]"
  Write-Host '-- G CheckProject gate: OFF rules are not computed unless enabled or named by --rule (REVFIX-164 SF1)'
  $g1 = Found $ix @() -DefaultConfig
  V163-Check 'G1 default config: both rules OFF -> nothing computed, nothing reported' ($g1.Count -eq 0) "got [$($g1 -join ' ; ')]"
  $g2 = Found $ix @('--enable', $miss) -DefaultConfig
  V163-Check 'G2 --enable repo-lookup-dataset-missing only: the drift rule stays uncomputed' (Same $g2 @("$miss|qryOrdGONE|")) "got [$($g2 -join ' ; ')]"
  $g3 = Found $ix @('--rule', $drift) -DefaultConfig
  V163-Check 'G3 --rule repo-lookup-keyfields-drift, default config: the named OFF rule is computed' (Same $g3 @($expected | Where-Object { $_ -like "$drift*" })) "got [$($g3 -join ' ; ')]"
  $ixn = NewCase 'p5' $false '' $null
  $pnr = Found $ixn @()
  V163-Check 'P5 no repository configured: silent' ($pnr.Count -eq 0) "got [$($pnr -join ' ; ')]"
}
catch {
  V163-Check "runner exception: $($_.Exception.Message)" $false
}
V163-Finish 'run_v164_R2_repolookup' $work -Keep:$KeepScratch
