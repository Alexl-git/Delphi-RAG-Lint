# v158-VIEWER (G-77 S1): the ask page speaks the host bridge v1 (ready, open, recentre), has back/forward and recentre,
# keeps draglint:// without a host, and meta.json carries "viewer": 1. Static checks on the generated index.html (the WebView2 driver needs WebView2Loader.dll, see G77\QUESTIONS.md).
param([string] $Exe = '',
      [string] $Dot = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe')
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
    $psi = [Diagnostics.ProcessStartInfo]::new($Exe)
    foreach ($a in $ArgList) { $psi.ArgumentList.Add($a) }
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
    $psi.Environment['DRAGLINT_ASK_REPORT'] = "$work\no-such-Ask-Report.ps1"
    $psi.Environment['DRAGLINT_DOT'] = $Dot
    $p = [Diagnostics.Process]::Start($psi)
    $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync(); $p.WaitForExit()
    return @{ Exit = $p.ExitCode; Out = $o.Result; Err = $e.Result }
  }
  $null = Run @('index','--project',$proj,'--db',$db)
  Check 'fixture indexed' (Test-Path $db)
  if (-not (Test-Path $Dot)) { Write-Host "  [FAIL] no dot.exe at $Dot" -ForegroundColor Red; exit 1 }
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
  $meta = [IO.File]::ReadAllText((Join-Path $page.DirectoryName 'meta.json')) | ConvertFrom-Json
  Check 'meta.json viewer = 1' ($meta.viewer -eq 1) "viewer=$($meta.viewer)"
  Check 'old keys survive (question, regenerate)' (($meta.question -eq 'who-writes') -and $meta.regenerate)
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
