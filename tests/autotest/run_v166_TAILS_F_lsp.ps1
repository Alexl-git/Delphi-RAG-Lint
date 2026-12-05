#Requires -Version 7
# dl:serial: LSP proxy family. Spawns and reaps LspStub children (see run_lsp_proxy_merge_diagnostics_guard.ps1).
<#
  run_v166_TAILS_F_lsp.ps1 -- lane TAILS166-F, N14: with --merge-diagnostics, didOpen / didSave only lint a real
  Pascal file. An untitled: buffer, a non-Pascal file and a Pascal URI whose file does not exist must not reach the
  linter (no `skipped a lint` stderr line); a real .pas file still does (positive control: it is linted, merged).
  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7:  pwsh -File run_v166_TAILS_F_lsp.ps1 -Exe <drag-lint.exe>
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$WorkDir = "$env:TEMP\draglint_tails_f_lsp_$PID")
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n, $d) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' })
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
New-Item -ItemType Directory $WorkDir -Force | Out-Null
function Invoke-Raw([string]$exe, [string[]]$argv, [byte[]]$c1, [byte[]]$c2, [int]$delayMs) {
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $exe
  foreach ($a in $argv) { [void]$psi.ArgumentList.Add($a) }
  $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $p = [System.Diagnostics.Process]::Start($psi)
  $outMs = New-Object System.IO.MemoryStream; $errMs = New-Object System.IO.MemoryStream
  $outT = $p.StandardOutput.BaseStream.CopyToAsync($outMs); $errT = $p.StandardError.BaseStream.CopyToAsync($errMs)
  try {
    $sin = $p.StandardInput.BaseStream
    $sin.Write($c1, 0, $c1.Length); $sin.Flush()
    Start-Sleep -Milliseconds $delayMs
    $sin.Write($c2, 0, $c2.Length); $sin.Flush()
    Start-Sleep -Milliseconds 1500
    $sin.Close()
  } catch { }
  if (-not $p.WaitForExit(60000)) { try { $p.Kill($true) } catch { } }
  [void]$outT.Wait(5000); [void]$errT.Wait(5000)
  return [pscustomobject]@{ Out = [Text.Encoding]::UTF8.GetString($outMs.ToArray()); Err = [Text.Encoding]::UTF8.GetString($errMs.ToArray()) }
}
function Frame([string]$body) {
  $bb = [Text.Encoding]::UTF8.GetBytes($body)
  return [byte[]]([Text.Encoding]::ASCII.GetBytes("Content-Length: $($bb.Length)`r`n`r`n") + $bb)
}
function DocNote([string]$method, [string]$uri) {
  return Frame ('{"jsonrpc":"2.0","method":"' + $method + '","params":{"textDocument":{"uri":"' + $uri + '","version":2},"contentChanges":[]}}')
}
function Uri([string]$path) { return 'file:///' + ($path -replace '\\', '/') }

$fixtureDir = "$PSScriptRoot\fixtures\lspproxy"
$outDir = Join-Path $WorkDir 'stub'; New-Item -ItemType Directory $outDir -Force | Out-Null
$rs = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$null = & { $ErrorActionPreference = 'Continue'; cmd /c "call `"$rs`" && cd /d `"$fixtureDir`" && dcc64 -CC -E`"$outDir`" -N0`"$outDir`" LspStubServer.dpr" 2>&1 | ForEach-Object { "$_" } }
$stub = "$outDir\LspStubServer.exe"
if (-not (Test-Path $stub)) { Check 'LspStubServer.exe built' $false; exit 1 }

$dirty = Join-Path $WorkDir 'Dirty.pas'
[IO.File]::WriteAllText($dirty, "unit Dirty;`r`n`r`ninterface`r`n`r`nprocedure Foo;`r`n`r`nimplementation`r`n`r`nprocedure Foo;`r`nbegin`r`n  try`r`n    Foo;`r`n  except`r`n  end;`r`nend;`r`n`r`nend.`r`n", [Text.Encoding]::ASCII)
$txt = Join-Path $WorkDir 'notes.txt'
[IO.File]::WriteAllText($txt, "hello`r`n", [Text.Encoding]::ASCII)
$gone = Join-Path $WorkDir 'Gone.pas'   # never created
$onArgs = @('lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '20000', '--delphi-lsp', $stub)
$idle = [byte[]](Frame '{"jsonrpc":"2.0","method":"initialized","params":{}}')

function Run-Open([string]$uri) {
  return Invoke-Raw $Exe $onArgs ([byte[]](DocNote 'textDocument/didOpen' $uri)) $idle 8000
}
$skip = 'skipped a lint'
# a lint that ran for a URI shows as a publishDiagnostics frame for it on the client side (stdout)
function Published([string]$out, [string]$uri) { return ($out -match 'publishDiagnostics') -and $out.Contains('"uri":"' + $uri + '"') }
$r = Run-Open (Uri $dirty)
Check 'control: a real .pas file IS linted (a publishDiagnostics for it, with a drag-lint finding)' ((Published $r.Out (Uri $dirty)) -and ($r.Out -match 'drag-lint')) ("out=$($r.Out.Length) bytes")
foreach ($case in @(@('untitled: buffer', 'untitled:Untitled-1'), @('non-Pascal file', (Uri $txt)), @('missing .pas file', (Uri $gone)))) {
  $r = Run-Open $case[1]
  Check "N14 $($case[0]): no lint run (nothing published for it, no 'skipped a lint')" ((-not (Published $r.Out $case[1])) -and ($r.Err -notmatch $skip)) ("out=$($r.Out.Length) bytes err=" + ($r.Err -replace "`r?`n", ' | ').Substring(0, [Math]::Min(120, $r.Err.Length)))
}try { [IO.Directory]::Delete($WorkDir, $true) } catch { }
if ($script:Failed) { exit 1 } else { exit 0 }
