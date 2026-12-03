# positive-control: form-no-ui-path
<#
  run_v164_NOUI.ps1 -- 1.64 lane NOUI (PLAN-RULES-165 D1, owner request 2026-11-30):
    form-no-ui-path -- a form of the program that no menu / click path from the main form reaches
    (project-wide, warning, ON by default, lint-all only) on tests\fixtures\v164\noui.

  RULES: a fixture line that must report carries "// FIRE form-no-ui-path"; every other line must stay
    silent. TRIGGER forms: frmOrphanN (nothing opens it), frmOrphan2N (opened only by the orphan),
    frmTypeOnlyN (named only as a type). CONTROL forms: the root, a menu item, a popupForms entry, a
    TFormClass array indexed by a track-bar, FindClass by name, Spring4D RegisterType / Resolve, a
    timer (handler-only) and a splash form the .dpr creates and shows.
  POSITIVE CONTROLS: the rule is listed by `rules --json` (ON, project-wide); with the popupForms file
    removed frmPopupN fires (the exclusion, not a silent rule, keeps it quiet); a `library` .dpr is
    silent (programs only); --disable silences the rule.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v164-noui-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Checks = 0
function Check($n, $ok, $d = '') {
  $script:Checks++
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe  = (Resolve-Path $Exe).Path
$Rule = 'form-no-ui-path'
$Fix  = (Resolve-Path "$PSScriptRoot\..\fixtures\v164\noui").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }

function New-Copy([string]$Name) {
  $d = Join-Path $WorkDir $Name
  [IO.Directory]::CreateDirectory($d) | Out-Null
  Copy-Item "$Fix\*" $d -Recurse
  $db = Join-Path $WorkDir "$Name.sqlite"
  & { $ErrorActionPreference = 'Continue'; & $Exe index $d --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  return @{ Dir = $d; Db = $db; Proj = (Join-Path $d 'NoUiApp.dproj') }
}
function Get-Found($C, [string[]]$Extra) {
  $argv = @('lint-all', '--db', $C.Db, '--project', $C.Proj) + $Extra + @('--json')
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @argv 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return ,@() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object {
    $(if ($_.rule_id) { $_.rule_id } else { $_.rule }) -eq $Rule } | ForEach-Object {
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $Rule })
}
function Get-Wanted($C) {
  return ,@(Get-ChildItem $C.Dir -Filter *.pas | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
}
function Same($a, $b) { return ($a.Count -eq $b.Count) -and (@($a | Where-Object { $b -notcontains $_ }).Count -eq 0) }

Write-Host 'CATALOG' -ForegroundColor Cyan
$rj = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null }) -join "`n"
$row = $null
if ($rj.IndexOf('{') -ge 0) { $row = ($rj.Substring($rj.IndexOf('{')) | ConvertFrom-Json | ForEach-Object { $_ }).rules | Where-Object { $_.id -eq $Rule } }
Check "rules --json lists $Rule" ($null -ne $row)
Check "$Rule is project-wide, warning, ON" ($row -and $row.category -eq 'project-wide' -and $row.default_severity -eq 'warning' -and $row.default_enabled) "($($row | ConvertTo-Json -Compress -Depth 3))"

Write-Host 'TRIGGER / CONTROL' -ForegroundColor Cyan
$A = New-Copy 'a'
$want = Get-Wanted $A
Check 'fixture has three FIRE lines' ($want.Count -eq 3) "($($want.Count))"
$got = Get-Found $A @('--rule', $Rule)
foreach ($w in $want) { Check "fires $w" ($got -contains $w) "(got: $($got -join ', '))" }
$extra = @($got | Where-Object { $want -notcontains $_ })
Check 'silent on every CONTROL form' ($extra.Count -eq 0) ($extra -join ', ')
$plain = Get-Found $A @()
Check 'ON by default: a plain lint-all reports the same lines' (Same $plain $want) "(got: $($plain -join ', '))"
$off = Get-Found $A @('--disable', $Rule)
Check '--disable silences it' ($off.Count -eq 0) "(got: $($off -join ', '))"

Write-Host 'POSITIVE CONTROLS' -ForegroundColor Cyan
$B = New-Copy 'b'
[IO.File]::Delete((Join-Path $B.Dir '_D-RAG\drag-lint-project.json'))
$gotB = Get-Found $B @('--rule', $Rule)
$popupLine = "uPopupN.pas:9 $Rule"
Check 'without popupForms frmPopupN fires (the exclusion keeps it quiet)' ($gotB -contains $popupLine) "(got: $($gotB -join ', '))"
Check 'without popupForms the other results are unchanged' (Same @($gotB | Where-Object { $_ -ne $popupLine }) $want) "(got: $($gotB -join ', '))"
$C = New-Copy 'c'
$dpr = Join-Path $C.Dir 'NoUiApp.dpr'
[IO.File]::WriteAllText($dpr, ([IO.File]::ReadAllText($dpr) -replace '(?m)^program ', 'library '), [Text.Encoding]::ASCII)
$gotC = Get-Found $C @('--rule', $Rule)
Check 'a library .dpr is silent (programs only)' ($gotC.Count -eq 0) "(got: $($gotC -join ', '))"

Write-Host 'READ-ONLY (a lint must not write the index)' -ForegroundColor Cyan
$D = New-Copy 'd'
$md5Before = (Get-FileHash $D.Db -Algorithm MD5).Hash
$mtBefore  = (Get-Item $D.Db).LastWriteTimeUtc.Ticks
Start-Sleep -Milliseconds 1100
$gotD = Get-Found $D @('--rule', $Rule)
Check 'read-only control: the rule still fires on the copy' ($gotD.Count -eq $want.Count) "(got: $($gotD -join ', '))"
Check 'lint-all leaves the DB byte-identical (MD5)' ((Get-FileHash $D.Db -Algorithm MD5).Hash -eq $md5Before)
Check 'lint-all leaves the DB mtime unchanged' ((Get-Item $D.Db).LastWriteTimeUtc.Ticks -eq $mtBefore)

Write-Host ("{0} checks, {1}" -f $script:Checks, $(if ($script:Failed) { 'FAILED' } else { 'all passed' }))
if ($script:Failed) { exit 1 } else { exit 0 }
} finally {
  if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
