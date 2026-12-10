<#
  run_v168_FP151_5_cmdguard.ps1 -- 1.68 FP168-MISC-B FP151-5 (owner ruling OQ10): FileExists is NOT a
  sanitizer for CWE-78, but a taint-command-injection sink whose tainted value is guarded by
  FileExists / DirectoryExists / TFile.Exists / TDirectory.Exists earlier in the sink routine is
  reported at severity HINT.
  Fixture tests\lint-project\taint-cmdguard\uCmdGuard.pas, indexed into a scratch DB.

  T1 every "// GUARDED" line carries exactly one taint-command-injection finding, severity hint
     (the finding stays: FileExists is no sanitizer).
  T2 positive control: every "// UNGUARDED" line carries one at severity error -- no guard, and a
     FileExists on a DIFFERENT value is no guard.
  T3 the guarded message says why it is a hint.

  Usage: pwsh -File tests\autotest\run_v168_FP151_5_cmdguard.ps1 [-Exe <drag-lint.exe>]
#>
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$exePath = (Resolve-Path $Exe).Path
$unit = Join-Path $repo 'tests\lint-project\taint-cmdguard\uCmdGuard.pas'
$tmp = Join-Path $env:TEMP "dl_fp151_5_cmdguard_$PID"
[void][IO.Directory]::CreateDirectory($tmp)
$script:fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "PASS  $Name" } else { Write-Host "FAIL  $Name  $Detail"; $script:fail++ }
}
Push-Location $tmp
try {
  $src = Join-Path $tmp 'src'; [void][IO.Directory]::CreateDirectory($src)
  Copy-Item $unit $src
  $db = Join-Path $tmp 'cmdguard.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $exePath index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'fixture index built' (Test-Path $db)
  $empty = Join-Path $tmp 'empty.json'; [IO.File]::WriteAllText($empty, '{}')
  $raw = & { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $db --library-db none --config $empty --rule taint-command-injection --json --quiet 2>$null }
  $txt = ($raw -join "`n"); $b = $txt.IndexOf('[')
  $f = @(); if ($b -ge 0) { try { $f = @(($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $f = @() } }
  $f = @($f | Where-Object { $_.rule -eq 'taint-command-injection' })
  $f | ForEach-Object { Write-Host ("    {0}:{1} [{2}] {3}" -f (Split-Path $_.file_path -Leaf), $_.start_line, $_.severity, $_.message) -ForegroundColor DarkGray }
  $lines = [IO.File]::ReadAllLines($unit)
  $grd = @(); $ung = @()
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '//\s*GUARDED') { $grd += ($i + 1) }
    if ($lines[$i] -match '//\s*UNGUARDED') { $ung += ($i + 1) }
  }
  Check 'fixture names 3 GUARDED and 2 UNGUARDED lines' (($grd.Count -eq 3) -and ($ung.Count -eq 2)) "grd=$($grd.Count) ung=$($ung.Count)"
  foreach ($n in $grd) {
    $at = @($f | Where-Object { [int]$_.start_line -eq $n })
    Check "T1 line $n (guarded): one finding, severity hint" (($at.Count -eq 1) -and ($at[0].severity -eq 'hint')) "count=$($at.Count) sev=$(@($at | ForEach-Object { $_.severity }) -join ',')"
    Check "T3 line $n message names the FileExists guard" (@($at | Where-Object { $_.message -match 'FileExists' }).Count -eq 1)
  }
  foreach ($n in $ung) {
    $at = @($f | Where-Object { [int]$_.start_line -eq $n })
    Check "T2 line $n (positive control, unguarded): one finding, severity error" (($at.Count -eq 1) -and ($at[0].severity -eq 'error')) "count=$($at.Count) sev=$(@($at | ForEach-Object { $_.severity }) -join ',')"
  }
} finally {
  Pop-Location
  if (Test-Path $tmp) { [IO.Directory]::Delete($tmp, $true) }
}
Write-Host ''
if ($script:fail -gt 0) { Write-Host "run_v168_FP151_5_cmdguard: FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
Write-Host 'run_v168_FP151_5_cmdguard: PASS' -ForegroundColor Green; exit 0