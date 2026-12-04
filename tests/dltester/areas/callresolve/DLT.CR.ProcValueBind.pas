unit DLT.CR.ProcValueBind;

/// <summary>A procedure or method named as a VALUE (`FOnTouch := Touch`, `FProc := Helper`) binds its
/// target without a call edge; the parenless CALL spellings keep their edge (positive controls PC1, PC2).</summary>
/// <remarks>Twin of tests\callresolve\run_proc_value_bind.ps1. The old runner has 5 Check lines executing
/// 13 times (index, 5 x bind, 5 x no-edge, PC1, PC2); this twin makes 13 tests, one per executed check
/// (13 checks -> 13 tests). The fixture source (an array literal in the old runner) was written verbatim to
/// tests\callresolve\fixtures\procvalue\uPv.pas. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_proc_value_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrProcValueBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FLines: TArray<string>;
    procedure RefAt(const pTag, pName, pKind: string; out pQName: string; out pEdges: Integer);
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>The value read binds the named routine.</summary>
    /// <param name="pTag">Brace-comment tag of the fixture line.</param>
    /// <param name="pName">Ref name.</param>
    /// <param name="pTarget">Expected qualified name.</param>
    [TestCase('PV1', 'PV1,Touch,uPv.TPvPort.Touch')]
    [TestCase('PV2', 'PV2,Touch,uPv.TPvPort.Touch')]
    [TestCase('PV3', 'PV3,Ping,uPv.TPvUser.Ping')]
    [TestCase('PV4', 'PV4,Helper,uPv.Helper')]
    [TestCase('PV5', 'PV5,Answer,uPv.Answer')]
    procedure ValueReadBinds(const pTag, pName, pTarget: string);
    /// <summary>NOEDGE: the value read has no call edge.</summary>
    /// <param name="pTag">Brace-comment tag of the fixture line.</param>
    /// <param name="pName">Ref name.</param>
    [TestCase('PV1', 'PV1,Touch')]
    [TestCase('PV2', 'PV2,Touch')]
    [TestCase('PV3', 'PV3,Ping')]
    [TestCase('PV4', 'PV4,Helper')]
    [TestCase('PV5', 'PV5,Answer')]
    procedure ValueReadHasNoEdge(const pTag, pName: string);
    /// <summary>PC1 positive control: `N := Answer` is still a parenless CALL (bound, 1 call edge).</summary>
    [Test] procedure Pc1ParenlessCallKeepsEdge;
    /// <summary>PC2 positive control: the statement `Ping;` still calls TPvUser.Ping.</summary>
    [Test] procedure Pc2StatementCallKeepsEdge;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.WorkDir;

procedure TDLCrProcValueBindTest.RefAt(const pTag, pName, pKind: string; out pQName: string; out pEdges: Integer);
begin
  var Ln: Integer:= -1;
  for var I: Integer:= 0 to High(FLines) do
    if FLines[I].Contains('{ ' + pTag + ' }') then
    begin
      Ln:= I + 1;
      Break;
    end;
  Assert.IsTrue(Ln > 0, 'fixture tag not found: ' + pTag);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(s.qualified_name, '''') AS q, (SELECT COUNT(*) FROM call_edges ce WHERE ce.ref_id = r.id) AS e ' +
    'FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(Ln));
  if R.RowCount <> 1 then
  begin
    pQName:= '<' + IntToStr(R.RowCount) + ' ' + pKind + ' refs>';
    pEdges:= -1;
    Exit;
  end;
  pQName:= R.Cell(0, 'q');
  pEdges:= StrToInt(R.Cell(0, 'e'));
end;

procedure TDLCrProcValueBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('procvalue', ['procvalue\uPv.pas'], Src);
  FDb:= TPath.Combine(FWork, 'pv.sqlite');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
  FLines:= TFile.ReadAllLines(TPath.Combine(Src, 'uPv.pas'));
end;

procedure TDLCrProcValueBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrProcValueBindTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrProcValueBindTest.ValueReadBinds(const pTag, pName, pTarget: string);
begin
  var Q: string;
  var E: Integer;
  RefAt(pTag, pName, 'read', Q, E);
  Assert.AreEqual(pTarget, Q, False, pTag + ' the value read ' + pName + ' binds ' + pTarget);
end;

procedure TDLCrProcValueBindTest.ValueReadHasNoEdge(const pTag, pName: string);
begin
  var Q: string;
  var E: Integer;
  RefAt(pTag, pName, 'read', Q, E);
  Assert.AreEqual(0, E, pTag + ' NOEDGE: ' + E.ToString + ' edge(s)');
end;

procedure TDLCrProcValueBindTest.Pc1ParenlessCallKeepsEdge;
begin
  var Q: string;
  var E: Integer;
  RefAt('PC1', 'Answer', 'read', Q, E);
  Assert.IsTrue((Q = 'uPv.Answer') and (E = 1), 'bound to ''' + Q + ''', ' + E.ToString + ' edge(s)');
end;

procedure TDLCrProcValueBindTest.Pc2StatementCallKeepsEdge;
begin
  var Q: string;
  var E: Integer;
  RefAt('PC2', 'Ping', 'call', Q, E);
  Assert.IsTrue((Q = 'uPv.TPvUser.Ping') and (E = 1), 'bound to ''' + Q + ''', ' + E.ToString + ' edge(s)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrProcValueBindTest);

end.
