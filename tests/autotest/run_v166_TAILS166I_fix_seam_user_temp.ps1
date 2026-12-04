# Acceptance runner for TAILS166-I item 4 (1.66): `lint --fix --apply` under the rename/fix TEST SEAM
# (DRAGLINT_RENAME_TEST_UNGATED=1) must treat the user's own temp folder (%LOCALAPPDATA%\Temp) as a temp root
# even when TEMP/TMP point elsewhere, and must compare 8.3 short and long spellings of one folder as equal.
#
# Why: DLTester redirects TEMP/TMP to <run root>\tmp and writes its fixtures to the SIBLING <run root>\work.
# With the run root under C:\TEMP the hard-coded C:\TEMP\ root of IsUnderTemp hid that; with it under
# %LOCALAPPDATA%\Temp no root matched, the seam stayed off, the 1.52 B23 no-project refusal fired and
# 8 db-needed autofix cases applied nothing. Windows also often spells TEMP as C:\Users\ALEXAN~1\..., which
# ExpandFileName leaves short, so a long-spelled fixture path never matched %TEMP% either.
#
# Usage: run_v166_TAILS166I_fix_seam_user_temp.ps1 -Exe <drag-lint.exe>
# Cases (fixture tests\autofix\fixtures\empty-procedure-body\uempty.pas, db-needed):
#   A  fixture under %LOCALAPPDATA%\Temp\<x>\work, TEMP=TMP=DRAGLINT_TEMP=<x>\tmp, seam ON  -> applied, == .fixed.pas
#   B  fixture under %LOCALAPPDATA%\Temp\<long>\work, TEMP=8.3 short spelling of <long>, TMP elsewhere,
#      LOCALAPPDATA pointed away, seam ON -> applied (only the long/short normalisation of %TEMP% can match).
#      SKIP when the volume makes no 8.3 names.
#   C  POSITIVE CONTROL: case A with the seam OFF -> REFUSED (no-project), file unchanged (the gate stays).
#   D  POSITIVE CONTROL: fixture under %LOCALAPPDATA%\<x> (NOT Temp), seam ON -> REFUSED, file unchanged
#      (the widening is scoped to the temp folder, not to all of LOCALAPPDATA).
param(
  [Parameter(Mandatory)][string]$Exe
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$fx = Join-Path $repo 'tests\autofix\fixtures\empty-procedure-body'
$fail = 0; $pass = 0; $skip = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS  $name" } else { $script:fail++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}
function Get-ShortPath([string]$p) {
  $fso = New-Object -ComObject Scripting.FileSystemObject
  return $fso.GetFolder($p).ShortPath
}
# Runs one fix case: copy the fixture into $work, index it, run lint --fix --apply with $envSet applied.
function Invoke-FixCase([string]$work, [hashtable]$envSet) {
  [IO.Directory]::CreateDirectory($work) | Out-Null
  $file = Join-Path $work 'uempty.pas'
  [IO.File]::Copy((Join-Path $fx 'uempty.pas'), $file, $true)
  $db = Join-Path $work '_case.sqlite'
  $saved = @{}
  foreach ($k in $envSet.Keys) { $saved[$k] = [Environment]::GetEnvironmentVariable($k) }
  Push-Location $work
  try {
    foreach ($k in $envSet.Keys) { [Environment]::SetEnvironmentVariable($k, $envSet[$k]) }
    $null = & { $ErrorActionPreference = 'Continue'; & $Exe index $work --db $db 2>&1 }
    $out = & { $ErrorActionPreference = 'Continue'; & $Exe lint --file $file --fix --fix-rule empty-procedure-body --apply --no-backup --db $db 2>&1 | ForEach-Object { "$_" } } | Out-String
    $code = $LASTEXITCODE
  } finally {
    foreach ($k in $saved.Keys) { [Environment]::SetEnvironmentVariable($k, $saved[$k]) }
    Pop-Location
  }
  $same = [IO.File]::ReadAllText($file) -eq [IO.File]::ReadAllText((Join-Path $fx 'uempty.fixed.pas'))
  $orig = [IO.File]::ReadAllText($file) -eq [IO.File]::ReadAllText((Join-Path $fx 'uempty.pas'))
  [pscustomobject]@{ Code = $code; Text = $out; Fixed = $same; Untouched = $orig }
}

$lad = [Environment]::GetFolderPath('LocalApplicationData')
$base = Join-Path $lad "Temp\dl-t166i-$PID"
$baseLong = Join-Path $lad "Temp\dl-t166i-$PID-longfoldername"
$baseOff = Join-Path $lad "dl-t166i-$PID"
try {
  # A
  $r = Invoke-FixCase (Join-Path $base 'a\work') @{ TEMP = (Join-Path $base 'a\tmp'); TMP = (Join-Path $base 'a\tmp');
    DRAGLINT_TEMP = (Join-Path $base 'a\tmp'); DRAGLINT_RENAME_TEST_UNGATED = '1' }
  Check 'A user temp, TEMP redirected to a sibling: fix applied' (($r.Code -eq 0) -and $r.Fixed) "exit=$($r.Code) $($r.Text.Trim())"

  # B
  [IO.Directory]::CreateDirectory($baseLong) | Out-Null
  $short = Get-ShortPath $baseLong
  if ($short -eq $baseLong -or $short -notmatch '~') {
    $script:skip++; Write-Host "SKIP  B (no 8.3 name for $baseLong)"
  } else {
    # TMP elsewhere: TPath.GetTempPath (TMP first) already lengthens its answer, so only %TEMP% must match here
    $r = Invoke-FixCase (Join-Path $baseLong 'work') @{ TEMP = $short; TMP = (Join-Path $base 'b\tmp'); DRAGLINT_TEMP = $short;
      LOCALAPPDATA = 'C:\dl-t166i-no-such-dir'; DRAGLINT_RENAME_TEST_UNGATED = '1' }
    Check "B TEMP spelled 8.3 ($short), fixture spelled long: fix applied" (($r.Code -eq 0) -and $r.Fixed) "exit=$($r.Code) $($r.Text.Trim())"
  }

  # C
  $r = Invoke-FixCase (Join-Path $base 'c\work') @{ TEMP = (Join-Path $base 'c\tmp'); TMP = (Join-Path $base 'c\tmp');
    DRAGLINT_TEMP = (Join-Path $base 'c\tmp'); DRAGLINT_RENAME_TEST_UNGATED = '' }
  Check 'C control: seam OFF -> REFUSED (no-project), file untouched' (($r.Code -ne 0) -and $r.Untouched -and ($r.Text -match 'REFUSED \(no-project\)')) "exit=$($r.Code) $($r.Text.Trim())"

  # D
  $r = Invoke-FixCase (Join-Path $baseOff 'work') @{ TEMP = (Join-Path $base 'd\tmp'); TMP = (Join-Path $base 'd\tmp');
    DRAGLINT_TEMP = (Join-Path $base 'd\tmp'); DRAGLINT_RENAME_TEST_UNGATED = '1' }
  Check 'D control: LOCALAPPDATA but not Temp -> REFUSED, file untouched' (($r.Code -ne 0) -and $r.Untouched -and ($r.Text -match 'REFUSED \(no-project\)')) "exit=$($r.Code) $($r.Text.Trim())"
} finally {
  foreach ($d in $base, $baseLong, $baseOff) { if (Test-Path $d) { [IO.Directory]::Delete($d, $true) } }
}
Write-Host ("run_v166_TAILS166I_fix_seam_user_temp: {0} pass, {1} fail, {2} skip" -f $pass, $fail, $skip)
if ($fail -gt 0) { exit 1 }
exit 0
