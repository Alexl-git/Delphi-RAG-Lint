#Requires -Version 7
<#
  run_v162_perf3_libskip.ps1 -- PERF3.1 (1.62): the IDE plugin never lints a
  read-only library unit.

  Opening DSDesign.pas (RAD Studio source) put 159 findings in the gutter. The
  plugin's only guard, IsAnalysableFile, refused paths under the Studio root,
  but three entries never asked it (PERF3\REPORT-0.md section D):
    1. the live runner's fire point tested the extension only;
    2. the LSP first-view / save request (TriggerDiagnosticsOnSave) had no test;
    3. ProjectNotifier kicked the runner for every opened .pas.
  The fix: one pure predicate, DRagLint.Core.LintBudget.IsLibrarySourceFile
  (under an install root, or every owning index a library-*.sqlite), asked by
  IsAnalysableFile, and IsAnalysableFile asked at every entry. The worker also
  skips (and clears marks) once resolve-dbs says only library indexes own the
  file, so the next fire is refused on the main thread from the cache.

  The plugin cannot run headless, so this tests at the seam:
  H   LibSkipHarness.dpr pins IsLibrarySourceFile (9 cases incl. a project file
      as POSITIVE CONTROL and a shared library+project unit that stays linted).
  S1  the live runner's fire point asks IsAnalysableFile, not the bare extension.
  S2  IsAnalysableFile asks IsLibrarySourceFile.
  S3  the worker skips a file only library indexes own (logged 'runner: SKIP').
  S4  TriggerDiagnosticsOnSave (LSP first view + save) asks IsAnalysableFile.
  S5  ProjectNotifier's file-opened kick asks IsAnalysableFile.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',   # accepted for battery uniformity; this guard builds its own harness
  [string]$WorkDir = "C:\TEMP\drag-lint-libskip-$PID",
  [string]$Rsvars  = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
)
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("  [{0}] {1}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' })
  if (-not $ok) { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path $Rsvars)) { Write-Host "SKIP: no rsvars.bat ($Rsvars)" -ForegroundColor Yellow; exit 0 }
$root       = (Resolve-Path "$PSScriptRoot\..\..").Path
$harnessDir = "$PSScriptRoot\fixtures\libskip"
$expected   = 9   # cases in LibSkipHarness.dpr; a missing case is a failure

Write-Host '== the IDE plugin skips read-only library units (PERF3.1) ==' -ForegroundColor Cyan
try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  New-Item -ItemType Directory $WorkDir | Out-Null
  $batPath = "$WorkDir\build_harness.bat"
  $logPath = "$WorkDir\build_harness.log"
  $batBody = (@(
    '@echo off'
    "call `"$Rsvars`""
    "cd /d `"$harnessDir`""
    "dcc64 -CC -E`"$WorkDir`" -N0`"$WorkDir`" LibSkipHarness.dpr"
    'echo BUILD_EXITCODE=%ERRORLEVEL%'
  ) -join "`r`n")
  [IO.File]::WriteAllText($batPath, $batBody, [Text.Encoding]::ASCII)
  $p = Start-Process cmd.exe -ArgumentList '/c', "`"$batPath`"" `
            -RedirectStandardOutput $logPath -RedirectStandardError "$logPath.err" -NoNewWindow -Wait -PassThru
  $null = $p.Handle
  $log = Get-Content $logPath -Raw -ErrorAction SilentlyContinue
  $buildOk = ($log -match 'BUILD_EXITCODE=0') -and ($log -notmatch 'Error:')
  Check 'H   LibSkipHarness.dpr builds (Win64)' $buildOk ((($log -split "`r?`n") | Where-Object { $_ -match 'Error|Fatal' } | Select-Object -First 4) -join ' | ')
  $exeH = "$WorkDir\LibSkipHarness.exe"
  if ($buildOk -and (Test-Path $exeH)) {
    $lines = @(& { $ErrorActionPreference = 'Continue'; & $exeH 2>&1 | ForEach-Object { "$_" } })
    $code  = $LASTEXITCODE
    $pass  = @($lines | Where-Object { $_ -like 'PASS *' })
    foreach ($l in $lines) {
      if ($l -like 'PASS *') { Check ('H   ' + $l.Substring(5)) $true }
      elseif ($l -like 'FAIL *') { Check ('H   ' + $l.Substring(5)) $false }
    }
    Check "H   all $expected cases ran and passed (got $($pass.Count))" ($pass.Count -eq $expected)
    Check 'H   harness exit code 0' ($code -eq 0) "exit=$code"
  }
}
catch {
  Check 'H   harness run' $false $_.Exception.Message
}
finally {
  if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}

$plug = "$root\src\delphi-plugin"
$live = [IO.File]::ReadAllText("$plug\DragLint.Plugin.LiveDiagnostics.pas")
$ed   = [IO.File]::ReadAllText("$plug\DragLint.Plugin.Editor.pas")
$pn   = [IO.File]::ReadAllText("$plug\DragLint.Plugin.ProjectNotifier.pas")

# S1: the text between the buffer read and the FIRE log line is the fire gate.
$fire = [regex]::Match($live, '(?s)BufText:= ActiveBufferText\(FilePath\);(.*?)runner: FIRE')
Check 'S1  fire gate found' $fire.Success
Check 'S1  fire gate asks IsAnalysableFile(FilePath)' ($fire.Success -and $fire.Groups[1].Value -match 'IsAnalysableFile\(FilePath\)')
Check 'S1b fire gate has no bare .pas extension test left' ($fire.Success -and $fire.Groups[1].Value -notmatch "SameText\(ExtractFileExt\(FilePath\), '\.pas'\)")

$isA = [regex]::Match($live, '(?s)\nfunction IsAnalysableFile\(const APath: string\): Boolean;\r?\n(?:var|begin)(.*?)\nend;')
Check 'S2  IsAnalysableFile asks IsLibrarySourceFile' ($isA.Success -and $isA.Groups[1].Value -match 'IsLibrarySourceFile\(')

$work = [regex]::Match($live, '(?s)(?:TThread\.CreateAnonymousThread|CreateOwnedAnonymousThread)\((.*?)AggregateDiagnostics\(Ctx\)')
Check 'S3  worker skips a library-owned file before AggregateDiagnostics' ($work.Success -and $work.Groups[1].Value -match 'IsLibrarySourceFile\(' -and $work.Groups[1].Value -match 'runner: SKIP')

$trig = [regex]::Match($ed, '(?s)\nfunction TriggerDiagnosticsOnSave\(const AFile: string\): Boolean;(.*?)GLspClient\.Notify')
Check 'S4  TriggerDiagnosticsOnSave asks IsAnalysableFile(AFile) before the request' ($trig.Success -and $trig.Groups[1].Value -match 'IsAnalysableFile\(AFile\)')

$kick = [regex]::Match($pn, '(?s)v0\.46: kick the live-diagnostics runner(.*?)NotifyEditDirty')
Check 'S5  file-opened kick asks IsAnalysableFile(FileName)' ($kick.Success -and $kick.Groups[1].Value -match 'IsAnalysableFile\(FileName\)')

if ($script:Failed) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'RESULT: PASS' -ForegroundColor Green; exit 0 }
