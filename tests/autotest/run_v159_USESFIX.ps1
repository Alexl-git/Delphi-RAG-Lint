<#
  run_v159_USESFIX.ps1 -- v159 USESFIX: uses-fix verifies a move when --project is a RELATIVE path.

  Defect (docs\INBOX-uses-fix-verify-f2613-unit-not-found.md): run from the project folder as
  `uses-fix Orders.pas --project Shop.dproj ...`, the AppMain move was declined with
  `move did not verify: new compile error F2613|12|Unit 'AppMain' not found.` although the same
  move builds. The verify compile runs dcc after `cd /d <cfg dir>`, so a relative project path
  resolved its search folders against the wrong directory: the project folder (where AppMain.pas
  lives) never reached -U, and the shadow copy of Orders.pas could not see its sibling.

  Every case works on its own COPY of tests\cyclefix\shop and runs uses-fix FROM that copy with
  relative paths (unit, --project and --db):
    R  AppMain in the interface uses, used only by the implementation
       -> dry run prints MOVED, no skip; --apply writes it; the copy BUILDS with dcc64 and RUNS.
    N  NEGATIVE control (relative paths too): the interface needs AppMain -> still skipped with
       `move did not verify` and the compiler's E2003, Orders.pas byte-identical. Proves the
       verify really compiles on the relative path instead of passing on nothing.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v159-usesfix-$PID"
)
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'; $script:Failed = $false; $script:Pass = 0; $script:Fail = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if ($ok) { $script:Pass++ } else { $script:Fail++; $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$RsVars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
if (-not (Test-Path $RsVars)) { Write-Host "FATAL: rsvars.bat not found: $RsVars" -ForegroundColor Red; exit 2 }
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
$Shop = (Resolve-Path "$PSScriptRoot\..\cyclefix\shop").Path
$Ascii = [Text.Encoding]::ASCII

# Runs the engine with the CASE folder as the current directory -- the relative-path shape.
function Run([string]$Cwd, [string[]]$a) {
  Push-Location $Cwd
  try { $o = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String; $rc = $LASTEXITCODE } finally { Pop-Location }
  return @{ Out = $o; Rc = $rc }
}
function Hash([string]$p) { (Get-FileHash $p -Algorithm SHA256).Hash }

function OrdersText([string[]]$IntfUses, [string]$Decl = 'procedure TakeOrders;', [string]$EndLine = 'end;') {
  $l = @('unit Orders;', '', 'interface', '') + $IntfUses + @('', $Decl, '', 'implementation', '', 'uses', '  System.SysUtils;', '',
         'procedure TakeOrders;', 'begin', '  Inc(AppMainForm.OrderCount, 3);',
         "  AppMainForm.Note('orders taken: ' + IntToStr(AppMainForm.OrderCount));", $EndLine, '', 'end.')
  return (($l -join "`r`n") + "`r`n")
}
function NewCase([string]$Id, [string[]]$IntfUses) {
  $d = Join-Path $WorkDir $Id
  Copy-Item $Shop $d -Recurse
  [IO.File]::WriteAllText((Join-Path $d 'Orders.pas'), (OrdersText $IntfUses), $Ascii)
  New-Item -ItemType Directory (Join-Path $d '_D-RAG') -Force | Out-Null
  $null = Run $d @('index', '--project', 'Shop.dproj', '--db', '_D-RAG\Shop.sqlite', '--library-db', 'none')
  return @{ Dir = $d; Unit = (Join-Path $d 'Orders.pas') }
}
function UsesFix($c, [switch]$Apply) {
  $a = @('uses-fix', 'Orders.pas', '--project', 'Shop.dproj', '--db', '_D-RAG\Shop.sqlite', '--platform', 'win64', '--format', 'text')
  if ($Apply) { $a += '--apply' }
  return Run $c.Dir $a
}
function BuildAndRun($c) {
  $out = Join-Path $c.Dir 'out'; New-Item -ItemType Directory $out -Force | Out-Null
  $log = Join-Path $c.Dir 'dcc.log'
  $cmd = "call `"$RsVars`" && cd /d `"$($c.Dir)`" && dcc64 -B -Q -NSSystem -E`"$out`" -NU`"$out`" Shop.dpr > `"$log`" 2>&1"
  $p = Start-Process cmd.exe -ArgumentList '/c', "`"$cmd`"" -Wait -PassThru -WindowStyle Hidden; $null = $p.Handle
  $exe = Join-Path $out 'Shop.exe'
  $ran = ''
  if (($p.ExitCode -eq 0) -and (Test-Path $exe)) { $ran = (& { $ErrorActionPreference = 'Continue'; & $exe 2>&1 | ForEach-Object { "$_" } } | Out-String) }
  return @{ Rc = $p.ExitCode; Built = (Test-Path $exe); Ran = $ran; Log = $log }
}

# R -- the INBOX shape: relative paths, run from the project folder.
$c = NewCase 'R' @('uses', '  System.Classes, AppMain;')
$dry = UsesFix $c
Check 'R: dry run MOVES AppMain (relative --project)' ($dry.Out -match '(?m)^\s+MOVED\s+AppMain\s+interface -> implementation') ("got: " + $dry.Out.Trim())
Check 'R: no F2613 / skip line for AppMain' (($dry.Out -notmatch '(?m)^\s+skip\s+AppMain') -and ($dry.Out -notmatch 'F2613'))
$ap = UsesFix $c -Apply
Check 'R: --apply reports 1 move' ($ap.Out -match 'APPLIED 1 move\(s\)') ("got: " + $ap.Out.Trim())
$txt = [IO.File]::ReadAllText($c.Unit)
$impl = $txt.Substring($txt.IndexOf("`r`nimplementation"))
Check 'R: AppMain is in the implementation uses' ($impl -match '(?m)^\s*AppMain,\s+\{ drag-lint: moved here \}')
$b = BuildAndRun $c
Check 'R: the copy BUILDS with dcc64 (Shop.exe written)' ($b.Built -and ($b.Rc -eq 0)) "rc=$($b.Rc) log=$($b.Log)"
Check 'R: the built Shop.exe runs' ($b.Ran -match 'orders taken: 3') "got: $($b.Ran.Trim())"

# N -- positive control: on the relative path the compiler still has the last word.
$c = NewCase 'N' @('uses', '  AppMain;')
[IO.File]::WriteAllText($c.Unit, (OrdersText @('uses', '  AppMain;') 'procedure TakeOrders; function Main: TAppMain;' 'end; function Main: TAppMain; begin Result:= AppMainForm; end;'), $Ascii)
$h0 = Hash $c.Unit
$neg = UsesFix $c -Apply
Check 'N: the move is skipped' (($neg.Out -match '(?m)^\s+skip\s+AppMain') -and ($neg.Out -notmatch 'MOVED')) ("got: " + $neg.Out.Trim())
Check 'N: the reason is the verify, with the compiler E2003 (not F2613)' ($neg.Out -match 'skip\s+AppMain\s+\(move did not verify: .*E2003') ("got: " + $neg.Out.Trim())
Check 'N: --apply left Orders.pas byte-identical' ((Hash $c.Unit) -eq $h0)

Write-Host ("run_v159_USESFIX: {0} passed, {1} failed" -f $script:Pass, $script:Fail)
if ($script:Failed) { exit 1 } else { exit 0 }
} finally { Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
