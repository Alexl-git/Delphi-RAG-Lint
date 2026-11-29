# dl:serial: none (static text check)
<#
  run_v158_INT_stage_resume_guard.ps1 -- build\stage-engine.ps1 resumes the engine hold it wrote, on the recovery path only.
  Positive control: the same check against a mutant text (no call) must FAIL.
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$src = [IO.File]::ReadAllText((Join-Path $root 'build\stage-engine.ps1'))
function Test-Resume([string]$A) {
  $ordinary = [regex]::Match($A, 'if \(Try-Copy\) \{[^}]*\}')
  $recovery = [regex]::Match($A, 'staged after recovery[\s\S]{0,200}?exit 0')
  return ($A -match "ide-release --resume") -and $recovery.Success -and ($recovery.Value -match 'Resume-EngineHold') -and $ordinary.Success -and ($ordinary.Value -notmatch 'Resume-EngineHold')
}
$fail = 0
if (-not (Test-Resume $src)) { Write-Host 'FAIL: stage-engine does not resume the hold on the recovery path only'; $fail++ } else { Write-Host 'PASS: resume on recovery path only' }
$mutant = $src.Replace('Resume-EngineHold', 'Noop-EngineHold')
if (Test-Resume $mutant) { Write-Host 'FAIL: positive control (mutant passed)'; $fail++ } else { Write-Host 'PASS: positive control (mutant fails)' }
exit $(if ($fail) { 1 } else { 0 })