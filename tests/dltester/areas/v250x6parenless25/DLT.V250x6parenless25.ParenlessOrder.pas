unit DLT.V250x6parenless25.ParenlessOrder;

/// <summary>2.5 row X6PARENLESS25: a parenless receiver read (`QLog.InfoB`) in a unit that declares its OWN
/// `overload` procedure of the name, where USED units declare a zero-argument `overload` function of the name. The
/// own set is innermost; walking the uses clause from the LAST unit back, each unit whose routines all carry
/// `overload` joins, and the first unit with a plain routine of the name is hidden behind the own set and cuts every
/// earlier unit off (dcc64 13.2, 2026-12-23: with `uses XqA, XqMid, XqB` `QLog.InfoB` compiles and `QLog.InfoA` does
/// not; swapped, the reverse). The base (2.4, AddCrossUnitParenlessOverloads) joined every used unit's zero-argument
/// `overload` function regardless of uses order, so XqA.QLog and XqB.QLog both joined and the receiver stayed
/// untyped.</summary>
/// <remarks>Fixture tests\fixtures\v250x6parenless25 (uQMid / uQSwap / uQOne compile with dcc64). RED on the base:
/// X1 X2 X3 X4. Controls (green before and after): P1 (one used unit: its function still binds and types the
/// receiver), P2 (an unresolved unit listed after it: a cut there leaves no callable routine, a world that does not
/// compile, so the read still binds XqA.QLog). Category v250x6parenless25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Uses order decides which used units' zero-argument functions join an own-unit overload set for a
  /// parenless receiver read (2.5 row X6PARENLESS25).</summary>
  [TestFixture]
  [Category('v250x6parenless25')]
  TDLV250x6parenless25ParenlessOrderTest = class
  strict private
    FWork: string;
    FDb: string;
    function Site(const pFile, pName, pKind: string): string;
  public
    /// <summary>Indexes tests\fixtures\v250x6parenless25 into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>X1 `uses XqI, XqA, XqMid, XqB`: the read `QLog` binds XqB.QLog (the later unit), certain.</summary>
    [Test] procedure X1LaterUnitWinsRead;
    /// <summary>X2 the same site: `InfoB` binds XqI.IQB.InfoB, certain (the receiver is typed).</summary>
    [Test] procedure X2LaterUnitTypesReceiver;
    /// <summary>X3 `uses XqI, XqB, XqMid, XqA`: the read binds XqA.QLog, certain.</summary>
    [Test] procedure X3SwappedLaterUnitWinsRead;
    /// <summary>X4 the swapped site: `InfoA` binds XqI.IQA.InfoA, certain.</summary>
    [Test] procedure X4SwappedLaterUnitTypesReceiver;
    /// <summary>P1 CONTROL `uses XqI, XqA` only: the read binds XqA.QLog and `InfoA` binds IQA.InfoA, certain.</summary>
    [Test] procedure P1SingleDeclarationStillBinds;
    /// <summary>P2 CONTROL `uses XqI, XqA, Missing.Kit`: the read still binds XqA.QLog, certain.</summary>
    [Test] procedure P2UnresolvedCutWithoutCallableIsIgnored;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  LINE_CALL = 19;
  READ_A    = 'XqA.QLog|certain|XqA.QLog';
  READ_B    = 'XqB.QLog|certain|XqB.QLog';
  INFO_A    = 'XqI.IQA.InfoA';
  INFO_B    = 'XqI.IQB.InfoB';

{ refs.symbol_id qname|edge confidence|edge target qname -- or '<n refs>' when the site is not unique. }
function TDLV250x6parenless25ParenlessOrderTest.Site(const pFile, pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(s.qualified_name,''-'') AS sq, COALESCE(ce.confidence,''-'') AS c, ' +
    'COALESCE(t.qualified_name,''-'') AS tq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN symbols s ON s.id=r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id=r.id ' +
    'LEFT JOIN symbols t ON t.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\' + pFile + ''' AND r.start_line=' + IntToStr(LINE_CALL) +  // dl:ok sql-like-leading-wildcard@9cb8 -- REVIEWED 2026-12-23 X6PARENLESS25: test query over a tiny scratch fixture DB, path suffix match by design
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'sq') + '|' + R.Cell(0, 'c') + '|' + R.Cell(0, 'tq');
end;

procedure TDLV250x6parenless25ParenlessOrderTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v250x6parenless25');
  FDb:= TPath.Combine(FWork, 'v250x6parenless25.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v250x6parenless25'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV250x6parenless25ParenlessOrderTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV250x6parenless25ParenlessOrderTest.X1LaterUnitWinsRead;
begin
  Assert.AreEqual(READ_B, Site('uQMid.pas', 'QLog', 'read'));
end;

procedure TDLV250x6parenless25ParenlessOrderTest.X2LaterUnitTypesReceiver;
begin
  var E: string:= Site('uQMid.pas', 'InfoB', 'call');
  Assert.IsTrue(E.EndsWith('|certain|' + INFO_B), 'InfoB=' + E);
end;

procedure TDLV250x6parenless25ParenlessOrderTest.X3SwappedLaterUnitWinsRead;
begin
  Assert.AreEqual(READ_A, Site('uQSwap.pas', 'QLog', 'read'));
end;

procedure TDLV250x6parenless25ParenlessOrderTest.X4SwappedLaterUnitTypesReceiver;
begin
  var E: string:= Site('uQSwap.pas', 'InfoA', 'call');
  Assert.IsTrue(E.EndsWith('|certain|' + INFO_A), 'InfoA=' + E);
end;

procedure TDLV250x6parenless25ParenlessOrderTest.P1SingleDeclarationStillBinds;
begin
  Assert.AreEqual(READ_A, Site('uQOne.pas', 'QLog', 'read'));
  var E: string:= Site('uQOne.pas', 'InfoA', 'call');
  Assert.IsTrue(E.EndsWith('|certain|' + INFO_A), 'InfoA=' + E);
end;

procedure TDLV250x6parenless25ParenlessOrderTest.P2UnresolvedCutWithoutCallableIsIgnored;
begin
  Assert.AreEqual(READ_A, Site('uQMiss.pas', 'QLog', 'read'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250x6parenless25ParenlessOrderTest);

end.
