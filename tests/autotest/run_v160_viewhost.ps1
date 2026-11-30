# v160 VIEWHOST (PLAN-160 item 1, G77 plan S2 items 1/4/5): drag-lint-view.exe, the WebView2 host the IDE plugin docks
# into its chart frame. Contract: CONTRACTS v160 section 2 (command line, exit codes, parent watch); the parent channel
# (WM_COPYDATA bridge) is documented in src\tools\view-host\DRagLint.ViewHost.Bridge.pas.
# tests\autotest\view-host-driver\ViewHostParent.dpr plays the IDE: a form whose panel the host docks into.
#   U1-U7  usage: no args, unknown arg, repeated flag, flag with no value, not-a-number, negative number, bundle
#          missing -> exit 2, fast, no window
#   R1     runtime-missing (DRAGLINT_VIEW_NO_RUNTIME=1) -> exit 3
#   R2     WebView2Loader.dll not beside the exe -> exit 3, although a loader IS on PATH here (spec 3.3 rule 3)
#   (ready / link / open arrive in no fixed order against loaded: they are checked over all messages, not by expect)
#   H1-H12 host mode, the spike sequence: attached, docked (GetParent = panel, fills it), loaded, page ready relayed,
#          draglint:// click intercepted as ONE link message and no navigation, bridge open relayed verbatim, host ->
#          page post, recentre = navigate to a folder bundle, back, forward, resize followed, bad navigate refused,
#          the parent DIES -> the host exits 0 (no orphan)
#   C1     close command -> the host exits 0 while the parent lives
#   N1     (1.61) a post that arrives before the WebView2 exists is refused with an error event, no crash; the host
#          still loads its bundle after it
#   S1/S2  (1.61) sender check: with no --parent-pid a command from another window than --parent-hwnd is refused
#          (a foreign close leaves the host running; the panel's own close still ends it); with --parent-pid a
#          window of the parent process is trusted (the IDE may send from a recreated panel)
#   P1/P2  parent-pid watch: the watched process is killed -> the host exits 0; control: with no --parent-pid the
#          same host is still running (the watch is what ends it)
# Needs the built host (-HostExe), an x64 WebView2Loader.dll (-Loader, default third_party\webview2\x64), the
# WebView2 runtime, and dcc64 (the driver is built into the work folder). Windows PowerShell 5.1 or pwsh 7.
param([string] $HostExe = '',
      [string] $Loader = '',
      [string] $Work = '',
      [int] $DriverTimeoutMs = 90000)
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if (-not $HostExe) { $HostExe = "$repo\src\tools\view-host\Win64\Debug\drag-lint-view.exe" }
if (-not $Loader) { $Loader = $env:DRAGLINT_WEBVIEW2_LOADER }
if (-not $Loader) { $Loader = "$repo\third_party\webview2\x64\WebView2Loader.dll" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Pass = 0; $script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($Ok) {'PASS'} else {'FAIL'}), $Name, $Detail) -ForegroundColor $(if ($Ok) {'Green'} else {'Red'})
  if ($Ok) { $script:Pass++ } else { $script:Fail++; $script:Failed = $true }
}
function Quote([string]$a) { if ($a -eq '' -or $a -match '[\s"]') { '"' + $a.Replace('"', '\"') + '"' } else { $a } }
function Start-Exe([string]$File, [string[]]$ArgList, [hashtable]$Env = @{}, [switch]$Quiet) {
  $psi = New-Object Diagnostics.ProcessStartInfo $File
  $psi.Arguments = ($ArgList | ForEach-Object { Quote $_ }) -join ' '
  $psi.UseShellExecute = $false; if ($Quiet) { $psi.RedirectStandardOutput = $true }
  foreach ($k in $Env.Keys) { $psi.EnvironmentVariables[$k] = $Env[$k] }
  return [Diagnostics.Process]::Start($psi)
}
function Run-Exe([string]$File, [string[]]$ArgList, [hashtable]$Env = @{}, [int]$TimeoutMs = 20000) {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $p = Start-Exe $File $ArgList $Env
  if (-not $p.WaitForExit($TimeoutMs)) { $p.Kill(); return @{ Exit = -1; Ms = $sw.ElapsedMilliseconds } }
  return @{ Exit = $p.ExitCode; Ms = $sw.ElapsedMilliseconds }
}
function Wait-Exit($Proc, [int]$TimeoutMs) {
  if ($null -eq $Proc) { return -2 }
  if ($Proc.WaitForExit($TimeoutMs)) { return $Proc.ExitCode }
  return -1
}
function Stop-Quietly($Proc) { if ($Proc -and -not $Proc.HasExited) { try { $Proc.Kill() } catch { } } }
foreach ($need in @($HostExe, $Loader)) {
  if (-not (Test-Path -LiteralPath $need)) { Write-Host "FATAL: not found: $need" -ForegroundColor Red; exit 2 }
}
$HostExe = (Resolve-Path -LiteralPath $HostExe).Path
$ownWork = -not $Work   # a work dir this run made is removed in the finally; a -Work the caller passed is left for them
if (-not $Work) { $Work = Join-Path $env:TEMP ('draglint_viewhost_' + [guid]::NewGuid().ToString('N')) }
[void](New-Item -ItemType Directory -Force -Path $Work)
$Work = (Resolve-Path -LiteralPath $Work).Path
Write-Host "run_v160_viewhost: host=$HostExe work=$Work"
$procs = New-Object System.Collections.ArrayList
try {
  # --- the IDE stand-in, built from source
  $drv = "$Work\drv"; [void](New-Item -ItemType Directory -Force -Path "$drv\dcu")
  $bat = "$drv\b.bat"
  [IO.File]::WriteAllText($bat, "@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
    "cd /d `"$PSScriptRoot\view-host-driver`"`r`ndcc64 -B -Q -E`"$drv`" -NU`"$drv\dcu`" -NSSystem;Winapi;Vcl ViewHostParent.dpr > `"$drv\build.log`" 2>&1`r`necho BUILD_EXITCODE=%ERRORLEVEL% >> `"$drv\build.log`"`r`n")
  $b = Run-Exe 'cmd.exe' @('/c', $bat) @{} 300000
  $blog = if (Test-Path "$drv\build.log") { [IO.File]::ReadAllText("$drv\build.log") } else { '' }
  Check 'driver builds (dcc64)' ($blog -match 'BUILD_EXITCODE=0') (($blog -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 3) -join ' ')
  $parent = "$drv\ViewHostParent.exe"
  # --- the host, staged twice: with its loader, and without
  $h1 = "$Work\host"; $h2 = "$Work\host-noloader"
  foreach ($d in $h1, $h2) { [void](New-Item -ItemType Directory -Force -Path $d); Copy-Item -LiteralPath $HostExe -Destination "$d\drag-lint-view.exe" -Force }
  Copy-Item -LiteralPath $Loader -Destination "$h1\WebView2Loader.dll" -Force
  $hostA = "$h1\drag-lint-view.exe"; $hostB = "$h2\drag-lint-view.exe"
  # --- fixture pages: A auto-clicks its draglint:// row and posts open; B is a folder bundle
  $bridge = "var host=window.chrome&&window.chrome.webview;"
  $pageA = "<!doctype html><html><head><meta charset=`"utf-8`"><title>A</title></head><body style=`"margin:0`">" +
    "<a id=`"row`" href=`"draglint://open?file=C%3A%5Cx%5CU.pas&amp;line=42`">row U.pas:42</a><script>$bridge" +
    "if(host){host.addEventListener('message',function(e){host.postMessage({v:1,kind:'echo',data:e.data});});" +
    "host.postMessage({v:1,kind:'ready',bundle:'page-A',w:window.innerWidth,h:window.innerHeight});" +
    "setTimeout(function(){document.getElementById('row').click();" +
    "host.postMessage({v:1,kind:'open',file:'U.pas',line:42});},150);}</script></body></html>"
  $pageB = "<!doctype html><html><head><meta charset=`"utf-8`"><title>B</title></head><body><p>B</p><script>$bridge" +
    "if(host){host.postMessage({v:1,kind:'ready',bundle:'page-B'});}</script></body></html>"
  [IO.File]::WriteAllText("$Work\a.html", $pageA)
  [void](New-Item -ItemType Directory -Force -Path "$Work\bundle b")
  [IO.File]::WriteAllText("$Work\bundle b\index.html", $pageB)
  $a = "$Work\a.html"
  # --- U: usage
  $u = @(
    @('U1 no arguments', @()),
    @('U2 unknown argument', @('--bundle', $a, '--colour', 'red')),
    @('U3 --bundle given twice', @('--bundle', $a, '--bundle', $a)),
    @('U4 flag with no value', @('--bundle', $a, '--parent-pid')),
    @('U5 --parent-hwnd not a number', @('--parent-hwnd', '12ab', '--bundle', $a)),
    @('U6 --parent-pid negative', @('--parent-pid', '-5', '--bundle', $a)),
    @('U7 bundle missing', @('--bundle', "$Work\no-such-bundle")))
  foreach ($c in $u) {
    $r = Run-Exe $hostA $c[1]
    Check ($c[0] + ' -> exit 2') (($r.Exit -eq 2) -and ($r.Ms -lt 10000)) "exit=$($r.Exit) ms=$($r.Ms)"
  }
  # --- R: runtime missing
  $r = Run-Exe $hostA @('--bundle', $a) @{ DRAGLINT_VIEW_NO_RUNTIME = '1' }
  Check 'R1 DRAGLINT_VIEW_NO_RUNTIME=1 -> exit 3' (($r.Exit -eq 3) -and ($r.Ms -lt 10000)) "exit=$($r.Exit) ms=$($r.Ms)"
  $onPath = @(($env:PATH -split ';') | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'WebView2Loader.dll')) })
  $r = Run-Exe $hostB @('--bundle', $a)
  Check 'R2 no WebView2Loader.dll beside the exe -> exit 3' (($r.Exit -eq 3) -and ($r.Ms -lt 10000)) "exit=$($r.Exit) ms=$($r.Ms) loader-on-PATH=$($onPath.Count)"
  # --- H: host mode, driven by the IDE stand-in
  function Drive([string]$Name, [string[]]$Steps) {
    $sf = "$Work\$Name.steps.txt"; $lf = "$Work\$Name.log.txt"
    [IO.File]::WriteAllText($sf, ($Steps -join "`r`n"))
    $p = Start-Exe $parent @($sf, $lf, "$DriverTimeoutMs")
    [void]$procs.Add($p)
    # the host's pid is in the log once launched: take a handle while it runs, so its exit code stays readable
    $hostProc = $null
    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    while (($null -eq $hostProc) -and ([DateTime]::UtcNow -lt $deadline) -and -not $p.HasExited) {
      if (Test-Path -LiteralPath $lf) {
        $line = @(Get-Content -LiteralPath $lf -ErrorAction SilentlyContinue | Where-Object { $_ -match "`tHOSTPID`t" }) | Select-Object -First 1
        if ($line) { try { $hostProc = [Diagnostics.Process]::GetProcessById([int]($line.Split("`t")[2])); [void]$hostProc.Handle; [void]$procs.Add($hostProc) } catch { } }
      }
      if ($null -eq $hostProc) { Start-Sleep -Milliseconds 100 }
    }
    if (-not $p.WaitForExit($DriverTimeoutMs + 30000)) { Stop-Quietly $p }
    $rows = foreach ($l in @(if (Test-Path -LiteralPath $lf) { [IO.File]::ReadAllLines($lf) })) {
      $c = $l.Split("`t", 3); [pscustomobject]@{ Ms = [int64]$c[0]; Kind = $c[1]; Text = $c[2] } }
    return @{ Exit = $p.ExitCode; Rows = @($rows); Host = $hostProc }
  }
  function Rows($Run, [string]$Kind) { @($Run.Rows | Where-Object { $_.Kind -eq $Kind }) }
  function Msgs($Run) { @(Rows $Run 'MSG' | ForEach-Object { $_.Text | ConvertFrom-Json | ForEach-Object { $_ } }) }
  $bdir = "$Work\bundle b"
  $navB = '{"v":1,"kind":"navigate","bundle":' + (ConvertTo-Json $bdir -Compress) + '}'
  $navBad = '{"v":1,"kind":"navigate","bundle":' + (ConvertTo-Json "$Work\nothing-here" -Compress) + '}'
  $h = Drive 'H' @("launch `"$hostA`" `"$a`"",
    'expect 15000 "attached"', 'embed',
    'expect 15000 "loaded"', 'wait 1000',
    'send {"v":1,"kind":"post","message":{"kind":"ping","n":7}}', 'expect 5000 "echo"',
    "send $navB", 'expect 10000 page-B',
    'send {"v":1,"kind":"back"}', 'expect 10000 page-A',
    'send {"v":1,"kind":"forward"}', 'expect 10000 page-B',
    'resize 700 450', 'wait 700', 'embed',
    "send $navBad", 'expect 5000 "error"',
    'die')
  $ex = @(Rows $h 'EXPECT')
  $exOk = @($ex | ForEach-Object { $_.Text.StartsWith('ok ') })
  $m = @(Msgs $h)
  $att = @($m | Where-Object { $_.kind -eq 'host' -and $_.event -eq 'attached' })
  Check 'H1 the host announces itself (attached, hwnd + pid)' (($att.Count -eq 1) -and ($att[0].hwnd -gt 0) -and ($null -ne $h.Host) -and ($att[0].pid -eq $h.Host.Id)) "attached=$($att.Count)"
  $em = @(Rows $h 'EMBED')
  $em1 = if ($em.Count -ge 1) { $em[0].Text } else { '' }
  $fills1 = ($em1 -match 'parent=1 host=(\d+)x(\d+) panel=(\d+)x(\d+)') -and ($Matches[1] -eq $Matches[3]) -and ($Matches[2] -eq $Matches[4])
  Check 'H2 docked: GetParent(host) = panel and the host fills the panel' $fills1 $em1
  $loaded = @($m | Where-Object { $_.kind -eq 'host' -and $_.event -eq 'loaded' })
  Check 'H3 the bundle loads (loaded event, file: URL of a.html)' (($loaded.Count -ge 1) -and ($loaded[0].url -like 'file:///*a.html')) "first=$(if ($loaded.Count) { $loaded[0].url })"
  Check 'H4 the page ready message is relayed verbatim' ((@($m | Where-Object { $_.kind -eq 'ready' -and $_.bundle -eq 'page-A' }).Count -ge 1))
  $links = @($m | Where-Object { $_.kind -eq 'link' })
  $firstB = [array]::IndexOf(@($m | ForEach-Object { ($_.kind -eq 'ready') -and ($_.bundle -eq 'page-B') }), $true)
  $linksBeforeB = @(@($m | Select-Object -First $(if ($firstB -ge 0) { $firstB } else { $m.Count })) | Where-Object { $_.kind -eq 'link' })
  $navAway = @($loaded | Where-Object { $_.url -like 'draglint:*' })
  Check 'H5 a draglint:// click = ONE link message with its URI, no navigation' (($linksBeforeB.Count -eq 1) -and ($links[0].uri -like 'draglint://open?file=*line=42') -and ($navAway.Count -eq 0)) "links-before-B=$($linksBeforeB.Count) uri=$(if ($links.Count) { $links[0].uri })"
  $open = @($m | Where-Object { $_.kind -eq 'open' })
  Check 'H6 a bridge open message reaches the parent verbatim' (($open.Count -ge 1) -and ($open[0].file -eq 'U.pas') -and ($open[0].line -eq 42) -and ($open[0].v -eq 1))
  $echo = @($m | Where-Object { $_.kind -eq 'echo' })
  Check 'H7 post: parent -> page message arrives (echoed back)' (($echo.Count -ge 1) -and ($echo[0].data.kind -eq 'ping') -and ($echo[0].data.n -eq 7))
  $seq = @($ex | Select-Object -Skip 3 -First 3 | ForEach-Object { $_.Text })
  Check 'H8 recentre: navigate to a folder bundle loads its index.html' (($seq.Count -ge 1) -and ($seq[0] -like 'ok *page-B*') -and (@($loaded | Where-Object { $_.url -like '*bundle%20b/index.html' }).Count -ge 1)) ($seq -join ' | ')
  Check 'H9 back returns to A, forward to B (WebView2 history)' (($seq.Count -eq 3) -and ($seq[1] -like 'ok *page-A*') -and ($seq[2] -like 'ok *page-B*')) ($seq -join ' | ')
  $em2 = if ($em.Count -ge 2) { $em[1].Text } else { '' }
  $fills2 = ($em2 -match 'parent=1 host=(\d+)x(\d+) panel=(\d+)x(\d+)') -and ($Matches[1] -eq $Matches[3]) -and ($Matches[2] -eq $Matches[4]) -and ($em2 -ne $em1)
  Check 'H10 the host follows a parent resize' $fills2 "before=$em1 after=$em2"
  $err = @($m | Where-Object { $_.kind -eq 'host' -and $_.event -eq 'error' })
  Check 'H11 navigate to a missing bundle is refused with an error event' (($err.Count -eq 1) -and ($err[0].text -like 'navigate: bundle not found*'))
  Check 'H12a every expect matched' (($exOk.Count -gt 0) -and -not ($exOk -contains $false)) (@($ex | Where-Object { -not $_.Text.StartsWith('ok ') } | ForEach-Object { $_.Text }) -join ' | ')
  $code = Wait-Exit $h.Host 5000
  Check 'H12 the parent dies -> the host exits 0 within 5 s (no orphan)' ($code -eq 0) "host exit=$code"
  # --- C: close command
  $c = Drive 'C' @("launch `"$hostA`" `"$a`"", 'expect 15000 "attached"', 'expect 15000 "loaded"',
    'send {"v":1,"kind":"close"}', 'wait 2500', 'quit')
  $cOk = ($null -ne $c.Host) -and $c.Host.HasExited -and ($c.Host.ExitCode -eq 0)
  Check 'C1 close command -> the host exits 0 while the parent lives' $cOk "exit=$(if ($c.Host -and $c.Host.HasExited) { $c.Host.ExitCode } else { 'running' })"
  # --- N: a post before the WebView2 exists (sent nested inside the host's "attached", from its constructor)
  $n = Drive 'N' @('onattach {"v":1,"kind":"post","message":{"kind":"early"}}', "launch `"$hostA`" `"$a`"",
    'expect 15000 "attached"', 'expect 15000 "post: WebView2 is not ready"', 'expect 15000 "loaded"', 'die')
  $nEx = @(Rows $n 'EXPECT' | ForEach-Object { $_.Text })
  $nCode = Wait-Exit $n.Host 5000
  Check 'N1 a post before the WebView2 exists -> error event, then the bundle still loads' (($nEx.Count -eq 3) -and -not ($nEx | Where-Object { -not $_.StartsWith('ok ') }) -and ($nCode -eq 0)) (($nEx -join ' | ') + " host exit=$nCode")
  # --- S: who may command the host
  $s1 = Drive 'S1' @("launch `"$hostA`" `"$a`" nopid", 'expect 15000 "attached"', 'expect 15000 "loaded"', 'wait 1000',
    'sendforeign {"v":1,"kind":"close"}', 'wait 2500',
    'send {"v":1,"kind":"post","message":{"kind":"ping","n":9}}', 'expect 5000 "echo"',
    'send {"v":1,"kind":"close"}', 'wait 2500', 'quit')
  $s1Steps = @(Rows $s1 'STEP' | ForEach-Object { $_.Text })
  $s1Refused = @($s1Steps | Where-Object { $_ -like 'send not taken: *"close"*' }).Count -eq 1
  $s1Echo = @(Rows $s1 'EXPECT' | Where-Object { $_.Text -like 'ok *echo*' }).Count -eq 1
  $s1Ok = ($null -ne $s1.Host) -and $s1.Host.HasExited -and ($s1.Host.ExitCode -eq 0)
  Check 'S1 no --parent-pid: a foreign window''s close is refused, the host answers on, the panel''s close ends it' ($s1Refused -and $s1Echo -and $s1Ok) "refused=$s1Refused echo=$s1Echo exited0=$s1Ok"
  $s2 = Drive 'S2' @("launch `"$hostA`" `"$a`"", 'expect 15000 "attached"', 'expect 15000 "loaded"',
    'sendforeign {"v":1,"kind":"close"}', 'wait 2500', 'quit')
  $s2Taken = @(Rows $s2 'STEP' | Where-Object { $_.Text -like 'send not taken: *' }).Count -eq 0
  $s2Ok = ($null -ne $s2.Host) -and $s2.Host.HasExited -and ($s2.Host.ExitCode -eq 0)
  Check 'S2 with --parent-pid: another window of the parent process is trusted (close taken, host exits 0)' ($s2Taken -and $s2Ok) "taken=$s2Taken exited0=$s2Ok"
  # --- P: the parent-pid watch alone (no parent window: top-level debug mode)
  $dummy = Start-Exe "$env:SystemRoot\System32\ping.exe" @('-n', '120', '127.0.0.1') -Quiet
  [void]$procs.Add($dummy)
  $w1 = Start-Exe $hostA @('--parent-pid', "$($dummy.Id)", '--bundle', $a); [void]$procs.Add($w1)
  $w0 = Start-Exe $hostA @('--bundle', $a); [void]$procs.Add($w0)
  Start-Sleep -Milliseconds 2500
  $alive = (-not $w1.HasExited) -and (-not $w0.HasExited)
  Stop-Quietly $dummy
  $code1 = Wait-Exit $w1 5000
  Check 'P1 the watched process dies -> the host exits 0 within 5 s' ($alive -and ($code1 -eq 0)) "alive-before=$alive exit=$code1"
  Check 'P2 control: with no --parent-pid the same host keeps running' ($alive -and -not $w0.HasExited)
} finally {
  foreach ($p in $procs) { Stop-Quietly $p }
  if ($ownWork -and (Test-Path -LiteralPath $Work)) {
    Start-Sleep -Milliseconds 500   # let a killed host release its files
    try { [IO.Directory]::Delete($Work, $true) } catch { Write-Host "note: could not remove $Work : $($_.Exception.Message)" }
  }
}
Write-Host ("run_v160_viewhost: {0} passed, {1} failed" -f $script:Pass, $script:Fail)
if ($script:Failed) { exit 1 }
exit 0
