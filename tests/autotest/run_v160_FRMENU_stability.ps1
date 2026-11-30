#Requires -Version 7.3
<#
  run_v160_FRMENU_stability.ps1 -- read-dfm and read-grid must not fight over DL_GRID_COLUMNS (1.60 lane FR-MENU; risk
  recorded by FR-READ). One schema-6 repository, the fixture form tests\fieldrepo\gridread\uGridRead.dfm (one
  TcxGridDBTableView and one TDBGrid on the same table): read-dfm -> read-grid -> read-dfm -> read-grid, each step
  applied. The SECOND pass of each verb must plan ZERO changes, and no pass may plan an unchecked delete of rows the
  other verb stored.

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
Write-Host '== v160 FR-MENU: read-dfm / read-grid stability ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "V160 FRMENU STABILITY: FAIL -- engine not found: $Exe" -ForegroundColor Red; exit 1 }
$script:pass = 0
$script:fail = 0
function Check([string]$Name, [bool]$Cond, [string]$Detail = '') {
  if ($Cond) { $script:pass++; Write-Host "PASS $Name" }
  else { $script:fail++; Write-Host "FAIL $Name $Detail" -ForegroundColor Red }
}
function Invoke-Engine([string[]]$EngineArgs) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @EngineArgs 2>$null }
  return [pscustomobject]@{ Code = $LASTEXITCODE; Out = (@($out) -join "`n") }
}
function Get-Plan([string]$Verb, [string]$Dfm, [string]$RepoFile) {
  $extra = if ($Verb -eq 'read-dfm') { @('--direction', 'dfm-to-repo') } else { @() }
  $r = Invoke-Engine (@('repo', $Verb, '--repo', $RepoFile, '--dfm', $Dfm, '--json') + $extra)
  $j = $null
  try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { $j = $null }
  $changes = @()
  if ($j -and $j.changeSet) { $changes = @($j.changeSet.changes) }
  return [pscustomobject]@{ Code = $r.Code; Json = $j; Changes = $changes; Out = $r.Out }
}
function Test-GridChanges($Changes) { return @($Changes | Where-Object { $_.target -like 'DL_GRID_COLUMNS*' -or $_.target -like 'DL_FIELDS_INFO*' }) }
$work = Join-Path $env:TEMP "drag-lint-v160-frmenu-stab-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
try {
  $dfm = Join-Path $work 'uGridRead.dfm'
  Copy-Item -LiteralPath (Join-Path $Repo 'tests\fieldrepo\gridread\uGridRead.dfm') -Destination $dfm
  $repoFile = Join-Path $work 'fields.dlrepo'
  $r = Invoke-Engine @('repo', 'init', '--repo', $repoFile)
  Check 'S0 repo init' ($r.Code -eq 0) "exit $($r.Code)"

  # pass 1 of each verb, applied
  $p = Get-Plan 'read-dfm' $dfm $repoFile
  Check 'S1 read-dfm pass 1 dry run exit 0' ($p.Code -eq 0) "exit $($p.Code): $($p.Out)"
  $r = Invoke-Engine @('repo', 'read-dfm', '--repo', $repoFile, '--dfm', $dfm, '--direction', 'dfm-to-repo', '--apply')
  Check 'S1 read-dfm pass 1 apply exit 0' ($r.Code -eq 0) "exit $($r.Code)"
  $p = Get-Plan 'read-grid' $dfm $repoFile
  Check 'S2 read-grid pass 1 dry run exit 0' ($p.Code -eq 0) "exit $($p.Code)"
  $dels = @($p.Changes | Where-Object { $_.op -eq 'delete' })
  Check 'S2 read-grid pass 1 plans no delete of rows read-dfm stored' ($dels.Count -eq 0) (($dels | ForEach-Object { "$($_.target) checked=$($_.checked)" }) -join ' | ')
  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repoFile, '--dfm', $dfm, '--apply')
  Check 'S2 read-grid pass 1 apply exit 0' ($r.Code -eq 0) "exit $($r.Code)"

  # pass 2 of each verb: nothing to do
  $p = Get-Plan 'read-dfm' $dfm $repoFile
  $detail = ($p.Changes | ForEach-Object { "$($_.op) $($_.target) [$($_.prop)] '$($_.old)'->'$($_.new)' checked=$($_.checked)" }) -join ' | '
  Check 'S3 read-dfm pass 2 plans ZERO changes after read-grid' ($p.Code -eq 0 -and $p.Changes.Count -eq 0) $detail
  $p = Get-Plan 'read-grid' $dfm $repoFile
  $detail = ($p.Changes | ForEach-Object { "$($_.op) $($_.target) [$($_.prop)] '$($_.old)'->'$($_.new)' checked=$($_.checked)" }) -join ' | '
  Check 'S4 read-grid pass 2 plans ZERO changes after read-dfm' ($p.Code -eq 0 -and $p.Changes.Count -eq 0) $detail
  $unchecked = @($p.Changes | Where-Object { $_.op -eq 'delete' -and -not $_.checked })
  Check 'S4 no unchecked delete of the other verb''s rows' ($unchecked.Count -eq 0) (($unchecked | ForEach-Object { $_.target }) -join ' | ')

  # the other order: a fresh repository, read-grid first
  $repo2 = Join-Path $work 'fields2.dlrepo'
  $r = Invoke-Engine @('repo', 'init', '--repo', $repo2)
  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $repo2, '--dfm', $dfm, '--apply')
  Check 'S5 read-grid first apply exit 0' ($r.Code -eq 0) "exit $($r.Code)"
  $p = Get-Plan 'read-dfm' $dfm $repo2
  $dels = @($p.Changes | Where-Object { $_.op -eq 'delete' -and (Test-GridChanges @($_)).Count -gt 0 })
  Check 'S6 read-dfm after read-grid plans no delete of grid rows' ($dels.Count -eq 0) (($dels | ForEach-Object { "$($_.target) checked=$($_.checked)" }) -join ' | ')
  $r = Invoke-Engine @('repo', 'read-dfm', '--repo', $repo2, '--dfm', $dfm, '--direction', 'dfm-to-repo', '--apply')
  $p = Get-Plan 'read-grid' $dfm $repo2
  $detail = ($p.Changes | ForEach-Object { "$($_.op) $($_.target) [$($_.prop)] '$($_.old)'->'$($_.new)' checked=$($_.checked)" }) -join ' | '
  Check 'S7 read-grid after read-dfm (this order) plans ZERO changes' ($p.Code -eq 0 -and $p.Changes.Count -eq 0) $detail
  $p = Get-Plan 'read-dfm' $dfm $repo2
  $detail = ($p.Changes | ForEach-Object { "$($_.op) $($_.target) [$($_.prop)] '$($_.old)'->'$($_.new)' checked=$($_.checked)" }) -join ' | '
  Check 'S8 read-dfm pass 2 (this order) plans ZERO changes' ($p.Code -eq 0 -and $p.Changes.Count -eq 0) $detail
  # positive controls (REV-160 SF2): the stability rules must not blunt read-dfm's real changes
  function Edit-Dfm([string]$Name, [scriptblock]$Edit) {
    $path = Join-Path $work $Name
    $text = [IO.File]::ReadAllText($dfm, [Text.Encoding]::ASCII)
    [IO.File]::WriteAllText($path, (& $Edit $text), [Text.Encoding]::ASCII)
    return $path
  }
  $colRows = { param($Plan) @($Plan.Changes | Where-Object { $_.target -like 'DL_GRID_COLUMNS*' }) }
  # P1/P2 on a repository both verbs have stored (read-grid owns the rows: VIEW_CLASS set)
  $both = Join-Path $work 'fields3.dlrepo'
  $r = Invoke-Engine @('repo', 'init', '--repo', $both)
  $r = Invoke-Engine @('repo', 'read-dfm', '--repo', $both, '--dfm', $dfm, '--direction', 'dfm-to-repo', '--apply')
  $r = Invoke-Engine @('repo', 'read-grid', '--repo', $both, '--dfm', $dfm, '--apply')
  $gone = Edit-Dfm 'uGone.dfm' { param($x) $x -replace "(?s)      object tvOrdersNOTE: TcxGridDBColumn.*?      end\r?\n", '' }
  $p = Get-Plan 'read-dfm' $gone $both
  $d = @(& $colRows $p | Where-Object { $_.op -eq 'delete' -and $_.target -match 'NOTE' })
  Check 'P1 read-dfm plans a delete for a cx column removed from the DFM' ($d.Count -ge 1) (($p.Changes | ForEach-Object { "$($_.op) $($_.target)" }) -join ' | ')
  # v161 NITS: P1 / P2 / P4 were only ever asserted GREEN. Each gets its RED here: the same predicate on the
  # input that does NOT trigger it must come out false (a predicate that is true everywhere, or a plan that is
  # empty everywhere, passes P1 / P2 / P4 vacuously and fails these).
  $p0 = Get-Plan 'read-dfm' $dfm $both
  $d0 = @(& $colRows $p0 | Where-Object { $_.op -eq 'delete' -and $_.target -match 'NOTE' })
  Check 'P1c RED: the P1 predicate is false for the UNedited DFM (no NOTE delete)' ($d0.Count -eq 0) (($d0 | ForEach-Object { $_.target }) -join ' | ')
  $moved = Edit-Dfm 'uMoved.dfm' { param($x) $x.Replace("DataBinding.FieldName = 'QTY'`r`n        PropertiesClassName", "DataBinding.FieldName = 'QTY2'`r`n        PropertiesClassName") }
  $p = Get-Plan 'read-dfm' $moved $both
  $u = @(& $colRows $p | Where-Object { $_.op -eq 'update' -and $_.new -eq 'QTY2' })
  Check 'P2 read-dfm plans an update for a changed binding' ($u.Count -ge 1) (($p.Changes | ForEach-Object { "$($_.op) $($_.target) '$($_.old)'->'$($_.new)'" }) -join ' | ')
  $u0 = @(& $colRows $p0 | Where-Object { $_.op -eq 'update' -and $_.new -eq 'QTY2' })
  Check 'P2c RED: the P2 predicate is false for the UNedited DFM (no QTY2 update)' ($u0.Count -eq 0) (($u0 | ForEach-Object { $_.target }) -join ' | ')
  # P3 on a repository only read-dfm stored: a column that loses its binding is cleared
  $dfmOnly = Join-Path $work 'fields4.dlrepo'
  $r = Invoke-Engine @('repo', 'init', '--repo', $dfmOnly)
  $r = Invoke-Engine @('repo', 'read-dfm', '--repo', $dfmOnly, '--dfm', $dfm, '--direction', 'dfm-to-repo', '--apply')
  $unbound = Edit-Dfm 'uUnbound.dfm' { param($x) $x.Replace("        DataBinding.FieldName = 'QTY'`r`n        PropertiesClassName", "        PropertiesClassName") }
  $p = Get-Plan 'read-dfm' $unbound $dfmOnly
  $c = @(& $colRows $p | Where-Object { $_.op -eq 'update' -and $_.target -match 'QTY' -and $_.old -eq 'QTY' -and $_.new -eq '' })
  Check 'P3 a row that loses its binding is cleared (update to empty)' ($c.Count -ge 1) (($p.Changes | ForEach-Object { "$($_.op) $($_.target) [$($_.prop)] '$($_.old)'->'$($_.new)'" }) -join ' | ')
  # P4 read-grid-owned row, both cells read empty: kept (the original stability rule)
  $p = Get-Plan 'read-dfm' $unbound $both
  $k = @(& $colRows $p | Where-Object { $_.op -eq 'update' -and $_.target -match 'QTY' -and $_.new -eq '' -and $_.prop -match 'FIELD|TABLE' })
  Check 'P4 a read-grid-owned row keeps its cells when the column reads unbound' ($k.Count -eq 0) (($k | ForEach-Object { "$($_.prop) '$($_.old)'->''" }) -join ' | ')
  # P4c RED: the P4 predicate is true on the repository read-grid does NOT own (fields4: read-dfm only), where P3
  # shows the same unbound column IS cleared -- so "0 matches" in P4 is the keep rule, not an empty plan.
  $p4 = Get-Plan 'read-dfm' $unbound $dfmOnly
  $k4 = @(& $colRows $p4 | Where-Object { $_.op -eq 'update' -and $_.target -match 'QTY' -and $_.new -eq '' -and $_.prop -match 'FIELD|TABLE' })
  Check 'P4c RED: the P4 predicate matches (>= 1) on a read-dfm-only repository' ($k4.Count -ge 1) (($p4.Changes | ForEach-Object { "$($_.op) $($_.target) [$($_.prop)] '$($_.old)'->'$($_.new)'" }) -join ' | ')
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
Write-Host "SUMMARY pass=$($script:pass) fail=$($script:fail)"
if ($script:fail -gt 0) { Write-Host 'V160 FRMENU STABILITY: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'V160 FRMENU STABILITY: PASS' -ForegroundColor Green
exit 0
