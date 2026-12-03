unit DLT.D2b3.LiteralSymbolId;

/// <summary>A string literal in a doc comment is owned by the declaration it documents; a body literal by the innermost routine body (run_doc_literal_symbol_id.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_literal_symbol_id.ps1 (13 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>string_literals.symbol_id owner of the marker words of one fixture unit.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3LiteralSymbolIdTest = class
  strict private
    FWork: string;
    FDb: string;
    FIdxExit: Integer;
    function OwnerOf(const pWord: string): string;
  public
    /// <summary>Stages the fixture and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>wombat doc -> DocLit.TDocHost.</summary>
    [Test] procedure WombatDoc;
    /// <summary>walrus doc -> DocLit.TDocHost.FCount.</summary>
    [Test] procedure WalrusDoc;
    /// <summary>meerkat doc -> DocLit.TDocHost.Run.</summary>
    [Test] procedure MeerkatDoc;
    /// <summary>ibis doc -> DocLit.TDocHost.Count.</summary>
    [Test] procedure IbisDoc;
    /// <summary>tapir doc -> DocLit.UnitLevel.</summary>
    [Test] procedure TapirDoc;
    /// <summary>heron doc -> DocLit.TDocHost.Stop.</summary>
    [Test] procedure HeronDoc;
    /// <summary>okapi literal -> DocLit.TDocHost.Run.</summary>
    [Test] procedure OkapiBody;
    /// <summary>marmot literal -> DocLit.UnitLevel.Inner.</summary>
    [Test] procedure MarmotBody;
    /// <summary>badger literal -> DocLit.UnitLevel.</summary>
    [Test] procedure BadgerBody;
    /// <summary>lynx literal -> DocLit.UnitLevel.CLocal.</summary>
    [Test] procedure LynxBody;
    /// <summary>bison literal -> DocLit.initialization.</summary>
    [Test] procedure BisonBody;
    /// <summary>CONTROL: a // comment above a field -> the containing class.</summary>
    [Test] procedure GeckoControl;
  end;

implementation

uses
  System.SysUtils,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.FX,
  DLT.Json,
  DLT.WorkDir;

const
  CSource = '''
unit DocLit;

interface

type
  /// <summary>wombat type doc</summary>
  TDocHost = class
  private
    /// <summary>walrus field doc</summary>
    FCount: Integer;
    // gecko plain comment above a field
    FOther: Integer;
  public
    /// <summary>meerkat method doc</summary>
    procedure Run;
    procedure Stop;
    /// <summary>ibis property doc</summary>
    property Count: Integer read FCount;
  end;

/// <summary>tapir routine doc</summary>
procedure UnitLevel;

implementation

procedure TDocHost.Run;
begin
  WriteLn('okapi body literal');
end;

/// <summary>heron impl doc</summary>
procedure TDocHost.Stop;
begin
end;

procedure UnitLevel;
const
  CLocal = 'lynx local const';

  procedure Inner;
  begin
    WriteLn('marmot nested literal');
  end;

begin
  Inner;
  WriteLn('badger outer literal');
end;

initialization
  WriteLn('bison init literal');
end.
''';

function TDLD2b3LiteralSymbolIdTest.OwnerOf(const pWord: string): string;
begin
  var Q: string:= 'SELECT COALESCE(s.qualified_name, '''') AS q FROM string_literals sl ' +
    'LEFT JOIN symbols s ON s.id = sl.symbol_id WHERE sl.text LIKE ''%' + pWord + '%''';
  var Res: TDLSqlResult:= TFX.Sql(FDb, FWork, Q);
  if Res.RowCount <> 1 then Exit('<' + Res.RowCount.ToString + ' rows>');
  Result:= Res.Cell(0, 'q');
end;

procedure TDLD2b3LiteralSymbolIdTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b3litsym');
  TD1.Put(FWork + '\DocLit.pas', CSource);
  FDb:= FWork + '\doclit.sqlite';
  FIdxExit:= TDLEngine.Run(['index', FWork, '--db', FDb], FWork).ExitCode;
end;

procedure TDLD2b3LiteralSymbolIdTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3LiteralSymbolIdTest.FixtureIndexed;
begin
  Assert.AreEqual(0, FIdxExit, 'index exit');
end;

procedure TDLD2b3LiteralSymbolIdTest.WombatDoc;
begin
  Assert.AreEqual('DocLit.TDocHost', OwnerOf('wombat'));
end;

procedure TDLD2b3LiteralSymbolIdTest.WalrusDoc;
begin
  Assert.AreEqual('DocLit.TDocHost.FCount', OwnerOf('walrus'));
end;

procedure TDLD2b3LiteralSymbolIdTest.MeerkatDoc;
begin
  Assert.AreEqual('DocLit.TDocHost.Run', OwnerOf('meerkat'));
end;

procedure TDLD2b3LiteralSymbolIdTest.IbisDoc;
begin
  Assert.AreEqual('DocLit.TDocHost.Count', OwnerOf('ibis'));
end;

procedure TDLD2b3LiteralSymbolIdTest.TapirDoc;
begin
  Assert.AreEqual('DocLit.UnitLevel', OwnerOf('tapir'));
end;

procedure TDLD2b3LiteralSymbolIdTest.HeronDoc;
begin
  Assert.AreEqual('DocLit.TDocHost.Stop', OwnerOf('heron'));
end;

procedure TDLD2b3LiteralSymbolIdTest.OkapiBody;
begin
  Assert.AreEqual('DocLit.TDocHost.Run', OwnerOf('okapi'));
end;

procedure TDLD2b3LiteralSymbolIdTest.MarmotBody;
begin
  Assert.AreEqual('DocLit.UnitLevel.Inner', OwnerOf('marmot'));
end;

procedure TDLD2b3LiteralSymbolIdTest.BadgerBody;
begin
  Assert.AreEqual('DocLit.UnitLevel', OwnerOf('badger'));
end;

procedure TDLD2b3LiteralSymbolIdTest.LynxBody;
begin
  Assert.AreEqual('DocLit.UnitLevel.CLocal', OwnerOf('lynx'));
end;

procedure TDLD2b3LiteralSymbolIdTest.BisonBody;
begin
  Assert.AreEqual('DocLit.initialization', OwnerOf('bison'));
end;

procedure TDLD2b3LiteralSymbolIdTest.GeckoControl;
begin
  Assert.AreEqual('DocLit.TDocHost', OwnerOf('gecko'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3LiteralSymbolIdTest);

end.
