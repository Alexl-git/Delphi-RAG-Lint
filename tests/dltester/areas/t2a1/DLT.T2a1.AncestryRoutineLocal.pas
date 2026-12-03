unit DLT.T2a1.AncestryRoutineLocal;

/// <summary>A heritage name that matches only a ROUTINE-LOCAL type of another unit stays unresolved; unit-level
/// ancestors in another unit and routine-local ancestors of the same routine still resolve.</summary>
/// <remarks>Twin of tests\autotest\run_ancestry_routine_local.ps1 (5 checks -> 5 tests, same expectations). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_ancestry_routine_local.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AncestryRoutineLocalTest = class
  strict private
    FWork: string;
    FDb: string;
    function AncOf(const pClass: string): TDLSqlResult;
  public
    /// <summary>Writes the two units and indexes them with --rebuild.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY fixture indexed.</summary>
    [Test] procedure SanityIndexed;
    /// <summary>SANITY type_ancestors rows exist for all three classes.</summary>
    [Test] procedure SanityRowsExist;
    /// <summary>NEG a heritage name matching only a routine-local record of another unit stays unresolved.</summary>
    [Test] procedure NegRoutineLocalStaysUnresolved;
    /// <summary>POS a unit-level ancestor in another unit still resolves.</summary>
    [Test] procedure PosUnitLevelAncestorResolves;
    /// <summary>POS a local class deriving from a local class of the same routine still resolves.</summary>
    [Test] procedure PosSameRoutineLocalResolves;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1,
  DLT.FX;

function TDLT2a1AncestryRoutineLocalTest.AncOf(const pClass: string): TDLSqlResult;
begin
  Result:= TFX.Sql(FDb, FWork, 'SELECT COALESCE(ta.ancestor_symbol_id, 0) AS aid, COALESCE(a.qualified_name, '''') AS qn FROM type_ancestors ta ' +
    'JOIN symbols s ON s.id = ta.symbol_id LEFT JOIN symbols a ON a.id = ta.ancestor_symbol_id ' +
    'WHERE s.name = ''' + pClass + ''' AND ta.ordinal = 0');
end;

procedure TDLT2a1AncestryRoutineLocalTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1ancloc');
  TT2a1.PutLines(TPath.Combine(FWork, 'uLocal.pas'), ['unit uLocal;', '', 'interface', '', 'type', '  TBaseThing = class', '  end;', '',
    'procedure ParseArms;', 'procedure SameScope;', '',
    'implementation', '',
    'procedure ParseArms;', 'type', '  TFrame = record', '    Depth: Integer;', '  end;',
    'var', '  F: TFrame;', 'begin', '  F.Depth := 0;', 'end;', '',
    'procedure SameScope;', 'type', '  TLocalBase = class', '  end;', '  TLocalDer = class(TLocalBase)', '  end;',
    'begin', 'end;', '', 'end.']);
  TT2a1.PutLines(TPath.Combine(FWork, 'uFrm.pas'), ['unit uFrm;', '', 'interface', '', 'uses', '  uLocal;', '', 'type',
    '  TMyFrame = class(TFrame)', '  end;', '',
    '  TMyThing = class(TBaseThing)', '  end;', '',
    'implementation', '', 'end.']);
  FDb:= TPath.Combine(FWork, 'fx.sqlite');
  TDLEngine.Run(['index', FWork, '--db', FDb, '--rebuild'], FWork);
end;

procedure TDLT2a1AncestryRoutineLocalTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AncestryRoutineLocalTest.SanityIndexed;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'SANITY fixture indexed: ' + FDb);
end;

procedure TDLT2a1AncestryRoutineLocalTest.SanityRowsExist;
begin
  Assert.IsTrue((AncOf('TMyFrame').RowCount > 0) and (AncOf('TMyThing').RowCount > 0) and (AncOf('TLocalDer').RowCount > 0),
    'SANITY type_ancestors rows exist for all three classes');
end;

procedure TDLT2a1AncestryRoutineLocalTest.NegRoutineLocalStaysUnresolved;
begin
  var R: TDLSqlResult:= AncOf('TMyFrame');
  Assert.IsTrue(R.RowCount > 0, 'NEG precondition: a row exists for TMyFrame');
  Assert.AreEqual('0', R.Cell(0, 'aid'), 'NEG a heritage name matching only a ROUTINE-LOCAL record of another unit stays UNRESOLVED; bound to ''' + R.Cell(0, 'qn') + '''');
end;

procedure TDLT2a1AncestryRoutineLocalTest.PosUnitLevelAncestorResolves;
begin
  var R: TDLSqlResult:= AncOf('TMyThing');
  Assert.IsTrue((R.RowCount > 0) and (R.Cell(0, 'aid') <> '0') and R.Cell(0, 'qn').EndsWith('TBaseThing'),
    'POS a unit-level ancestor in another unit still resolves; rows=' + IntToStr(R.RowCount));
end;

procedure TDLT2a1AncestryRoutineLocalTest.PosSameRoutineLocalResolves;
begin
  var R: TDLSqlResult:= AncOf('TLocalDer');
  Assert.IsTrue((R.RowCount > 0) and (R.Cell(0, 'aid') <> '0') and R.Cell(0, 'qn').EndsWith('TLocalBase'),
    'POS a local class deriving from a local class of the SAME routine still resolves; rows=' + IntToStr(R.RowCount));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AncestryRoutineLocalTest);

end.
