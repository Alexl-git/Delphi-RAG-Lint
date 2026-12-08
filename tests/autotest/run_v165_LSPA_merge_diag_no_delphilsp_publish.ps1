#Requires -Version 7
# dl:serial: LSP proxy family (spawns and reaps LspStubServer children).
<#
  run_v165_LSPA_merge_diag_no_delphilsp_publish.ps1 -- v165 LSP-A: `lsp --proxy --merge-diagnostics`
  shows drag-lint's findings for an opened / saved file even when DelphiLSP publishes NOTHING for it.

  ROOT CAUSE (1.52.2 .. 1.64): the merge only rode on DelphiLSP's own publishDiagnostics frames
  (TProxyMergeEngine.MergeDiagnostics). didOpen / didSave started no lint, so a file DelphiLSP never
  published for (no project context, or no compiler message) showed ZERO drag-lint findings in VS Code
  -- the owner's 2026-11-21 report: Export.pas, CLI lint = 12 findings, Problems tab = 0.

  The stub runs in ECHO mode: it echoes client frames back and publishes nothing on its own.
    A  didOpen(dirty), later didSave(dirty): a publishDiagnostics for the URI carries drag-lint findings (RED before)
    B  didOpen(dirty) alone: the same, without waiting for a save                                       (RED before)
    C  control: didOpen(clean): no publishDiagnostics for the clean URI at all (nothing to show)
    D  didOpen(dirty), then DelphiLSP publishes for it: the LAST publish carrying the stub's marker has BOTH sources
    E  didOpen(dirty), didSave + an immediate DelphiLSP publish (generous budget): that publish is merged inline,
       exactly once (the save's lint is joined, not raced)
  Usage: run_v165_LSPA_merge_diag_no_delphilsp_publish.ps1 [-Exe <drag-lint.exe>]   (pwsh 7, neutral cwd)
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "SKIP: exe not found: $Exe"; exit 77 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$WorkDir = Join-Path $env:TEMP ('v165lspa-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($WorkDir)
$script:fail = 0
function Check([bool]$Ok, [string]$What, [string]$Detail = '') {
  if ($Ok) { Write-Host "PASS $What" } else { $script:fail++; Write-Host "FAIL $What $Detail" }
}
foreach ($v in 'DRAGLINT_STUB_PUBLISH_FILE', 'DRAGLINT_STUB_SCRIPT', 'DRAGLINT_STUB_LOG', 'DRAGLINT_STUB_LINGER') {
  [Environment]::SetEnvironmentVariable($v, $null, 'Process')
}
function Frame([string]$body) {
  $bb = [Text.Encoding]::UTF8.GetBytes($body)
  return [byte[]]([Text.Encoding]::ASCII.GetBytes("Content-Length: $($bb.Length)`r`n`r`n") + $bb)
}
# Writes $c1, waits $delayMs, writes $c2, waits $tailMs, closes stdin; returns stdout / stderr bytes.
function Invoke-Proxy([string[]]$argv, [byte[]]$c1, [byte[]]$c2, [int]$delayMs, [int]$tailMs) {
  $psi = [Diagnostics.ProcessStartInfo]::new($Exe)
  foreach ($a in $argv) { [void]$psi.ArgumentList.Add($a) }
  $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $p = [Diagnostics.Process]::Start($psi)
  $outMs = [IO.MemoryStream]::new(); $errMs = [IO.MemoryStream]::new()
  $outT = $p.StandardOutput.BaseStream.CopyToAsync($outMs)
  $errT = $p.StandardError.BaseStream.CopyToAsync($errMs)
  try {
    $sin = $p.StandardInput.BaseStream
    $sin.Write($c1, 0, $c1.Length); $sin.Flush()
    if ($delayMs -gt 0) { Start-Sleep -Milliseconds $delayMs }
    if ($c2 -and $c2.Length) { $sin.Write($c2, 0, $c2.Length); $sin.Flush() }
    if ($tailMs -gt 0) { Start-Sleep -Milliseconds $tailMs }
    $sin.Close()
  } catch { }
  if (-not $p.WaitForExit(60000)) { try { $p.Kill($true) } catch { } }
  [void]$outT.Wait(5000); [void]$errT.Wait(5000)
  return [pscustomobject]@{ Out = $outMs.ToArray(); Err = [Text.Encoding]::UTF8.GetString($errMs.ToArray()) }
}
# The publishDiagnostics notifications of a stdout stream: Uri, Sources, Body.
function Publishes([byte[]]$b) {
  $res = @()
  $s = [Text.Encoding]::ASCII.GetString($b)
  $pos = 0
  while ($true) {
    $m = [regex]::Match($s.Substring($pos), '(?is)Content-Length:\s*(\d+)\r\n(?:[^\r]*\r\n)*?\r\n')
    if (-not $m.Success) { break }
    $start = $pos + $m.Index + $m.Length
    $len = [Math]::Min([int]$m.Groups[1].Value, $b.Length - $start)
    $body = [Text.Encoding]::UTF8.GetString($b, $start, $len)
    $pos = $start + $len
    try { $j = $body | ConvertFrom-Json -AsHashtable | ForEach-Object { $_ } } catch { continue }
    if ($j -and $j['method'] -eq 'textDocument/publishDiagnostics') {
      $res += [pscustomobject]@{ Uri = $j['params']['uri']; Sources = @($j['params']['diagnostics'] | ForEach-Object { $_['source'] }); Body = $body }
    }
  }
  return ,$res
}
function Uri([string]$path) { return 'file:///' + ($path -replace '\\', '/') }
function DocNote([string]$method, [string]$uri) {
  return Frame ('{"jsonrpc":"2.0","method":"' + $method + '","params":{"textDocument":{"uri":"' + $uri + '","version":1}}}')
}
function PublishBody([string]$uri, [string]$message) {
  return '{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"' + $uri +
         '","diagnostics":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":4}},"severity":1,"source":"delphilsp-stub","message":"' + $message + '"}]}}'
}
function Join-Sources($pubs) { return (($pubs | ForEach-Object { $_.Sources -join '+' }) -join ' | ') }

try {
  # --- the stub, built the way the proxy guards build it ---
  $fixtureDir = Join-Path $PSScriptRoot 'fixtures\lspproxy'
  $stubDir = Join-Path $WorkDir 'stub'
  [void][IO.Directory]::CreateDirectory($stubDir)
  $rs = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
  $null = & { $ErrorActionPreference = 'Continue'; cmd /c "call `"$rs`" && cd /d `"$fixtureDir`" && dcc64 -CC -E`"$stubDir`" -N0`"$stubDir`" LspStubServer.dpr" 2>&1 | ForEach-Object { "$_" } }
  $stub = Join-Path $stubDir 'LspStubServer.exe'
  if (-not (Test-Path -LiteralPath $stub)) { Write-Host "FAIL LspStubServer.exe not built"; exit 1 }

  # --- fixtures + positive controls ---
  $dirty = Join-Path $WorkDir 'Dirty.pas'
  $clean = Join-Path $WorkDir 'Clean.pas'
  [IO.File]::WriteAllText($dirty, "unit Dirty;`r`n`r`ninterface`r`n`r`nprocedure Foo;`r`n`r`nimplementation`r`n`r`nprocedure Foo;`r`nbegin`r`n  try`r`n    Foo;`r`n  except`r`n  end;`r`nend;`r`n`r`nend.`r`n", [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText($clean, "unit Clean;`r`n`r`ninterface`r`n`r`n/// <summary>Answer.</summary>`r`nfunction Answer: Integer;`r`n`r`nimplementation`r`n`r`nfunction Answer: Integer;`r`nbegin`r`n  Result := 0;`r`nend;`r`n`r`nend.`r`n", [Text.Encoding]::ASCII)
  $dl = @((& { $ErrorActionPreference = 'Continue'; & $Exe lint $dirty --json 2>$null } | Out-String | ConvertFrom-Json | ForEach-Object { $_ }) | Where-Object { $_.start_line -gt 0 })
  $cl = @((& { $ErrorActionPreference = 'Continue'; & $Exe lint $clean --json 2>$null } | Out-String | ConvertFrom-Json | ForEach-Object { $_ }) | Where-Object { $_.start_line -gt 0 })
  Check ($dl.Count -ge 1) 'positive control: the dirty fixture trips >= 1 lint finding' "findings=$($dl.Count)"
  Check ($cl.Count -eq 0) 'control: the clean fixture trips none' "findings=$($cl.Count)"
  $dirtyUri = Uri $dirty
  $cleanUri = Uri $clean
  $defArgs = @('lsp', '--proxy', '--merge-diagnostics', '--delphi-lsp', $stub)   # the shipping default budget
  $bigArgs = @('lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '20000', '--delphi-lsp', $stub)

  # A: didOpen, later didSave; the stub never publishes
  $a = Invoke-Proxy $defArgs (DocNote 'textDocument/didOpen' $dirtyUri) (DocNote 'textDocument/didSave' $dirtyUri) 3000 8000
  $ap = @((Publishes $a.Out) | Where-Object { $_.Uri -eq $dirtyUri })
  Check (@($ap | Where-Object { $_.Sources -contains 'drag-lint' }).Count -ge 1) 'A: didOpen + didSave, no DelphiLSP publish -> drag-lint findings published for the URI' "all=$(Join-Sources $ap) err=$($a.Err)"
  Check (@($ap | Where-Object { $_.Sources -contains 'delphilsp-stub' }).Count -eq 0) 'A: control: the stub published nothing of its own' "all=$(Join-Sources $ap)"

  # B: didOpen alone
  $b = Invoke-Proxy $defArgs (DocNote 'textDocument/didOpen' $dirtyUri) $null 0 8000
  $bp = @((Publishes $b.Out) | Where-Object { $_.Uri -eq $dirtyUri })
  Check (@($bp | Where-Object { $_.Sources -contains 'drag-lint' }).Count -ge 1) 'B: didOpen alone -> drag-lint findings published for the URI' "all=$(Join-Sources $bp)"

  # C: clean file -> nothing to publish
  $c = Invoke-Proxy $defArgs (DocNote 'textDocument/didOpen' $cleanUri) $null 0 6000
  $cp = @((Publishes $c.Out) | Where-Object { $_.Uri -eq $cleanUri })
  Check ($cp.Count -eq 0) 'C: control: didOpen of a clean file publishes nothing' "all=$(Join-Sources $cp)"

  # D: a DelphiLSP publish after drag-lint's own one still carries both sources
  $pubD = PublishBody $dirtyUri 'stub-after-open-d1d1'
  $d = Invoke-Proxy $defArgs (DocNote 'textDocument/didOpen' $dirtyUri) (Frame $pubD) 6000 6000
  $dp = @((Publishes $d.Out) | Where-Object { $_.Body.Contains('stub-after-open-d1d1') })
  Check ($dp.Count -ge 1 -and ($dp[-1].Sources -contains 'delphilsp-stub') -and ($dp[-1].Sources -contains 'drag-lint')) 'D: DelphiLSP publishes later -> its last frame carries both sources' "all=$(Join-Sources $dp)"

  # E: didSave + an immediate DelphiLSP publish: joined inline, one merged frame
  $pubE = PublishBody $dirtyUri 'stub-after-save-e2e2'
  $e = Invoke-Proxy $bigArgs (DocNote 'textDocument/didOpen' $dirtyUri) ([byte[]]((DocNote 'textDocument/didSave' $dirtyUri) + (Frame $pubE))) 6000 6000
  $ep = @((Publishes $e.Out) | Where-Object { $_.Body.Contains('stub-after-save-e2e2') })
  Check ($ep.Count -eq 1 -and ($ep[0].Sources -contains 'delphilsp-stub') -and ($ep[0].Sources -contains 'drag-lint')) 'E: didSave + immediate publish -> exactly one frame, merged inline' "count=$($ep.Count) all=$(Join-Sources $ep)"
} finally {
  try { [IO.Directory]::Delete($WorkDir, $true) } catch { }
}
if ($script:fail -gt 0) { Write-Host "RESULT: FAIL ($($script:fail))"; exit 1 }
Write-Host 'RESULT: PASS'
exit 0
