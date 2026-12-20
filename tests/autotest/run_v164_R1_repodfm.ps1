<#
  run_v164_R1_repodfm.ps1 -- 1.64 lane R1 REPO-DFM: the six DFM-side field repository rules of DRagLint.V164.REPO.Dfm
  (PLAN-RULES-165 A1-A5, A14) on tests\fixtures\repo-dfm\form1, through tests\V164RepoDfmTests.exe.
    A1 repo-caption-drift             A2 repo-grid-column-unknown-field   A3 repo-persistent-field-unknown
    A4 repo-required-not-honoured     A5 repo-size-drift                   A14 repo-update-table-drift
  Per rule: TRIGGER (the finding, on the right component and the right property line), CONTROL (the neighbours that
  must stay silent), and a POSITIVE CONTROL (change the repository, the finding goes: the rule really reads it).
  Also: silent without a repository, --rule narrowing, DL_EXCEPTIONS.
  Needs tests\V164RepoDfmTests.exe (build\_build_v164_repodfm_tests_local.bat) and tests\V164RepoFactsTests.exe
  (R0, the build-repo fixture builder). pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Tester = '', [string]$Builder = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if ($Tester -eq '') { $Tester = Join-Path $repo 'tests\V164RepoDfmTests.exe' }
if ($Builder -eq '') { $Builder = Join-Path $repo 'tests\V164RepoFactsTests.exe' }
foreach ($p in @($Exe, $Tester, $Builder)) { if (-not (Test-Path $p)) { Write-Host "missing $p" -ForegroundColor Red; exit 2 } }
$work = V163-NewWork 'r1'
$env:PATH = (Split-Path -Parent $Exe) + ';' + $env:PATH   # the test exes load sqlite3.dll from the engine folder
$fixture = Join-Path $repo 'tests\fixtures\repo-dfm\form1'
$RCD = 'repo-caption-drift'; $RGC = 'repo-grid-column-unknown-field'; $RPF = 'repo-persistent-field-unknown'
$RRQ = 'repo-required-not-honoured'; $RSZ = 'repo-size-drift'; $RUT = 'repo-update-table-drift'

function Run([string]$Tool, [string[]]$A) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Tool @A 2>&1 }
  return @($out | ForEach-Object { "$_" })
}
# finding lines: finding, rule, file, line, col, endcol, component, message
function Found([string[]]$Lines, [string]$Rule) {
  return @($Lines | Where-Object { $_.StartsWith("finding`t$Rule`t") } | ForEach-Object { $f = $_ -split "`t"; [pscustomobject]@{ Rule = $f[1]; File = $f[2]; Line = [int]$f[3]; Col = [int]$f[4]; EndCol = [int]$f[5]; Comp = $f[6]; Msg = $f[7] } })
}
function Names([object[]]$F) { return (@($F | ForEach-Object { $_.Comp } | Sort-Object) -join ',') }
function DfmLineOf([string]$Dfm, [string]$Comp, [string]$Prop) {
  $lines = [IO.File]::ReadAllLines($Dfm); $in = $false
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match "^\s*object $Comp\b") { $in = $true; if ($Prop -eq '') { return $i + 1 }; continue }
    if ($in -and $lines[$i] -match "^\s*$([regex]::Escape($Prop)) = ") { return $i + 1 }
    if ($in -and $lines[$i] -match '^\s*(end|object )') { return -1 }
  }
  return -1
}
function NewRepo([string]$Name, [string]$Spec) {
  $r = Join-Path $work $Name
  $o = Run $Builder @('build-repo', $r, $Spec)
  if (-not (@($o | Where-Object { $_ -like "built`t*" }).Count)) { Write-Host "build-repo failed: $($o -join ' / ')" -ForegroundColor Red }
  return $r
}
function Setup([string]$Name, [scriptblock]$EditSpec, [bool]$WithConfig) {
  $src = Join-Path $work ($Name + '-src')
  Copy-Item -Recurse $fixture $src
  if ($EditSpec) { $sp = Join-Path $src 'repo.spec'; [IO.File]::WriteAllText($sp, (& $EditSpec ([IO.File]::ReadAllText($sp)))) }
  $ix = V163-Index $Exe $src $work $Name
  if ($WithConfig) {
    $cfgDir = Join-Path $ix.Dir '_D-RAG'
    New-Item -ItemType Directory -Force $cfgDir | Out-Null
    [IO.File]::WriteAllText((Join-Path $cfgDir 'drag-lint-project.json'), '{ "fieldRepository": "repo.dlrepo" }')
    $tmp = NewRepo "$Name-tmp.dlrepo" (Join-Path $ix.Dir 'repo.spec')
    Move-Item $tmp (Join-Path $ix.Dir 'repo.dlrepo')
  }
  return $ix
}
function Lint($Ix, [string]$Rule = '') {
  $a = @('lint', $Ix.Db, '--project', (Join-Path $Ix.Dir 'RepoLint.dproj'))
  if ($Rule -ne '') { $a += @('--rule', $Rule) }
  return Run $Tester $a
}
function CheckSet([string]$Name, [string[]]$Lines, [string]$Rule, [string]$Want) {
  $got = Names (Found $Lines $Rule)
  V163-Check $Name ($got -ceq $Want) "want [$Want] got [$got]"
}
function CheckAt([string]$Name, [object[]]$F, [string]$Comp, [string]$Prop, [string]$Dfm) {
  $hit = @($F | Where-Object { $_.Comp -ceq $Comp })
  $want = DfmLineOf $Dfm $Comp $Prop
  V163-Check $Name ($hit.Count -eq 1 -and $want -gt 0 -and $hit[0].Line -eq $want -and $hit[0].Col -gt 0 -and $hit[0].EndCol -gt $hit[0].Col) "want line $want got $(@($hit | ForEach-Object { "$($_.Line):$($_.Col)-$($_.EndCol)" }) -join ';')"
}
function CountFindings([string[]]$Lines) { return @($Lines | Where-Object { $_.StartsWith("finding`t") }).Count }

try {
  Write-Host '-- T trigger + control (fixture as is)'
  $ix = Setup 't' $null $true
  V163-Check 'T0 fixture indexed' ($ix.Rc -eq 0) $ix.Summary
  $all = Lint $ix
  V163-Check 'T1 repository found' (@($all | Where-Object { $_ -ceq "facts`tok" }).Count -eq 1) ($all -join ' / ')
  $dfm = Join-Path $ix.Dir 'uCust.dfm'
  # positive-control: repo-caption-drift
  CheckSet 'A1 caption drift: field label and column caption (CODE excepted, REGION / QTY same, ID label = field name)' $all $RCD 'cxGrid1DBTableView1ORDER_NO,qryCustNAME'
  # positive-control: repo-grid-column-unknown-field
  CheckSet 'A2 grid column unknown: unread NEWCOL and recorded BADCOL (ORDER_NO / NOTAB / QTY / REF known)' $all $RGC 'cxGrid1DBTableView1NEWCOL,cxGrid1DBTableView2BADCOL'
  # positive-control: repo-persistent-field-unknown
  CheckSet 'A3 persistent field unknown: GONE (CALCX calculated, lookups, unresolved datasets silent)' $all $RPF 'qryCustGONE'
  # positive-control: repo-required-not-honoured
  CheckSet 'A4 required not honoured: NAME (ID has a sequence, REGION Required, CODE nullable)' $all $RRQ 'qryCustNAME'
  # positive-control: repo-size-drift
  CheckSet 'A5 size drift: field Size 20 vs 40 and column MaxLength 10 vs 12 (CODE, REGION, REFOK equal)' $all $RSZ 'cxGrid1DBTableView1REF,qryCustNAME'
  # positive-control: repo-update-table-drift
  CheckSet 'A14 update table drift: qryBad (CUSTOMER vs grid ORDERS); qryOrders ORDERS, qryCust no grid rows silent' $all $RUT 'qryBad'
  CheckAt 'A1 position: DisplayLabel line of qryCustNAME' (Found $all $RCD) 'qryCustNAME' 'DisplayLabel' $dfm
  CheckAt 'A1 position: Caption line of the column' (Found $all $RCD) 'cxGrid1DBTableView1ORDER_NO' 'Caption' $dfm
  CheckAt 'A2 position: DataBinding.FieldName line' (Found $all $RGC) 'cxGrid1DBTableView1NEWCOL' 'DataBinding.FieldName' $dfm
  CheckAt 'A3 position: FieldName line' (Found $all $RPF) 'qryCustGONE' 'FieldName' $dfm
  CheckAt 'A4 position: Required absent -> the component line' (Found $all $RRQ) 'qryCustNAME' '' $dfm
  CheckAt 'A5 position: Size line' (Found $all $RSZ) 'qryCustNAME' 'Size' $dfm
  CheckAt 'A5 position: Properties.MaxLength line' (Found $all $RSZ) 'cxGrid1DBTableView1REF' 'Properties.MaxLength' $dfm
  CheckAt 'A14 position: UpdateTableName line' (Found $all $RUT) 'qryBad' 'UpdateOptions.UpdateTableName' $dfm
  $bad = @($all | Where-Object { $_.StartsWith("finding`t") -and ($_ -notmatch "`tuCust\.dfm`t" -or ($_ -split "`t")[7] -eq '') })
  V163-Check 'F1 nine findings, each with the dfm file and a message' ((CountFindings $all) -eq 9 -and $bad.Count -eq 0) "$(CountFindings $all) findings, $($bad.Count) malformed"

  Write-Host '-- N narrowing'
  $n = Lint $ix $RSZ
  V163-Check 'N1 --rule narrows to one rule' ((CountFindings $n) -eq 2 -and @($n | Where-Object { $_.StartsWith("finding`t$RSZ`t") }).Count -eq 2) ($n -join ' / ')

  Write-Host '-- P positive controls (the repository changes, the finding goes or appears)'
  $ixp = Setup 'p' { param($t) $t.Replace('FIELD_NAME=NAME|DISPLAY_LABEL=Customer|NULL_FLAG=1|CHAR_LENGTH=40', 'FIELD_NAME=NAME|DISPLAY_LABEL=Cust no|NULL_FLAG=0|CHAR_LENGTH=20').Replace('FIELD_NAME=CODE|PROP=', 'FIELD_NAME=NOCODE|PROP=') } $true
  $p = Lint $ixp
  CheckSet 'P1 A1: repository label = the DFM label -> qryCustNAME gone; CODE (exception moved away) now drifts' $p $RCD 'cxGrid1DBTableView1ORDER_NO,qryCustCODE'
  CheckSet 'P2 A4: NAME nullable in the repository -> no finding' $p $RRQ ''
  CheckSet 'P3 A5: CHAR_LENGTH 20 = Size 20 -> only the column REF remains' $p $RSZ 'cxGrid1DBTableView1REF'
  $ixq = Setup 'q' { param($t) $t.Replace("DL_FIELDS_INFO|TABLE_NAME=CUSTOMER|FIELD_NAME=CODE|DISPLAY_LABEL=Customer code|CHAR_LENGTH=10|FIELD_KIND=1`r`n", '').Replace("DL_FIELDS_INFO|TABLE_NAME=ORDERS|FIELD_NAME=QTY|DISPLAY_LABEL=Quantity|FIELD_KIND=1`r`n", '').Replace("DL_DATASETS_INFO|DS_ID=2|UPDATE_TABLE_NAME=ORDERS|KEY_FIELD=ORDER_NO`r`n", '') } $true
  $q = Lint $ixq
  CheckSet 'P4 A3: CODE is gone from the repository -> qryCustCODE is now unknown too' $q $RPF 'qryCustCODE,qryCustGONE'
  CheckSet 'P5 A2: QTY is gone from the repository -> the QTY column is unknown too' $q $RGC 'cxGrid1DBTableView1NEWCOL,cxGrid1DBTableView1QTY,cxGrid1DBTableView2BADCOL'
  CheckSet 'P6 A14: no DL_DATASETS_INFO row for ORDERS -> silent' $q $RUT ''
  $ixr = Setup 'r' $null $true
  $dr = Join-Path $ixr.Dir 'uCust.dfm'
  $txt = [IO.File]::ReadAllText($dr)
  [IO.File]::WriteAllText($dr, $txt.Replace("  object qryOrders: TFDQuery`r`n    UpdateOptions.UpdateTableName = 'ORDERS'", "  object qryOrders: TFDQuery`r`n    UpdateOptions.UpdateTableName = 'INVOICE'"))
  Run $Exe @('index', $ixr.Dir, '--db', $ixr.Db) | Out-Null
  $r = Lint $ixr
  CheckSet 'P7 A14: qryOrders UpdateTableName INVOICE vs grid rows ORDERS -> a second finding appears' $r $RUT 'qryBad,qryOrders'

  Write-Host '-- L real lint-all (default config): the five OFF rules stay silent, repo-size-drift (ON) reports'
  # REVFIX-164 SF1: CheckProject computed and returned all six rules on every lint-all; the five OFF ones
  # (A1 A2 A3 A4 A14) must not reach the output unless enabled or named by --rule.
  $ixl = Setup 'l' $null $true
  function LintAll([string[]]$Extra) {
    $raw = Run $Exe (@('lint-all', '--db', $ixl.Db, '--project', (Join-Path $ixl.Dir 'RepoLint.dproj')) + $Extra + @('--json'))
    $txt = $raw -join "`n"; $i = $txt.IndexOf('[')
    if ($i -lt 0) { return ,@() }
    return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -notin 'library-rules-not-run', 'shared-unit-checks-withheld' } | ForEach-Object { "$($_.rule)" })
  }
  $la = LintAll @()
  $offIds = @($RPF, $RRQ, $RUT)   # 1.67 DEFAULTS167 flipped repo-caption-drift + repo-grid-column-unknown-field ON; three stay OFF
  $offHits = @($la | Where-Object { $offIds -contains $_ })
  V163-Check 'L1 plain lint-all: 0 findings of the three OFF repo DFM rules' ($offHits.Count -eq 0) "$($offHits.Count): $(($offHits | Sort-Object -Unique) -join ',')"
  V163-Check 'L2 plain lint-all: repo-size-drift (ON) still reports its 2 findings' (@($la | Where-Object { $_ -eq $RSZ }).Count -eq 2) "$(@($la | Where-Object { $_ -eq $RSZ }).Count)"
  $le = LintAll @('--enable', $RCD)
  V163-Check 'L3 lint-all --enable repo-caption-drift: it reports (positive control for L1)' (@($le | Where-Object { $_ -eq $RCD }).Count -eq 2) "$(@($le | Where-Object { $_ -eq $RCD }).Count)"
  $lr = LintAll @('--rule', $RUT)
  V163-Check 'L4 lint-all --rule repo-update-table-drift: an OFF rule named by --rule reports' (@($lr | Where-Object { $_ -eq $RUT }).Count -eq 1) "$(@($lr | Where-Object { $_ -eq $RUT }).Count)"

  Write-Host '-- G CheckProject gate (white-box: the OFF rules are not even computed)'
  function Project([string[]]$Extra) { return Run $Tester (@('lint', $ixl.Db, '--project', (Join-Path $ixl.Dir 'RepoLint.dproj'), '--check-project') + $Extra) }
  $g = Project @()
  V163-Check 'G1 CheckProject, default config: only the three ON rules are computed (size 2, caption 2, grid-column as found), none of the three OFF rules' (@(Found $g $RPF).Count -eq 0 -and @(Found $g $RRQ).Count -eq 0 -and @(Found $g $RUT).Count -eq 0 -and @(Found $g $RSZ).Count -eq 2 -and @(Found $g $RCD).Count -eq 2 -and (CountFindings $g) -eq (4 + @(Found $g $RGC).Count)) ($g -join ' / ')
  $ge = Project @('--enable', $RCD)
  V163-Check 'G2 CheckProject --enable repo-caption-drift: caption drift (2) + size drift (2)' ((CountFindings $ge) -eq (4 + @(Found $ge $RGC).Count) -and @(Found $ge $RCD).Count -eq 2) ($ge -join ' / ')
  $gr = Project @('--rule', $RUT)
  V163-Check 'G3 CheckProject --rule repo-update-table-drift: the OFF rule named by --rule is computed, nothing else' ((CountFindings $gr) -eq 1 -and @(Found $gr $RUT).Count -eq 1) ($gr -join ' / ')

  Write-Host '-- S silence'
  $ixn = Setup 'n' $null $false
  $s = Lint $ixn
  V163-Check 'S1 no repository configured: silent (facts nil, no finding)' (@($s | Where-Object { $_ -ceq "facts`tnil" }).Count -eq 1 -and (CountFindings $s) -eq 0) ($s -join ' / ')
}
catch {
  V163-Check "runner exception: $($_.Exception.Message)" $false
}
V163-Finish 'run_v164_R1_repodfm' $work -Keep:$KeepScratch
