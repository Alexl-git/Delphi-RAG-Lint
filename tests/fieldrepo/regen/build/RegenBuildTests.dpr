program RegenBuildTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.65 lane RG-B -- console tests of repo regen-build (RG-PUMP, SPEC-db-regeneration sections 4, 5, 8;
  twin tests\dltester\areas\t4e2\DLT.T4e2.V165RgB.pas, modes plain and -ViaModules).
  P = pure (DRagLint.FieldRepo.RegenBuild): plan SQL split (';' files and SET TERM scripts), the load map, target
  refusals, the journal ownership rule of --discard, seed CSV, the pump over fake row source / sink.
  L = live, on a private embedded Firebird 4 (folder in DL_TEST_FB_EMBED): a SOURCE from ..\verify\source.sql, a plan
  from its live schema, dry run (writes nothing), the build (every row count equal, verify 0 findings, sequences and
  identity continue, marker cleared), refusals (existing target untouched, source as target, OpenMode, remote, edited
  plan, another source, a source changed since the plan), POSITIVE CONTROLS (a sink that loses a row -> FAILED +
  INCOMPLETE; a sink that changes a value -> verify finding, exit 1), --discard (only what the journal created), a
  selected drop-column (dropped\ CSV), a seed table, and the source unchanged at the end.
  Output: PASS / FAIL / SKIP lines, then "SUMMARY pass=N fail=M"; exit 0 only when fail=0. }

uses
  DRagLint.Core.DirWalk in '..\..\..\..\src\core\DRagLint.Core.DirWalk.pas',
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Variants,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.Phys.IBBase,
  FireDAC.Phys.SQLite,
  FireDAC.Phys.SQLiteDef,
  FireDAC.Stan.ExprFuncs,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DatS,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.Sql.WideBind in '..\..\..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.Schema in '..\..\..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.FbSchemaRead in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbSchemaRead.pas',
  DRagLint.FieldRepo.RegenProc in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenProc.pas',
  DRagLint.FieldRepo.RegenProcFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenProcFb.pas',
  DRagLint.FieldRepo.RegenSql in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenSql.pas',
  DRagLint.FieldRepo.RegenPlan in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenPlan.pas',
  DRagLint.FieldRepo.RegenVerify in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenVerify.pas',
  DRagLint.FieldRepo.RegenVerifyFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenVerifyFb.pas',
  DRagLint.FieldRepo.RegenBuild in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenBuild.pas',
  DRagLint.FieldRepo.RegenBuildFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenBuildFb.pas',
  DRagLint.CLI.RepoRegen in '..\..\..\..\src\cli\DRagLint.CLI.RepoRegen.pas',
  DRagLint.PipeMod.RegenAdapter in '..\..\..\..\src\sql\DRagLint.PipeMod.RegenAdapter.pas',
  DRagLint.PipeMod.Protocol in '..\..\..\..\src\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\..\src\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\..\src\pipemod\DRagLint.PipeMod.CsvText.pas',
  PipeMod.Firebird.Driver in '..\..\..\..\src\tools\data-modules\firebird\PipeMod.Firebird.Driver.pas',
  DRagLint.Core.JsonFile in '..\..\..\..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.Model in '..\..\..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.PipeMod.Driver in '..\..\..\..\src\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\..\src\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  DRagLint.FieldRepo.BackupManifest in '..\..\..\..\src\sql\DRagLint.FieldRepo.BackupManifest.pas',
  DRagLint.FieldRepo.DbProvider in '..\..\..\..\src\sql\DRagLint.FieldRepo.DbProvider.pas',
  DRagLint.FieldRepo.DbProviderFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.DbProviderFb.pas',
  DRagLint.FieldRepo.FbImport in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbImport.pas',
  DRagLint.FieldRepo.Kinds in '..\..\..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.NoneRecord in '..\..\..\..\src\sql\DRagLint.FieldRepo.NoneRecord.pas',
  DRagLint.FieldRepo.RegenDdl in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenDdl.pas',
  DRagLint.FieldRepo.RegenRepoRead in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenRepoRead.pas',
  DRagLint.Sql.FbConnString in '..\..\..\..\src\sql\DRagLint.Sql.FbConnString.pas',
  DRagLint.Core.CmdArgs in '..\..\..\..\src\core\DRagLint.Core.CmdArgs.pas',
  DRagLint.Core.PageHint in '..\..\..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.OutputEncoding in '..\..\..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.ThreadEnd in '..\..\..\..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  SEQ_SOURCE = 12;
  IDENTITY_NEXT = 3;
  PUMP_ROWS = 5;
  PUMP_BATCH = 2;
  PUMP_BATCHES = 3;
  DROPPED_ROWS = 3;
  SEED_ROWS = 2;
  EXIT_OK = 0;
  EXIT_DIFF = 1;
  EXIT_REFUSED = 2;
  LOAD_JSON = '{"format": "drag-lint regen-load 1", "tables": [' +
    '{"table": "T", "from": "source", "expected_rows": 4, "order_by": ["ID"], "identity_always": true,' +
    ' "columns": [{"name": "ID", "expr": "\"ID\""}, {"name": "C", "expr": null}, {"name": "N", "expr": "CAST(\"N\" AS BIGINT)"}]},' +
    '{"table": "E", "from": "empty", "expected_rows": null, "order_by": [], "identity_always": false, "columns": []}]}';

var
  GPass, GFail: Integer;
  GDir: string;
  GFbLink: TFDPhysFBDriverLink;
  GLog: TStringList;
  GViaModules: string;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, (if pDetail = '' then '' else ' -- ' + pDetail));
  end;
end;

{ ---- fakes for the pump --------------------------------------------------------------------------------------------- }

type
  TFakeSource = class(TInterfacedObject, IRegenRowSource)
  private
    FLeft: Integer;
  public
    procedure BeginLoad;
    function OpenTable(const pLoad: TRgLoad): Int64;
    function ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
    procedure CloseTable;
    procedure EndLoad;
  end;

  TFakeSink = class(TInterfacedObject, IRegenRowSink)
  public
    Batches, Rows: Integer;
    procedure OpenTable(const pLoad: TRgLoad);
    procedure WriteBatch(const pBatch: TRgRowBatch);
    function CloseTable: Int64;
  end;

  { positive controls: wrap the real sink and lose / change data of one table }
  TMode = (tmLoseRow, tmChangeValue);
  TFaultySink = class(TInterfacedObject, IRegenRowSink)
  private
    FInner: IRegenRowSink;
    FMode: TMode;
    FTable: string;
    FActive: Boolean;
  public
    constructor Create(const pInner: IRegenRowSink; pMode: TMode; const pTable: string);
    procedure OpenTable(const pLoad: TRgLoad);
    procedure WriteBatch(const pBatch: TRgRowBatch);
    function CloseTable: Int64;
  end;

procedure TFakeSource.BeginLoad;
begin
end;

function TFakeSource.OpenTable(const pLoad: TRgLoad): Int64;
begin
  FLeft := PUMP_ROWS;
  Result := PUMP_ROWS;
end;

function TFakeSource.ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
begin
  pBatch.Types := [ftInteger];
  pBatch.Rows := nil;
  while (FLeft > 0) and (Length(pBatch.Rows) < pMax) do
  begin
    pBatch.Rows := pBatch.Rows + [[Variant(FLeft)]];
    Dec(FLeft);
  end;
  Result := Length(pBatch.Rows) > 0;
end;

procedure TFakeSource.CloseTable;
begin
end;

procedure TFakeSource.EndLoad;
begin
end;

procedure TFakeSink.OpenTable(const pLoad: TRgLoad);
begin
end;

procedure TFakeSink.WriteBatch(const pBatch: TRgRowBatch);
begin
  Inc(Batches);
  Inc(Rows, Length(pBatch.Rows));
end;

function TFakeSink.CloseTable: Int64;
begin
  Result := Rows;
end;

constructor TFaultySink.Create(const pInner: IRegenRowSink; pMode: TMode; const pTable: string);
begin
  inherited Create;
  FInner := pInner;
  FMode := pMode;
  FTable := pTable;
end;

procedure TFaultySink.OpenTable(const pLoad: TRgLoad);
begin
  FActive := pLoad.Table = FTable;
  FInner.OpenTable(pLoad);
end;

procedure TFaultySink.WriteBatch(const pBatch: TRgRowBatch);
var
  VBatch: TRgRowBatch;
begin
  VBatch := pBatch;
  if FActive and (FMode = tmLoseRow) then
    VBatch.Rows := Copy(pBatch.Rows, 1, MaxInt)
  else if FActive then
  begin
    VBatch.Rows := Copy(pBatch.Rows);
    VBatch.Rows[0] := Copy(pBatch.Rows[0]);
    for var i := 0 to High(VBatch.Types) do
      if VBatch.Types[i] in [ftString, ftWideString] then
      begin
        VBatch.Rows[0][i] := 'changed';
        Break;
      end;
  end;
  if Length(VBatch.Rows) > 0 then
    FInner.WriteBatch(VBatch);
end;

function TFaultySink.CloseTable: Int64;
begin
  Result := FInner.CloseTable;
end;

{ ---- fakes for the journaled pump (1.67 PIPEMOD-FB, SPEC-PIPEMOD 3.8): rows 1..N in key order, a per-batch durable sink ---- }

type
  TJSource = class(TInterfacedObject, IRegenRowSource, IRegenRowSourceResumable)
  public
    Total, Next: Integer;
    Skipped: Int64;
    constructor Create(pTotal: Integer);
    procedure BeginLoad;
    function OpenTable(const pLoad: TRgLoad): Int64;
    function OpenTableAt(const pLoad: TRgLoad; pSkipRows: Int64): Int64;
    function ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
    procedure CloseTable;
    procedure EndLoad;
  end;

  { CrashBefore = batch number whose WriteBatch raises before writing (-1 = never); LoseAckAt = batch number whose rows
    are made durable and THEN the call raises (the ack lost in a crash) }
  TJSink = class(TInterfacedObject, IRegenRowSink, IRegenRowSinkResumable)
  public
    Store: TArray<Integer>;
    Session, NextBatch, CrashBefore, LoseAckAt, Truncated: Integer;
    FromBatch: Integer;
    constructor Create;
    procedure OpenTable(const pLoad: TRgLoad);
    procedure OpenTableAt(const pLoad: TRgLoad; const pFrom: TRgBatchMark);
    procedure WriteBatch(const pBatch: TRgRowBatch);
    function CloseTable: Int64;
    function CommittedRows(const pLoad: TRgLoad): Int64;
    procedure Truncate(const pLoad: TRgLoad);
    function Chain: string;
  end;

constructor TJSource.Create(pTotal: Integer);
begin
  inherited Create;
  Total := pTotal;
end;

procedure TJSource.BeginLoad;
begin
end;

function TJSource.OpenTable(const pLoad: TRgLoad): Int64;
begin
  Result := OpenTableAt(pLoad, 0);
end;

function TJSource.OpenTableAt(const pLoad: TRgLoad; pSkipRows: Int64): Int64;
begin
  Skipped := pSkipRows;
  Next := pSkipRows + 1;
  Result := Total;
end;

function TJSource.ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
begin
  pBatch.Types := [ftInteger];
  pBatch.Rows := nil;
  while (Next <= Total) and (Length(pBatch.Rows) < pMax) do
  begin
    pBatch.Rows := pBatch.Rows + [[Variant(Next)]];
    Inc(Next);
  end;
  Result := Length(pBatch.Rows) > 0;
end;

procedure TJSource.CloseTable;
begin
end;

procedure TJSource.EndLoad;
begin
end;

constructor TJSink.Create;
begin
  inherited Create;
  CrashBefore := -1;
  LoseAckAt := -1;
  FromBatch := -2;
end;

procedure TJSink.OpenTable(const pLoad: TRgLoad);
var
  vFresh: TRgBatchMark;
begin
  vFresh := Default(TRgBatchMark);
  vFresh.Batch := -1;
  OpenTableAt(pLoad, vFresh);
end;

procedure TJSink.OpenTableAt(const pLoad: TRgLoad; const pFrom: TRgBatchMark);
begin
  FromBatch := pFrom.Batch;
  NextBatch := pFrom.Batch + 1;
  Session := 0;
end;

procedure TJSink.WriteBatch(const pBatch: TRgRowBatch);
begin
  if NextBatch = CrashBefore then
    raise Exception.Create('crash before batch ' + IntToStr(NextBatch));
  for var vRow in pBatch.Rows do
    Store := Store + [Integer(vRow[0])];
  Inc(Session, Length(pBatch.Rows));
  Inc(NextBatch);
  if NextBatch - 1 = LoseAckAt then
    raise Exception.Create('ack of batch ' + IntToStr(NextBatch - 1) + ' lost');
end;

function TJSink.CloseTable: Int64;
begin
  Result := Session;
end;

function TJSink.CommittedRows(const pLoad: TRgLoad): Int64;
begin
  Result := Length(Store);
end;

procedure TJSink.Truncate(const pLoad: TRgLoad);
begin
  Store := nil;
  Inc(Truncated);
end;

function TJSink.Chain: string;
var
  vSum: Int64;
begin
  vSum := 0;
  for var vValue in Store do
    vSum := vSum * 31 + vValue;
  Result := 'c' + IntToStr(vSum);
end;

{ the rows 1..N exactly once, in order }
function StoreIsOneToN(const pStore: TArray<Integer>; pN: Integer): Boolean;
begin
  Result := Length(pStore) = pN;
  for var i := 0 to High(pStore) do
    Result := Result and (pStore[i] = i + 1);
end;

{ ---- P: pure ---------------------------------------------------------------------------------------------------------- }

procedure TestPure;
var
  VParts, VHeader: TArray<string>;
  VLoads: TArray<TRgLoad>;
  VRows: TArray<TArray<Variant>>;
  VSink: TFakeSink;
  VSinkRef: IRegenRowSink;
  VSourceRows, VWritten: Int64;
  VJournal: string;
  VNegZero: Double;
  VLossy: string;
begin
  VParts := SplitPlanSql('-- drag-lint repo regen-plan: 20-tables'#13#10'CREATE TABLE A (X VARCHAR(5) DEFAULT '';'','#13#10 +
    '  "Y;Z" INTEGER);'#13#10'COMMENT ON TABLE A IS ''a;b -- not a comment'';'#13#10);
  Check('P1 a ;-file splits into 2 statements; ; inside strings and quoted names is kept', (Length(VParts) = 2)
    and VParts[0].StartsWith('CREATE TABLE A') and VParts[0].Contains('"Y;Z"') and VParts[1].EndsWith('-- not a comment'''),
    string.Join(' | ', VParts));
  VParts := SplitPlanSql('-- drag-lint repo regen-plan: 70-procedural'#13#10'SET TERM ^ ;'#13#10#13#10 +
    'CREATE PROCEDURE P AS'#13#10'BEGIN'#13#10'  X = 1;'#13#10'END'#13#10'^'#13#10#13#10'CREATE EXCEPTION E ''x'''#13#10'^' +
    #13#10#13#10'SET TERM ; ^'#13#10);
  Check('P2 a SET TERM script splits on ^ lines; the body keeps its ;', (Length(VParts) = 2) and VParts[0].Contains('X = 1;')
    and (VParts[1] = 'CREATE EXCEPTION E ''x'''), string.Join(' | ', VParts));
  Check('P3 a file with only a header has no statement', Length(SplitPlanSql('-- x'#13#10'-- y'#13#10)) = 0);
  VLoads := ParseBuildLoads(LOAD_JSON);
  Check('P4 the load map reads every field', (Length(VLoads) = 2) and (VLoads[0].Table = 'T') and (VLoads[0].ExpectedRows = 4)
    and VLoads[0].IdentityAlways and (Length(VLoads[0].Columns) = 3) and (VLoads[0].Columns[1].Expression = '')
    and (VLoads[0].Columns[2].Expression = 'CAST("N" AS BIGINT)') and (VLoads[1].From = 'empty') and (VLoads[1].ExpectedRows = -1));
  Check('P5 the loaded columns skip a column without expression', Length(LoadedColumns(VLoads[0])) = 2);
  Check('P6 a load map of another format is refused', (function: Boolean
    begin
      try
        ParseBuildLoads('{"format": "x", "tables": []}');
        Result := False;
      except
        on ERgBuildError do
          Result := True;
      end;
    end)());
  Check('P7 a local full path is a usable target', TargetRefusal('Database=C:\x\new.fdb;User_Name=SYSDBA', 'C:\x\src.fdb') = '');
  Check('P8 a server target is refused', TargetRefusal('Database=srv:C:\x\new.fdb', '').Contains('LOCAL'));
  Check('P9 a Server key is refused', TargetRefusal('Database=C:\x\new.fdb;Server=srv', '').Contains('Server'));
  Check('P10 a relative target is refused', TargetRefusal('Database=new.fdb', '').Contains('full local path'));
  Check('P11 the source as target is refused', TargetRefusal('Database=C:\X\SRC.FDB', 'c:\x\src.fdb').Contains('source'));
  Check('P12 no Database is refused', TargetRefusal('User_Name=SYSDBA', '') <> '');
  VJournal := JournalLine(Now, RG_J_CREATED, 'target=C:\x\new.fdb plan=abc page_size=8192') + #13#10;
  Check('P13 the journal owns a target this plan created', JournalOwnsTarget(VJournal, 'C:\X\NEW.FDB', 'abc'));
  Check('P14 ... not for another plan hash', not JournalOwnsTarget(VJournal, 'C:\x\new.fdb', 'abd'));
  Check('P15 ... not for a file whose name only starts the same', not JournalOwnsTarget(VJournal, 'C:\x\new.fd', 'abc'));
  Check('P16 ... not after a DISCARDED line', not JournalOwnsTarget(VJournal + JournalLine(Now, RG_J_DISCARDED,
    'target=C:\x\new.fdb plan=abc') + #13#10, 'C:\x\new.fdb', 'abc'));
  Check('P16a a BUILT target (no FAILED after it) is a live database: --discard refuses', not JournalOwnsTarget(VJournal + JournalLine(Now, RG_J_BUILT,
    'target=C:\x\new.fdb in 3 s') + #13#10 + JournalLine(Now, RG_J_VERIFIED, '0 findings') + #13#10, 'C:\x\new.fdb', 'abc'));
  Check('P16b ... a BUILT target whose verify FAILED is discardable', JournalOwnsTarget(VJournal + JournalLine(Now, RG_J_BUILT,
    'target=C:\x\new.fdb in 3 s') + #13#10 + JournalLine(Now, RG_J_FAILED, 'regen-verify: 2 finding(s)') + #13#10, 'C:\x\new.fdb', 'abc'));
  VRows := ParseSeedCsv('ID,NAME,NOTE'#13#10'1,"a,b",'#13#10'2,"say ""hi""",""'#13#10, VHeader);
  Check('P17 seed CSV: header, quoted separator, doubled quote, NULL vs empty string', (Length(VHeader) = 3)
    and (Length(VRows) = 2) and (VRows[0][1] = 'a,b') and VarIsNull(VRows[0][2]) and (VRows[1][1] = 'say "hi"')
    and not VarIsNull(VRows[1][2]) and (VRows[1][2] = ''));
  VRows := ParseSeedCsv('A'#13#10'x'#13#10#13#10'y'#13#10, VHeader);
  Check('P17a one-column seed CSV: an empty line after the header is a NULL row, not a blank line', (Length(VRows) = 3)
    and VarIsNull(VRows[1][0]) and (VRows[2][0] = 'y'));
  VRows := ParseSeedCsv('A,B'#13#10#13#10'1,2'#13#10, VHeader);
  Check('P17b two columns: a blank line is still skipped', Length(VRows) = 1);
  Check('P18 CsvField writes what ParseSeedCsv reads', (CsvField(Null) = '') and (CsvField('a"b') = '"a""b"'));
  Check('P18a CsvField: timestamp keeps its milliseconds', CsvField(VarFromDateTime(EncodeDate(2026, 12, 3) + EncodeTime(4, 5, 6, 789))) = '"2026-12-03 04:05:06.789"');
  Check('P18b CsvField: a float ignores the locale decimal separator', (function: Boolean
    var
      VSaved: Char;
    begin
      VSaved := FormatSettings.DecimalSeparator;
      FormatSettings.DecimalSeparator := ',';
      try
        Result := CsvField(Double(1.5)) = '"1.5"';
      finally
        FormatSettings.DecimalSeparator := VSaved;
      end;
    end)());
  Check('P18c CsvField: a binary value is refused, not degraded', (function: Boolean
    begin
      Result := False;
      try
        CsvField(VarArrayOf([1, 2]));
      except
        on ERgBuildError do
          Result := True;
      end;
    end)());
  Check('P19 a CSV row with a missing field is refused', (function: Boolean
    begin
      try
        ParseSeedCsv('A,B'#13#10'1'#13#10, VHeader);
        Result := False;
      except
        on ERgBuildError do
          Result := True;
      end;
    end)());
  VSink := TFakeSink.Create;
  VSinkRef := VSink;
  VWritten := PumpTable(TFakeSource.Create, VSinkRef, VLoads[0], PUMP_BATCH, VSourceRows);
  Check('P20 the pump moves 5 rows in batches of 2 (3 batches) and reports the source count', (VWritten = PUMP_ROWS)
    and (VSourceRows = PUMP_ROWS) and (VSink.Batches = PUMP_BATCHES), Format('written=%d batches=%d', [VWritten, VSink.Batches]));
  { 1.67 PIPEMOD-FB (finding of PIPEMOD-CORE): the dropped-column CSV is the only copy of the data -- a double must read
    back to the same bits (15 significant digits did not: 0.1 + 0.2 came back as 0.3) }
  VJournal := '';
  { 1.67 L2 T-3-15: the brief's values too -- 0.1, 1/3, 1e-300, -0.0 (made at run time: a literal may fold to +0), +/-MaxDouble }
  VNegZero := 0;
  VNegZero := -VNegZero;
  VLossy := '';
  for var VDouble in TArray<Double>.Create(Double(0.1) + Double(0.2), 1 / 3, 1E300 / 7, 123456789.12345678,
    -1.7976931348623157E308, 0.5, 0.1, 1E-300, VNegZero, 1.7976931348623157E308) do
  begin
    var VField := CsvField(VDouble);
    var VCsv := Default(TPipeModCsvField);
    VCsv.Text := VField.DeQuotedString('"');
    var VColumn := Default(TPipeModColumn);
    VColumn.Wire := pwF64;
    var VBack: Double := 0;
    try
      VBack := PmValueOfCsv(VColumn, VCsv).AsFloat; { the dialect's own reader: decimal or C99 hex }
    except
      on E: Exception do
        VJournal := VJournal + '(' + E.Message + ') ';
    end;
    if not CompareMem(@VBack, @VDouble, SizeOf(Double)) then
      VJournal := VJournal + VField + ' ';
    { positive control: the RTL's FloatToStr text (15 digits) must NOT read back to these bits for at least one of the values }
    var VLossyBack: Double := 0;
    if not TryStrToFloat(FloatToStr(VDouble, TFormatSettings.Invariant), VLossyBack, TFormatSettings.Invariant) or
      not CompareMem(@VLossyBack, @VDouble, SizeOf(Double)) then
      VLossy := VLossy + FloatToStr(VDouble, TFormatSettings.Invariant) + ' ';
  end;
  Check('P21 CsvField writes a double so that it reads back to the same value (shortest round-trip form)', VJournal = '',
    'not round-tripped: ' + VJournal);
  Check('P21b CONTROL: FloatToStr text loses bits for some of the same values (so P21 would fail on a FloatToStr writer)', VLossy <> '', 'FloatToStr round-tripped them all');
  Check('P22 ... and still in the short form where 15 digits are exact (0.5 -> "0.5", 0.1 -> "0.1")',
    (CsvField(Double(0.5)) = '"0.5"') and (CsvField(Double(0.1)) = '"0.1"'), CsvField(Double(0.1)));
end;

{ ---- J: the journaled pump and its resume (1.67 PIPEMOD-FB, SPEC-PIPEMOD 3.8 / 5.2) ------------------------------------ }

procedure TestJournaled;
const
  J_ROWS = 5;
  J_BATCH = 2;
var
  vJournal: TStringList;
  vLoad, vNoKey: TRgLoad;
  vSource: TJSource;
  vSink: TJSink;
  vSourceRef: IRegenRowSource;
  vSinkRef: IRegenRowSink;
  vRows, vWritten: Int64;
  vState: TRgTableJournal;
  vAppend: TProc<string, string>;
  vFailed: Boolean;
begin
  vJournal := TStringList.Create;
  try
    vAppend :=
      procedure(pWord, pDetail: string)
      begin
        vJournal.Add(JournalLine(Now, pWord, pDetail));
      end;
    vLoad := Default(TRgLoad);
    vLoad.Table := 'T';
    vLoad.From := RG_FROM_SOURCE;
    vLoad.OrderBy := ['ID'];
    vLoad.Columns := [Default(TRgLoadColumn)];
    vLoad.Columns[0].Name := 'ID';
    vLoad.Columns[0].Expression := '"ID"';
    vNoKey := vLoad;
    vNoKey.OrderBy := nil;
    Check('J1 RG_BATCH_ROWS is 1000 (R5: fixed batches, default 1000 rows)', RG_BATCH_ROWS = 1000);

    { a fresh journaled load: TABLE-BEGIN, one BATCH per durable batch, TABLE-DONE }
    vSource := TJSource.Create(J_ROWS);
    vSourceRef := vSource;
    vSink := TJSink.Create;
    vSinkRef := vSink;
    vWritten := PumpTableJournaled(vSourceRef, vSinkRef, vLoad, J_BATCH, vAppend, Default(TRgTableJournal), vRows);
    vState := JournalTableState(vJournal.Text, 'T');
    Check('J2 a fresh journaled load writes 5 rows, 3 BATCH lines (rows_total 2, 4, 5) and TABLE-DONE', (vWritten = J_ROWS)
      and (vRows = J_ROWS) and StoreIsOneToN(vSink.Store, J_ROWS) and vJournal.Text.Contains(' BATCH table=T batch=2 rows=1 rows_total=5 ')
      and vState.Begun and vState.Done and (vState.SourceRows = J_ROWS) and (vState.Last.Batch = 2) and (vState.Last.RowsTotal = J_ROWS)
      and (vState.Last.Chain = vSink.Chain), vJournal.Text);

    { not resumable (the 1.65 fakes): plain PumpTable + "resumable=no", no BATCH line }
    vJournal.Clear;
    vWritten := PumpTableJournaled(TFakeSource.Create, TFakeSink.Create, vLoad, J_BATCH, vAppend, Default(TRgTableJournal), vRows);
    Check('J3 without the resumable interfaces: PumpTable, TABLE-BEGIN says resumable=no, no BATCH line', (vWritten = PUMP_ROWS)
      and vJournal.Text.Contains('resumable=no') and not vJournal.Text.Contains(' BATCH '), vJournal.Text);

    { crash before batch 1: batch 0 is durable and journaled; the resume skips 2 source rows and continues at batch 1 }
    vJournal.Clear;
    vSource := TJSource.Create(J_ROWS);
    vSourceRef := vSource;
    vSink := TJSink.Create;
    vSinkRef := vSink;
    vSink.CrashBefore := 1;
    vFailed := False;
    try
      PumpTableJournaled(vSourceRef, vSinkRef, vLoad, J_BATCH, vAppend, Default(TRgTableJournal), vRows);
    except
      vFailed := True;
    end;
    vState := JournalTableState(vJournal.Text, 'T');
    Check('J4a the crash leaves batch 0 journaled, the table not done', vFailed and vState.Begun and not vState.Done
      and (vState.Last.Batch = 0) and (vState.Last.RowsTotal = J_BATCH), vJournal.Text);
    vSink.CrashBefore := -1;
    vSource := TJSource.Create(J_ROWS);
    vSourceRef := vSource;
    vWritten := PumpTableJournaled(vSourceRef, vSinkRef, vLoad, J_BATCH, vAppend, vState, vRows);
    Check('J4 the resume continues from row 2 at batch 1: the target holds rows 1..5 exactly once', (vWritten = J_ROWS)
      and (vSource.Skipped = J_BATCH) and (vSink.FromBatch = 0) and (vSink.Truncated = 0) and StoreIsOneToN(vSink.Store, J_ROWS)
      and vJournal.Text.Contains(' RESUMED table=T from_rows=2') and JournalTableState(vJournal.Text, 'T').Done,
      Format('written=%d skipped=%d from=%d store=%d', [vWritten, vSource.Skipped, vSink.FromBatch, Length(vSink.Store)]));

    { the lost ack: batch 1 is durable, the journal says batch 0 -> counts differ -> truncate + reload from row 0 }
    vJournal.Clear;
    vSink := TJSink.Create;
    vSinkRef := vSink;
    vSink.LoseAckAt := 1;
    try
      PumpTableJournaled(TJSource.Create(J_ROWS), vSinkRef, vLoad, J_BATCH, vAppend, Default(TRgTableJournal), vRows);
    except
      { expected }
    end;
    vState := JournalTableState(vJournal.Text, 'T');
    vSink.LoseAckAt := -1;
    vSource := TJSource.Create(J_ROWS);
    vSourceRef := vSource;
    vWritten := PumpTableJournaled(vSourceRef, vSinkRef, vLoad, J_BATCH, vAppend, vState, vRows);
    Check('J5 a lost ack (target 4 rows, journal 2): truncate and reload from row 0, rows 1..5 exactly once', (vState.Last.RowsTotal = J_BATCH)
      and (vWritten = J_ROWS) and (vSink.Truncated = 1) and (vSource.Skipped = 0) and StoreIsOneToN(vSink.Store, J_ROWS)
      and vJournal.Text.Contains(' RESUMED table=T restarted'), vJournal.Text);

    { a table without a key is never resumed mid-table }
    vJournal.Clear;
    vSink := TJSink.Create;
    vSinkRef := vSink;
    vSink.CrashBefore := 1;
    try
      PumpTableJournaled(TJSource.Create(J_ROWS), vSinkRef, vNoKey, J_BATCH, vAppend, Default(TRgTableJournal), vRows);
    except
      { expected }
    end;
    vSink.CrashBefore := -1;
    vSource := TJSource.Create(J_ROWS);
    vSourceRef := vSource;
    vWritten := PumpTableJournaled(vSourceRef, vSinkRef, vNoKey, J_BATCH, vAppend, JournalTableState(vJournal.Text, 'T'), vRows);
    Check('J6 a table without a key restarts from row 0 (truncate), never mid-table', (vWritten = J_ROWS) and (vSink.Truncated = 1)
      and (vSource.Skipped = 0) and StoreIsOneToN(vSink.Store, J_ROWS), vJournal.Text);

    { the source changed since the interrupted run: refused by name }
    vJournal.Clear;
    vSink := TJSink.Create;
    vSinkRef := vSink;
    vSink.CrashBefore := 1;
    try
      PumpTableJournaled(TJSource.Create(J_ROWS), vSinkRef, vLoad, J_BATCH, vAppend, Default(TRgTableJournal), vRows);
    except
      { expected }
    end;
    vSink.CrashBefore := -1;
    vFailed := False;
    try
      PumpTableJournaled(TJSource.Create(J_ROWS + 1), vSinkRef, vLoad, J_BATCH, vAppend, JournalTableState(vJournal.Text, 'T'), vRows);
    except
      on E: ERgBuildError do
        vFailed := E.Message.Contains('source changed since the interrupted run');
    end;
    Check('J7 a source whose count changed since the interrupted run is refused, nothing more written', vFailed
      and (Length(vSink.Store) = J_BATCH));

    { a resume over a sink that is not resumable is refused }
    vFailed := False;
    try
      PumpTableJournaled(TJSource.Create(J_ROWS), TFakeSink.Create, vLoad, J_BATCH, vAppend, JournalTableState(vJournal.Text, 'T'), vRows);
    except
      on E: ERgBuildError do
        vFailed := E.Message.Contains('not resumable');
    end;
    Check('J8 a resume through a row sink that is not resumable is refused', vFailed);
    vState := JournalTableState(JournalLine(Now, RG_J_TABLE_BEGIN, 'table=OTHER source_rows=9 columns=1 order_by=ID'), 'T');
    Check('J9 another table''s lines do not count', not vState.Begun and (vState.Last.Batch = -1));
  finally
    vJournal.Free;
  end;
end;

{ ---- L: live --------------------------------------------------------------------------------------------------------- }

function Conn(const pFile: string): string;
begin
  Result := 'Database=' + pFile + ';User_Name=SYSDBA;Password=unused';
end;

function OpenConn(const pFile: string; pCreate: Boolean; const pCharset: string = 'UTF8'): TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  Result.LoginPrompt := False;
  Result.Params.Text := 'DriverID=FB' + sLineBreak + StringReplace(Conn(pFile), ';', sLineBreak, [rfReplaceAll]) + sLineBreak +
    'CharacterSet=' + pCharset + (if pCreate then sLineBreak + 'OpenMode=Create' + sLineBreak + 'PageSize=8192' + sLineBreak +
    'SQLDialect=3' else '');
  Result.ResourceOptions.MacroCreate := False;
  Result.ResourceOptions.MacroExpand := False;
  Result.ResourceOptions.EscapeExpand := False;
  Result.ResourceOptions.ParamCreate := False;
  Result.ResourceOptions.ParamExpand := False;
  Result.Open;
end;

function FixtureStatements(const pFile: string): TArray<string>;
var
  vCurrent: string;
begin
  Result := nil;
  vCurrent := '';
  for var vLine in TFile.ReadAllLines(pFile) do
    if vLine.StartsWith('--') then
      Continue
    else if vLine.Trim = '^' then
    begin
      if vCurrent.Trim <> '' then
        Result := Result + [vCurrent.Trim];
      vCurrent := '';
    end
    else
      vCurrent := vCurrent + vLine + sLineBreak;
end;

function SourceInput(const pSourceFile: string): TRgPlanInput;
var
  vConn: TFDConnection;
begin
  Result := Default(TRgPlanInput);
  vConn := OpenConn(pSourceFile, False);
  try
    ReadSourceForPlan(vConn, Result.Source, Result.Procedural, Result.RowCounts);
  finally
    vConn.Free;
  end;
  Result.Repo := Result.Source;
  Result.RepoName := 'live.dlrepo';
  Result.HasSource := True;
  Result.SourceName := pSourceFile;
  Result.HasProcedural := True;
end;

function WritePlan(const pInput: TRgPlanInput; const pName: string): string;
begin
  Result := TPath.Combine(GDir, pName);
  WriteRegenPlan(BuildRegenPlan(pInput), Result);
end;

function Build(const pPlanDir, pSource, pTarget: string; pApply: Boolean; const pWrap: TFunc<IRegenRowSink, IRegenRowSink> = nil;
  const pSeedDir: string = ''): TRgBuildResult;
var
  vOptions: TRgBuildOptions;
begin
  vOptions := Default(TRgBuildOptions);
  vOptions.PlanDir := pPlanDir;
  vOptions.Source := pSource;
  vOptions.Target := pTarget;
  vOptions.SeedDir := pSeedDir;
  vOptions.Apply := pApply;
  vOptions.WrapSink := pWrap;
  { 1.67 PIPEMOD-FB: DL_TEST_VIA_MODULES = 'thread' (the Firebird driver in-process, the real protocol over pipes) or the
    path of dl-data-firebird.exe (out of process): every live check runs again through the data modules }
  if GViaModules <> '' then
  begin
    vOptions.ViaModules := True;
    vOptions.ModuleLink :=
      function(const pKind: string): IPipeModLink
      begin
        if pKind <> PM_KIND_FIREBIRD then
          Result := nil
        else if GViaModules = 'thread' then
          Result := PmThreadLink(FirebirdDriverFactory(), nil)
        else
          Result := PmProcessLink(GViaModules, pKind, nil);
      end;
  end;
  GLog.Clear;
  Result := RunRegenBuild(vOptions,
    procedure(pLine: string)
    begin
      GLog.Add(pLine);
    end);
end;

{ the parsed CLI flags as the verb maps them, WITHOUT the test's module link (so module discovery itself is tested) }
function RunRepoRegenBuildArgs(const pArgs: TArray<string>): TRgBuildResult;
var
  vArgs: TRegenArgs;
  vOptions: TRgBuildOptions;
begin
  vArgs := ParseRegenArgs(pArgs);
  vOptions := Default(TRgBuildOptions);
  vOptions.PlanDir := vArgs.PlanDir;
  vOptions.Source := vArgs.Source;
  vOptions.Target := vArgs.Target;
  vOptions.Apply := vArgs.Apply;
  vOptions.ViaModules := vArgs.ViaModules;
  GLog.Clear;
  Result := RunRegenBuild(vOptions,
    procedure(pLine: string)
    begin
      GLog.Add(pLine);
    end);
end;

function Count(const pFile, pTable: string): Int64;
var
  vConn: TFDConnection;
begin
  vConn := OpenConn(pFile, False);
  try
    Result := vConn.ExecSQLScalar('SELECT COUNT(*) FROM ' + QuoteName(pTable));
  finally
    vConn.Free;
  end;
end;

function ScalarOf(const pFile, pSql: string): Variant;
var
  vConn: TFDConnection;
begin
  vConn := OpenConn(pFile, False);
  try
    Result := vConn.ExecSQLScalar(pSql);
  finally
    vConn.Free;
  end;
end;

function Journal(const pPlanDir: string): string;
var
  vPath: string;
begin
  vPath := TPath.Combine(pPlanDir, RG_FILE_JOURNAL);
  Result := if TFile.Exists(vPath) then TFile.ReadAllText(vPath) else '';
end;

function Stamp(const pFile: string): string;
begin
  Result := IntToStr(TFile.GetSize(pFile)) + '/' + DateTimeToStr(TFile.GetLastWriteTime(pFile));
end;

procedure TestLive;
var
  vEmbed, vSource, vTarget, vPlan, vFacts, vOther, vText: string;
  vConn: TFDConnection;
  vInput, vChanged: TRgPlanInput;
  vResult: TRgBuildResult;
  vLoads: TArray<TRgLoad>;
  vSame: Boolean;
  vCols: TArray<TFbColumn>;
  vHeader: TArray<string>;
begin
  vEmbed := GetEnvironmentVariable('DL_TEST_FB_EMBED');
  if (vEmbed = '') or not TFile.Exists(TPath.Combine(vEmbed, 'fbclient.dll')) then
  begin
    Writeln('SKIP L no private embedded Firebird (DL_TEST_FB_EMBED)');
    Exit;
  end;
  GFbLink := TFDPhysFBDriverLink.Create(nil);
  GFbLink.VendorLib := TPath.Combine(vEmbed, 'fbclient.dll');
  vSource := TPath.Combine(GDir, 'source.fdb');
  vConn := OpenConn(vSource, True);
  try
    for var vSql in FixtureStatements(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\verify\source.sql')) do
      vConn.ExecSQL(vSql);
  finally
    vConn.Free;
  end;
  Check('L1 fixture source created', TFile.Exists(vSource));
  vInput := SourceInput(vSource);
  vFacts := SchemaFactsText(vInput.Source);
  vPlan := WritePlan(vInput, 'plan');
  vLoads := ParseBuildLoads(TFile.ReadAllText(TPath.Combine(vPlan, RG_FILE_LOAD)));

  vTarget := TPath.Combine(GDir, 'target.fdb');
  vResult := RunRepoRegenBuildArgs(['--plan-dir', vPlan, '--source', Conn(vSource), '--target', Conn(vTarget), '--via-modules']);
  Check('LVM0 --via-modules with no dl-data-firebird.exe beside the engine: refused by name (2), nothing created',
    (vResult.ExitCode = EXIT_REFUSED) and vResult.Failed.Contains('dl-data-firebird.exe is not installed')
    and not TFile.Exists(vTarget), vResult.Failed);
  vResult := Build(vPlan, Conn(vSource), Conn(vTarget), False);
  Check('L2 dry run: exit 0, no target, no journal, the steps listed', (vResult.ExitCode = EXIT_OK) and not TFile.Exists(vTarget)
    and (Journal(vPlan) = '') and GLog.Text.Contains('DRY RUN') and GLog.Text.Contains('step 20-tables.sql'), GLog.Text);

  vResult := Build(vPlan, Conn(vSource), Conn(vTarget), True);
  vText := Journal(vPlan);
  Check('L3 build: exit 0, verify 0 findings over 7 tables, journal CREATED / BUILT / VERIFIED', (vResult.ExitCode = EXIT_OK)
    and vResult.Verified and (Length(vResult.Verify.Items) = 0) and (vResult.Verify.TablesCompared = 7)
    and vText.Contains(' CREATED target=') and vText.Contains(' BUILT ') and vText.Contains(' VERIFIED '), vResult.Failed + ' | ' + GLog.Text);
  vSame := TFile.Exists(vTarget);
  for var vLoad in vLoads do
    if vLoad.From = RG_FROM_SOURCE then
      vSame := vSame and (Count(vSource, vLoad.Table) = Count(vTarget, vLoad.Table)) and (Count(vSource, vLoad.Table) = vLoad.ExpectedRows);
  Check('L4 every table: COUNT(*) source = target = plan (independent counts)', vSame);
  vSame := Length(vResult.Tables) = 7;
  for var vTable in vResult.Tables do
    vSame := vSame and (vTable.Written = vTable.SourceRows) and (vTable.Written = vTable.PlanRows);
  Check('L5 the build reports written = snapshot = plan for each of 7 tables', vSame);
  if GViaModules <> '' then
  begin
    vText := Journal(vPlan);
    Check('LVM1 --via-modules: the journal names both modules (MODULE role=sink / role=source kind=firebird)',
      vText.Contains(' MODULE role=sink kind=firebird ') and vText.Contains(' MODULE role=source kind=firebird '), vText);
    vSame := True;
    for var vLoad in vLoads do
      if (vLoad.From = RG_FROM_SOURCE) and (vLoad.ExpectedRows > 0) then
        vSame := vSame and vText.Contains(' BATCH table=' + vLoad.Table + ' batch=0 ') and
          vText.Contains(' TABLE-DONE table=' + vLoad.Table + ' rows=' + IntToStr(vLoad.ExpectedRows) + ' ');
    Check('LVM2 --via-modules: every loaded table has a BATCH line and a TABLE-DONE line with its row count', vSame, vText);
  end;
  Check('L6 sequence G_ORD = the source value', ScalarOf(vTarget, 'SELECT GEN_ID(G_ORD, 0) FROM RDB$DATABASE') = SEQ_SOURCE);
  vOther := TPath.Combine(GDir, 'target-copy.fdb');
  TFile.Copy(vTarget, vOther);
  vConn := OpenConn(vOther, False);
  try
    vConn.ExecSQL('INSERT INTO LOG_T (MSG) VALUES (''three'')');
    Check('L7 identity continues after the source (next LOG_T.ID = 3, no key clash)',
      vConn.ExecSQLScalar('SELECT ID FROM LOG_T WHERE MSG = ''three''') = IDENTITY_NEXT);
  finally
    vConn.Free;
  end;
  Check('L8 the INCOMPLETE marker is cleared on a built target', VarIsNull(ScalarOf(vTarget, 'SELECT RDB$DESCRIPTION FROM RDB$DATABASE')));

  vText := Stamp(vTarget);
  vResult := Build(vPlan, Conn(vSource), Conn(vTarget), True);
  Check('L9 an existing target is refused (2) and left untouched', (vResult.ExitCode = EXIT_REFUSED) and vResult.Failed.Contains('exists')
    and (Stamp(vTarget) = vText), vResult.Failed);
  vResult := Build(vPlan, Conn(vSource), Conn(vSource), True);
  Check('L10 the source as target is refused (2)', (vResult.ExitCode = EXIT_REFUSED) and vResult.Failed.Contains('source'), vResult.Failed);
  vResult := Build(vPlan, Conn(vSource), Conn(TPath.Combine(GDir, 'x.fdb')) + ';OpenMode=Create', True);
  Check('L11 OpenMode in --target is refused (2)', (vResult.ExitCode = EXIT_REFUSED) and not TFile.Exists(TPath.Combine(GDir, 'x.fdb')), vResult.Failed);
  vResult := Build(vPlan, Conn(vSource), 'Database=localhost:' + TPath.Combine(GDir, 'x.fdb'), True);
  Check('L12 a server target is refused (2)', vResult.ExitCode = EXIT_REFUSED, vResult.Failed);
  vResult := Build(vPlan, Conn(vOther), Conn(TPath.Combine(GDir, 'x.fdb')), True);
  Check('L13 a source other than the plan''s is refused (2)', (vResult.ExitCode = EXIT_REFUSED) and vResult.Failed.Contains('plan was made against'), vResult.Failed);
  vText := TPath.Combine(GDir, 'plan-edited');
  vInput.Select := '';
  WriteRegenPlan(BuildRegenPlan(vInput), vText);
  TFile.AppendAllText(TPath.Combine(vText, '40-keys.sql'), 'DROP TABLE CUSTOMER;'#13#10);
  vResult := Build(vText, Conn(vSource), Conn(TPath.Combine(GDir, 'x.fdb')), True);
  Check('L14 an edited plan directory is refused (2)', (vResult.ExitCode = EXIT_REFUSED) and vResult.Failed.Contains('plan hash')
    and not TFile.Exists(TPath.Combine(GDir, 'x.fdb')), vResult.Failed);
  vChanged := SourceInput(vOther);
  vText := WritePlan(vChanged, 'plan-other');
  vConn := OpenConn(vOther, False);
  try
    vConn.ExecSQL('ALTER TABLE NODE ADD EXTRA INTEGER');
  finally
    vConn.Free;
  end;
  vResult := Build(vText, Conn(vOther), Conn(TPath.Combine(GDir, 'x.fdb')), True);
  Check('L15 a source whose schema changed since the plan is refused (2)', (vResult.ExitCode = EXIT_REFUSED)
    and vResult.Failed.Contains('changed since'), vResult.Failed);

  { positive controls: the build must be able to fail }
  vText := WritePlan(vInput, 'plan-lose');
  vOther := TPath.Combine(GDir, 'lose.fdb');
  vResult := Build(vText, Conn(vSource), Conn(vOther), True,
    function(pInner: IRegenRowSink): IRegenRowSink
    begin
      Result := TFaultySink.Create(pInner, tmLoseRow, 'CUSTOMER');
    end);
  Check('L16 POSITIVE CONTROL: a sink that loses a row stops the build (2), journal FAILED, target INCOMPLETE',
    (vResult.ExitCode = EXIT_REFUSED) and vResult.Failed.Contains('CUSTOMER') and Journal(vText).Contains(' FAILED ')
    and TFile.Exists(vOther) and VarToStr(ScalarOf(vOther, 'SELECT RDB$DESCRIPTION FROM RDB$DATABASE')).Contains('INCOMPLETE'), vResult.Failed);
  Check('L17 --discard refuses a target the journal did not create', (function: Boolean
    begin
      try
        DiscardRegenTarget(vText, Conn(vTarget));
        Result := False;
      except
        on ERgBuildError do
          Result := TFile.Exists(vTarget);
      end;
    end)());
  Check('L18 --discard deletes the INCOMPLETE target this plan created, journal DISCARDED',
    SameText(DiscardRegenTarget(vText, Conn(vOther)), vOther) and not TFile.Exists(vOther) and Journal(vText).Contains(' DISCARDED '));
  Check('L19 a second --discard is refused (the journal says DISCARDED)', (function: Boolean
    begin
      try
        DiscardRegenTarget(vText, Conn(vOther));
        Result := False;
      except
        on ERgBuildError do
          Result := True;
      end;
    end)());
  vText := WritePlan(vInput, 'plan-change');
  vOther := TPath.Combine(GDir, 'change.fdb');
  vResult := Build(vText, Conn(vSource), Conn(vOther), True,
    function(pInner: IRegenRowSink): IRegenRowSink
    begin
      Result := TFaultySink.Create(pInner, tmChangeValue, 'CUSTOMER');
    end);
  Check('L20 POSITIVE CONTROL: a sink that changes a value -> verify content finding, exit 1, journal FAILED',
    (vResult.ExitCode = EXIT_DIFF) and vResult.Verified and (Length(vResult.Verify.Items) > 0)
    and Journal(vText).Contains(' FAILED regen-verify'), vResult.Failed + ' | ' + GLog.Text);

  { a selected drop-column: its data goes to dropped\ORD.BIG.csv first }
  vChanged := vInput;
  vCols := nil;
  for var vCol in vInput.Source.Columns do
    if not ((vCol.TableName = 'ORD') and (vCol.ColumnName = 'BIG')) then
      vCols := vCols + [vCol];
  vChanged.Repo.Columns := vCols;
  vChanged.Select := 'all,drop-column:ORD.BIG';
  vText := WritePlan(vChanged, 'plan-drop');
  vOther := TPath.Combine(GDir, 'drop.fdb');
  vResult := Build(vText, Conn(vSource), Conn(vOther), True);
  Check('L21 a selected drop-column: built (0), dropped\ORD.BIG.csv holds key + value of every source row',
    (vResult.ExitCode = EXIT_OK) and TFile.Exists(TPath.Combine(vText, 'dropped\ORD.BIG.csv'))
    and (Length(ParseSeedCsv(TFile.ReadAllText(TPath.Combine(vText, 'dropped\ORD.BIG.csv')), vHeader))
    = DROPPED_ROWS) and (ScalarOf(vOther, 'SELECT COUNT(*) FROM RDB$RELATION_FIELDS WHERE RDB$RELATION_NAME = ''ORD'' AND ' +
    'RDB$FIELD_NAME = ''BIG''') = 0), vResult.Failed + ' | ' + GLog.Text);

  { a seed table: in the repository, not in the source, loaded from SEED_T.csv }
  vChanged := vInput;
  for var vTable in vInput.Source.Tables do
    if vTable.Name = 'NODE' then
    begin
      var vSeedTable := vTable;
      vSeedTable.Name := 'SEED_T';
      vChanged.Repo.Tables := vChanged.Repo.Tables + [vSeedTable];
    end;
  for var vCol in vInput.Source.Columns do
    if vCol.TableName = 'NODE' then
    begin
      var vSeedCol := vCol;
      vSeedCol.TableName := 'SEED_T';
      vChanged.Repo.Columns := vChanged.Repo.Columns + [vSeedCol];
    end;
  var vSeedDir := TPath.Combine(GDir, 'seeds');
  TDirectory.CreateDirectory(vSeedDir);
  TFile.WriteAllText(TPath.Combine(vSeedDir, 'SEED_T.csv'), 'ID,PARENT_ID'#13#10'1,'#13#10'2,1'#13#10);
  vChanged.SeedTables := ['SEED_T'];
  vText := WritePlan(vChanged, 'plan-seed');
  vOther := TPath.Combine(GDir, 'seed.fdb');
  vResult := Build(vText, Conn(vSource), Conn(vOther), True);
  Check('L22 without --seed-dir a plan with a seed table is refused (2)', vResult.ExitCode = EXIT_REFUSED, vResult.Failed);
  vResult := Build(vText, Conn(vSource), Conn(vOther), True, nil, vSeedDir);
  Check('L23 a seed table is loaded from its CSV (2 rows, NULL kept), the rest verifies (0)', (vResult.ExitCode = EXIT_OK)
    and (Count(vOther, 'SEED_T') = SEED_ROWS) and (ScalarOf(vOther, 'SELECT COUNT(*) FROM SEED_T WHERE PARENT_ID IS NULL') = 1),
    vResult.Failed + ' | ' + GLog.Text);

  { an ARRAY column: the repository has no dimension facts, so the build must refuse before it creates anything }
  vOther := TPath.Combine(GDir, 'arrays.fdb');
  vConn := OpenConn(vOther, True);
  try
    vConn.ExecSQL('CREATE TABLE ARR (ID INTEGER NOT NULL PRIMARY KEY, A INTEGER[3], B VARCHAR(5))');
    vConn.ExecSQL('INSERT INTO ARR (ID, B) VALUES (1, ''x'')');
  finally
    vConn.Free;
  end;
  vText := WritePlan(SourceInput(vOther), 'plan-arrays');
  vResult := Build(vText, Conn(vOther), Conn(TPath.Combine(GDir, 'arrays-new.fdb')), True);
  Check('L25 a source with an ARRAY column is refused (2) before anything is created, naming ARR.A', (vResult.ExitCode = EXIT_REFUSED)
    and vResult.Failed.Contains('ARR.A') and not TFile.Exists(TPath.Combine(GDir, 'arrays-new.fdb')) and (Journal(vText) = ''), vResult.Failed);
  { constraints without a name: Firebird calls them INTEG_n, and the target's own NOT NULL constraints take those
    numbers first (rehearsal 2026-12-02, employee.fdb: ADD CONSTRAINT INTEG_10 collided). The build must not replay
    a system name, and verify must still match the constraints. }
  vOther := TPath.Combine(GDir, 'auto.fdb');
  vConn := OpenConn(vOther, True, 'NONE');
  try
    vConn.ExecSQL('CREATE TABLE U1 (ID INTEGER NOT NULL PRIMARY KEY, A INTEGER NOT NULL, B INTEGER CHECK (B > 0), C INTEGER NOT NULL UNIQUE)');
    vConn.ExecSQL('CREATE TABLE U2 (ID INTEGER NOT NULL PRIMARY KEY, U1_ID INTEGER REFERENCES U1, D INTEGER NOT NULL)');
    vConn.ExecSQL('INSERT INTO U1 VALUES (1, 1, 1, 1)');
    vConn.ExecSQL('INSERT INTO U2 VALUES (1, 1, 1)');
    { rehearsal: SALARY_HISTORY.UPDATER_ID, VARCHAR NONE whose values all have one length, came back as 9 UTF-8 bytes }
    vConn.ExecSQL('CREATE TABLE N1 (ID INTEGER NOT NULL PRIMARY KEY, U VARCHAR(20) CHARACTER SET NONE NOT NULL, F CHAR(3))');
    vConn.ExecSQL('INSERT INTO N1 VALUES (1, ''admin2'', ''abc'')');
    vConn.ExecSQL('INSERT INTO N1 VALUES (2, ''elaine'', ''de'')');
    vConn.ExecSQL('CREATE TABLE N2 (EMP_NO SMALLINT NOT NULL, CHANGE_DATE TIMESTAMP DEFAULT ''NOW'' NOT NULL, UPDATER_ID VARCHAR(20) NOT NULL, ' +
      'OLD_SALARY NUMERIC(10,2) NOT NULL, PERCENT_CHANGE DOUBLE PRECISION DEFAULT 0 NOT NULL, PRIMARY KEY (EMP_NO, CHANGE_DATE, UPDATER_ID))');
    vConn.ExecSQL('INSERT INTO N2 VALUES (2, TIMESTAMP ''1992-12-15 00:00:00'', ''admin2'', 98000, 8.0612)');
    vConn.ExecSQL('INSERT INTO N2 VALUES (4, TIMESTAMP ''1992-12-15 00:00:00'', ''elaine'', 90000, 8.3333)');
    vConn.ExecSQL('INSERT INTO N2 VALUES (5, TIMESTAMP ''1993-01-01 00:00:00'', ''tj'', 95000.5, 4.25)');
    { rehearsal: with the target's default charset UTF8 instead of NONE, PSQL picked up a dependency on UTF8 }
    vConn.ExecSQL('CREATE PROCEDURE P1 RETURNS (R VARCHAR(10)) AS BEGIN R = ''x''; SUSPEND; END');  finally
    vConn.Free;
  end;
  vText := WritePlan(SourceInput(vOther), 'plan-auto');
  vResult := Build(vText, Conn(vOther), Conn(TPath.Combine(GDir, 'auto-new.fdb')), True);
  Check('L26 unnamed (INTEG_n) PK / UNIQUE / FK / CHECK: built and verified (0), no name clash', (vResult.ExitCode = EXIT_OK)
    and (Length(vResult.Verify.Items) = 0), vResult.Failed + ' | ' + GLog.Text);
  Check('L28 the target gets the source''s default character set (NONE), not the connection''s (UTF8)',
    Trim(VarToStr(ScalarOf(TPath.Combine(GDir, 'auto-new.fdb'), 'SELECT RDB$CHARACTER_SET_NAME FROM RDB$DATABASE'))) = 'NONE');
  Check('L29 a VARCHAR NONE value keeps its bytes (admin2 = 6 octets, not re-encoded)',
    ScalarOf(TPath.Combine(GDir, 'auto-new.fdb'), 'SELECT OCTET_LENGTH(U) FROM N1 WHERE ID = 1') = 6);
  Check('L30 the rehearsal''s SALARY_HISTORY shape keeps every VARCHAR NONE value byte for byte (6 + 6 + 2 octets)',
    ScalarOf(TPath.Combine(GDir, 'auto-new.fdb'), 'SELECT SUM(OCTET_LENGTH(UPDATER_ID)) FROM N2') = 14,
    VarToStr(ScalarOf(TPath.Combine(GDir, 'auto-new.fdb'), 'SELECT LIST(OCTET_LENGTH(UPDATER_ID) || '':'' || HEX_ENCODE(UPDATER_ID), '' '') FROM N2')) + ' src ' +
    VarToStr(ScalarOf(TPath.Combine(GDir, 'auto.fdb'), 'SELECT LIST(TRIM(RF.RDB$FIELD_NAME) || ''='' || COALESCE(F.RDB$CHARACTER_SET_ID, -1), '' '') FROM RDB$RELATION_FIELDS RF JOIN RDB$FIELDS F ON F.RDB$FIELD_NAME = RF.RDB$FIELD_SOURCE WHERE RF.RDB$RELATION_NAME = ''N2''')));
  Check('L27 ... and the target enforces them (5 constraints on U1 + U2 besides NOT NULL: 2 PK, UNIQUE, CHECK, FK)',
    ScalarOf(TPath.Combine(GDir, 'auto-new.fdb'), 'SELECT COUNT(*) FROM RDB$RELATION_CONSTRAINTS WHERE RDB$RELATION_NAME IN (''U1'', ''U2'') ' +
    'AND RDB$CONSTRAINT_TYPE <> ''NOT NULL''') = 5);
  Check('L24 the source is unchanged: same schema facts, same rows, same sequence',
    (SchemaFactsText(SourceInput(vSource).Source) = vFacts) and (Count(vSource, 'CUSTOMER') = DROPPED_ROWS)
    and (ScalarOf(vSource, 'SELECT GEN_ID(G_ORD, 0) FROM RDB$DATABASE') = SEQ_SOURCE));
end;

{ ---- C: the CLI adapter ------------------------------------------------------------------------------------------------ }

procedure TestCliArgs;
var
  vArgs: TRegenArgs;
begin
  vArgs := ParseRegenArgs(['--plan-dir', 'P', '--target', 'T', '--source', 'S', '--seed-dir', 'D', '--apply', '--json']);
  Check('C1 regen-build flags parse', (vArgs.PlanDir = 'P') and (vArgs.Target = 'T') and (vArgs.Source = 'S')
    and (vArgs.SeedDir = 'D') and vArgs.Apply and vArgs.Json and not vArgs.Discard);
  Check('C2 --discard parses', ParseRegenArgs(['--discard']).Discard);
  Check('C3 regen-build is a regen sub-verb that needs no repository', IsRepoRegenBuildSub('REGEN-BUILD')
    and not IsRepoRegenPlanSub('regen-build') and REPO_REGEN_SUBS.Contains('regen-build'));
  Check('C4 regen-build without --target is refused (2)', RunRepoRegenBuild(ParseRegenArgs(['--plan-dir', 'P'])) = EXIT_REFUSED);
  Check('C5 --discard with --apply is refused (2)', RunRepoRegenBuild(ParseRegenArgs(['--plan-dir', 'P', '--target', 'T',
    '--discard', '--apply'])) = EXIT_REFUSED);
  Check('C6 --via-modules parses (1.67 PIPEMOD-FB); off by default', ParseRegenArgs(['--via-modules', '--apply']).ViaModules
    and not vArgs.ViaModules);
end;

begin
  GDir := TPath.Combine(TPath.GetTempPath, 'drag-lint-regenbuild-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(GDir);
  GViaModules := GetEnvironmentVariable('DL_TEST_VIA_MODULES');
  if GViaModules <> '' then
    Writeln('INFO the live section runs --via-modules: ', GViaModules);
  GLog := TStringList.Create;
  try
    try
      TestPure;
      TestJournaled;
      TestCliArgs;
      TestLive;
    except
      on E: Exception do
        Check('X unexpected exception', False, E.ClassName + ': ' + E.Message);
    end;
  finally
    FreeAndNil(GFbLink);
    GLog.Free;
    try
      TDirectory.Delete(GDir, True);
    except
      Writeln('note: scratch folder kept: ', GDir);
    end;
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
