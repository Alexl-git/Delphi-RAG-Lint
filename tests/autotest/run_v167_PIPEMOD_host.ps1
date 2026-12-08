# drag-lint 1.67 lane PIPEMOD-HOST -- the host side of the data modules (SPEC-PIPEMOD sections 4, 5.1, 5.2, 5.6, 10):
#   `drag-lint data modules / probe / list / export / resume / discard` driven against dl-data-fake.exe (source) and
#   dl-data-csv.exe (sink) placed in a PRIVATE engine folder (<scratch>\eng\modules\), plus one manifest-named module.
#   Groups: H-HELP, H-MOD (discovery, version rule = C-OLD, protocol = E_PROTOCOL_VERSION), H-LIST, H-CRED (S6),
#   H-DRY (dry run writes nothing; E_TYPE_UNSUPPORTED), H-EXP (apply: files, journal words, chains, --json),
#   H-NEW (S2 / S3: a non-empty --out is refused), H-KILL-MOD (die_at_batch -> E_MODULE_DIED, resume = an
#   uninterrupted run byte for byte), H-KILL-HOST (host killed mid-run: no module left = T-ORPHAN, lock refuses a
#   second runner, resume = uninterrupted), H-DISC (discard: only a job-owned folder; positive controls).
#   Every negative assertion has a positive control next to it. Exit 0 = PASS. No python; the only waits are bounded
#   (a module / host process, at most 60 s each).
param([string]$Exe = '',
      [string]$FakeExe = '',
      [string]$CsvExe = '',
      [string]$Scratch = '',
      [int]$ExpectedPass = 0)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if (-not $Exe) { $Exe = Join-Path $repo 'src\cli\Win64\Debug\drag-lint.exe' }
if (-not $FakeExe) { $FakeExe = Join-Path $repo 'src\tools\data-modules\fake\Win64\Debug\dl-data-fake.exe' }
if (-not $CsvExe) { $CsvExe = Join-Path $repo 'src\tools\data-modules\csv\Win64\Debug\dl-data-csv.exe' }
foreach ($f in @($Exe, $FakeExe, $CsvExe)) {
  if (-not (Test-Path $f)) { Write-Host "SKIP: missing $f (build it first: build_fake.bat / build_csv.bat)"; exit 77 }
}
$ownScratch = -not $Scratch
if ($ownScratch) { $Scratch = Join-Path ([IO.Path]::GetTempPath()) ('pipemod-host-' + [guid]::NewGuid().ToString('N')) }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
$script:pass = 0; $script:fail = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS $name" }
  else { $script:fail++; Write-Host "FAIL $name $detail" -ForegroundColor Red }
}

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

function Invoke-DL([string[]]$argv, [string]$stdin = '', [int]$timeoutMs = 120000) {
  $psi = New-Object Diagnostics.ProcessStartInfo
  $psi.FileName = $dl
  foreach ($a in $argv) { $psi.ArgumentList.Add($a) }
  $psi.UseShellExecute = $false
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.CreateNoWindow = $true
  $p = [Diagnostics.Process]::Start($psi)
  $outTask = $p.StandardOutput.ReadToEndAsync()
  $errTask = $p.StandardError.ReadToEndAsync()
  if ($stdin) { $p.StandardInput.WriteLine($stdin) }
  $p.StandardInput.Close()
  if (-not $p.WaitForExit($timeoutMs)) { $p.Kill($true); return [pscustomobject]@{ Code = -1; Out = ''; Err = 'TIMEOUT' } }
  $p.WaitForExit()
  return [pscustomobject]@{ Code = $p.ExitCode; Out = $outTask.Result; Err = $errTask.Result }
}

function Read-Shared([string]$path) {
  if (-not (Test-Path $path)) { return '' }
  $fs = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
  try { $sr = New-Object IO.StreamReader($fs); return $sr.ReadToEnd() } finally { $fs.Dispose() }
}

function Journal-Words([string]$out) {
  $text = Read-Shared (Join-Path $out '.dl-data-job\journal.txt')
  return @($text -split "`r?`n" | Where-Object { $_.Length -gt 20 } | ForEach-Object { ($_.Substring(20) -split ' ')[0] })
}

function Read-B64([string]$path) {
  if (-not (Test-Path $path)) { return 'missing:' + $path }
  return [Convert]::ToBase64String([IO.File]::ReadAllBytes($path))
}

function Write-Conn([string]$name, [string]$json) {
  $path = Join-Path $Scratch $name
  [IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding($false)))
  return $path
}

$ErrorActionPreference = 'Continue'   # a failing check must not end the run
$version = (& { $ErrorActionPreference = 'Continue'; & $dl --version 2>$null } | Select-Object -Last 1)
$conn = Write-Conn 'conn.json' '{}'

# ---- H-HELP ----
$r = Invoke-DL @('data', '--help')
Check 'H-HELP.1 data --help exits 0 and documents the sub-verbs' (($r.Code -eq 0) -and ($r.Out -match 'data export') -and ($r.Out -match 'data resume')) "code=$($r.Code)"
$r = Invoke-DL @('data', 'modules', '--bogus')
Check 'H-HELP.2 an unknown flag is exit 3 (unknown-flag)' (($r.Code -eq 3) -and ($r.Err -match 'unknown-flag') -and ($r.Err -match 'unknown flag for data: --bogus')) "code=$($r.Code) err=$($r.Err)"
$r = Invoke-DL @('data', 'frobnicate')
Check 'H-HELP.3 an unknown sub-verb is exit 2, named' (($r.Code -eq 2) -and ($r.Err -match 'unknown data sub-verb "frobnicate"')) "code=$($r.Code)"
$r = Invoke-DL @('data', 'probe', '--kind', '..\..\evil')
Check 'H-HELP.4 --kind is a lookup key: path characters are a usage refusal' (($r.Code -eq 2) -and ($r.Err -match '--kind takes a module kind')) "code=$($r.Code) $($r.Err)"

# ---- H-MOD ----
$r = Invoke-DL @('data', 'modules', '--json')
$mods = $null; try { $mods = ($r.Out | ConvertFrom-Json | ForEach-Object { $_ }).modules } catch { }
$fake = @($mods | Where-Object { $_.kind -eq 'fake' })
$csv = @($mods | Where-Object { $_.kind -eq 'csv' })
Check 'H-MOD.1 data modules --json lists fake and csv from modules\, usable, used' (($r.Code -eq 0) -and ($fake.Count -eq 1) -and ($csv.Count -eq 1) -and $fake[0].usable -and $csv[0].usable -and ($fake[0].rule -eq 'modules') -and $fake[0].used) "code=$($r.Code) out=$($r.Out)"
Check 'H-MOD.2 the hello facts: version = engine, protocol 1, 64-bit, caps' (($fake[0].version -eq ($version -replace '^drag-lint ', '')) -and ($fake[0].protocol -eq 1) -and ($fake[0].bitness -eq 64) -and (@($fake[0].caps) -contains 'read')) "v=$($fake[0].version) engine=$version"
$r = Invoke-DL @('data', 'probe', '--kind', 'fake')
Check 'H-MOD.3 data probe --kind fake = exit 0' (($r.Code -eq 0) -and ($r.Out -match 'probe fake OK')) "code=$($r.Code) $($r.Err)"
$r = Invoke-DL @('data', 'probe', '--kind', 'nosuch')
Check 'H-MOD.4 an absent kind is the named refusal E_MODULE_MISSING, exit 2' (($r.Code -eq 2) -and ($r.Err -match 'REFUSED E_MODULE_MISSING nosuch')) "code=$($r.Code) $($r.Err)"
$env:DL_DATA_FAKE_FAULTS = '{"module_version":"0.9.0-old"}'
$r = Invoke-DL @('data', 'probe', '--kind', 'fake')
Check 'H-MOD.5 C-OLD: an installed module of another version is refused (E_MODULE_VERSION)' (($r.Code -eq 2) -and ($r.Err -match 'E_MODULE_VERSION')) "code=$($r.Code) $($r.Err)"
$man = Join-Path $Scratch 'manifest.json'
[IO.File]::WriteAllText($man, ('{"data":{"modules":{"fake":"' + ($FakeExe -replace '\\', '\\') + '"}}}'))
$env:DRAGLINT_MANIFEST = $man
$r = Invoke-DL @('data', 'probe', '--kind', 'fake')
Check 'H-MOD.6 positive control: the same old module named by the manifest is a warning, exit 0' (($r.Code -eq 0) -and ($r.Out -match 'warning: module version 0.9.0-old')) "code=$($r.Code) $($r.Out) $($r.Err)"
$env:DL_DATA_FAKE_FAULTS = ''
$r = Invoke-DL @('data', 'modules', '--json')
$mods = @(($r.Out | ConvertFrom-Json | ForEach-Object { $_ }).modules | Where-Object { $_.kind -eq 'fake' })
Check 'H-MOD.7 rule order: the manifest module is used, the modules\ one is listed as not used' (($mods.Count -eq 2) -and ($mods[0].rule -eq 'manifest') -and $mods[0].used -and -not $mods[1].used) "out=$($r.Out)"
$env:DRAGLINT_MANIFEST = ''
$env:DL_DATA_FAKE_FAULTS = '{"protocol":"future"}'
$r = Invoke-DL @('data', 'probe', '--kind', 'fake')
Check 'H-MOD.8 no common protocol major = E_PROTOCOL_VERSION, the module path is named' (($r.Code -eq 2) -and ($r.Err -match 'E_PROTOCOL_VERSION') -and ($r.Err -match 'dl-data-fake.exe')) "code=$($r.Code) $($r.Err)"
$env:DL_DATA_FAKE_FAULTS = '{"stdout_noise":true}'
$r = Invoke-DL @('data', 'probe', '--kind', 'fake')
Check 'H-MOD.9 noise on a module stdout = E_PROTOCOL (killed)' (($r.Code -eq 2) -and ($r.Err -match 'E_PROTOCOL')) "code=$($r.Code) $($r.Err)"
$env:DL_DATA_FAKE_FAULTS = ''

# ---- H-LIST ----
$r = Invoke-DL @('data', 'list', '--kind', 'fake', '--conn-file', $conn, '--json')
$tables = @(); try { $tables = @(($r.Out | ConvertFrom-Json | ForEach-Object { $_ }).tables | ForEach-Object { $_.name }) } catch { }
Check 'H-LIST.1 list-tables of the fake fixture' (($r.Code -eq 0) -and ($tables -contains 'ALLTYPES') -and ($tables -contains 'NOKEY') -and ($tables -contains 'UNSUP')) "code=$($r.Code) $($r.Out) $($r.Err)"
$r = Invoke-DL @('data', 'list', '--kind', 'fake', '--conn-file', $conn, '--describe', 'NOKEY', '--json')
$d = $null; try { $d = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
Check 'H-LIST.2 describe NOKEY: two columns, no key' (($r.Code -eq 0) -and (@($d.columns).Count -eq 2) -and (@($d.key).Count -eq 0)) "code=$($r.Code) $($r.Out)"
$r = Invoke-DL @('data', 'list', '--kind', 'fake')
Check 'H-LIST.3 list without a connection is a usage refusal' (($r.Code -eq 2) -and ($r.Err -match 'give the connection with --conn-file')) "code=$($r.Code)"

# ---- H-CRED (S6) ----
$canary = 'Canary-Pw-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
$r = Invoke-DL @('data', 'list', '--kind', 'fake', '--conn', ('{"password":"' + $canary + '"}'))
Check 'H-CRED.1 a password on the command line is refused and not echoed' (($r.Code -eq 2) -and ($r.Err -match 'no credential on the command line') -and -not (($r.Out + $r.Err).Contains($canary))) "code=$($r.Code) $($r.Err)"
$connPw = Write-Conn 'conn-pw.json' ('{"password":"' + $canary + '","leak_password":true}')
$outCred = Join-Path $Scratch 'o-cred'
$r = Invoke-DL @('data', 'export', '--kind', 'fake', '--conn-file', $connPw, '--table', 'NOKEY', '--output', $outCred, '--apply', '--json', '--verbose')
$jobFiles = (Read-Shared (Join-Path $outCred '.dl-data-job\journal.txt')) + (Read-Shared (Join-Path $outCred '.dl-data-job\job.log')) + (Read-Shared (Join-Path $outCred '.dl-data-job\job.json'))
Check 'H-CRED.2 the canary is in no byte of stdout, stderr, journal, job.log, job.json' (($r.Code -eq 0) -and -not (($r.Out + $r.Err + $jobFiles).Contains($canary))) "code=$($r.Code) $($r.Err)"
Check 'H-CRED.3 positive control: the module DID leak it (leak_password) and the host scrubbed that line' ((Read-Shared (Join-Path $outCred '.dl-data-job\job.log')) -match 'connecting with password \*\*\*') 'job.log has no scrubbed leak line'

# ---- H-DRY ----
$outDry = Join-Path $Scratch 'o-dry'
$r = Invoke-DL @('data', 'export', '--kind', 'fake', '--conn-file', $conn, '--table', 'ALLTYPES,NOKEY,UNICODE,EMPTY,BIGBLOB', '--output', $outDry, '--json')
$j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
Check 'H-DRY.1 dry run: exit 0, five tables planned with counts, nothing written' (($r.Code -eq 0) -and (@($j.tables).Count -eq 5) -and (($j.tables | Where-Object { $_.table -eq 'ALLTYPES' }).source_rows -eq 50) -and -not (Test-Path $outDry)) "code=$($r.Code) $($r.Err)"
$r = Invoke-DL @('data', 'export', '--kind', 'fake', '--conn-file', $conn, '--table', 'UNSUP', '--output', $outDry, '--apply')
Check 'H-DRY.2 a column without a wire type refuses the export BEFORE anything is written' (($r.Code -eq 2) -and ($r.Err -match 'E_TYPE_UNSUPPORTED') -and -not (Test-Path $outDry)) "code=$($r.Code) $($r.Err)"
$r = Invoke-DL @('data', 'export', '--kind', 'fake', '--conn-file', $conn, '--table', 'NOSUCH', '--output', $outDry)
Check 'H-DRY.3 an unknown table is refused by name' (($r.Code -eq 2) -and ($r.Err -match 'E_TABLE') -and ($r.Err -match 'NOSUCH')) "code=$($r.Code) $($r.Err)"

# ---- H-EXP ----
$outRef = Join-Path $Scratch 'o-ref'
$r = Invoke-DL @('data', 'export', '--kind', 'fake', '--conn-file', $conn, '--table', 'ALLTYPES,NOKEY,UNICODE,EMPTY,BIGBLOB', '--output', $outRef, '--batch-rows', '7', '--apply', '--json')
$j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
$words = Journal-Words $outRef
$all = $j.tables | Where-Object { $_.table -eq 'ALLTYPES' }
Check 'H-EXP.1 export --apply: exit 0, every table done' (($r.Code -eq 0) -and (@($j.tables | Where-Object { $_.status -eq 'done' }).Count -eq 5)) "code=$($r.Code) $($r.Err) $($r.Out)"
Check 'H-EXP.2 ALLTYPES: 50 rows in 8 batches of at most 7' (($all.rows -eq 50) -and ($all.batches -eq 8)) "rows=$($all.rows) batches=$($all.batches)"
Check 'H-EXP.3 one TABLE.csv per table and the module export.json' ((Test-Path (Join-Path $outRef 'ALLTYPES.csv')) -and (Test-Path (Join-Path $outRef 'BIGBLOB.csv')) -and (Test-Path (Join-Path $outRef 'export.json'))) (Get-ChildItem $outRef -ErrorAction SilentlyContinue | ForEach-Object Name)
Check 'H-EXP.4 journal words: CREATED, MODULE x2, TABLE-BEGIN / TABLE-DONE x5, EXPORTED last' (($words[0] -eq 'CREATED') -and (@($words | Where-Object { $_ -eq 'MODULE' }).Count -eq 2) -and (@($words | Where-Object { $_ -eq 'TABLE-BEGIN' }).Count -eq 5) -and (@($words | Where-Object { $_ -eq 'TABLE-DONE' }).Count -eq 5) -and ($words[-1] -eq 'EXPORTED')) ($words -join ',')
$batchLines = @((Read-Shared (Join-Path $outRef '.dl-data-job\journal.txt')) -split "`r?`n" | Where-Object { $_ -match ' BATCH table=ALLTYPES ' })
$doneLine = @((Read-Shared (Join-Path $outRef '.dl-data-job\journal.txt')) -split "`r?`n" | Where-Object { $_ -match ' TABLE-DONE table=ALLTYPES ' })
Check 'H-EXP.5 one BATCH line per acknowledged batch; the last chain = TABLE-DONE chain = --json chain' (($batchLines.Count -eq 8) -and ($batchLines[-1] -match "chain=$($all.chain)") -and ($doneLine[0] -match "chain=$($all.chain)") -and ($all.chain.Length -eq 64)) "batches=$($batchLines.Count) chain=$($all.chain)"
Check 'H-EXP.6 --json shape: verb, apply, job_id, modules (source + sink), tables' (($j.verb -eq 'export') -and $j.apply -and $j.job_id -and (@($j.modules).Count -eq 2)) $r.Out
$csvText = Read-Shared (Join-Path $outRef 'NOKEY.csv')
Check 'H-EXP.7 NOKEY.csv holds its five rows' (($csvText -split "`n" | Where-Object { $_ -match '^"?\d+"?,"?n\d' }).Count -eq 5) $csvText

# ---- H-NEW (S2 / S3) ----
$r = Invoke-DL @('data', 'export', '--kind', 'fake', '--conn-file', $conn, '--table', 'NOKEY', '--output', $outRef, '--apply')
Check 'H-NEW.1 an existing non-empty --out is refused (E_TARGET_NOT_NEW), nothing changes' (($r.Code -eq 2) -and ($r.Err -match 'E_TARGET_NOT_NEW') -and ((Journal-Words $outRef)[-1] -eq 'EXPORTED')) "code=$($r.Code) $($r.Err)"
$outEmpty = Join-Path $Scratch 'o-empty'
[IO.Directory]::CreateDirectory($outEmpty) | Out-Null
$r = Invoke-DL @('data', 'export', '--kind', 'fake', '--conn-file', $conn, '--table', 'NOKEY', '--out', $outEmpty, '--apply')
Check 'H-NEW.2 positive control: an existing EMPTY folder is accepted (and --out is the alias of --output)' (($r.Code -eq 0) -and (Test-Path (Join-Path $outEmpty 'NOKEY.csv'))) "code=$($r.Code) $($r.Err)"
$r = Invoke-DL @('data', 'resume', '--job-dir', $outRef)
Check 'H-NEW.3 resume of a complete export: nothing to resume, exit 2' (($r.Code -eq 2) -and ($r.Err -match 'nothing to resume')) "code=$($r.Code) $($r.Err)"

# ---- H-KILL-MOD: the source dies at batch 3 ----
$outKill = Join-Path $Scratch 'o-killmod'
$connDie = Write-Conn 'conn-die.json' '{"die_at_batch":3}'
$r = Invoke-DL @('data', 'export', '--kind', 'fake', '--conn-file', $connDie, '--table', 'ALLTYPES,NOKEY,UNICODE,EMPTY,BIGBLOB', '--output', $outKill, '--batch-rows', '7', '--apply')
$jt = Read-Shared (Join-Path $outKill '.dl-data-job\journal.txt')
Check 'H-KILL-MOD.1 a module that dies is E_MODULE_DIED, exit 2, journal FAILED after batches 0..2' (($r.Code -eq 2) -and ($r.Err -match 'E_MODULE_DIED') -and ($jt -match 'FAILED table=ALLTYPES rows_total=21 code=E_MODULE_DIED') -and (@($jt -split "`n" | Where-Object { $_ -match ' BATCH ' }).Count -eq 3)) "code=$($r.Code) $($r.Err)"
$r = Invoke-DL @('data', 'resume', '--job-dir', $outKill, '--conn-file', $conn, '--json')
$j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
$same = $true
foreach ($t in @('ALLTYPES', 'NOKEY', 'UNICODE', 'EMPTY', 'BIGBLOB')) {
  if ((Read-B64 (Join-Path $outRef "$t.csv")) -ne (Read-B64 (Join-Path $outKill "$t.csv"))) { $same = $false; Write-Host "  differs: $t.csv" }
}
Check 'H-KILL-MOD.2 resume: exit 0, ALLTYPES resumed from row 21' (($r.Code -eq 0) -and (($j.tables | Where-Object { $_.table -eq 'ALLTYPES' }).status -eq 'resumed') -and ((Read-Shared (Join-Path $outKill '.dl-data-job\journal.txt')) -match 'RESUMED table=ALLTYPES from_rows=21')) "code=$($r.Code) $($r.Err) $($r.Out)"
Check 'H-KILL-MOD.3 the resumed export = the uninterrupted one, byte for byte, same chain' ($same -and (($j.tables | Where-Object { $_.table -eq 'ALLTYPES' }).chain -eq $all.chain)) 'files or chain differ'

# ---- H-KILL-HOST: the host is killed mid-run ----
$outHost = Join-Path $Scratch 'o-killhost'
$connSlow = Write-Conn 'conn-slow.json' '{"slow_ms":100}'
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $dl
foreach ($a in @('data', 'export', '--kind', 'fake', '--conn-file', $connSlow, '--table', 'ALLTYPES,NOKEY', '--output', $outHost, '--batch-rows', '5', '--apply')) { $psi.ArgumentList.Add($a) }
$psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
$hostProc = [Diagnostics.Process]::Start($psi)
$null = $hostProc.StandardOutput.ReadToEndAsync(); $null = $hostProc.StandardError.ReadToEndAsync()
$deadline = (Get-Date).AddSeconds(60)
while (((Get-Date) -lt $deadline) -and -not $hostProc.HasExited -and (@((Read-Shared (Join-Path $outHost '.dl-data-job\journal.txt')) -split "`n" | Where-Object { $_ -match ' BATCH ' }).Count -lt 3)) { Start-Sleep -Milliseconds 200 }
$r = Invoke-DL @('data', 'resume', '--job-dir', $outHost, '--conn-file', $conn)
Check 'H-KILL-HOST.1 a second runner on a running job: job is running (pid N), exit 2' (($r.Code -eq 2) -and ($r.Err -match "E_JOB_RUNNING") -and ($r.Err -match "pid $($hostProc.Id)")) "code=$($r.Code) $($r.Err)"
$pids = @([regex]::Matches((Read-Shared (Join-Path $outHost '.dl-data-job\journal.txt')), 'MODULE role=\w+ .*? pid=(\d+)') | ForEach-Object { [int]$_.Groups[1].Value })
$alive = @($pids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue })
Check 'H-KILL-HOST.2 positive control: both module processes run while the host runs' (($pids.Count -eq 2) -and ($alive.Count -eq 2)) "pids=$($pids -join ',') alive=$($alive -join ',')"
$hostProc.Kill()
$hostProc.WaitForExit(10000) | Out-Null
$deadline = (Get-Date).AddSeconds(10)
while (((Get-Date) -lt $deadline) -and @($pids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue }).Count -gt 0) { Start-Sleep -Milliseconds 200 }
$alive = @($pids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue })
Check 'H-KILL-HOST.3 T-ORPHAN: no module process outlives the killed host (by PID)' (($pids.Count -eq 2) -and ($alive.Count -eq 0)) "alive=$($alive -join ',')"
$r = Invoke-DL @('data', 'resume', '--job-dir', (Join-Path $outHost '.dl-data-job'), '--conn-file', $conn, '--json')
$j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
$outRef5 = Join-Path $Scratch 'o-ref5'
$r5 = Invoke-DL @('data', 'export', '--kind', 'fake', '--conn-file', $conn, '--table', 'ALLTYPES,NOKEY', '--output', $outRef5, '--batch-rows', '5', '--apply')
$same = ($r5.Code -eq 0)
foreach ($t in @('ALLTYPES', 'NOKEY')) {
  if ((Read-B64 (Join-Path $outRef5 "$t.csv")) -ne (Read-B64 (Join-Path $outHost "$t.csv"))) { $same = $false; Write-Host "  differs: $t.csv" }
}
Check 'H-KILL-HOST.4 resume after the kill (job folder given): exit 0, = an uninterrupted run byte for byte' (($r.Code -eq 0) -and $same) "code=$($r.Code) $($r.Err)"
Check 'H-KILL-HOST.5 the journal says RESUMED (from rows or restarted) and ends EXPORTED' (((Read-Shared (Join-Path $outHost '.dl-data-job\journal.txt')) -match 'RESUMED table=ALLTYPES') -and ((Journal-Words $outHost)[-1] -eq 'EXPORTED')) (Journal-Words $outHost) -join ','

# ---- H-DISC ----
$foreign = Join-Path $Scratch 'o-foreign'
[IO.Directory]::CreateDirectory($foreign) | Out-Null
[IO.File]::WriteAllText((Join-Path $foreign 'keep.txt'), 'not a job')
$r = Invoke-DL @('data', 'discard', '--job-dir', $foreign)
Check 'H-DISC.1 a folder without a job is refused, nothing deleted' (($r.Code -eq 2) -and ($r.Err -match 'E_NOT_A_JOB') -and (Test-Path (Join-Path $foreign 'keep.txt'))) "code=$($r.Code) $($r.Err)"
[IO.File]::WriteAllText((Join-Path $outEmpty 'notes.docx'), 'user file')
$r = Invoke-DL @('data', 'discard', '--job-dir', $outEmpty)
Check 'H-DISC.2 a job folder holding a file the export did not write is refused, nothing deleted' (($r.Code -eq 2) -and ($r.Err -match 'notes.docx') -and (Test-Path (Join-Path $outEmpty 'NOKEY.csv'))) "code=$($r.Code) $($r.Err)"
$r = Invoke-DL @('data', 'discard', '--job-dir', $outRef)
Check 'H-DISC.3 positive control: a job-owned export folder is deleted' (($r.Code -eq 0) -and ($r.Out -match 'DISCARDED') -and -not (Test-Path $outRef)) "code=$($r.Code) $($r.Err)"

# ---- summary ----
if ($ownScratch) { try { [IO.Directory]::Delete($Scratch, $true) } catch { Write-Host "note: scratch left: $Scratch" } }
$min = if ($ExpectedPass -gt 0) { $ExpectedPass } else { $script:pass + $script:fail }
Write-Host ("SUMMARY pass={0} fail={1}" -f $script:pass, $script:fail)
if (($script:fail -gt 0) -or ($script:pass -lt $min) -or ($script:pass -eq 0)) { exit 1 }
exit 0
