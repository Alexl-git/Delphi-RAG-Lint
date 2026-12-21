unit DLT.V210n29.TableList;

/// <summary>N29: the table list of a routine (symbol_facts.sql_reads / sql_writes) names every table, not the first eight; the
/// explorer counts every one; the doc and hover line still shows eight and '(+N more)'.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Per-routine table list without the cap of eight.</summary>
  [TestFixture]
  [Category('v210n29')]
  TDLV210N29Test = class
  strict private
    FFx: TT4e7Fx;
    FDb: string;
    function FactOf(const pRoutine, pColumn: string): string;
  public
    /// <summary>Writes the shop project with one routine that reads twelve tables and one that writes ten, and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A routine that reads twelve tables stores all twelve; one that writes ten stores all ten; a routine with one
    /// table is unchanged (positive control).</summary>
    [Test] procedure StoredListNamesEveryTable;
    /// <summary>The explorer counts a table that is the twelfth of a routine: T12 is read by three routines.</summary>
    [Test] procedure ExplorerCountsTheTwelfthTable;
    /// <summary>The display form keeps the cap: eight names and ' (+4 more)'; a short list is passed through.</summary>
    [Test] procedure DisplayKeepsTheCap;
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.Explframe.Fixture,
  DRagLint.Core.Model,
  DRagLint.Explorer.Types,
  DRagLint.Explorer.Store;

const
  READ_COUNT = 12;
  WRITE_COUNT = 10;
  SHOWN = 8;

function Names(const pPrefix: string; pCount: Integer): string;
begin
  var Items: TArray<string>;
  SetLength(Items, pCount);
  for var I:= 1 to pCount do
    Items[I - 1]:= Format('%s%.2d', [pPrefix, I]);
  Result:= string.Join(', ', Items);
end;

function Statements(const pVerb, pPrefix: string; pCount: Integer): string;
begin
  var Lines: TArray<string>;
  SetLength(Lines, pCount);
  for var I:= 1 to pCount do
    Lines[I - 1]:= Format('  Run(''%s %s%.2d'');'#10, [pVerb, pPrefix, I]);
  Result:= string.Join('', Lines);
end;

procedure TDLV210N29Test.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210n29');
  FFx.Put('src\Shop.dpr', 'program Shop;'#10'uses'#10'  Shop.Store in ''Shop.Store.pas'';'#10'begin'#10'end.'#10);
  FFx.Put('src\Shop.Store.pas',
    'unit Shop.Store;'#10'interface'#10 +
    'procedure ReadMany;'#10'procedure ReadOneA;'#10'procedure ReadOneB;'#10'procedure WriteMany;'#10 +
    'implementation'#10 +
    'procedure Run(const S: string);'#10'begin'#10'end;'#10 +
    'procedure ReadMany;'#10'begin'#10 + Statements('SELECT ID FROM', 'T', READ_COUNT) + 'end;'#10 +
    'procedure ReadOneA;'#10'begin'#10'  Run(''SELECT ID FROM T12'');'#10'end;'#10 +
    'procedure ReadOneB;'#10'begin'#10'  Run(''SELECT ID FROM T12'');'#10'end;'#10 +
    'procedure WriteMany;'#10'begin'#10 + Statements('DELETE FROM', 'W', WRITE_COUNT) + 'end;'#10 +
    'end.'#10);
  FDb:= FFx.P('db\Shop.sqlite');
  TExplorerFixture.Reindex(FFx, FDb);
end;

procedure TDLV210N29Test.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV210N29Test.FactOf(const pRoutine, pColumn: string): string;
begin
  var T: TTwinRows:= TT3.Sql(FFx, FDb, Format('select coalesce(f.%s, '''') from symbol_facts f join symbols s on s.id = f.symbol_id ' +
    'where s.name = ''%s'' and s.kind = ''procedure''', [pColumn, pRoutine]));
  Result:= if T.Count > 0 then T.Rows[0][0] else '<no row>';
end;

// positive-control: ReadOneA keeps its one table
procedure TDLV210N29Test.StoredListNamesEveryTable;
begin
  Assert.AreEqual('T12', FactOf('ReadOneA', 'sql_reads'), 'control: a routine with one table');
  Assert.AreEqual(Names('T', READ_COUNT), FactOf('ReadMany', 'sql_reads'), 'twelve tables read');
  Assert.AreEqual(Names('W', WRITE_COUNT), FactOf('WriteMany', 'sql_writes'), 'ten tables written');
end;

procedure TDLV210N29Test.ExplorerCountsTheTwelfthTable;
begin
  var Model: TExplorerModel:= LoadExplorerModel(FDb);
  Assert.IsTrue(Length(Model.Facts.Tables) > 0, 'control: the explorer read tables');
  Assert.AreEqual('T12', Model.Facts.Tables[0].Name);
  Assert.AreEqual(3, Model.Facts.Tables[0].Routines, 'ReadMany, ReadOneA and ReadOneB');
end;

procedure TDLV210N29Test.DisplayKeepsTheCap;
begin
  Assert.AreEqual(Names('T', SHOWN) + Format(' (+%d more)', [READ_COUNT - SHOWN]), SqlTablesDisplay(Names('T', READ_COUNT)));
  Assert.AreEqual(Names('T', SHOWN), SqlTablesDisplay(Names('T', SHOWN)), 'eight names: no suffix');
  Assert.AreEqual('', SqlTablesDisplay(''), 'empty');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210N29Test);

end.
