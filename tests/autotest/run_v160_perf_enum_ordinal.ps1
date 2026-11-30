<#
  run_v160_perf_enum_ordinal.ps1 -- lane PERF (1.60 item 17).

  enum-ordinal-persisted was 22.7 s of a ~55 s cache-miss `lint <file>` on
  DRagLint.CLI.Export.pas (drag-lint's own 569-file index): it read EVERY ref
  of EVERY file (GetReferencesFromFile x 569, 885k rows) although a file with
  no persistence-sink ref cannot hold a witness. The rule now asks SQLite for
  the sink refs first (FindRefsNamingInFiles) and reads the full refs only of
  the files that have one.

  Observable: under DRAGLINT_PROFILE the rule prints
    enum-ordinal-persisted: scanned <n> of <m> file(s)
  on stderr. Fixture = the rule's own uEnumPersist.pas (has sinks) plus 20
  generated filler units with refs but no sink name.

    1  index exits 0
    2  the profile line is printed                       (RED before the fix)
    3  scanned 1 of 21                                    (RED before the fix)
    4  the findings equal the rule's trigger set: one warning per // TRIGGER
       marker of uEnumPersist.pas (3), all in that file (positive control: skipping files lost nothing)

  Usage: pwsh -File tests\autotest\run_v160_perf_enum_ordinal.ps1 [-Exe <drag-lint.exe>]
#>
param([string]$Exe = "third_party\dll-win64\drag-lint.exe")
$ErrorActionPreference = "Stop"
$repo = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$exePath = (Resolve-Path (Join-Path $repo $Exe) -ErrorAction SilentlyContinue)
if (-not $exePath) { $exePath = Resolve-Path $Exe }
$exePath = $exePath.Path
$fixture = Join-Path $repo 'tests\lint-project\enum-ordinal-persisted\uEnumPersist.pas'
$scratch = Join-Path C:\TEMP "draglint_v160_perf_eop_$PID"
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}
try {
  if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
  $src = Join-Path $scratch 'src'
  [void][System.IO.Directory]::CreateDirectory($src)
  Copy-Item $fixture $src
  for ($i = 1; $i -le 20; $i++) {
    $body = "unit uFiller$i;`r`n`r`ninterface`r`n`r`nuses System.SysUtils;`r`n`r`n" +
            "function Calc$i(A: Integer): string;`r`n`r`nimplementation`r`n`r`n" +
            "function Calc$i(A: Integer): string;`r`nbegin`r`n  Result:= IntToStr(A + $i) + Trim(' x ');`r`nend;`r`n`r`nend.`r`n"
    [System.IO.File]::WriteAllText((Join-Path $src "uFiller$i.pas"), $body, [System.Text.Encoding]::ASCII)
  }
  $db = Join-Path $scratch 'eop.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $exePath index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'index exits 0' ($LASTEXITCODE -eq 0) "exit=$LASTEXITCODE"

  $errFile = Join-Path $scratch 'lint.err'
  $jsonFile = Join-Path $scratch 'lint.json'
  $env:DRAGLINT_PROFILE = '1'
  $env:DRAGLINT_RULE_CACHE = '0'
  try {
    & { $ErrorActionPreference = 'Continue'; & $exePath lint (Join-Path $src 'uEnumPersist.pas') --db $db --rule enum-ordinal-persisted --json --output $jsonFile 2> $errFile } | Out-Null
  } finally {
    Remove-Item Env:DRAGLINT_PROFILE -ErrorAction SilentlyContinue
    Remove-Item Env:DRAGLINT_RULE_CACHE -ErrorAction SilentlyContinue
  }
  $prof = @(Get-Content $errFile | Select-String -Pattern 'enum-ordinal-persisted: scanned (\d+) of (\d+) file')
  Check 'profile line printed' ($prof.Count -eq 1) "lines=$($prof.Count)"
  $scanned = -1; $total = -1
  if ($prof.Count -eq 1) { $scanned = [int]$prof[0].Matches[0].Groups[1].Value; $total = [int]$prof[0].Matches[0].Groups[2].Value }
  Check 'only the sink file is read in full' (($scanned -eq 1) -and ($total -eq 21)) "scanned=$scanned total=$total"

  $txt = [System.IO.File]::ReadAllText($jsonFile)
  $rows = @(($txt | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ })
  $eop = @($rows | Where-Object { $_.rule_id -eq 'enum-ordinal-persisted' -or $_.rule -eq 'enum-ordinal-persisted' })
  $inFixture = @($eop | Where-Object { "$($_.file)$($_.path)$($_.file_path)" -match 'uEnumPersist\.pas' })
  $want = @(Select-String -LiteralPath $fixture -SimpleMatch -Pattern '// TRIGGER').Count
  Check 'findings unchanged: one per TRIGGER marker, all in the fixture' (($want -eq 3) -and ($eop.Count -eq $want) -and ($inFixture.Count -eq $want)) "want=$want n=$($eop.Count) inFixture=$($inFixture.Count)"
} finally {
  if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
}
if ($script:fail) { Write-Host 'RESULT: FAIL'; exit 1 }
Write-Host 'RESULT: PASS'
exit 0
