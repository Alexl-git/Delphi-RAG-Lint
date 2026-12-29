unit DLT.V312speed.Doc;

/// <summary>doc-drift asks the system once for the date of a file, and the readers of the index it calls for each routine keep their
/// statements (2.12).</summary>
/// <remarks>The readers are compared with a plain query of the same row, NULL and empty text included.</remarks>

interface

uses
  DUnitX.TestFramework,
  FireDAC.Comp.Client,
  DRagLint.Core.Interfaces;

type
  /// <summary>One small unit, indexed by the engine; the store is opened in the tester.</summary>
  [TestFixture]
  [Category('v312speed')]
  TDLTV312DocTest = class
  strict private
    FWork: string;
    FConn: TFDConnection;
    FStore: ISymbolStore;
    function Path(const pName: string): string;
    function IdOf(const pName: string): Int64;
  public
    /// <summary>Writes the unit, indexes it and opens the index twice: as a store and as a connection of the test.</summary>
    [Setup] procedure Setup;
    /// <summary>Closes both and deletes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Between BeginStampMemo and EndStampMemo a file is asked for once: a change is not seen before the end. A second file has
    /// its own stamp, and a file that is not there is not valid.</summary>
    [Test]
    procedure StampIsAskedOncePerRun;
    /// <summary>Without a memo each question goes to the system.</summary>
    [Test]
    procedure WithoutAMemoTheStampIsNew;
    /// <summary>GetSymbolFacts gives the stored text, an empty string for NULL, -1 for an effect that was not computed, and an absent row
    /// when there is none; asked in turns, so one answer does not show through in the next.</summary>
    [Test]
    procedure SymbolFactsAsStored;
    /// <summary>FindDiBindingsForImpl and FindOrmDatasetLinks answer nothing for an empty table, and the row that is written after that
    /// question is found by the same open store.</summary>
    [Test]
    procedure FirstRowOfAnEmptyTableIsFound;
    /// <summary>FindCallersByName, whose statement is kept, answers for each name by itself, in any order.</summary>
    [Test]
    procedure CallersByNameInTurns;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.DApt,
  FireDAC.Phys.SQLite,
  DRagLint.Core.FileTime,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.WorkDir;

const
  DB        = 'd.sqlite';
  UNIT_TEXT = 'unit uDoc;'#13#10'interface'#13#10'type'#13#10'  TThing = class'#13#10'  public'#13#10'    FCount: Integer;'#13#10'    procedure One;'#13#10 +
    '    procedure Two;'#13#10'  end;'#13#10'implementation'#13#10'procedure TThing.One;'#13#10'begin'#13#10'  FCount:= FCount + 1;'#13#10'  Two;'#13#10'  Two;'#13#10'end;'#13#10 +
    'procedure TThing.Two;'#13#10'begin'#13#10'  One;'#13#10'end;'#13#10'end.'#13#10;

function TDLTV312DocTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLTV312DocTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312speed-doc');
  TDirectory.CreateDirectory(Path('src'));
  TFile.WriteAllText(Path('src\uDoc.pas'), UNIT_TEXT, TEncoding.ASCII);
  var R: TDLRunResult:= TDLEngine.Run(['index', Path('src'), '--db', Path(DB), '--library-db', 'none'], FWork);
  Assert.AreEqual(0, R.ExitCode, 'index: ' + R.StdErr);
  FConn:= TFDConnection.Create(nil);
  FConn.DriverName:= 'SQLite';
  FConn.Params.Values['Database']:= Path(DB);
  FConn.Params.Values['LockingMode']:= 'Normal';
  FConn.LoginPrompt:= False;
  FConn.Open;
  FStore:= TSQLiteSymbolStore.Create(Path(DB), True);
end;

procedure TDLTV312DocTest.TearDown;
begin
  FStore:= nil;
  FreeAndNil(FConn);
  TDLWorkDir.Drop(FWork);
end;

function TDLTV312DocTest.IdOf(const pName: string): Int64;
begin
  Result:= FConn.ExecSQLScalar('SELECT id FROM symbols WHERE name = :n AND kind <> ''unit'' ORDER BY id LIMIT 1', [pName]);
end;

procedure TDLTV312DocTest.StampIsAskedOncePerRun;
begin
  var Name: string:= Path('a.txt');
  TFile.WriteAllText(Name, 'one');
  TFile.WriteAllText(Path('b.txt'), 'other file');
  BeginStampMemo;
  try
    Assert.AreEqual<Int64>(3, KeptSourceStampOf(Name).Size);
    TFile.WriteAllText(Name, 'longer');
    Assert.AreEqual<Int64>(3, KeptSourceStampOf(Name).Size, 'the stamp of the first question');
    Assert.AreEqual<Int64>(6, SourceStampOf(Name).Size, 'the question that is not kept sees the change');
    Assert.AreEqual<Int64>(10, KeptSourceStampOf(Path('b.txt')).Size);
    Assert.IsFalse(KeptSourceStampOf(Path('none.txt')).Valid);
  finally
    Assert.AreEqual<Int64>(1, EndStampMemo, 'questions answered by the memo');
  end;
  Assert.AreEqual<Int64>(6, KeptSourceStampOf(Name).Size, 'the memo is over');
end;

procedure TDLTV312DocTest.WithoutAMemoTheStampIsNew;
begin
  TFile.WriteAllText(Path('a.txt'), 'one');
  Assert.AreEqual<Int64>(3, KeptSourceStampOf(Path('a.txt')).Size);
  TFile.WriteAllText(Path('a.txt'), 'longer');
  Assert.AreEqual<Int64>(6, KeptSourceStampOf(Path('a.txt')).Size);
  Assert.AreEqual<Int64>(0, EndStampMemo, 'there was no memo');
end;

procedure TDLTV312DocTest.SymbolFactsAsStored;
begin
  var One: Int64:= IdOf('One');
  var Two: Int64:= IdOf('Two');
  FConn.ExecSQL('DELETE FROM symbol_facts WHERE symbol_id = :i', [Two]);
  FConn.ExecSQL('UPDATE symbol_facts SET writes_fields = ''FCount'', returns_owner = NULL, dfm_event = '''', body_loc = NULL, effect_free = NULL WHERE symbol_id = :i', [One]);
  for var Turn: Integer:= 1 to 2 do
  begin
    var F: TSymbolFacts:= FStore.GetSymbolFacts(One);
    Assert.IsTrue(F.Present, 'the row is there');
    Assert.AreEqual(One, F.SymbolId);
    Assert.AreEqual('FCount', F.WritesFields);
    Assert.AreEqual('', F.ReturnsOwner, 'NULL text');
    Assert.AreEqual('', F.DfmEvent, 'empty text');
    Assert.AreEqual(0, F.BodyLoc, 'NULL number');
    Assert.AreEqual(-1, F.EffectFree, 'not computed');
    F:= FStore.GetSymbolFacts(Two);
    Assert.IsFalse(F.Present, 'there is no row');
    Assert.AreEqual(Two, F.SymbolId);
    Assert.AreEqual('', F.WritesFields, 'nothing of the row before');
    Assert.AreEqual(-1, F.EffectFree);
  end;
end;

procedure TDLTV312DocTest.FirstRowOfAnEmptyTableIsFound;
begin
  var One: Int64:= IdOf('One');
  Assert.AreEqual<Integer>(0, Length(FStore.FindDiBindingsForImpl('TThing')), 'control: the table is empty');
  Assert.AreEqual<Integer>(0, Length(FStore.FindOrmDatasetLinks(One)), 'control: the table is empty');
  FConn.ExecSQL('INSERT INTO di_bindings (file_id, interface_name, impl_name, lifetime, start_line, start_col, end_line, end_col) ' +
    'SELECT id, ''IThing'', ''TThing'', ''singleton'', 1, 2, 3, 4 FROM files LIMIT 1');
  FConn.ExecSQL('INSERT INTO fb_relations (id, name, sql_table_symbol_id, system_flag, snapshot_at) VALUES (1, ''THINGS'', :i, 0, 0)', [One]);
  FConn.ExecSQL('INSERT INTO orm_links (delphi_symbol_id, sql_symbol_id, link_kind, computed_at) VALUES (:a, :b, ''class_to_table'', 0)', [One, One]);
  for var Turn: Integer:= 1 to 2 do
  begin
    var Bound: TArray<TDiBindingRow>:= FStore.FindDiBindingsForImpl('tthing');
    Assert.AreEqual<Integer>(1, Length(Bound), 'the binding written after the first question');
    Assert.AreEqual('IThing', Bound[0].InterfaceName);
    var Links: TArray<TOrmDatasetLink>:= FStore.FindOrmDatasetLinks(One);
    Assert.AreEqual<Integer>(1, Length(Links), 'the link written after the first question');
    Assert.AreEqual('THINGS', Links[0].RelationName);
  end;
  Assert.AreEqual<Integer>(0, Length(FStore.FindDiBindingsForImpl('TOther')));
end;

procedure TDLTV312DocTest.CallersByNameInTurns;
begin
  for var Turn: Integer:= 1 to 2 do
  begin
    var Found: TArray<TReference>:= FStore.FindCallersByName('Two');
    Assert.AreEqual<Integer>(2, Length(Found), 'two calls of Two');
    Assert.AreEqual(IdOf('One'), Found[0].EnclosingSymbolId);
    Assert.AreEqual<Integer>(1, Length(FStore.FindCallersByName('one')), 'one call of One');
    Assert.AreEqual<Integer>(0, Length(FStore.FindCallersByName('Nobody')));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312DocTest);

end.
