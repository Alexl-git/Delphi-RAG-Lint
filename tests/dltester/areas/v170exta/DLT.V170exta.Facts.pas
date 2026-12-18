unit DLT.V170exta.Facts;

/// <summary>1.70 lane EXT170-A, items K1 / K2 / K3 of the 1.69 acceptance report: the Nth parameter is found by
/// position, a System built-in is never typed by a name-only match, and a cast binds only a type its unit sees.</summary>
/// <remarks>Fixtures tests\fixtures\v170\ext_a\k1..k3, copied to a scratch folder; in-process engine, no library.
/// P* = controls green before the lane, X* = the contract (RED before the lane). Category v170exta.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>K1: parameter ids out of declaration order, as an in-place re-parse leaves them.</summary>
  [TestFixture]
  [Category('v170exta')]
  TDLV170ParamOrderTest = class
  strict private
    FFx: TC4Fx;
    FFirstIndirect: Integer;
    FFirstClassRef: Integer;
    FSwapped: Integer;
    FRcAgain: Integer;
    function Indirect: Integer;
    function ClassRef: Integer;
  public
    /// <summary>Indexes k1, moves the id of every first parameter behind its siblings, edits a comment and re-indexes.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: the fresh index holds the callback edge and the class-ref argument.</summary>
    [Test] procedure K1_P1_FreshEdges;
    /// <summary>Instrument: the two pTag ids are behind their siblings' and survive the second index run.</summary>
    [Test] procedure K1_P2_IdsOutOfOrder;
    /// <summary>X1: T.Take('a', Handler) still binds Handler to parameter pCb.</summary>
    [Test] procedure K1_X1_CallbackParameter;
    /// <summary>X2: T.Make('b', TSquare) still binds TSquare to parameter pCls.</summary>
    [Test] procedure K1_X2_MetaclassParameter;
  end;

  /// <summary>K2: built-in type names in units that do not use the unit redeclaring them.</summary>
  [TestFixture]
  [Category('v170exta')]
  TDLV170BuiltinTypeTest = class
  strict private
    FFx: TC4Fx;
    FRows: TTwinRows;
    function TypeOf(const pName: string): string;
  public
    /// <summary>Indexes k2 and reads the static type of each global where it is used.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: a unit that uses AdUnit sees its LongWord and PInt64.</summary>
    [Test] procedure K2_P1_UsedUnitWins;
    /// <summary>P2: TDateTime of the indexed System unit answers without a uses entry.</summary>
    [Test] procedure K2_P2_SystemUnit;
    /// <summary>P3: a name that is no built-in keeps the one global match.</summary>
    [Test] procedure K2_P3_OtherName;
    /// <summary>X1: LongWord is the built-in, not AdUnit.LongWord.</summary>
    [Test] procedure K2_X1_LongWord;
    /// <summary>X2: PInt64 is the built-in, not AdUnit.PInt64.</summary>
    [Test] procedure K2_X2_PInt64;
    /// <summary>X3: TGUID is System.TGUID although an unused unit declares one too.</summary>
    [Test] procedure K2_X3_SystemBeatsUnused;
  end;

  /// <summary>K3: init_deps rows of casts whose type name an unused unit declares.</summary>
  [TestFixture]
  [Category('v170exta')]
  TDLV170InitDepsTest = class
  strict private
    FFx: TC4Fx;
    FDeps: TTwinRows;
    FCasts: TTwinRows;
    function DepsOf(const pUnit: string): string;
    function CastOf(const pUnit: string): string;
  public
    /// <summary>Indexes k3 and reads init_deps and the cast refs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: a cast to a type of a used unit binds and names that unit.</summary>
    [Test] procedure K3_P1_UsedUnit;
    /// <summary>X1: PInt64(..) in a unit without Spr in its uses writes no row at all (a System pointer type).</summary>
    [Test] procedure K3_X1_BuiltinPointerCast;
    /// <summary>X2: PWidget(..) without Spr in the uses is unknown ('?'), never Spr, and the cast is neither bound nor typed.</summary>
    [Test] procedure K3_X2_UnusedUnitCast;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 EXT170-A: FireDAC registers its definitions in the unit's initialization
  FireDAC.Stan.Async,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 EXT170-A: FireDAC async executor, registered in the unit's initialization
  FireDAC.Phys.SQLite,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 EXT170-A: FireDAC SQLite driver, registered in the unit's initialization
  FireDAC.DApt;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 EXT170-A: FireDAC data adapter, registered in the unit's initialization

const
  FIXTURE_ROOT = 'tests\fixtures\v170\ext_a\';
  FIRST_PARAMS = 2;      { Take.pTag and Make.pTag }
  { moves the first parameters, and what points at them, behind every other id }
  SQL_MOVE_REFS =
    'UPDATE refs SET symbol_id = symbol_id + 100000 WHERE symbol_id IN (SELECT id FROM symbols WHERE kind = ''param'' AND name = ''pTag'')';
  SQL_MOVE_PARAMS = 'UPDATE symbols SET id = id + 100000 WHERE kind = ''param'' AND name = ''pTag''';
  SRC_NAME     = 'K1U.pas';
  NO_LIBRARY   = 'none';
  NO_ROW       = '(no row)';

{ Indexes folder pDir into pFx.Db without a library; the exit code. }
function IndexDir(pFx: TC4Fx; const pDir: string): Integer;
begin
  Result:= TTwinKit.Eng(pFx, ['index', pDir, '--db', pFx.Db, '--library-db', NO_LIBRARY]).ExitCode;
end;

{ Moves the id of every `pTag` parameter (and of what points at it) behind all other ids; how many were moved. }
function MoveFirstParamIds(const pDb: string): Integer;
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.Params.Values['ForeignKeys']:= 'Off';
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(SQL_MOVE_REFS);
    Result:= C.ExecSQL(SQL_MOVE_PARAMS);
  finally
    C.Free;
  end;
end;

{ TDLV170ParamOrderTest }

procedure TDLV170ParamOrderTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170exta1');
  FFx.CopyFixture(FIXTURE_ROOT + 'k1', 'src');
  IndexDir(FFx, FFx.P('src'));
  FFirstIndirect:= Indirect;
  FFirstClassRef:= ClassRef;
  FSwapped:= MoveFirstParamIds(FFx.Db);
  var Path: string:= FFx.P('src\' + SRC_NAME);
  TFile.WriteAllText(Path, TFile.ReadAllText(Path, TEncoding.ASCII).Replace('procedure Go;'#13#10'var', '{ edited }'#13#10'procedure Go;'#13#10'var'),
    TEncoding.ASCII);
  FRcAgain:= IndexDir(FFx, FFx.P('src'));
end;

procedure TDLV170ParamOrderTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ The callback edges Take -> Handler. }
function TDLV170ParamOrderTest.Indirect: Integer;
begin
  Result:= TTwinKit.Sql(FFx, FFx.Db, 'SELECT e.id FROM indirect_edges e JOIN symbols c ON c.id = e.caller_symbol_id ' +
    'JOIN symbols t ON t.id = e.target_symbol_id WHERE c.name = ''Take'' AND t.name = ''Handler''').Count;
end;

{ The class TSquare bound to parameter pCls of Make. }
function TDLV170ParamOrderTest.ClassRef: Integer;
begin
  Result:= TTwinKit.Sql(FFx, FFx.Db, 'SELECT a.ref_id FROM classref_args a JOIN symbols p ON p.id = a.param_symbol_id ' +
    'JOIN symbols c ON c.id = a.class_symbol_id WHERE p.qualified_name = ''K1U.TTaker.Make.pCls'' AND c.name = ''TSquare'' ' +
    'AND a.arg_index = 1').Count;
end;

procedure TDLV170ParamOrderTest.K1_P1_FreshEdges;
begin
  Assert.AreEqual(1, FFirstIndirect, 'fresh index: callback edge');
  Assert.AreEqual(1, FFirstClassRef, 'fresh index: class-ref argument');
end;

procedure TDLV170ParamOrderTest.K1_P2_IdsOutOfOrder;
begin
  Assert.AreEqual(FIRST_PARAMS, FSwapped, 'moved ids');
  Assert.AreEqual(0, FRcAgain, 're-index exit code');
  Assert.AreEqual(FIRST_PARAMS, TTwinKit.Sql(FFx, FFx.Db, 'SELECT a.id FROM symbols a JOIN symbols b ON b.parent_id = a.parent_id ' +
    'WHERE a.name = ''pTag'' AND b.kind = ''param'' AND b.start_col > a.start_col AND b.id < a.id').Count, 'parameters with a later sibling of a lower id');
end;

procedure TDLV170ParamOrderTest.K1_X1_CallbackParameter;
begin
  Assert.AreEqual(1, Indirect, 'Take -> Handler');
end;

procedure TDLV170ParamOrderTest.K1_X2_MetaclassParameter;
begin
  Assert.AreEqual(1, ClassRef, 'Make: pCls = TSquare');
end;

{ TDLV170BuiltinTypeTest }

procedure TDLV170BuiltinTypeTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170exta2');
  FFx.CopyFixture(FIXTURE_ROOT + 'k2', 'src');
  IndexDir(FFx, FFx.P('src'));
  FRows:= TTwinKit.Sql(FFx, FFx.Db, 'SELECT r.name_text AS n, t.type_qname AS ty, COALESCE(s.qualified_name, '''') AS sym FROM refs r ' +
    'JOIN ref_types t ON t.ref_id = r.id LEFT JOIN symbols s ON s.id = t.type_symbol_id WHERE r.kind IN (''read'', ''write'')');
end;

procedure TDLV170BuiltinTypeTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ '<type text>|<bound type symbol or nothing>' of the one typed use of pName. }
function TDLV170BuiltinTypeTest.TypeOf(const pName: string): string;
begin
  var R: TArray<Integer>:= FRows.Idx(['n', pName]);
  Result:= if Length(R) = 1 then FRows.Cell(R[0], 'ty') + '|' + FRows.Cell(R[0], 'sym') else NO_ROW;
end;

procedure TDLV170BuiltinTypeTest.K2_P1_UsedUnitWins;
begin
  Assert.AreEqual('AdUnit.LongWord|AdUnit.LongWord', TypeOf('GUsed'));
  Assert.AreEqual('AdUnit.PInt64|AdUnit.PInt64', TypeOf('GUsedPtr'));
end;

procedure TDLV170BuiltinTypeTest.K2_P2_SystemUnit;
begin
  Assert.AreEqual('System.TDateTime|System.TDateTime', TypeOf('GWhen'));
end;

procedure TDLV170BuiltinTypeTest.K2_P3_OtherName;
begin
  Assert.AreEqual('AdUnit.TOwnThing|AdUnit.TOwnThing', TypeOf('GOwn'));
end;

procedure TDLV170BuiltinTypeTest.K2_X1_LongWord;
begin
  Assert.AreEqual('LongWord|', TypeOf('GWord'));
end;

procedure TDLV170BuiltinTypeTest.K2_X2_PInt64;
begin
  Assert.AreEqual('PInt64|', TypeOf('GPtr'));
end;

procedure TDLV170BuiltinTypeTest.K2_X3_SystemBeatsUnused;
begin
  Assert.AreEqual('System.TGUID|System.TGUID', TypeOf('GGuid'));
end;

{ TDLV170InitDepsTest }

procedure TDLV170InitDepsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170exta3');
  FFx.CopyFixture(FIXTURE_ROOT + 'k3', 'src');
  IndexDir(FFx, FFx.P('src'));
  FDeps:= TTwinKit.Sql(FFx, FFx.Db, 'SELECT u.name AS u, d.target_unit AS t FROM init_deps d JOIN symbols u ON u.id = d.unit_symbol_id ' +
    'ORDER BY u.name, d.target_unit');
  FCasts:= TTwinKit.Sql(FFx, FFx.Db, 'SELECT u.name AS u, COALESCE(s.qualified_name, '''') AS tgt, COALESCE(t.type_qname, '''') AS ty ' +
    'FROM refs r JOIN symbols u ON u.file_id = r.file_id AND u.kind = ''unit'' LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'LEFT JOIN ref_types t ON t.ref_id = r.id WHERE r.kind = ''call'' AND r.name_text IN (''PInt64'', ''PWidget'')');
end;

procedure TDLV170InitDepsTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ The units pUnit's initialization depends on, comma-separated. }
function TDLV170InitDepsTest.DepsOf(const pUnit: string): string;
begin
  var Names: TArray<string>:= [];
  for var R: Integer in FDeps.Idx(['u', pUnit]) do
    Names:= Names + [FDeps.Cell(R, 't')];
  Result:= string.Join(',', Names);
end;

{ '<bound symbol>|<static type>' of the one cast of pUnit. }
function TDLV170InitDepsTest.CastOf(const pUnit: string): string;
begin
  var R: TArray<Integer>:= FCasts.Idx(['u', pUnit]);
  Result:= if Length(R) = 1 then FCasts.Cell(R[0], 'tgt') + '|' + FCasts.Cell(R[0], 'ty') else NO_ROW;
end;

procedure TDLV170InitDepsTest.K3_P1_UsedUnit;
begin
  Assert.AreEqual('Spr', DepsOf('UseSpr'));
  Assert.AreEqual('Spr.PInt64|Spr.PInt64', CastOf('UseSpr'));
end;

procedure TDLV170InitDepsTest.K3_X1_BuiltinPointerCast;
begin
  Assert.AreEqual('|', CastOf('NoSpr'), 'cast');
  Assert.AreEqual('', DepsOf('NoSpr'), 'init_deps');
end;

procedure TDLV170InitDepsTest.K3_X2_UnusedUnitCast;
begin
  Assert.AreEqual('|', CastOf('NoWid'), 'cast');
  Assert.AreEqual('?', DepsOf('NoWid'), 'init_deps');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170ParamOrderTest);
  TDUnitX.RegisterTestFixture(TDLV170BuiltinTypeTest);
  TDUnitX.RegisterTestFixture(TDLV170InitDepsTest);

end.
