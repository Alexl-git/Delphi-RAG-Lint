# 1.67 TAILS167 R8: the former `dl:serial` quarantine marker of this runner is gone. Its only reason
#   was the staging of repo rules\ into the SHARED <exeDir>\rules (read by every other runner of
#   the same exe; a concurrent copy hung a battery runner 30 min and failed run_store_tests under
#   -Jobs 8). The staging now goes to a PRIVATE per-run folder and every `lint` call gets
#   `--rules-dir <private>`; <exeDir>\rules is never written (guard:
#   tests\autotest\run_v167_lint_tests_concurrent.ps1). No other shared state is written.
<#
  run_lint_tests.ps1 -- TDD harness for drag-lint lint rules (external .scm + built-ins).

  For each tests\lint\*.pas and *.dfm that has a sibling *.expected file, runs
  `drag-lint lint <file> --json` and checks the findings against expectations.
  (.dfm fixtures cover the DFM grammar path: valid forms must be clean, only a
  genuinely malformed DFM may surface a parser-error.)

  .expected format (one directive per line; blank lines and #-comments ignored):
      <rule-id> <line>      -> a finding with this rule id at this 1-based line MUST be present
      !<rule-id>            -> NO finding with this rule id may appear anywhere in the file
      none                  -> the file must produce ZERO findings of ANY rule (clean fixture)

  Before running, the script copies repo rules\*.scm and *.json into a private folder
  (%TEMP%\run_lint_tests-<pid>-<id>\rules, deleted at the end) and passes it to every
  `lint` call as `--rules-dir`, so the exe loads the repo rules without anything being
  written next to it. builtin-symbols.txt is read by the engine from <exe-dir>\rules
  only; when the repo copy differs from that one a single `WARN:` line names both paths.

  Usage:
    pwsh -File tests\lint\run_lint_tests.ps1
    pwsh -File tests\lint\run_lint_tests.ps1 -Exe path\to\drag-lint.exe -Filter empty-*
#>
[CmdletBinding()]
param(
  [string]$Exe    = "third_party\dll-win64\drag-lint.exe",
  [string]$Rules  = "rules",
  [string]$Tests  = "tests\lint",
  [string]$Filter = "*"
)

$ErrorActionPreference = "Stop"
$repo = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
Set-Location $repo

$exePath = (Resolve-Path $Exe).Path
$exeDir  = Split-Path $exePath -Parent
$rulesSrc = (Resolve-Path $Rules).Path

# --- stage the rules in a PRIVATE per-run folder (never <exe-dir>\rules: it is shared) ---
$stage = Join-Path ([IO.Path]::GetTempPath()) ("run_lint_tests-{0}-{1}" -f $PID, [guid]::NewGuid().ToString('N').Substring(0, 8))
$stageRules = Join-Path $stage "rules"
$exitCode = 1
try {
  [void][IO.Directory]::CreateDirectory($stageRules)
  Copy-Item (Join-Path $rulesSrc "*.scm")  $stageRules -Force
  Copy-Item (Join-Path $rulesSrc "*.json") $stageRules -Force

  # The engine reads builtin-symbols.txt from <exe-dir>\rules whatever --rules-dir says: not ours to write.
  $bsSrc = Join-Path $rulesSrc "builtin-symbols.txt"
  $bsExe = Join-Path (Join-Path $exeDir "rules") "builtin-symbols.txt"
  if (Test-Path -LiteralPath $bsSrc) {
    $bsSame = (Test-Path -LiteralPath $bsExe) -and ((Get-FileHash -LiteralPath $bsSrc).Hash -eq (Get-FileHash -LiteralPath $bsExe).Hash)
    if (-not $bsSame) {
      Write-Host ("WARN: builtin-symbols.txt differs -- repo '{0}' vs engine '{1}'; the engine reads the engine copy (this runner never writes <exe-dir>\rules)" -f $bsSrc, $bsExe)
    }
  }

  $pass = 0; $fail = 0; $failed = @()

  $fixtures = Get-ChildItem -Path (Join-Path $Tests "*.pas"),(Join-Path $Tests "*.dfm") | Where-Object { $_.BaseName -like $Filter }
  foreach ($pas in $fixtures) {
    # Prefer <file>.expected (full-name sibling) so .dfm companion files can have
    # their own expectations separate from the matching .pas fixture.
    $expFile = $pas.FullName + ".expected"
    if (-not (Test-Path $expFile)) { $expFile = [IO.Path]::ChangeExtension($pas.FullName, ".expected") }
    if (-not (Test-Path $expFile)) { continue }

    # Per-fixture config: if <fixture>.config.json exists, pass it via --config so
    # config-driven rules (param_prefix, keyword_case, short_identifier_check) can be
    # exercised. Without it the CLI uses built-in defaults.
    $cfgFile = [IO.Path]::ChangeExtension($pas.FullName, ".config.json")
    if (Test-Path $cfgFile) {
      $raw = & { $ErrorActionPreference = 'Continue'; & $exePath lint $pas.FullName --config $cfgFile --rules-dir $stageRules --json 2>$null }
    } else {
      $raw = & { $ErrorActionPreference = 'Continue'; & $exePath lint $pas.FullName --rules-dir $stageRules --json 2>$null }
    }
    $findings = @()
    try { $findings = ($raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch { $findings = @() }
    if ($null -eq $findings) { $findings = @() }

    # actual set of "rule:line" and the set of rule ids present
    $actualPairs = @{}
    $actualRules = @{}
    foreach ($f in $findings) {
      $actualPairs["$($f.rule):$($f.start_line)"] = $true
      $actualRules[$f.rule] = $true
    }

    $problems = @()
    $directives = Get-Content $expFile | Where-Object { $_.Trim() -ne "" -and -not $_.Trim().StartsWith("#") }
    foreach ($d in $directives) {
      $t = $d.Trim()
      if ($t -eq "none") {
        if ($findings.Count -gt 0) {
          $problems += "expected NO findings, got $($findings.Count): " + (($findings | ForEach-Object { "$($_.rule):$($_.start_line)" }) -join ", ")
        }
      }
      elseif ($t.StartsWith("!")) {
        $body = $t.Substring(1).Trim()
        $bparts = $body -split "\s+"
        if ($bparts.Count -ge 2) {
          # !<rule> <line>  -> that exact (rule,line) pair must be ABSENT
          $rid = $bparts[0]; $line = $bparts[1]
          if ($actualPairs.ContainsKey("${rid}:${line}")) { $problems += "rule '$rid' should NOT fire at line $line but did" }
        } else {
          # !<rule>  -> that rule must not fire anywhere
          $rid = $body
          if ($actualRules.ContainsKey($rid)) { $problems += "rule '$rid' should NOT fire but did" }
        }
      }
      else {
        $parts = $t -split "\s+"
        $rid = $parts[0]; $line = $parts[1]
        if (-not $actualPairs.ContainsKey("${rid}:${line}")) {
          $problems += "missing expected '$rid' at line $line"
        }
      }
    }

    if ($problems.Count -eq 0) {
      $pass++
      Write-Host ("PASS  " + $pas.Name)
    } else {
      $fail++
      $failed += $pas.Name
      Write-Host ("FAIL  " + $pas.Name) -ForegroundColor Red
      foreach ($p in $problems) { Write-Host ("        " + $p) -ForegroundColor Red }
      if ($findings.Count -gt 0) {
        Write-Host ("        actual: " + (($findings | ForEach-Object { "$($_.rule):$($_.start_line)" }) -join ", "))
      } else {
        Write-Host ("        actual: (none)")
      }
    }
  }

  Write-Host ""
  Write-Host ("lint-tests: $pass pass / $fail fail / " + ($pass + $fail) + " total")
  $exitCode = if ($fail -gt 0) { 1 } else { 0 }
} finally {
  if (Test-Path -LiteralPath $stage) { try { [IO.Directory]::Delete($stage, $true) } catch { $null = $_ } }
}
exit $exitCode
