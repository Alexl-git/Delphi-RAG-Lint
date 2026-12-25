# drag-lint 1.67 lane PIPEMOD-PDX -- runner of the Paradox data module (SPEC-PIPEMOD 8.2, sections 4 and 7).
#   0. exit 77 = SKIP while a process named -BusyProcess runs (default Loader*), and when no BDE is installed (HKLM 32-bit view "Borland\Database Engine" DLLPATH + idapi32.dll);
#   1. builds PdxTests.exe and dl-data-paradox.exe (Win32 ONLY) unless -SkipBuild;
#   2. checks the committed fixture against fixture.json (SHA-256 per file) and copies it to a private scratch folder
#      (the committed set is never opened by BDE);
#   3. runs PdxTests --run on the copy (in-process driver checks, literal expectations; at least $ExpectedPass);
#   4. drives dl-data-paradox.exe OUT OF PROCESS over stdio (protocol dl-data 1): hello (kind, bitness 32, caps without
#      write-new), open write-new refused, list / describe / read / count, close -> exit 0, stdout holds frames only,
#      a canary password is in no byte of stdout / stderr (C-CRED); --caps --json = hello caps;
#   5. standalone CLI: list, export to a NEW folder (CSV + export.json, exit 1 = done with the W_FMTMEMO_RAW
#      warning), a password inside --conn is refused (exit 2);
#   6. C-RO: the scratch copy has the same SHA-256 per file after everything and no file came or went (positive
#      control: one flipped byte in a second copy IS detected);
#   7. C-MEM: a generated 2,000,000-row keyless table is streamed through the protocol; read-end rows = 2,000,000 and
#      the module's PEAK working set stays under 64 MiB + 3 batches (positive control: the bound is not vacuous --
#      the measured peak is > 0 and rows really moved).
# Exit 0 = PASS. Scratch under -Work (default: %TEMP%\pipemod-pdx-<guid>), deleted at the end. No python, no poll loop.
param([string]$Repo = '',
      [string]$Work = '',
      [switch]$SkipBuild,
      [switch]$SkipMem,
      [int]$BigRows = 2000000,
      [int]$ExpectedPass = 86,
      [string]$BusyProcess = 'Loader*')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..\..\..").Path }
$ErrorActionPreference = 'Stop'

# ---- 0. is somebody's data load running? is the BDE present? ----
# The BDE keeps one state for the whole machine: a test beside a running Loader can stop the load.
$busy = @(Get-Process -Name $BusyProcess -ErrorAction SilentlyContinue)
if ($busy.Count -gt 0) {
  Write-Host "SKIP paradox: $($busy[0].ProcessName) (pid $($busy[0].Id)) is running and may use the BDE"
  exit 77
}
$bdeKey = 'HKLM:\SOFTWARE\WOW6432Node\Borland\Database Engine'
if (-not [Environment]::Is64BitOperatingSystem) { $bdeKey = 'HKLM:\SOFTWARE\Borland\Database Engine' }
$dllPath = (Get-ItemProperty $bdeKey -ErrorAction SilentlyContinue).DLLPath
if (-not $dllPath -or -not (Test-Path (Join-Path $dllPath 'idapi32.dll'))) {
  Write-Host "SKIP paradox: no BDE installed ($bdeKey DLLPATH / idapi32.dll)"
  exit 77
}

# a Paradox password has at most 15 characters (BDE refuses a longer one at AddPassword)
$canary = 'Cnry' + [guid]::NewGuid().ToString('N').Substring(0, 8)
if (-not $Work) { $Work = Join-Path ([IO.Path]::GetTempPath()) ('pipemod-pdx-' + [guid]::NewGuid().ToString('N')) }
[IO.Directory]::CreateDirectory($Work) | Out-Null
$script:fail = 0
$script:pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS $name" }
  else { $script:fail++; Write-Host "FAIL $name $detail" -ForegroundColor Red }
}

function Invoke-Bat([string]$bat, [string]$log) {
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" > "' + $log + '" 2>&1"') -Wait -NoNewWindow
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

function Get-Messages([string[]]$messages) {
  $buf = New-Object IO.MemoryStream
  $id = 0
  foreach ($m in $messages) {
    $id++
    $f = New-Frame ($m.Substring(0, $m.Length - 1) + ',"id":' + $id + '}')
    $buf.Write($f, 0, $f.Length)
  }
  return ,$buf.ToArray()
}

# Runs the module with control messages on stdin; returns exit code, raw stdout bytes, stderr text.
function Invoke-Module([string]$exe, [string[]]$messages) {
  $psi = New-Object Diagnostics.ProcessStartInfo
  $psi.FileName = $exe
  $psi.UseShellExecute = $false
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.CreateNoWindow = $true
  # stdin is BINARY: no encoding preamble may reach the module (Windows PowerShell 5 would send a UTF-8 BOM)
  if ($psi.PSObject.Properties['StandardInputEncoding']) { $psi.StandardInputEncoding = New-Object Text.UTF8Encoding $false }
  else { try { [Console]::InputEncoding = New-Object Text.UTF8Encoding $false } catch { } }
  $p = [Diagnostics.Process]::Start($psi)
  $errTask = $p.StandardError.ReadToEndAsync()
  $outBuf = New-Object IO.MemoryStream
  $outTask = $p.StandardOutput.BaseStream.CopyToAsync($outBuf)
  $in = Get-Messages $messages
  $p.StandardInput.BaseStream.Write($in, 0, $in.Length)
  $p.StandardInput.BaseStream.Flush()
  $p.StandardInput.Close()
  if (-not $p.WaitForExit(120000)) { $p.Kill(); throw "module $exe did not exit in 120 s" }
  $outTask.Wait()
  return [pscustomobject]@{ Code = $p.ExitCode; Out = $outBuf.ToArray(); Err = $errTask.Result }
}

function Split-Frames([byte[]]$bytes) {
  $pos = 0; $frames = @(); $noise = $false
  while ($pos -lt $bytes.Length) {
    if (($bytes.Length - $pos -lt 8) -or ($bytes[$pos] -ne 0x44) -or ($bytes[$pos + 1] -ne 0x4C)) { $noise = $true; break }
    $type = [char]$bytes[$pos + 2]
    $len = [BitConverter]::ToUInt32($bytes, $pos + 4)
    if ($pos + 8 + $len -gt $bytes.Length) { $noise = $true; break }
    $msg = $null; $blob = $null
    if ($type -eq 'J') { $msg = [Text.Encoding]::UTF8.GetString($bytes, $pos + 8, $len) | ConvertFrom-Json | ForEach-Object { $_ } }
    if ($type -eq 'B') { $blob = [pscustomobject]@{ Batch = [BitConverter]::ToUInt32($bytes, $pos + 8); Id = [BitConverter]::ToUInt32($bytes, $pos + 12); Start = $pos + 17; Count = $len - 9 } }
    $frames += [pscustomobject]@{ Type = $type; Len = $len; Msg = $msg; Blob = $blob }
    $pos += 8 + $len
  }
  return [pscustomobject]@{ Frames = $frames; Noise = $noise }
}

# Runs a native exe; stderr is dropped (it is the module log), never a terminating error (Windows PowerShell 5).
function Invoke-Exe([string]$exe, [string[]]$argv) {
  $old = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try { $o = & { $ErrorActionPreference = 'Continue'; & $exe @argv 2>$null }; $code = $LASTEXITCODE } finally { $ErrorActionPreference = $old }
  return [pscustomobject]@{ Out = @($o); Code = $code }
}

function Get-TreeHash([string]$dir) {
  $lines = Get-ChildItem $dir -File | Sort-Object Name | ForEach-Object { $_.Name + '=' + (Get-FileHash $_.FullName -Algorithm SHA256).Hash }
  return ($lines -join "`n")
}

function Json-Str([string]$s) { return ($s | ConvertTo-Json) }

# blob byte i = (i * 31 + 7) mod 251 (PipeMod.ParadoxFixture PdxMakeBlob); period 251, tiled
function Get-PatternHash([int]$size) {
  $period = New-Object byte[] 251
  for ($i = 0; $i -lt 251; $i++) { $period[$i] = [byte](($i * 31 + 7) % 251) }
  $buf = New-Object byte[] $size
  for ($o = 0; $o -lt $size; $o += 251) { [Buffer]::BlockCopy($period, 0, $buf, $o, [Math]::Min(251, $size - $o)) }
  return [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($buf))
}

Add-Type -Namespace PdxRun -Name Mem -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)]
public struct PMC { public uint cb; public uint PageFaultCount; public UIntPtr PeakWorkingSetSize; public UIntPtr WorkingSetSize;
  public UIntPtr QuotaPeakPagedPoolUsage; public UIntPtr QuotaPagedPoolUsage; public UIntPtr QuotaPeakNonPagedPoolUsage;
  public UIntPtr QuotaNonPagedPoolUsage; public UIntPtr PagefileUsage; public UIntPtr PeakPagefileUsage; }
[DllImport("psapi.dll", SetLastError = true)]
public static extern bool GetProcessMemoryInfo(IntPtr hProcess, out PMC counters, uint size);
public static ulong PeakWorkingSet(IntPtr h) { PMC c; c.cb = (uint)Marshal.SizeOf(typeof(PMC));
  if (!GetProcessMemoryInfo(h, out c, c.cb)) return 0; return c.PeakWorkingSetSize.ToUInt64(); }
'@

try {
  $pdxDir = Join-Path $Repo 'tests\pipemod\fixtures\paradox'
  $modDir = Join-Path $Repo 'src\tools\data-modules\paradox'
  $testsExe = Join-Path $pdxDir 'bin\Win32\PdxTests.exe'
  $exe = Join-Path $modDir 'Win32\Debug\dl-data-paradox.exe'

  # ---- 1. build ----
  if (-not $SkipBuild) {
    Check 'build PdxTests (Win32)' (Invoke-Bat (Join-Path $pdxDir 'build_pdx_tests.bat') (Join-Path $Work 'tests.log'))
    Check 'build dl-data-paradox (Win32)' (Invoke-Bat (Join-Path $modDir 'build_paradox.bat') (Join-Path $Work 'module.log'))
  }
  Check 'module exe exists' (Test-Path $exe)
  $pe = [IO.File]::ReadAllBytes($exe)
  $peOff = [BitConverter]::ToInt32($pe, 0x3C)
  Check 'module exe is PE32 (machine i386)' ([BitConverter]::ToUInt16($pe, $peOff + 4) -eq 0x14C)

  # ---- 2. fixture integrity + private copy ----
  $tables = Join-Path $pdxDir 'tables'
  $desc = Get-Content (Join-Path $pdxDir 'fixture.json') -Raw | ConvertFrom-Json | ForEach-Object { $_ }
  $bad = @()
  foreach ($f in $desc.files) {
    $p = Join-Path $tables $f.name
    if (-not (Test-Path $p) -or ((Get-FileHash $p -Algorithm SHA256).Hash -ne $f.sha256)) { $bad += $f.name }
  }
  Check "committed fixture = fixture.json ($($desc.files.Count) files, SHA-256)" (($bad.Count -eq 0) -and ($desc.files.Count -ge 6)) ($bad -join ',')
  Check 'committed fixture holds no file the descriptor does not name' ((Get-ChildItem $tables -File).Count -eq $desc.files.Count)
  $copy = Join-Path $Work 'fixture'
  [IO.Directory]::CreateDirectory($copy) | Out-Null
  Get-ChildItem $tables -File | Copy-Item -Destination $copy
  $hashBefore = Get-TreeHash $copy

  # ---- 3. in-process tests ----
  $copyIn = Join-Path $Work 'fixture-inproc'
  [IO.Directory]::CreateDirectory($copyIn) | Out-Null
  Get-ChildItem $tables -File | Copy-Item -Destination $copyIn
  $x = Invoke-Exe $testsExe @('--run', $copyIn, (Join-Path $Work 'inproc-tmp'))
  $out = $x.Out
  $code = $x.Code
  $out | Where-Object { $_ -match '^FAIL' } | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
  $sum = ($out | Where-Object { $_ -match '^SUMMARY' }) -join ''
  $inPass = if ($sum -match 'pass=(\d+)') { [int]$Matches[1] } else { 0 }
  Check "PdxTests in-process: $sum (exit 0, at least $ExpectedPass)" (($code -eq 0) -and ($inPass -ge $ExpectedPass)) "exit=$code"

  # ---- 4. out of process ----
  $jobTmp = Join-Path $Work 'job'
  $conn = '{"directory":' + (Json-Str $copy) + '}'
  $job = '{"id":"pdx-run","tmp_dir":' + (Json-Str $jobTmp) + '}'
  $r = Invoke-Module $exe @(
    '{"t":"hello","protocol":1,"host_version":"1.67.0","max_frame":16777216}',
    ('{"t":"open","mode":"write-new","conn":' + $conn + ',"job":' + $job + '}'),
    ('{"t":"open","mode":"read","conn":{"directory":' + (Json-Str $copy) + ',"password":"' + $canary + '"},"job":' + $job + '}'),
    '{"t":"list-tables"}',
    '{"t":"describe","table":"ALLTYPES"}',
    '{"t":"read","table":"ALLTYPES","order_by":["ID"],"batch_rows":2}',
    '{"t":"read","table":"CP866"}',
    '{"t":"count","table":"KEYLESS"}',
    '{"t":"write-begin","table":"ALLTYPES","columns":[]}',
    '{"t":"describe","table":"PASSWD"}',
    '{"t":"close"}')
  $s = Split-Frames $r.Out
  $msgs = @($s.Frames | Where-Object { $_.Type -eq 'J' } | ForEach-Object { $_.Msg })
  $hello = $msgs | Where-Object { $_.t -eq 'hello' } | Select-Object -First 1
  Check 'OOP exit 0 after close' ($r.Code -eq 0) "exit=$($r.Code) err=$($r.Err)"
  Check 'OOP stdout holds frames only' (-not $s.Noise)
  Check 'OOP hello kind paradox, bitness 32' (($hello.kind -eq 'paradox') -and ($hello.bitness -eq 32)) ($hello | ConvertTo-Json -Compress)
  Check 'OOP hello caps = read order-by count-exact blob-stream field-meta (no write-new)' ((($hello.caps | Sort-Object) -join ',') -eq 'blob-stream,count-exact,field-meta,order-by,read') ($hello.caps -join ',')
  $errs = @($msgs | Where-Object { $_.t -eq 'error' })
  Check 'OOP open write-new = E_READ_ONLY' (($errs | Where-Object { $_.id -eq 2 }).code -eq 'E_READ_ONLY') ($errs | ConvertTo-Json -Compress)
  Check 'OOP opened read-only' ((($msgs | Where-Object { $_.t -eq 'opened' }).read_only) -eq $true)
  $tablesMsg = $msgs | Where-Object { $_.t -eq 'tables' }
  Check 'OOP list-tables = 6 tables' (@($tablesMsg.tables).Count -eq 6) ($tablesMsg | ConvertTo-Json -Compress)
  $described = $msgs | Where-Object { $_.t -eq 'described' } | Select-Object -First 1
  Check 'OOP describe ALLTYPES 17 columns, key ID' ((@($described.columns).Count -eq 17) -and (($described.key -join ',') -eq 'ID'))
  $ends = @($msgs | Where-Object { $_.t -eq 'read-end' })
  Check 'OOP read ALLTYPES (batch_rows 2) = 3 rows in 2 batches' (($ends.Count -ge 1) -and ($ends[0].rows -eq 3) -and ($ends[0].batches -eq 2)) ($ends | ConvertTo-Json -Compress)
  Check 'OOP read CP866 = 2 rows' (($ends.Count -ge 2) -and ($ends[1].rows -eq 2))
  $warn = @($msgs | Where-Object { $_.t -eq 'warning' -and $_.code -eq 'W_FMTMEMO_RAW' })
  Check 'OOP W_FMTMEMO_RAW warning sent' ($warn.Count -eq 1)
  Check 'OOP count KEYLESS = 3' ((($msgs | Where-Object { $_.t -eq 'counted' }).rows) -eq 3)
  Check 'OOP write-begin on read = E_READ_ONLY' (($errs | Where-Object { $_.id -eq 9 }).code -eq 'E_READ_ONLY') ($errs | ConvertTo-Json -Compress)
  Check 'OOP PASSWD with a wrong password = E_OPEN (no prompt, module alive)' (($errs | Where-Object { $_.id -eq 10 }).code -eq 'E_OPEN')
  Check 'OOP closed' (@($msgs | Where-Object { $_.t -eq 'closed' }).Count -eq 1)
  $outText = [Text.Encoding]::GetEncoding(28591).GetString($r.Out)
  Check 'C-CRED canary password in no byte of stdout' (-not $outText.Contains($canary))
  Check 'C-CRED canary password not on stderr' (-not $r.Err.Contains($canary))
  Check 'C-TMP BDE net file inside job.tmp_dir' (Test-Path (Join-Path $jobTmp 'bde-net\PDOXUSRS.NET'))

  # ---- 4b. referenced blobs (B frames): two of them in ONE row, so the driver reopens BDE blobs one at a time ----
  $blobDir = Join-Path $Work 'blob'
  $x = Invoke-Exe $testsExe @('--make-blob', $blobDir, (Join-Path $Work 'blob-tmp'))
  Check 'BIGBLOB generated (5 MiB + 70,000 bytes in row 1)' ($x.Code -eq 0) ($x.Out -join ' ')
  $r = Invoke-Module $exe @(
    '{"t":"hello","protocol":1,"host_version":"1.67.0","max_frame":16777216}',
    ('{"t":"open","mode":"read","conn":{"directory":' + (Json-Str $blobDir) + '},"job":' + $job + '}'),
    '{"t":"read","table":"BIGBLOB","order_by":["ID"]}',
    '{"t":"close"}')
  $s = Split-Frames $r.Out
  $bend = $s.Frames | Where-Object { $_.Type -eq 'J' -and $_.Msg.t -eq 'read-end' }
  Check 'BIGBLOB read: exit 0, frames only, read-end rows 3' (($r.Code -eq 0) -and (-not $s.Noise) -and ($bend.Msg.rows -eq 3)) "exit=$($r.Code) err=$($r.Err)"
  foreach ($want in @(@{ Id = 0; Size = 5MB }, @{ Id = 1; Size = 70000 })) {
    $parts = @($s.Frames | Where-Object { $_.Type -eq 'B' -and $_.Blob.Batch -eq 0 -and $_.Blob.Id -eq $want.Id })
    $ms = New-Object IO.MemoryStream
    foreach ($b in $parts) { $ms.Write($r.Out, $b.Blob.Start, $b.Blob.Count) }
    $got = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($ms.ToArray()))
    Check "BIGBLOB batch 0 blob $($want.Id): $($want.Size) bytes in $($parts.Count) B frame(s), bytes = the pattern" (($ms.Length -eq $want.Size) -and ($got -eq (Get-PatternHash $want.Size)) -and ($parts.Count -ge 1)) "len=$($ms.Length)"
  }

  # ---- 4c. a table another application holds EXCLUSIVELY: named E_OPEN with BDE's text, never a retry ----
  $holdDir = Join-Path $Work 'hold'
  [IO.Directory]::CreateDirectory($holdDir) | Out-Null
  Get-ChildItem $tables -File | Copy-Item -Destination $holdDir
  $netShared = Join-Path $Work 'hold-net'
  $ready = Join-Path $Work 'hold.ready'
  $holder = Start-Process -FilePath $testsExe -ArgumentList @('--hold', "`"$holdDir`"", "`"$netShared`"", 'ALLTYPES.DB', "`"$ready`"", '120000') -PassThru -WindowStyle Hidden
  $null = $holder.Handle
  $deadline = (Get-Date).AddSeconds(30)
  while (-not (Test-Path $ready) -and ((Get-Date) -lt $deadline) -and -not $holder.HasExited) { Start-Sleep -Milliseconds 250 }
  Check 'HOLD helper holds ALLTYPES exclusively' (Test-Path $ready)
  try {
    $r = Invoke-Module $exe @(
      '{"t":"hello","protocol":1,"host_version":"1.67.0","max_frame":16777216}',
      ('{"t":"open","mode":"read","conn":{"directory":' + (Json-Str $holdDir) + '},"job":{"id":"hold-a","tmp_dir":' + (Json-Str (Join-Path $Work 'hold-job-a')) + '}}'),
      '{"t":"describe","table":"ALLTYPES"}',
      '{"t":"close"}')
    $ma = @((Split-Frames $r.Out).Frames | Where-Object { $_.Type -eq 'J' } | ForEach-Object { $_.Msg })
    $ea = $ma | Where-Object { $_.t -eq 'error' -and $_.id -eq 3 }
    Check 'HOLD own net file: describe of the held directory = E_OPEN with BDE text, module alive (exit 0)' (($ea.code -eq 'E_OPEN') -and ($ea.native) -and ($r.Code -eq 0)) ("$($ea | ConvertTo-Json -Compress) exit=$($r.Code)")
    $r = Invoke-Module $exe @(
      '{"t":"hello","protocol":1,"host_version":"1.67.0","max_frame":16777216}',
      ('{"t":"open","mode":"read","conn":{"directory":' + (Json-Str $holdDir) + ',"netdir":' + (Json-Str $netShared) + '},"job":{"id":"hold-b","tmp_dir":' + (Json-Str (Join-Path $Work 'hold-job-b')) + '}}'),
      '{"t":"describe","table":"ALLTYPES"}',
      '{"t":"count","table":"KEYLESS"}',
      '{"t":"close"}')
    $mb = @((Split-Frames $r.Out).Frames | Where-Object { $_.Type -eq 'J' } | ForEach-Object { $_.Msg })
    $eb = $mb | Where-Object { $_.t -eq 'error' -and $_.id -eq 3 }
    Check 'HOLD shared netdir: the held table = E_OPEN with BDE text' (($eb.code -eq 'E_OPEN') -and ($eb.native)) ($eb | ConvertTo-Json -Compress)
    Check 'HOLD shared netdir: another table of the directory still counts (3)' ((($mb | Where-Object { $_.t -eq 'counted' }).rows) -eq 3) ($mb | ConvertTo-Json -Compress -Depth 2)
    Write-Host "  BDE text (own net file):   $($ea.native)"
    Write-Host "  BDE text (shared net file): $($eb.native)"
  } finally {
    if (-not $holder.HasExited) { Stop-Process -Id $holder.Id -Force }
  }

  # ---- 5. standalone CLI ----
  $capsJson = (Invoke-Exe $exe @('--caps', '--json')).Out -join ''
  $caps = $capsJson | ConvertFrom-Json | ForEach-Object { $_ }
  Check 'CLI --caps --json = hello caps' ((($caps.caps | Sort-Object) -join ',') -eq (($hello.caps | Sort-Object) -join ','))
  $connFile = Join-Path $Work 'conn.json'
  [IO.File]::WriteAllText($connFile, '{"directory":' + (Json-Str $copy) + '}', (New-Object Text.UTF8Encoding $false))
  $x = Invoke-Exe $exe @('list', '--conn-file', $connFile)
  $list = $x.Out -join "`n"
  Check 'CLI list names ALLTYPES and KEYLESS' (($x.Code -eq 0) -and ($list -match 'ALLTYPES') -and ($list -match 'KEYLESS')) $list
  $exp = Join-Path $Work 'export'
  $expCode = (Invoke-Exe $exe @('export', '--conn-file', $connFile, '--table', 'ALLTYPES', '--table', 'KEYLESS', '--table', 'CP866', '--out', $exp)).Code
  Check 'CLI export exit 1 (done with the W_FMTMEMO_RAW warning)' ($expCode -eq 1) "exit=$expCode"
  $ej = Get-Content (Join-Path $exp 'export.json') -Raw | ConvertFrom-Json | ForEach-Object { $_ }
  Check 'CLI export.json lists 3 tables, ALLTYPES 3 rows' ((@($ej.tables).Count -eq 3) -and (($ej.tables | Where-Object { $_.name -eq 'ALLTYPES' }).rows -eq 3))
  $k = [IO.File]::ReadAllText((Join-Path $exp 'KEYLESS.csv'))
  Check 'CLI KEYLESS.csv = header + c,a,b in physical order (CORE dialect: every field quoted)' (($k -replace "`r", '') -eq "`"NAME`",`"N`"`n`"c`",`"3`"`n`"a`",`"1`"`n`"b`",`"2`"`n") ($k | ConvertTo-Json)
  $c = [IO.File]::ReadAllText((Join-Path $exp 'CP866.csv'), [Text.Encoding]::UTF8)
  Check 'CLI CP866.csv holds the Cyrillic text as UTF-8' ($c.Contains([string]([char]0x041F) + [char]0x0440 + [char]0x0438 + [char]0x0432 + [char]0x0435 + [char]0x0442)) ($c | ConvertTo-Json)
  $a = [IO.File]::ReadAllText((Join-Path $exp 'ALLTYPES.csv'), [Text.Encoding]::UTF8)
  Check 'CLI ALLTYPES.csv row 1 money / bcd / date / time / ts' ($a.Contains(',"12.3400",') -and $a.Contains(',"1234.5678",') -and $a.Contains(',"2024-02-29",') -and $a.Contains(',"13:45:30.250",') -and $a.Contains(',"1999-12-31 23:59:59.500",')) ($a.Split("`n")[1])
  $x = Invoke-Exe $exe @('list', '--conn', ('{"directory":' + (Json-Str $copy) + ',"password":"' + $canary + '"}'))
  Check 'CLI a password inside --conn is refused (exit 2)' ($x.Code -eq 2) "exit=$($x.Code)"
  $x = Invoke-Exe $exe @('export', '--conn-file', $connFile, '--out', $exp)
  Check 'CLI export into a non-empty folder is refused (exit 2)' ($x.Code -eq 2) "exit=$($x.Code)"

  # ---- 6. C-RO ----
  $hashAfter = Get-TreeHash $copy
  Check 'C-RO fixture copy: same SHA-256 per file, no file came or went (after OOP + CLI)' ($hashAfter -eq $hashBefore) "`nbefore:`n$hashBefore`nafter:`n$hashAfter"
  $ctl = Join-Path $Work 'fixture-ctl'
  [IO.Directory]::CreateDirectory($ctl) | Out-Null
  Get-ChildItem $tables -File | Copy-Item -Destination $ctl
  $ctlFile = Join-Path $ctl 'KEYLESS.DB'
  $bytes = [IO.File]::ReadAllBytes($ctlFile); $bytes[$bytes.Length - 1] = $bytes[$bytes.Length - 1] -bxor 0xFF; [IO.File]::WriteAllBytes($ctlFile, $bytes)
  Check 'C-RO positive control: one flipped byte IS detected' ((Get-TreeHash $ctl) -ne $hashBefore)

  # ---- 7. C-MEM ----
  if (-not $SkipMem) {
    $big = Join-Path $Work 'big'
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $x = Invoke-Exe $testsExe @('--make-big', $big, (Join-Path $Work 'big-tmp'), "$BigRows")
    Check "C-MEM generated BIG ($BigRows rows) in $([int]$sw.Elapsed.TotalSeconds) s" ($x.Code -eq 0)
    $inFile = Join-Path $Work 'mem-in.bin'
    $outFile = Join-Path $Work 'mem-out.bin'
    $errFile = Join-Path $Work 'mem-err.txt'
    $bconn = '{"directory":' + (Json-Str $big) + '}'
    $bjob = '{"id":"pdx-mem","tmp_dir":' + (Json-Str (Join-Path $Work 'mem-job')) + '}'
    [IO.File]::WriteAllBytes($inFile, (Get-Messages @(
      '{"t":"hello","protocol":1,"host_version":"1.67.0","max_frame":16777216}',
      ('{"t":"open","mode":"read","conn":' + $bconn + ',"job":' + $bjob + '}'),
      '{"t":"read","table":"BIG","batch_rows":1000,"max_batch_bytes":1048576}',
      '{"t":"close"}')))
    $sw.Restart()
    $p = Start-Process -FilePath $exe -RedirectStandardInput $inFile -RedirectStandardOutput $outFile -RedirectStandardError $errFile -NoNewWindow -PassThru
    $null = $p.Handle   # cache the handle before the process can exit (PS5 ExitCode)
    $h = $p.Handle
    $p.WaitForExit()
    $peak = [PdxRun.Mem]::PeakWorkingSet($h)
    $secs = $sw.Elapsed.TotalSeconds
    # walk the frame headers of stdout (no payload decode except J frames)
    $fs = [IO.File]::OpenRead($outFile)
    $hdr = New-Object byte[] 8; $rowsSeen = 0L; $endRows = -1; $rBatches = 0
    try {
      while ($fs.Read($hdr, 0, 8) -eq 8) {
        $len = [BitConverter]::ToUInt32($hdr, 4)
        if ($hdr[2] -eq [byte][char]'J') {
          $pl = New-Object byte[] $len; [void]$fs.Read($pl, 0, $len)
          $m = [Text.Encoding]::UTF8.GetString($pl) | ConvertFrom-Json | ForEach-Object { $_ }
          if ($m.t -eq 'read-end') { $endRows = $m.rows }
        } else {
          if ($hdr[2] -eq [byte][char]'R') { $pl = New-Object byte[] 8; [void]$fs.Read($pl, 0, 8); $rowsSeen += [BitConverter]::ToUInt32($pl, 4); $rBatches++; [void]$fs.Seek($len - 8, 'Current') }
          else { [void]$fs.Seek($len, 'Current') }
        }
      }
    } finally { $fs.Dispose() }
    $bound = 64MB + 3 * 1MB
    Write-Host ("C-MEM: {0:N0} rows in {1:N0} R frames, {2:N1} s ({3:N0} rows/s), peak working set {4:N1} MiB (bound {5:N0} MiB)" -f $rowsSeen, $rBatches, $secs, ($rowsSeen / [Math]::Max($secs, 0.001)), ($peak / 1MB), ($bound / 1MB))
    Check 'C-MEM module exit 0' ($p.ExitCode -eq 0) "exit=$($p.ExitCode) err=$([IO.File]::ReadAllText($errFile))"
    Check "C-MEM read-end rows = R-frame rows = $BigRows" (($endRows -eq $BigRows) -and ($rowsSeen -eq $BigRows)) "end=$endRows seen=$rowsSeen"
    Check 'C-MEM peak working set measured (> 4 MiB: not a vacuous measurement)' ($peak -gt 4MB) "$peak"
    Check 'C-MEM peak working set < 64 MiB + 3 batches' ($peak -lt $bound) ("{0:N1} MiB" -f ($peak / 1MB))
  }
}
catch {
  $script:fail++
  Write-Host "FAIL runner: $($_.Exception.Message) at $($_.InvocationInfo.ScriptLineNumber)" -ForegroundColor Red
}
finally {
  try { [IO.Directory]::Delete($Work, $true) } catch { Write-Host "note: could not delete $Work : $($_.Exception.Message)" }
}
Write-Host "SUMMARY paradox pass=$($script:pass) fail=$($script:fail)"
if (($script:fail -eq 0) -and ($script:pass -gt 0)) { exit 0 } else { exit 1 }
