<#
  run_v168_GAPS168_dbtaint.ps1 -- 1.68 GAPS168 (G-73): database columns are taint sources ON by default.
  Fixture tests\lint-project\taint-db (a stand-in Data.DB unit + uDbTaint.pas), indexed into a scratch DB.

  T1 default config: every "// HIT" line of uDbTaint.pas carries exactly one taint-sql-injection finding
     (FieldByName(..).AsString -- the chained member after the call --, TField.Value, TField.AsWideString),
     severity warning (weak source); every "// CONTROL" line stays silent (AsInteger, a literal).
  T2 the message names the column source (TField.AsString).
  T3 opt-out: a config whose taint.disable names the db-field-* rows reports none of them (positive
     control for T1: it is the catalogue rows, not something else, that fire).
  T4 catalogue: rules\taint-sources.json ships every db-field-* / db-dataset-* row without "enabled": false.
  T6 (G73FIX, owner ruling) a DB column feeds SQL injection ONLY: the NOCMD line (column -> ShellExecute) gives no
     taint-command-injection finding and the NOPATH line (column -> DeleteFile) no taint-path-traversal finding, while the
     CMDHIT / PATHHIT lines (GetEnvironmentVariable -> the same sinks: positive control) still fire; T1 keeps the SQL HIT
     lines firing. T7 catalogue: the 6 db-* rows carry exactly categories [sql].
  T5 library mode: Data.DB indexed as a LIBRARY (the project refs carry refs.external_target, nothing is
     bound in the project store -- the shape of every real project): the same HIT lines fire.

  Usage: pwsh -File tests\autotest\run_v168_GAPS168_dbtaint.ps1 [-Exe <drag-lint.exe>]
#>
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$exePath = (Resolve-Path $Exe).Path
$fx = Join-Path $repo 'tests\lint-project\taint-db'
$unit = Join-Path $fx 'uDbTaint.pas'
$tmp = Join-Path $env:TEMP "dl_gaps168_dbtaint_$PID"
[void][IO.Directory]::CreateDirectory($tmp)
$script:fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "PASS  $Name" } else { Write-Host "FAIL  $Name  $Detail"; $script:fail++ }
}
function TaintFindings([string]$Db, [string]$Cfg, [string]$Lib = 'none', [string]$Rule = 'taint-sql-injection') {
  $raw = & { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $Db --library-db $Lib --config $Cfg --rule $Rule --json --quiet 2>$null }
  $txt = ($raw -join "`n"); $b = $txt.IndexOf('[')
  $all = @(); if ($b -ge 0) { try { $all = @(($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $all = @() } }
  return ,@($all | Where-Object { $_.rule -eq $Rule -and (Split-Path $_.file_path -Leaf) -eq 'uDbTaint.pas' })
}
Push-Location $tmp
try {
  $src = Join-Path $tmp 'src'; [void][IO.Directory]::CreateDirectory($src)
  Copy-Item (Join-Path $fx '*.pas') $src
  $db = Join-Path $tmp 'dbtaint.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $exePath index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'fixture index built' (Test-Path $db)
  $lines = [IO.File]::ReadAllLines($unit)
  $hit = @(); $ctl = @()
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '//\s*HIT') { $hit += ($i + 1) }
    if ($lines[$i] -match '//\s*CONTROL') { $ctl += ($i + 1) }
  }
  Check 'fixture names 3 HIT and 2 CONTROL lines' (($hit.Count -eq 3) -and ($ctl.Count -eq 2)) "hit=$($hit.Count) ctl=$($ctl.Count)"
  $empty = Join-Path $tmp 'empty.json'; [IO.File]::WriteAllText($empty, '{}')
  $f = TaintFindings $db $empty
  $f | ForEach-Object { Write-Host ("    {0}:{1} [{2}] {3}" -f (Split-Path $_.file_path -Leaf), $_.start_line, $_.severity, $_.message) -ForegroundColor DarkGray }
  $got = @($f | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)
  Check 'T1 default config: exactly the HIT lines fire' (($got -join ',') -eq (($hit | Sort-Object) -join ',')) "got [$($got -join ',')] want [$($hit -join ',')]"
  Check 'T1 every finding is a weak source (warning)' (@($f | Where-Object { $_.severity -ne 'warning' }).Count -eq 0)
  Check 'T2 FieldByName(..).AsString is reported as TField.AsString' (@($f | Where-Object { $_.message -match 'from TField\.AsString \(read\)' }).Count -eq 1)
  $cmd = TaintFindings $db $empty 'none' 'taint-command-injection'
  $pth = TaintFindings $db $empty 'none' 'taint-path-traversal'
  ($cmd + $pth) | ForEach-Object { Write-Host ("    {0} {1}:{2} {3}" -f $_.rule, (Split-Path $_.file_path -Leaf), $_.start_line, $_.message) -ForegroundColor DarkGray }
  $lnOf = { param($tag) $n = 0; $r = @(); foreach ($ln in $lines) { $n++; if ($ln -match "//\s*$tag") { $r += $n } }; return ,$r }
  $noCmd = & $lnOf 'NOCMD'; $noPth = & $lnOf 'NOPATH'; $cmdHit = & $lnOf 'CMDHIT'; $pthHit = & $lnOf 'PATHHIT'
  Check 'T6 fixture names 1 NOCMD, 1 NOPATH, 1 CMDHIT, 1 PATHHIT line' (($noCmd.Count -eq 1) -and ($noPth.Count -eq 1) -and ($cmdHit.Count -eq 1) -and ($pthHit.Count -eq 1))
  Check 'T6 DB column -> ShellExecute: no taint-command-injection finding' (@($cmd | Where-Object { [int]$_.start_line -eq $noCmd[0] }).Count -eq 0) 'a DB column reached a command sink'
  Check 'T6 DB column -> file path: no taint-path-traversal finding' (@($pth | Where-Object { [int]$_.start_line -eq $noPth[0] }).Count -eq 0) 'a DB column reached a path sink'
  Check 'T6 positive control: a non-DB source still reaches ShellExecute' (@($cmd | Where-Object { [int]$_.start_line -eq $cmdHit[0] }).Count -eq 1) 'the cmd rule is not firing at all'
  Check 'T6 positive control: a non-DB source still reaches a file path' (@($pth | Where-Object { [int]$_.start_line -eq $pthHit[0] }).Count -eq 1) 'the path rule is not firing at all'
  $off = Join-Path $tmp 'off.json'
  [IO.File]::WriteAllText($off, '{"taint": {"disable": ["db-field-asstring", "db-field-value", "db-field-aswidestring", "db-field-asansistring", "db-field-asvariant", "db-dataset-fieldvalues"]}}')
  $g = TaintFindings $db $off
  Check 'T3 opt-out: taint.disable of the db-field-* rows silences them' ($g.Count -eq 0) "$($g.Count) finding(s)"
  $cat = Get-Content (Join-Path $repo 'rules\taint-sources.json') -Raw | ConvertFrom-Json
  $dbRows = @($cat.sources | Where-Object { $_.id -like 'db-*' })
  Check 'T4 catalogue: 6 db-* rows, none "enabled": false' (($dbRows.Count -eq 6) -and (@($dbRows | Where-Object { $_.PSObject.Properties['enabled'] -and -not $_.enabled }).Count -eq 0)) "rows=$($dbRows.Count)"
  Check 'T7 catalogue: every db-* row has categories [sql] only' (@($dbRows | Where-Object { (@($_.categories) -join ',') -ne 'sql' }).Count -eq 0) 'a db-* row is not sql-only'
  $libSrc = Join-Path $tmp 'libsrc'; [void][IO.Directory]::CreateDirectory($libSrc)
  $prjSrc = Join-Path $tmp 'prjsrc'; [void][IO.Directory]::CreateDirectory($prjSrc)
  Copy-Item (Join-Path $fx 'Data.DB.pas') $libSrc
  Copy-Item $unit $prjSrc
  $lib = Join-Path $tmp 'lib.sqlite'; $prj = Join-Path $tmp 'prj.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $exePath index $libSrc --db $lib 2>&1 | ForEach-Object { "$_" } } | Out-Null
  & { $ErrorActionPreference = 'Continue'; & $exePath index $prjSrc --db $prj --library-db $lib 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $h = TaintFindings $prj $empty $lib
  $h | ForEach-Object { Write-Host ("    lib {0}:{1} [{2}] {3}" -f (Split-Path $_.file_path -Leaf), $_.start_line, $_.severity, $_.message) -ForegroundColor DarkGray }
  $gotL = @($h | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)
  Check 'T5 library mode (refs.external_target): exactly the HIT lines fire' (($gotL -join ',') -eq (($hit | Sort-Object) -join ',')) "got [$($gotL -join ',')] want [$($hit -join ',')]"
} finally {
  Pop-Location
  if (Test-Path $tmp) { [IO.Directory]::Delete($tmp, $true) }
}
Write-Host ''
if ($script:fail -gt 0) { Write-Host "run_v168_GAPS168_dbtaint: FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
Write-Host 'run_v168_GAPS168_dbtaint: PASS' -ForegroundColor Green; exit 0