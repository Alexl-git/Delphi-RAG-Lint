#Requires -Version 7.3
<#
  run_v160_FRREAD_cli.ps1 -- drives `drag-lint repo read-grid` end to end (1.60 lane FR-READ; contract
  C:\TEMP\claude\lanes\v160\CONTRACTS.md section 4) on the fixture tests\fieldrepo\gridread\uGridRead.dfm and a fresh
  repository: usage / failure exit codes, the dry-run JSON (views, columns, unbound kinds, change set), the repository
  untouched by a dry run, a --select of another plan refused, --apply writing every change with a backup, a second read
  with no change, the text output with the # plan line.

  A MISSING engine is a FAIL here, never a skip. Exit 0 only when every check passes.

  Parameters:
    -Repo  repo root (default: two levels above this script)
    -Exe   the engine (default: <Repo>\src\cli\Win64\Debug\drag-lint.exe, the linked build of this checkout)
#>
[CmdletBinding()]
param([string]$Repo = '',
      [string]$Exe = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
Write-Host '== v160 FR-READ: repo read-grid CLI ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "V160 FRREAD CLI: FAIL -- engine not found: $Exe" -ForegroundColor Red; exit 1 }
$script:pass = 0
$script:fail = 0
function Check([string]$Name, [bool]$Cond, [string]$Detail = '') {
  if ($Cond) { $script:pass++; Write-Host "PASS $Name" }
  else { $script:fail++; Write-Host "FAIL $Name $Detail" -ForegroundColor Red }
}
function ConvertFrom-EngineJson([string]$Text) { try { return ($Text | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return [pscustomobject]@{} } }
function Invoke-Engine([string[]]$EngineArgs) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @EngineArgs 2>$null }
  return [pscustomobject]@{ Code = $LASTEXITCODE; Out = (@($out) -join "`n") }
}
$work = Join-Path $env:TEMP "drag-lint-v160-frread-cli-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
try {
  $dfm = Join-Path $work 'uGridRead.dfm'
  Copy-Item -LiteralPath (Join-Path $Repo 'tests\fieldrepo\gridread\uGridRead.dfm') -Destination $dfm
  $repoFile = Join-Path $work 'fields.dlrepo'
  $r = Invoke-Engine @('repo', 'init', '--repo', $repoFile)
  Check 'C0 repo init' ($r.Code -eq 0) "exit $($r.Code)"

  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile)
  Check 'C1 no --dfm = exit 2' ($r.Code -eq 2) "exit $($r.Code)"
  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--from', 'tvNope')
  Check 'C1 unknown view = exit 1' ($r.Code -eq 1) "exit $($r.Code)"
  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--from', 'tvBanded')
  Check 'C1 banded view = exit 0 (1.61 reads it)' ($r.Code -eq 0) "exit $($r.Code)"
  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', (Join-Path $work 'none.dfm'))
  Check 'C1 missing DFM = exit 1' ($r.Code -eq 1) "exit $($r.Code)"

  $before = (Get-FileHash -LiteralPath $repoFile).Hash
  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--json')
  Check 'C2 dry run exit 0' ($r.Code -eq 0) "exit $($r.Code)"
  $j = $null
  try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { $j = $null }
  Check 'C2 one JSON object' ($null -ne $j) $r.Out
  if ($j) {
    Check 'C2 verb / mode / form' (($j.verb -eq 'read-grid') -and ($j.mode -eq 'dry-run') -and ($j.form -eq 'frmGridRead')) "$($j.verb) $($j.mode) $($j.form)"
    Check 'C2 dfm absolute' ($j.dfm -eq $dfm) $j.dfm
    Check 'C2 plan id' ($j.plan -match '^[0-9a-f]{16}$') $j.plan
    Check 'C2 three views (1.61: the banded view is read)' (@($j.views).Count -eq 3) "$(@($j.views).Count)"
    $tv = @($j.views | Where-Object view -eq 'tvOrders')[0]
    $db = @($j.views | Where-Object view -eq 'DBGrid1')[0]
    Check 'C2 tvOrders class / dataset / table' (($tv.class -eq 'TcxGridDBTableView') -and ($tv.dataset -eq 'memOrders') -and ($tv.table -eq 'ORDERS')) "$($tv.class) $($tv.dataset) $($tv.table)"
    Check 'C2 tvOrders four columns' (@($tv.columns).Count -eq 4) "$(@($tv.columns).Count)"
    $qty = @($tv.columns)[0]
    Check 'C2 QTY column cells' (($qty.column -eq 'tvOrdersQTY') -and ($qty.index -eq 0) -and ($qty.field -eq 'QTY') -and ($qty.caption -eq 'Qty') -and ($qty.width -eq 64) -and ($qty.unbound -eq '')) ($qty | ConvertTo-Json -Compress)
    Check 'C2 QTY editor' (($qty.propertiesClass -eq 'TcxCalcEditProperties') -and ($qty.properties -eq "Properties.DisplayFormat = '0.00'`r`nProperties.OnChange = tvOrdersQTYPropertiesChange")) $qty.properties
    Check 'C2 QTY events' ((@($qty.events).Count -eq 2) -and (@($qty.events)[1].event -eq 'OnGetDisplayText') -and (@($qty.events)[1].handler -eq 'tvOrdersQTYGetDisplayText'))
    Check 'C2 STATUS unbound text' ((@($tv.columns)[2].unbound -eq 'text') -and (@($tv.columns)[2].field -eq 'STATUS'))
    Check 'C2 IMG unbound graphic' (@($tv.columns)[3].unbound -eq 'graphic')
    Check 'C2 TDBGrid' (($db.class -eq 'TDBGrid') -and (@($db.columns)[0].column -eq 'Columns[0]') -and (@($db.columns)[0].caption -eq 'Id'))
    Check 'C2 change set dfm-to-repo, 10 changes' (($j.changeSet.direction -eq 'dfm-to-repo') -and ($j.changeSet.count -eq 10)) "$($j.changeSet.direction) $($j.changeSet.count)"
    Check 'C2 two unbound entries' (@($j.changeSet.changes | Where-Object { $_.target -like 'DL_FIELDS_INFO ORDERS|*' }).Count -eq 2)
    Check 'C2 nothing applied' (($j.applied -eq 0) -and ($j.written -eq $false) -and (@($j.backups).Count -eq 0))
    Check 'C2 banded view no longer warned' (@($j.warnings | Where-Object { $_ -like '*tvBanded*' }).Count -eq 0) (($j.warnings) -join ' | ')
  }
  Check 'C2 repository untouched by the dry run' ((Get-FileHash -LiteralPath $repoFile).Hash -eq $before)

  $sel = Join-Path $work 'sel.txt'
  [IO.File]::WriteAllText($sel, "# plan 0123456789abcdef`r`n1`r`n")
  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--select', $sel)
  Check 'C3 --select of another plan = exit 2' ($r.Code -eq 2) "exit $($r.Code)"
  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--select', (Join-Path $work 'nosel.txt'))
  Check 'C3 missing --select file = exit 2' ($r.Code -eq 2) "exit $($r.Code)"
  Check 'C3 repository untouched' ((Get-FileHash -LiteralPath $repoFile).Hash -eq $before)

  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--apply', '--dry-run', '--json')
  Check 'C4 --dry-run wins over --apply' (($r.Code -eq 0) -and ((ConvertFrom-EngineJson $r.Out).applied -eq 0) -and ((Get-FileHash -LiteralPath $repoFile).Hash -eq $before))

  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--apply', '--json')
  Check 'C5 apply exit 0' ($r.Code -eq 0) "exit $($r.Code)"
  $a = ConvertFrom-EngineJson $r.Out
  Check 'C5 applied 10, written, mode apply' (($a.applied -eq 10) -and ($a.written -eq $true) -and ($a.mode -eq 'apply')) "$($a.applied) $($a.written) $($a.mode)"
  Check 'C5 one backup that exists' ((@($a.backups).Count -eq 1) -and ([IO.File]::Exists([string]@($a.backups)[0]))) (($a.backups) -join ' ')
  Check 'C5 repository changed' ((Get-FileHash -LiteralPath $repoFile).Hash -ne $before)

  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--json')
  Check 'C6 second read: no change' (($r.Code -eq 0) -and ((ConvertFrom-EngineJson $r.Out).changeSet.count -eq 0))

  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--from', 'tvOrders')
  Check 'C7 text: view line, plan line, dry-run line' (($r.Code -eq 0) -and ($r.Out -match '(?m)^view tvOrders \(TcxGridDBTableView\) dataset memOrders -> ORDERS: 4 columns') -and ($r.Out -match '(?m)^# plan [0-9a-f]{16}') -and ($r.Out -match '(?m)^dry run: nothing written')) $r.Out
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
Write-Host "SUMMARY pass=$($script:pass) fail=$($script:fail)"
if ($script:fail -gt 0) { Write-Host 'V160 FRREAD CLI: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'V160 FRREAD CLI: PASS' -ForegroundColor Green
exit 0
