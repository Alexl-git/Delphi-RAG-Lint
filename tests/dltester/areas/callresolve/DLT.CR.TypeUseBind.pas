unit DLT.CR.TypeUseBind;

/// <summary>Type uses (heritage, used unit, nested, unit var, param, generic arguments,
/// inherited nested, uses-order tie, unit-qualified) bind the right type; generic parameters,
/// implementation-section and local types stay unbound; the calls stage logs a `type-uses:`
/// line.</summary>
/// <remarks>Twin of tests\callresolve\run_type_use_bind.ps1 (15 checks -> 15 tests: the loops over
/// the positive and negative tables are [TestCase] rows; same expectations; fixtures
/// fixtures\typeuses\*). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_type_use_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrTypeUseBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FUse: string;
    FIndexExit: Integer;
    FIndexLog: string;
  public
    /// <summary>Indexes the fixtures once and keeps the log.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>The type use at a marker binds the expected type.</summary>
    /// <param name="pMarker">Fixture marker (a `// marker` comment).</param>
    /// <param name="pName">The type name at the site.</param>
    /// <param name="pWant">Expected qualified name of the bound type.</param>
    [Test]
    [TestCase('TU-HERITAGE', 'TU-HERITAGE,TBase,uTuUse.TBase')]
    [TestCase('TU-USED-UNIT', 'TU-USED-UNIT,TShared,uTuLib.TShared')]
    [TestCase('TU-NESTED', 'TU-NESTED,TInner,uTuUse.TGen.TInner')]
    [TestCase('TU-UNIT-VAR', 'TU-UNIT-VAR,TBase,uTuUse.TBase')]
    [TestCase('TU-PARAM', 'TU-PARAM,TBase,uTuUse.TBase')]
    [TestCase('TU-GENERIC-ARG TGen', 'TU-GENERIC-ARG,TGen,uTuUse.TGen')]
    [TestCase('TU-GENERIC-ARG TBase', 'TU-GENERIC-ARG,TBase,uTuUse.TBase')]
    [TestCase('TU-INHERITED-NESTED', 'TU-INHERITED-NESTED,TNest,uTuUse.TBase2.TNest')]
    [TestCase('NEG-AMBIGUOUS', 'NEG-AMBIGUOUS,TClash,uTuLib2.TClash')]
    [TestCase('NEG-QUALIFIED', 'NEG-QUALIFIED,TShared,uTuLib.TShared')]
    [TestCase('NEG-LOCAL-TYPE', 'NEG-LOCAL-TYPE,TLoc,uTuUse.P.TLoc')] { 2.10: the routine's own type, never the class TLoc of the unit }
    procedure TypeUseBinds(const pMarker, pName, pWant: string);
    /// <summary>The type use at a marker stays unbound.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">The type name at the site.</param>
    [Test]
    [TestCase('NEG-GENERIC', 'NEG-GENERIC,T')]
    [TestCase('NEG-IMPL-SECTION', 'NEG-IMPL-SECTION,TImplOnly')]
    procedure TypeUseStaysUnbound(const pMarker, pName: string);
    /// <summary>The calls stage `type-uses:` line is present exactly once.</summary>
    [Test] procedure TypeUsesLogLinePresent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.CR.G3Util,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

procedure TDLCrTypeUseBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('typeuses', ['typeuses\uTuLib.pas', 'typeuses\uTuLib2.pas', 'typeuses\uTuUse.pas'], Src);
  FUse:= TPath.Combine(Src, 'uTuUse.pas');
  FDb:= TPath.Combine(FWork, 'typeuses.sqlite');
  var Idx: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', FDb], FWork);
  FIndexExit:= Idx.ExitCode;
  FIndexLog:= Idx.Both;
end;

procedure TDLCrTypeUseBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrTypeUseBindTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrTypeUseBindTest.TypeUseBinds(const pMarker, pName, pWant: string);
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id, coalesce(r.symbol_id, '''') AS sid, coalesce(t.qualified_name, '''') AS tq FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols t ON t.id = r.symbol_id WHERE f.path LIKE ''%uTuUse.pas'' AND r.kind = ''type_use'' ' +
    'AND r.start_line = ' + IntToStr(TG3.LineOf(FUse, '// ' + pMarker)) + ' AND r.name_text = ''' + pName + '''');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual(pWant, R.Cell(0, 'tq'), pMarker + ' binds ' + pName);
end;

procedure TDLCrTypeUseBindTest.TypeUseStaysUnbound(const pMarker, pName: string);
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id, coalesce(r.symbol_id, '''') AS sid, coalesce(t.qualified_name, '''') AS tq FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols t ON t.id = r.symbol_id WHERE f.path LIKE ''%uTuUse.pas'' AND r.kind = ''type_use'' ' +
    'AND r.start_line = ' + IntToStr(TG3.LineOf(FUse, '// ' + pMarker)) + ' AND r.name_text = ''' + pName + '''');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('', R.Cell(0, 'sid'), pMarker + ' bound to ' + R.Cell(0, 'tq'));
end;

procedure TDLCrTypeUseBindTest.TypeUsesLogLinePresent;
begin
  var N: Integer:= 0;
  for var L: string in FIndexLog.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, 'type-uses: (\d+) of (\d+)') then
      Inc(N);
  Assert.AreEqual(1, N, 'type-uses: log lines');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrTypeUseBindTest);

end.
