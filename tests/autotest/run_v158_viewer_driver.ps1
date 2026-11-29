# v158-VIEWER-DRIVER (G-77 S1): the ask page in a REAL WebView2 host. tests\autotest\webview-driver\WebViewDriver.dpr
# plays the host; this runner asks a fixture chart, runs step files against the bundle and reads the driver's log.
# Asserts (plan S1 acceptance): ready arrives; a row click is exactly ONE open message with that row's file + line and
# no draglint:// navigation; recentre on a row posts that row's QUALIFIED NAME from meta.json nodes[]; the host's tab
# list draws a tab strip whose clicks post tab / close; a host resize re-fits the chart with no scrollbars.
# Controls: a page whose bridge is switched off behaves as a pre-S1 bundle (the host intercepts draglint://), and a
# page whose open post is cut yields neither message -- the open check MUST fail on it (positive control).
# Optional -BigDb: the largest chart (architecture) loads under 2 s and 60 pan/zoom frames stay under 50 ms each.
# Runs under Windows PowerShell 5.1 and pwsh 7. Needs dot.exe, the Delphi compiler (dcc64, built once into the work
# folder) and an x64 WebView2Loader.dll (-Loader; spec 3.3 rule 3).
param([string] $Exe = '',
      [string] $Dot = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe',
      [string] $Loader = '',
      [string] $BigDb = '',
      [string] $BigTarget = 'drag-lint',
      [int] $DriverTimeoutMs = 60000)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $Loader) { $Loader = $env:DRAGLINT_WEBVIEW2_LOADER }
if (-not $Loader) { $Loader = 'C:\Program Files (x86)\Windows Kits\10\Windows Performance Toolkit\WebView2Loader.dll' }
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
foreach ($need in @($Exe, $Dot, $Loader)) {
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
      $fits = $s -and $s.atFit -and (($s.bw * $s.k) -le ($s.w + 1)) -and (($s.bh * $s.k) -le ($s.h + 1)) -and
              ([Math]::Abs(($s.bw * $s.k) - $s.w) -lt 2 -or [Math]::Abs(($s.bh * $s.k) - $s.h) -lt 2 -or $s.k -eq 1)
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
  # --- D: the largest chart (optional)
  if ($BigDb) {
    $env2 = $askEnv.Clone(); $env2['DRAGLINT_ALLOW_LIVE_DB'] = '1'
    $big = Run $Exe @('ask','architecture','--target',$BigTarget,'--db',$BigDb,'--plain','--out-root',"$work\big") $env2
    $bp = Get-ChildItem "$work\big" -Recurse -Filter index.html | Select-Object -First 1
    Check 'D: architecture bundle written' ($null -ne $bp) "exit=$($big.Exit) err=$($big.Err)"
    if ($bp) {
      $stats = "js (function(){var s=document.querySelector('.zview svg');var k=0,t0=0,worst=0,last=0;function f(ts){if(k===0){t0=ts;}else{worst=Math.max(worst,ts-last);}last=ts;s.style.transform='translate('+(k*7)+'px,'+(k*3)+'px) scale('+(0.2+(k%10)*0.05)+')';k++;if(k<=60){requestAnimationFrame(f);}else{window.chrome.webview.postMessage({kind:'stats',bytes:s.outerHTML.length,avg:(last-t0)/60,worst:worst});}}requestAnimationFrame(f);})()"
      $d = Drive 'D' @("nav $(Url $bp.FullName)", 'wait 200', $stats, 'wait 3000', 'quit')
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
  if (Test-Path $work) { try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "  note: work folder left: $work" } }
}
if ($script:Failed) { Write-Host 'FAIL run_v158_viewer_driver' -ForegroundColor Red; exit 1 }
Write-Host 'PASS run_v158_viewer_driver' -ForegroundColor Green
