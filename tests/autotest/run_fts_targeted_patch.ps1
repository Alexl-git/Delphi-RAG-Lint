<#
  run_fts_targeted_patch.ps1 -- an incremental index patches the two FTS5 text
  indexes (string_fts, string_fts_tri) in set statements, and the result is the
  same index a full rebuild produces.

  WHY THIS EXISTS. Until 2026-10-14 an incremental run kept the string_literals
  sync triggers live for its first 16 files. FTS5 flushes a segment at every
  statement boundary, and each trigger firing is its own statement, so every
  literal became a one-row segment for the automerge to fold into the trigram
  index: ten form units cost 259 s of literals + 73 s of open-tx on the
  TestCopy ProjectA index, 45 s for UFEditB.pas alone. Now the run drops
  the triggers, keeps a receipt (temp.dl_fts_gone / dl_fts_files) and patches
  both indexes at the end; the same ten units cost 2.6 s.

  Checks:
    1. the incremental run PATCHES (stderr 'fts        patched') -- RED on the
       exe before the change, which never printed it;
    2. the patched indexes pass FTS5 'integrity-check';
    3. their fts5vocab 'instance' rows equal those of a rebuild of the same
       table (a changed literal, a removed one, an added one, and a whole file
       pruned from disk all covered);
    4. a query sees the new text and not the old;
    5. the bulk load from an empty table still REBUILDS (the other branch).

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
try {

$ErrorActionPreference = 'Stop'; $fail = $false
function Check($n,$ok,$d){ Write-Host ("[{0}] {1}" -f (@('FAIL','PASS')[[int]$ok]),$n) -ForegroundColor (@('Red','Green')[[int]$ok]); if(-not $ok){ if($d){Write-Host "      $d" -ForegroundColor DarkGray}; $script:fail=$true } }

$exePath = (Resolve-Path $Exe).Path
$scratch = Join-Path C:\TEMP "draglint_fts_patch_$PID"
if (Test-Path $scratch) { Remove-Item $scratch -Recurse -Force }
New-Item -ItemType Directory -Path $scratch | Out-Null

function Write-Ascii($p,$t) {
  [System.IO.File]::WriteAllText($p, (($t -replace "`r`n","`n") -replace "`n","`r`n"),
    (New-Object System.Text.UTF8Encoding($false)))
}

$src = Join-Path $scratch 'src'
New-Item -ItemType Directory -Path $src | Out-Null

function Write-Unit([string]$Name, [string[]]$Texts) {
  $lines = ($Texts | ForEach-Object { "  S := '$_';" }) -join "`r`n"
  Write-Ascii (Join-Path $src "$Name.pas") @"
unit $Name;

interface

procedure Go;

implementation

procedure Go;
var
  S: string;
begin
$lines
end;

end.
"@
}

Write-Unit 'uA' @('alpha_one keep', 'SELECT * FROM CUSTOMER', 'gone_soon text')
Write-Unit 'uB' @('bravo_two', 'UPDATE ITEM SET X = 1')
Write-Unit 'uC' @('charlie_three')
Write-Unit 'uD' @('delta_four')
Write-Unit 'uE' @('echo_five')
Write-Unit 'uF' @('foxtrot_six pruned')

. (Join-Path $PSScriptRoot '..\DlSqlite.ps1')
Import-DlSqlite -Dll (Join-Path (Split-Path $exePath -Parent) 'sqlite3.dll')
$ftsTables = 'string_fts', 'string_fts_tri'

# fts5vocab 'instance' rows of both text indexes, read from a private copy (the vocab tables are created in it).
function Get-FtsVocab([string]$Path) {
  $cp = "$Path.vocab"; [IO.File]::Copy($Path, $cp, $true)
  $null = [DlSqlite]::Exec($cp, (($ftsTables | ForEach-Object { "CREATE VIRTUAL TABLE IF NOT EXISTS v_$_ USING fts5vocab($_, 'instance');" }) -join ' '))
  $out = foreach ($t in $ftsTables) {
    foreach ($r in [DlSqlite]::Query($cp, "SELECT term, doc, col, offset FROM v_$t ORDER BY 1,2,3,4")) { "$t|" + ($r -join '|') }
  }
  [IO.File]::Delete($cp)
  return @($out)
}
function Get-FtsIntegrity([string]$Path) {
  $sql = ($ftsTables | ForEach-Object { "INSERT INTO $_($_, rank) VALUES('integrity-check', 1);" }) -join ' '
  if ([DlSqlite]::Exec($Path, $sql) -eq 0) { 'OK' } else { 'integrity-check failed' }
}
function Get-FtsVsRebuild([string]$Path) {
  $ref = "$Path.rebuilt"; [IO.File]::Copy($Path, $ref, $true)
  $null = [DlSqlite]::Exec($ref, (($ftsTables | ForEach-Object { "INSERT INTO $_($_) VALUES('rebuild');" }) -join ' '))
  $a = Get-FtsVocab $Path; $b = Get-FtsVocab $ref
  if ((($a -join "`n") -ceq ($b -join "`n"))) { 'SAME' } else { "DIFF patched=$($a.Count) rebuilt=$($b.Count)" }
}
function Get-FtsMatch([string]$Path, [string[]]$Terms) {
  foreach ($term in $Terms) {
    $n = [DlSqlite]::Scalar($Path, "SELECT COUNT(*) FROM string_fts WHERE string_fts MATCH '""$term""'")
    $m = [DlSqlite]::Scalar($Path, "SELECT COUNT(*) FROM string_fts_tri WHERE string_fts_tri MATCH '""$term""'")
    "$term=$n/$m"
  }
}

Push-Location C:\TEMP
try {
  $db = Join-Path $scratch 'idx.sqlite'
  $out1 = & { $ErrorActionPreference = 'Continue'; & $exePath index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'bulk load from an empty table REBUILDS the text indexes' ($out1 -match 'fts +rebuilt both text indexes') $out1

  # A changed literal, a removed one, an added one -- and a whole file pruned.
  Write-Unit 'uA' @('omega_new keep', 'SELECT * FROM CUSTOMER', 'added_later text')
  Remove-Item (Join-Path $src 'uF.pas')
  $out2 = & { $ErrorActionPreference = 'Continue'; & $exePath index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'the incremental run PATCHES the text indexes instead of rebuilding' ($out2 -match 'fts +patched both text indexes') $out2

  $integ = Get-FtsIntegrity $db
  Check 'FTS5 integrity-check passes on both patched indexes' ($integ -match 'OK') $integ

  $cmp = Get-FtsVsRebuild $db
  Check 'the patched indexes equal a rebuild of the same table (fts5vocab instance rows)' ($cmp -match 'SAME') $cmp

  $m = (Get-FtsMatch $db @('omega_new', 'alpha_one', 'added_later', 'gone_soon', 'foxtrot_six', 'bravo_two')) -join "`n"
  Check 'queries see the new text, not the old, and untouched files stay' `
        ($m -match 'omega_new=1/1' -and $m -match 'alpha_one=0/0' -and $m -match 'added_later=1/1' -and
         $m -match 'gone_soon=0/0' -and $m -match 'foxtrot_six=0/0' -and $m -match 'bravo_two=1/1') $m
} finally { Pop-Location }

if($fail){ Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  foreach ($d23 in @((Join-Path C:\TEMP "draglint_fts_patch_$PID"))) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
