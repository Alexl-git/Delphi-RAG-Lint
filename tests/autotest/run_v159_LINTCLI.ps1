#Requires -Version 7.3
<#
  run_v159_LINTCLI.ps1 -- lane LINTCLI (1.59):
    T1  a baseline fingerprint uses ONE canonical path (INBOX-baseline-fingerprint-path-spelling): a baseline
        written by `lint <relative>` is honoured by `lint <full path>` and by lint-all, and the other way round;
        a baseline an older engine wrote (absolute path, as lint-all spelled it) keeps matching.
    T2  `lint-all --changed-since <rev>` also narrows the review-marker-* findings (they are made after the
        first narrowing, inside FinalizeAndOutput).
  Every positive control runs first, so a narrowed answer is not an empty one. A missing engine or git is a FAIL.

  Parameters: -Repo (default two levels up), -Engine (default <Repo>\src\cli\Win64\Debug\drag-lint.exe),
              -Work (scratch, under no .git), -Keep
#>
[CmdletBinding()]
param([string]$Repo = '', [string]$Engine = '', [string]$Work = '', [switch]$Keep)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Engine) { $Engine = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
if (-not $Work) { $Work = Join-Path ([IO.Path]::GetTempPath()) "drag-lint-v159-lintcli-$PID" }
$ErrorActionPreference = 'Stop'
$script:pass = 0
$script:fail = 0
function Check([string]$pName, [bool]$pOk, [string]$pDetail = '') {
  if ($pOk) { $script:pass++; Write-Host "  ok    $pName" }
  else { $script:fail++; Write-Host "  FAIL  $pName  $pDetail" -ForegroundColor Red }
}
function Invoke-Engine([string]$pFolder, [string[]]$pArguments) {
  Push-Location -LiteralPath $pFolder
  try {
    $out = & { $ErrorActionPreference = 'Continue'; & $Engine @pArguments 2>$null | ForEach-Object { "$_" } } | Out-String
    return [pscustomobject]@{ Code = $LASTEXITCODE; Out = [string]$out }
  } finally { Pop-Location }
}
function Get-Findings($pRun) { try { return @($pRun.Out | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return @() } }
# REV-159 T1: the count a baseline run LEFT, or -1 when the run failed or its output is not a JSON array --
# so a "honours baseline" check ($n -eq 0) cannot pass on an engine error or a refused baseline.
# lint exits non-zero when findings remain, so exit 0 is demanded only of a run that left none.
function Get-LeftCount($pRun) {
  try { $j = $pRun.Out | ConvertFrom-Json -NoEnumerate } catch { return -1 }
  if ($j -isnot [array]) { return -1 }
  if (($j.Count -eq 0) -and ($pRun.Code -ne 0)) { return -1 }
  return $j.Count
}
function Write-Ascii([string]$pPath, [string]$pText) { [IO.File]::WriteAllText($pPath, ($pText -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII) }
function Invoke-Git([string]$pFolder, [string[]]$pArguments) {
  Push-Location -LiteralPath $pFolder
  try {
    $o = & { $ErrorActionPreference = 'Continue'; & git @pArguments 2>&1 | ForEach-Object { "$_" } } | Out-String
    if ($LASTEXITCODE -ne 0) { throw "git $($pArguments -join ' ') failed: $o" }
    return $o.Trim()
  } finally { Pop-Location }
}
# the fingerprint an engine before 1.59 wrote: sha256 of rule|lowercase path as typed|trimmed line text (+ #0 ordinal)
function Get-OldFingerprint([string]$pRule, [string]$pPath, [string]$pLineText, [int]$pOrdinal) {
  $raw = $pRule.ToLowerInvariant() + '|' + $pPath.Replace('/', '\').ToLowerInvariant() + '|' + $pLineText
  if ($pOrdinal -gt 0) { $raw += [string][char]0 + $pOrdinal }
  $sha = [Security.Cryptography.SHA256]::Create()
  return -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($raw)) | ForEach-Object { $_.ToString('x2') })
}

$unit = @'
unit Invoices;

interface

function AddTax(pValue: Integer): Integer;
procedure PrintAll;

implementation

function AddTax(pValue: Integer): Integer;
begin
  Result:= pValue * 119 div 100;
end;

procedure PrintAll;
begin
  try
    WriteLn(AddTax(100));
  except
  end;
end;

end.
'@

function Test-Baseline {
  Write-Host '-- T1 baseline path spelling --'
  $dir = Join-Path $Work 'bl'; [void][IO.Directory]::CreateDirectory($dir)
  Write-Ascii (Join-Path $dir 'Invoices.pas') $unit
  $db = Join-Path $dir 'fix.sqlite'
  $full = Join-Path $dir 'Invoices.pas'
  Check 'index' ((Invoke-Engine $dir @('index', '.', '--db', $db)).Code -eq 0)
  $la = @('lint-all', '--db', $db, '--library-db', 'none', '--json')
  $ctl = @(Get-Findings (Invoke-Engine $dir @('lint', 'Invoices.pas', '--db', $db, '--json'))).Count
  Check "CONTROL lint finds findings ($ctl)" ($ctl -ge 2)
  $ctlAll = @(Get-Findings (Invoke-Engine $dir $la)).Count
  Check "CONTROL lint-all finds findings ($ctlAll)" ($ctlAll -ge $ctl)

  [void](Invoke-Engine $dir @('lint', 'Invoices.pas', '--db', $db, '--write-baseline', 'rel.json'))
  Check 'relative baseline file written' (Test-Path -LiteralPath (Join-Path $dir 'rel.json'))
  $n = Get-LeftCount (Invoke-Engine $dir @('lint', 'Invoices.pas', '--db', $db, '--baseline', 'rel.json', '--json'))
  Check 'lint <rel> honours rel baseline (same spelling)' ($n -eq 0) "left $n"
  $n = Get-LeftCount (Invoke-Engine $dir @('lint', $full, '--db', $db, '--baseline', 'rel.json', '--json'))
  Check 'lint <full path> honours rel baseline' ($n -eq 0) "left $n"
  $n = Get-LeftCount (Invoke-Engine $dir ($la + @('--baseline', 'rel.json')))
  Check 'lint-all honours rel baseline for the findings lint wrote' (($n -ge 0) -and ($n -le ($ctlAll - $ctl))) "left $n of $ctlAll (lint wrote $ctl)"

  [void](Invoke-Engine $dir @('lint-all', '--db', $db, '--library-db', 'none', '--write-baseline', 'all.json'))
  $n = Get-LeftCount (Invoke-Engine $dir ($la + @('--baseline', 'all.json')))
  Check 'lint-all honours all baseline' ($n -eq 0) "left $n"
  $n = Get-LeftCount (Invoke-Engine $dir @('lint', 'Invoices.pas', '--db', $db, '--baseline', 'all.json', '--json'))
  Check 'lint <rel> honours lint-all baseline' ($n -eq 0) "left $n"
  $n = Get-LeftCount (Invoke-Engine $dir @('lint', $full, '--db', $db, '--baseline', 'all.json', '--json'))
  Check 'lint <full path> honours lint-all baseline' ($n -eq 0) "left $n"

  # backward compatibility: a baseline an older engine wrote (absolute path as lint-all spelled it)
  $lines = [IO.File]::ReadAllLines($full)
  $seen = @{}; $fps = @()
  foreach ($f in (Get-Findings (Invoke-Engine $dir $la))) {
    $text = if ($f.start_line -ge 1) { $lines[$f.start_line - 1].Trim() } else { '' }
    $key = $f.rule.ToLowerInvariant() + '|' + $f.file_path.ToLowerInvariant() + '|' + $text
    $k = 0; if ($seen.ContainsKey($key)) { $k = $seen[$key] }; $seen[$key] = $k + 1
    $fps += (Get-OldFingerprint $f.rule $f.file_path $text $k)
  }
  [IO.File]::WriteAllText((Join-Path $dir 'old.json'), (@{ version = 1; fingerprints = $fps } | ConvertTo-Json -Compress))
  $n = Get-LeftCount (Invoke-Engine $dir ($la + @('--baseline', 'old.json')))
  Check "BACKCOMPAT old absolute-path baseline still matches in lint-all ($($fps.Count) fingerprints)" ($n -eq 0) "left $n"
  $n = Get-LeftCount (Invoke-Engine $dir @('lint', $full, '--db', $db, '--baseline', 'old.json', '--json'))
  Check 'BACKCOMPAT old baseline matches lint <full path>' ($n -eq 0) "left $n"
  # REV-159 S5: a 1.58 baseline written by `lint Invoices.pas --write-baseline` hashed the RELATIVE spelling
  $seen = @{}; $fpsRel = @(); $relCount = 0
  foreach ($f in (Get-Findings (Invoke-Engine $dir @('lint', 'Invoices.pas', '--db', $db, '--json')))) {
    $text = if ($f.start_line -ge 1) { $lines[$f.start_line - 1].Trim() } else { '' }
    $key = $f.rule.ToLowerInvariant() + '|' + $f.file_path.ToLowerInvariant() + '|' + $text
    $k = 0; if ($seen.ContainsKey($key)) { $k = $seen[$key] }; $seen[$key] = $k + 1
    $fpsRel += (Get-OldFingerprint $f.rule $f.file_path $text $k)
    if (-not [IO.Path]::IsPathRooted($f.file_path)) { $relCount++ }
  }
  [IO.File]::WriteAllText((Join-Path $dir 'oldrel.json'), (@{ version = 1; fingerprints = $fpsRel } | ConvertTo-Json -Compress))
  $n = Get-LeftCount (Invoke-Engine $dir @('lint', 'Invoices.pas', '--db', $db, '--baseline', 'oldrel.json', '--json'))
  Check "BACKCOMPAT old RELATIVE-path baseline still matches lint <rel> ($($fpsRel.Count) fingerprints, $relCount relative)" (($relCount -ge 1) -and ($n -eq 0)) "left $n"
  # negative control: a baseline of unrelated fingerprints leaves every finding (Get-LeftCount is not stuck at 0)
  [IO.File]::WriteAllText((Join-Path $dir 'none.json'), '{"version":1,"fingerprints":["0000"]}')
  $n = Get-LeftCount (Invoke-Engine $dir @('lint', 'Invoices.pas', '--db', $db, '--baseline', 'none.json', '--json'))
  Check "CONTROL an unrelated baseline leaves all $ctl findings" ($n -eq $ctl) "left $n"}

function Get-Unused($pRun) {
  return (@(Get-Findings $pRun | Where-Object { $_.rule -eq 'review-marker-unused' } | ForEach-Object { Split-Path -Leaf $_.file_path } | Sort-Object) -join ',')
}

function Test-Marker {
  Write-Host '-- T2 --changed-since narrows review-marker-unused --'
  $wc = Join-Path $Work 'cs'; [void][IO.Directory]::CreateDirectory($wc)
  $stale = "unit {0};`ninterface`nprocedure P{0};`nimplementation`nprocedure P{0};`nvar X: Integer;`nbegin`n  X:= 1; // dl:ok bare-except@dead -- REVIEWED 2026-11-29 nothing here to suppress`n  Inc(X);`nend;`nend.`n"
  Write-Ascii (Join-Path $wc 'OldUnit.pas') ($stale -f 'OldUnit')
  Write-Ascii (Join-Path $wc 'NewUnit.pas') "unit NewUnit;`ninterface`nprocedure PNewUnit;`nimplementation`nprocedure PNewUnit;`nvar X: Integer;`nbegin`n  Inc(X);`nend;`nend.`n"
  [void](Invoke-Git $wc @('init', '-q'))
  foreach ($kv in @(@('user.name', 'lc'), @('user.email', 'lc@example.invalid'), @('core.autocrlf', 'false'), @('commit.gpgsign', 'false'))) { [void](Invoke-Git $wc @('config', $kv[0], $kv[1])) }
  [void](Invoke-Git $wc @('add', '--', '.'))
  [void](Invoke-Git $wc @('commit', '-q', '-m', 'base'))
  # working copy change: NewUnit gets a stale marker (a changed line); OldUnit is untouched
  Write-Ascii (Join-Path $wc 'NewUnit.pas') ($stale -f 'NewUnit')
  $db = Join-Path $wc 'db\cs.sqlite'; [void][IO.Directory]::CreateDirectory((Split-Path -Parent $db))
  Check 'index' ((Invoke-Engine $wc @('index', $wc, '--db', $db)).Code -eq 0)
  $la = @('lint-all', '--db', $db, '--library-db', 'none', '--json')
  $all = Get-Unused (Invoke-Engine $wc $la)
  Check 'CONTROL no flag: both stale markers reported' ($all -eq 'NewUnit.pas,OldUnit.pas') $all
  $since = Get-Unused (Invoke-Engine $wc ($la + @('--changed-since', 'HEAD')))
  Check 'since HEAD: only the marker on the changed line' ($since -eq 'NewUnit.pas') $since
}

Write-Host '== v159 LINTCLI ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Engine)) { Write-Host "V159 LINTCLI: FAIL -- engine not found: $Engine" -ForegroundColor Red; exit 1 }
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Write-Host 'V159 LINTCLI: FAIL -- git is not on PATH' -ForegroundColor Red; exit 1 }
[void][IO.Directory]::CreateDirectory($Work)
$Work = (Get-Item -LiteralPath $Work).FullName
try { Test-Baseline; Test-Marker }
catch { $script:fail++; Write-Host "  FAIL  the runner stopped: $($_.Exception.Message)" -ForegroundColor Red }
finally {
  if (-not $Keep) {
    try {
      foreach ($f in [IO.Directory]::EnumerateFiles($Work, '*', [IO.SearchOption]::AllDirectories)) { [IO.File]::SetAttributes($f, [IO.FileAttributes]::Normal) }
      [IO.Directory]::Delete($Work, $true)
    } catch { Write-Host "  note: scratch folder left behind: $Work" }
  }
}
Write-Host "SUMMARY pass=$($script:pass) fail=$($script:fail)"
if ($script:fail -gt 0) { Write-Host 'V159 LINTCLI: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'V159 LINTCLI: PASS' -ForegroundColor Green
exit 0
