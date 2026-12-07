# v158-VIEWER (G-77 S1): the ask page speaks the host bridge v1 (ready, open, recentre), has back/forward and recentre,
# keeps draglint:// without a host, and meta.json carries "viewer": 1 and nodes[] (one per draglint link, with the
# qualified name a recentre posts). Static checks on the generated index.html; the live host checks are in
# run_v158_viewer_driver.ps1. POSITIVE CONTROL: the nodes check is run on a page whose node list is cut and must fail.
# Runs under Windows PowerShell 5.1 and pwsh 7.
param([string] $Exe = '',
      [string] $Dot = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($Ok) {'PASS'} else {'FAIL'}), $Name, $Detail) -ForegroundColor $(if ($Ok) {'Green'} else {'Red'})
  if (-not $Ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$work = Join-Path $env:TEMP ('draglint_viewer_' + [guid]::NewGuid().ToString('N'))
try {
  New-Item -ItemType Directory $work | Out-Null
  Copy-Item "$PSScriptRoot\..\fixtures\compare-verb\*" $work -Recurse
  $proj = "$work\Cmp.dproj"; $db = "$work\cmp.sqlite"
  function Run([string[]]$ArgList) {
    $psi = New-Object Diagnostics.ProcessStartInfo $Exe
    $psi.Arguments = ($ArgList | ForEach-Object { if ($_ -match '[\s"]') { '"' + $_ + '"' } else { $_ } }) -join ' '
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
    $psi.EnvironmentVariables['DRAGLINT_ASK_REPORT'] = "$work\no-such-Ask-Report.ps1"
    $psi.EnvironmentVariables['DRAGLINT_DOT'] = $Dot
    $p = [Diagnostics.Process]::Start($psi)
    $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync(); $p.WaitForExit()
    return @{ Exit = $p.ExitCode; Out = $o.Result; Err = $e.Result }
  }
  $null = Run @('index','--project',$proj,'--db',$db)
  Check 'fixture indexed' (Test-Path $db)
  $Dot = if ($Dot) { $Dot } else { [string](& "$PSScriptRoot\lib\DotExe.ps1") }
  if (-not $Dot -or -not (Test-Path -LiteralPath $Dot)) { Write-Host "[SKIP] Graphviz dot.exe not found (set DRAGLINT_DOT or install Graphviz; tried: $Dot) -- runner skipped" -ForegroundColor Yellow; exit 0 }
  $r = Run @('ask','who-writes','--target','Unit1.TFoo.FName','--project',$proj,'--db',$db,'--plain','--out-root',"$work\out")
  Check 'ask who-writes exits 0' ($r.Exit -eq 0) "exit=$($r.Exit) err=$($r.Err)"
  $page = Get-ChildItem "$work\out" -Recurse -Filter index.html | Select-Object -First 1
  Check 'page written' ($null -ne $page)
  $h = [IO.File]::ReadAllText($page.FullName)
  Check 'POSITIVE CONTROL: page embeds the chart svg and its draglint links' (($h -match '<svg ') -and ($h -match 'draglint://open'))
  Check 'host detection' ($h -match 'window\.chrome && window\.chrome\.webview')
  Check 'bridge message ready (v1)' ($h -match "kind: 'ready'")
  Check 'bridge message open with file + line' ($h -match "kind: 'open'")
  Check 'bridge message recentre' ($h -match "kind: 'recentre'")
  Check 'back and forward buttons' (($h -match 'data-nav="back"') -and ($h -match 'data-nav="forward"'))
  Check 'recentre button' ($h -match 'data-zoom="recentre"')
  Check 'DOC-R1 kept: without a host the click is not cancelled' ($h -match 'DOC-R1')
  $meta = [IO.File]::ReadAllText((Join-Path $page.DirectoryName 'meta.json')) | ConvertFrom-Json | ForEach-Object { $_ }
  Check 'meta.json viewer = 1' ($meta.viewer -eq 1) "viewer=$($meta.viewer)"
  Check 'old keys survive (question, regenerate)' (($meta.question -eq 'who-writes') -and $meta.regenerate)
  # nodes[]: one per draglint link of the page's svg, in order, the same list inline in the page
  function NodesAgree([string]$Html, $Meta) {
    $svg = [regex]::Match($Html, '(?s)<svg .*?</svg>').Value
    $links = [regex]::Matches($svg, 'xlink:href="draglint://').Count
    $inline = [regex]::Match($Html, '(?s)<script type="application/json" id="dl-nodes">(.*?)</script>').Groups[1].Value
    if (-not $inline) { return $false }
    $in = @(@(ConvertFrom-Json $inline | ForEach-Object { $_ }) | ForEach-Object { $_ } | Where-Object { $_ })
    $mn = @($Meta.nodes | Where-Object { $_ })
    return ($links -gt 0) -and ($mn.Count -eq $links) -and ($in.Count -eq $links) -and (($in | ForEach-Object { $_.qname }) -join '|') -eq (($mn | ForEach-Object { $_.qname }) -join '|')
  }
  Check 'meta.json nodes[] = one per svg draglint link, same list inline in the page' (NodesAgree $h $meta) "nodes=$(@($meta.nodes).Count)"
  $cut = [regex]::Replace($h, '(?s)(<script type="application/json" id="dl-nodes">).*?(</script>)', '$1[]$2')
  Check 'POSITIVE CONTROL: the nodes check fails on a page whose node list is cut' (-not (NodesAgree $cut $meta))
  $byQ = @{}; foreach ($n in @($meta.nodes | Where-Object { $_ })) { $byQ[$n.qname] = $n }
  Check 'a routine row resolves to its qualified name and recentres as butterfly' ($byQ['Unit1.TFoo.Load'] -and ($byQ['Unit1.TFoo.Load'].recentre.question -eq 'butterfly') -and ($byQ['Unit1.TFoo.Load'].recentre.target -eq 'Unit1.TFoo.Load') -and ($byQ['Unit1.TFoo.Load'].line -eq 27)) ($meta.nodes | ConvertTo-Json -Compress)
  Check 'the target row (a field, like the chart''s target) keeps the chart''s question' ($byQ['Unit1.TFoo.FName'] -and ($byQ['Unit1.TFoo.FName'].recentre.question -eq 'who-writes'))
  Check 'recentre posts the node''s target, not an SVG title' (($h -match 'n\.recentre\.target') -and ($h -notmatch "querySelector\('title'\); post"))
  Check 'tab strip in the page (host sends tabs; page posts tab / close)' (($h -match 'id="dl-tabs"') -and ($h -match "kind: 'tab'") -and ($h -match "kind: 'close'") -and ($h -match "m.kind === 'tabs'"))
  Check 'fills its host and re-fits on resize (spec 3.4.1)' (($h -match 'html,body\{height:100%;\}') -and ($h -match 'ResizeObserver') -and ($h -match 'fitWindow') -and ($h -match 'xMidYMid meet'))
  $code = ([regex]::Matches($h, '(?s)<(script|style)>.*?</\1>') | ForEach-Object { $_.Value }) -join ''
  Check '7-bit ASCII page script and style' (-not ($code -cmatch '[^\x00-\x7F]'))
  $node = Get-Command node -ErrorAction SilentlyContinue
  if ($node) {
    $m = [regex]::Matches($h, '(?s)<script>(.*?)</script>')
    $js = ($m | ForEach-Object { $_.Groups[1].Value }) -join "`n"
    $f = "$work\page.js"; [IO.File]::WriteAllText($f, $js)
    $o = & { $ErrorActionPreference = 'Continue'; & node --check $f 2>&1 | ForEach-Object { "$_" } }
    Check 'page script parses (node --check)' ($LASTEXITCODE -eq 0) "$o"
  } else { Write-Host '  [SKIP] node not on PATH: script syntax check' -ForegroundColor Yellow }
} finally { if (Test-Path $work) { [IO.Directory]::Delete($work, $true) } }
if ($script:Failed) { Write-Host 'FAIL run_v158_viewer' -ForegroundColor Red; exit 1 }
Write-Host 'PASS run_v158_viewer' -ForegroundColor Green
