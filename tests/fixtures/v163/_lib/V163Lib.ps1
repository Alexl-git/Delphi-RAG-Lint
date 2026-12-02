<#
  V163Lib.ps1 -- shared helpers of the 1.63 extraction RED runners (tests\autotest\run_v163_*.ps1).
  Dot-source it: . "$repo\tests\fixtures\v163\_lib\V163Lib.ps1".  Contract: C:\TEMP\claude\lanes\v163\CONTRACTS-163.md
  (in the repo: docs\superpowers\specs\2026-12-01-v163-extraction-contract.md).
  `sql --json` rows are POSITIONAL arrays: V163-Sql maps them onto columns[].name. A failed query (for example a
  table or column a 1.61 DB does not have) returns nothing and leaves $script:V163SqlOk = $false, so a RED check reads "query failed", never PASS.
  Rows come back UNROLLED (pipeline): wrap a call in @() to count; an empty answer is not a failure.
#>

$script:V163Pass = 0
$script:V163Fail = 0

function V163-Engine([string]$Repo, [string]$Exe) {
  if ($Exe -ne '') { return $Exe }
  $e = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe'
  if (-not (Test-Path $e)) { $e = Join-Path $Repo 'third_party\dll-win64\drag-lint.exe' }
  return $e
}

function V163-Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:V163Pass++; Write-Host "  PASS  $Name  $Detail" -ForegroundColor Green }
  else     { $script:V163Fail++; Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red }
}

function V163-Sql([string]$Exe, [string]$Db, [string]$Query) {
  $script:V163SqlOk = $false
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Query --db $Db --json 2>$null }
  if ($LASTEXITCODE -ne 0 -or -not $raw) { return $null }
  try { $j = ($raw -join "`n") | ConvertFrom-Json -NoEnumerate } catch { return $null }
  $cols = @($j.columns | ForEach-Object { if ($_ -is [string]) { $_ } else { $_.name } })
  $out = New-Object System.Collections.Generic.List[object]
  foreach ($r in @($j.rows)) {
    $o = [ordered]@{}
    for ($i = 0; $i -lt $cols.Count; $i++) { $o[$cols[$i]] = $r[$i] }
    $out.Add([pscustomobject]$o)
  }
  $script:V163SqlOk = $true
  return $out.ToArray()
}

# Copies one fixture folder to a fresh work dir and indexes it. Returns @{ Db; Log; Dir; Rc; Summary }.
function V163-Index([string]$Exe, [string]$FixtureDir, [string]$Work, [string]$Name) {
  $dir = Join-Path $Work $Name
  Copy-Item -Recurse $FixtureDir $dir
  $db  = Join-Path $Work ($Name + '.sqlite')
  $log = Join-Path $Work ($Name + '.log')
  & { $ErrorActionPreference = 'Continue'; & $Exe index $dir --db $db *> $log }
  $rc = $LASTEXITCODE
  $sum = @(Get-Content $log | Where-Object { $_ -match '^Done\. Files:' }) | Select-Object -Last 1
  return @{ Db = $db; Log = $log; Dir = $dir; Rc = $rc; Summary = "$sum" }
}

function V163-NewWork([string]$Tag) {
  $w = Join-Path $env:TEMP ('dl-v163-' + $Tag + '-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
  New-Item -ItemType Directory -Force $w | Out-Null
  return $w
}

function V163-Finish([string]$Runner, [string]$Work, [switch]$Keep) {
  if (-not $Keep) { try { [IO.Directory]::Delete($Work, $true) } catch { } }
  Write-Host ("{0}: {1} pass, {2} fail" -f $Runner, $script:V163Pass, $script:V163Fail)
  if ($script:V163Fail -gt 0) { exit 1 } else { exit 0 }
}
