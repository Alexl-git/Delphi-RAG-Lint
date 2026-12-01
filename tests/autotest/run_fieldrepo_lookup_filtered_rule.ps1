#Requires -Version 7.3
<#
  run_fieldrepo_lookup_filtered_rule.ps1 -- rule `lookup-source-filtered` end to end (1.62 lane LOOKUP-LINT, spec 4.1):
  a lookup field whose current dataset is filtered gives one warning anchored at the field declaration; a dl:ok
  marker (hash from `repo lookup-source`) suppresses it; the rule is OFF by default; a marker on a field that is no
  longer filtered is reported by review-marker-unused. Fixtures: tests\fixtures\fieldrepo\lookupsrc\
  current-filtered-warning, stored-filtered-accepted (copied to a temp folder; the tree is never written).

  Parameters:
    -Repo    repo root (default: two levels above this script)
    -Engine  drag-lint.exe to run (default: the checkout's src\cli\Win64\Debug build, which carries the rule)
#>
[CmdletBinding()]
param([string]$Repo = '', [string]$Engine = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Engine) { $Engine = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
Write-Host '== v162 LOOKUP-LINT: rule lookup-source-filtered ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Engine)) { Write-Host "FIELDREPO LOOKUP FILTERED RULE: FAIL -- engine not found: $Engine" -ForegroundColor Red; exit 1 }
$work = Join-Path $env:TEMP "drag-lint-v162-lookupfilt-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
$script:fail = 0
function Test-Check([string]$Name, [bool]$Ok, [string]$Detail) {
  if ($Ok) { Write-Host "  PASS $Name" } else { Write-Host "  FAIL $Name $Detail" -ForegroundColor Red; $script:fail++ }
}
function Invoke-Engine([string[]]$EngineArgs) {
  & { $ErrorActionPreference = 'Continue'; & $Engine @EngineArgs 2>&1 }
}
function Initialize-Fixture([string]$Name, [string]$As = $Name) {
  $dir = Join-Path $work $As
  Copy-Item -LiteralPath (Join-Path $Repo "tests\fixtures\fieldrepo\lookupsrc\$Name") -Destination $dir -Recurse
  New-Item -ItemType Directory -Path (Join-Path $dir '_D-RAG') -Force | Out-Null
  [IO.File]::WriteAllText((Join-Path $dir '_D-RAG\drag-lint-project.json'), '{"fieldRepository":"fix.dlrepo"}', [Text.Encoding]::ASCII)
  $repoFile = Join-Path $dir 'fix.dlrepo'
  $null = Invoke-Engine @('repo', 'init', '--repo', $repoFile)
  $null = Invoke-Engine @('repo', 'read-dfm', '--repo', $repoFile, '--dfm', (Join-Path $dir 'forms\uOrders.dfm'), '--direction', 'dfm-to-repo', '--apply')
  $db = Join-Path $dir '_D-RAG\LookupFix.sqlite'
  $null = Invoke-Engine @('index', '--project', (Join-Path $dir 'LookupFix.dpr'), '--db', $db)
  return [pscustomobject]@{ Dir = $dir; Db = $db; Repo = $repoFile; Pas = (Join-Path $dir 'forms\uOrders.pas'); Dfm = (Join-Path $dir 'forms\uOrders.dfm') }
}
function Get-Findings($Fix, [string[]]$Extra) {
  $out = Invoke-Engine (@('lint-project', '--db', $Fix.Db, '--rule', 'lookup-source-filtered', '--json') + $Extra)
  $text = ($out | ForEach-Object { "$_" }) -join "`n"
  $m = [regex]::Match($text, '(?m)^\[\s*(\r?\n)')
  $start = if ($m.Success) { $m.Index } else { -1 }
  if ($start -lt 0) { return @() }
  try { return @($text.Substring($start) | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return @() }
}
try {
  # ---- 1. the warning ----
  $a = Initialize-Fixture 'current-filtered-warning'
  $f = Get-Findings $a @()
  $one = @($f | Where-Object { $_.rule_id -eq 'lookup-source-filtered' -or $_.rule -eq 'lookup-source-filtered' })
  Test-Check 'current filtered holder: exactly one finding' ($one.Count -eq 1) ("count=" + $one.Count)
  if ($one.Count -eq 1) {
    $decl = (Select-String -LiteralPath $a.Pas -Pattern 'qryOrdersUNITNAME: TStringField' | Select-Object -First 1).LineNumber
    Test-Check 'anchored at the field declaration line (start_line)' ($one[0].start_line -eq $decl) ("start_line=" + $one[0].start_line + " want $decl")
    Test-Check 'message names dataset.field, holder and table' ($one[0].message -match 'lookup field qryOrders\.UNITNAME takes its values from qryLocal, which may not hold every row of UNITS') $one[0].message
    Test-Check 'severity warning' ($one[0].severity -eq 'warning') $one[0].severity
  }
  # ---- 2. OFF by default: lint-project without --rule is silent ----
  $outDefault = (Invoke-Engine @('lint-project', '--db', $a.Db, '--json')) -join "`n"
  Test-Check 'OFF by default (no --rule, no --enable): no finding' ($outDefault -notmatch 'lookup-source-filtered') ''
  # ---- 3. the marker suppresses it (hash from the resolver) ----
  $b = Initialize-Fixture 'stored-filtered-accepted'
  $res = (Invoke-Engine @('repo', 'lookup-source', '--repo', $b.Repo, '--form', $b.Dfm, '--db', $b.Db)) -join "`n"
  $m = [regex]::Match($res, 'dl:ok lookup-source-filtered@([0-9a-f]+)')
  Test-Check 'repo lookup-source prints the marker text with a hash' $m.Success $res
  if ($m.Success) {
    # control (REVFIX-B S7): the same fixture WITHOUT the marker reports exactly one finding, so the 0 below cannot come from an engine or JSON error (Get-Findings returns @() on both)
    $f1 = @(Get-Findings $b @() | Where-Object { ($_.rule_id -eq 'lookup-source-filtered') -or ($_.rule -eq 'lookup-source-filtered') })
    Test-Check 'no marker: exactly one finding (control for the suppression check)' ($f1.Count -eq 1) ('count=' + $f1.Count)
    $lines = [IO.File]::ReadAllLines($b.Pas)
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -match 'qryOrdersUNITNAME: TStringField;') {
        $lines[$i] = $lines[$i] + '  // dl:ok lookup-source-filtered@' + $m.Groups[1].Value + ' -- REVIEWED 2026-12-01: active units only'
      }
    }
    [IO.File]::WriteAllText($b.Pas, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
    $null = Invoke-Engine @('index', '--project', (Join-Path $b.Dir 'LookupFix.dpr'), '--db', $b.Db)
    $f2 = @(Get-Findings $b @() | Where-Object { ($_.rule_id -eq 'lookup-source-filtered') -or ($_.rule -eq 'lookup-source-filtered') })
    Test-Check 'marker on the declaration: finding suppressed' ($f2.Count -eq 0) ("count=" + $f2.Count)
    # ---- 4. the marker goes unused once the holder is proved (qryLocal unfiltered) ----
    $code = [IO.File]::ReadAllText($b.Pas).Replace("  qryLocal.Filter := 'ID = 1';`r`n  qryLocal.Filtered := True;`r`n", '')
    [IO.File]::WriteAllText($b.Pas, $code, [Text.Encoding]::ASCII)
    $null = Invoke-Engine @('index', '--project', (Join-Path $b.Dir 'LookupFix.dpr'), '--db', $b.Db)
    $out4 = (Invoke-Engine @('lint', $b.Pas, '--db', $b.Db, '--enable', 'lookup-source-filtered,review-marker-unused,review-marker-stale', '--json')) -join "`n"
    Test-Check 'holder no longer filtered: the marker is reported unused or stale' ($out4 -match 'review-marker-(unused|stale)') $out4
  }
  # ---- 5. (REVFIX-B S15) an indexed DFM that is gone from disk is skipped, the run does not abort ----
  $c = Initialize-Fixture 'current-filtered-warning' 'deleted-dfm'
  $before = @(Get-Findings $c @() | Where-Object { ($_.rule_id -eq 'lookup-source-filtered') -or ($_.rule -eq 'lookup-source-filtered') })
  Test-Check 'deleted-DFM control: the finding is there while the DFM exists' ($before.Count -eq 1) ('count=' + $before.Count)
  [IO.File]::Delete($c.Dfm)
  $out5 = (Invoke-Engine @('lint-project', '--db', $c.Db, '--rule', 'lookup-source-filtered', '--json')) -join [Environment]::NewLine
  Test-Check 'DFM deleted after indexing: no exception, a JSON array comes back' (($out5 -notmatch 'EFOpenError|EInOutError|Exception|Access violation') -and ($out5 -match '(?m)^\[')) $out5
  # ---- 6. (REVFIX-B S15) a DFM that exists but cannot be opened (another process holds it) is skipped too ----
  $d = Initialize-Fixture 'current-filtered-warning' 'locked-dfm'
  $lock = [IO.File]::Open($d.Dfm, 'Open', 'Read', 'None')
  try {
    $out6 = (Invoke-Engine @('lint-project', '--db', $d.Db, '--rule', 'lookup-source-filtered', '--json')) -join [Environment]::NewLine
  } finally { $lock.Dispose() }
  Test-Check 'DFM locked by another process: no exception, a JSON array comes back' (($out6 -notmatch 'EFOpenError|EInOutError|Exception|Access violation') -and ($out6 -match '(?m)^\[')) $out6
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
if ($script:fail -gt 0) { Write-Host "FIELDREPO LOOKUP FILTERED RULE: FAIL -- $($script:fail) check(s)" -ForegroundColor Red; exit 1 }
Write-Host 'FIELDREPO LOOKUP FILTERED RULE: PASS' -ForegroundColor Green
exit 0
