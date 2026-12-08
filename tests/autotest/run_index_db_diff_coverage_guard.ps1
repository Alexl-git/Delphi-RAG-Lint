#Requires -Version 7.3
# Run with pwsh (PowerShell 7.3+), not powershell.exe (5.1).
<#
  run_index_db_diff_coverage_guard.ps1 -- every table the index schema creates has a comparison
  entry in tools\measure\index_db_diff.ps1.

  index_db_diff.ps1 is the proof that an incremental / scoped / sped-up index equals a fresh one
  (INCR18, GH18 A4). It refuses a table it has no rule for -- but only when someone RUNS it on a
  database that holds that table, so in 1.63 a new derived table (GH18_SYMID) went red silently.
  This guard reads statically, with no database and no python:
    schema   = every  CREATE TABLE [IF NOT EXISTS] <name>  written as a string literal in
               src\storage\*.pas (DRagLint.Storage.Schema.pas, DRagLint.Storage.SQLite.pas)
    covered  = the name appears as a quoted word ('name' or "name") in index_db_diff.ps1:
               a $Tables key, $Generic / $FileGeneric member, or $Skip member ($Skip carries its reason)
  A schema table that is not covered fails and is named. Virtual (FTS5) tables are not matched by
  the pattern: the script handles those by sqlite_master.

  Positive controls (in memory, same function as the real run):
    1. the real script text with one covered table's quoted word removed -> that table is reported
    2. the real schema text plus a synthetic  CREATE TABLE IF NOT EXISTS zz_new_derived_table -> reported
    3. unmodified inputs -> nothing reported (checked by the real run itself)
  GUARD BROKEN (exit 1) if the script or schema files are missing, or if the schema yields fewer
  than 20 tables (the pattern no longer matches the DDL).

  Parameters:
    -Repo  repo root (default: two levels above this script)
#>
[CmdletBinding()]
param([string]$Repo = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  $c = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $Detail) -ForegroundColor $c
  if (-not $Ok) { $script:Failed = $true }
}
function Stop-Broken([string]$Msg) { Write-Host "GUARD BROKEN: $Msg" -ForegroundColor Red; exit 1 }
Write-Host '== index_db_diff table coverage guard ==' -ForegroundColor Cyan

$diffPath = Join-Path $Repo 'tools\measure\index_db_diff.ps1'
$storageDir = Join-Path $Repo 'src\storage'
if (-not (Test-Path -LiteralPath $diffPath)) { Stop-Broken "missing $diffPath" }
if (-not (Test-Path -LiteralPath $storageDir)) { Stop-Broken "missing $storageDir" }
$diffText = [IO.File]::ReadAllText($diffPath)
$schemaText = (Get-ChildItem -LiteralPath $storageDir -Filter '*.pas' | Sort-Object Name |
  ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"

# A table name only counts when the statement sits inside a string literal ('CREATE TABLE ...),
# so doc comments that mention "CREATE TABLE IF NOT EXISTS" are not mistaken for DDL.
function Get-SchemaTables([string]$Text) {
  $set = [Collections.Generic.SortedSet[string]]::new()
  foreach ($m in [regex]::Matches($Text, "'\s*CREATE TABLE (?:IF NOT EXISTS )?([A-Za-z_][A-Za-z0-9_]*)")) {
    [void]$set.Add($m.Groups[1].Value)
  }
  , $set
}
function Get-Uncovered([string]$SchemaText, [string]$DiffText) {
  $quoted = [Collections.Generic.HashSet[string]]::new()
  foreach ($m in [regex]::Matches($DiffText, "['""]([A-Za-z_][A-Za-z0-9_]*)['""]")) { [void]$quoted.Add($m.Groups[1].Value) }
  $out = @()
  foreach ($t in (Get-SchemaTables $SchemaText)) { if (-not $quoted.Contains($t)) { $out += $t } }
  , $out
}

$tables = Get-SchemaTables $schemaText
if ($tables.Count -lt 20) { Stop-Broken "the schema pattern found only $($tables.Count) table(s); the DDL shape changed" }

# ---- positive controls ----------------------------------------------------------------------
$victim = 'data_flows'
if (-not $tables.Contains($victim)) { Stop-Broken "control table $victim is no longer in the schema; pick another" }
$strip = [regex]::Replace($diffText, "['""]$victim['""]", '"x_removed"')
if ($strip -eq $diffText) { Stop-Broken "control: $victim was not quoted in index_db_diff.ps1, nothing to remove" }
$u1 = Get-Uncovered $schemaText $strip
Check "control 1: a schema table with its comparison entry removed ($victim) is reported" ($u1 -contains $victim) "(reported: $($u1 -join ', '))"
$u2 = Get-Uncovered ($schemaText + "`n  TryExec('CREATE TABLE IF NOT EXISTS zz_new_derived_table (id INTEGER)');") $diffText
Check 'control 2: a new schema table with no entry (zz_new_derived_table) is reported' ($u2 -contains 'zz_new_derived_table') "(reported: $($u2 -join ', '))"

# ---- the real tree --------------------------------------------------------------------------
$unc = Get-Uncovered $schemaText $diffText
Check "every schema table has a comparison entry in index_db_diff.ps1" ($unc.Count -eq 0) `
  "($($tables.Count) schema tables; uncovered: $(if ($unc.Count) { $unc -join ', ' } else { 'none' }))"
if ($unc.Count) { Write-Host '  add each to $Tables, $Generic or $FileGeneric (or $Skip with a reason) in tools\measure\index_db_diff.ps1' -ForegroundColor Yellow }

if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green
exit 0
