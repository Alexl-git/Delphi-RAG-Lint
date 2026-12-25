unit DLT.V220perf22b.BulkReads;

/// <summary>2.2 PERF22B: the purity stage's two whole-index reads (FindSymbolsWithFacts, GetAllSymbolFacts) step a
/// raw statement instead of a TFDQuery, and answer what the TFDQuery readers answer.</summary>
/// <remarks>New test (no PowerShell runner). Category v220perf22b. The library-scale proof (one-file update,
/// index_db_diff 0 against the base engine and against a fresh build) is in the lane notes, not here.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DRagLint.Storage.FastRows;

type
  /// <summary>The raw bulk readers of the purity load: no TFDQuery during an index, same rows as the point readers.</summary>
  [TestFixture]
  [Category('v220perf22b')]
  TDLV220Perf22bTest = class
  strict private
    FDir: string;
    function IndexFixture(out pDb: string): string;
  public
    /// <summary>A fresh work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>B1: an index whose purity stage runs reads the routines and their facts with no TFDQuery (was 2:
    /// FindSymbolsWithFacts and GetAllSymbolFacts), and Add is still the one effect-free routine.</summary>
    [Test] procedure B1_PurityLoadReadsRaw;
    /// <summary>B2: every row GetAllSymbolFacts returns equals the TFDQuery point read GetSymbolFacts of its symbol,
    /// field for field, effect columns included; FindSymbolsWithFacts returns exactly the symbols whose facts have a
    /// body, in file / id order.</summary>
    [Test] procedure B2_BulkRowsEqualPointReads;
    /// <summary>B3: TFastRows on a store's connection steps raw and reads every symbol row's id, name and parent_id
    /// (NULL = 0, IsNull True) as the SQL answers them; the dispatch stage that reads through it still writes the
    /// override edge of a virtual method.</summary>
    [Test] procedure B3_FastRowsRawSameValues;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  System.Variants,
  DLT.WorkDir,
  DLT.Engine;

const
  PU_UNIT = 'unit uPb;'#13#10'interface'#13#10'var'#13#10'  GCount: Integer;'#13#10 +
    'function Add(A, B: Integer): Integer;'#13#10'procedure Bump;'#13#10'implementation'#13#10 +
    'function Add(A, B: Integer): Integer;'#13#10'var'#13#10'  T: Integer;'#13#10'begin'#13#10'  T:= A + B;'#13#10 +
    '  Result:= T;'#13#10'end;'#13#10'procedure Bump;'#13#10'begin'#13#10'  GCount:= GCount + 1;'#13#10'end;'#13#10'end.'#13#10;

{ One line per field: a difference names the field. }
function FactsText(const pF: TSymbolFacts): string;
begin
  Result:= Format('id=%d reads=%s writes=%s owner=%s cyc=%d loc=%d dfm=%s sqlr=%s sqlw=%s cov=%s mut=%s ui=%s touch=%s ' +
    'wiring=%s must=%s present=%s free=%d sum=%s wit=%s idx=%s', [pF.SymbolId, pF.ReadsFields, pF.WritesFields, pF.ReturnsOwner,
    pF.Cyclomatic, pF.BodyLoc, pF.DfmEvent, pF.SqlReads, pF.SqlWrites, pF.CoveredBy, pF.MutatesParams, pF.UiAffinity,
    pF.Touches, pF.Wiring, pF.MustWrites, BoolToStr(pF.Present, True), pF.EffectFree, pF.EffectSummary, pF.EffectWitness,
    pF.IndexFacts]);
end;

procedure TDLV220Perf22bTest.Setup;
begin
  FDir:= TDLWorkDir.New('v220perf22b');
end;

procedure TDLV220Perf22bTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

{ Indexes PU_UNIT into a fresh DB in this process (B1 reads a counter of the store); returns the engine's stdout. }
function TDLV220Perf22bTest.IndexFixture(out pDb: string): string;
begin
  var Src: string:= TPath.Combine(FDir, 'pb');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'uPb.pas'), PU_UNIT, TEncoding.ANSI);
  pDb:= TPath.Combine(FDir, 'pb.sqlite');
  var Res: TDLRunResult:= TDLEngine.RunInProc(['index', Src, '--db', pDb, '--library-db', 'none'], FDir);
  Assert.AreEqual(0, Res.ExitCode, 'index exits 0');
  Result:= Res.StdOut;
end;

procedure TDLV220Perf22bTest.B1_PurityLoadReadsRaw;
var
  Db: string;  // dl:ok local-only-out-arg@9f25 -- REVIEWED 2026-12-21 LZ22-8: the out argument is the call under test; the value is checked through the returned rows
begin
  var Before: Int64:= TSQLiteSymbolStore.BulkDataSetReads;
  var Out_: string:= IndexFixture(Db);
  Assert.Contains(Out_, '2 routine(s), 1 effect-free', 'positive control: Add writes only its local and Result');
  Assert.AreEqual(Int64(0), TSQLiteSymbolStore.BulkDataSetReads - Before, 'purity load reads through a TFDQuery');
end;

procedure TDLV220Perf22bTest.B2_BulkRowsEqualPointReads;
var
  Db: string;
begin
  IndexFixture(Db);
  var Obj: TSQLiteSymbolStore:= TSQLiteSymbolStore.Create(Db);
  var Store: ISymbolStore:= Obj;
  var All: TArray<TSymbolFacts>:= Store.GetAllSymbolFacts;
  Assert.IsTrue(Length(All) >= 2, 'positive control: Add and Bump have facts rows');
  var Free_: Integer:= 0;
  for var F in All do
  begin
    Assert.AreEqual(FactsText(Store.GetSymbolFacts(F.SymbolId)), FactsText(F), 'bulk row = point read');
    if F.EffectFree = 1 then Inc(Free_);
  end;
  Assert.AreEqual(1, Free_, 'positive control: one effect-free row (Add)');
  var Ids: string:= '';
  for var S in Store.FindSymbolsWithFacts do
  begin
    Assert.AreEqual(S.QualifiedName, Store.GetSymbolById(S.Id).QualifiedName, 'bulk symbol = point read');
    Ids:= Ids + IntToStr(S.Id) + ',';  // dl:ok concat-in-loop@a4f1 -- REVIEWED 2026-12-21 PERF22B: two routines
  end;
  var Want: string:= VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT group_concat(id, '','') || '','' FROM ' +
    '(SELECT s.id FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE ifnull(f.body_loc, 0) > 0 ' +
    'ORDER BY s.file_id, s.id)'), '');
  Assert.AreEqual(Want, Ids, 'the symbols whose facts have a body, in file / id order');
  Assert.IsTrue(Ids.CountChar(',') >= 2, 'positive control: both routines');
end;

procedure TDLV220Perf22bTest.B3_FastRowsRawSameValues;
const
  OV_UNIT = 'unit uOv;'#13#10'interface'#13#10'type'#13#10'  TOv0 = class'#13#10'    procedure Run; virtual;'#13#10'  end;'#13#10 +
    '  TOv1 = class(TOv0)'#13#10'    procedure Run; override;'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure TOv0.Run;'#13#10'begin'#13#10'end;'#13#10'procedure TOv1.Run;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
begin
  var Src: string:= TPath.Combine(FDir, 'ov');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'uOv.pas'), OV_UNIT, TEncoding.ANSI);
  var Db: string:= TPath.Combine(FDir, 'ov.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['index', Src, '--db', Db, '--library-db', 'none'], FDir).ExitCode, 'index exits 0');
  var Obj: TSQLiteSymbolStore:= TSQLiteSymbolStore.Create(Db);
  var Store: ISymbolStore:= Obj;  // dl:ok write-only-local@78f8 -- REVIEWED 2026-12-21 PERF22B: the interface reference owns Obj and frees it at the end
  Assert.AreEqual('1', VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT count(*) FROM dispatch_edges WHERE kind = ''override'''), ''),
    'positive control: TOv1.Run overrides TOv0.Run');
  var Got: string:= '';
  var Nulls: Integer:= 0;
  var R: TFastRows:= TFastRows.Create(Obj.GetConnection, 'SELECT id, name, parent_id FROM symbols ORDER BY id');
  try
    Assert.IsTrue(R.IsRaw, 'raw mode on a SQLite connection');
    while R.Next do
    begin
      if R.IsNull(2) then Inc(Nulls);
      Got:= Got + IntToStr(R.Int(0)) + ':' + R.Text(1) + ':' + IntToStr(R.Int(2)) + '|';
    end;
  finally
    R.Free;
  end;
  var Want: string:= VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT group_concat(x, ''|'') || ''|'' FROM (SELECT id || '':'' || ' +
    'name || '':'' || ifnull(parent_id, 0) AS x FROM symbols ORDER BY id)'), '');
  Assert.AreEqual(Want, Got, 'every row, every column, NULL parent read as 0');
  Assert.AreEqual(VarToStrDef(Obj.GetConnection.ExecSQLScalar('SELECT count(*) FROM symbols WHERE parent_id IS NULL'), ''),
    IntToStr(Nulls), 'IsNull on the NULL parents');
  Assert.IsTrue(Nulls > 0, 'positive control: the unit row has no parent');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220Perf22bTest);

end.
