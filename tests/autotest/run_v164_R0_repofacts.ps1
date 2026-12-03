<#
  run_v164_R0_repofacts.ps1 -- 1.64 lane R0 REPO-FACTS: DRagLint.V164.RepoFacts, the read-only field repository
  reader of the field-repo lint rules (PLAN-RULES-165 section A), on tests\fixtures\repo-lint\form1.
    F  facts   LoadLintRepoFacts: DL_FIELDS_INFO / DL_GRID_COLUMNS / DL_DATASETS_INFO / DL_ENUMVALUES read,
               case-insensitive lookups, DL_EXCEPTIONS honoured (+ a kept control), nil for a missing repository
               and for one without DL_FIELDS_INFO rows.
    K  keys    LintRepoFactsOf (located through --project + _D-RAG\drag-lint-project.json, cached) and RepoFormsOf:
               the repository key of each persistent field and grid column, and the table source of each dataset
               (grid rows / lookup rows / DFM table / conflict / none).
    P  control the same fixture without qryBad's UpdateTableName: the conflict becomes grid-rows ORDERS; without
               the project config the reader is silent (nil).
  Needs tests\V164RepoFactsTests.exe (build\_build_v164_repofacts_tests_local.bat). pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Reader = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if ($Reader -eq '') { $Reader = Join-Path $repo 'tests\V164RepoFactsTests.exe' }
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
if (-not (Test-Path $Reader)) { Write-Host "no reader exe at $Reader (build\_build_v164_repofacts_tests_local.bat)" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'r0'
$env:PATH = (Split-Path -Parent $Exe) + ';' + $env:PATH   # the reader exe loads sqlite3.dll from the engine folder
$fixture = Join-Path $repo 'tests\fixtures\repo-lint\form1'

function Ask([string[]]$A) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Reader @A 2>&1 }
  return @($out | ForEach-Object { "$_" })
}
function Has([string[]]$Lines, [string]$Want) { return [bool](@($Lines | Where-Object { $_ -ceq $Want }).Count) }
function Line([string[]]$Parts) { return ($Parts -join "`t") }
function CheckLine([string]$Name, [string[]]$Lines, [string[]]$Parts) {
  $want = Line $Parts
  $got = @($Lines | Where-Object { $_.StartsWith((Line $Parts[0..1]) + "`t") -or $_ -ceq (Line $Parts[0..1]) }) -join ' || '
  V163-Check $Name (Has $Lines $want) "want [$($want -replace "`t", ' | ')] got [$($got -replace "`t", ' | ')]"
}
function NewRepo([string]$Name, [string]$Spec) {
  $r = Join-Path $work $Name
  $o = Ask @('build-repo', $r, $Spec)
  if (-not (Has $o (Line @('built', $r, "$((Get-Content $Spec | Where-Object { $_.Trim() -ne '' -and -not $_.Trim().StartsWith('#') }).Count)")))) {
    Write-Host "build-repo failed: $($o -join ' / ')" -ForegroundColor Red
  }
  return $r
}
function IndexWithRepo([string]$Name, [scriptblock]$Edit, [bool]$WithConfig) {
  $src = Join-Path $work ($Name + '-src')
  Copy-Item -Recurse $fixture $src
  if ($Edit) { & $Edit $src }
  $ix = V163-Index $Exe $src $work $Name
  if ($WithConfig) {
    $cfgDir = Join-Path $ix.Dir '_D-RAG'
    New-Item -ItemType Directory -Force $cfgDir | Out-Null
    [IO.File]::WriteAllText((Join-Path $cfgDir 'drag-lint-project.json'), '{ "fieldRepository": "repo.dlrepo" }')
    NewRepo "$Name-src-repo.dlrepo" (Join-Path $ix.Dir 'repo.spec') | Out-Null
    Move-Item (Join-Path $work "$Name-src-repo.dlrepo") (Join-Path $ix.Dir 'repo.dlrepo')
  }
  return $ix
}
function Keys($Ix) { return Ask @('lint', $Ix.Db, '--project', (Join-Path $Ix.Dir 'RepoLint.dproj')) }

try {
  Write-Host '-- F facts'
  $r1 = NewRepo 'f.dlrepo' (Join-Path $fixture 'repo.spec')
  $f = Ask @('facts', $r1)
  CheckLine 'F1 facts read' $f @('facts', 'ok', 'f.dlrepo')
  CheckLine 'F2 field row with label, NOT NULL, char length, kind' $f @('field', 'CUSTOMER', 'NAME', 'Customer', '1', '40', '1', '', 'True', '')
  CheckLine 'F3 VISIBLE=0 and ENUMTYPE' $f @('field', 'CUSTOMER', 'STATUS', '', '0', '0', '1', '', 'False', 'TStatus')
  CheckLine 'F4 lookup row keeps LOOKUP_DATASET' $f @('field', 'INVOICE', 'CUSTNAME', '', '0', '0', '3', 'qryCust', 'True', '')
  CheckLine 'F5 FieldsOf is case-insensitive' $f @('table', 'CUSTOMER', '4')
  CheckLine 'F6 DL_DATASETS_INFO by UPDATE_TABLE_NAME' $f @('dsinfo', 'CUSTOMER', 'ID', 'GEN_CUSTOMER_ID')
  CheckLine 'F7 DL_ENUMVALUES of the type' $f @('enum', 'TStatus', '2')
  CheckLine 'F8 LookupFieldsOf (lower-case ask)' $f @('lookupof', 'qryCity', '1')
  V163-Check 'F9 GridColumnsOf the form: 3 rows, each found again by FindGridColumn' ((@($f | Where-Object { $_ -like "column`t*" }).Count -eq 3) -and (@($f | Where-Object { $_ -like "findcolumn`t*" }).Count -eq 3)) "$(@($f | Where-Object { $_ -like 'column*' -or $_ -like 'findcolumn*' }).Count) lines"
  CheckLine 'F10 recorded caption and width' $f @('column', 'frmCust', 'cxGrid1DBTableView1', 'cxGrid1DBTableView1ORDER_NO', 'ORDERS', 'ORDER_NO', 'Order no', '64')
  CheckLine 'F11 KnowsTable case-insensitive' $f @('knows', 'customer', 'True')
  CheckLine 'F12 KnowsTable of an unknown table' $f @('knows', 'NOSUCH', 'False')
  $e1 = Ask @('excepted', $r1, 'repo-caption-drift', 'uCust.qryCust', 'CUSTOMER', 'NAME')
  CheckLine 'F13 DL_EXCEPTIONS silences its finding' $e1 @('excepted', 'excepted')
  $e2 = Ask @('excepted', $r1, 'repo-size-drift', 'uCust.qryCust', 'CUSTOMER', 'NAME')
  CheckLine 'F14 control: another rule is kept' $e2 @('excepted', 'kept')
  $m = Ask @('facts', (Join-Path $work 'missing.dlrepo'))
  V163-Check 'F15 a missing repository gives nil' ([bool](@($m | Where-Object { $_ -like "facts`tnil`t*" }).Count)) ($m -join ' / ')
  $emptySpec = Join-Path $work 'empty.spec'
  [IO.File]::WriteAllText($emptySpec, "# no rows`r`n")
  $r2 = NewRepo 'empty.dlrepo' $emptySpec
  $m2 = Ask @('facts', $r2)
  V163-Check 'F16 a repository without DL_FIELDS_INFO rows gives nil' ([bool](@($m2 | Where-Object { $_ -like "facts`tnil`t*DL_FIELDS_INFO*" }).Count)) ($m2 -join ' / ')

  Write-Host '-- K keys'
  $ix = IndexWithRepo 'k' $null $true
  V163-Check 'K0 fixture indexed' ($ix.Rc -eq 0) $ix.Summary
  $k = Keys $ix
  CheckLine 'K1 located through the project config' $k @('facts', 'ok', 'repo.dlrepo')
  CheckLine 'K2 cached: the same instance on the next call' $k @('cached', 'True')
  CheckLine 'K3 the form: root object name, unit, RepoFormOf = the cached form' $k @('form', 'uCust.dfm', 'frmCust', 'uCust', 'True')
  CheckLine 'K4 field of a dataset whose lookup field matches a lookup row (and the DFM table agrees)' $k @('key', 'qryCustID', 'field', 'True', 'CUSTOMER', 'ID', '', 'False', 'qryCust', 'lookup-rows')
  CheckLine 'K5 field of a SQL-only dataset keyed by the grid rows of its view' $k @('key', 'qryOrdersORDER_NO', 'field', 'True', 'ORDERS', 'ORDER_NO', '', 'False', 'qryOrders', 'grid-rows')
  CheckLine 'K6 field of a SQL-only dataset keyed by its lookup rows' $k @('key', 'qryInvAMOUNT', 'field', 'True', 'INVOICE', 'AMOUNT', '', 'False', 'qryInv', 'lookup-rows')
  CheckLine 'K7 field of a dataset nothing names: unresolved' $k @('key', 'qryFreeX', 'field', 'False', '', 'X', '', 'False', 'qryFree', 'none')
  CheckLine 'K8 recorded column: its row table and recorded field' $k @('key', 'cxGrid1DBTableView1ORDER_NO', 'column', 'True', 'ORDERS', 'ORDER_NO', 'ORDER_NO', 'True', 'qryOrders', 'grid-rows')
  CheckLine 'K9 column the repository never read: the table of its view dataset' $k @('key', 'cxGrid1DBTableView1NEWCOL', 'column', 'True', 'ORDERS', 'NEWCOL', '', 'False', 'qryOrders', 'grid-rows')
  CheckLine 'K10 recorded column without TABLE_NAME: the table of its view dataset' $k @('key', 'cxGrid1DBTableView1NOTAB', 'column', 'True', 'ORDERS', 'NOTAB', 'NOTAB', 'True', 'qryOrders', 'grid-rows')
  CheckLine 'K11 recorded column on a conflicting dataset keeps its row table' $k @('key', 'cxGrid1DBTableView2BADCOL', 'column', 'True', 'ORDERS', 'BADCOL', 'BADCOL', 'True', 'qryBad', 'grid-rows')
  CheckLine 'K12 column bound to another module: unresolved' $k @('key', 'cxGrid1DBTableView3EXTCOL', 'column', 'False', '', 'EXTCOL', '', 'False', '', 'none')
  CheckLine 'K13 DFM table and grid rows disagree: conflict, silent' $k @('dstable', 'qryBad', 'conflict', '', 'uCust.qryBad')
  CheckLine 'K14 lookup dataset with no own facts: none' $k @('dstable', 'qryCity', 'none', '', 'uCust.qryCity')
  CheckLine 'K15 dataset key for DL_EXCEPTIONS' $k @('dstable', 'qryCust', 'lookup-rows', 'CUSTOMER', 'uCust.qryCust')

  Write-Host '-- P positive controls'
  $ixp = IndexWithRepo 'p' { param($d) $p = Join-Path $d 'uCust.dfm'; $t = [IO.File]::ReadAllText($p); $t = $t.Replace("  object qryBad: TFDQuery`r`n    UpdateOptions.UpdateTableName = 'CUSTOMER'`r`n", "  object qryBad: TFDQuery`r`n"); [IO.File]::WriteAllText($p, $t) } $true
  $kp = Keys $ixp
  CheckLine 'P1 without the DFM table the conflict resolves to the grid rows' $kp @('dstable', 'qryBad', 'grid-rows', 'ORDERS', 'uCust.qryBad')
  $ixn = IndexWithRepo 'n' $null $false
  $kn = Keys $ixn
  CheckLine 'P2 no repository configured: silent (nil)' $kn @('facts', 'nil')
}
catch {
  V163-Check "runner exception: $($_.Exception.Message)" $false
}
V163-Finish 'run_v164_R0_repofacts' $work -Keep:$KeepScratch
