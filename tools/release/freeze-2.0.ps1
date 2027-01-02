#Requires -Version 7.3
<#
  freeze-2.0.ps1 -- the 2.0.0 index freeze as ONE script run on a worktree (lane FREEZEPREP).

    pwsh -NoProfile -File tools\release\freeze-2.0.ps1 -Wt <worktree> -Date <yyyy-mm-dd> [-DryRun]

  -Wt      the worktree to freeze (its own build is used; nothing outside it is written except a log in the temp folder, tools\lib\WorkTemp.ps1)
  -Date    the release date written into CHANGELOG.md ("## v2.0.0 -- <date>")
  -DryRun  builds nothing when an engine exists, writes nothing, and lists every replacement it would make
           (file:line, old -> new) plus the steps it would run afterwards.

  What it does, in order (each step is idempotent: a second run changes nothing):
    1. builds the engine (build\build_draglint_win64.bat -NoStage) and reads `rules --json`:
       total, default-on, built-in (source builtin), external (source scm), fixable, categories;
    2. writes those counts where the docs-sync guard and the docrules catalog read them: README.md, INSTALL.md,
       docs\INSTALL.md, docs\wiki\*.md (the guard's own claim patterns), tests\dltester\common\DLT.RuleCounts.pas,
       tests\dltester\areas\t5as4\DLT.T5as4.DocrulesCatalog.pas (EXPECTED_BUILTINS);
    3. DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION, DRAGLINT_RESOLVER_VERSION = 2.0.0; the plugin version strings;
       src\tools\dl-console\dl-console-ver.h;
    4. CHANGELOG.md {{DATE}} {{RULES_TOTAL}} {{RULES_ON}} and the same placeholders in C:\TEMP\rel-2.0.0-notes\NOTES.md;
    5. "1.71" -> "2.0" in README.md, docs\AI-USAGE.md, docs\wiki\*.md, features\entries\*.json and the --help text
       (src\cli\DRagLint.CLI.HelpText.pas); never CHANGELOG.md, docs\handoffs or tests;
    6. rebuilds the engine, re-pins tests\extractor-version.baseline and tests\resolver-version.baseline from what the
       guards print (a bump 1.70.1-alpha -> 2.0.0, no re-parse beyond the one the bump already means);
    7. featuregen normalise, build --all, check --level full;
    8. runs the docs-sync guard (DLTester t4gs3), the t4fs1 ExtractorVersionGuard and t4cs5 ResolverVersionGuard tests (tests\battery.bat run), and the DLTester twin t5as4 (DocrulesCatalog).

  Exit 0 = every step passed and all four guards are green; 1 = something failed (named above the last line).
  Not automated: the commit (do it with a pathspec), and the owner steps of the release notes.
  Encoding: this file and every file it edits keep their own bytes and line endings (UTF-8 without BOM round trip).
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$Wt,
  [Parameter(Mandatory)][ValidatePattern('^\d{4}-\d{2}-\d{2}$')][string]$Date,
  [switch]$DryRun
)
$null = & (Join-Path $PSScriptRoot '..\lib\WorkTemp.ps1') # TEMP is never the user temp folder
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Wt = (Resolve-Path -LiteralPath $Wt).Path
$Version = '2.0.0'
$NotesFile = 'C:\TEMP\rel-2.0.0-notes\NOTES.md'
$enc = [Text.UTF8Encoding]::new($false)
$script:Changes = [Collections.Generic.List[string]]::new()
$script:Problems = [Collections.Generic.List[string]]::new()
$script:Dirty = [Collections.Generic.List[string]]::new()

function Say([string]$m) { Write-Host $m }
function Problem([string]$m) { $script:Problems.Add($m); Write-Host "PROBLEM: $m" -ForegroundColor Red }
function RelPath([string]$p) { if ($p.StartsWith($Wt, [StringComparison]::OrdinalIgnoreCase)) { $p.Substring($Wt.Length).TrimStart('\') } else { $p } }
function Read-Text([string]$p) { $enc.GetString([IO.File]::ReadAllBytes($p)) }
function Short([string]$s) { $t = ($s -replace '\s+', ' '); if ($t.Length -gt 60) { $t.Substring(0, 57) + '...' } else { $t } }

# Replace every match of Pattern in one file. $Replace is a scriptblock ($m) returning the new text of the whole match.
# Records "file:line: old -> new" for each match whose text changes; writes the file unless -DryRun.
function Edit-Text {
  param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Pattern,
        [Parameter(Mandatory)][scriptblock]$Replace, [switch]$Require, [string]$Options = 'None')
  if (-not (Test-Path -LiteralPath $Path)) { if ($Require) { Problem "missing file $Path" }; return }
  $text = Read-Text $Path
  $rel = RelPath $Path
  $script:nHits = 0; $script:nChanged = 0
  $new = [regex]::Replace($text, $Pattern, [Text.RegularExpressions.MatchEvaluator]{
      param($m)
      $r = [string](& $Replace $m)
      if ($r -cne $m.Value) {
        $line = ($text.Substring(0, $m.Index) -split "`n").Count
        $script:Changes.Add(("{0}:{1}: '{2}' -> '{3}'" -f $rel, $line, (Short $m.Value), (Short $r)))
        $script:nChanged++
      }
      $script:nHits++
      $r
    }, [Text.RegularExpressions.RegexOptions]$Options)
  if ($Require -and $script:nHits -eq 0) { Problem "pattern not found in ${rel}: $Pattern" }
  if ($new -cne $text -and -not $DryRun) {
    [IO.File]::WriteAllBytes($Path, $enc.GetBytes($new))
    if (-not $script:Dirty.Contains($rel)) { $script:Dirty.Add($rel) }
  }
  elseif ($new -cne $text -and -not $script:Dirty.Contains($rel)) { $script:Dirty.Add($rel) }
}

function Invoke-Build {
  $exe = Join-Path $Wt 'src\cli\Win64\Debug\drag-lint.exe'
  $bat = Join-Path $env:TEMP ("freeze-build-{0}.bat" -f $PID)
  $log = Join-Path $env:TEMP ("freeze-build-{0}.log" -f $PID)
  $lines = @('@echo off',
    ('cd /d "{0}"' -f $Wt),
    'call build\rsvars64.bat',
    'call build\build_draglint_win64.bat -NoStage',
    'echo BUILD_EXITCODE=%ERRORLEVEL%')
  [IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  Say "build: $bat (log $log)"
  $p = Start-Process -FilePath cmd.exe -ArgumentList '/c', "`"$bat`"" -RedirectStandardOutput $log -NoNewWindow -Wait -PassThru
  [IO.File]::Delete($bat)
  $tail = Get-Content -LiteralPath $log -Raw
  $ok = ($tail -match 'BUILD_EXITCODE=0') -and ($tail -notmatch '\[dcc\d*\] Error') -and (Test-Path -LiteralPath $exe)
  if (-not $ok) { Problem "engine build failed, read $log (BUILD_EXITCODE=0 and no [dcc] Error required)"; return $null }
  Say "build: OK ($exe)"
  $exe
}

function Invoke-Guard([string]$Name, [string[]]$GuardArgs) {
  $script = Join-Path $Wt $Name
  Push-Location 'C:\TEMP'
  try { $out = (& $script run @GuardArgs 2>&1 | Out-String) } finally { Pop-Location }
  [pscustomobject]@{ Exit = $LASTEXITCODE; Out = $out }
}

# ---- 1. engine and live catalog ---------------------------------------------------------------------------------
$exe = Join-Path $Wt 'src\cli\Win64\Debug\drag-lint.exe'
if ($DryRun -and (Test-Path -LiteralPath $exe)) { Say "dry run: using the existing engine $exe" }
else { if ($DryRun) { Say 'dry run: no engine yet, building one to read the catalog' }; $exe = Invoke-Build; if (-not $exe) { exit 1 } }
$env:DRAGLINT_EXE = $exe
$json = (& $exe rules --json 2>$null | Out-String) | ConvertFrom-Json
$rules = @($json.rules)
$c = [ordered]@{
  total    = [int]$json.summary.total
  on       = @($rules | Where-Object { $_.default_enabled }).Count
  builtin  = @($rules | Where-Object { $_.source -eq 'builtin' }).Count
  external = @($rules | Where-Object { $_.source -eq 'scm' }).Count
  fixable  = @($rules | Where-Object { $_.fixable }).Count
  cats     = @($rules | Group-Object category).Count
}
Say ("counts: total={0} on={1} builtin={2} external={3} fixable={4} categories={5}" -f $c.total, $c.on, $c.builtin, $c.external, $c.fixable, $c.cats)
if ($c.total -le 0 -or ($c.builtin + $c.external) -ne $c.total) { Problem "catalog does not add up: $($c.builtin) + $($c.external) <> $($c.total)"; exit 1 }

# ---- 2. rule counts in the docs and tests -----------------------------------------------------------------------
$countDocs = @('README.md', 'INSTALL.md', 'docs\INSTALL.md') | ForEach-Object { Join-Path $Wt $_ } | Where-Object { Test-Path -LiteralPath $_ }
$countDocs += @(Get-ChildItem -LiteralPath (Join-Path $Wt 'docs\wiki') -Filter '*.md' -File | ForEach-Object { $_.FullName })
# the guard's own claim patterns (tests\autotest\run_docs_sync_guard.ps1 check 2), with \s so a wrapped claim is seen
$claims = @(
  @{ rx = '\b(\d{2,4})(\s+rules\b)';                                                        v = $c.total },
  @{ rx = '\b(\d{1,4})(\s+(?:with an auto-fix|with auto-fix|autofixable|fixable)\b)';       v = $c.fixable },
  @{ rx = '\b(\d{1,4})(\s+enabled by default\b)';                                           v = $c.on },
  @{ rx = '\b(\d{1,3})(\s+categor(?:y|ies)\b)';                                             v = $c.cats },
  @{ rx = '\b(\d{1,4})(\s+(?:are\s+)?built-in\b)';                                          v = $c.builtin },
  @{ rx = '\b(\d{1,4})(\s+(?:are\s+)?external\b)';                                          v = $c.external },
  # wordings featuregen check C (G-6) reads that the guard's patterns miss: '631 lint rules' (3+ digits: a wave of '50 lint rules' is history), '631-rule catalog', '491 on by default'
  @{ rx = '\b(\d{3,4})(\s+lint rules\b)';                                                   v = $c.total },
  @{ rx = '\b(\d{2,4})(-rule\b)';                                                           v = $c.total },
  @{ rx = '\b(\d{1,4})(\s+on by default\b)';                                                v = $c.on })
foreach ($d in $countDocs) {
  foreach ($cl in $claims) {
    $want = [string]$cl.v
    Edit-Text -Path $d -Pattern $cl.rx -Replace ({ param($m) $want + $m.Groups[2].Value }.GetNewClosure())
  }
}
$rc = Join-Path $Wt 'tests\dltester\common\DLT.RuleCounts.pas'
foreach ($k in @(@('RULES_EXPECT_TOTAL', $c.total), @('RULES_EXPECT_FIXABLE', $c.fixable), @('RULES_EXPECT_ON', $c.on))) {
  $name = $k[0]; $val = [string]$k[1]
  Edit-Text -Path $rc -Require -Pattern ("(\b$name\s*=\s*)\d+") -Replace ({ param($m) $m.Groups[1].Value + $val }.GetNewClosure())
  # the doc comment above each constant gets the freeze figure appended once, so comment and constant agree
  Edit-Text -Path $rc -Require -Pattern ("(?:; 2\.0\.0 freeze: \d+)?(\.</summary>)(?=\r?\n\s*$name\b)") `
    -Replace ({ param($m) "; 2.0.0 freeze: $val" + $m.Groups[1].Value }.GetNewClosure())
}
Edit-Text -Path (Join-Path $Wt 'tests\dltester\areas\t5as4\DLT.T5as4.DocrulesCatalog.pas') -Require `
  -Pattern '(?m)^(\s*EXPECTED_BUILTINS\s*=\s*)\d+(?:\s*\+\s*\d+)*(?=[ \t]*;)' `
  -Replace ({ param($m) $m.Groups[1].Value + [string]$c.builtin }.GetNewClosure())

# ---- 3. version strings -----------------------------------------------------------------------------------------
$model = Join-Path $Wt 'src\core\DRagLint.Core.Model.pas'
foreach ($n in @('DRAGLINT_VERSION', 'DRAGLINT_EXTRACTOR_VERSION', 'DRAGLINT_RESOLVER_VERSION')) {
  Edit-Text -Path $model -Require -Pattern ("(\b$n\s*=\s*')[^']+(')") -Replace { param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value }
}
foreach ($f in @('src\delphi-plugin\DragLint.Plugin.Editor.pas', 'src\delphi-plugin\DragLint.Plugin.UsagesForm.pas')) {
  Edit-Text -Path (Join-Path $Wt $f) -Require -Pattern "'v\d+\.\d+\.\d+(?:-alpha|-beta)?(?= \(BPL built |')" -Replace { param($m) "'v$Version" }
}
# the console's version header is generated from DRAGLINT_VERSION by build\make_console_res.ps1; written here the same way
$verH = Join-Path $Wt 'src\tools\dl-console\dl-console-ver.h'
$vp = $Version.Split('.')
$header = "/* GENERATED by build\make_console_res.ps1 from DRAGLINT_VERSION (src\core\DRagLint.Core.Model.pas); do not edit. */`r`n" +
  "#define DL_VER_NUMERIC $($vp[0]),$($vp[1]),$($vp[2]),0`r`n#define DL_VER_TEXT `"$Version\0`"`r`n"
if ((Test-Path -LiteralPath $verH) -and ((Read-Text $verH) -cne $header)) {
  $script:Changes.Add("src\tools\dl-console\dl-console-ver.h: version header -> $Version")
  if (-not $DryRun) { [IO.File]::WriteAllBytes($verH, $enc.GetBytes($header)); $script:Dirty.Add('src\tools\dl-console\dl-console-ver.h') }
}

# ---- 4. CHANGELOG and release notes placeholders -----------------------------------------------------------------
foreach ($f in @((Join-Path $Wt 'CHANGELOG.md'), $NotesFile)) {
  if (-not (Test-Path -LiteralPath $f)) { Problem "missing $f"; continue }
  $map = @{ '{{DATE}}' = $Date; '{{RULES_TOTAL}}' = [string]$c.total; '{{RULES_ON}}' = [string]$c.on }
  Edit-Text -Path $f -Pattern '\{\{(?:DATE|RULES_TOTAL|RULES_ON)\}\}' -Replace ({ param($m) $map[$m.Value] }.GetNewClosure())
}

# ---- 5. "1.71" -> "2.0" where it names this release -------------------------------------------------------------
$names = @('README.md', 'docs\AI-USAGE.md', 'src\cli\DRagLint.CLI.HelpText.pas') | ForEach-Object { Join-Path $Wt $_ }
$names += @(Get-ChildItem -LiteralPath (Join-Path $Wt 'docs\wiki') -Filter '*.md' -File | ForEach-Object { $_.FullName })
$names += @(Get-ChildItem -LiteralPath (Join-Path $Wt 'features\entries') -Filter '*.json' -File | ForEach-Object { $_.FullName })
foreach ($f in $names) { Edit-Text -Path $f -Pattern '(?<![\d.])1\.71(?!\.?\d)' -Replace { '2.0' } }

# ---- report the plan ---------------------------------------------------------------------------------------------
Say ''
Say ("{0}: {1} replacement(s) in {2} file(s)" -f $(if ($DryRun) { 'DRY RUN would make' } else { 'made' }), $script:Changes.Count, $script:Dirty.Count)
foreach ($ch in $script:Changes) { Say "  $ch" }
if ($DryRun) {
  Say ''
  Say 'dry run: then it would rebuild the engine, re-pin the extractor / resolver baselines, run featuregen (normalise, build --all, check --level full) and the four guards.'
  if ($script:Problems.Count) { Say "dry run problems: $($script:Problems.Count)"; exit 1 }
  exit 0
}
if ($script:Problems.Count) { Say "stopping: $($script:Problems.Count) problem(s) above"; exit 1 }

# ---- 6. rebuild with the new version and re-pin the baselines ----------------------------------------------------
$exe = Invoke-Build; if (-not $exe) { exit 1 }
$env:DRAGLINT_EXE = $exe
$ver = (& $exe --version 2>&1 | Out-String).Trim()
Say "engine says: $ver"
if ($ver -notmatch [regex]::Escape($Version)) { Problem "engine reports '$ver', expected $Version" }

function Update-Baseline([string]$GuardRel, [string]$BaselineRel, [string]$What, [string[]]$GuardExtra = @()) {
  $r = Invoke-Guard $GuardRel (@('--exe', $exe) + $GuardExtra)
  $m = [regex]::Match($r.Out, 'update the baseline to:?\s*(\S+\|[0-9a-f]{64})')
  if (-not $m.Success) {
    if ($r.Exit -eq 0) { Say "$What baseline: already pinned"; return }
    Problem "$What guard is red and prints no baseline line:`n$(($r.Out -split "`n" | Select-String 'FAIL' | Select-Object -First 3) -join "`n")"
    return
  }
  $newLine = $m.Groups[1].Value
  $path = Join-Path $Wt $BaselineRel
  $text = Read-Text $path
  $nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
  $am = [regex]::Matches($text, '(?m)^(?!#)(\S+\|[0-9a-f]{64})[ \t]*\r?$')
  if ($am.Count -ne 1) { Problem "$BaselineRel has $($am.Count) active lines, expected 1"; return }
  $old = $am[0].Groups[1].Value
  $block = "# $Date freeze $Version : $What version -> $Version for the 2.0.0 release (one bump, every index re-parses / re-resolves once; freeze-2.0.ps1)." + $nl +
    "# superseded: $old" + $nl + $newLine
  $text = $text.Substring(0, $am[0].Index) + $block + $text.Substring($am[0].Index + $am[0].Value.TrimEnd("`r").Length)
  [IO.File]::WriteAllBytes($path, $enc.GetBytes($text))
  $script:Dirty.Add($BaselineRel)
  Say "$What baseline: re-pinned -> $newLine"
}
Update-Baseline 'tests\battery.bat' 'tests\extractor-version.baseline' 'extractor' @('--include','t4fs1','--run','DLT.T4fs1.ExtractorVersionGuard')
Update-Baseline 'tests\battery.bat' 'tests\resolver-version.baseline' 'resolver' @('--include','t4cs5','--run','DLT.T4cs5.ResolverVersionGuard')

# ---- 7. featuregen ----------------------------------------------------------------------------------------------
. (Join-Path $Wt 'tools\featuregen-ensure.ps1')
$fg = Get-FeatureGenExe -Repo $Wt
# check B/C read the menu tree of the plugin project: its index must exist (gitignored, built here when missing)
$plugDb = Join-Path $Wt 'src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite'
if (-not (Test-Path -LiteralPath $plugDb)) {
  [IO.Directory]::CreateDirectory((Split-Path -Parent $plugDb)) | Out-Null
  $o = (& $exe index --project (Join-Path $Wt 'src\delphi-plugin\dclDragLintWizard.dproj') --db $plugDb 2>&1 | Out-String)
  if ($LASTEXITCODE -ne 0) { Problem "plugin index failed: $(($o -split "`n") | Select-Object -Last 3)" } else { Say 'plugin index: built' }
}
foreach ($a in @(@('normalise', '--repo', $Wt), @('build', '--all', '--repo', $Wt, '--engine', $exe), @('check', '--level', 'full', '--repo', $Wt, '--engine', $exe))) {
  $o = (& $fg @a 2>&1 | Out-String)
  if ($LASTEXITCODE -ne 0) { Problem "featuregen $($a[0]) failed: $((($o -split "`n") | Select-Object -Last 8) -join ' | ')" } else { Say "featuregen $($a[0]): OK" }
}

# ---- 8. the guards ----------------------------------------------------------------------------------------------
$guards = @(
  @{ n = 'docs-sync';          s = 'tests\battery.bat';                 a = @('--exe', $exe, '--include', 't4gs3') },  # DOCSYNCNAT24: the PS runner is retired; t4gs3 is the docs-sync twin
  @{ n = 'extractor-version';  s = 'tests\battery.bat';  a = @('--exe', $exe, '--include', 't4fs1', '--run', 'DLT.T4fs1.ExtractorVersionGuard') },
  @{ n = 'resolver-version';   s = 'tests\battery.bat';  a = @('--exe', $exe, '--include', 't4cs5', '--run', 'DLT.T4cs5.ResolverVersionGuard') },
  @{ n = 'docrules-catalog';   s = 'tests\battery.bat';                 a = @('--include', 't5as4', '--exe', $exe) })
foreach ($g in $guards) {
  $r = Invoke-Guard $g.s $g.a
  $stillPrints = $r.Out -match 'update the baseline to'
  if ($r.Exit -eq 0 -and -not $stillPrints) { Say ("guard {0}: GREEN" -f $g.n) }
  else { Problem ("guard {0}: RED (exit {1}): {2}" -f $g.n, $r.Exit, ((($r.Out -split "`n") | Where-Object { $_ -match 'FAIL|claims|mismatch' } | Select-Object -First 6) -join ' | ')) }
}
Say ''
Say "engine: $ver"
if ($script:Problems.Count) { Say "FREEZE FAILED: $($script:Problems.Count) problem(s)"; exit 1 }
Say "FREEZE OK: $($script:Dirty.Count) file(s) touched by the edit steps (git status lists the featuregen outputs too)"
exit 0
