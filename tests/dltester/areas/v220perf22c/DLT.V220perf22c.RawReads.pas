unit DLT.V220perf22c.RawReads;

/// <summary>2.2 PERF22C: the purity stage's remaining TFDQuery reads (the reverse call graph DumpCallerTargets, the
/// param / local briefs, the bare-inherited ancestor probe FindChildSymbolByName) step a raw statement, and answer
/// what the SQL answers.</summary>
/// <remarks>New test (no PowerShell runner). Category v220perf22c. The library-scale proof (one-file update,
/// index_db_diff 0 against the base engine) is in the lane notes, not here.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite;

type
  /// <summary>The raw readers behind the purity stage: no TFDQuery during an index, same rows as the SQL.</summary>
  [TestFixture]
  [Category('v220perf22c')]
  TDLV220Perf22cTest = class
  strict private
    FDir: string;
    function IndexFixture(out pDb: string): string;
  public
    /// <summary>A fresh work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>C1: an index whose purity stage runs reads the param / local briefs and probes the bare inherited
    /// call's ancestor with no TFDQuery (bulk and point counters both 0), and the inherited call still binds: the
    /// override whose body is only `inherited;` is effect-free like the method it calls.</summary>
    [Test] procedure C1_PurityReadsRaw;
    /// <summary>C2: DumpCallerTargets, FindParamAndLocalBriefs and FindChildSymbolByName answer exactly what the SQL
    /// answers (the distinct caller / target call pairs; every param and local_var with its parent, line and column;
    /// the child named like the probe, any case; none for an unknown name), and FileIsUpToDate answers the stored
    /// stamp (any path case) True and another hash or mtime False, and FindSymbolsByKind answers every row of the
    /// kind within its limit, all with no TFDQuery.</summary>
    [Test] procedure C2_RawReadersEqualSql;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  System.Variants,
  DLT.WorkDir,
  DLT.Engine;

const
  FIXTURE_PARAMS = 3; { TBase.Run.A, TKid.Run.A, Use.K }
  PC_UNIT = 'unit uPc;'#13#10'interface'#13#10'type'#13#10'  TBase = class'#13#10 +
    '    procedure Run(A: Integer); virtual;'#13#10'  end;'#13#10'  TKid = class(TBase)'#13#10 +
    '    procedure Run(A: Integer); override;'#13#10'  end;'#13#10'procedure Use(K: TKid);'#13#10 +
    'implementation'#13#10'procedure TBase.Run(A: Integer);'#13#10'var'#13#10'  T: Integer;'#13#10'begin'#13#10 +
    '  T:= A;'#13#10'end;'#13#10'procedure TKid.Run(A: Integer);'#13#10'begin'#13#10'  inherited;'#13#10'end;'#13#10 +
    'procedure Use(K: TKid);'#13#10'begin'#13#10'  K.Run(1);'#13#10'end;'#13#10'end.'#13#10;

procedure TDLV220Perf22cTest.Setup;
begin
  FDir:= TDLWorkDir.New('v220perf22c');
end;

procedure TDLV220Perf22cTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

{ Indexes PC_UNIT into a fresh DB; returns the engine's stdout. }
function TDLV220Perf22cTest.IndexFixture(out pDb: string): string;
begin
  var Src: string:= TPath.Combine(FDir, 'pc');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'uPc.pas'), PC_UNIT, TEncoding.ANSI);
  pDb:= TPath.Combine(FDir, 'pc.sqlite');
  var Res: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', pDb, '--library-db', 'none'], FDir);
  Assert.AreEqual(0, Res.ExitCode, 'index exits 0');
  Result:= Res.StdOut;
end;

procedure TDLV220Perf22cTest.C1_PurityReadsRaw;
var
  Db: string;
begin
  var Bulk0 : Int64:= TSQLiteSymbolStore.BulkDataSetReads;
  var Point0: Int64:= TSQLiteSymbolStore.PointDataSetReads;
  IndexFixture(Db);
  var Bulk : Int64:= TSQLiteSymbolStore.BulkDataSetReads - Bulk0;
  var Point: Int64:= TSQLiteSymbolStore.PointDataSetReads - Point0;
  var Obj: TSQLiteSymbolStore:= TSQLiteSymbolStore.Create(Db);
  var Store: ISymbolStore:= Obj;  // dl:ok write-only-local@78f8 -- REVIEWED 2026-12-21 PERF22C: the interface reference owns Obj and frees it at the end
  Assert.AreEqual('1', VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT f.effect_free FROM symbol_facts f JOIN symbols s ' +
    'ON s.id = f.symbol_id WHERE s.qualified_name LIKE ''%TKid.Run'''), ''),
    'positive control: TKid.Run (only `inherited;`) is effect-free through TBase.Run');
  Assert.AreEqual(Int64(0), Bulk, 'purity bulk reads through a TFDQuery');
  Assert.AreEqual(Int64(0), Point, 'purity point reads through a TFDQuery');
end;

procedure TDLV220Perf22cTest.C2_RawReadersEqualSql;
var
  Db     : string;
  Params : TArray<TSymbol>;
  Locals : TArray<TSymbol>;
begin
  IndexFixture(Db);
  var Obj: TSQLiteSymbolStore:= TSQLiteSymbolStore.Create(Db);
  var Store: ISymbolStore:= Obj;
  var Bulk0 : Int64:= TSQLiteSymbolStore.BulkDataSetReads;
  var Point0: Int64:= TSQLiteSymbolStore.PointDataSetReads;

  var Got: string:= '';
  for var CT in Store.DumpCallerTargets do
    Got:= Got + IntToStr(CT.CallerId) + '>' + IntToStr(CT.TargetId) + '|';
  var Want: string:= VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT group_concat(x, ''|'') || ''|'' FROM ' +
    '(SELECT DISTINCT r.enclosing_symbol_id || ''>'' || e.target_symbol_id AS x FROM call_edges e JOIN refs r ON r.id = e.ref_id ' +
    'WHERE r.enclosing_symbol_id IS NOT NULL AND e.target_symbol_id <> 0 AND e.edge_kind IS NULL)'), '');
  Assert.IsTrue(Got <> '', 'positive control: Use calls TKid.Run');
  Assert.AreEqual(Length(Want.Split(['|'])), Length(Got.Split(['|'])), 'caller / target pairs: count');
  for var X in Got.Split(['|'], TStringSplitOptions.ExcludeEmpty) do
    Assert.Contains(Want, X + '|', 'caller / target pair in the SQL answer');

  Store.FindParamAndLocalBriefs(Params, Locals);
  Got:= '';
  for var S in Params + Locals do
    Got:= Got + Format('%d:%s:%d:%s:%d:%d|', [S.Id, S.Kind.ToText, S.ParentId, S.Name, S.StartLine, S.StartCol]);  // dl:ok concat-in-loop@452d -- REVIEWED 2026-12-21 PERF22C: a handful of rows
  Want:= VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT group_concat(x, ''|'') || ''|'' FROM (SELECT id || '':'' || ' +
    'kind || '':'' || ifnull(parent_id, -1) || '':'' || name || '':'' || start_line || '':'' || start_col AS x FROM symbols ' +
    'WHERE kind IN (''param'', ''local_var'') ORDER BY CASE kind WHEN ''param'' THEN 0 ELSE 1 END, id)'), '');
  Assert.AreEqual(Want, Got, 'param / local briefs: every row, params first, id order');
  Assert.IsTrue(Length(Params) >= FIXTURE_PARAMS, 'positive control: three A / K params');
  Assert.IsTrue(Length(Locals) >= 1, 'positive control: the local T');

  var KidId: Int64:= StrToInt64(VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT id FROM symbols WHERE kind = ''class'' ' +
    'AND name = ''TKid'''), '0'));
  var RunId: Int64:= StrToInt64(VarToStrDef(Obj.GetConnection.ExecSQLScalar(Format('SELECT id FROM symbols WHERE ' +
    'parent_id = %d AND name = ''Run'' ORDER BY start_line, start_col, id LIMIT 1', [KidId])), '0'));
  Assert.IsTrue((KidId > 0) and (RunId > 0), 'positive control: TKid and its Run');
  var S: TSymbol:= Store.FindChildSymbolByName(KidId, 'rUN');
  Assert.AreEqual(RunId, S.Id, 'any case finds TKid.Run');
  Assert.AreEqual('Run', S.Name, 'the row is read whole');
  Assert.AreEqual(KidId, S.ParentId, 'its parent');
  Assert.AreEqual(Int64(0), Store.FindChildSymbolByName(KidId, 'Nope').Id, 'no child of that name');

  var FPath: string:= VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT path FROM files WHERE path LIKE ''%uPc.pas'''), '');
  var FMt  : Int64 := StrToInt64(VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT mtime_unix FROM files WHERE path LIKE ''%uPc.pas'''), '0'));
  var FSha : string:= VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT sha256 FROM files WHERE path LIKE ''%uPc.pas'''), '');
  Assert.IsTrue(Store.FileIsUpToDate(FPath.ToUpper, FMt, FSha), 'the stored stamp is up to date, any path case');
  Assert.IsFalse(Store.FileIsUpToDate(FPath, FMt, FSha + 'x'), 'another hash is not');
  Assert.IsFalse(Store.FileIsUpToDate(FPath, FMt + 1, FSha), 'another mtime is not');

  var Cls: TArray<TSymbol>:= Store.FindSymbolsByKind('class', False, 1000);
  Assert.AreEqual(VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT count(*) FROM symbols WHERE kind = ''class'''), ''),
    IntToStr(Length(Cls)), 'FindSymbolsByKind: every class');
  Assert.IsTrue((Length(Cls) = 2) and (Cls[0].Kind = skClass), 'positive control: TBase and TKid, read as classes');
  Assert.IsTrue(Length(Store.FindSymbolsByKind('class', False, 1)) = 1, 'the limit binds');
  Assert.AreEqual(Int64(0), TSQLiteSymbolStore.BulkDataSetReads - Bulk0, 'bulk reads through a TFDQuery');
  Assert.AreEqual(Int64(0), TSQLiteSymbolStore.PointDataSetReads - Point0, 'point reads through a TFDQuery');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220Perf22cTest);

end.
