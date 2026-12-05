<#
  run_v160_fp_noise.ps1 -- v160 FP-NOISE: a LEGACY (1.51.0 header|metric) routine-metric
  `dl:ok` whose routine now measures LOWER than the value it recorded is not stale.

  THE SHAPE (YADF, drag-lint 1.59): four deep-nesting markers stamped 2026-11-02 at a
  measured 8 / 8 / 8 / 7 on routines whose bodies have not changed since (git blame).
  1.51.1 stopped counting try..finally (FP-3), the same routines now measure 6 / 7 / 6 / 6,
  and every one was reported review-marker-stale AND re-raised deep-nesting. A legacy hash
  has no body digit, so MarkerVerdict could not see that the code was untouched. What it
  CAN see: the marker is MetricHash(header window, m) for a recorded m above today's
  value. A review that accepted the routine at m covers it at any smaller value, whatever
  moved the number -- so it suppresses (with the re-stamp hint), and growth stays stale.

  Checks (probe = a 6-deep deep-nesting routine, as in run_v152_MARK_remeasured.ps1):
    1 positive control: deep-nesting fires on the unmarked probe
    2 legacy marker recorded at 8, probe measures 6, header unchanged: suppressed, no
      stale, exactly one review-marker-remeasured hint                       (the fix)
    3 legacy marker recorded at 5 (growth to 6): stale                       (control)
    4 legacy marker recorded at 8 over a DIFFERENT header: stale             (control)
    5 legacy marker recorded at exactly 6: suppressed (unchanged behaviour)  (control)

  Exit code: 0 on full pass, 1 on any failure.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = (Join-Path ([IO.Path]::GetTempPath()) ("draglint-v160-fpnoise-" + [Guid]::NewGuid().ToString('N')))
)
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  $c = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $Detail) -ForegroundColor $c
  if (-not $Ok) { $script:Failed = $true }
}

Write-Host '== legacy routine-metric dl:ok with a LOWER live value is not stale ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: engine not found at $Exe" -ForegroundColor Red; exit 1 }
$Exe = (Resolve-Path $Exe).Path
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
$pas = Join-Path $WorkDir 'uLowerProbe.pas'
$db  = Join-Path $WorkDir 'probe.sqlite'
$Header = 'procedure Deep(A, B, C, D, E, F, G: Boolean);'

function Probe([string]$Marker) {
  $hdr = $Header
  if ($Marker -ne '') { $hdr += '  // dl:ok deep-nesting@' + $Marker + ' -- probe' }
  @(
    'unit uLowerProbe;'
    'interface'
    $Header
    'implementation'
    'var N: Integer;'
    ''
    $hdr
    'begin'
    '  if A then'
    '    if B then'
    '      if C then'
    '        if D then'
    '          if E then'
    '            if F then'
    '              Inc(N);'
    'end;'
    'end.'
  ) -join "`r`n" | Set-Content -LiteralPath $pas -Encoding ascii -NoNewline
}

function Lint {
  [Environment]::SetEnvironmentVariable('DRAGLINT_TEST_METRIC_ALGO_BUMP', $null)
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe lint $pas --db $db --rule deep-nesting 2>$null } | Out-String
  [pscustomobject]@{
    Finding = $out -match '\[\w+\] deep-nesting:'
    Stale   = $out -match 'review-marker-stale'
    Remeas  = ([regex]::Matches($out, 'review-marker-remeasured')).Count
    Raw     = $out
  }
}

# The legacy (1.51.0) hash: sha256(sha256(normalized header)[0..4] + '|' + metric)[0..4].
function LegacyHash([string]$Hdr, [int]$Metric) {
  $norm = ($Hdr -replace '[ \t]', '').ToLower()
  $sha = [Security.Cryptography.SHA256]::Create()
  $h1 = ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($norm)) | ForEach-Object { $_.ToString('x2') }) -join ''
  $h2 = ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($h1.Substring(0, 4) + '|' + $Metric)) | ForEach-Object { $_.ToString('x2') }) -join ''
  $h2.Substring(0, 4)
}

Probe ''
& { $ErrorActionPreference = 'Continue'; & $Exe index $WorkDir --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null

$r = Lint
Check '1 deep-nesting fires on the unmarked probe (positive control)' $r.Finding

Probe (LegacyHash $Header 8)
$r = Lint
Check '2 legacy @8, measures 6, header unchanged: suppressed, no stale, one hint' ((-not $r.Finding) -and (-not $r.Stale) -and ($r.Remeas -eq 1)) "finding=$($r.Finding) stale=$($r.Stale) hints=$($r.Remeas)"

Probe (LegacyHash $Header 5)
$r = Lint
Check '3 legacy @5, measures 6 (growth): stale' ($r.Stale -and $r.Finding) "finding=$($r.Finding) stale=$($r.Stale)"

Probe (LegacyHash 'procedure Deep(A, B, C, D, E, F: Boolean);' 8)
$r = Lint
Check '4 legacy @8 over a different header: stale' ($r.Stale -and $r.Finding) "finding=$($r.Finding) stale=$($r.Stale)"

Probe (LegacyHash $Header 6)
$r = Lint
Check '5 legacy @6, measures 6: suppressed (unchanged behaviour)' ((-not $r.Finding) -and (-not $r.Stale)) "finding=$($r.Finding) stale=$($r.Stale)"

if ($script:Failed) { Write-Host "FAIL (work dir kept: $WorkDir)" -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green
exit 0
} finally { Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
