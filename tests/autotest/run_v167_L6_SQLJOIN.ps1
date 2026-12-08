<#
  run_v167_L6_SQLJOIN.ps1 -- 1.67 L6-SQLJOIN: query --text finds SQL that is
  built over several statements or several concatenated literals.

  THE DEFECT (docs\INBOX-query-text-multiline-sqladd.md). string_literals held
  one row per Pascal literal, so a phrase that spans two Q.SQL.Add lines or two
  operands of SQL.Text := 'a' + 'b' matched nothing: each literal matched alone,
  the joined statement gave 0.

  THE FIX. The extractor also stores the JOINED text of each SQL build as a
  string_literals row of kind 'sql-joined' (source 'pas'): consecutive
  <recv>.Add(..) statements on one SQL-text receiver (per receiver, so two
  interleaved queries stay apart; any other statement such as Clear / Open ends
  the run), and a '+' run of 2+ literals handed to a SQL-text receiver
  (Add argument or SQL.Text / CommandText assignment). Whitespace collapses to
  one space; a dynamic operand splits the text (nothing is glued across it).
  --source sql also returns these rows. Single literals keep their own rows.

  CONTROLS pass on the pre-fix engine (single-literal hits, --kind literal).
  Run from a NEUTRAL CWD. pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '')
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }

$ErrorActionPreference = 'Continue'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:Failed = $true }
}

$exePath = (Resolve-Path $Exe).Path
$work = Join-Path $env:TEMP ('draglint_sqljoin_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $work | Out-Null
$db = Join-Path $work 'sqljoin.sqlite'

$unit = @"
unit uSqlJoin;

interface

uses Data.DB, FireDAC.Comp.Client, Vcl.StdCtrls;

procedure AddChain(Q: TFDQuery);
procedure TextConcat(Q: TFDQuery);
procedure ClearReset(Q: TFDQuery);
procedure Interleaved(QA, QB: TFDQuery);
procedure OneAddConcat(Q: TFDQuery);
procedure DynSplit(Q: TFDQuery; const sCol: string);
procedure MemoLines(M: TMemo);

implementation

procedure AddChain(Q: TFDQuery);
begin
  Q.SQL.Clear;
  Q.SQL.Add('SELECT ALPHA_COL ');
  Q.SQL.Add('FROM ALPHA_TAB');
  // a comment between two Adds keeps the run open
  Q.SQL.Add('WHERE BETA_COL IS NULL');
  Q.Open;
end;

procedure TextConcat(Q: TFDQuery);
begin
  Q.SQL.Text := 'UPDATE GAMMA_TAB ' +
    'SET DELTA_COL = NULL ' +
    'WHERE EPS_ID = :ID';
  Q.ExecSQL;
end;

procedure ClearReset(Q: TFDQuery);
begin
  Q.SQL.Add('SELECT ZETA_COL');
  Q.SQL.Add('FROM ZETA_TAB');
  Q.SQL.Clear;
  Q.SQL.Add('DELETE FROM ETA_TAB');
  Q.SQL.Add('WHERE THETA_COL = 1');
  Q.ExecSQL;
end;

procedure Interleaved(QA, QB: TFDQuery);
begin
  QA.SQL.Clear;
  QB.SQL.Clear;
  QA.SQL.Add('SELECT IOTA_COL');
  QB.SQL.Add('SELECT KAPPA_COL');
  QA.SQL.Add('FROM IOTA_TAB');
  QB.SQL.Add('FROM KAPPA_TAB');
  QA.Open;
  QB.Open;
end;

procedure OneAddConcat(Q: TFDQuery);
begin
  Q.SQL.Add('SELECT RHO_COL ' + 'FROM RHO_TAB');
end;

procedure DynSplit(Q: TFDQuery; const sCol: string);
begin
  Q.SQL.Text := 'UPDATE MU_TAB SET ' + sCol + ' = NULL WHERE NU_ID = 1' +
    ' AND XI_FLAG = 0';
end;

procedure MemoLines(M: TMemo);
begin
  M.Lines.Add('OMICRON one');
  M.Lines.Add('PI two');
end;

end.
"@
[IO.File]::WriteAllText((Join-Path $work 'uSqlJoin.pas'), ($unit -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)

function Hits([string]$phrase, [string[]]$extra = @()) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $exePath query --text $phrase --json --db $db @extra 2>$null }) -join "`n"
  if (-not $raw.Trim()) { return ,@() }
  $j = $raw | ConvertFrom-Json | ForEach-Object { $_ }
  return ,@($j | Where-Object { $_.file_path -like '*uSqlJoin.pas' })
}
function Joined([string]$phrase, [string[]]$extra = @()) { return ,@((Hits $phrase $extra) | Where-Object { $_.kind -eq 'sql-joined' }) }

Push-Location $env:TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $exePath index $work --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'index exits 0' ($LASTEXITCODE -eq 0) "exit=$LASTEXITCODE"

  Write-Host 'CONTROLS (pass on the pre-fix engine):' -ForegroundColor Cyan
  $c = Hits 'BETA_COL IS NULL' @('--kind', 'literal')
  Check 'single literal still matches (--kind literal)' ($c.Count -eq 1) "n=$($c.Count)"
  $c = Hits 'DELTA_COL = NULL' @('--kind', 'literal')
  Check 'single concat operand still matches (--kind literal)' ($c.Count -eq 1) "n=$($c.Count)"
  $c = Hits 'ALPHA_TAB WHERE' @('--kind', 'literal')
  Check '--kind literal never returns a joined row' ($c.Count -eq 0) "n=$($c.Count)"

  Write-Host 'JOINED SQL (RED on the pre-fix engine):' -ForegroundColor Cyan
  $h = Joined 'ALPHA_TAB WHERE BETA_COL'
  Check 'SQL.Add chain: phrase across Adds' ($h.Count -eq 1) "n=$($h.Count)"
  if ($h.Count -eq 1) {
    Check 'SQL.Add chain: text is the whole statement, one space' ($h[0].text -ceq 'SELECT ALPHA_COL FROM ALPHA_TAB WHERE BETA_COL IS NULL') "text='$($h[0].text)'"
    Check 'SQL.Add chain: row starts at the first Add' ($h[0].start_line -eq 20) "line=$($h[0].start_line)"
    Check 'SQL.Add chain: owner is the routine' ($h[0].owner_name -eq 'uSqlJoin.AddChain') "owner=$($h[0].owner_name)"
  }
  $h = Joined 'FROM ALPHA_TAB WHERE BETA_COL IS NULL' @('--substring')
  Check 'SQL.Add chain: --substring across Adds' ($h.Count -eq 1) "n=$($h.Count)"
  $h = Joined 'ALPHA_TAB WHERE BETA_COL' @('--source', 'sql')
  Check '--source sql returns the joined row' ($h.Count -eq 1) "n=$($h.Count)"
  $h = Joined 'GAMMA_TAB SET DELTA_COL'
  Check 'SQL.Text concatenation joined' ($h.Count -eq 1) "n=$($h.Count)"
  $h = Joined 'ETA_TAB WHERE THETA_COL'
  Check 'run after Clear joined' ($h.Count -eq 1) "n=$($h.Count)"
  $h = Joined 'IOTA_COL FROM IOTA_TAB'
  Check 'interleaved receiver A joined' ($h.Count -eq 1) "n=$($h.Count)"
  $h = Joined 'KAPPA_COL FROM KAPPA_TAB'
  Check 'interleaved receiver B joined' ($h.Count -eq 1) "n=$($h.Count)"
  $h = Joined 'RHO_COL FROM RHO_TAB'
  Check 'one Add with a literal concatenation joined' ($h.Count -eq 1) "n=$($h.Count)"
  $h = Joined 'NU_ID = 1 AND XI_FLAG'
  Check 'static segment after a dynamic operand joined' ($h.Count -eq 1) "n=$($h.Count)"

  Write-Host 'OVER-CAPTURE GUARDS:' -ForegroundColor Cyan
  $h = Hits 'ZETA_TAB DELETE'
  Check 'Clear ends the run (no text across it)' ($h.Count -eq 0) "n=$($h.Count)"
  $h = Hits 'KAPPA_COL FROM IOTA_TAB'
  Check 'interleaved receivers never mix (B into A)' ($h.Count -eq 0) "n=$($h.Count)"
  $h = Hits 'IOTA_COL SELECT KAPPA_COL'
  Check 'interleaved receivers never mix (A then B)' ($h.Count -eq 0) "n=$($h.Count)"
  $h = Hits 'MU_TAB SET NULL WHERE'
  Check 'nothing glued across a dynamic operand' ($h.Count -eq 0) "n=$($h.Count)"
  $h = Hits 'OMICRON one PI two'
  Check 'Memo.Lines.Add is not a SQL receiver' ($h.Count -eq 0) "n=$($h.Count)"
  $h = Hits 'ALPHA_COL FROM ALPHA_TAB WHERE BETA_COL IS NULL SELECT'
  Check 'Open ends the run (next routine not appended)' ($h.Count -eq 0) "n=$($h.Count)"
} finally { Pop-Location }

if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally { Remove-WorkDir $work -Keep:($env:DL_KEEP_WORKDIR -eq '1') }