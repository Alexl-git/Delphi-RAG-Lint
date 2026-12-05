<#
  run_v167_lint_tests_concurrent.ps1 -- 1.67 lane TAILS167, row R8.

  tests\lint\run_lint_tests.ps1 used to copy repo rules\*.scm / *.json into <exe-dir>\rules -- the
  directory every other runner of the same exe READS its rule catalogue from -- so two copies of
  it (a battery runner and a lane running the same suite) wrote the same files at once (a battery
  copy hung 30 min). It now stages into a PRIVATE per-run folder and passes `--rules-dir` to every
  `lint` call; <exe-dir>\rules is never written.

  The guard:
    1. copies the engine into a private folder (exe, dlls, castlib, rules\ -- recursive) and
       ages every file under <copy>\rules to 2020-01-01, adds a sentinel file there, and REMOVES
       the empty-*.scm / empty-*.json rule files from the copy (so a run that passes can only
       have loaded them from somewhere else than <copy>\rules: the positive control);
    2. runs `run_lint_tests.ps1 -Exe <copy> -Filter empty-*` once serially, then TWO instances at
       the same time (Start-Process, bounded wait);
    3. asserts: every concurrent run exits with the serial run's code and prints the same
       `lint-tests: N pass / M fail / T total` line; N > 0; <copy>\rules is byte-for-byte
       untouched (same file set, sizes, SHA-256 and LastWriteTimeUtc, sentinel included); no
       private staging folder of those runs is left in %TEMP%.

  Expected RED on the base script: the old staging rewrites <copy>\rules (timestamps, new files).
  Exit 0 = every check passed.

  Usage: pwsh -File tests\autotest\run_v167_lint_tests_concurrent.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param(
  [string] $Exe = 'third_party\dll-win64\drag-lint.exe',
  [int]    $TimeoutSec = 900
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$exeSrc = if ([IO.Path]::IsPathRooted($Exe)) { $Exe } else { Join-Path $repo $Exe }
if (-not (Test-Path -LiteralPath $exeSrc)) { Write-Host "FATAL: engine not found: $exeSrc" -ForegroundColor Red; exit 2 }
$exeSrc = (Resolve-Path -LiteralPath $exeSrc).Path
$srcDir = Split-Path -Parent $exeSrc
$runner = Join-Path $repo 'tests\lint\run_lint_tests.ps1'
$pwsh = (Get-Process -Id $PID).Path
$tmp = [IO.Path]::GetTempPath()

$script:fails = 0
$script:checks = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  $script:checks++
  if ($ok) { Write-Host "PASS  $name" -ForegroundColor Green }
  else { $script:fails++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}

function Get-RulesSnapshot([string]$dir) {
  $snap = @{}
  foreach ($f in Get-ChildItem -LiteralPath $dir -File -Recurse) {
    $rel = $f.FullName.Substring($dir.Length).TrimStart('\')
    $snap[$rel] = '{0}|{1}|{2}' -f $f.Length, $f.LastWriteTimeUtc.Ticks, (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
  }
  return $snap
}

function Compare-Snapshot($before, $after) {
  $diff = New-Object System.Collections.Generic.List[string]
  foreach ($k in $before.Keys) {
    if (-not $after.ContainsKey($k)) { $diff.Add("removed $k") }
    elseif ($after[$k] -ne $before[$k]) { $diff.Add("changed $k") }
  }
  foreach ($k in $after.Keys) { if (-not $before.ContainsKey($k)) { $diff.Add("added $k") } }
  return ,$diff.ToArray()
}

function Start-LintRun([string]$engExe, [string]$logBase) {
  $argList = '-NoProfile -File "{0}" -Exe "{1}" -Filter "empty-*"' -f $runner, $engExe
  $p = Start-Process -FilePath $pwsh -ArgumentList $argList -WorkingDirectory $repo -NoNewWindow -PassThru `
         -RedirectStandardOutput "$logBase.out" -RedirectStandardError "$logBase.err"
  $null = $p.Handle
  return $p
}

function Wait-LintRun($p, [int]$sec) {
  if (-not $p.WaitForExit($sec * 1000)) {
    & taskkill.exe /T /F /PID $p.Id | Out-Null
    return $false
  }
  $p.WaitForExit()
  return $true
}

function Get-SummaryLine([string]$logBase) {
  $m = Select-String -LiteralPath "$logBase.out" -Pattern '^lint-tests: \d+ pass / \d+ fail / \d+ total\s*$' -ErrorAction SilentlyContinue | Select-Object -Last 1
  if ($m) { return $m.Line.Trim() } else { return '' }
}

$sand = Join-Path $tmp ('v167-lintconc-{0}-{1}' -f $PID, [guid]::NewGuid().ToString('N').Substring(0, 8))
$eng = Join-Path $sand 'engine'
$pidsStarted = New-Object System.Collections.Generic.List[int]
try {
  [void][IO.Directory]::CreateDirectory($eng)
  Copy-Item -LiteralPath $exeSrc -Destination $eng
  foreach ($f in @(Get-ChildItem -LiteralPath $srcDir -File | Where-Object { $_.Name -match '\.(dll|castlib)$' })) {
    Copy-Item -LiteralPath $f.FullName -Destination $eng
  }
  $rulesCopy = Join-Path $eng 'rules'
  if (Test-Path -LiteralPath (Join-Path $srcDir 'rules')) { Copy-Item -LiteralPath (Join-Path $srcDir 'rules') -Destination $rulesCopy -Recurse }
  else { [void][IO.Directory]::CreateDirectory($rulesCopy) }
  # Positive control: the copy has no empty-* rule at all -- only the private staging can supply them.
  foreach ($f in @(Get-ChildItem -LiteralPath $rulesCopy -File -Recurse | Where-Object { $_.Name -like 'empty-*' -and $_.Extension -in '.scm', '.json' })) {
    [IO.File]::Delete($f.FullName)
  }
  [IO.File]::WriteAllText((Join-Path $rulesCopy 'zz-sentinel-v167.txt'), 'sentinel', [Text.Encoding]::ASCII)
  $old = [DateTime]::new(2020, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
  foreach ($f in @(Get-ChildItem -LiteralPath $rulesCopy -File -Recurse)) { [IO.File]::SetLastWriteTimeUtc($f.FullName, $old) }
  $before = Get-RulesSnapshot $rulesCopy
  Check 'setup: the engine copy has a rules folder with a sentinel and no empty-* rule' `
    ($before.ContainsKey('zz-sentinel-v167.txt') -and -not ($before.Keys | Where-Object { $_ -like 'empty-*' }))
  $engExe = Join-Path $eng 'drag-lint.exe'

  # --- serial reference run ---
  $s = Start-LintRun $engExe (Join-Path $sand 'serial')
  $pidsStarted.Add($s.Id)
  $okS = Wait-LintRun $s $TimeoutSec
  Check 'serial run finished within the bound' $okS "timeout ${TimeoutSec}s"
  $serialCode = if ($okS) { $s.ExitCode } else { -1 }
  $serialLine = Get-SummaryLine (Join-Path $sand 'serial')
  Check 'serial run printed a lint-tests summary line' ($serialLine -ne '') 'no "lint-tests: N pass / M fail / T total" line'
  $serialN = if ($serialLine -match 'lint-tests: (\d+) pass') { [int]$Matches[1] } else { 0 }
  Check 'positive control: the serial run passed at least one fixture (N > 0)' ($serialN -gt 0) "line: $serialLine"
  $d1 = Compare-Snapshot $before (Get-RulesSnapshot $rulesCopy)
  Check 'serial run left <engine>\rules untouched' ($d1.Count -eq 0) (($d1 | Select-Object -First 5) -join '; ')

  # --- two concurrent runs ---
  $a = Start-LintRun $engExe (Join-Path $sand 'conc-a')
  $b = Start-LintRun $engExe (Join-Path $sand 'conc-b')
  $pidsStarted.Add($a.Id); $pidsStarted.Add($b.Id)
  $okA = Wait-LintRun $a $TimeoutSec
  $okB = Wait-LintRun $b $TimeoutSec
  Check 'both concurrent runs finished within the bound' ($okA -and $okB) "timeout ${TimeoutSec}s (a=$okA b=$okB)"
  foreach ($t in @(@('a', $a, $okA), @('b', $b, $okB))) {
    $code = if ($t[2]) { $t[1].ExitCode } else { -1 }
    $line = Get-SummaryLine (Join-Path $sand ('conc-' + $t[0]))
    Check ("concurrent run $($t[0]) exits with the serial run's code ($serialCode)") ($code -eq $serialCode) "exit=$code"
    Check ("concurrent run $($t[0]) prints the serial run's summary line") (($line -ne '') -and ($line -eq $serialLine)) "line='$line' serial='$serialLine'"
  }
  $d2 = Compare-Snapshot $before (Get-RulesSnapshot $rulesCopy)
  Check 'after the concurrent runs <engine>\rules is byte-for-byte untouched (file set, size, SHA-256, LastWriteTimeUtc)' ($d2.Count -eq 0) `
    ("{0} difference(s): {1}" -f $d2.Count, (($d2 | Select-Object -First 5) -join '; '))

  $left = @()
  foreach ($id in $pidsStarted) { $left += @(Get-ChildItem -LiteralPath $tmp -Directory -Filter "run_lint_tests-$id-*" -ErrorAction SilentlyContinue) }
  Check 'no private staging folder of these runs is left in TEMP' ($left.Count -eq 0) (($left | ForEach-Object Name) -join ', ')
} finally {
  try { [IO.Directory]::Delete($sand, $true) } catch { $null = $_ }
}
Write-Host ''
Write-Host ("run_v167_lint_tests_concurrent: {0} checks, {1} failed" -f $script:checks, $script:fails)
if ($script:fails -gt 0) { exit 1 } else { exit 0 }
