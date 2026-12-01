#Requires -Version 7.3
<#
  run_v162_ORM3_FILL_CAPTION.ps1 -- drag-lint 1.62 lane ORM3-FILL (OC5): the OQ3 caption rule.

  PART 1  builds and runs tests\fieldrepo\CaptionRuleTests.dpr (DRagLint.FieldRepo.CaptionRule: IsDefaultCaption,
          NormaliseCaption, ChooseCaption, BestCaption; cases A..I of ORM3-FILL REPORT-0 section 5).
  PART 2  `repo read-dfm` on tests\fixtures\fieldrepo\caption wires the rule into DISPLAY_LABEL planning:
    C1  a label equal to the field name (case-insensitive) is no information: the insert carries no DISPLAY_LABEL (H)
    C2  a '~' label is stored normalised ('Min~pcs' -> 'Min pcs')
    C3  three datasets disagree: the caption most components state is checked, the other unchecked (F)
    C4  after apply, a real repository caption wins: a differing DFM label is an UNCHECKED update + warning (D)
    C5  an empty repository caption takes the DFM label, checked (A)
    C6  equal after normalising ('Min  pcs ' vs 'Min pcs') and equal ('Comment') = no change (C2, C)
  Run: pwsh -File tests\autotest\run_v162_ORM3_FILL_CAPTION.ps1 [-Exe <drag-lint.exe>] [-SkipUnit]
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$SkipUnit)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$ErrorActionPreference = 'Continue'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:Failed = $true }
}
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function Has($r, $text) { $r.Out.Contains($text) }
Write-Host '== v162 ORM3-FILL: OQ3 caption rule ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v162-caption-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
try {
  # ---- part 1 ----
  if (-not $SkipUnit) {
    $bat = Join-Path $Repo 'build\_build_fieldrepo_captionrule_tests_local.bat'
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $work + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    Check 'U0 the unit tests build' (($bl -match 'BUILD_EXITCODE=0') -and ($bl -notmatch 'Error: E\d+')) $blog
    $u = (& { $ErrorActionPreference = 'Continue'; & (Join-Path $work 'CaptionRuleTests.exe') 2>&1 | ForEach-Object { "$_" } } | ForEach-Object { "$_" })
    $uc = $LASTEXITCODE
    $u | Where-Object { $_ -match '^FAIL' } | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    $sum = ($u | Where-Object { $_ -match '^SUMMARY ' } | Select-Object -Last 1)
    Check "U1 unit tests ($sum)" (($uc -eq 0) -and ($sum -match 'pass=[1-9]\d* fail=0$')) $sum
  }
  # ---- part 2 ----
  $fix = Join-Path $Repo 'tests\fixtures\fieldrepo\caption'
  $x = Join-Path $work 'x.dlrepo'
  $null = Run @('repo', 'init', '--repo', $x)
  $a = Run @('repo', 'read-dfm', '--repo', $x, '--dfm', (Join-Path $fix 'uCapA.dfm'), '--direction', 'dfm-to-repo')
  Check 'C1 a label = the field name (any case) is not stored' (($a.Code -eq 0) -and ($a.Out -match '(?m)^\[\d+\] insert DL_FIELDS_INFO PARTS\|DESCR: [^\n]*$') -and -not ($a.Out -match 'PARTS\|DESCR: [^\n]*DISPLAY_LABEL')) $a.Out
  Check 'C2 a ~ label is stored normalised' ((Has $a 'PARTS|QTY:  -> FIELD_KIND=1; DISPLAY_LABEL=Min pcs;') -and -not (Has $a 'Min~pcs')) $a.Out
  Check 'C3 disagreeing datasets: the most stated caption checked, the other unchecked' ((Has $a "PARTS|NOTE DISPLAY_LABEL:  -> Remark`n  (unchecked)") -and ($a.Out -match "PARTS\|NOTE DISPLAY_LABEL:  -> Comment(`n\[|`nwarning)") -and (Has $a 'direction dfm-to-repo, 6 changes, 0 blocked, 1 unchecked')) $a.Out
  $ap = Run @('repo', 'read-dfm', '--repo', $x, '--dfm', (Join-Path $fix 'uCapA.dfm'), '--direction', 'dfm-to-repo', '--apply')
  Check 'C3b apply writes the 5 checked changes' (($ap.Code -eq 0) -and (Has $ap 'applied: 5 changes')) $ap.Out
  $b = Run @('repo', 'read-dfm', '--repo', $x, '--dfm', (Join-Path $fix 'uCapB.dfm'), '--direction', 'dfm-to-repo')
  Check 'C4 a real repository caption wins: unchecked update + warning' ((Has $b "PARTS|PARTNO DISPLAY_LABEL: Part number -> Part no.`n  (unchecked)") -and (Has $b 'PARTS.PARTNO DISPLAY_LABEL: repository caption kept (OQ3)')) $b.Out
  Check 'C5 an empty repository caption takes the DFM label, checked' ($b.Out -match "PARTS\|DESCR DISPLAY_LABEL:  -> Description(`n\[|`nwarning|`ndry)") $b.Out
  Check 'C6 equal after normalising / equal = no change' ((-not (Has $b 'PARTS|QTY DISPLAY_LABEL')) -and (-not (Has $b 'PARTS|NOTE DISPLAY_LABEL')) -and (Has $b 'direction dfm-to-repo, 2 changes, 0 blocked, 1 unchecked')) $b.Out
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
if ($script:Failed) { Write-Host 'V162 ORM3-FILL CAPTION: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'V162 ORM3-FILL CAPTION: PASS' -ForegroundColor Green
exit 0
