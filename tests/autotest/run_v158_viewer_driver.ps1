# v158-VIEWER-DRIVER (G-77 S1): the ask page in a REAL WebView2 host. tests\autotest\webview-driver\WebViewDriver.dpr
# plays the host; this runner asks a fixture chart, runs step files against the bundle and reads the driver's log.
# Asserts (plan S1 acceptance): ready arrives; a row click is exactly ONE open message with that row's file + line and
# no draglint:// navigation; recentre on a row posts that row's QUALIFIED NAME from meta.json nodes[]; the host's tab
# list draws a tab strip whose clicks post tab / close; a host resize re-fits the chart with no scrollbars.
# Controls: a page whose bridge is switched off behaves as a pre-S1 bundle (the host intercepts draglint://), and a
# page whose open post is cut yields neither message -- the open check MUST fail on it (positive control).
# G-77 S2 (owner Q158-G77-2): Fit width by default with a 9 pt label floor, the wheel scrolls down, Ctrl+wheel zooms,
# Fit whole toggles the overview; a chart wider than the view at the floor scrolls sideways (fallback) -- E and F, on
# tall / wide variants of the fixture page.
# Optional -BigDb: the largest chart (architecture) loads under 2 s, opens in Fit width at or above the floor, and
# 60 scroll / zoom frames stay under 50 ms each (its shape is printed as INFO).
# Runs under Windows PowerShell 5.1 and pwsh 7. Needs dot.exe, the Delphi compiler (dcc64, built once into the work
# folder) and an x64 WebView2Loader.dll (-Loader; spec 3.3 rule 3).
param([string] $Exe = '',
      [string] $Dot = '',
      [string] $Loader = '',
      [string] $BigDb = '',
      [string] $BigTarget = 'drag-lint',
      [int] $DriverTimeoutMs = 60000)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $Loader) { $Loader = $env:DRAGLINT_WEBVIEW2_LOADER }
# TEMPISO 1.70: a machine without the Performance Toolkit (ALEX10) uses the tree's own x64 loader, as the twin does.
if (-not $Loader) {
  $Loader = 'C:\Program Files (x86)\Windows Kits\10\Windows Performance Toolkit\WebView2Loader.dll'
  if (-not (Test-Path -LiteralPath $Loader)) { $Loader = Join-Path $PSScriptRoot '..\..\third_party\webview2\x64\WebView2Loader.dll' }
}
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($Ok) {'PASS'} else {'FAIL'}), $Name, $Detail) -ForegroundColor $(if ($Ok) {'Green'} else {'Red'})
  if (-not $Ok) { $script:Failed = $true }
}
function Quote([string]$a) { if ($a -match '[\s"]') { '"' + $a.Replace('"', '\"') + '"' } else { $a } }
function Run([string]$File, [string[]]$ArgList, [hashtable]$Env = @{}, [int]$TimeoutMs = 900000) {
  $psi = New-Object Diagnostics.ProcessStartInfo $File
  $psi.Arguments = ($ArgList | ForEach-Object { Quote $_ }) -join ' '
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
  foreach ($k in $Env.Keys) { $psi.EnvironmentVariables[$k] = $Env[$k] }
  $p = [Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
  if (-not $p.WaitForExit($TimeoutMs)) { $p.Kill(); return @{ Exit = -1; Out = ''; Err = "killed after $TimeoutMs ms" } }
  return @{ Exit = $p.ExitCode; Out = $o.Result; Err = $e.Result }
}
$Dot = if ($Dot) { $Dot } else { [string](& "$PSScriptRoot\lib\DotExe.ps1") }
if (-not $Dot -or -not (Test-Path -LiteralPath $Dot)) { Write-Host "[SKIP] Graphviz dot.exe not found (set DRAGLINT_DOT or install Graphviz; tried: $Dot) -- runner skipped" -ForegroundColor Yellow; exit 0 }
foreach ($need in @($Exe, $Loader)) {
  if (-not (Test-Path $need)) { Write-Host "FATAL: not found: $need" -ForegroundColor Red; exit 2 }
}
$Exe = (Resolve-Path $Exe).Path
$work = Join-Path $env:TEMP ('draglint_viewer_drv_' + [guid]::NewGuid().ToString('N'))
try {
  New-Item -ItemType Directory $work | Out-Null
  # --- the driver: built from source into the work folder, the loader beside it
  $drv = "$work\drv"; New-Item -ItemType Directory "$drv\dcu" | Out-Null
  $bat = "$drv\b.bat"
  [IO.File]::WriteAllText($bat, "@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
    "cd /d `"$PSScriptRoot\webview-driver`"`r`ndcc64 -B -Q -E`"$drv`" -NU`"$drv\dcu`" WebViewDriver.dpr`r`necho BUILD_EXITCODE=%ERRORLEVEL%`r`n")
  $b = Run 'cmd.exe' @('/c', $bat) @{} 300000
  Check 'driver builds (dcc64)' ($b.Out -match 'BUILD_EXITCODE=0') ($b.Out -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 3 | Out-String)
  Copy-Item $Loader "$drv\WebView2Loader.dll"
  $driver = "$drv\WebViewDriver.exe"
  # --- the fixture bundle
  Copy-Item "$PSScriptRoot\..\fixtures\compare-verb\*" $work -Recurse
  $proj = "$work\Cmp.dproj"; $db = "$work\cmp.sqlite"
  $askEnv = @{ DRAGLINT_ASK_REPORT = "$work\no-such-Ask-Report.ps1"; DRAGLINT_DOT = $Dot }
  $null = Run $Exe @('index','--project',$proj,'--db',$db) $askEnv
  $r = Run $Exe @('ask','who-writes','--target','Unit1.TFoo.FName','--project',$proj,'--db',$db,'--plain','--out-root',"$work\out") $askEnv
  Check 'ask who-writes exits 0' ($r.Exit -eq 0) "exit=$($r.Exit) err=$($r.Err)"
  $page = Get-ChildItem "$work\out" -Recurse -Filter index.html | Select-Object -First 1
  $meta = [IO.File]::ReadAllText((Join-Path $page.DirectoryName 'meta.json')) | ConvertFrom-Json | ForEach-Object { $_ }
  $nodes = @($meta.nodes | Where-Object { $_ })
  Check 'meta.json nodes[] present' ($nodes.Count -gt 0) "nodes=$($nodes.Count)"
  $h = [IO.File]::ReadAllText($page.FullName)
  $dir = $page.DirectoryName
  function Variant([string]$Name, [string]$From, [string]$To) {
    if (-not $h.Contains($From)) { throw "variant ${Name}: marker not found: $From" }
    $f = Join-Path $dir "$Name.html"; [IO.File]::WriteAllText($f, $h.Replace($From, $To)); return $f
  }
  $noBridge = Variant 'nobridge' 'var host = window.chrome && window.chrome.webview;' 'var host = null;'
  $cutOpen = Variant 'cutopen' "post({ kind: 'open'" "void ({ kind: 'open'"
  function Url([string]$p) { return ([Uri]$p).AbsoluteUri }
  function Drive([string]$Name, [string[]]$Steps) {
    $sf = "$work\$Name.steps.txt"; $lf = "$work\$Name.log.txt"
    [IO.File]::WriteAllText($sf, ($Steps -join "`r`n"))
    $d = Run $driver @($sf, $lf, "$work\udf-$Name", "$DriverTimeoutMs") @{} ($DriverTimeoutMs + 30000)
    $lines = if (Test-Path $lf) { @([IO.File]::ReadAllLines($lf)) } else { @() }
    $rows = foreach ($l in $lines) { $c = $l.Split("`t", 3); [pscustomobject]@{ Ms = [int64]$c[0]; Kind = $c[1]; Text = $c[2] } }
    return @{ Exit = $d.Exit; Rows = @($rows) }
  }
  function Msgs($Run, [string]$Kind) {
    @($Run.Rows | Where-Object { $_.Kind -eq 'MSG' } | ForEach-Object { $_.Text | ConvertFrom-Json | ForEach-Object { $_ } } | Where-Object { $_.kind -eq $Kind })
  }
  $clickFirst = "js (function(){var a=document.querySelectorAll('svg a');for(var i=0;i<a.length;i++){var h=a[i].getAttribute('xlink:href')||a[i].getAttribute('href')||'';if(h.indexOf('draglint://')===0){a[i].dispatchEvent(new MouseEvent('click',{bubbles:true,cancelable:true,view:window}));return;}}})()"
  $hoverFirstRecentre = "js (function(){var a=document.querySelectorAll('svg a');for(var i=0;i<a.length;i++){var h=a[i].getAttribute('xlink:href')||'';if(h.indexOf('draglint://')===0){a[i].dispatchEvent(new MouseEvent('mouseover',{bubbles:true}));break;}}document.querySelector('[data-zoom=recentre]').click();})()"
  $probe = "js (function(){var v=window.dlViewer&&window.dlViewer.state?window.dlViewer.state():null;var d=document.documentElement;window.chrome.webview.postMessage({kind:'probe',state:v,tabs:document.querySelectorAll('#dl-tabs [data-tab]').length,tabsShown:!document.getElementById('dl-tabs')||!document.getElementById('dl-tabs').hidden,scrollX:d.scrollWidth>d.clientWidth,scrollY:d.scrollHeight>d.clientHeight,links:document.querySelectorAll('svg a[*|href^=\'draglint://\']').length});})()"
  $tabs = 'post {"v":1,"kind":"tabs","active":"a","tabs":[{"id":"a","title":"who-writes FName"},{"id":"b","title":"butterfly Load"}]}'
  $clickTabB = "js document.querySelector('#dl-tabs [data-tab=b] .tabt').click()"
  $closeTabB = "js document.querySelector('#dl-tabs [data-close=b]').click()"
  # --- A: the S1 page
  $a = Drive 'A' @("nav $(Url $page.FullName)", 'wait 400', $clickFirst, 'wait 300', $hoverFirstRecentre, 'wait 300',
    $tabs, 'wait 200', $probe, 'wait 200', $clickTabB, 'wait 150', $closeTabB, 'wait 150',
    'size 1400 700', 'wait 400', $probe, 'wait 200', 'size 600 900', 'wait 400', $probe, 'wait 300', 'quit')
  Check 'A: driver ran to quit' ($a.Exit -eq 0) "exit=$($a.Exit)"
  Check 'A: ready arrives (v1)' (@(@(Msgs $a 'ready') | Where-Object { $_.v -eq 1 }).Count -eq 1)
  $open = @(Msgs $a 'open')
  $openOk = ($open.Count -eq 1) -and ($open[0].file -eq $nodes[0].file) -and ($open[0].line -eq $nodes[0].line)
  Check 'A: a row click is exactly one open message with that row''s file + line' $openOk "open=$($open | ConvertTo-Json -Compress)"
  Check 'A: and no draglint:// navigation reached the host' (@($a.Rows | Where-Object { $_.Kind -eq 'INTERCEPT' }).Count -eq 0)
  $rc = @(Msgs $a 'recentre')
  $rcOk = ($rc.Count -eq 1) -and ($rc[0].target -eq $nodes[0].qname) -and ($nodes[0].qname -match '\.') -and ($rc[0].question -eq $nodes[0].recentre.question)
  Check 'A: recentre posts the row''s qualified name and question from nodes[]' $rcOk "recentre=$($rc | ConvertTo-Json -Compress) node0=$($nodes[0] | ConvertTo-Json -Compress)"
  $pr = @(Msgs $a 'probe')
  Check 'A: three probes answered' ($pr.Count -eq 3) "probes=$($pr.Count)"
  if ($pr.Count -eq 3) {
    Check 'A: host tab list draws two tabs' (($pr[0].tabs -eq 2) -and $pr[0].tabsShown) "tabs=$($pr[0].tabs)"
    Check 'A: nodes[] count equals the page''s draglint link count' ($pr[0].links -eq $nodes.Count) "links=$($pr[0].links) nodes=$($nodes.Count)"
    foreach ($i in 1, 2) {
      $s = $pr[$i].state
      # S2: the default fit is Fit width, so a tall chart may scroll DOWN inside the view; the width still fits
      $fits = $s -and $s.atFit -and (($s.bw * $s.k) -le ($s.w + 1)) -and
              ([Math]::Abs(($s.bw * $s.k) - $s.w) -lt 2 -or [Math]::Abs(($s.bh * $s.k) - $s.h) -lt 2 -or $s.k -eq 1)
      # ... unless the label floor stops it (then it scrolls sideways, case F)
      $fits = $fits -or ($s -and $s.atFit -and ([Math]::Abs($s.k - $s.kFloor) -lt 0.001))
      Check "A: resize $i re-fits the chart inside the view" $fits "state=$($s | ConvertTo-Json -Compress)"
      Check "A: resize $i leaves no page scrollbar" ((-not $pr[$i].scrollX) -and (-not $pr[$i].scrollY))
    }
    Check 'A: the two sizes give two different views' ($pr[1].state.w -ne $pr[2].state.w)
  }
  Check 'A: tab click posts tab b' (@(@(Msgs $a 'tab') | Where-Object { $_.id -eq 'b' }).Count -eq 1)
  Check 'A: close click posts close b' (@(@(Msgs $a 'close') | Where-Object { $_.id -eq 'b' }).Count -eq 1)
  # --- B: bridge off = a pre-S1 bundle: the host's NavigationStarting net catches the draglint:// click
  $bRun = Drive 'B' @("nav $(Url $noBridge)", 'wait 400', $clickFirst, 'wait 400', 'quit')
  $icpt = @($bRun.Rows | Where-Object { $_.Kind -eq 'INTERCEPT' })
  Check 'B: bridge off -- no message, the click reaches the host as draglint://' ((@(Msgs $bRun 'open').Count -eq 0) -and ($icpt.Count -eq 1) -and ($icpt[0].Text -match 'line=' + $nodes[0].line)) "intercepts=$($icpt.Count)"
  # --- C: POSITIVE CONTROL -- open post cut: neither message nor navigation; the open check must FAIL here
  $cRun = Drive 'C' @("nav $(Url $cutOpen)", 'wait 400', $clickFirst, 'wait 400', 'quit')
  $cOpen = @(Msgs $cRun 'open')
  $cOk = ($cOpen.Count -eq 1)
  Check 'C: POSITIVE CONTROL -- the open check fails on a page whose open post is cut' (-not $cOk) "open=$($cOpen.Count) intercepts=$(@($cRun.Rows | Where-Object { $_.Kind -eq 'INTERCEPT' }).Count)"
  # --- E/F: G-77 S2 owner rule (Q158-G77-2): Fit width by default with a label floor, the wheel scrolls DOWN,
  # Ctrl+wheel zooms, a Fit whole toggle; horizontal scroll only when the chart is wider than the view at the floor
  $vbm = [regex]::Match($h, 'viewBox="([\d.]+) ([\d.]+) ([\d.]+) ([\d.]+)"')
  $vw = [double]::Parse($vbm.Groups[3].Value, [Globalization.CultureInfo]::InvariantCulture)
  $vh = [double]::Parse($vbm.Groups[4].Value, [Globalization.CultureInfo]::InvariantCulture)
  $inv = [Globalization.CultureInfo]::InvariantCulture
  $tall = Variant 'tall' $vbm.Value ([string]::Format($inv, 'viewBox="0 0 {0} {1}"', $vw, $vw * 6))
  $wide = Variant 'wide' $vbm.Value ([string]::Format($inv, 'viewBox="0 0 {0} {1}"', $vw * 8, $vh))
  $wheel = "js (function(){var v=document.querySelector('.zview');v.dispatchEvent(new WheelEvent('wheel',{deltaY:400,bubbles:true,cancelable:true,clientX:50,clientY:50}));})()"
  $ctrlWheel = "js (function(){var v=document.querySelector('.zview');var r=v.getBoundingClientRect();v.dispatchEvent(new WheelEvent('wheel',{deltaY:-100,ctrlKey:true,bubbles:true,cancelable:true,clientX:r.left+40,clientY:r.top+40}));})()"
  $whole = "js document.querySelector('[data-zoom=whole]').click()"
  $fitW = "js document.querySelector('[data-zoom=fit]').click()"
  $e = Drive 'E' @("nav $(Url $tall)", 'size 900 700', 'wait 500', $probe, 'wait 150', $wheel, 'wait 150', $probe, 'wait 150',
    $ctrlWheel, 'wait 150', $probe, 'wait 150', $whole, 'wait 200', $probe, 'wait 150', $fitW, 'wait 200', $probe, 'wait 200', 'quit')
  $ep = @(Msgs $e 'probe')
  Check 'E: five probes answered' ($ep.Count -eq 5) "probes=$($ep.Count)"
  if ($ep.Count -eq 5) {
    $s0 = $ep[0].state
    Check 'E: opens in Fit width, labels at or above the floor' ($s0 -and ($s0.mode -eq 'width') -and $s0.atFit -and ($s0.fontPx -gt 0) -and
      ($s0.k * $s0.fontPx -ge 11.9) -and ([Math]::Abs($s0.bw * $s0.k - $s0.w) -lt 2 -or $s0.k -eq 1)) "state=$($s0 | ConvertTo-Json -Compress)"
    Check 'E: a tall chart grows DOWN: vertical scroll in the view, none sideways, none on the page' ($s0 -and ($s0.sh -gt $s0.ch + 1) -and
      ($s0.sw -le $s0.cw + 1) -and (-not $ep[0].scrollX) -and (-not $ep[0].scrollY)) "sw=$($s0.sw) cw=$($s0.cw) sh=$($s0.sh) ch=$($s0.ch)"
    Check 'E: the wheel scrolls down and does not zoom' (($ep[1].state.st -gt $s0.st) -and ($ep[1].state.k -eq $s0.k)) "st=$($s0.st)->$($ep[1].state.st) k=$($s0.k)->$($ep[1].state.k)"
    Check 'E: Ctrl+wheel zooms' ($ep[2].state.k -gt $ep[1].state.k) "k=$($ep[1].state.k)->$($ep[2].state.k)"
    $s3 = $ep[3].state
    Check 'E: Fit whole shows the whole chart, nothing to scroll' ($s3 -and ($s3.mode -eq 'whole') -and $s3.atFit -and ($s3.bw * $s3.k -le $s3.w + 1) -and
      ($s3.bh * $s3.k -le $s3.h + 1) -and ($s3.sh -le $s3.ch + 1)) "state=$($s3 | ConvertTo-Json -Compress)"
    Check 'E: Fit width again' (($ep[4].state.mode -eq 'width') -and ([Math]::Abs($ep[4].state.k - $s0.k) -lt 0.001))
  }
  $fRun = Drive 'F' @("nav $(Url $wide)", 'size 900 700', 'wait 500', $probe, 'wait 200', 'quit')
  $fp = @(Msgs $fRun 'probe')
  $fs = if ($fp.Count -eq 1) { $fp[0].state } else { $null }
  Check 'F: a chart wider than the view at the floor stops AT the floor and scrolls sideways (fallback)' ($fs -and ($fs.mode -eq 'width') -and
    ([Math]::Abs($fs.k - $fs.kFloor) -lt 0.001) -and ($fs.sw -gt $fs.cw + 1) -and (-not $fp[0].scrollX)) "state=$($fs | ConvertTo-Json -Compress)"
  # --- D: the largest chart (optional)
  if ($BigDb) {
    $env2 = $askEnv.Clone(); $env2['DRAGLINT_ALLOW_LIVE_DB'] = '1'
    $big = Run $Exe @('ask','architecture','--target',$BigTarget,'--db',$BigDb,'--plain','--out-root',"$work\big") $env2
    $bp = Get-ChildItem "$work\big" -Recurse -Filter index.html | Select-Object -First 1
    Check 'D: architecture bundle written' ($null -ne $bp) "exit=$($big.Exit) err=$($big.Err)"
    if ($bp) {
      # S2: 60 frames of the real navigation -- wheel-sized vertical scroll steps, a Ctrl+wheel-sized zoom every 10th
      $stats = "js (function(){var v=document.querySelector('.zview'),s=v.querySelector('svg'),z=window.dlViewer&&window.dlViewer.zoomAt;var k=0,t0=0,worst=0,last=0;function f(ts){if(k===0){t0=ts;}else{worst=Math.max(worst,ts-last);}last=ts;if(z&&k%10===5){z(k%20===5?1.15:1/1.15,v.clientWidth/2,v.clientHeight/2);}else{v.scrollTop+=60;}k++;if(k<=60){requestAnimationFrame(f);}else{window.chrome.webview.postMessage({kind:'stats',bytes:s.outerHTML.length,avg:(last-t0)/60,worst:worst});}}requestAnimationFrame(f);})()"
      $d = Drive 'D' @("nav $(Url $bp.FullName)", 'size 1200 900', 'wait 400', $probe, 'wait 200', $stats, 'wait 3000', 'quit')
      $dp = @(Msgs $d 'probe')
      $ds = if ($dp.Count -eq 1) { $dp[0].state } else { $null }
      Write-Host ("  [INFO] D shape: viewBox {0} x {1} (w/h {2:N2}); at 1200x900 Fit width k={3:N3} floor={4:N3} font={5}px; view {6}x{7}, content {8}x{9}" -f
        $ds.bw, $ds.bh, ($ds.bw / [Math]::Max(1, $ds.bh)), $ds.k, $ds.kFloor, $ds.fontPx, $ds.cw, $ds.ch, $ds.sw, $ds.sh)
      Check 'D: largest chart opens in Fit width with labels at or above the floor' ($ds -and ($ds.mode -eq 'width') -and ($ds.k -ge $ds.kFloor - 0.001)) "state=$($ds | ConvertTo-Json -Compress)"
      $navStep = $d.Rows | Where-Object { $_.Kind -eq 'STEP' -and $_.Text -like 'nav *' } | Select-Object -First 1
      $navDone = $d.Rows | Where-Object { $_.Kind -eq 'NAVDONE' } | Select-Object -First 1
      $loadMs = if ($navStep -and $navDone) { $navDone.Ms - $navStep.Ms } else { -1 }
      $st = @(Msgs $d 'stats')
      Check 'D: largest chart loads under 2 s' (($loadMs -ge 0) -and ($loadMs -lt 2000)) "load=${loadMs}ms svgBytes=$($st.bytes)"
      Check 'D: 60 pan/zoom frames, worst under 50 ms' (($st.Count -eq 1) -and ($st[0].worst -lt 50)) "avg=$($st.avg) worst=$($st.worst)"
    }
  } else { Write-Host '  [SKIP] D: no -BigDb: largest-chart load / frame timing' -ForegroundColor Yellow }
} finally {
  Get-Process WebViewDriver -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$work*" } | Stop-Process -Force
  # v159 INT-FIN: the WebView2 browser processes (msedgewebview2.exe) outlive the driver and keep writing
  # the user-data folder ($work\udf-<case>) for a moment after it quits -- a delete raced them and the
  # battery's TEMP GROWTH GUARD found draglint_viewer_drv_<guid>\udf-F left behind. Stop the ones whose
  # --user-data-dir is under $work, then delete with a bounded retry.
  $wv = @(Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -and $_.CommandLine.Contains($work) })
  foreach ($q in $wv) { try { Stop-Process -Id $q.ProcessId -Force -ErrorAction Stop } catch { } }
  for ($try = 1; ($try -le 10) -and (Test-Path $work); $try++) {
    try { [IO.Directory]::Delete($work, $true) } catch { Start-Sleep -Milliseconds 500 }
  }
  if (Test-Path $work) { Write-Host "  note: work folder left: $work" }
}
# v160 RACE: the leak is a FAIL, not a note (pre-024a1b305 cleanup: 4 of 4 runs, 2 in parallel, left udf-* behind)
Check 'Z: the work folder is gone after the run (no TEMP leak)' (-not (Test-Path $work)) $work
if ($script:Failed) { Write-Host 'FAIL run_v158_viewer_driver' -ForegroundColor Red; exit 1 }
Write-Host 'PASS run_v158_viewer_driver' -ForegroundColor Green
