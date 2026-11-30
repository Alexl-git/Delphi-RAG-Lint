#Requires -Version 7.3
<#
  run_fieldrepo_calcgen.ps1 -- FR2-CALC (1.61): `repo gen-calc`, the calc bodies of the repository in ONE volatile region
  of the OnCalcFields handler (macros expanded, dependency order), and `repo gen-handlers` leaving that region alone.

  PART 1  builds and runs tests\fieldrepo\CalcGenTests.dpr (volatile marker, find / replace / convert, the volatile job).
  PART 2  gen-calc on tests\fixtures\fieldrepo\calcgen (TFDMemTable; the DFM lists GROSS, VAT, TOTAL = the reverse of
          the dependency order):
    K0  control: the untouched fixture compiles and runs without calculated values
    K1  dry run: one change, # plan line, nothing written; K2 --apply: written, a backup, ONE volatile region, the bodies
        in dependency order TOTAL, VAT, GROSS
    K3  FORM COMPILE: the generated unit compiles (dcc64) and runs with the right values (wrong order = gross=0)
    K4  a second run writes nothing; K5 a hand edit inside the region is overwritten and counted, hand code after the
        region survives, the unit still compiles and runs
    K6  a cycle refuses the dataset and names it (exit 1), nothing written
    K7  a hashed region of gen-handlers is converted to volatile; K8 gen-handlers then SKIPS the handler (no second
        region); control: before, gen-handlers wrote its hashed region
    K9  --select: the plan line and an id write; another plan = exit 1, unchanged; no plan line = exit 2
    K10 --json; K11 usage (no --dfm = exit 2, a missing repository = exit 1); K12 an unassigned OnCalcFields is
        skipped, never created
  A missing toolchain or exe is a FAIL, never a skip.
  Run: pwsh -File tests\autotest\run_fieldrepo_calcgen.ps1 [-Exe <drag-lint.exe>] [-SkipUnit] [-SkipCompile]
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$SkipUnit, [switch]$SkipCompile)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$ErrorActionPreference = 'Continue'
$script:pass = 0
$script:fail = 0
function Check($n, $ok, $d = '') {
  if ($ok) { $script:pass++; Write-Host "[PASS] $n" -ForegroundColor Green } else { $script:fail++; Write-Host "[FAIL] $n $d" -ForegroundColor Red }
}
Write-Host '== repo gen-calc ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-repo-calcgen-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function WriteText($f, $t) { [IO.File]::WriteAllText($f, $t, $ansi) }
function Hash($f) { (Get-FileHash -LiteralPath $f).Hash }
function Edit($f, $from, $to) {
  $t = ReadText $f
  if (-not $t.Contains($from)) { throw "Edit: '$from' is not in $f" }
  WriteText $f ($t.Replace($from, $to))
}
function FieldRow($name, $kind = '', $body = @()) {
  $l = @("[DL_FIELDS_INFO LINES|$name]", 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false')
  if ($kind) { $l += "FIELD_KIND=$kind" }
  $l += @('PRIMARY_KEY=false', 'CUSTOM_TYPE=false', "ISCALCULATED=$(if ($kind -eq '2') { 'true' } else { 'false' })", 'ISLOOKUP=false', 'ISENUM=false')
  if ($body.Count) { $l += 'CALC_BODY:'; $l += @($body | ForEach-Object { " |$_" }) }
  return $l + ''
}
# a repository made through the product's own text format; $vat = the body of VAT
function NewRepo($name, $vat = '{{VAT}}.AsFloat := {{TOTAL}}.AsFloat * 0.2;') {
  $empty = Join-Path $work "$name.empty.dlrepo"
  $bk = Join-Path $work "$name.txt"
  $null = Run @('repo', 'init', '--repo', $empty)
  $null = Run @('repo', 'backup', '--repo', $empty, '--output', $bk)
  $fields = @((FieldRow 'GROSS' '2' @('{{GROSS}}.AsFloat := {{TOTAL}}.AsFloat + {{VAT}}.AsFloat;')), (FieldRow 'ID'), (FieldRow 'PRICE'), (FieldRow 'QTY'),
    (FieldRow 'TOTAL' '2' @('if {{QTY}}.IsNull or {{PRICE}}.IsNull then', '  {{TOTAL}}.Clear', 'else', '  {{TOTAL}}.AsFloat := {{QTY}}.AsInteger * {{PRICE}}.AsFloat;')),
    (FieldRow 'VAT' '2' @($vat)))
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $fields | ForEach-Object { $_ }; "#end DL_FIELDS_INFO $($fields.Count)" }
    elseif ($l -match '^#end DL_META (\d+)$') { '[DL_META schema_read_at_utc]', 'META_VALUE=2026-11-30T00:00:00Z', '', "#end DL_META $([int]$Matches[1] + 1)" }
    else { $l }
  }
  $txt = ($out -join "`n") + "`n"
  $m = [regex]::Match($txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)')
  if ($m.Success) { $txt = $txt.Replace($m.Value, $m.Groups[2].Value + $m.Groups[1].Value) }
  [IO.File]::WriteAllText($bk, $txt)
  $rp = Join-Path $work "$name.dlrepo"
  $r = Run @('repo', 'restore', '--repo', $rp, '--in', $bk)
  if ($r.Code -ne 0) { throw "restore of $name failed: $($r.Out)" }
  return $rp
}
# LANE-RULES 3: never a 4th dcc on the machine; one bounded wait (10 min), then a FAIL, never a start anyway
function WaitDccSlot {
  for ($i = 0; $i -lt 10; $i++) {
    if (@(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count -lt 3) { return $true }
    Start-Sleep -Seconds 60
  }
  return $false
}
function Compile($dir, $dpr, $dcc) {
  if (-not (WaitDccSlot)) { $script:compileLog = '3 dcc busy for 10 minutes'; return $false }
  $cb = Join-Path $dir "c_$dcc.bat"
  $clog = Join-Path $dir "c_$dcc.log"
  [IO.Directory]::CreateDirectory((Join-Path $dir "o_$dcc")) | Out-Null
  Set-Content -LiteralPath $cb -Encoding Ascii -Value @('@echo off', "call `"$rsvars`"", "cd /D `"$dir`"",
    "$dcc -B -NUo_$dcc -Eo_$dcc -NSSystem;Winapi;System.Win;Data;FireDAC $dpr", 'echo BUILD_EXITCODE=%errorlevel%')
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cb + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
  $t = Get-Content -LiteralPath $clog -Raw
  $script:compileLog = ($t -split "`n" | Where-Object { $_ -match 'Error|Fatal' } | Select-Object -First 5) -join ' '
  return ($t -match 'BUILD_EXITCODE=0') -and ($t -notmatch 'Error: [EF]\d+')
}
function ProbeOut($dir) {
  if (-not (Compile $dir 'CalcProbe.dpr' 'dcc64')) { return "NOT COMPILED $script:compileLog" }
  return ((& { $ErrorActionPreference = 'Continue'; & (Join-Path $dir 'o_dcc64\CalcProbe.exe') 2>&1 | ForEach-Object { "$_" } } | ForEach-Object { "$_" }) -join '|')
}
$fixDir = Join-Path $Repo 'tests\fixtures\fieldrepo\calcgen'
function NewForm($name) {
  $d = Join-Path $work $name
  [IO.Directory]::CreateDirectory($d) | Out-Null
  foreach ($f in 'uCalc.pas', 'uCalc.dfm', 'CalcProbe.dpr') { [IO.File]::Copy((Join-Path $fixDir $f), (Join-Path $d $f), $true) }
  return $d
}
function Gen($d, $rp, [string[]]$more) { Run (@('repo', 'gen-calc', '--repo', $rp, '--dfm', (Join-Path $d 'uCalc.dfm')) + $more) }
function Regions($t) { [regex]::Matches($t, "(?m)^ *\{\`$REGION 'DLFR memLines\.OnCalcFields[ ']").Count }
function Backups($d) { @(Get-ChildItem -LiteralPath $d -Filter 'uCalc.pas*' | Where-Object { $_.Name -ne 'uCalc.pas' }).Count }
$want = 'total=7.5 vat=1.5 gross=9 calls=TRUE'
try {
  if (-not (Test-Path -LiteralPath $rsvars)) { throw 'rsvars.bat not found (no Delphi toolchain)' }
  # ---- part 1 ----
  if (-not $SkipUnit) {
    if (-not (WaitDccSlot)) { throw '3 dcc busy for 10 minutes' }
    $bat = Join-Path $Repo 'build\_build_fieldrepo_calcgen_tests_local.bat'
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $work + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    Check 'U0 the unit tests build' (($bl -match 'BUILD_EXITCODE=0') -and ($bl -notmatch 'Error: [EF]\d+')) $blog
    $u = (& { $ErrorActionPreference = 'Continue'; & (Join-Path $work 'CalcGenTests.exe') 2>&1 | ForEach-Object { "$_" } } | ForEach-Object { "$_" })
    $uc = $LASTEXITCODE
    $u | Where-Object { $_ -match '^FAIL' } | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    $sum = ($u | Where-Object { $_ -match '^Summary: ' } | Select-Object -Last 1)
    Check "U1 unit tests ($sum)" (($uc -eq 0) -and ($sum -match 'pass=[1-9]\d* fail=0$')) $sum
  }
  # ---- part 2 ----
  $x = NewRepo 'x'
  $d = NewForm 'form'
  $pas = Join-Path $d 'uCalc.pas'
  $old = ReadText $pas
  if (-not $SkipCompile) {
    $got = ProbeOut $d
    Check 'K0 control: the untouched fixture compiles and runs without calculated values' ($got -ceq 'total= vat= gross= calls=TRUE') $got
  }
  $r = Gen $d $x @()
  Check 'K1 dry run: one change, the plan line, nothing written, exit 0' (($r.Code -eq 0) -and ($r.Out -match '(?m)^# plan [0-9a-f]{16}$') -and
    ($r.Out -match '(?m)^\[1\] insert memLines\.OnCalcFields \(TdmCalc\.memLinesCalcFields\)$') -and ($r.Out -match 'dry run') -and ((ReadText $pas) -ceq $old)) $r.Out
  $r = Gen $d $x @('--apply')
  $new = ReadText $pas
  Check 'K2a --apply writes the unit and a backup' (($r.Code -eq 0) -and ($r.Out -match 'written .*uCalc\.pas') -and ($new -cne $old) -and ((Backups $d) -eq 1)) $r.Out
  Check 'K2b ONE region, volatile, no hash' (((Regions $new) -eq 1) -and $new.Contains("{`$REGION 'DLFR memLines.OnCalcFields volatile'}") -and ($new -notmatch 'hash=')) $new
  $iT = $new.IndexOf('begin // TOTAL'); $iV = $new.IndexOf('begin // VAT'); $iG = $new.IndexOf('begin // GROSS')
  Check 'K2c the bodies in dependency order TOTAL, VAT, GROSS (the DFM says GROSS, VAT, TOTAL)' (($iT -gt 0) -and ($iT -lt $iV) -and ($iV -lt $iG)) "$iT $iV $iG"
  Check 'K2d macros expanded to the field components' ($new.Contains('memLinesGROSS.AsFloat := memLinesTOTAL.AsFloat + memLinesVAT.AsFloat;') -and ($new -notmatch '\{\{'))
  Check 'K2e the hand code before the region is kept' ($new.Contains("begin`r`n  Inc(Calls);`r`n  {`$REGION"))
  Check 'K2f 7-bit ASCII, CRLF only' ((@([IO.File]::ReadAllBytes($pas) | Where-Object { $_ -gt 127 }).Count -eq 0) -and ($new.Replace("`r`n", '') -notmatch "[\r\n]"))
  if (-not $SkipCompile) {
    $got = ProbeOut $d
    Check 'K3 FORM COMPILE: the generated handler compiles (dcc64) and computes in dependency order' ($got -ceq $want) $got
  }
  $h = Hash $pas
  $r = Gen $d $x @('--apply')
  Check 'K4 a second run writes nothing' (($r.Code -eq 0) -and ($r.Out -match '0 changes, 1 unchanged') -and ($r.Out -match 'written 0') -and ((Hash $pas) -eq $h)) $r.Out
  # K5: a hand edit inside, hand code after the region
  Edit $pas "  {`$ENDREGION 'DLFR memLines.OnCalcFields'}`r`nend;" "  {`$ENDREGION 'DLFR memLines.OnCalcFields'}`r`n  if memLinesGROSS.AsFloat > 100 then`r`n    memLinesGROSS.AsFloat := 100;`r`nend;"
  Edit $pas '* 0.2;' '* 0.3; // mine'
  $r = Gen $d $x @('--apply')
  $after = ReadText $pas
  Check 'K5a the hand edit inside is overwritten and counted' (($r.Code -eq 0) -and ($r.Out -match '\[1\] update memLines\.OnCalcFields') -and
    ($r.Out -match 'volatile: 1 hand-edited lines replaced') -and (-not $after.Contains('// mine')) -and $after.Contains('* 0.2;')) $r.Out
  Check 'K5b the hand code after the region survives' ($after.Contains("{`$ENDREGION 'DLFR memLines.OnCalcFields'}`r`n  if memLinesGROSS.AsFloat > 100 then`r`n    memLinesGROSS.AsFloat := 100;`r`nend;"))
  if (-not $SkipCompile) {
    $got = ProbeOut $d
    Check 'K5c ... and the unit still compiles and runs' ($got -ceq $want) $got
  }
  # K6: a cycle
  $cyc = NewRepo 'cyc' '{{VAT}}.AsFloat := {{GROSS}}.AsFloat * 0.2;'
  $c = NewForm 'cycle'
  $cpas = Join-Path $c 'uCalc.pas'
  $h = Hash $cpas
  $r = Gen $c $cyc @('--apply')
  Check 'K6 a cycle refuses the dataset and names it (exit 1), nothing written' (($r.Code -eq 1) -and
    ($r.Out -match 'REFUSED memLines\.OnCalcFields .*calc cycle (GROSS -> VAT -> GROSS|VAT -> GROSS -> VAT)') -and ((Hash $cpas) -eq $h)) $r.Out
  # K7 / K8: gen-handlers first (hashed), then gen-calc
  $k = NewForm 'convert'
  $kpas = Join-Path $k 'uCalc.pas'
  $r = Run @('repo', 'gen-handlers', '--repo', $x, '--dfm', (Join-Path $k 'uCalc.dfm'), '--apply')
  $hashed = ReadText $kpas
  Check 'K7a control: gen-handlers writes its HASHED region where there is none' (($r.Out -match 'inserted memLines\.OnCalcFields') -and
    ($hashed -match "\{\`$REGION 'DLFR memLines\.OnCalcFields hash=[0-9a-f]{16}'\}")) $r.Out
  $r = Gen $k $x @('--apply')
  $conv = ReadText $kpas
  Check 'K7b gen-calc converts it to volatile (reported)' (($r.Code -eq 0) -and ($r.Out -match '\[1\] update memLines\.OnCalcFields') -and
    ($r.Out -match 'note: converted: the hashed region is volatile now') -and ((Regions $conv) -eq 1) -and $conv.Contains("memLines.OnCalcFields volatile'}") -and ($conv -notmatch 'hash=')) $r.Out
  $h = Hash $kpas
  $r = Run @('repo', 'gen-handlers', '--repo', $x, '--dfm', (Join-Path $k 'uCalc.dfm'), '--apply')
  Check 'K8 gen-handlers SKIPS a handler with a volatile region: no second region, file untouched' (($r.Code -eq 0) -and
    ($r.Out -match 'skipped memLines\.OnCalcFields .*volatile') -and ((Hash $kpas) -eq $h)) $r.Out
  # K9: --select
  $s = NewForm 'select'
  $spas = Join-Path $s 'uCalc.pas'
  $r = Gen $s $x @()
  $plan = [regex]::Match($r.Out, '(?m)^# plan ([0-9a-f]{16})$').Groups[1].Value
  $sel = Join-Path $work 'sel.txt'
  [IO.File]::WriteAllText($sel, "# plan 0000000000000000`r`n1`r`n")
  $h = Hash $spas
  $r = Gen $s $x @('--select', $sel)
  Check 'K9a a selection of another plan: exit 1, nothing written' (($r.Code -eq 1) -and ($r.Out -match 'make the selection from a new dry run') -and ((Hash $spas) -eq $h)) $r.Out
  [IO.File]::WriteAllText($sel, "1`r`n")
  $r = Gen $s $x @('--select', $sel)
  Check 'K9b a selection without the plan line: exit 2, nothing written' (($r.Code -eq 2) -and ((Hash $spas) -eq $h)) $r.Out
  [IO.File]::WriteAllText($sel, "# plan $plan`r`n1`r`n")
  $r = Gen $s $x @('--select', $sel, '--dry-run')
  Check 'K9c --dry-run wins over --select' (($r.Code -eq 0) -and ((Hash $spas) -eq $h)) $r.Out
  $r = Gen $s $x @('--select', $sel)
  Check 'K9d the plan line and id 1 write the region' (($r.Code -eq 0) -and ($r.Out -match 'applied 1, written 1') -and ((Regions (ReadText $spas)) -eq 1)) $r.Out
  # K10: json
  $j = NewForm 'json'
  $r = Gen $j $x @('--json')
  $o = $null
  try { $o = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'K10 --json: verb, plan, one change, mode dry-run, one inserted region' (($r.Code -eq 0) -and ($null -ne $o) -and ($o.verb -eq 'gen-calc') -and ($o.plan -match '^[0-9a-f]{16}$') -and
    ($o.changes -eq 1) -and ($o.mode -eq 'dry-run') -and ($o.regions[0].state -eq 'inserted') -and ($o.regions[0].id -eq 1) -and ($o.written -eq $false)) $r.Out
  # K11: usage
  $r = Run @('repo', 'gen-calc', '--repo', $x)
  Check 'K11a no --dfm: exit 2' (($r.Code -eq 2) -and ($r.Out -match '--dfm')) $r.Out
  $r = Gen $j (Join-Path $work 'nope.dlrepo') @()
  Check 'K11b a repository that does not exist: exit 1' (($r.Code -eq 1) -and ($r.Out -match 'does not exist')) $r.Out
  # K12: no OnCalcFields assigned
  $n = NewForm 'unassigned'
  Edit (Join-Path $n 'uCalc.dfm') "    OnCalcFields = memLinesCalcFields`r`n" ''
  $h = Hash (Join-Path $n 'uCalc.pas')
  $r = Gen $n $x @('--apply')
  Check 'K12 an unassigned OnCalcFields is skipped and named, never created' (($r.Code -eq 0) -and ($r.Out -match 'skipped memLines\.OnCalcFields .*assigns no OnCalcFields') -and
    ((Hash (Join-Path $n 'uCalc.pas')) -eq $h)) $r.Out
}
catch {
  Check 'runner' $false $_.Exception.Message
}
finally {
  try { [IO.Directory]::Delete($work, $true) } catch { }
}
Write-Host "Summary: pass=$($script:pass) fail=$($script:fail)"
if ($script:fail -gt 0) { exit 1 }
exit 0
