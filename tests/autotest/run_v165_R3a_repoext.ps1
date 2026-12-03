# positive-control: repo-derived-field-editable
# positive-control: repo-handler-orphan
<#
  run_v165_R3a_repoext.ps1 -- 1.65 lane R3a REPO-EXT (PLAN-RULES-165 section A, A9 and A10), on tests\fixtures\repo-ext\form1:
    repo-derived-field-editable   a grid column bound to a FIELD_KIND 2-5 repository field that the user can edit
    repo-handler-orphan           a repository handler body with no DFM binding, or a DFM handler where the repository body is empty
  RULES: TRIGGER columns colTotal (calc), colCust (lookup), colSum (aggregate), colInt (internal calc) -> derived-editable at the column;
    qryOrdNAME1 (OnGetText body, no binding), qryOrdNAME5 (OnValidate body, no binding), colDraw1 (OnCustomDrawCell body, no binding)
    -> orphan at the component; qryOrdNAME3 (OnGetText bound, no body), colDisp1 (OnGetDisplayText bound, no body) -> orphan at the event.
    CONTROLS stay silent: colQty (data field), colTotRo (Properties.ReadOnly), colTotNoEd (Options.Editing False), colTotView (view
    OptionsData.Editing False), colUnknown (field not in the repository), NAME2 (body and binding), NAME4 (neither), NAME6 (binding, no
    body, DL_EXCEPTIONS), colDraw2 (body and binding), colDraw3a/b (body, bound on ANY column of the field).
  POSITIVE CONTROLS: without the DL_EXCEPTIONS row NAME6 fires; --rule narrows to one rule; no repository -> silent.
  Needs tests\V165RepoExtTests.exe (build\_build_v165_repoext_tests_local.bat) and tests\V164RepoFactsTests.exe. Parameters: -Exe <engine for
  `index`>, -Rules <ext test exe>, -Facts <facts test exe>, -KeepScratch. pwsh 7. Exit 0 only when every check passed.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Rules = '', [string]$Facts = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if ($Rules -eq '') { $Rules = Join-Path $repo 'tests\V165RepoExtTests.exe' }
if ($Facts -eq '') { $Facts = Join-Path $repo 'tests\V164RepoFactsTests.exe' }
foreach ($p in @($Exe, $Rules, $Facts)) { if (-not (Test-Path $p)) { Write-Host "missing: $p" -ForegroundColor Red; exit 2 } }
$work = V163-NewWork 'r3a'
$env:PATH = (Split-Path -Parent $Exe) + ';' + $env:PATH   # the test exes load sqlite3.dll from the engine folder
$fixture = Join-Path $repo 'tests\fixtures\repo-ext\form1'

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
# Findings as 'rule|component|prop': the DFM line a finding sits on is either `object <name>: <class>` or a property line of the nearest object above.
function Found($Ix, [string[]]$Extra) {
  $dfm = @(Get-Content (Join-Path $Ix.Dir 'uExt.dfm'))
  $o = Run $Rules (@('lint', $Ix.Db, '--project', (Join-Path $Ix.Dir 'RepoExt.dproj')) + $Extra)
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
$ed = 'repo-derived-field-editable'
$orph = 'repo-handler-orphan'
$expected = @("$ed|colTotal|", "$ed|colCust|", "$ed|colSum|", "$ed|colInt|",
  "$orph|qryOrdNAME1|", "$orph|qryOrdNAME5|", "$orph|colDraw1|", "$orph|qryOrdNAME3|OnGetText", "$orph|colDisp1|OnGetDisplayText")

try {
  Write-Host '-- T triggers and controls'
  $ix = NewCase 't' $true ''
  V163-Check 'T0 fixture indexed' ($ix.Rc -eq 0) $ix.Summary
  $all = Found $ix @()
  V163-Check 'T1 exactly the 4 editable derived columns and the 5 orphans (every CONTROL silent)' (Same $all $expected) "got [$($all -join ' ; ')]"

  Write-Host '-- P positive controls'
  $ixe = NewCase 'p1' $true 'DL_EXCEPTIONS'
  $pe = Found $ixe @()
  V163-Check 'P1 without the DL_EXCEPTIONS row the NAME6 binding fires (the exception silenced it)' (Same $pe ($expected + @("$orph|qryOrdNAME6|OnGetText"))) "got [$($pe -join ' ; ')]"
  $pn = Found $ix @('--rule', $ed)
  V163-Check 'P2 --rule narrows to repo-derived-field-editable' (Same $pn @($expected | Where-Object { $_ -like "$ed*" })) "got [$($pn -join ' ; ')]"
  $po = Found $ix @('--rule', $orph)
  V163-Check 'P3 --rule narrows to repo-handler-orphan' (Same $po @($expected | Where-Object { $_ -like "$orph*" })) "got [$($po -join ' ; ')]"
  $ixn = NewCase 'p4' $false ''
  $pnr = Found $ixn @()
  V163-Check 'P4 no repository configured: silent' ($pnr.Count -eq 0) "got [$($pnr -join ' ; ')]"
}
catch {
  V163-Check "runner exception: $($_.Exception.Message)" $false
}
V163-Finish 'run_v165_R3a_repoext' $work -Keep:$KeepScratch
