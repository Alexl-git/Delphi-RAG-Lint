<#
  run_q2rules.ps1 -- v162 lane Q2RULES (scope row 23): the `data-clump` (G-58) and `speculative-generality`
  (G-59) project rules, and the G-52 estimated-repair-time line of lint-all.

  Fixtures: tests\lint-project\q2rules\ -- uClumpPos / uSpecPos carry the findings (a line tagged
  "// EXPECT <rule>" must carry exactly one finding of that rule, nothing else may fire);
  uClumpNeg (+ uClumpMandated, FP-F2 1.67: event / interface / override signatures) / uSpecNeg are the NEGATIVE fixtures (every near miss: two shared parameters, overloads of one
  name, a third parameter of another type, two implementors, two descendants, an unused interface).

  Per rule:
    RUN 1 lint-all --rule <id> on the positive unit      exactly the EXPECT lines fire
                                                         (POSITIVE CONTROL: an engine without the rule, or with it
                                                         switched off, finds nothing and fails here)
    RUN 2 plain lint-all on the same index               speculative-generality ships OFF: nothing; data-clump is ON by
                                                         default since 1.67 (DEFAULTS167): the same lines as RUN 1
    RUN 3 lint-all --enable <id>                         ON through the config path: same findings as RUN 1
    RUN 4 lint-all --rule <id> on the negative unit      nothing (the negative fixture)
  G-52:
    RUN 5 lint-all --rule data-clump (text)              prints one 'estimated repair time ~15 min over 1 finding(s)'
                                                         line, worded as an estimate
    RUN 6 lint-all --rule data-clump on the negative     no repair-time line when there are no findings
    RUN 7 speculative-generality text run               : 2 x 10 min = 'estimated repair time ~20 min'

  Usage: pwsh -File tests\autotest\run_q2rules.ps1 [-Exe <drag-lint.exe>]
#>
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = "Stop"
$repo = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
Set-Location $repo
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$exePath = (Resolve-Path $Exe).Path
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $exePath = Get-HermeticEngine $exePath
$scratch = Join-Path C:\TEMP "draglint_q2rules_$PID"
$fix     = Join-Path $repo 'tests\lint-project\q2rules'
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}
function Parse-Findings([string[]]$Raw) {
  $txt = ($Raw -join "`n"); $b = $txt.IndexOf('[')
  $out = @(); if ($b -ge 0) { try { $out = @(($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $out = @() } }
  if ($null -eq $out) { $out = @() }
  return ,@($out)
}
function RuleFindings([string]$Db, [string]$Rule, [string[]]$Extra) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $Db --library-db none @Extra --format json 2>$null }
  return ,@((Parse-Findings $raw) | Where-Object { $_.rule -eq $Rule })
}
function Expected([string]$File, [string]$Rule) {
  $keys = @()
  $lines = [IO.File]::ReadAllLines($File)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match "//\s*EXPECT\s+$([regex]::Escape($Rule))\b") { $keys += ('{0}' -f ($i + 1)) }
  }
  return @($keys)
}
function Index-Fixture([string[]]$Files, [string]$Name) {
  $src = Join-Path $scratch $Name
  [void](New-Item -ItemType Directory -Force -Path $src)
  foreach ($f in $Files) { Copy-Item (Join-Path $fix $f) $src }
  $db = Join-Path $scratch "$Name.sqlite"
  & { $ErrorActionPreference = 'Continue'; & $exePath index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check "index $Name exits 0" ($LASTEXITCODE -eq 0)
  return $db
}
try {
  $posClump = Index-Fixture @('uClumpPos.pas') 'clumppos'
  $negClump = Index-Fixture @('uClumpNeg.pas', 'uClumpMandated.pas') 'clumpneg'
  $posSpec  = Index-Fixture @('uSpecPos.pas')  'specpos'
  $negSpec  = Index-Fixture @('uSpecNeg.pas')  'specneg'

  # ON by default since 1.67 (DEFAULTS167); speculative-generality stays OFF
  $OnNow = @('data-clump')
  $cases = @(
    @{ Rule = 'data-clump';             Pos = $posClump; Neg = $negClump; File = 'uClumpPos.pas' },
    @{ Rule = 'speculative-generality'; Pos = $posSpec;  Neg = $negSpec;  File = 'uSpecPos.pas' })
  # positive-control: data-clump
  # positive-control: speculative-generality
  foreach ($c in $cases) {
    $rule = $c.Rule
    $want = @(Expected (Join-Path $fix $c.File) $rule)
    Check "CONTROL [$rule] the positive fixture names its expectations" ($want.Count -ge 1) "$($want.Count) EXPECT line(s)"

    $hits = RuleFindings $c.Pos $rule @('--rule', $rule)
    $hits | ForEach-Object { Write-Host ("    {0}:{1} [{2}] {3}" -f (Split-Path $_.file_path -Leaf), $_.start_line, $_.severity, $_.message) -ForegroundColor DarkGray }
    $got = @($hits | ForEach-Object { [string][int]$_.start_line } | Sort-Object)
    Check "RUN 1 [$rule] exactly the EXPECT lines fire (positive control)" (($got -join ',') -eq (($want | Sort-Object) -join ',')) "got [$($got -join ',')] want [$($want -join ',')]"
    Check "RUN 1 [$rule] severity is hint" (@($hits | Where-Object { $_.severity -ne 'hint' }).Count -eq 0)

    $off = RuleFindings $c.Pos $rule @()
    if ($OnNow -contains $rule) {
      $offGot = @($off | ForEach-Object { [string][int]$_.start_line } | Sort-Object)
      Check "RUN 2 [$rule] plain lint-all: the rule is ON by default (1.67 DEFAULTS167), exactly the EXPECT lines" (($offGot -join ',') -eq (($want | Sort-Object) -join ',')) "got [$($offGot -join ',')] want [$($want -join ',')]"
    } else {
      Check "RUN 2 [$rule] plain lint-all: the rule ships OFF" ($off.Count -eq 0) "$($off.Count) finding(s)"
    }

    $on = RuleFindings $c.Pos $rule @('--enable', $rule)
    Check "RUN 3 [$rule] --enable turns it on (same lines as --rule)" (($on.Count -eq $hits.Count) -and ($on.Count -ge 1)) "$($on.Count) vs $($hits.Count)"

    $neg = RuleFindings $c.Neg $rule @('--rule', $rule)
    Check "RUN 4 [$rule] the negative fixture stays silent" ($neg.Count -eq 0) "$($neg.Count) finding(s)"
  }

  # message content of the two rules
  $clump = RuleFindings $posClump 'data-clump' @('--rule', 'data-clump')
  Check 'MSG data-clump names the three parameters and the routines' (
    ($clump.Count -eq 1) -and ($clump[0].message -match 'pleft: integer') -and ($clump[0].message -match 'ptop: integer') -and
    ($clump[0].message -match 'pwidth: integer') -and ($clump[0].message -match 'BetaBox') -and ($clump[0].message -match 'GammaBox')) "$($clump | ForEach-Object { $_.message })"
  $spec = RuleFindings $posSpec 'speculative-generality' @('--rule', 'speculative-generality')
  Check 'MSG speculative-generality names the single heir of both kinds' (
    (@($spec | Where-Object { $_.message -match 'IOnlyOne' -and $_.message -match 'TOnlyOne' }).Count -eq 1) -and
    (@($spec | Where-Object { $_.message -match 'TLonelyBase' -and $_.message -match 'TLonelyHeir' }).Count -eq 1))

  # G-52 estimated repair time (text output; the note goes to stdout)
  $txt = & { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $posClump --library-db none --rule data-clump 2>&1 | ForEach-Object { "$_" } }
  $line = @($txt | Where-Object { $_ -like '*estimated repair time*' })
  Check 'RUN 5 data-clump: one estimated-repair-time line, ~15 min over 1 finding(s)' (($line.Count -eq 1) -and ($line[0] -match '~15 min over 1 finding\(s\)')) "$($line -join ' | ')"
  Check 'RUN 5 the line is worded as an estimate, not a measurement' (($line.Count -eq 1) -and ($line[0] -match 'ESTIMATES, not a measurement'))
  $txtNeg = & { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $negClump --library-db none --rule data-clump 2>&1 | ForEach-Object { "$_" } }
  Check 'RUN 6 no finding, no repair-time line' (@($txtNeg | Where-Object { $_ -like '*estimated repair time*' }).Count -eq 0)
  $txtSpec = & { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $posSpec --library-db none --rule speculative-generality 2>&1 | ForEach-Object { "$_" } }
  $lineSpec = @($txtSpec | Where-Object { $_ -like '*estimated repair time*' })
  Check 'RUN 7 speculative-generality: 2 findings x 10 min = ~20 min' (($lineSpec.Count -eq 1) -and ($lineSpec[0] -match '~20 min over 2 finding\(s\)')) "$($lineSpec -join ' | ')"
} finally {
  if (Test-Path $scratch) { [IO.Directory]::Delete($scratch, $true) }
}
Write-Host ''
if ($script:fail) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'RESULT: PASS' -ForegroundColor Green; exit 0
