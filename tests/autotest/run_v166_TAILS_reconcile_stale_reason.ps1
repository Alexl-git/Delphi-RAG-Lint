<#
  run_v166_TAILS_reconcile_stale_reason.ps1 -- reconcile-project names WHY a unit is STALE (1.66 TAILS166).

  ACCEPT-REL-165: reconcile-project on drag-lint itself listed 7 live units (DRagLint.Convert.Backup,
  DRagLint.CLI.RepoBackup, DRagLint.FieldRepo.*Backup ...) as STALE with no reason. The built-in glob no longer
  matches them (run_reconcile_backup_name.ps1); the source is the manifest's indexes.exclude glob "*BACKUP*",
  which reconcile also applies as a stale pattern. The report must say which pattern matched and where it came
  from, so the user can tell a backup copy from a too-wide glob of their own.

  Checks (text + --json): the manifest glob, the built-in pattern and the date stamp each name their source;
  without the manifest the live unit is not stale (control). Run from a neutral CWD, pwsh 7.
#>
param([string]$Exe = '')
# Default: this worktree's own build, then the deployed engine (resolved here, not in param(): PS5 -File quirk).
if (-not $Exe) {
  $own = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe"
  $Exe = if (Test-Path $own) { $own } else { "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
}
if (-not (Test-Path $Exe)) { Write-Host "FAIL: engine not found: $Exe (pass -Exe)" -ForegroundColor Red; exit 1 }
$ErrorActionPreference = 'Stop'
$fails = 0; $passes = 0
function Check($n, $ok) {
  if ($ok) { $script:passes++ } else { $script:fails++ }
  Write-Host ("  [{0}] {1}" -f $(if ($ok) {'PASS'} else {'FAIL'}), $n) -ForegroundColor $(if ($ok) {'Green'} else {'Red'})
}
$exeSrc = (Resolve-Path $Exe).Path; $exeSrcDir = Split-Path -Parent $exeSrc
$w = "$env:TEMP\draglint_recon_reason_$PID"
[IO.Directory]::CreateDirectory($w) | Out-Null
try {
  # Hermetic engine copy WITHOUT drag-lint.json: only the --config manifest below may add stale globs.
  $eng = "$w\eng"; [IO.Directory]::CreateDirectory($eng) | Out-Null
  Copy-Item $exeSrc "$eng\drag-lint.exe" -Force   # exe-freshness: absent (hermetic copy destination; $exeSrc is the target)
  Get-ChildItem $exeSrcDir -Filter '*.dll' | ForEach-Object { Copy-Item $_.FullName "$eng\$($_.Name)" -Force }
  if (Test-Path "$exeSrcDir\rules") { Copy-Item "$exeSrcDir\rules" "$eng\rules" -Recurse -Force }
  $Exe = "$eng\drag-lint.exe"   # exe-freshness: absent (the hermetic copy made above)
  $p = "$w\proj"; [IO.Directory]::CreateDirectory($p) | Out-Null
  function Put($n, $t) { [IO.File]::WriteAllText("$p\$n", ($t -replace "`r?`n","`r`n"), [Text.Encoding]::ASCII) }
  Put 'App.dpr' "program App;`nuses`n  uMain in 'uMain.pas';`nbegin`nend.`n"
  Put 'App.dproj' "<?xml version=`"1.0`" encoding=`"utf-8`"?>`n<Project xmlns=`"http://schemas.microsoft.com/developer/msbuild/2003`">`n  <ItemGroup>`n    <DCCReference Include=`"uMain.pas`"/>`n  </ItemGroup>`n</Project>`n"
  Put 'uMain.pas' "unit uMain;`ninterface`nuses Conv.Backup, uCache_BACKUP, uData_20240101;`nimplementation`nend.`n"
  Put 'Conv.Backup.pas' "unit Conv.Backup;`ninterface`nimplementation`nend.`n"
  Put 'uCache_BACKUP.pas' "unit uCache_BACKUP;`ninterface`nimplementation`nend.`n"
  Put 'uData_20240101.pas' "unit uData_20240101;`ninterface`nimplementation`nend.`n"
  $cfg = "$w\manifest.drag-lint.json"
  [IO.File]::WriteAllText($cfg, '{ "indexes": { "exclude": [ "*BACKUP*" ], "sections": [] } }', [Text.Encoding]::ASCII)

  Push-Location C:\TEMP
  try {
    function Run([string[]]$a) { & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String }
    $txt = Run @('reconcile-project', "$p\App.dpr", '--config', $cfg)
    $stale = if ($txt -match '(?s)STALE.*?(?=SUGGESTED|COHERENCE|\z)') { $Matches[0] } else { '' }
    $line = { param($u) ($stale -split "`r?`n" | Where-Object { $_ -match "^\s+$([regex]::Escape($u)) ->" } | Select-Object -First 1) }
    $lb = & $line 'Conv.Backup'; $lc = & $line 'uCache_BACKUP'; $ld = & $line 'uData_20240101'
    Check 'scenario fires: the manifest glob *BACKUP* makes Conv.Backup STALE' ([bool]$lb)
    Check 'text: Conv.Backup names the manifest glob "*BACKUP*" and indexes.exclude' ($lb -and $lb -match [regex]::Escape('*BACKUP*') -and $lb -match 'indexes\.exclude')
    Check 'text: uCache_BACKUP names a built-in pattern' ($lc -and $lc -match 'built-in')
    Check 'text: uData_20240101 names the date stamp' ($ld -and $ld -match 'date')

    $js = Run @('reconcile-project', "$p\App.dpr", '--config', $cfg, '--json')
    $doc = $null; try { $doc = $js | ConvertFrom-Json | ForEach-Object { $_ } } catch { $doc = $null }
    Check 'json parses' ($null -ne $doc)
    $jb = @($doc.stale | Where-Object { $_.unit -eq 'Conv.Backup' })[0]
    $jc = @($doc.stale | Where-Object { $_.unit -eq 'uCache_BACKUP' })[0]
    Check 'json: Conv.Backup reason names *BACKUP* and indexes.exclude' ($jb -and "$($jb.reason)" -match [regex]::Escape('*BACKUP*') -and "$($jb.reason)" -match 'indexes\.exclude')
    Check 'json: uCache_BACKUP reason says built-in' ($jc -and "$($jc.reason)" -match 'built-in')

    $txt2 = Run @('reconcile-project', "$p\App.dpr")
    $stale2 = if ($txt2 -match '(?s)STALE.*?(?=SUGGESTED|COHERENCE|\z)') { $Matches[0] } else { '' }
    Check 'control: without the manifest Conv.Backup is not stale, uCache_BACKUP still is' (($stale2 -match 'uCache_BACKUP') -and -not ($stale2 -match 'Conv\.Backup'))
  } finally { Pop-Location }
} finally { [IO.Directory]::Delete($w, $true) }
Write-Host ("v166 TAILS reconcile stale reason: {0} pass, {1} fail" -f $passes, $fails)
if ($fails) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
