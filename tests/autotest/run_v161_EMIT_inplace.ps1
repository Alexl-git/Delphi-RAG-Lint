<#
  run_v161_EMIT_inplace.ps1 -- 1.61 E4 (lane EMIT): the in-place emit writes only what changed.

  REPARSE 1.60 (lanes\v160\REPARSE\REPORT-FINAL.md): a re-parse IN PLACE ran 2.8x slower than a fresh
  index; the profile sat in TSQLiteSymbolStore.UpsertSymbol (the GH18 reuse UPDATE rewrote every
  column of a kept symbol, so all six symbols indexes were rewritten per row) and PutExtFacts (per-file
  delete + re-insert of four fact tables). 1.61 skips a kept symbol whose columns are all unchanged and
  upserts the fact rows, writing only the rows that differ, then deletes the stale ones.

  Fixture: two units with symbols, var/const/out parameters (symbol_extras), loops (loop_facts),
  literal call arguments (call_literal_args) and FieldByName accesses (ds_field_accesses).
  Base = fresh index; then three edits of uMain.pas, each re-indexed IN PLACE from the base copy and
  compared with a FRESH index of the same edited tree:
    S1 trailing comment after `end.`      -> nothing emitted changes
    S2 blank line inserted at the top      -> every position moves (positive control of the skip:
                                              a skip that missed a change leaves stale lines)
    S3 a loop, a literal call and an out parameter removed -> stale fact rows must go
  CONTENT (all scenarios): an id-free dump of symbols and the four fact tables, in place = fresh.
  COUNTS (the RED part): the calls-stage line
      "in-place emit: W symbol row(s) rewritten, U unchanged; X ext-fact row(s) written, V unchanged"
  S1: W = 0, X = 0, U > 0, V > 0.   S2: W > 0, X > 0.
  RED before 1.61: the line is absent (every kept row was rewritten).
  Run from a neutral CWD (C:\TEMP), pwsh 7. No Python.
#>
[CmdletBinding()]
param(
  [string]$Exe = '',
  [switch]$KeepScratch
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$scratch = Join-Path C:\TEMP "draglint_emit_$PID"
$ErrorActionPreference = 'Stop'; $fail = $false
function Check($n, $ok, $d) {
  Write-Host ("[{0}] {1}" -f (@('FAIL', 'PASS')[[int][bool]$ok]), $n) -ForegroundColor (@('Red', 'Green')[[int][bool]$ok])
  if (-not $ok) { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:fail = $true }
}
try {
$exePath = (Resolve-Path $Exe).Path
if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
New-Item -ItemType Directory -Path $scratch | Out-Null
$env:DRAGLINT_RULE_CACHE = '0'

function Write-Ascii($p, $t) {
  [System.IO.File]::WriteAllText($p, (($t -replace "`r`n", "`n") -replace "`n", "`r`n"), (New-Object System.Text.ASCIIEncoding))
}
function Remove-Db($db) { foreach ($s in '', '-wal', '-shm') { if (Test-Path -LiteralPath "$db$s") { [System.IO.File]::Delete("$db$s") } } }
function Invoke-Engine([string[]]$ArgList) {
  $out = & { $ErrorActionPreference = 'Continue'; & $exePath @ArgList 2>&1 | ForEach-Object { "$_" } } | Out-String
  $script:LastEngineExit = $LASTEXITCODE
  return $out
}
function Index-Tree($dir, $db) { return Invoke-Engine @('index', $dir, '--db', $db) }

# Id-free dump: every column but the ids, symbol ids replaced by the owner's qualified name.
$DUMPS = [ordered]@{
  symbols = 'SELECT f.path, s.kind, s.qualified_name, s.signature, s.modifiers, s.section, s.heritage, s.is_virtual, ' +
            's.is_helper, s.start_line, s.start_col, s.end_line, s.end_col, s.impl_start_line, s.impl_end_line, ' +
            's.prop_access, s.directives, s.vis_explicit, s.generic_params, s.is_class_method, s.inc_variant, ' +
            'p.qualified_name AS parent FROM symbols s JOIN files f ON f.id = s.file_id ' +
            'LEFT JOIN symbols p ON p.id = s.parent_id'
  symbol_extras = 'SELECT f.path, s.qualified_name, s.kind, s.start_line, s.start_col, x.noreturn, x.variant_part, ' +
            'x.variant_tag, x.param_mode, x.param_index FROM symbol_extras x JOIN files f ON f.id = x.file_id ' +
            'JOIN symbols s ON s.id = x.symbol_id'
  ds_field_accesses = 'SELECT f.path, s.qualified_name AS owner, t.ordinal, t.mode, t.line, t.col, t.shape, ' +
            't.dataset_text, t.field_text, t.field_name, t.name_kind, t.name_text, t.accessor, t.root_kind, ' +
            't.root_name, t.root_index, t.with_ctx, t.rhs_start_line, t.rhs_start_col, t.rhs_end_line, ' +
            't.rhs_end_col, t.stmt_line, t.stmt_col FROM ds_field_accesses t JOIN files f ON f.id = t.file_id ' +
            'LEFT JOIN symbols s ON s.id = t.symbol_id'
  loop_facts = 'SELECT f.path, s.qualified_name AS owner, t.ordinal, t.parent, t.kind, t.start_line, t.start_col, ' +
            't.end_line, t.end_col, t.cond_start_line, t.cond_start_col, t.cond_end_line, t.cond_end_col ' +
            'FROM loop_facts t JOIN files f ON f.id = t.file_id LEFT JOIN symbols s ON s.id = t.symbol_id'
  call_literal_args = 'SELECT f.path, s.qualified_name AS owner, t.ordinal, t.call_line, t.call_col, t.callee_name, ' +
            't.receiver_text, t.arg_index, t.arg_count, t.lit_line, t.lit_col, t.lit_kind, t.value ' +
            'FROM call_literal_args t JOIN files f ON f.id = t.file_id LEFT JOIN symbols s ON s.id = t.symbol_id'
}
# One sorted text line per row; `sql --json` rows are POSITIONAL arrays (map them by position).
function Get-Dump($db, $table) {
  $o = Invoke-Engine @('sql', '--query', $DUMPS[$table], '--db', $db, '--json', '--limit', '0')
  $doc = $o | ConvertFrom-Json | ForEach-Object { $_ }
  $lines = foreach ($r in @($doc.rows)) { (@($r) | ForEach-Object { if ($null -eq $_) { '<null>' } else { "$_" } }) -join '|' }
  return ,@($lines | Sort-Object)
}
function Compare-Content($label, $a, $b) {
  foreach ($t in $DUMPS.Keys) {
    $da = Get-Dump $a $t; $db = Get-Dump $b $t
    $diff = @(Compare-Object $da $db)
    Check "$label $t in place = fresh ($($da.Count) row(s))" (($diff.Count -eq 0) -and ($da.Count -eq $db.Count)) `
      (($diff | Select-Object -First 4 | ForEach-Object { "$($_.SideIndicator) $($_.InputObject)" }) -join "`n      ")
  }
}
$EMIT_RX = 'in-place emit: (\d+) symbol row\(s\) rewritten, (\d+) unchanged; (\d+) ext-fact row\(s\) written, (\d+) unchanged'

# ------------------------------------------------------------------ fixture
$src = Join-Path $scratch 'src'
New-Item -ItemType Directory -Path $src | Out-Null
Write-Ascii (Join-Path $src 'uData.pas') @'
unit uData;

interface

uses Data.DB;

type
  TStore = class
  private
    FCount: Integer;
  public
    procedure Load(const AName: string; var ACount: Integer);
    function Peek(AIndex: Integer; out AValue: string): Boolean;
    property Count: Integer read FCount;
  end;

procedure Fail(const AMsg: string);

implementation

uses System.SysUtils;

procedure TStore.Load(const AName: string; var ACount: Integer);
begin
  ACount:= Length(AName);
end;

function TStore.Peek(AIndex: Integer; out AValue: string): Boolean;
begin
  AValue:= IntToStr(AIndex);
  Result:= AIndex > 0;
end;

procedure Fail(const AMsg: string);
begin
  raise Exception.Create(AMsg);
end;

end.
'@
$mainText = @'
unit uMain;

interface

uses Data.DB, uData;

type
  TWorker = class
  private
    FStore: TStore;
  public
    procedure Run(ADs: TDataSet; const ATag: string);
    procedure Each(var ATotal: Integer; out AName: string);
    function Twice(AValue: Integer): Integer;
  end;

implementation

uses System.SysUtils;

procedure TWorker.Run(ADs: TDataSet; const ATag: string);
var
  I, N: Integer;
  S   : string;
begin
  N:= 0;
  for I:= 0 to 9 do
    FStore.Load('alpha', N);
  while N > 0 do
    Dec(N);
  ADs.FieldByName('NAME').AsString:= ATag;
  S:= ADs.FieldByName('CODE').AsString;
  if FStore.Peek(42, S) then
    Fail('peeked');
end;

procedure TWorker.Each(var ATotal: Integer; out AName: string);
var
  K: Integer;
begin
  AName:= 'each';
  repeat
    Inc(ATotal, Twice(7));
    K:= ATotal;
  until K > 100;
end;

function TWorker.Twice(AValue: Integer): Integer;
begin
  Result:= AValue * 2;
end;

end.
'@
$mainPath = Join-Path $src 'uMain.pas'
Write-Ascii $mainPath $mainText

$baseDb = Join-Path $scratch 'base.sqlite'
$o = Index-Tree $src $baseDb
Check 'base index exits 0' ($LastEngineExit -eq 0) ($o -split "`n" | Select-Object -Last 4)
foreach ($t in 'symbol_extras', 'ds_field_accesses', 'loop_facts', 'call_literal_args') {
  $n = (Get-Dump $baseDb $t).Count
  Check "fixture emits $t rows ($n)" ($n -gt 0) 'the fixture no longer exercises this table'
}

$S3 = $mainText -replace "  while N > 0 do\r?\n    Dec\(N\);\r?\n", '' `
                -replace "  if FStore.Peek\(42, S\) then\r?\n    Fail\('peeked'\);\r?\n", '' `
                -replace '; out AName: string\)', ')' -replace "  AName:= 'each';\r?\n", ''
$SCEN = [ordered]@{
  S1 = $mainText + "{ trailing comment }`n"
  S2 = "`n" + $mainText
  S3 = $S3
}
foreach ($id in $SCEN.Keys) {
  Write-Ascii $mainPath $SCEN[$id]
  $ip = Join-Path $scratch "$id-inplace.sqlite"; $fr = Join-Path $scratch "$id-fresh.sqlite"
  Remove-Db $ip; Remove-Db $fr
  [System.IO.File]::Copy($baseDb, $ip, $true)
  $log = Index-Tree $src $ip
  Check "$id in-place index exits 0" ($LastEngineExit -eq 0) ($log -split "`n" | Select-Object -Last 4)
  $null = Index-Tree $src $fr
  Compare-Content $id $ip $fr
  $m = [regex]::Match($log, $EMIT_RX)
  Check "$id prints the in-place emit line" $m.Success 'line absent: kept rows are rewritten blind (RED before 1.61)'
  if ($m.Success) {
    $w = [int]$m.Groups[1].Value; $u = [int]$m.Groups[2].Value; $x = [int]$m.Groups[3].Value; $v = [int]$m.Groups[4].Value
    switch ($id) {
      'S1' {
        Check "S1 no symbol row rewritten ($w), some unchanged ($u)" (($w -eq 0) -and ($u -gt 0)) $m.Value
        Check "S1 no ext-fact row written ($x), some unchanged ($v)" (($x -eq 0) -and ($v -gt 0)) $m.Value
      }
      'S2' {
        Check "S2 moved symbols are rewritten ($w)" ($w -gt 0) $m.Value
        Check "S2 moved fact rows are written ($x)" ($x -gt 0) $m.Value
      }
    }
  }
  Write-Ascii $mainPath $mainText
}

} finally {
  $env:DRAGLINT_RULE_CACHE = $null
  if (-not $KeepScratch -and (Test-Path $scratch)) { [System.IO.Directory]::Delete($scratch, $true) }
}
if ($fail) { Write-Host 'run_v161_EMIT_inplace: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_v161_EMIT_inplace: PASS' -ForegroundColor Green; exit 0
