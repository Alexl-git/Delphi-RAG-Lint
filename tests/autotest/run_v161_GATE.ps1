<#
  run_v161_GATE.ps1 -- lane GATE (1.61), PLAN-161 row 19.

  G1 lint --fix --apply writes through the compile gate (1.52 BK-GATE B23) but did NOT open the stand-down channel:
     `drag-lint shutdown --db` found no listener, the parked after-build ran on to its timeout. Now it listens like
     extract-method (B21): shutdown stops the after-build, the write is rolled back, exit 1, tree byte-identical.
  P1 positive control, same harness: extract-method (B21) -- proves the harness can pass.
  S1 source check: ControlChannelEnabledFor admits 'lint --fix'.

  Needs dcc (rsvars.bat) for G1 / P1: skipped when rsvars.bat is missing.
#>
param(
  [string]$Exe    = '',
  [string]$Rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  ok   $Name" } else { $script:Failed = $true; Write-Host "  FAIL $Name $Detail" -ForegroundColor Red }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fx  = (Resolve-Path "$PSScriptRoot\..\fixtures\refactor").Path
$Tmp = Join-Path $env:TEMP ('v161gate_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[IO.Directory]::CreateDirectory($Tmp) | Out-Null
Push-Location $Tmp
$PingHost = '127.{0}.{1}.{2}' -f (Get-Random -Min 2 -Max 250), (Get-Random -Min 2 -Max 250), (Get-Random -Min 2 -Max 250)
function Parked { return @(Get-CimInstance Win32_Process -Filter "Name = 'PING.EXE' OR Name = 'ping.exe'" | Where-Object { "$($_.CommandLine)" -match [regex]::Escape($PingHost) }) }
function Stop-Parked { foreach ($p in (@(Parked))) { try { [Diagnostics.Process]::GetProcessById([int]$p.ProcessId).Kill() } catch { } } }
function Tree-Hash([string]$Dir) {
  return (Get-ChildItem $Dir -Recurse -File | Where-Object { $_.Name -ne 'nul' -and $_.Extension -notin '.sqlite', '.dcu', '.exe', '.rsm', '.map', '.drc', '.sqlite-wal', '.sqlite-shm', '.res', '.identcache', '.local', '.flag', '.log', '.err', '.out' -and $_.FullName -notmatch '\\Win64\\|\\Win32\\|\\__history\\|\\__recovery\\' } |
      Sort-Object FullName | ForEach-Object { "$($_.Name)|$((Get-FileHash $_.FullName -Algorithm SHA1).Hash)" }) -join "`n"
}
function Wait-For([scriptblock]$Cond, [int]$Seconds) {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.Elapsed.TotalSeconds -lt $Seconds) { if (& $Cond) { return $true }; Start-Sleep -Milliseconds 250 }
  return (& $Cond)
}
# narrowparam project + Basic.pas (extract-method fixture) with one redundant-parentheses finding on line 8
function New-Fx([string]$Tag) {
  $d = Join-Path $Tmp $Tag
  Copy-Item (Join-Path $Fx 'narrowparam') $d -Recurse
  $b = Join-Path $d 'Basic.pas'
  $t = [IO.File]::ReadAllText("$PSScriptRoot\..\refactor\extractmethod\Basic.pas") -replace "`r?`n", "`r`n"
  $t = $t.Replace('t := a + 1;', 't := ((a + 1));')
  [IO.File]::WriteAllText($b, $t, [Text.Encoding]::ASCII)
  $dpr = Join-Path $d 'NarrowParam.dpr'
  [IO.File]::WriteAllText($dpr, [IO.File]::ReadAllText($dpr).Replace("NpUse in 'NpUse.pas';", "NpUse in 'NpUse.pas',`r`n  Basic in 'Basic.pas';"), [Text.Encoding]::ASCII)
  $db = Join-Path $d 'p.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $d 'NarrowParam.dproj') --db $db --library-db none *> (Join-Path $Tmp "$Tag.index.log") }
  if ($LASTEXITCODE -ne 0) { throw "index $Tag exit $LASTEXITCODE" }
  $lines = $t -split "`r`n"
  $line = ([Array]::FindIndex($lines, [Predicate[string]] { param($l) $l -match 't := \(\(a \+ 1\)\)' })) + 1
  return @{ Dir = $d; Db = $db; Proj = (Join-Path $d 'NarrowParam.dproj'); Basic = $b; Line = $line }
}
# Starts the verb with an rsvars stub that parks the AFTER-build (a .BCK backup exists = the write happened),
# then sends `shutdown --db`; returns the exit code ($null = had to be killed) and whether the tree is restored.
function Invoke-ParkedShutdown([string]$Tag, [hashtable]$P, [string[]]$VerbArgs) {
  $before = Tree-Hash $P.Dir
  $flag = Join-Path $Tmp "$Tag-parked.flag"
  $bat  = Join-Path $Tmp "$Tag-rsvars.bat"
  $lines = @('@echo off', "call `"$Rsvars`"", "if not exist `"$($P.Dir)\*.BCK*`" goto :eof", "echo.> `"$flag`"", "ping -n 300 $PingHost > nul")
  [IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  $a = $VerbArgs + @('--rsvars', $bat, '--build-timeout', '600')
  $q = ($a | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' '
  $run = Start-Process -FilePath $Exe -ArgumentList $q -RedirectStandardOutput (Join-Path $Tmp "$Tag.out") -RedirectStandardError (Join-Path $Tmp "$Tag.err") -WorkingDirectory $Tmp -NoNewWindow -PassThru; $null = $run.Handle
  $parked = Wait-For { (Test-Path $flag) -or $run.HasExited } 300
  $isParked = $parked -and (Test-Path $flag) -and -not $run.HasExited
  $res = @{ Parked = $isParked; Code = $null; Same = $false }
  if ($isParked) {
    $null = & { $ErrorActionPreference = 'Continue'; & $Exe shutdown --db $P.Db --wait 60 2>&1 | ForEach-Object { "$_" } }
    $ended = Wait-For { $run.HasExited } 60
    $res.Code = if ($ended) { $run.ExitCode } else { try { $run.Kill() } catch { }; $null }
    Stop-Parked
    if (-not $ended) { $null = Wait-For { $run.HasExited } 30 }
    $res.Same = ((Tree-Hash $P.Dir) -ceq $before)
  } else { try { $run.Kill() } catch { } }
  Stop-Parked
  return $res
}

try {
  Write-Host 'S1: control channel admits lint --fix (source check)'
# 1.67 TAILS167B appended 'data' after 'lint --fix': the name may sit anywhere in the list, not only last.
  $cc = [IO.File]::ReadAllText("$PSScriptRoot\..\..\src\core\DRagLint.Core.ControlChannel.pas")
  Check "S1 ControlChannelEnabledFor names 'lint --fix'" ($cc -match "(?s)function ControlChannelEnabledFor\(.*?MatchText\(ACommand, \[[^\]]*'lint --fix'[^\]]*\]\)")

  if (Test-Path $Rsvars) {
    Write-Host 'P1: positive control -- extract-method (B21) on the same harness'
    $P = New-Fx 'p1'
    $r = Invoke-ParkedShutdown 'p1' $P @('extract-method', '--file', $P.Basic, '--from-line', "$($P.Line)", '--to-line', "$($P.Line + 1)", '--name', 'Extracted', '--apply', '--db', $P.Db)
    Check 'P1a setup: the after-build parked' $r.Parked
    Check 'P1b shutdown stops it: exit 1 (rolled back), not killed' ($r.Code -eq 1) "exit $($r.Code)"
    Check 'P1c the tree is byte-identical to before' $r.Same

    Write-Host 'G1: lint --fix --apply (gated) listens on the stand-down channel'
    $P = New-Fx 'g1'
    $r = Invoke-ParkedShutdown 'g1' $P @('lint', '--file', $P.Basic, '--db', $P.Db, '--library-db', 'none', '--fix', '--fix-line', "$($P.Line)", '--fix-rule', 'redundant-parentheses', '--apply')
    Check 'G1a setup: the after-build parked' $r.Parked ([IO.File]::ReadAllText((Join-Path $Tmp 'g1.err')))
    Check 'G1b shutdown stops it: exit 1 (rolled back), not killed' ($r.Code -eq 1) "exit $($r.Code)"
    Check 'G1c the tree is byte-identical to before' $r.Same
  } else { Write-Host 'SKIP P1/G1: no rsvars.bat' -ForegroundColor Yellow }
}
finally {
  Stop-Parked
  Pop-Location
  Write-Host "scratch: $Tmp"
}
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS'
