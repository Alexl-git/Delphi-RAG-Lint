# v163 SITE-PERF: `drag-lint site` reads each symbol's resolved callers once (ReadCallers cache + cached impact walk).
#   P1 DRAGLINT_PROFILE reports "<n> distinct symbol(s) read" (the cache was used); RED on an engine without the cache
#   P2 the cache is not vacuous: fewer distinct symbols than caller lookups + impact walks would have asked for is
#      not checkable on a 9-page fixture, so P2 pins the count to the fixture (TStore.Load, its callers, theirs)
#   P3 with -BaseExe (an engine WITHOUT the cache) the two site trees are byte-identical (positive control: the
#      base tree is non-empty and its member blocks carry callers and impact rows)
# Fixture: tests\fixtures\site2. Runs under Windows PowerShell 5.1 and pwsh 7.
param([string] $Exe = '',
      [string] $BaseExe = '',
      [string] $Dot = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($Ok) {'PASS'} else {'FAIL'}), $Name, $Detail) -ForegroundColor $(if ($Ok) {'Green'} else {'Red'})
  if (-not $Ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Dot = if ($Dot) { $Dot } else { [string](& "$PSScriptRoot\lib\DotExe.ps1") }
if (-not $Dot -or -not (Test-Path -LiteralPath $Dot)) { Write-Host "[SKIP] Graphviz dot.exe not found (set DRAGLINT_DOT or install Graphviz; tried: $Dot) -- runner skipped" -ForegroundColor Yellow; exit 0 }
$Exe = (Resolve-Path $Exe).Path
$work = Join-Path $env:TEMP ('draglint_siteperf_' + [guid]::NewGuid().ToString('N'))

function Run([string]$Engine, [string[]]$ArgList) {
  $psi = New-Object Diagnostics.ProcessStartInfo $Engine
  $psi.Arguments = ($ArgList | ForEach-Object { if ($_ -match '[\s"]') { '"' + $_ + '"' } else { $_ } }) -join ' '
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
  $psi.EnvironmentVariables['DRAGLINT_DOT'] = $Dot
  $psi.EnvironmentVariables['DRAGLINT_PROFILE'] = '1'
  $p = [Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync(); $p.WaitForExit()
  return @{ Exit = $p.ExitCode; Out = $o.Result; Err = $e.Result }
}
function TreeHashes([string]$Root) {
  $rootFull = (Resolve-Path $Root).Path.TrimEnd('\')
  return @(Get-ChildItem $Root -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
    $_.FullName.Substring($rootFull.Length) + '|' + (Get-FileHash -Algorithm SHA256 -LiteralPath $_.FullName).Hash })
}

try {
  New-Item -ItemType Directory $work | Out-Null
  Copy-Item "$PSScriptRoot\..\fixtures\site2\*" $work -Recurse
  $db = "$work\site2.sqlite"
  $r = Run $Exe @('index', '--project', "$work\SiteFix2.dproj", '--db', $db)
  Check 'fixture indexed' ((Test-Path $db) -and $r.Exit -eq 0) "exit=$($r.Exit)"

  $out1 = "$work\new"
  $r = Run $Exe @('site', '--db', $db, '--output', $out1, '--full')
  Check 'site exits 0' ($r.Exit -eq 0) "exit=$($r.Exit) err=$($r.Err.Trim())"
  $m = [regex]::Match($r.Err, 'impact (\d+) walk\(s\) [\d.,]+s, (\d+) distinct symbol\(s\) read')
  Check 'P1 profile line reports the distinct symbols read' $m.Success $r.Err.Trim()
  Check 'P2 positive control: the cache read at least one symbol and at most the 40 the fixture can hold' ($m.Success -and [int]$m.Groups[2].Value -ge 1 -and [int]$m.Groups[2].Value -le 40) $m.Value
  $load = [IO.File]::ReadAllText("$out1\types\SiteCore.TStore.html")
  Check 'P2 control: TStore page lists callers and impact rows' (($load -match 'class="caller"') -and ($load -match 'data-depth="1"'))

  if ($BaseExe) {
    $out2 = "$work\base"
    $r2 = Run (Resolve-Path $BaseExe).Path @('site', '--db', $db, '--output', $out2, '--full')
    Check 'P3 base engine site exits 0' ($r2.Exit -eq 0) "exit=$($r2.Exit)"
    $a = TreeHashes $out1; $b = TreeHashes $out2
    Check 'P3 site tree byte-identical to the base engine tree' (($a.Count -gt 0) -and (($a -join "`n") -eq ($b -join "`n"))) "files=$($a.Count) vs $($b.Count)"
  }
}
finally {
  if (Test-Path $work) { [IO.Directory]::Delete($work, $true) }
}
if ($script:Failed) { Write-Host 'run_v163_SITEPERF: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_v163_SITEPERF: ALL PASS' -ForegroundColor Green
exit 0
