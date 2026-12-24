# drag-lint 1.67 lane PIPEMOD-CSV: out-of-process smoke of dl-data-csv.exe (SPEC-PIPEMOD 8.3, 10).
# The in-process half is tests\CsvDriverTests.dpr; the full suite is the DLTester twin DLT.Ps2509.PipemodConformance (check csv-exe; ex run_pipemod_conformance.ps1 -Kind csv).
# Checks: --version / --caps --json (kind, bitness 64, caps), PE32+ header, protocol dl-data 1 on stdio (hello, open,
# list-tables, describe, count, read with its R frame, close, exit 0, nothing but frames on stdout), the standalone CLI
# (list, export, import --new, re-export: rows and chains equal), a password on the command line refused (S6).
# Usage: run_csv_module_smoke.ps1 [-Exe <dl-data-csv.exe>] [-Scratch <new dir>]. Exit 0 = all PASS, 1 = a FAIL.
param(
    [string]$Exe = (Join-Path $PSScriptRoot 'Win64\Debug\dl-data-csv.exe'),
    [string]$Scratch = (Join-Path ([IO.Path]::GetTempPath()) ("dl-csv-smoke-" + $PID))
)
$ErrorActionPreference = 'Stop'
$script:Pass = 0
$script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { $script:Pass++; Write-Output "PASS $Name" }
    else { $script:Fail++; Write-Output "FAIL $Name $Detail" }
}
function Put([string]$Path, [string]$Text) {
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path)) | Out-Null
    [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding($false)))
}
function Run-Cli([string[]]$CliArgs) {
    $out = & $Exe @CliArgs 2>&1 | Out-String
    return @{ Code = $LASTEXITCODE; Text = $out }
}
function Frame([string]$Json) {
    $payload = [Text.Encoding]::UTF8.GetBytes($Json)
    $head = [byte[]](0x44, 0x4C, 0x4A, 0) + [BitConverter]::GetBytes([uint32]$payload.Length)
    return [byte[]]($head + $payload)
}
function Read-Exact([IO.Stream]$Stream, [int]$Count) {
    $buf = New-Object byte[] $Count
    $got = 0
    while ($got -lt $Count) {
        $task = $Stream.ReadAsync($buf, $got, $Count - $got)
        if (-not $task.Wait(30000)) { throw "no frame from the module within 30 s" }
        $n = $task.Result
        if ($n -le 0) { throw "stdout ended after $got of $Count byte(s)" }
        $got += $n
    }
    return $buf
}

if (-not (Test-Path $Exe)) { Check 'X0 module exe exists' $false $Exe; Write-Output "SUMMARY pass=$script:Pass fail=$script:Fail"; exit 1 }
$Scratch = [IO.Path]::GetFullPath($Scratch)
if (Test-Path $Scratch) { [IO.Directory]::Delete($Scratch, $true) }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
try {
    # ---- identity ----
    $r = Run-Cli @('--version')
    Check 'X1.1 --version names the kind' (($r.Code -eq 0) -and ($r.Text -match '^dl-data-csv ')) $r.Text
    $r = Run-Cli @('--caps', '--json')
    $hello = $r.Text | ConvertFrom-Json
    Check 'X1.2 --caps --json: kind csv, 64-bit' (($r.Code -eq 0) -and ($hello.kind -eq 'csv') -and ($hello.bitness -eq 64)) $r.Text
    Check 'X1.3 --caps --json: caps of 8.3' ((($hello.caps | Sort-Object) -join ' ') -eq 'blob-stream count-exact read truncate write-new') (($hello.caps) -join ' ')
    $bytes = [IO.File]::ReadAllBytes($Exe)
    $pe = [BitConverter]::ToInt32($bytes, 0x3C)
    Check 'X1.4 PE32+ (Win64) image' ([BitConverter]::ToUInt16($bytes, $pe + 24) -eq 0x20B)

    # ---- seed folder ----
    $seed = Join-Path $Scratch 'seed'
    Put (Join-Path $seed 'A.csv') ("ID,NAME`r`n1,`"Ann`"`r`n2,`r`n3,`"x, `"`"y`"`"`"`r`n")
    Put (Join-Path $seed 'B.csv') ("K`r`n`"v`"`r`n")
    $connSeed = Join-Path $Scratch 'seed.conn.json'
    Put $connSeed (@{ directory = $seed } | ConvertTo-Json -Compress)
    $seedHash = (Get-ChildItem $seed -File | ForEach-Object { (Get-FileHash $_.FullName).Hash }) -join ','

    # ---- protocol on stdio ----
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $proc = [Diagnostics.Process]::Start($psi)
    $errTask = $proc.StandardError.ReadToEndAsync()
    $in = $proc.StandardInput.BaseStream
    $outS = $proc.StandardOutput.BaseStream
    $openMsg = @{ t = 'open'; id = 2; mode = 'read'; conn = @{ directory = $seed }; job = @{ id = 'smoke' } } | ConvertTo-Json -Compress -Depth 5
    $msgs = @(
        '{"t":"hello","id":1,"protocol":1,"host_version":"smoke","max_frame":16777216}',
        $openMsg,
        '{"t":"list-tables","id":3}',
        '{"t":"describe","id":4,"table":"A"}',
        '{"t":"count","id":5,"table":"A"}',
        '{"t":"read","id":6,"table":"A","batch_rows":1000}',
        '{"t":"close","id":7}')
    foreach ($m in $msgs) { $f = Frame $m; $in.Write($f, 0, $f.Length) }
    $in.Flush()
    $names = @()
    $rFrames = 0
    $tables = ''
    $counted = -1
    $readEnd = -1
    $badMagic = $false
    while ($true) {
        $head = Read-Exact $outS 8
        if (($head[0] -ne 0x44) -or ($head[1] -ne 0x4C)) { $badMagic = $true; break }
        $len = [BitConverter]::ToUInt32($head, 4)
        $payload = Read-Exact $outS ([int]$len)
        if ($head[2] -eq 0x52) { $rFrames++; $names += 'R'; continue }
        $msg = [Text.Encoding]::UTF8.GetString($payload) | ConvertFrom-Json
        $names += $msg.t
        if ($msg.t -eq 'tables') { $tables = (($msg.tables | ForEach-Object { $_.name }) -join ',') }
        if ($msg.t -eq 'counted') { $counted = $msg.rows }
        if ($msg.t -eq 'read-end') { $readEnd = $msg.rows }
        if ($msg.t -eq 'error') { $names += ('(' + $msg.code + ')') }
        if ($msg.t -eq 'closed') { break }
    }
    $in.Close()
    if (-not $proc.WaitForExit(10000)) { $proc.Kill(); Check 'X2.0 module exits after close' $false }
    $stderr = $errTask.Result
    Check 'X2.1 only frames on stdout (magic DL)' (-not $badMagic)
    Check 'X2.2 replies in protocol order' (($names -join ' ') -eq 'hello opened tables described counted read-begin R read-end closed') ($names -join ' ')
    Check 'X2.3 list-tables = the *.csv files' ($tables -eq 'A,B') $tables
    Check 'X2.4 count and read-end rows' (($counted -eq 3) -and ($readEnd -eq 3)) "$counted / $readEnd"
    Check 'X2.5 exit code 0 after close' ($proc.ExitCode -eq 0) "$($proc.ExitCode) $stderr"

    # ---- standalone CLI ----
    $r = Run-Cli @('list', '--conn-file', $connSeed, '--json')
    Check 'X3.1 list --json' (($r.Code -eq 0) -and ((($r.Text | ConvertFrom-Json).tables | ForEach-Object { $_.name }) -join ',') -eq 'A,B') $r.Text
    $out1 = Join-Path $Scratch 'out1'
    $r = Run-Cli @('export', '--conn-file', $connSeed, '--out', $out1)
    Check 'X3.2 export' (($r.Code -eq 0) -and (Test-Path (Join-Path $out1 'export.json'))) $r.Text
    $imp = Join-Path $Scratch 'imp'
    $connImp = Join-Path $Scratch 'imp.conn.json'
    Put $connImp (@{ directory = $imp } | ConvertTo-Json -Compress)
    $r = Run-Cli @('import', '--conn-file', $connImp, '--from', $out1, '--new')
    Check 'X3.3 import --new' ($r.Code -eq 0) $r.Text
    $out2 = Join-Path $Scratch 'out2'
    $r = Run-Cli @('export', '--conn-file', $connImp, '--out', $out2)
    $e1 = Get-Content (Join-Path $out1 'export.json') -Raw | ConvertFrom-Json
    $e2 = Get-Content (Join-Path $out2 'export.json') -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json
    $same = ($r.Code -eq 0) -and ($e1.tables.Count -eq $e2.tables.Count)
    foreach ($t in $e1.tables) {
        $o = $e2.tables | Where-Object { $_.name -eq $t.name }
        $same = $same -and ($null -ne $o) -and ($o.rows -eq $t.rows) -and ($o.chain -eq $t.chain)
    }
    Check 'X3.4 export -> import --new -> export: rows and chains equal' $same
    $r = Run-Cli @('import', '--conn-file', $connImp, '--from', $out1, '--new')
    Check 'X3.5 import --new into an existing target refused, exit 2' ($r.Code -eq 2) $r.Text
    $r = Run-Cli @('list', '--conn', ('{"directory":"' + ($seed -replace '\\', '\\') + '","password":"canary-pw-77"}'))
    Check 'X3.6 S6: a password inside --conn is refused, exit 2' ($r.Code -eq 2) $r.Text
    Check 'X3.7 S6: the refusal does not echo the password' (-not ($r.Text -match 'canary-pw-77')) $r.Text
    $after = (Get-ChildItem $seed -File | ForEach-Object { (Get-FileHash $_.FullName).Hash }) -join ','
    Check 'X3.8 S1: the source folder is unchanged' ($after -eq $seedHash)
}
catch {
    Check ('X9 UNCAUGHT ' + $_.Exception.GetType().Name) $false $_.Exception.Message
}
finally {
    if (Test-Path $Scratch) { [IO.Directory]::Delete($Scratch, $true) }
}
Write-Output "SUMMARY pass=$script:Pass fail=$script:Fail"
if (($script:Fail -eq 0) -and ($script:Pass -gt 0)) { exit 0 } else { exit 1 }
