<#
  run_cyclefix_r1.ps1 -- E18 Task 5: recipe R1, routine-call inversion, in `cycles --plan`.

  An implementation-only cycle none of whose edges can MOVE is cut on an edge that is exactly
  one routine whose signature types all live outside the cycle: the consumer calls it through a
  procedural variable `<Routine>Ptr` of type `T<Routine>Ptr = function(<signature verbatim>)`,
  declared in a leaf and assigned in the declaring unit's initialization section.

  (a) circular-demo copy, cycle 3: Step 4 equals tests\fixtures\cyclefix\oracle\demo-plan-r1.txt
      (blank and comment lines ignored; @@ROOT@@ = the copy); the plan is mechanical (plan dump);
      tools\follow-cycle-plan.ps1 applies it (exit 0); re-indexed, `cycles` prints 2 groups
      ([4 units], [2 units]) -- the plan's own prediction. The leaf is the EXISTING
      DemoBlueprint.Interfaces (J2: both ends use it in their interface; it declares the result type).
  (b) tests\fixtures\cyclefix\initorder: DemoBlueprint's initialization calls Show, which makes the
      call -- `refused: init-order`. POSITIVE CONTROL: the same copy without the `Show` line in the
      initialization section is cut by R1 -- so the refusal comes from the initialization text.
  (c) tests\fixtures\cyclefix\sigincycle: the routine returns a class of the cycle --
      `refused: signature-in-cycle` naming it.
  (d) tests\fixtures\cyclefix\r1extend: a System-types-only signature (no J2 leaf) and an EXISTING
      R1Title.Untangle: it is EXTENDED (insert after its last interface declaration, no repeated
      `type`, System.SysUtils merged into a new interface uses clause); followed + re-indexed, no
      cycle remains.
  (e) that leaf already declaring a DIFFERENT `TR1TitleOfPtr`: since W6 C2 the pointer is named `TR1TitleOfPtr2` (was `refused: duplicate-identifier`).
  (f) r1extend without R1Title.Untangle: the leaf is CREATED and registered; followed + re-indexed,
      no cycle remains.
  Fix round 1 (each refusal check was RED with its refusal disabled):
  (g) tests\fixtures\cyclefix\r1stdcall: the pointer type carries `stdcall;`.
  (h) `overload;` on a single routine is a neutral directive: still mechanical, nothing carried.
  (i) `cdecl; varargs;` -- `refused: unsupported-directive`.
  (j) a second, unit-qualified call `R1Title.R1TitleOf(...)`: since W6 C7 it is redirected to the pointer (was `refused: qualified-ref`).
  (k) a second overload in R1Title -- `refused: overloaded-routine` (the index binds an overload's
      call by name; the pointer type could mirror the wrong signature -- E2010 seen).
  Fix round 2 (RED on the round-1 engine / with the refusal disabled):
  (l) tests\fixtures\cyclefix\r1stillused: TR1Form calls its INHERITED class method R1Note. Round 2 refused
      this as edge-still-used (the planner bound the bare name to R1Title.R1Note); since C3 (2026-10-25)
      the inherited member wins and the edge is cut.
  (n) W6 C7: `export; stdcall;` is mechanical (export / local / near / far are neutral, stdcall carried); control: an unknown directive refuses.
  (o) `R1Title.R1TitleCount` -- any name qualified by the declaring unit refuses `qualified-ref`.
  (p) `TR1Local.R1TitleOf` -- a same-named method through a non-unit receiver does NOT refuse.
  Final review F2 (RED on the 038c6b75 engine):
  (q) [A2: no longer refused, the plan adds the .dpr uses entry] r1extend with R1Title in neither the .dpr nor the .dproj: R1Form is its only user, so after the
      cut it drops out of the program and the pointer stays nil -- `refused: unit-leaves-program`.
      POSITIVE CONTROL: listed in the .dpr only -- still cut. A DCCReference alone -- still refused.
  The compile of every applied tree is run_cyclefix_r1_dcc.ps1 (needs RAD Studio).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-cyclefix-r1-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = $(if (Test-Path -LiteralPath "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe") { "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" } else { Write-Warning 'build output src\cli\Win64\Debug\drag-lint.exe missing: falling back to the deployed third_party\dll-win64 engine'; "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }) }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe   = (Resolve-Path $Exe).Path
$Repo  = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Fx    = Join-Path $Repo 'tests\fixtures\cyclefix'
$Ascii = [Text.Encoding]::ASCII

# Copies the .pas / .dpr / .dproj files of pFrom into a new dir pTo.
function Copy-Tree([string]$From, [string]$To) {
  New-Item -ItemType Directory -Force $To | Out-Null
  Get-ChildItem $From -File | Where-Object { $_.Extension -in '.pas', '.dpr', '.dproj' } |
    ForEach-Object { Copy-Item $_.FullName (Join-Path $To $_.Name) -Force }
}

# Rewrites one file of a copy (CRLF, ASCII).
function Set-Text([string]$Path, [string]$Text) {
  [IO.File]::WriteAllText($Path, ($Text -replace "`r?`n", "`r`n"), $Ascii)
}

function Invoke-Index([string]$Dproj, [string]$Db, [string]$Tag) {
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $Dproj --db $Db *> (Join-Path $WorkDir "index-$Tag.log") }
  return $LASTEXITCODE
}

# Runs `cycles` (with pExtra) on pDb; stdout to a file; the plan dump (DRAGLINT_TEST_DUMP_PLAN) parsed per cycle.
function Get-Cycles([string]$Db, [string]$Tag, [string[]]$Extra) {
  $o = Join-Path $WorkDir "cycles-$Tag.out"
  $dump = Join-Path $WorkDir "dump-$Tag.txt"
  $env:DRAGLINT_TEST_DUMP_PLAN = $dump
  try {
    $p = Start-Process -FilePath $Exe -WorkingDirectory $WorkDir -NoNewWindow -Wait -PassThru `
      -ArgumentList (@('cycles', '--db', ('"' + $Db + '"')) + $Extra + $(if ($Extra -contains '--plan') { @('--library-db', 'none') } else { @() })) `
      -RedirectStandardOutput $o -RedirectStandardError (Join-Path $WorkDir "cycles-$Tag.err"); $null = $p.Handle
  } finally {
    $env:DRAGLINT_TEST_DUMP_PLAN = $null
  }
  $byCycle = @{}
  if (Test-Path $dump) {
    foreach ($l in [IO.File]::ReadAllLines($dump)) {
      $h = @{}
      foreach ($kv in ($l -split "`t")) { $i = $kv.IndexOf('='); if ($i -gt 0) { $h[$kv.Substring(0, $i)] = $kv.Substring($i + 1) } }
      if ($h.ContainsKey('cycle')) { $byCycle[[int]$h['cycle']] = $h }
    }
  }
  return @{ Exit = $p.ExitCode; Out = [IO.File]::ReadAllText($o); File = $o; Dump = $byCycle }
}

# The lines of cycle pNo's block in a plan.
function Get-CycleBlock([string]$Plan, [int]$No) {
  $out = @(); $in = $false
  foreach ($l in @($Plan -split "`r?`n")) {
    if ($l -match '^## Cycle (\d+):') { $in = ([int]$Matches[1] -eq $No); continue }
    if ($in) { $out += $l }
  }
  return ,$out
}

# Step 4 of a cycle block (or an oracle file) from its first file heading on, without blank lines,
# Pascal comment lines and `# ` comment lines.
function Get-Step4([string[]]$Blk) {
  $out = @(); $in = $false; $files = $false
  foreach ($l in $Blk) {
    if ($l -match '^### Step 4') { $in = $true; continue }
    if ($in -and $l -match '^### ') { break }
    if (-not $in) { continue }
    if ($l -match '^#### ') { $files = $true }
    if (-not $files) { continue }
    $t = $l.Trim()
    if ($t -eq '' -or $t.StartsWith('//') -or $l.StartsWith('# ')) { continue }
    $out += $l.TrimEnd()
  }
  return ,$out
}

# The edits Step 4 lists for one file.
function Get-FileEdits([string[]]$Blk, [string]$FileName) {
  $out = @(); $in = $false
  foreach ($l in $Blk) {
    if ($l -match '^####? ') { $in = $l.StartsWith('#### `' + $FileName + '`  ('); continue }
    if ($in) { $out += $l }
  }
  return ,$out
}

# The unit names Step 3 of a cycle block creates.
function Get-NewUnits([string[]]$Blk) {
  $out = @(); $in = $false
  foreach ($l in $Blk) {
    if ($l -match '^### Step 3') { $in = $true; continue }
    if ($l -match '^### ') { $in = $false }
    if ($in -and $l -match '^#### `([^`]+)` -> `') { $out += $Matches[1] }
  }
  return ,$out
}

# The group lines of a `cycles` text report, members sorted, as one string.
function Get-Groups([string[]]$Lines) {
  $g = foreach ($l in $Lines) {
    if ($l -match '^\s*\[(\d+) units\] (.+?)   (\(.+\))\s*$') {
      $m = @($Matches[2] -split ' <-> ' | Sort-Object) -join ','
      "[$($Matches[1])] $m $($Matches[3])"
    } elseif ($l -match '^\d+ circular unit group\(s\) found:$|^No circular unit dependencies found\.$') { $l }
  }
  return (@($g | Sort-Object) -join ' | ')
}

# The output the plan's last checklist item says `cycles` must print.
function Get-Predicted([string[]]$Blk) {
  $pred = @(); $in = $false
  foreach ($l in $Blk) {
    if ($l -match 'It must print exactly:') { $in = $true; continue }
    if ($in -and $l -eq '```text') { continue }
    if ($in -and $l -eq '```') { break }
    if ($in) { $pred += $l }
  }
  return ,$pred
}

function Invoke-Follow([string]$PlanFile, [int]$Cycle, [string]$Root) {
  $fo = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $Repo 'tools\follow-cycle-plan.ps1') -PlanFile $PlanFile -Cycle $Cycle -Root $Root 2>&1 | ForEach-Object { "$_" } } | Out-String
  return @{ Exit = $LASTEXITCODE; Text = ($fo.Trim() -replace "`r?`n", ' | ') }
}

New-Item -ItemType Directory -Force $WorkDir | Out-Null
try {
  # --- (a) the demo, cycle 3 ------------------------------------------------------------------
  Write-Host '== (a) circular-demo cycle 3: routine-call inversion into DemoBlueprint.Interfaces' -ForegroundColor Cyan
  $demo = Join-Path $WorkDir 'circular-demo'
  Copy-Tree (Join-Path $Repo 'circular-demo') $demo
  $dbA = Join-Path $WorkDir 'demo.sqlite'
  Check 'a0 demo indexed' ((Invoke-Index (Join-Path $demo 'CircularDemo.dproj') $dbA 'a') -eq 0)
  $pa = Get-Cycles $dbA 'a' @('--plan')
  Check 'a1 cycles --plan exit 0' ($pa.Exit -eq 0) "exit=$($pa.Exit)"
  $blkA = Get-CycleBlock $pa.Out 3
  $oracle = [IO.File]::ReadAllText((Join-Path $Fx 'oracle\demo-plan-r1.txt')).Replace('@@ROOT@@', $demo)
  $want = Get-Step4 @($oracle -split "`r?`n")
  $got  = Get-Step4 $blkA
  $same = ($want.Count -gt 0) -and (($got -join "`n") -ceq ($want -join "`n"))
  $diff = ''
  if (-not $same) {
    for ($k = 0; $k -lt [Math]::Max($got.Count, $want.Count); $k++) {
      if ($got[$k] -cne $want[$k]) { $diff = "line $($k + 1): got [$($got[$k])] want [$($want[$k])]"; break }
    }
  }
  Check 'a2 Step 4 of cycle 3 equals the oracle (blank / comment lines ignored)' $same $diff
  $broken = @($want); if ($broken.Count -gt 2) { $broken[2] = $broken[2] + ' ' }
  Check 'a2c positive control: a one-line oracle change is detected' (($got -join "`n") -cne ($broken -join "`n")) ''
  $d3 = $pa.Dump[3]
  Check 'a3 the plan of cycle 3 is mechanical, no refusal (plan dump)' (($null -ne $d3) -and ($d3.verdict -eq 'mechanical') -and ($d3.refusals -eq '')) ("[$($d3.verdict) / $($d3.refusals)]")
  $fo = Invoke-Follow $pa.File 3 $demo
  Check 'a4 the follower applies cycle 3 (exit 0)' ($fo.Exit -eq 0) ("exit=$($fo.Exit) $($fo.Text)")
  $intf = [IO.File]::ReadAllText((Join-Path $demo 'DemoBlueprint.Interfaces.pas'))
  Check 'a5 the pointer type mirrors the signature verbatim (J3)' `
    ($intf.Contains('  TDemoBlueprintViewModelCreatePtr = function(const pFolderId: Integer): IDemoBlueprintViewModel;')) ''
  $vm = [IO.File]::ReadAllText((Join-Path $demo 'DemoBlueprint.ViewModel.pas'))
  Check 'a6 DemoBlueprint.ViewModel assigns it in a new initialization section' `
    ($vm -match "(?s)initialization\r\n  DemoBlueprintViewModelCreatePtr := DemoBlueprintViewModelCreate;\r\n\r\nend\.\r?\n?$") ''
  $bp = [IO.File]::ReadAllText((Join-Path $demo 'DemoBlueprint.pas'))
  Check 'a7 DemoBlueprint no longer names DemoBlueprint.ViewModel' (-not $bp.Contains('DemoBlueprint.ViewModel;') -and $bp.Contains('DemoBlueprintViewModelCreatePtr(FFolderId)')) ''
  Check 'a8 re-indexed' ((Invoke-Index (Join-Path $demo 'CircularDemo.dproj') $dbA 'a2') -eq 0)
  $after = Get-Cycles $dbA 'a-after' @()
  $gA = Get-Groups @($after.Out -split "`r?`n"); $gP = Get-Groups (Get-Predicted $blkA)
  Check 'a9 `cycles` prints 2 groups, [4] and [2], as the plan predicts' `
    (($gA -match '(^| )2 circular unit group') -and ($gA -match '\[4\] ') -and ($gA -match '\[2\] ') -and ($gA -notmatch '\[3\] ') -and ($gA -eq $gP)) "actual [$gA] predicted [$gP]"

  # --- (b) init-order -------------------------------------------------------------------------
  Write-Host '== (b) initorder: the call is reachable from an initialization section' -ForegroundColor Cyan
  $ib = Join-Path $WorkDir 'initorder'
  Copy-Tree (Join-Path $Fx 'initorder') $ib
  $dbB = Join-Path $WorkDir 'initorder.sqlite'
  Check 'b0 indexed' ((Invoke-Index (Join-Path $ib 'InitOrder.dproj') $dbB 'b') -eq 0)
  $pb = Get-Cycles $dbB 'b' @('--plan')
  $txB = (Get-CycleBlock $pb.Out 1) -join "`n"
  Check 'b1 the routine edge is refused: init-order' ($txB.Contains('`DemoBlueprintViewModelCreate` (function): refused: init-order -- `Show`')) ''
  Check 'b2 the plan is refused with init-order (plan dump) and prints no Step 4' `
    (($pb.Dump[1].verdict -eq 'refused') -and (($pb.Dump[1].refusals -split ',') -contains 'init-order') -and -not $txB.Contains('### Step 4')) ("[$($pb.Dump[1].verdict) / $($pb.Dump[1].refusals)]")
  $ic = Join-Path $WorkDir 'initorder-control'
  Copy-Tree (Join-Path $Fx 'initorder') $ic
  $bpC = Join-Path $ic 'DemoBlueprint.pas'
  $t = [IO.File]::ReadAllText($bpC)
  Set-Text $bpC ($t.Replace("  GStartupDrawing.Show;`r`n", ''))
  $dbC = Join-Path $WorkDir 'initorder-control.sqlite'
  Check 'b3 control copy indexed' (([IO.File]::ReadAllText($bpC) -ne $t) -and ((Invoke-Index (Join-Path $ic 'InitOrder.dproj') $dbC 'bc') -eq 0))
  $pc = Get-Cycles $dbC 'bc' @('--plan')
  $txC = (Get-CycleBlock $pc.Out 1) -join "`n"
  Check 'b4 positive control: without `Show` in the initialization the same edge IS cut by R1' `
    ($txC.Contains('by **routine-call inversion**') -and -not $txC.Contains('init-order') -and ($pc.Dump[1].verdict -eq 'mechanical')) ''

  # --- (c) signature-in-cycle -------------------------------------------------------------------
  Write-Host '== (c) sigincycle: the routine returns a class of the cycle' -ForegroundColor Cyan
  $sc = Join-Path $WorkDir 'sigincycle'
  Copy-Tree (Join-Path $Fx 'sigincycle') $sc
  $dbS = Join-Path $WorkDir 'sigincycle.sqlite'
  Check 'c0 indexed' ((Invoke-Index (Join-Path $sc 'SigInCycle.dproj') $dbS 'c') -eq 0)
  $ps = Get-Cycles $dbS 'c' @('--plan')
  $txS = (Get-CycleBlock $ps.Out 1) -join "`n"
  Check 'c1 refused: signature-in-cycle, naming TDemoBlueprintViewModel' `
    ($txS.Contains('refused: signature-in-cycle -- the signature of `DemoBlueprintViewModelCreate` names `TDemoBlueprintViewModel`')) ''
  Check 'c2 the plan is refused with signature-in-cycle (plan dump)' `
    (($ps.Dump[1].verdict -eq 'refused') -and (($ps.Dump[1].refusals -split ',') -contains 'signature-in-cycle')) ("[$($ps.Dump[1].refusals)]")

  # --- (d) an existing Untangle leaf is extended -----------------------------------------------
  Write-Host '== (d) r1extend: R1Title.Untangle exists and is extended' -ForegroundColor Cyan
  $rx = Join-Path $WorkDir 'r1extend'
  Copy-Tree (Join-Path $Fx 'r1extend') $rx
  $dbX = Join-Path $WorkDir 'r1extend.sqlite'
  Check 'd0 indexed' ((Invoke-Index (Join-Path $rx 'R1Extend.dproj') $dbX 'd') -eq 0)
  $px = Get-Cycles $dbX 'd' @('--plan')
  $blkX = Get-CycleBlock $px.Out 1
  $txX = $blkX -join "`n"
  Check 'd1 Step 3: R1Title.Untangle already exists, no new unit' `
    ($txX.Contains('- `R1Title.Untangle` already exists (') -and ((Get-NewUnits $blkX).Count -eq 0)) ''
  $leafTx = (Get-FileEdits $blkX 'R1Title.Untangle.pas') -join "`n"
  Check 'd2 the insert goes after line 10 (its last interface declaration), inside its type block' `
    (($leafTx -match '(?m)^E\d+\. After line 10 \(`TR1TitleStyle = \(tsPlain, tsBold\);`\), insert:') -and
     $leafTx.Contains('  TR1TitleOfPtr = function(const pId: Integer): string;') -and ($leafTx -notmatch '(?m)^type$')) $leafTx
  Check 'd3 the leaf gains System.SysUtils in a new interface uses clause' `
    ($leafTx -match '(?s)After line 6 \(`interface`\), insert:\n```pascal\n\nuses\n  System\.SysUtils;\n```') ''
  $fo = Invoke-Follow $px.File 1 $rx
  Check 'd4 the follower applies it (exit 0)' ($fo.Exit -eq 0) ("exit=$($fo.Exit) $($fo.Text)")
  Check 'd5 no R1Title.Untangle2.pas was created' (-not (Test-Path (Join-Path $rx 'R1Title.Untangle2.pas'))) ''
  Check 'd6 re-indexed' ((Invoke-Index (Join-Path $rx 'R1Extend.dproj') $dbX 'd2') -eq 0)
  $ax = Get-Cycles $dbX 'd-after' @()
  Check 'd7 no cycle remains, as predicted' ((Get-Groups @($ax.Out -split "`r?`n")) -eq 'No circular unit dependencies found.' -and
    ((Get-Groups (Get-Predicted $blkX)) -eq 'No circular unit dependencies found.')) ($ax.Out.Trim())

  # --- (e) positive control: the leaf already declares the pointer type ------------------------
  Write-Host '== (e) positive control: R1Title.Untangle already declares TR1TitleOfPtr' -ForegroundColor Cyan
  $rd = Join-Path $WorkDir 'r1dup'
  Copy-Tree (Join-Path $Fx 'r1extend') $rd
  $lp = Join-Path $rd 'R1Title.Untangle.pas'
  $t = [IO.File]::ReadAllText($lp)
  Set-Text $lp ($t.Replace("  TR1TitleStyle = (tsPlain, tsBold);`r`n", "  TR1TitleStyle = (tsPlain, tsBold);`r`n  TR1TitleOfPtr = Integer;`r`n"))
  $dbD = Join-Path $WorkDir 'r1dup.sqlite'
  Check 'e0 control copy indexed' ((Invoke-Index (Join-Path $rd 'R1Extend.dproj') $dbD 'e') -eq 0)
  $pd = Get-Cycles $dbD 'e' @('--plan')
  $txD = (Get-CycleBlock $pd.Out 1) -join "`n"
  Check 'e1 W6 C2: a DIFFERENT TR1TitleOfPtr is not refused -- the lowest free suffix names the pointer (TR1TitleOfPtr2); identical text is reused (run_cyclefix_w6_rest.ps1 c2)' `
    (-not $txD.Contains('refused: duplicate-identifier') -and $txD.Contains('  TR1TitleOfPtr2 = function') -and ($pd.Dump[1].verdict -eq 'mechanical')) "[$($pd.Dump[1].verdict) / $($pd.Dump[1].refusals)]"

  # --- (f) no leaf yet: R1Title.Untangle is created --------------------------------------------
  Write-Host '== (f) r1extend without R1Title.Untangle: the leaf is created' -ForegroundColor Cyan
  $rf = Join-Path $WorkDir 'r1create'
  Copy-Tree (Join-Path $Fx 'r1extend') $rf
  [IO.File]::Delete((Join-Path $rf 'R1Title.Untangle.pas'))
  $dpr = Join-Path $rf 'R1Extend.dpr'
  Set-Text $dpr ([IO.File]::ReadAllText($dpr).Replace("  R1Title.Untangle in 'R1Title.Untangle.pas',`r`n", '').Replace("    Writeln('[main] style ', Ord(tsBold));`r`n", ''))
  $dpj = Join-Path $rf 'R1Extend.dproj'
  Set-Text $dpj ([IO.File]::ReadAllText($dpj).Replace("        <DCCReference Include=`"R1Title.Untangle.pas`"/>`r`n", ''))
  $dbF = Join-Path $WorkDir 'r1create.sqlite'
  Check 'f0 indexed' ((Invoke-Index $dpj $dbF 'f') -eq 0)
  $pf = Get-Cycles $dbF 'f' @('--plan')
  $blkF = Get-CycleBlock $pf.Out 1
  $txF = $blkF -join "`n"
  Check 'f1 Step 3 creates R1Title.Untangle with the pointer type and System.SysUtils' `
    ((((Get-NewUnits $blkF) -join ',') -eq 'R1Title.Untangle') -and $txF.Contains("type`n  /// <summary>Signature of R1TitleOf (R1Title), copied verbatim.</summary>`n  TR1TitleOfPtr = function(const pId: Integer): string;") -and
     $txF.Contains("interface`n`nuses`n  System.SysUtils;")) ''
  Check 'f2 the .dproj registers it' (((Get-FileEdits $blkF 'R1Extend.dproj') -join "`n").Contains('<DCCReference Include="R1Title.Untangle.pas"/>')) ''
  $fo = Invoke-Follow $pf.File 1 $rf
  Check 'f3 the follower applies it (exit 0) and the unit exists' (($fo.Exit -eq 0) -and (Test-Path (Join-Path $rf 'R1Title.Untangle.pas'))) ("exit=$($fo.Exit) $($fo.Text)")
  Check 'f4 re-indexed' ((Invoke-Index $dpj $dbF 'f2') -eq 0)
  $af = Get-Cycles $dbF 'f-after' @()
  Check 'f5 no cycle remains' ((Get-Groups @($af.Out -split "`r?`n")) -eq 'No circular unit dependencies found.') ($af.Out.Trim())

  # --- (g)-(k) fix round 1: directives, qualified calls, overloads -------------------------------
  # Each case is a copy of r1extend with ONE edit; returns cycle 1's block text and plan dump.
  # An optional second edit (pFile2 / pOld2 / pNew2) goes into another file of the same copy.
  function Get-Variant([string]$Tag, [string]$File, [string]$Old, [string]$New, [string]$File2 = '', [string]$Old2 = '', [string]$New2 = '') {
    $dir = Join-Path $WorkDir $Tag
    Copy-Tree (Join-Path $Fx 'r1extend') $dir
    $p = Join-Path $dir $File
    $t = [IO.File]::ReadAllText($p)
    Set-Text $p ($t.Replace($Old, $New))
    $ok2 = $true
    if ($File2 -ne '') {
      $p2 = Join-Path $dir $File2
      $t2 = [IO.File]::ReadAllText($p2)
      Set-Text $p2 ($t2.Replace($Old2, $New2))
      $ok2 = [IO.File]::ReadAllText($p2) -ne $t2
    }
    $db = Join-Path $WorkDir "$Tag.sqlite"
    $okIdx = $ok2 -and ([IO.File]::ReadAllText($p) -ne $t) -and ((Invoke-Index (Join-Path $dir 'R1Extend.dproj') $db $Tag) -eq 0)
    $pl = Get-Cycles $db $Tag @('--plan')
    return @{ Ok = $okIdx; Text = ((Get-CycleBlock $pl.Out 1) -join "`n"); Dump = $pl.Dump[1] }
  }
  $declOld = "function R1TitleOf(const pId: Integer): string;`r`n`r`nimplementation"
  Write-Host '== (g) r1stdcall: the calling convention is carried into the pointer type' -ForegroundColor Cyan
  $sd = Join-Path $WorkDir 'r1stdcall'
  Copy-Tree (Join-Path $Fx 'r1stdcall') $sd
  $dbSd = Join-Path $WorkDir 'r1stdcall.sqlite'
  Check 'g0 indexed' ((Invoke-Index (Join-Path $sd 'R1Extend.dproj') $dbSd 'g') -eq 0)
  $pg = Get-Cycles $dbSd 'g' @('--plan')
  $txG = (Get-CycleBlock $pg.Out 1) -join "`n"
  Check 'g1 TR1TitleOfPtr carries `stdcall;`' ($txG.Contains('  TR1TitleOfPtr = function(const pId: Integer): string; stdcall;') -and ($pg.Dump[1].verdict -eq 'mechanical')) ''
  $vh = Get-Variant 'r1neutral' 'R1Title.pas' $declOld "function R1TitleOf(const pId: Integer): string; overload;`r`n`r`nimplementation"
  Check 'h1 a directive that does not change the type (`overload` on a single routine) is skipped, not refused' `
    ($vh.Ok -and ($vh.Dump.verdict -eq 'mechanical') -and $vh.Text.Contains('  TR1TitleOfPtr = function(const pId: Integer): string;' + "`n")) "[$($vh.Dump.verdict) / $($vh.Dump.refusals)]"
  Write-Host '== (i) unsupported directive' -ForegroundColor Cyan
  $vi = Get-Variant 'r1varargs' 'R1Title.pas' $declOld "function R1TitleOf(const pId: Integer): string; cdecl; varargs;`r`n`r`nimplementation"
  Check 'i1 `varargs` on the declaration: refused: unsupported-directive' `
    ($vi.Ok -and $vi.Text.Contains('refused: unsupported-directive -- `R1TitleOf`: the directive `varargs` changes its procedural type') -and
     (($vi.Dump.refusals -split ',') -contains 'unsupported-directive')) "[$($vi.Dump.verdict) / $($vi.Dump.refusals)]"
  Write-Host '== (j) a second, unit-qualified call' -ForegroundColor Cyan
  $vj = Get-Variant 'r1qualified' 'R1Form.pas' "  Writeln(Format('[form] %s', [R1TitleOf(pId)]));" `
    ("  Writeln(Format('[form] %s', [R1TitleOf(pId)]));`r`n  Writeln(R1Title.R1TitleOf(pId + 1));")
  Check 'j1 W6 C7: the unit-qualified call of the inverted routine is redirected to the pointer, not refused (run_cyclefix_w6_rest.ps1 c7a holds the controls)' `
    ($vj.Ok -and -not $vj.Text.Contains('refused: qualified-ref') -and ($vj.Dump.verdict -eq 'mechanical') -and
     $vj.Text.Contains('R1TitleOfPtr(pId + 1)')) "[$($vj.Dump.verdict) / $($vj.Dump.refusals)]"
  Write-Host '== (k) an overloaded routine' -ForegroundColor Cyan
  $vk = Get-Variant 'r1overload' 'R1Title.pas' "/// <summary>Title of one item.</summary>" `
    ("function R1TitleOf(const pName: string): string; overload;`r`n`r`n/// <summary>Title of one item.</summary>")
  Check 'k1 refused: overloaded-routine (the index binds an overload by name)' `
    ($vk.Ok -and $vk.Text.Contains('refused: overloaded-routine -- `R1TitleOf` is overloaded (2 signatures)') -and
     (($vk.Dump.refusals -split ',') -contains 'overloaded-routine')) "[$($vk.Dump.verdict) / $($vk.Dump.refusals)]"
  # --- (l)-(p) fix round 2 ---------------------------------------------------------------------
  Write-Host '== (l) r1stillused: an inherited R1Note keeps R1Title in use by name' -ForegroundColor Cyan
  $su = Join-Path $WorkDir 'r1stillused'
  Copy-Tree (Join-Path $Fx 'r1stillused') $su
  $dbSu = Join-Path $WorkDir 'r1stillused.sqlite'
  Check 'l0 indexed' ((Invoke-Index (Join-Path $su 'R1StillUsed.dproj') $dbSu 'l') -eq 0)
  $pl = Get-Cycles $dbSu 'l' @('--plan')
  $txL = (Get-CycleBlock $pl.Out 1) -join "`n"
  Check 'l1 C3: the inherited R1Note is a class member, not a use of R1Title -- the edge is cut (run_cyclefix_c3_false_positives.ps1 holds the control)' `
    (-not $txL.Contains('refused: edge-still-used') -and ($pl.Dump[1].verdict -eq 'mechanical')) "[$($pl.Dump[1].verdict) / $($pl.Dump[1].refusals)]"
  Write-Host '== (n) an unlisted directive before stdcall; W6 C7: export / local / near / far are neutral' -ForegroundColor Cyan
  $vn = Get-Variant 'r1export' 'R1Title.pas' $declOld "function R1TitleOf(const pId: Integer): string; export; stdcall;`r`n`r`nimplementation"
  Check 'n1 (C7) `export; stdcall;`: mechanical, export is neutral and stdcall is still carried into the pointer type' `
    ($vn.Ok -and ($vn.Dump.verdict -eq 'mechanical') -and ($vn.Text -match '(?m)^\s*TR1TitleOfPtr = function.*stdcall;')) "[$($vn.Dump.verdict) / $($vn.Dump.refusals)]"
  $vn2 = Get-Variant 'r1bogus' 'R1Title.pas' $declOld "function R1TitleOf(const pId: Integer): string; bogusdir; stdcall;`r`n`r`nimplementation"
  Check 'n2 control: an unknown directive `bogusdir; stdcall;` still refuses unsupported-directive naming it' `
    ($vn2.Ok -and $vn2.Text.Contains('refused: unsupported-directive -- `R1TitleOf`: the directive `bogusdir` is not one the plan can classify') -and
     (($vn2.Dump.refusals -split ',') -contains 'unsupported-directive')) "[$($vn2.Dump.verdict) / $($vn2.Dump.refusals)]"
  foreach ($dir in 'local', 'near', 'far') {
    $vd = Get-Variant "r1$dir" 'R1Title.pas' $declOld "function R1TitleOf(const pId: Integer): string; $dir;`r`n`r`nimplementation"
    Check "n3 (C7) $dir; is neutral: mechanical" ($vd.Ok -and ($vd.Dump.verdict -eq 'mechanical')) "[$($vd.Dump.verdict) / $($vd.Dump.refusals)]"
  }
  Write-Host '== (o) another symbol named through the unit: R1Title.R1TitleCount' -ForegroundColor Cyan
  $vo = Get-Variant 'r1qualother' 'R1Form.pas' "  Writeln(Format('[form] %s', [R1TitleOf(pId)]));" `
    ("  Writeln(Format('[form] %s', [R1TitleOf(pId)]));`r`n  Writeln(R1Title.R1TitleCount);") `
    'R1Title.pas' "function R1TitleOf(const pId: Integer): string;`r`n`r`nimplementation" `
    ("function R1TitleOf(const pId: Integer): string;`r`n`r`n/// <summary>Number of titles.</summary>`r`n/// <returns>A count.</returns>`r`nfunction R1TitleCount: Integer;`r`n`r`nimplementation")
  Check 'o1 refused: qualified-ref naming R1TitleCount (that use needs the uses entry the cut removes)' `
    ($vo.Ok -and $vo.Text.Contains('refused: qualified-ref -- line 27 names `R1TitleCount` qualified by its unit') -and
     (($vo.Dump.refusals -split ',') -contains 'qualified-ref')) "[$($vo.Dump.verdict) / $($vo.Dump.refusals)]"
  Write-Host '== (p) a same-named method through a non-unit receiver' -ForegroundColor Cyan
  $vp = Get-Variant 'r1objrcv' 'R1Form.pas' "class procedure TR1Form.Open(const pId: Integer);`r`nbegin`r`n" `
    ("type`r`n  TR1Local = class`r`n    class function R1TitleOf: string;`r`n  end;`r`n`r`nclass function TR1Local.R1TitleOf: string;`r`nbegin`r`n  Result := 'local';`r`nend;`r`n`r`nclass procedure TR1Form.Open(const pId: Integer);`r`nbegin`r`n  Writeln(TR1Local.R1TitleOf);`r`n")
  Check 'p1 `TR1Local.R1TitleOf` is no unit-qualified call: still cut by R1, no refusal' `
    ($vp.Ok -and ($vp.Dump.verdict -eq 'mechanical') -and $vp.Text.Contains('by **routine-call inversion**')) "[$($vp.Dump.verdict) / $($vp.Dump.refusals)]"
  # --- (q) final review F2: the declaring unit must stay in the program after the cut -----------
  Write-Host '== (q) R1Title used only by R1Form and not listed in the .dpr' -ForegroundColor Cyan
  $dprLine   = "  R1Title in 'R1Title.pas',`r`n"
  $dprojLine = "        <DCCReference Include=`"R1Title.pas`"/>`r`n"
  $vq = Get-Variant 'r1unlisted' 'R1Extend.dpr' $dprLine '' 'R1Extend.dproj' $dprojLine ''
  Check 'q1 A2: mechanical -- R1Title is registered in the .dpr uses and the .dproj (was refused: unit-leaves-program)' `
    ($vq.Ok -and ($vq.Dump.verdict -eq 'mechanical') -and -not $vq.Text.Contains('unit-leaves-program') -and
     $vq.Text.Contains("R1Title in 'R1Title.pas'") -and $vq.Text.Contains('<DCCReference Include="R1Title.pas"/>') -and
     $vq.Text.Contains('joins the program''s uses')) "[$($vq.Dump.verdict) / $($vq.Dump.refusals)]"
  $vq2 = Get-Variant 'r1dprlisted' 'R1Extend.dproj' $dprojLine ''
  Check 'q2 positive control: listed in the .dpr (no DCCReference) -- cut by R1 with NO program edit' `
    ($vq2.Ok -and ($vq2.Dump.verdict -eq 'mechanical') -and $vq2.Text.Contains('by **routine-call inversion**') -and
     -not $vq2.Text.Contains("R1Title in 'R1Title.pas'") -and -not $vq2.Text.Contains('joins the program''s uses')) "[$($vq2.Dump.verdict) / $($vq2.Dump.refusals)]"
  $vq3 = Get-Variant 'r1dprojonly' 'R1Extend.dpr' $dprLine ''
  Check 'q3 a DCCReference alone does not link it: the .dpr line is added, no second DCCReference' `
    ($vq3.Ok -and ($vq3.Dump.verdict -eq 'mechanical') -and $vq3.Text.Contains("R1Title in 'R1Title.pas'") -and
     (([regex]::Matches($vq3.Text, 'DCCReference Include="R1Title.pas"')).Count -eq 0)) "[$($vq3.Dump.verdict) / $($vq3.Dump.refusals)]"
  # q4 POSITIVE CONTROL (A2): a package (.dpk, FProjectFid = 0) decides nothing -- no refusal, no program edit.
  $dq4 = Join-Path $WorkDir 'r1pkg'
  Copy-Tree (Join-Path $Fx 'r1extend') $dq4
  [IO.File]::Delete((Join-Path $dq4 'R1Extend.dpr')); [IO.File]::Delete((Join-Path $dq4 'R1Extend.dproj'))
  Set-Text (Join-Path $dq4 'R1Pkg.dpk') ("package R1Pkg;`r`n`r`ncontains`r`n  R1Title in 'R1Title.pas',`r`n  R1Title.Untangle in 'R1Title.Untangle.pas',`r`n  R1Form in 'R1Form.pas',`r`n  R1Nav in 'R1Nav.pas';`r`n`r`nend.`r`n")
  $dbq4 = Join-Path $WorkDir 'r1pkg.sqlite'
  $okq4 = (Invoke-Index (Join-Path $dq4 'R1Pkg.dpk') $dbq4 'r1pkg') -eq 0
  $pq4 = Get-Cycles $dbq4 'r1pkg' @('--plan')
  $txq4 = (Get-CycleBlock $pq4.Out 1) -join "`n"
  Check 'q4 package .dpk copy: neither the unit-leaves-program refusal nor a program edit' `
    ($okq4 -and -not $txq4.Contains('unit-leaves-program') -and -not $txq4.Contains("R1Title in 'R1Title.pas'") -and -not $txq4.Contains('joins the program''s uses')) "[$okq4 / $($pq4.Dump[1].verdict) / $($pq4.Dump[1].refusals)]"} finally {
  $env:DRAGLINT_TEST_DUMP_PLAN = $null
  if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
}

if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
