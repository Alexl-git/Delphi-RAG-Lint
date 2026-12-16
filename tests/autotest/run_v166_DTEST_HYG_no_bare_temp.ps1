<#
  run_v166_DTEST_HYG_no_bare_temp.ps1 -- 1.66 lane DTEST-HYG, PLAN-dltester-temp-hygiene-and-progress
  section 1: DLTester tests never write to a bare TEMP path; every scratch folder comes from
  DLT.Temp (TDLTemp.NewTestDir) or DLT.WorkDir (which lives under the DLT.Temp run root).

  Scans tests\dltester\areas\**\*.pas and tests\dltester\common\*.pas (DLT.Temp.pas excepted: it
  OWNS the TEMP redirect) for a literal C:\TEMP, GetTempPath, GetTempFileName and reads of the
  TEMP / TMP variables. Comment-only lines (//, {, (*, ///) are skipped, and so is a line carrying
  `// dl-hyg:ok <reason>` (fixture TEXT that merely contains such a path, or the redirect's own test).

  Positive control: the same scanner over a planted unit holding each forbidden shape must report
  every one of them. Exit 0 only when the tree is clean and the control is RED.
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$patterns = @(
  @{ n = 'literal C:\TEMP';      r = "(?i)'C:\\TEMP" },
  @{ n = 'GetTempPath';          r = '(?i)\bGetTempPath\b' },
  @{ n = 'GetTempFileName';      r = '(?i)\bGetTempFileName\b' },
  @{ n = 'TEMP/TMP env read';    r = "(?i)GetEnvironmentVariable\(\s*'(TEMP|TMP)'\s*\)" }
)

function Find-BareTemp {
  param([string[]]$Files)
  $hits = New-Object System.Collections.Generic.List[string]
  foreach ($f in $Files) {
    $i = 0
    foreach ($line in [IO.File]::ReadAllLines($f)) {
      $i++
      $code = $line.Trim()
      if ($code -match '^(//|\{|\(\*)') { continue }
      if ($code -match 'dl-hyg:ok\s+\S') { continue }  # a reviewed exception names its reason
      $code = ($code -replace '//.*$', '')
      foreach ($p in $patterns) {
        if ($code -match $p.r) { $hits.Add(("{0}:{1}  {2}  {3}" -f $f, $i, $p.n, $line.Trim())) }
      }
    }
  }
  return ,$hits.ToArray()
}

$fails = 0
$files = @(Get-ChildItem -LiteralPath (Join-Path $repo 'tests\dltester\areas') -Recurse -Filter *.pas | ForEach-Object FullName) +
         @(Get-ChildItem -LiteralPath (Join-Path $repo 'tests\dltester\common') -Filter *.pas | Where-Object Name -ne 'DLT.Temp.pas' | ForEach-Object FullName)
if ($files.Count -lt 50) { Write-Host "FAIL: only $($files.Count) unit(s) found -- wrong tree?" -ForegroundColor Red; exit 2 }
$hits = Find-BareTemp $files
if ($hits.Count -eq 0) { Write-Host "[PASS] $($files.Count) unit(s): no bare TEMP write" -ForegroundColor Green }
else { foreach ($h in $hits) { Write-Host "[FAIL] $h" -ForegroundColor Red }; $fails++ }

$plant = Join-Path ([IO.Path]::GetTempPath()) ("dlhyg-plant-{0}.pas" -f $PID)
try {
  [IO.File]::WriteAllLines($plant, @(
    "  P:= 'C:\TEMP\dl-legacy-pure-' + Tag;",
    '  P:= TPath.Combine(TPath.GetTempPath, X);',
    '  P:= TPath.GetTempFileName;',
    "  P:= GetEnvironmentVariable('TEMP');",
    "  // P:= TPath.GetTempPath;  a comment must not count",
    "  P:= TPath.GetTempPath;  // dl-hyg:ok an exemption with a reason must not count"))
  $ctrl = Find-BareTemp @($plant)
  if ($ctrl.Count -eq 4) { Write-Host '[PASS] control RED: all 4 planted shapes found, the comment and the exemption ignored' -ForegroundColor Green }
  else { Write-Host "[FAIL] control found $($ctrl.Count) of 4: $($ctrl -join ' | ')" -ForegroundColor Red; $fails++ }
} finally { [IO.File]::Delete($plant) }

if ($fails -eq 0) { Write-Host 'PASS (2 checks: tree clean, control RED)' -ForegroundColor Green; exit 0 }
Write-Host "FAIL ($fails of 2)" -ForegroundColor Red
exit 1
