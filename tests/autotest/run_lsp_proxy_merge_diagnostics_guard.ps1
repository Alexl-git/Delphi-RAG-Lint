#Requires -Version 7
# dl:serial: LSP proxy family. Spawns and reaps LspStub children; the sibling
#   proxy guards were observed interfering with each other even when strictly
#   serialised (root cause fixed in 41b0004), so this one joins the quarantine.
<#
  run_lsp_proxy_merge_diagnostics_guard.ps1 -- `lsp --proxy --merge-diagnostics`
  appends drag-lint's findings to DelphiLSP's OWN publishDiagnostics frame
  (merge plan A1; spec criteria 17, 18, 4, 19).

  WHY ONE FRAME. publishDiagnostics REPLACES the client's diagnostic set for the
  URI, and the IDE sees the proxy as one server: a separate drag-lint frame
  would erase DelphiLSP's compiler errors and be erased by the next one. So the
  only stable merge is to rewrite the child's frame in flight.

  Positive controls. The dirty fixture provably trips a rule (`lint --json`
  returns >= 1 finding) and the clean one provably does not; every byte-
  identity case is paired with a case where the SAME engine does rewrite (a),
  so a proxy that never merges fails the guard instead of passing it.

  Checks:
    (a) ON, dirty fixture: ONE publishDiagnostics frame carrying BOTH the stub's
        diagnostic (source delphilsp-stub) and a source drag-lint diagnostic;
    (b) ON, clean fixture: the child's frame is forwarded byte-identical;
    (c) FAIL OPEN: a body that contains the method name but is not JSON is
        forwarded byte-identical, and exactly one stderr line names the merge;
    (d) --merge-budget-ms 0: byte-identical (the budget leg of fail-open);
    (e) OFF (budget flag only) is byte-identical to the plain relay and to the
        pushed bytes; ON differs -- the divergence IS the positive control;
    (f) a scripted completion reply relays byte-identical with merge ON;
    (g) DIRTY: after didChange the next publish is byte-identical; after
        didChange + didSave it is merged (the pair is the control);
    (h) a stub message containing U+00FC: the merged frame's Content-Length is
        the UTF-8 byte length of its body and the message survives intact.

  The proxy guards default -Exe to dll-win64; a lane passes its own engine.
  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_lspproxy_mergediag_$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}

$StubEnvVars = @('DRAGLINT_STUB_PUBLISH_FILE', 'DRAGLINT_STUB_SCRIPT', 'DRAGLINT_STUB_LOG', 'DRAGLINT_STUB_LINGER', 'DRAGLINT_MERGE_TEST_EMPTY_REPLACEMENT')
foreach ($v in $StubEnvVars) { [Environment]::SetEnvironmentVariable($v, $null, 'Process') }

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir }
New-Item -ItemType Directory $WorkDir | Out-Null

function Invoke-Raw {
  param([string]$exe, [string[]]$argv, [byte[]]$c1, [hashtable]$envs = @{}, [byte[]]$c2 = $null, [int]$delayMs = 0,
        [scriptblock]$between = $null, [int]$tailMs = 0)
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName               = $exe
  foreach ($a in $argv) { [void]$psi.ArgumentList.Add($a) }
  foreach ($k in $envs.Keys) { $psi.Environment[$k] = $envs[$k] }
  $psi.RedirectStandardInput  = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError  = $true
  $psi.UseShellExecute        = $false
  $psi.CreateNoWindow         = $true
  $p = [System.Diagnostics.Process]::Start($psi)
  $outMs = New-Object System.IO.MemoryStream
  $errMs = New-Object System.IO.MemoryStream
  $outT  = $p.StandardOutput.BaseStream.CopyToAsync($outMs)
  $errT  = $p.StandardError.BaseStream.CopyToAsync($errMs)
  try {
    $sin = $p.StandardInput.BaseStream
    if ($c1 -and $c1.Length) { $sin.Write($c1, 0, $c1.Length); $sin.Flush() }
    if ($c2 -and $c2.Length) {
      Start-Sleep -Milliseconds $delayMs
      if ($between) { & $between }
      $sin.Write($c2, 0, $c2.Length); $sin.Flush()
      if ($tailMs -gt 0) { Start-Sleep -Milliseconds $tailMs }
    }
    $sin.Close()
  } catch { }
  $done = $p.WaitForExit(60000)
  if (-not $done) { try { $p.Kill($true) } catch { } }
  [void]$outT.Wait(5000); [void]$errT.Wait(5000)
  $code = if ($done) { $p.ExitCode } else { -999 }
  return [pscustomobject]@{ Out = $outMs.ToArray(); Err = $errMs.ToArray(); Code = $code }
}
function Ascii([byte[]]$b) { if (-not $b) { return '' } [System.Text.Encoding]::ASCII.GetString($b) }
function Utf8([byte[]]$b) { if (-not $b) { return '' } [System.Text.Encoding]::UTF8.GetString($b) }
function Frame([string]$body) {
  $bb = [System.Text.Encoding]::UTF8.GetBytes($body)
  $h  = [System.Text.Encoding]::ASCII.GetBytes("Content-Length: $($bb.Length)`r`n`r`n")
  return [byte[]]($h + $bb)
}
function Same([byte[]]$a, [byte[]]$b) {
  return ($a.Length -gt 0) -and ($a.Length -eq $b.Length) -and ($null -eq (Compare-Object $a $b -SyncWindow 0))
}
# Splits a byte stream into LSP frames (raw non-frame bytes such as the stub's
# preamble are skipped). Each item: Declared, Actual, Body.
function Split-Frames([byte[]]$b) {
  $res = @()
  $s = Ascii $b
  $pos = 0
  while ($true) {
    $m = [regex]::Match($s.Substring($pos), '(?is)Content-Length:\s*(\d+)[^\r]*\r\n(?:[^\r]*\r\n)*?\r\n')
    if (-not $m.Success) { break }
    $start = $pos + $m.Index + $m.Length
    $decl  = [int]$m.Groups[1].Value
    $avail = [Math]::Min($decl, $b.Length - $start)
    $body  = [System.Text.Encoding]::UTF8.GetString($b, $start, $avail)
    $res  += [pscustomobject]@{ Declared = $decl; Actual = $avail; Body = $body }
    $pos   = $start + $avail
  }
  return ,$res
}
# The publishDiagnostics frames of an output stream, parsed.
function Publishes([byte[]]$b) {
  $res = @()
  foreach ($f in (Split-Frames $b)) {
    try { $j = $f.Body | ConvertFrom-Json -AsHashtable | ForEach-Object { $_ } } catch { continue }
    if ($j -and ($j['method'] -eq 'textDocument/publishDiagnostics')) {
      $res += [pscustomobject]@{ Frame = $f; Json = $j; Sources = @($j['params']['diagnostics'] | ForEach-Object { $_['source'] }) }
    }
  }
  return ,$res
}
function Uri([string]$path) { return 'file:///' + ($path -replace '\\', '/') }
function PublishBody([string]$uri, [string]$message) {
  return '{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"' + $uri +
         '","diagnostics":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":4}},"severity":1,"source":"delphilsp-stub","message":"' + $message + '"}]}}'
}
function DocNote([string]$method, [string]$uri) {
  return Frame ('{"jsonrpc":"2.0","method":"' + $method + '","params":{"textDocument":{"uri":"' + $uri + '","version":2},"contentChanges":[]}}')
}

Write-Host ''
Write-Host 'run_lsp_proxy_merge_diagnostics_guard -- publishDiagnostics merge (A1)' -ForegroundColor Cyan

# --- the stub server, built the same way the sibling guards build it --------
$fixtureDir = "$PSScriptRoot\fixtures\lspproxy"
$outDir     = Join-Path $WorkDir 'stub'
New-Item -ItemType Directory $outDir | Out-Null
$rs = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$null = & { $ErrorActionPreference = 'Continue'; cmd /c "call `"$rs`" && cd /d `"$fixtureDir`" && dcc64 -CC -E`"$outDir`" -N0`"$outDir`" LspStubServer.dpr" 2>&1 | ForEach-Object { "$_" } }
$stub = "$outDir\LspStubServer.exe"
Check 'LspStubServer.exe built' (Test-Path $stub) $stub
if (-not (Test-Path $stub)) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }

# --- fixtures, with their positive controls ----------------------------------
$dirty = Join-Path $WorkDir 'Dirty.pas'
$clean = Join-Path $WorkDir 'Clean.pas'
[IO.File]::WriteAllText($dirty, "unit Dirty;`r`n`r`ninterface`r`n`r`nprocedure Foo;`r`n`r`nimplementation`r`n`r`nprocedure Foo;`r`nbegin`r`n  try`r`n    Foo;`r`n  except`r`n  end;`r`nend;`r`n`r`nend.`r`n", [Text.Encoding]::ASCII)
[IO.File]::WriteAllText($clean, "unit Clean;`r`n`r`ninterface`r`n`r`nconst`r`n  CLEAN_VALUE = 1;`r`n`r`nimplementation`r`n`r`nend.`r`n", [Text.Encoding]::ASCII)
$dirtyLint = @((& { $ErrorActionPreference = 'Continue'; & $Exe lint $dirty --json 2>$null } | Out-String | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ })
$cleanLint = @((& { $ErrorActionPreference = 'Continue'; & $Exe lint $clean --json 2>$null } | Out-String | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ })
Check 'positive control: the dirty fixture trips >= 1 lint finding' (@($dirtyLint | Where-Object { $_.start_line -gt 0 }).Count -ge 1) ("findings=$(@($dirtyLint | Where-Object { $_.start_line -gt 0 }).Count)")
Check 'control: the clean fixture trips none' (@($cleanLint | Where-Object { $_.start_line -gt 0 }).Count -eq 0) ("findings=$(@($cleanLint | Where-Object { $_.start_line -gt 0 }).Count)")
$dirtyUri = Uri $dirty
$cleanUri = Uri $clean

$plainArgs = @('lsp', '--proxy', '--delphi-lsp', $stub)
$offArgs   = @('lsp', '--proxy', '--merge-budget-ms', '20000', '--delphi-lsp', $stub)
$onArgs    = @('lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '20000', '--delphi-lsp', $stub)
$zeroArgs  = @('lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '0', '--delphi-lsp', $stub)
$defArgs   = @('lsp', '--proxy', '--merge-diagnostics', '--delphi-lsp', $stub)   # NO --merge-budget-ms: the shipping default
$script:PushN = 0
function Push([string[]]$argv, [string]$body) {
  $script:PushN++
  $f = Join-Path $WorkDir "push$($script:PushN).bin"
  [IO.File]::WriteAllBytes($f, (Frame $body))
  return Invoke-Raw $Exe $argv ([byte[]]@()) @{ DRAGLINT_STUB_PUBLISH_FILE = $f }
}

# --- (a) ON, dirty: one merged notification ---------------------------------
Write-Host ''
Write-Host '(a) ON, dirty fixture: ONE notification carrying both sources' -ForegroundColor Cyan
$dirtyBody = PublishBody $dirtyUri 'stub-compiler-error-7f3a'
$aOn  = Push $onArgs $dirtyBody
$aPub = Publishes $aOn.Out
Check 'exactly one publishDiagnostics frame' ($aPub.Count -eq 1) ("count=$($aPub.Count)")
Check 'it carries the stub diagnostic'   ($aPub.Count -eq 1 -and ($aPub[0].Sources -contains 'delphilsp-stub')) ("sources=$($aPub[0].Sources -join ',')")
Check 'it carries a drag-lint diagnostic' ($aPub.Count -eq 1 -and ($aPub[0].Sources -contains 'drag-lint')) ("sources=$($aPub[0].Sources -join ',')")
Check 'its Content-Length is exact' ($aPub.Count -eq 1 -and $aPub[0].Frame.Declared -eq $aPub[0].Frame.Actual -and $aPub[0].Frame.Declared -eq [Text.Encoding]::UTF8.GetByteCount($aPub[0].Frame.Body)) ''

# --- (e) OFF vs ON ----------------------------------------------------------
Write-Host ''
Write-Host '(e) OFF is the plain relay; ON differs' -ForegroundColor Cyan
$ePlain = Push $plainArgs $dirtyBody
$eOff   = Push $offArgs   $dirtyBody
$eWant  = [Text.Encoding]::ASCII.GetBytes('STUB-PREAMBLE-BEGIN') + (Frame $dirtyBody) + [Text.Encoding]::ASCII.GetBytes('STUB-TRAILER-END')
Check 'plain relay = the pushed bytes verbatim' (Same $ePlain.Out ([byte[]]$eWant)) ("plain=$($ePlain.Out.Length) want=$($eWant.Length)")
Check 'OFF (budget flag only) = the plain relay, byte for byte' (Same $eOff.Out $ePlain.Out) ("off=$($eOff.Out.Length) plain=$($ePlain.Out.Length)")
Check 'ON differs from the plain relay (positive control)' (-not (Same $aOn.Out $ePlain.Out)) ("on=$($aOn.Out.Length) plain=$($ePlain.Out.Length)")

# --- (b) ON, clean ----------------------------------------------------------
Write-Host ''
Write-Host '(b) ON, clean fixture: byte-identical' -ForegroundColor Cyan
$cleanBody = PublishBody $cleanUri 'stub-compiler-error-7f3a'
$bOn    = Push $onArgs    $cleanBody
$bPlain = Push $plainArgs $cleanBody
Check 'clean fixture: ON = plain relay' (Same $bOn.Out $bPlain.Out) ("on=$($bOn.Out.Length) plain=$($bPlain.Out.Length)")

# --- (c) FAIL OPEN on invalid JSON ------------------------------------------
Write-Host ''
Write-Host '(c) FAIL OPEN: invalid JSON matching the pre-check' -ForegroundColor Cyan
$badBody = '{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"' + $dirtyUri + '", BROKEN'
$cOn    = Push $onArgs    $badBody
$cPlain = Push $plainArgs $badBody
Check 'invalid JSON: ON = plain relay' (Same $cOn.Out $cPlain.Out) ("on=$($cOn.Out.Length) plain=$($cPlain.Out.Length)")
$cLines = @((Utf8 $cOn.Err) -split "\r?\n" | Where-Object { $_ -match 'merge' })
Check 'exactly one stderr line names the merge' ($cLines.Count -eq 1) ("lines=$($cLines.Count) err=$(Utf8 $cOn.Err)")

# --- (d) budget 0 -----------------------------------------------------------
Write-Host ''
Write-Host '(d) --merge-budget-ms 0: the publish is forwarded as is (a late merged one may follow, see l)' -ForegroundColor Cyan
$dZero = Push $zeroArgs $dirtyBody
$dPub  = Publishes $dZero.Out
Check 'budget 0, dirty fixture: the first publish is the original bytes' ($dPub.Count -ge 1 -and $dPub[0].Frame.Body -ceq $dirtyBody) ("count=$($dPub.Count)")

# --- (f) scripted completion reply ------------------------------------------
Write-Host ''
Write-Host '(f) a completion reply relays byte-identical with merge ON' -ForegroundColor Cyan
$script = Join-Path $WorkDir 'script.tsv'
[IO.File]::WriteAllText($script, "textDocument/completion`t0`t{`"isIncomplete`":false,`"items`":[{`"label`":`"StubItem`"}]}`r`n")
$fReq = Frame ('{"jsonrpc":"2.0","id":2,"method":"textDocument/completion","params":{"textDocument":{"uri":"' + $dirtyUri + '"},"position":{"line":0,"character":0}}}')
$fOn  = Invoke-Raw $Exe $onArgs    ([byte[]]$fReq) @{ DRAGLINT_STUB_SCRIPT = $script }
$fOff = Invoke-Raw $Exe $plainArgs ([byte[]]$fReq) @{ DRAGLINT_STUB_SCRIPT = $script }
Check 'completion reply: ON = plain relay' (Same $fOn.Out $fOff.Out) ("on=$($fOn.Out.Length) off=$($fOff.Out.Length)")
Check 'the scripted item came back' ((Ascii $fOn.Out).Contains('StubItem')) ''

# --- (g) DIRTY buffer -------------------------------------------------------
Write-Host ''
Write-Host '(g) DIRTY: didChange -> unmerged, didSave -> merged' -ForegroundColor Cyan
# Echo mode: every client frame comes back as a server frame, in order, so a
# publish frame reaches the S>C interceptor AFTER the C>S side has seen every
# notification before it on the wire. Two runs, not one: the C>S pump races
# ahead of the echo, so in ONE run a later didSave would already have cleared
# the URI by the time the first publish comes back.
$pub1 = PublishBody $dirtyUri 'stub-after-change-1111'
$pub2 = PublishBody $dirtyUri 'stub-after-save-2222'
$g1In = (DocNote 'textDocument/didChange' $dirtyUri) + (Frame $pub1)
$g2In = (DocNote 'textDocument/didChange' $dirtyUri) + (DocNote 'textDocument/didSave' $dirtyUri) + (Frame $pub2)
$g1On = Invoke-Raw $Exe $onArgs ([byte[]]$g1In)
$g2On = Invoke-Raw $Exe $onArgs ([byte[]]$g2In)
$gPub = (Publishes $g1On.Out) + (Publishes $g2On.Out)
$g1 = @($gPub | Where-Object { $_.Frame.Body.Contains('stub-after-change-1111') })
$g2 = @($gPub | Where-Object { $_.Frame.Body.Contains('stub-after-save-2222') })
Check 'after didChange: the publish is the original bytes' ($g1.Count -eq 1 -and $g1[0].Frame.Body -ceq $pub1) ("count=$($g1.Count) sources=$($g1[0].Sources -join ',')")
Check 'after didSave: the publish is merged (drag-lint present)' ($g2.Count -eq 1 -and ($g2[0].Sources -contains 'drag-lint')) ("count=$($g2.Count) sources=$($g2[0].Sources -join ',')")

# --- (g2) didChange shapes the head scan must not misread (group-4 P3) -------
# Each shape: (body, expect dirty?, expected path: 'fast' | 'full' | 'any').
# The path is read from the test seam DRAGLINT_MERGE_TEST_FASTPATH=1, which
# makes the bounded head scan write one stderr line per didChange it takes:
# the plain layout proves the fast path RUNS; the others prove it declines.
Write-Host ''
Write-Host '(g2) DIRTY via didChange shapes the bounded head scan cannot (or must not) take literally' -ForegroundColor Cyan
$bigText = ('x' * 6000) | ConvertTo-Json
$escUri  = $dirtyUri.Replace('/', '\/')
$fastTag = 'test: didChange read from the head'
$shapes = [ordered]@{
  'plain layout (positive control: fast path taken)' = @(('{"jsonrpc":"2.0","method":"textDocument/didChange","params":{"textDocument":{"uri":"' + $dirtyUri + '","version":2},"contentChanges":[{"text":' + $bigText + '}]}}'), $true, 'fast')
  'contentChanges first, uri beyond the 4 KB head'  = @(('{"jsonrpc":"2.0","method":"textDocument/didChange","params":{"contentChanges":[{"text":' + $bigText + '}],"textDocument":{"uri":"' + $dirtyUri + '","version":2}}}'), $true, 'full')
  'uri written with escaped slashes'                = @(('{"jsonrpc":"2.0","method":"textDocument/didChange","params":{"textDocument":{"uri":"' + $escUri + '","version":2},"contentChanges":[{"text":"x"}]}}'), $true, 'full')
  'an escaped \"uri\" inside the text comes first'  = @(('{"jsonrpc":"2.0","method":"textDocument/didChange","params":{"contentChanges":[{"text":"a \"uri\":\"file:///C:/elsewhere/Other.pas\" b"}],"textDocument":{"uri":"' + $dirtyUri + '","version":2}}}'), $true, 'any')
  'a NESTED "method":"didChange" in a non-didChange frame' = @(('{"jsonrpc":"2.0","params":{"textDocument":{"uri":"' + $dirtyUri + '"},"note":{"method":"textDocument/didChange"}},"method":"textDocument/didFrob"}'), $false, 'full')
}
$gN = 0
foreach ($k in $shapes.Keys) {
  $gN++
  $sh   = $shapes[$k]
  $pubG = PublishBody $dirtyUri "stub-g2-shape-$gN"
  $rG   = Invoke-Raw $Exe $onArgs ([byte[]]((Frame $sh[0]) + (Frame $pubG))) @{ DRAGLINT_MERGE_TEST_FASTPATH = '1' }
  $pG   = @((Publishes $rG.Out) | Where-Object { $_.Frame.Body.Contains("stub-g2-shape-$gN") })
  $srcs = if ($pG.Count) { $pG[0].Sources -join ',' } else { '' }
  if ($sh[1]) {
    Check "$($k): the publish after it is the original bytes (URI dirty)" ($pG.Count -eq 1 -and $pG[0].Frame.Body -ceq $pubG) ("count=$($pG.Count) sources=$srcs")
  } else {
    Check "$($k): the publish after it is MERGED (URI not dirty)" ($pG.Count -eq 1 -and ($pG[0].Sources -contains 'drag-lint')) ("count=$($pG.Count) sources=$srcs")
  }
  $fast = (Utf8 $rG.Err).Contains($fastTag)
  if ($sh[2] -eq 'fast') { Check "$($k): the head scan took it (seam line on stderr)" $fast '' }
  elseif ($sh[2] -eq 'full') { Check "$($k): the head scan declined it (no seam line)" (-not $fast) '' }
}
# --- (h) UTF-8 byte count ---------------------------------------------------
# --- (i) DEFAULT budget: the first publish after didOpen is merged (I1) ------
# (Publishes ...) is parenthesised before the filter: Publishes returns ONE array object, so an
# unparenthesised pipe filtered the whole array and $_.Frame.Body.Contains() turned into an array
# membership test -- false as soon as the stream held two publishes (1.65 LSP-A: didOpen now publishes).
Write-Host ''
Write-Host '(i) default budget: didOpen, then a later publish -> merged (cold linter warmed off the relay path)' -ForegroundColor Cyan
$pubI = PublishBody $dirtyUri 'stub-default-budget-3333'
foreach ($run in 1, 2) {
  $iOn  = Invoke-Raw $Exe $defArgs ([byte[]](DocNote 'textDocument/didOpen' $dirtyUri)) @{} ([byte[]](Frame $pubI)) 6000
  $iPub = @((Publishes $iOn.Out) | Where-Object { $_.Frame.Body.Contains('stub-default-budget-3333') })
  Check "run ${run}: the first publish is merged (drag-lint present)" ($iPub.Count -eq 1 -and ($iPub[0].Sources -contains 'drag-lint')) ("count=$($iPub.Count) sources=$($iPub[0].Sources -join ',')")
}

# --- (j) didClose / didOpen clear the dirty flag (M1, M5) -----------------------
Write-Host ''
Write-Host '(j) didChange + didClose (or didOpen) -> the next publish is merged' -ForegroundColor Cyan
$pubJ1 = PublishBody $dirtyUri 'stub-after-close-4444'
$pubJ2 = PublishBody $dirtyUri 'stub-after-open-5555'
$j1 = Invoke-Raw $Exe $onArgs ([byte[]]((DocNote 'textDocument/didChange' $dirtyUri) + (DocNote 'textDocument/didClose' $dirtyUri) + (Frame $pubJ1)))
# didOpen warms the linter on the worker; the publish follows later so it is not refused as busy
$j2 = Invoke-Raw $Exe $onArgs ([byte[]]((DocNote 'textDocument/didChange' $dirtyUri) + (DocNote 'textDocument/didOpen' $dirtyUri))) @{} ([byte[]](Frame $pubJ2)) 6000
$jp1 = @((Publishes $j1.Out) | Where-Object { $_.Frame.Body.Contains('stub-after-close-4444') })
$jp2 = @((Publishes $j2.Out) | Where-Object { $_.Frame.Body.Contains('stub-after-open-5555') })
Check 'after didChange + didClose: the publish is merged' ($jp1.Count -eq 1 -and ($jp1[0].Sources -contains 'drag-lint')) ("count=$($jp1.Count)")
Check 'after didChange + didOpen: the publish is merged' ($jp2.Count -eq 1 -and ($jp2[0].Sources -contains 'drag-lint')) ("count=$($jp2.Count)")

# --- (k) a publish DURING the warm-up is not an over-budget event (A3 fix 1) ----
Write-Host ''
Write-Host '(k) didOpen + an immediate publish (default budget): no "over its budget" line' -ForegroundColor Cyan
# The publish lands while the first-didOpen warm-up (cold TLinter.Create, seconds)
# still occupies the worker. That is the warm-up, not a dead merge: the frame is
# forwarded unmerged, silently. Positive control: the SAME engine, with no
# didOpen (so no warm-up) and a 1 ms budget, DOES write the line -- the stderr
# capture and the message text are live.
$pubK = PublishBody $dirtyUri 'stub-during-warmup-6666'
$k1   = Invoke-Raw $Exe $defArgs ([byte[]]((DocNote 'textDocument/didOpen' $dirtyUri) + (Frame $pubK)))
$kp   = @((Publishes $k1.Out) | Where-Object { $_.Frame.Body.Contains('stub-during-warmup-6666') })
Check 'the publish arrived during the warm-up (forwarded unmerged)' ($kp.Count -ge 1 -and -not ($kp[0].Sources -contains 'drag-lint')) ("count=$($kp.Count) sources=$($kp[0].Sources -join ',')")
Check 'no "over its ... budget" line during the warm-up' (-not ((Utf8 $k1.Err) -match 'over its \d+ ms budget')) ("err=$(Utf8 $k1.Err)")
# (k2) 1.65 LSPB-FIX: the warm-up includes the FIRST didOpen lint. Since LAZYQ,
# TLinter.Create only lists the rules and the first lint compiles them (cold,
# seconds), so the warm-up job ends almost at once and the didOpen lint queued
# behind it is the cold run. Deterministic: the publish comes 1 s after didOpen
# (the warm-up job is done) while that first lint still runs (seam: 3 s delay).
$pubK3 = PublishBody $dirtyUri 'stub-first-lint-cold-8888'
$k3    = Invoke-Raw $Exe $defArgs ([byte[]](DocNote 'textDocument/didOpen' $dirtyUri)) @{ DRAGLINT_MERGE_TEST_LINT_DELAY_MS = '3000' } ([byte[]](Frame $pubK3)) 1000
$k3p   = @((Publishes $k3.Out) | Where-Object { $_.Frame.Body.Contains('stub-first-lint-cold-8888') })
Check 'control: the publish came while the first lint ran (forwarded unmerged)' ($k3p.Count -ge 1 -and -not ($k3p[0].Sources -contains 'drag-lint')) ("count=$($k3p.Count) sources=$($k3p[0].Sources -join ',')")
Check 'no "over its ... budget" line while the first (cold) didOpen lint runs' (-not ((Utf8 $k3.Err) -match 'over its \d+ ms budget')) ("err=$(Utf8 $k3.Err)")
$oneArgs = @('lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '1', '--delphi-lsp', $stub)
$k2 = Push $oneArgs (PublishBody $dirtyUri 'stub-no-warmup-7777')
Check 'positive control: no warm-up, 1 ms budget -> the line IS written' ((Utf8 $k2.Err) -match 'over its 1 ms budget') ("err=$(Utf8 $k2.Err)")

Write-Host ''
Write-Host '(h) non-ASCII message: Content-Length is the UTF-8 byte count' -ForegroundColor Cyan
$uMsg  = 'stub-umlaut-' + [char]0x00FC + '-end'
$hOn   = Push $onArgs (PublishBody $dirtyUri $uMsg)
$hPub  = Publishes $hOn.Out
$hOk   = $hPub.Count -eq 1
Check 'the frame was merged (drag-lint present)' ($hOk -and ($hPub[0].Sources -contains 'drag-lint')) ("count=$($hPub.Count)")
Check 'Content-Length = UTF-8 byte length of the body' ($hOk -and $hPub[0].Frame.Declared -eq $hPub[0].Frame.Actual -and $hPub[0].Frame.Declared -eq [Text.Encoding]::UTF8.GetByteCount($hPub[0].Frame.Body)) ("declared=$($hPub[0].Frame.Declared) bytes=$([Text.Encoding]::UTF8.GetByteCount([string]$hPub[0].Frame.Body))")
Check 'the stub message survives intact' ($hOk -and (@($hPub[0].Json['params']['diagnostics'] | Where-Object { $_['message'] -ceq $uMsg }).Count -eq 1)) ''

# --- (l) a lint over the budget is delivered LATE, never dropped (1.52.2 PROXYMERGE) ---
# Owner 2026-11-20: DelphiLSP's set goes out at once; the moment drag-lint's lint
# finishes, the merged set for that URI is published again. A later unmerged
# forward carries the last known drag-lint set. Test seam
# DRAGLINT_MERGE_TEST_LINT_DELAY_MS makes every lint sleep first, so the lint is
# over its 300 ms budget on any machine.
Write-Host ''
Write-Host '(l) slow lint over the budget: forwarded at once, the merged set re-published when the lint ends' -ForegroundColor Cyan
$slowArgs = @('lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '300', '--delphi-lsp', $stub)
$pubL1 = PublishBody $dirtyUri 'stub-slow-lint-8888'
$pubL2 = PublishBody $dirtyUri 'stub-second-publish-9999'
$initP = Frame '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{"window":{"workDoneProgress":true}}}}'
$progReply = Frame '{"jsonrpc":"2.0","id":"drag-lint-progress-1","result":null}'
$l = Invoke-Raw $Exe $slowArgs ([byte[]]($initP + (Frame $pubL1))) @{ DRAGLINT_MERGE_TEST_LINT_DELAY_MS = '1500' } ([byte[]]($progReply + (Frame $pubL2))) 8000
$lp1 = @((Publishes $l.Out) | Where-Object { $_.Frame.Body.Contains('stub-slow-lint-8888') })
$lp2 = @((Publishes $l.Out) | Where-Object { $_.Frame.Body.Contains('stub-second-publish-9999') })
Check 'the first publish went out at once, unmerged (no drag-lint set known yet)' ($lp1.Count -ge 1 -and -not ($lp1[0].Sources -contains 'drag-lint')) ("count=$($lp1.Count) sources=$($lp1[0].Sources -join ',')")
Check 'a LATE publish for the URI carries both sources' ($lp1.Count -ge 2 -and ($lp1[-1].Sources -contains 'delphilsp-stub') -and ($lp1[-1].Sources -contains 'drag-lint')) ("count=$($lp1.Count) sources=$($lp1[-1].Sources -join ',')")
Check 'its Content-Length is exact' ($lp1.Count -ge 2 -and $lp1[-1].Frame.Declared -eq $lp1[-1].Frame.Actual -and $lp1[-1].Frame.Declared -eq [Text.Encoding]::UTF8.GetByteCount($lp1[-1].Frame.Body)) ''
Check 'the next (over-budget) forward carries the last known drag-lint set' ($lp2.Count -ge 1 -and ($lp2[0].Sources -contains 'delphilsp-stub') -and ($lp2[0].Sources -contains 'drag-lint')) ("count=$($lp2.Count) sources=$($lp2[0].Sources -join ',')")
# Work-done progress, only because the client advertised window.workDoneProgress.
$lAll = Utf8 $l.Out
Check 'progress: window/workDoneProgress/create was sent' ($lAll.Contains('"method":"window/workDoneProgress/create"')) ''
Check 'progress: a begin naming the unit' ($lAll -match '"\$/progress".*"kind":"begin".*Dirty\.pas') ''
Check 'progress: an end' ($lAll -match '"\$/progress".*"kind":"end"') ''
Check 'progress: the client''s reply to create is consumed (never echoed back by DelphiLSP)' (-not $lAll.Contains('"id":"drag-lint-progress-1","result"')) ''
Check 'control: no progress without the client capability (run a)' (-not (Utf8 $aOn.Out).Contains('$/progress')) ''

# --- (m) the publish race (1.52.2 HOVER): a lint that ends between the S>C pump ---
# composing a publishDiagnostics frame and writing it must not leave the client
# on the older set. Seam DRAGLINT_MERGE_TEST_SC_WRITE_DELAY_MS holds the pump in
# that window (5000 ms) while the slow lint (500 ms, budget 100 ms) ends inside it
# and the worker publishes the merged set; the pump's frame is written after it.
# Before the fix the LAST publish for the URI was the pump's unmerged one.
Write-Host ''
Write-Host '(m) a lint ending while the pump holds a composed publish: the client ends on the merged set' -ForegroundColor Cyan
$raceArgs = @('lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '100', '--delphi-lsp', $stub)
$pubM = PublishBody $dirtyUri 'stub-race-7777'
$initM = Frame '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}'
$keep  = Frame '{"jsonrpc":"2.0","method":"$/setTrace","params":{"value":"off"}}'
$m = Invoke-Raw $Exe $raceArgs ([byte[]]($initM + (Frame $pubM))) @{ DRAGLINT_MERGE_TEST_LINT_DELAY_MS = '500'; DRAGLINT_MERGE_TEST_SC_WRITE_DELAY_MS = '5000' } $keep 14000
$mp = @((Publishes $m.Out) | Where-Object { $_.Frame.Body.Contains('stub-race-7777') })
Check 'the worker''s merged publish went out INSIDE the window, before the pump''s frame (the race happened)' ($mp.Count -ge 2 -and ($mp[0].Sources -contains 'drag-lint')) ("count=$($mp.Count)")
Check 'the LAST publish for the URI carries both sources' ($mp.Count -ge 1 -and ($mp[-1].Sources -contains 'delphilsp-stub') -and ($mp[-1].Sources -contains 'drag-lint')) ("count=$($mp.Count) last=$($mp[-1].Sources -join ',') all=$(($mp | ForEach-Object { $_.Sources -join '+' }) -join ' | ')")

# --- (n) a full merge queue never drops a lint (1.52.3 LSP-MERGE, owner VS Code 2026-11-21) ---
# VS Code fires hover / definition requests right after didOpen; each is a job on the
# one merge worker (8 slots). The lint a DelphiLSP publish starts used to share that
# bound: with the slots full it was dropped SILENTLY and nothing re-linted the URI
# until DelphiLSP's next publish -- the Problems panel showed 0 drag-lint findings.
# Here a slow lint of Clean.pas holds the worker (seam, 1500 ms) while 10 hover
# requests fill the queue, then the stub publishes for Dirty.pas.
Write-Host ''
Write-Host '(n) a lint started while hover jobs fill the merge queue is still run and published' -ForegroundColor Cyan
$qArgs = @('lsp', '--proxy', '--merge-diagnostics', '--merge-hover', '--merge-budget-ms', '100', '--delphi-lsp', $stub)
$initN = Frame '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}'
$nBytes = [byte[]]($initN + (Frame (PublishBody $cleanUri 'stub-busy-5555')))
for ($h = 0; $h -lt 10; $h++) {
  $nBytes += Frame ('{"jsonrpc":"2.0","id":' + (200 + $h) + ',"method":"textDocument/hover","params":{"textDocument":{"uri":"' + $cleanUri + '"},"position":{"line":' + $h + ',"character":1}}}')
}
$nBytes += Frame (PublishBody $dirtyUri 'stub-queue-full-6666')
$n = Invoke-Raw $Exe $qArgs $nBytes @{ DRAGLINT_MERGE_TEST_LINT_DELAY_MS = '1500' } $keep 15000
$np = @((Publishes $n.Out) | Where-Object { $_.Frame.Body.Contains('stub-queue-full-6666') })
Check 'control: the Dirty.pas publish was forwarded' ($np.Count -ge 1) ("count=$($np.Count)")
Check 'a publish for Dirty.pas carries drag-lint findings (the lint was not dropped)' (@($np | Where-Object { $_.Sources -contains 'drag-lint' }).Count -ge 1) ("all=$(($np | ForEach-Object { $_.Sources -join '+' }) -join ' | ')")

# --- (o) v158 RC-1: a file changed ON DISK is not left dirty -----------------
# VS Code reloads an open, unmodified editor whose file another tool rewrote and
# sends a didChange for it -- but never a didSave. The proxy marked the URI
# dirty on that didChange and nothing cleared it, so every later publish carried
# the pre-edit drag-lint set (owner's VS Code, 2026-11-28, a window alive since
# 11/26). The editor's file watcher sends workspace/didChangeWatchedFiles for
# the same write: Created/Changed means the disk is authoritative again.
Write-Host ''
Write-Host '(o) didChange + didChangeWatchedFiles (Changed) -> the next publish is merged' -ForegroundColor Cyan
function Watched([string]$uri, [int]$type) {
  return Frame ('{"jsonrpc":"2.0","method":"workspace/didChangeWatchedFiles","params":{"changes":[{"uri":"' + $uri + '","type":' + $type + '}]}}')
}
$pubO = PublishBody $dirtyUri 'stub-after-reload-9999'
$o1 = Invoke-Raw $Exe $onArgs ([byte[]]((DocNote 'textDocument/didChange' $dirtyUri) + (Watched $dirtyUri 2) + (Frame $pubO)))
$oP = @((Publishes $o1.Out) | Where-Object { $_.Frame.Body.Contains('stub-after-reload-9999') })
Check 'after a disk change: the publish is merged (drag-lint present)' ($oP.Count -eq 1 -and ($oP[0].Sources -contains 'drag-lint')) ("count=$($oP.Count) sources=$($oP[0].Sources -join ',')")
# control: a Deleted event (type 3) does not clear the dirty mark
$o3 = Invoke-Raw $Exe $onArgs ([byte[]]((DocNote 'textDocument/didChange' $dirtyUri) + (Watched $dirtyUri 3) + (Frame $pubO)))
$o3P = @((Publishes $o3.Out) | Where-Object { $_.Frame.Body.Contains('stub-after-reload-9999') })
Check 'control: after a Deleted event the publish is still the original bytes' ($o3P.Count -eq 1 -and $o3P[0].Frame.Body -ceq $pubO) ("count=$($o3P.Count) sources=$($o3P[0].Sources -join ',')")

# --- (p) v158 RC-1: a disk change re-lints a URI already shown ---------------
# The stale set must go even when DelphiLSP publishes nothing new: the proxy
# re-lints the file from disk and publishes the merged set itself.
Write-Host ''
Write-Host '(p) a disk change of a shown URI re-lints it and publishes the fresh set' -ForegroundColor Cyan
$fixed = Join-Path $WorkDir 'Fixed.pas'
[IO.File]::WriteAllText($fixed, [IO.File]::ReadAllText($dirty).Replace('unit Dirty;', 'unit Fixed;'), [Text.Encoding]::ASCII)
$fixedUri = Uri $fixed
$pubP = PublishBody $fixedUri 'stub-before-fix-8888'
$initP = Frame '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}'
$c2P = [byte[]]((DocNote 'textDocument/didChange' $fixedUri) + (Watched $fixedUri 2))
$fixIt = { [IO.File]::WriteAllText($fixed, "unit Fixed;`r`n`r`ninterface`r`n`r`nimplementation`r`n`r`nend.`r`n", [Text.Encoding]::ASCII) }
$p = Invoke-Raw $Exe $onArgs ([byte[]]($initP + (Frame $pubP))) @{} $c2P 6000 $fixIt 6000
$pp = @((Publishes $p.Out) | Where-Object { $_.Frame.Body.Contains('stub-before-fix-8888') })
Check 'control: the first publish carries drag-lint findings' ($pp.Count -ge 1 -and ($pp[0].Sources -contains 'drag-lint')) ("all=$(($pp | ForEach-Object { $_.Sources -join '+' }) -join ' | ')")
Check 'after the fix on disk: a later publish carries no drag-lint finding' ($pp.Count -ge 2 -and -not ($pp[-1].Sources -contains 'drag-lint')) ("all=$(($pp | ForEach-Object { $_.Sources -join '+' }) -join ' | ')")
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  foreach ($d23 in @("$env:TEMP\draglint_lspproxy_mergediag_$PID")) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
