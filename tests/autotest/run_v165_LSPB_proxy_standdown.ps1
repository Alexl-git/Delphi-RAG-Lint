#Requires -Version 7
# dl:serial: LSP proxy family. Spawns and reaps LspStub children.
<#
  run_v165_LSPB_proxy_standdown.ps1 -- LSP-B (1.65): `lsp --proxy` listens on the
  maintenance control channel, so `stop-now` stands it down (INBOX
  vscode-proxy-ignores-ide-release: up to 1.64 only plain `lsp` listened, and a VS Code
  proxy held 25 project DBs through a re-parse with no way to reach it).

  The proxy runs in front of the echo stub (tests\autotest\fixtures\lspproxy) with
  stdin held open, so it would live forever. Only engines holding THIS run's private
  --db path are asked (`stop-now --db <private>`), never `--all`: live engines on the
  box are never signalled.
    (a) stderr: "control channel listening";
    (b) positive control: alive 2 s after start, and a second proxy WITHOUT that --db
        survives the stop-now (the request is scoped, not a machine-wide kill);
    (c) `stop-now --db <private> --wait 30` exits 0 and its reply says exiting;
    (d) the proxy exits within 30 s with code 0;
    (e) the client received the init frame (relay intact) and then exactly one
        `draglint/standDown` notification;
    (f) the stub child is gone (the job reaped it).
  -Exe = the engine under test (a lane passes its own build). Run from a NEUTRAL CWD.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v165_proxy_standdown_$PID"
)
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
foreach ($v in @('DRAGLINT_STUB_PUBLISH_FILE', 'DRAGLINT_STUB_SCRIPT', 'DRAGLINT_STUB_LOG', 'DRAGLINT_STUB_LINGER')) {
  [Environment]::SetEnvironmentVariable($v, $null, 'Process')
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null

function Frame([string]$body) {
  $bb = [System.Text.Encoding]::UTF8.GetBytes($body)
  return [byte[]]([System.Text.Encoding]::ASCII.GetBytes("Content-Length: $($bb.Length)`r`n`r`n") + $bb)
}
function Start-Proxy([string[]]$argv) {
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $Exe
  foreach ($a in $argv) { [void]$psi.ArgumentList.Add($a) }
  $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $psi.WorkingDirectory = $WorkDir
  $p = [System.Diagnostics.Process]::Start($psi)
  $o = New-Object System.IO.MemoryStream
  $e = New-Object System.IO.MemoryStream
  return [pscustomobject]@{ P = $p; Out = $o; Err = $e
    OutT = $p.StandardOutput.BaseStream.CopyToAsync($o); ErrT = $p.StandardError.BaseStream.CopyToAsync($e) }
}
function Text($ms) { [System.Text.Encoding]::ASCII.GetString($ms.ToArray()) }
function WaitFor([scriptblock]$Pred, [int]$Ms) {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.ElapsedMilliseconds -lt $Ms) { if (& $Pred) { return $true }; Start-Sleep -Milliseconds 100 }
  return (& $Pred)
}

Write-Host ''
Write-Host 'run_v165_LSPB_proxy_standdown -- stop-now reaches lsp --proxy' -ForegroundColor Cyan

$fixtureDir = "$PSScriptRoot\fixtures\lspproxy"
$outDir     = Join-Path $WorkDir 'stub'
New-Item -ItemType Directory $outDir | Out-Null
$rs = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$null = & { $ErrorActionPreference = 'Continue'; cmd /c "call `"$rs`" && cd /d `"$fixtureDir`" && dcc64 -CC -E`"$outDir`" -N0`"$outDir`" LspStubServer.dpr" 2>&1 | ForEach-Object { "$_" } }
$stub = "$outDir\LspStubServer.exe"
Check 'LspStubServer.exe built' (Test-Path $stub) $stub
if (-not (Test-Path $stub)) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }

# A private, never-opened --db path: the proxy only names it (the merge engine is off).
$db = Join-Path $WorkDir 'private-standdown.sqlite'
[IO.File]::WriteAllBytes($db, [byte[]]@())
$init = Frame '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}'

$a = $null; $b = $null
try {
  $a = Start-Proxy @('lsp', '--proxy', '--delphi-lsp', $stub, '--db', $db)
  $b = Start-Proxy @('lsp', '--proxy', '--delphi-lsp', $stub)
  foreach ($x in @($a, $b)) { $s = $x.P.StandardInput.BaseStream; $s.Write($init, 0, $init.Length); $s.Flush() }

  $listening = WaitFor { (Text $a.Err) -match 'control channel listening' } 10000
  Check '(a) proxy announces its control channel' $listening ((Text $a.Err).Trim())
  Start-Sleep -Milliseconds 2000
  Check '(b) positive control: the proxy is alive before the request' (-not $a.P.HasExited) ''
  $stubPids = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($a.P.Id)" | ForEach-Object { [int]$_.ProcessId })
  Check '(b) the proxy has its stub child' ($stubPids.Count -ge 1) "children=$($stubPids -join ',')"

  $sd = & { $ErrorActionPreference = 'Continue'; & $Exe stop-now --db $db --wait 30 2>&1 | ForEach-Object { "$_" } }
  $sdCode = $LASTEXITCODE
  $sdText = ($sd -join "`n")
  Check '(c) stop-now --db <private> exits 0' ($sdCode -eq 0) "code=$sdCode"
  Check '(c) stop-now reply says exiting' ($sdText -match 'exiting') $sdText

  $gone = WaitFor { $a.P.HasExited } 30000
  Check '(d) the proxy exits within 30 s' $gone ''
  if ($gone) { Check '(d) exit code 0' ($a.P.ExitCode -eq 0) "code=$($a.P.ExitCode)" }
  [void]$a.OutT.Wait(5000)
  $out = Text $a.Out
  $initText = [System.Text.Encoding]::ASCII.GetString($init)
  Check '(e) relay intact: the echo of initialize reached the client' ($out.Contains($initText)) ''
  $n = ([regex]::Matches($out, '"method":"draglint/standDown"')).Count
  Check '(e) exactly one draglint/standDown notification' ($n -eq 1) "count=$n"
  Check '(e) the notification comes after the echo' ($out.IndexOf('draglint/standDown') -gt $out.IndexOf($initText)) ''
  $left = @($stubPids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue })
  Check '(f) the stub child is gone' ($left.Count -eq 0) "left=$($left -join ',')"
  Check '(b) scoped: the proxy without that --db is still running' (-not $b.P.HasExited) ''
} catch {
  Check 'no exception' $false $_.Exception.Message
} finally {
  foreach ($x in @($a, $b)) { if ($x -and -not $x.P.HasExited) { try { $x.P.Kill($true) } catch { } } }
}
if ($script:Failed) {
  if ($a) { Write-Host '--- proxy stderr:'; Write-Host (Text $a.Err) }
  Write-Host 'FAIL' -ForegroundColor Red; exit 1
}
try { [IO.Directory]::Delete($WorkDir, $true) } catch { }
Write-Host 'PASS' -ForegroundColor Green; exit 0
