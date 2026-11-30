<#
  run_cyclefix_clause_edits.ps1 -- `cycles --plan` edits an EXISTING uses
  clause minimally, keeping its comments, and refuses on a directive.

  WHY (2026-10-19, E18 Task 3a): the planner rewrote a whole uses clause from
  `uses` to the last entry (FormatUses) and, when the clause held anything else
  -- a `// comment` line between entries, a directive -- it gave up with a
  MANUAL step ("In the implementation uses clause (lines a-b): remove ..."). A
  manual step makes `cycles --fix` refuse a cycle it could fix, and the
  whole-clause rewrite silently DROPPED a `{$IFDEF}` that sat on an entry line.
  Now every edit to an existing clause is computed over TUsesLexer tokens: add
  = `, <Unit>` after the last entry; remove = the entry and one separator;
  every comment is kept; a directive in the span an edit touches (or an entry
  inside a conditional region) refuses the whole cycle with `directive`.
  Lane 148 CY: except a single-branch region whose entries are all removed --
  it goes whole, guard included (variants c9-guarded / c9-inline).

  FIXTURES (tests\fixtures\cyclefix\, indexed as COPIES into scratch DBs):
    commentclause -- CfAlpha <-> CfBeta, implementation-only; CfAlpha's
      implementation clause has a `// comment` line between entries and a
      trailing `; // why` (the DemoAudit.pas / Regions.pas shapes).
    ifdefclause   -- the same, with the partner entry inside
      `{$IFDEF MSWINDOWS} , CfBeta {$ELSE} , CfBeta {$ENDIF}` (MSWINDOWS, not DEBUG: the index
      does not define DEBUG, and an inactive branch has no edge, no cycle).

  ASSERTS
    commentclause: plan verdict mechanical, no refusal, no "In the ... uses
      clause" manual step; CfAlpha's edit is `Replace line 17` whose New text
      names CfBeta.Untangle and still holds `// why`; the comment line 16 is
      not part of any edit. END TO END: tools\follow-cycle-plan.ps1 applies the
      plan to the copy, both comments survive, and after a reindex `cycles`
      finds no cycle.
    ifdefclause: `refused: directive` naming CfAlpha.pas line 16; verdict
      refused with kind directive; CfAlpha gets no Replace/Delete edit.
  POSITIVE CONTROL: before any edit, `cycles` on each copy finds the 2-unit
  group -- otherwise every "no manual step" assertion could pass on a plan
  that found nothing to do.

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [switch]$KeepScratch,
  [string]$WorkDir = "$env:TEMP\drag-lint-cyclefix-clause-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = $(if (Test-Path -LiteralPath "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe") { "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" } else { "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }) }
# E18 T13: removes this run's scratch (WorkDir) however the run ends; kept only on failure when
# -KeepScratch is passed (the path is printed).
function Remove-Scratch {
  if ($script:Failed -and $KeepScratch) { Write-Host "scratch kept: $WorkDir" -ForegroundColor Yellow; return }
  Set-Location -LiteralPath $env:TEMP
  # v160 TESTINFRA: bounded retry (20 x 500 ms) while a just-exited engine / build still holds a file; a lock that outlives it is a WARNING, not a failed run
  for ($i = 0; ($i -lt 20) -and (Test-Path -LiteralPath $WorkDir); $i++) {
    try { [IO.Directory]::Delete($WorkDir, $true) } catch { Start-Sleep -Milliseconds 500 }
  }
  if (Test-Path -LiteralPath $WorkDir) { Write-Host "WARNING: scratch not removed: $WorkDir" -ForegroundColor Yellow }
}
trap { $script:Failed = $true; Remove-Scratch; break }

$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe      = (Resolve-Path $Exe).Path
$Repo     = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Fixtures = Join-Path $Repo 'tests\fixtures\cyclefix'
$Follower = Join-Path $Repo 'tools\follow-cycle-plan.ps1'
[void](New-Item -ItemType Directory -Force $WorkDir)

# Copies one fixture, indexes it into a scratch DB; returns @{Root; Db}.
function Prepare([string]$Name) {
  $root = Join-Path $WorkDir $Name
  if (Test-Path $root) { [IO.Directory]::Delete($root, $true) }
  [void](New-Item -ItemType Directory -Force $root)
  Get-ChildItem (Join-Path $Fixtures $Name) -File | ForEach-Object { Copy-Item $_.FullName (Join-Path $root $_.Name) }
  $db   = Join-Path $WorkDir ($Name + '.sqlite')
  if (Test-Path $db) { [IO.File]::Delete($db) }
  $proj = (Get-ChildItem $root -Filter *.dproj | Select-Object -First 1).FullName
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $proj --db $db *> (Join-Path $WorkDir ($Name + '-index.log')) }
  Check "$Name indexed" ($LASTEXITCODE -eq 0) "exit=$LASTEXITCODE"
  return @{ Root = $root; Db = $db }
}

# Runs `cycles --plan`; returns @{Text; Dump; File}.
function Get-Plan([string]$Db, [string]$Tag) {
  $out  = Join-Path $WorkDir ($Tag + '-plan.txt')
  $dump = Join-Path $WorkDir ($Tag + '-dump.txt')
  if (Test-Path $dump) { [IO.File]::Delete($dump) }
  $env:DRAGLINT_TEST_DUMP_PLAN = $dump
  try {
    $p = Start-Process -FilePath $Exe -WorkingDirectory $WorkDir -NoNewWindow -Wait -PassThru `
      -ArgumentList @('cycles', '--db', ('"' + $Db + '"'), '--edges', '--causes', '--plan', '--format', 'text', '--library-db', 'none') `
      -RedirectStandardOutput $out -RedirectStandardError (Join-Path $WorkDir ($Tag + '-stderr.txt')); $null = $p.Handle
  } finally {
    $env:DRAGLINT_TEST_DUMP_PLAN = $null
  }
  Check "$Tag plan exit 0" ($p.ExitCode -eq 0) "exit=$($p.ExitCode)"
  $d = if (Test-Path $dump) { [IO.File]::ReadAllText($dump) } else { '' }
  return @{ Text = [IO.File]::ReadAllText($out); Dump = $d; File = $out }
}

# The Step-4 block of one file heading: from `#### `<File>`` to the next heading.
function Get-FileBlock([string]$Text, [string]$File) {
  $m = [regex]::Match($Text, '(?ms)^#### `' + [regex]::Escape($File) + '`  \(.*?(?=^#{2,4} |\z)')
  if ($m.Success) { return $m.Value } else { return '' }
}

function Get-CycleCount([string]$Db) {
  $t = (& { $ErrorActionPreference = 'Continue'; & $Exe cycles --db $Db 2>$null } | Out-String)
  return ([regex]::Matches($t, '(?m)^\s*\d+\.\s')).Count, $t
}

try {
  # ---------------------------------------------------------------- commentclause
  Write-Host '== commentclause' -ForegroundColor Cyan
  $c = Prepare 'commentclause'
  $n, $raw = Get-CycleCount $c.Db
  Check 'control: the 2-unit cycle exists before the plan' ($raw -match '(?i)cfalpha' -and $raw -match '(?i)cfbeta' -and $raw -notmatch 'No circular') ($raw.Trim() -replace "`r?`n", ' | ')
  $plan = Get-Plan $c.Db 'commentclause'
  Check 'verdict mechanical' ($plan.Dump -match 'verdict=mechanical') $plan.Dump.Trim()
  Check 'no refusal kinds' ($plan.Dump -match "refusals=`t") $plan.Dump.Trim()
  Check 'no manual uses-clause step' ($plan.Text -notmatch '(?m)^E\d+\. In the \w+ uses clause') ''
  $alpha = Get-FileBlock $plan.Text 'CfAlpha.pas'
  Check 'CfAlpha has an edit block' ($alpha -ne '') ''
  $m = [regex]::Match($alpha, '(?ms)^E\d+\. Replace line 17\. Current text:\r?\n```pascal\r?\n(?<cur>.*?)\r?\n```\r?\nNew text:\r?\n```pascal\r?\n(?<new>.*?)\r?\n```')
  Check 'CfAlpha: Replace line 17 (the trailing-comment line)' $m.Success ($alpha -replace "`r?`n", ' | ')
  if ($m.Success) {
    Check 'New text keeps `// why`' ($m.Groups['new'].Value -match '// why') $m.Groups['new'].Value
    Check 'New text names CfBeta.Untangle' ($m.Groups['new'].Value -match 'CfBeta\.Untangle') $m.Groups['new'].Value
    Check 'New text drops the CfBeta entry' ($m.Groups['new'].Value -notmatch '\bCfBeta[;,]') $m.Groups['new'].Value
  }
  Check 'the comment line 16 is in no edit' ($alpha -notmatch 'CfBeta supplies the limit') ''

  # end to end: follow the plan on the copy, re-index, the cycle is gone
  $fo = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File $Follower -PlanFile $plan.File -Cycle 1 2>&1 | ForEach-Object { "$_" } } | Out-String
  # every follower REFUSE exits 2 (b7fb3387), so exit 0 means every step applied
  Check 'follow-cycle-plan applies every step (exit 0)' ($LASTEXITCODE -eq 0) ($fo.Trim() -replace "`r?`n", ' | ')
  $after = [IO.File]::ReadAllText((Join-Path $c.Root 'CfAlpha.pas'))
  Check 'applied CfAlpha keeps the comment line' ($after.Contains('  // CfBeta supplies the limit')) ''
  Check 'applied CfAlpha keeps the trailing comment' ($after -match 'CfBeta\.Untangle; // why: the limit lives there') ''
  $proj = (Get-ChildItem $c.Root -Filter *.dproj | Select-Object -First 1).FullName
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $proj --db $c.Db *> (Join-Path $WorkDir 'commentclause-reindex.log') }
  $n2, $raw2 = Get-CycleCount $c.Db
  Check 'after the plan: no cycle' ($raw2 -match 'No circular') ($raw2.Trim() -replace "`r?`n", ' | ')

  # ---------------------------------------------------------------- ifdefclause
  Write-Host '== ifdefclause' -ForegroundColor Cyan
  $i = Prepare 'ifdefclause'
  $n, $raw = Get-CycleCount $i.Db
  Check 'control: the 2-unit cycle exists before the plan' ($raw -match '(?i)cfalpha' -and $raw -notmatch 'No circular') ($raw.Trim() -replace "`r?`n", ' | ')
  $plan = Get-Plan $i.Db 'ifdefclause'
  Check 'prints refused: directive naming CfAlpha line 16' ($plan.Text -match 'refused: directive[^\r\n]*line 16') ''
  Check 'verdict refused' ($plan.Dump -match 'verdict=refused') $plan.Dump.Trim()
  Check 'refusal kind directive' ($plan.Dump -match 'refusals=[^\t]*\bdirective\b') $plan.Dump.Trim()
  $alpha = Get-FileBlock $plan.Text 'CfAlpha.pas'
  Check 'CfAlpha gets no Replace/Delete edit (the directive is never rewritten)' ($alpha -notmatch '(?m)^E\d+\. (Replace|Delete) ') ($alpha -replace "`r?`n", ' | ')

  # ---------------------------------------------------------------- clause variants (fix round 1)
  # commentclause with CfAlpha's implementation clause (its lines 14-17) swapped for each shape below.
  # Each case follows the plan on the copy and compares the APPLIED clause with the exact expected
  # text, then re-indexes: the cycle must be gone. The exact text is the control: a wrong separator,
  # a left-over blank line or a lost directive changes it.
  $base = [IO.File]::ReadAllText((Join-Path $Fixtures 'commentclause\CfAlpha.pas'))
  $old  = "uses`r`n  System.SysUtils,`r`n  // CfBeta supplies the limit`r`n  CfBeta; // why: the limit lives there"
  Check 'variants: the commentclause clause block is where the cases expect it' ($base.Contains($old)) ''
  $cases = @(
    @{ N = 'first';  In = "uses`r`n  CfBeta,`r`n  System.SysUtils;";
       Out = "uses`r`n  System.SysUtils,`r`n  CfBeta.Untangle;`r`n" },
    @{ N = 'middle'; In = "uses`r`n  System.SysUtils,`r`n  CfBeta,`r`n  System.Classes;";
       Out = "uses`r`n  System.SysUtils,`r`n  System.Classes,`r`n  CfBeta.Untangle;`r`n" },
    @{ N = 'only';   In = "uses`r`n  CfBeta;";
       Out = "uses`r`n  CfBeta.Untangle;`r`n" },
    @{ N = 'inline'; In = "uses System.SysUtils, CfBeta, System.Classes;";
       Out = "uses System.SysUtils, System.Classes, CfBeta.Untangle;`r`n" },
    # J5 positive: a directive in the clause but OUTSIDE the span the removal deletes does not refuse
    @{ N = 'j5';     In = "uses`r`n  System.SysUtils {`$IFDEF MSWINDOWS}, System.Classes {`$ENDIF},`r`n  CfBeta;";
       Out = "uses`r`n  System.SysUtils {`$IFDEF MSWINDOWS}, System.Classes {`$ENDIF},`r`n  CfBeta.Untangle;`r`n" },
    # lane 148 CY (fabcyc case 9): the removed entry alone in a single-branch region goes with its guard
    @{ N = 'c9-guarded'; In = "uses`r`n  System.SysUtils,`r`n{`$IFDEF MSWINDOWS}`r`n  CfBeta,`r`n{`$ENDIF}`r`n  System.Classes;";
       Out = "uses`r`n  System.SysUtils,`r`n  System.Classes,`r`n  CfBeta.Untangle;`r`n" },
    @{ N = 'c9-inline'; In = "uses`r`n  System.SysUtils {`$IFDEF MSWINDOWS}, CfBeta{`$ENDIF};";
       Out = "uses`r`n  System.SysUtils,`r`n  CfBeta.Untangle;`r`n" },
    # an `in 'path'` literal holding `{` and `//` is a string token, not a comment
    @{ N = 'inpath'; In = "uses`r`n  System.SysUtils,`r`n  CfBeta in '.\{b}\..\.//CfBeta.pas';";
       Out = "uses`r`n  System.SysUtils,`r`n  CfBeta.Untangle;`r`n" },
    # T17b D3 (the ORM3 Blueprint4.pas shape): a leading-comma entry followed by a comment line lost the
    # entry and the comma of the NEXT entry, leaving a line `  , `
    @{ N = 'leading-comment'; In = "uses`r`n  System.SysUtils`r`n  , CfBeta`r`n  // note`r`n  , System.Classes;";
       Out = "uses`r`n  System.SysUtils`r`n  // note`r`n  , System.Classes, CfBeta.Untangle;`r`n" },
    @{ N = 'middle-comment'; In = "uses`r`n  System.SysUtils,`r`n  CfBeta,`r`n  // note`r`n  System.Classes;";
       Out = "uses`r`n  System.SysUtils,`r`n  // note`r`n  System.Classes,`r`n  CfBeta.Untangle;`r`n" },
    @{ N = 'leading-first'; In = "uses`r`n  CfBeta`r`n  , System.SysUtils;";
       Out = "uses`r`n  System.SysUtils, CfBeta.Untangle;`r`n" },
    # the LAST entry before `;` (the leaf is already listed, so nothing is added after it)
    @{ N = 'last'; In = "uses`r`n  System.SysUtils,`r`n  CfBeta.Untangle,`r`n  CfBeta;";
       Out = "uses`r`n  System.SysUtils,`r`n  CfBeta.Untangle;`r`n" },
    @{ N = 'leading-last'; In = "uses`r`n  System.SysUtils`r`n  , CfBeta.Untangle`r`n  , CfBeta;";
       Out = "uses`r`n  System.SysUtils`r`n  , CfBeta.Untangle;`r`n" },
    # W6 C5: a non-conditional directive ({$REGION}/{$ENDREGION}/{$WARN}/{$HINTS}/{$MESSAGE}) in the clause is trivia, kept byte for byte
    @{ N = 'c5-warn-last'; In = "uses`r`n  System.SysUtils {`$WARN SYMBOL_PLATFORM OFF},`r`n  CfBeta;";
       Out = "uses`r`n  System.SysUtils {`$WARN SYMBOL_PLATFORM OFF},`r`n  CfBeta.Untangle;`r`n" },
    @{ N = 'c5-region-only'; In = "uses {`$REGION 'peer'}`r`n  CfBeta {`$ENDREGION};";
       Out = "uses {`$REGION 'peer'}`r`n  CfBeta.Untangle {`$ENDREGION};`r`n" },
    @{ N = 'c5-hints-last'; In = "uses`r`n  System.SysUtils, {`$HINTS OFF}`r`n  CfBeta;";
       Out = "uses`r`n  System.SysUtils, {`$HINTS OFF}`r`n  CfBeta.Untangle;`r`n" },    @{ N = 'last-comment'; In = "uses`r`n  System.SysUtils,`r`n  CfBeta.Untangle,`r`n  // note`r`n  CfBeta;";
       Out = "uses`r`n  System.SysUtils,`r`n  CfBeta.Untangle;`r`n"; Keep = "  CfBeta.Untangle;`r`n  // note`r`n`r`n" }
  )
  foreach ($k in $cases) {
    $tag  = 'variant-' + $k.N
    $root = Join-Path $WorkDir $tag
    if (Test-Path $root) { [IO.Directory]::Delete($root, $true) }
    [void](New-Item -ItemType Directory -Force $root)
    Get-ChildItem (Join-Path $Fixtures 'commentclause') -File | ForEach-Object { Copy-Item $_.FullName (Join-Path $root $_.Name) }
    [IO.File]::WriteAllText((Join-Path $root 'CfAlpha.pas'), $base.Replace($old, $k.In), [Text.Encoding]::ASCII)
    $db = Join-Path $WorkDir ($tag + '.sqlite')
    if (Test-Path $db) { [IO.File]::Delete($db) }
    $proj = Join-Path $root 'CommentClause.dproj'
    & { $ErrorActionPreference = 'Continue'; & $Exe index --project $proj --db $db *> (Join-Path $WorkDir ($tag + '-index.log')) }
    $n, $raw = Get-CycleCount $db
    Check "$($k.N): control -- the cycle exists before the plan" ($raw -match '(?i)cfalpha' -and $raw -notmatch 'No circular') ''
    $plan = Get-Plan $db $tag
    Check "$($k.N): verdict mechanical, no refusal" ($plan.Dump -match "verdict=mechanical`trefusals=`t") $plan.Dump.Trim()
    $fo = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File $Follower -PlanFile $plan.File -Cycle 1 2>&1 | ForEach-Object { "$_" } } | Out-String
    Check "$($k.N): follower applies every step (exit 0)" ($LASTEXITCODE -eq 0) ($fo.Trim() -replace "`r?`n", ' | ')
    $after = [IO.File]::ReadAllText((Join-Path $root 'CfAlpha.pas'))
    $got   = [regex]::Match($after, '(?s)(?<=implementation\r\n\r\n)uses.*?;[^\r\n]*\r\n').Value
    Check "$($k.N): applied clause is exactly the expected text" ($got -ceq $k.Out) ("got [" + ($got -replace "`r`n", '\n') + "]")
    if ($k.Keep) { Check "$($k.N): the comment line survives right after the clause" $after.Contains($k.Keep) '' }
    & { $ErrorActionPreference = 'Continue'; & $Exe index --project $proj --db $db *> (Join-Path $WorkDir ($tag + '-reindex.log')) }
    $n2, $raw2 = Get-CycleCount $db
    Check "$($k.N): after the plan, no cycle" ($raw2 -match 'No circular') ($raw2.Trim() -replace "`r?`n", ' | ')
  }
} finally {
  Remove-Scratch
}

if ($script:Failed) { Write-Host 'run_cyclefix_clause_edits: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_cyclefix_clause_edits: PASS' -ForegroundColor Green
exit 0
