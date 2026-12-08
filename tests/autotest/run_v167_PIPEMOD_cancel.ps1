# drag-lint 1.67 lane TAILS167B (row B5) -- cancelling a running `drag-lint data export` (SPEC-PIPEMOD 3.7):
#   H-CTRL  a real Ctrl+Break (GenerateConsoleCtrlEvent into the export's own process group) cancels the job:
#           exit 2 / E_CANCELLED, journal ends CANCELLED, no module process left, `data resume` finishes it and the
#           result is byte for byte the uninterrupted export (POSITIVE CONTROL: the same run without the event
#           finishes EXPORTED).
#   H-STOP  `drag-lint stop-now --db <out dir>` reaches the running job through the maintenance control channel:
#           stop-now exits 0 ("exiting"), the job exits 4 (CONTROL_EXIT_STOOD_DOWN) with the journal ending
#           CANCELLED, no module left, `data resume` = the uninterrupted export. SAFETY CONTROL: stop-now naming
#           ANOTHER folder reaches nothing and the job keeps running (stop-now never touches an engine that does not
#           hold the named folder -- other lanes' engines are only asked their status).
#   H-HUNG  an engine that takes a status request and never answers (a fake control pipe of this runner, open for a
#           few seconds) no longer holds stop-now: it is skipped after the 5 s reply timeout ("no reply within").
#   The modules are dl-data-fake.exe (source, slow_ms) and dl-data-csv.exe (sink) in a PRIVATE engine folder.
#   Exit 0 = PASS, 1 = FAIL, 77 = SKIP (an exe is missing). No python; every wait is bounded (60 s).
param([string]$Exe = '',
      [string]$FakeExe = '',
      [string]$CsvExe = '',
      [string]$Scratch = '',
      [int]$ExpectedPass = 15)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if (-not $Exe) { $Exe = Join-Path $repo 'src\cli\Win64\Debug\drag-lint.exe' }
if (-not $FakeExe) { $FakeExe = Join-Path $repo 'src\tools\data-modules\fake\Win64\Debug\dl-data-fake.exe' }
if (-not $CsvExe) { $CsvExe = Join-Path $repo 'src\tools\data-modules\csv\Win64\Debug\dl-data-csv.exe' }
foreach ($f in @($Exe, $FakeExe, $CsvExe)) {
  if (-not (Test-Path $f)) { Write-Host "SKIP: missing $f (build it first: build_fake.bat / build_csv.bat)"; exit 77 }
}
$ownScratch = -not $Scratch
if ($ownScratch) { $Scratch = Join-Path ([IO.Path]::GetTempPath()) ('pipemod-cancel-' + [guid]::NewGuid().ToString('N')) }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
$script:pass = 0; $script:fail = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS $name" }
  else { $script:fail++; Write-Host "FAIL $name $detail" -ForegroundColor Red }
}

Add-Type -Namespace PmCancel -Name Native -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError = true)]
public static extern bool GenerateConsoleCtrlEvent(uint dwCtrlEvent, uint dwProcessGroupId);
'@
$CTRL_BREAK_EVENT = 1

# ---- private engine folder: the exe, its companions, modules\ ----
$eng = Join-Path $Scratch 'eng'
[IO.Directory]::CreateDirectory((Join-Path $eng 'modules')) | Out-Null
$exeDir = Split-Path $Exe -Parent
Copy-Item $Exe $eng -Force
foreach ($c in (Get-ChildItem $exeDir -Filter '*.dll')) { Copy-Item $c.FullName $eng -Force }
Copy-Item $FakeExe (Join-Path $eng 'modules\dl-data-fake.exe') -Force
Copy-Item $CsvExe (Join-Path $eng 'modules\dl-data-csv.exe') -Force
$dl = Join-Path $eng 'drag-lint.exe'
$env:DRAGLINT_MANIFEST = ''
$env:DL_DATA_FAKE_FAULTS = ''

function New-Psi([string[]]$argv, [bool]$ownGroup) {
  $psi = New-Object Diagnostics.ProcessStartInfo
  $psi.FileName = $dl
  foreach ($a in $argv) { $psi.ArgumentList.Add($a) }
  $psi.UseShellExecute = $false
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  # a console control event reaches only a process attached to this console, in its own group
  $psi.CreateNoWindow = -not $ownGroup
  $psi.CreateNewProcessGroup = $ownGroup
  return $psi
}

function Invoke-DL([string[]]$argv, [int]$timeoutMs = 120000) {
  $p = [Diagnostics.Process]::Start((New-Psi $argv $false))
  $outTask = $p.StandardOutput.ReadToEndAsync()
  $errTask = $p.StandardError.ReadToEndAsync()
  $p.StandardInput.Close()
  if (-not $p.WaitForExit($timeoutMs)) { $p.Kill($true); return [pscustomobject]@{ Code = -1; Out = ''; Err = 'TIMEOUT' } }
  $p.WaitForExit()
  return [pscustomobject]@{ Code = $p.ExitCode; Out = $outTask.Result; Err = $errTask.Result }
}

function Start-DL([string[]]$argv, [bool]$ownGroup) {
  $p = [Diagnostics.Process]::Start((New-Psi $argv $ownGroup))
  $o = $p.StandardOutput.ReadToEndAsync()
  $e = $p.StandardError.ReadToEndAsync()
  $p.StandardInput.Close()
  return [pscustomobject]@{ Proc = $p; Out = $o; Err = $e }
}

function Read-Shared([string]$path) {
  if (-not (Test-Path $path)) { return '' }
  $fs = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
  try { $sr = New-Object IO.StreamReader($fs); return $sr.ReadToEnd() } finally { $fs.Dispose() }
}

function Journal-Of([string]$out) { return Read-Shared (Join-Path $out '.dl-data-job\journal.txt') }

function Journal-Words([string]$out) {
  return @((Journal-Of $out) -split "`r?`n" | Where-Object { $_.Length -gt 20 } | ForEach-Object { ($_.Substring(20) -split ' ')[0] })
}

# one bounded wait: until the journal of $out holds $n BATCH lines or the process ended
function Wait-Batches([string]$out, [Diagnostics.Process]$proc, [int]$n) {
  $deadline = (Get-Date).AddSeconds(60)
  while (((Get-Date) -lt $deadline) -and -not $proc.HasExited -and
    (@((Journal-Of $out) -split "`n" | Where-Object { $_ -match ' BATCH ' }).Count -lt $n)) { Start-Sleep -Milliseconds 200 }
}

function Module-Pids([string]$out) {
  return @([regex]::Matches((Journal-Of $out), 'MODULE role=\w+ .*? pid=(\d+)') | ForEach-Object { [int]$_.Groups[1].Value })
}

# every *.csv of the output folder, name -> base64 of its bytes
function Csv-Bytes([string]$out) {
  $h = @{}
  foreach ($f in (Get-ChildItem $out -Filter '*.csv')) { $h[$f.Name] = [Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName)) }
  return $h
}

function Same-Csv([hashtable]$a, [hashtable]$b) {
  if ($a.Count -eq 0 -or $a.Count -ne $b.Count) { return $false }
  foreach ($k in $a.Keys) { if (-not $b.ContainsKey($k) -or $b[$k] -ne $a[$k]) { return $false } }
  return $true
}

function Write-Conn([string]$name, [string]$json) {
  $path = Join-Path $Scratch $name
  [IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding($false)))
  return $path
}

$ErrorActionPreference = 'Continue'   # a failing check must not end the run
$conn = Write-Conn 'conn.json' '{}'
# slow_ms is per row: 55 rows ~ 35 s, so the job outlives two stop-now runs (each pays 2 s per busy foreign engine pipe)
$connSlow = Write-Conn 'conn-slow.json' '{"slow_ms":600}'
$tables = 'ALLTYPES,NOKEY'
function Export-Args([string]$connFile, [string]$out) {
  return @('data', 'export', '--kind', 'fake', '--conn-file', $connFile, '--table', $tables, '--output', $out, '--batch-rows', '5', '--apply')
}

# ---- the uninterrupted reference (POSITIVE CONTROL of both groups: no event -> EXPORTED, never CANCELLED) ----
$outRef = Join-Path $Scratch 'o-ref'
$r = Invoke-DL (Export-Args $conn $outRef)
$refWords = Journal-Words $outRef
$ref = Csv-Bytes $outRef
Check 'H-REF.1 POSITIVE CONTROL: the export without any cancel finishes EXPORTED, exit 0' (($r.Code -eq 0) -and ($refWords[-1] -eq 'EXPORTED') -and -not ($refWords -contains 'CANCELLED') -and ($ref.Count -ge 2)) "code=$($r.Code) words=$($refWords -join ',') err=$($r.Err)"

# ---- H-CTRL: a real Ctrl+Break ----
$outCtrl = Join-Path $Scratch 'o-ctrl'
$run = Start-DL (Export-Args $connSlow $outCtrl) $true
Wait-Batches $outCtrl $run.Proc 3
$pids = Module-Pids $outCtrl
$sent = [PmCancel.Native]::GenerateConsoleCtrlEvent($CTRL_BREAK_EVENT, [uint32]$run.Proc.Id)
$exited = $run.Proc.WaitForExit(60000)
if (-not $exited) { $run.Proc.Kill($true) }
$run.Proc.WaitForExit()
$words = Journal-Words $outCtrl
Check 'H-CTRL.1 Ctrl+Break mid-run: the job stops with E_CANCELLED, exit 2' ($sent -and $exited -and ($run.Proc.ExitCode -eq 2) -and ($run.Err.Result -match 'E_CANCELLED')) "sent=$sent exited=$exited code=$($run.Proc.ExitCode) err=$($run.Err.Result)"
Check 'H-CTRL.2 the journal ends CANCELLED after at least one BATCH' (($words[-1] -eq 'CANCELLED') -and ($words -contains 'BATCH') -and -not ($words -contains 'EXPORTED')) "words=$($words -join ',')"
Start-Sleep -Milliseconds 500
$alive = @($pids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue })
Check 'H-CTRL.3 no module process outlives the cancel (both were running)' (($pids.Count -eq 2) -and ($alive.Count -eq 0)) "pids=$($pids -join ',') alive=$($alive -join ',')"
$r = Invoke-DL @('data', 'resume', '--job-dir', $outCtrl, '--conn-file', $conn)
Check 'H-CTRL.4 data resume finishes the cancelled job, exit 0, EXPORTED' (($r.Code -eq 0) -and ((Journal-Words $outCtrl)[-1] -eq 'EXPORTED')) "code=$($r.Code) err=$($r.Err)"
Check 'H-CTRL.5 the resumed result is byte for byte the uninterrupted export' (Same-Csv $ref (Csv-Bytes $outCtrl)) ''

# ---- H-HUNG: a control pipe that accepts and never answers (a fake engine of this runner, pid = this runner) ----
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$leaf = "drag-lint-ctl-$sid-s$((Get-Process -Id $PID).SessionId)-p$PID"
$server = New-Object IO.Pipes.NamedPipeServerStream($leaf, [IO.Pipes.PipeDirection]::InOut, 1)
$accept = $server.WaitForConnectionAsync()
try {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $r = Invoke-DL @('stop-now', '--db', (Join-Path $Scratch 'not-this-job'), '--wait', '5') 40000
  $ms = $sw.ElapsedMilliseconds
} finally { $server.Dispose() }
Check 'H-HUNG.1 a control pipe that never answers is skipped after the reply timeout, stop-now exits 0' (($r.Code -eq 0) -and $accept.IsCompleted -and ($r.Err -match "p$PID\: no status reply \(no reply within 5000 ms") -and ($ms -lt 35000)) "code=$($r.Code) ms=$ms accepted=$($accept.IsCompleted) err=$($r.Err)"

# ---- H-STOP: drag-lint stop-now --db <out dir> ----
$outStop = Join-Path $Scratch 'o-stop'
$run = Start-DL (Export-Args $connSlow $outStop) $false
Wait-Batches $outStop $run.Proc 3
$pids = Module-Pids $outStop
# SAFETY CONTROL first: another folder reaches nothing, and the job keeps running
$r = Invoke-DL @('stop-now', '--db', (Join-Path $Scratch 'not-this-job'), '--wait', '30')
Start-Sleep -Milliseconds 700
Check 'H-STOP.1 SAFETY: stop-now naming another folder signals nothing; the job keeps running' (($r.Code -eq 0) -and ($r.Out -match 'holds the named database') -and -not $run.Proc.HasExited) "code=$($r.Code) out=$($r.Out) exited=$($run.Proc.HasExited)"
$r = Invoke-DL @('stop-now', '--db', $outStop, '--wait', '30')
$exited = $run.Proc.WaitForExit(60000)
if (-not $exited) { $run.Proc.Kill($true) }
$run.Proc.WaitForExit()
$words = Journal-Words $outStop
Check 'H-STOP.2 stop-now --db <out dir> reaches the job (role data) and it says exiting, exit 0' (($r.Code -eq 0) -and ($r.Out -match '\bdata\b') -and ($r.Out -match 'exiting')) "code=$($r.Code) out=$($r.Out) err=$($r.Err)"
Check 'H-STOP.3 the job stands down: exit 4 (CONTROL_EXIT_STOOD_DOWN)' ($exited -and ($run.Proc.ExitCode -eq 4)) "exited=$exited code=$($run.Proc.ExitCode) err=$($run.Err.Result)"
Check 'H-STOP.4 the journal ends CANCELLED after at least one BATCH (the job stays consistent)' (($words[-1] -eq 'CANCELLED') -and ($words -contains 'BATCH') -and -not ($words -contains 'EXPORTED')) "words=$($words -join ',')"
Start-Sleep -Milliseconds 500
$alive = @($pids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue })
Check 'H-STOP.5 no module process outlives the stand-down' (($pids.Count -eq 2) -and ($alive.Count -eq 0)) "pids=$($pids -join ',') alive=$($alive -join ',')"
$r = Invoke-DL @('data', 'resume', '--job-dir', $outStop, '--conn-file', $conn)
Check 'H-STOP.6 data resume finishes the stood-down job, exit 0, EXPORTED' (($r.Code -eq 0) -and ((Journal-Words $outStop)[-1] -eq 'EXPORTED')) "code=$($r.Code) err=$($r.Err)"
Check 'H-STOP.7 the resumed result is byte for byte the uninterrupted export' (Same-Csv $ref (Csv-Bytes $outStop)) ''
$r = Invoke-DL @('stop-now', '--db', $outStop, '--wait', '5')
Check 'H-STOP.8 a finished job holds no channel: stop-now finds nothing' (($r.Code -eq 0) -and ($r.Out -match 'holds the named database')) "code=$($r.Code) out=$($r.Out)"

Write-Host ("SUMMARY pass={0} fail={1}" -f $script:pass, $script:fail)
if ($ownScratch) { try { [IO.Directory]::Delete($Scratch, $true) } catch { Write-Host "undeleted scratch $Scratch" } }
if ($script:fail -gt 0 -or $script:pass -lt $ExpectedPass) {
  Write-Host "V167 PIPEMOD cancel: FAIL ($($script:pass) pass, $($script:fail) fail, expected $ExpectedPass)" -ForegroundColor Red
  exit 1
}
Write-Host "V167 PIPEMOD cancel: PASS ($($script:pass))" -ForegroundColor Green
exit 0
