<#
  run_cyclefix_reindex_fail_scratch.ps1 -- 1.67 FIXWAVE F7: a `cycles --fix --apply` whose re-index FAILS must not
  leave its scratch (<TEMP>\draglint_cyclefix_<pid> and <pid>_build) behind.

  THE DEFECT. VerifyAfterCore cited the failed re-index's reindex.log (CiteScratch), and a cited file keeps the
  scratch at exit (E18 F5): every failed re-index left two folders in TEMP (the 1.68 DTEST4E tester left ~40).
  THE FIX. The reason quotes the tail of the log inline ("(log: ...)"), so nothing is cited and the scratch is deleted.

  CHECKS
    A  re-index fails (DRAGLINT_MANIFEST names an unparsable file; the child refuses to write): exit 1, the reason
       says the re-index failed and quotes the log, and NEITHER scratch folder exists afterwards
    B  CONTROL (capable of failing): the same run with DRAGLINT_CYCLEFIX_KEEP_SCRATCH=1 leaves both folders, so the
       detector looks where the engine writes
    C  CONTROL: a run whose re-index succeeds also leaves nothing and exits 0

  Run: pwsh -File tests\autotest\run_cyclefix_reindex_fail_scratch.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$WorkDir = '')
if (-not $Exe) { $Exe = $(if (Test-Path -LiteralPath "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe") { "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" } else { "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }) }
if (-not $WorkDir) { $WorkDir = Join-Path $env:TEMP "dl-reindexfail-$PID" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("  [{0}] {1}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' })
  if (-not $ok) { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $Exe = Get-HermeticEngine $Exe
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

function New-Case([string]$Tag) {
  $d = Join-Path $WorkDir $Tag
  New-Item -ItemType Directory -Force $d | Out-Null
  Get-ChildItem (Join-Path $Repo 'circular-demo') -File | Where-Object { $_.Extension -in '.pas', '.dpr', '.dproj' } |
    ForEach-Object { Copy-Item $_.FullName (Join-Path $d $_.Name) -Force }
  $db = Join-Path $WorkDir "$Tag.sqlite"
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $d 'CircularDemo.dproj') --db $db --quiet *> (Join-Path $WorkDir "index-$Tag.log") }
  return @{ Dir = $d; Db = $db; Token = "fx$($PID)$Tag" }
}
function Run-Apply($Case, [hashtable]$Env) {
  $Env['DRAGLINT_TEST_SCRATCH_PID'] = $Case.Token   # names the scratch folders after THIS case, so a parallel run is never counted
  foreach ($k in $Env.Keys) { Set-Item "Env:$k" $Env[$k] }
  try {
    $out = (& { $ErrorActionPreference = 'Continue'; & $Exe cycles --fix --build-timeout 1800 --project (Join-Path $Case.Dir 'CircularDemo.dproj') --db $Case.Db --cycle 1 `
      --library-db none --format json --apply 2>&1 } | Out-String)
    $code = $LASTEXITCODE
  } finally { foreach ($k in $Env.Keys) { Remove-Item "Env:$k" -ErrorAction SilentlyContinue } }
  return @{ Exit = $code; Out = $out }
}
function Get-Scratch($Case) { @(Get-ChildItem -LiteralPath $env:TEMP -Directory -Filter "draglint_cyclefix_$($Case.Token)*" -ErrorAction SilentlyContinue) }

New-Item -ItemType Directory -Force $WorkDir | Out-Null
$leftovers = @()
try {
  $bad = Join-Path $WorkDir 'bad-manifest.json'
  [IO.File]::WriteAllText($bad, '{bad', [Text.Encoding]::ASCII)

  $a = New-Case 'a'
  $r = Run-Apply $a @{ DRAGLINT_MANIFEST = $bad }
  $left = Get-Scratch $a; $leftovers += $left
  Check 'A the failed re-index exits 1 and says so, quoting the log' ($r.Exit -eq 1 -and $r.Out -match 're-index failed|index exited' -and $r.Out -match '\(log: ') ("exit $($r.Exit) " + $r.Out.Substring(0, [Math]::Min(600, $r.Out.Length)))
  Check 'A the failed re-index leaves no draglint_cyclefix_* scratch' ($left.Count -eq 0) (($left | ForEach-Object FullName) -join ', ')

  $b = New-Case 'b'
  $r = Run-Apply $b @{ DRAGLINT_MANIFEST = $bad; DRAGLINT_CYCLEFIX_KEEP_SCRATCH = '1' }
  $left = Get-Scratch $b; $leftovers += $left
  Check 'B CONTROL: KEEP_SCRATCH=1 keeps the scratch (the detector sees what the engine writes)' ($left.Count -ge 1) "exit $($r.Exit)"

  $c = New-Case 'c'
  $r = Run-Apply $c @{}
  $left = Get-Scratch $c; $leftovers += $left
  Check 'C CONTROL: a successful re-index exits 0 and leaves no scratch' ($r.Exit -eq 0 -and $left.Count -eq 0) ("exit $($r.Exit) left=" + (($left | ForEach-Object FullName) -join ', '))
} finally {
  foreach ($d in @($leftovers)) { try { [IO.Directory]::Delete($d.FullName, $true) } catch { $null = $_ } }
  if (Test-Path -LiteralPath $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { $null = $_ } }
}
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green; exit 0