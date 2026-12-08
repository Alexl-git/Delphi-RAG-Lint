# drag-lint 1.67 lane PIPEMOD-CORE -- runner of the PIPEMOD shared-unit tests (SPEC-PIPEMOD section 10, "Unit (pure)").
#   1. builds tests\pipemod\PipeModTests.dpr for Win64 AND Win32 and runs both (every P-group, SUMMARY fail=0, at least
#      $ExpectedPass checks run -- a vacuous run fails);
#   2. builds src\tools\data-modules\fake\dl-data-fake.dproj for Win64 AND Win32 and drives each exe OUT OF PROCESS over
#      stdio (protocol dl-data 1): hello (bitness 64 / 32), open with a canary password, list-tables, read UNICODE and
#      BIGBLOB (a 5 MiB blob in B frames of at most 1 MiB, header included), close -> exit 0, stdout holds frames only, the canary is in no byte of
#      stdout or stderr; --caps --json equals the hello;
#   3. POSITIVE CONTROLS: stdout_noise must be detected as "not a frame", leak_password must put the canary on stderr
#      (so the two negative assertions above are able to fail).
# Exit 0 = PASS. Scratch under %TEMP%, deleted at the end. No python, no poll loop.
param([string]$Repo = '',
      [switch]$SkipBuild,
      [int]$ExpectedPass = 147)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
$canary = 'Canary-Pw-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
$work = Join-Path ([IO.Path]::GetTempPath()) ('pipemod-core-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$script:fail = 0
$script:pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS $name" }
  else { $script:fail++; Write-Host "FAIL $name $detail" -ForegroundColor Red }
}

function Invoke-Bat([string]$bat, [string]$arg, [string]$log) {
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" ' + $arg + ' > "' + $log + '" 2>&1"') -Wait -NoNewWindow
  $text = [IO.File]::ReadAllText($log)
  return ($text -match 'BUILD_EXITCODE=0') -and ($text -notmatch '\[dcc\w*\] Error|: error |Fatal: ')
}

function New-Frame([string]$json) {
  $payload = [Text.Encoding]::UTF8.GetBytes($json)
  $frame = New-Object byte[] (8 + $payload.Length)
  $frame[0] = 0x44; $frame[1] = 0x4C; $frame[2] = [byte][char]'J'; $frame[3] = 0
  [BitConverter]::GetBytes([uint32]$payload.Length).CopyTo($frame, 4)
  $payload.CopyTo($frame, 8)
  return ,$frame
}

# Runs a module with the given control messages on stdin; returns exit code, raw stdout bytes, stderr text.
function Invoke-Module([string]$exe, [string[]]$messages, [string]$faults = '', [switch]$KeepOpen) {
  $psi = New-Object Diagnostics.ProcessStartInfo
  $psi.FileName = $exe
  $psi.UseShellExecute = $false
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.CreateNoWindow = $true
  if ($faults) { $psi.EnvironmentVariables['DL_DATA_FAKE_FAULTS'] = $faults }
  $p = [Diagnostics.Process]::Start($psi)
  $errTask = $p.StandardError.ReadToEndAsync()
  $outBuf = New-Object IO.MemoryStream
  $outTask = $p.StandardOutput.BaseStream.CopyToAsync($outBuf)
  $id = 0
  foreach ($m in $messages) {
    $id++
    $json = $m.Substring(0, $m.Length - 1) + ',"id":' + $id + '}'
    $f = New-Frame $json
    $p.StandardInput.BaseStream.Write($f, 0, $f.Length)
  }
  $p.StandardInput.BaseStream.Flush()
  if ($KeepOpen) {
    # the host keeps stdin open after close: the module must still exit on its own
    $exited = $p.WaitForExit(10000)
    if (-not $exited) { $p.Kill() }
    $p.StandardInput.Close()
    $outTask.Wait()
    return [pscustomobject]@{ Code = $(if ($exited) { $p.ExitCode } else { -1 }); Out = $outBuf.ToArray(); Err = $errTask.Result }
  }
  $p.StandardInput.Close()
  if (-not $p.WaitForExit(120000)) { $p.Kill(); throw "module $exe did not exit in 120 s" }
  $outTask.Wait()
  return [pscustomobject]@{ Code = $p.ExitCode; Out = $outBuf.ToArray(); Err = $errTask.Result }
}

# Splits stdout into frames; .Noise = true when a byte sequence is not a frame.
function Split-Frames([byte[]]$bytes) {
  $pos = 0; $frames = @(); $noise = $false
  while ($pos -lt $bytes.Length) {
    if (($bytes.Length - $pos -lt 8) -or ($bytes[$pos] -ne 0x44) -or ($bytes[$pos + 1] -ne 0x4C)) { $noise = $true; break }
    $type = [char]$bytes[$pos + 2]
    $len = [BitConverter]::ToUInt32($bytes, $pos + 4)
    if ($pos + 8 + $len -gt $bytes.Length) { $noise = $true; break }
    $payload = New-Object byte[] $len
    [Array]::Copy($bytes, $pos + 8, $payload, 0, $len)
    $msg = $null
    if ($type -eq 'J') { $msg = [Text.Encoding]::UTF8.GetString($payload) | ConvertFrom-Json | ForEach-Object { $_ } }
    $frames += [pscustomobject]@{ Type = $type; Len = $len; Msg = $msg }
    $pos += 8 + $len
  }
  return [pscustomobject]@{ Frames = $frames; Noise = $noise }
}

try {
  $testBat = Join-Path $Repo 'tests\pipemod\build_pipemod_tests.bat'
  $fakeBat = Join-Path $Repo 'src\tools\data-modules\fake\build_fake.bat'
  foreach ($plat in 'Win64', 'Win32') {
    $exe = Join-Path $Repo "tests\pipemod\bin\$plat\PipeModTests.exe"
    if (-not $SkipBuild) {
      # 1.67 L2 T-11: a failed build must not leave the PREVIOUS exe to be run and reported green
      $fakeOld = Join-Path $Repo "src\tools\data-modules\fake\$plat\Debug\dl-data-fake.exe"
      foreach ($old in $exe, $fakeOld) { if (Test-Path -LiteralPath $old) { [IO.File]::Delete($old) } }
      Check "build PipeModTests $plat" (Invoke-Bat $testBat $plat (Join-Path $work "tests-$plat.log"))
      Check "build dl-data-fake $plat" (Invoke-Bat $fakeBat $plat (Join-Path $work "fake-$plat.log"))
    }
    if (-not (Test-Path -LiteralPath $exe)) { Check "PipeModTests $plat exe exists" $false $exe; continue }
    $log = Join-Path $work "run-$plat.log"
    & { $ErrorActionPreference = 'Continue'; & $exe *> $log }
    $code = $LASTEXITCODE
    $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY pass=(\d+) fail=(\d+)' | Select-Object -Last 1
    Select-String -LiteralPath $log -Pattern '^FAIL' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
    $ran = if ($sum) { [int]$sum.Matches[0].Groups[1].Value } else { 0 }
    Check "PipeModTests $plat ($ran checks, at least $ExpectedPass, 0 failed)" (($code -eq 0) -and $sum -and ($sum.Line -match 'fail=0\b') -and ($ran -ge $ExpectedPass)) "$($sum.Line) exit=$code"
  }

  foreach ($plat in 'Win64', 'Win32') {
    $fake = Join-Path $Repo "src\tools\data-modules\fake\$plat\Debug\dl-data-fake.exe"
    if (-not (Test-Path -LiteralPath $fake)) { Check "dl-data-fake $plat exe exists" $false $fake; continue }
    $bits = if ($plat -eq 'Win64') { 64 } else { 32 }
    $r = Invoke-Module $fake @(
      '{"t":"hello","protocol":1,"host_version":"runner","max_frame":16777216}',
      ('{"t":"open","mode":"read","conn":{"password":"' + $canary + '"},"job":{"id":"runner"}}'),
      '{"t":"list-tables"}',
      '{"t":"read","table":"UNICODE","order_by":["ID"]}',
      '{"t":"read","table":"BIGBLOB","order_by":["ID"]}',
      '{"t":"close"}')
    $s = Split-Frames $r.Out
    $hello = ($s.Frames | Where-Object { $_.Msg.t -eq 'hello' } | Select-Object -First 1).Msg
    $ends = @($s.Frames | Where-Object { $_.Msg.t -eq 'read-end' })
    $blobs = @($s.Frames | Where-Object { $_.Type -eq 'B' })
    Check "$plat out-of-process: exit 0, stdout is frames only" (($r.Code -eq 0) -and -not $s.Noise) "exit=$($r.Code) noise=$($s.Noise)"
    Check "$plat out-of-process: hello kind fake, protocol 1, bitness $bits" ($hello -and ($hello.kind -eq 'fake') -and ($hello.protocol -eq 1) -and ($hello.bitness -eq $bits))
    Check "$plat out-of-process: 7 tables, UNICODE 6 rows, BIGBLOB 5 rows" ((@(($s.Frames | Where-Object { $_.Msg.t -eq 'tables' }).Msg.tables).Count -eq 7) -and ($ends.Count -eq 2) -and ($ends[0].Msg.rows -eq 6) -and ($ends[1].Msg.rows -eq 5))
    Check "$plat out-of-process: the 5 MiB + 70000-byte blobs travel as 7 B frames whose payloads (header included) are at most 1 MiB" (($blobs.Count -eq 7) -and (@($blobs | Where-Object { $_.Len -gt 1048576 }).Count -eq 0)) "B=$($blobs.Count)"
    $outText = [Text.Encoding]::ASCII.GetString($r.Out)
    Check "$plat out-of-process: the password is in no byte of stdout or stderr" (($outText.IndexOf($canary) -lt 0) -and ($r.Err.IndexOf($canary) -lt 0))
    $capsJson = (& $fake --caps --json | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
    Check "$plat --caps --json equals the hello (kind, protocol, bitness, caps)" ($hello -and ($capsJson.kind -eq $hello.kind) -and ($capsJson.protocol -eq $hello.protocol) -and ($capsJson.bitness -eq $hello.bitness) -and (($capsJson.caps -join ',') -eq ($hello.caps -join ',')))
    $k = Invoke-Module $fake @('{"t":"hello","protocol":1}', '{"t":"close"}') -KeepOpen
    Check "$plat closed with stdin still open: the module exits by itself (exit 0 within 10 s)" ($k.Code -eq 0) "exit=$($k.Code)"
    # positive controls
    $n = Invoke-Module $fake @('{"t":"hello","protocol":1}', '{"t":"close"}') '{"stdout_noise":true}'
    Check "$plat POSITIVE CONTROL stdout_noise is detected as not-a-frame" (Split-Frames $n.Out).Noise
    $l = Invoke-Module $fake @('{"t":"hello","protocol":1}', ('{"t":"open","mode":"read","conn":{"password":"' + $canary + '","leak_password":true}}'), '{"t":"close"}')
    Check "$plat POSITIVE CONTROL leak_password puts the canary on stderr" ($l.Err.IndexOf($canary) -ge 0)
  }
}
finally {
  [IO.Directory]::Delete($work, $true)
}
Write-Host "SUMMARY pass=$($script:pass) fail=$($script:fail)"
if ($script:fail -gt 0) { Write-Host 'PIPEMOD-CORE: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PIPEMOD-CORE: PASS' -ForegroundColor Green
exit 0
