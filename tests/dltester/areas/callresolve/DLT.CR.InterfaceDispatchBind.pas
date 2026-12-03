unit DLT.CR.InterfaceDispatchBind;

/// <summary>Interface-typed receivers (local, parameter, field, property, derived interface, method /
/// free-function result, `F()` result) bind certain to the interface method and never fan out to an
/// implementor; class-typed receivers bind the class method; a local shadowing a function wins.</summary>
/// <remarks>Twin of tests\callresolve\run_interface_dispatch_bind.ps1 (16 checks -> 16 tests, same
/// expectations; two implementors declare TransferFile so a name join cannot pass by accident).
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_interface_dispatch_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrInterfaceDispatchBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FSrc: string;
    FIndexExit: Integer;
    function LineOf(const pNeedle: string): Integer;
    procedure CheckSite(const pNeedle, pWant: string);
  public
    /// <summary>Stages and indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>IF1 local M: ICopy.</summary>
    [Test] procedure If1Local;
    /// <summary>IF2 param P: ICopy.</summary>
    [Test] procedure If2Param;
    /// <summary>IF3 field FCopy: ICopy.</summary>
    [Test] procedure If3Field;
    /// <summary>IF4 property Copy: ICopy.</summary>
    [Test] procedure If4Property;
    /// <summary>IF5 derived D: ICopy2.</summary>
    [Test] procedure If5Derived;
    /// <summary>IF6 method result GetCopy.</summary>
    [Test] procedure If6MethodResult;
    /// <summary>IF7 free result MakeCopy.</summary>
    [Test] procedure If7FreeResult;
    /// <summary>IF8 free result MakeCopy().</summary>
    [Test] procedure If8FreeResultParens;
    /// <summary>NOFAN no interface-typed site binds an implementor.</summary>
    [Test] procedure NoFanOut;
    /// <summary>CLS1 class local C: TImplCopy.</summary>
    [Test] procedure Cls1ClassLocal;
    /// <summary>CLS2 descendant S: TSubCopy.</summary>
    [Test] procedure Cls2Descendant;
    /// <summary>CLS3 class result MakeImpl.</summary>
    [Test] procedure Cls3ClassResult;
    /// <summary>CLS4 class method result GetImpl.</summary>
    [Test] procedure Cls4ClassMethodResult;
    /// <summary>SHADOW local MakeCopy: TOtherCopy.</summary>
    [Test] procedure ShadowLocalWins;
    /// <summary>find-callers TransferFile lists all 13 sites.</summary>
    [Test] procedure FindCallersListsAllSites;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.CR.G1,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

const
  IFACE = 'uIfaceCopy.ICopy.TransferFile';
  IMPL = 'uIfaceCopy.TImplCopy.TransferFile';
  OTHER = 'uIfaceCopy.TOtherCopy.TransferFile';
  SITE_COUNT = 13; // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1a: the runner's expected caller count

function TDLCrInterfaceDispatchBindTest.LineOf(const pNeedle: string): Integer;
begin
  Result:= TG1.LineOfTrimmed(TPath.Combine(FSrc, 'uIfaceUser.pas'), pNeedle);
  Assert.IsTrue(Result <> -1, 'fixture line not found: ' + pNeedle);
end;

procedure TDLCrInterfaceDispatchBindTest.CheckSite(const pNeedle, pWant: string);
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(t.qualified_name, '''') AS q, COALESCE(e.confidence, '''') AS c, COALESCE(s.qualified_name, '''') AS bound ' +
    'FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols t ON t.id = e.target_symbol_id ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''call'' AND r.name_text = ''TransferFile'' AND r.start_line = ' +
    LineOf(pNeedle).ToString);
  Assert.IsTrue(R.RowCount = 1, '<' + R.RowCount.ToString + ' call refs>');
  Assert.IsTrue((R.Cell(0, 'q') = pWant) and (R.Cell(0, 'c') = 'certain') and (R.Cell(0, 'bound') = pWant),
    'edge=' + R.Cell(0, 'q') + ' conf=' + R.Cell(0, 'c') + ' bound=' + R.Cell(0, 'bound'));
end;

procedure TDLCrInterfaceDispatchBindTest.SetupFixture;
begin
  FWork:= TG1.StageFolder('ifacebind', 'ifacedispatch', FSrc);
  FDb:= TPath.Combine(FWork, 'ifacedispatch.sqlite');
  FIndexExit:= TCR.Index(FSrc, FDb, FWork).ExitCode;
end;

procedure TDLCrInterfaceDispatchBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrInterfaceDispatchBindTest.IndexExitsZero;
begin
  Assert.IsTrue(FIndexExit = 0, 'exit ' + FIndexExit.ToString);
end;

procedure TDLCrInterfaceDispatchBindTest.If1Local;
begin
  CheckSite('M.TransferFile(''local'');', IFACE);
end;

procedure TDLCrInterfaceDispatchBindTest.If2Param;
begin
  CheckSite('P.TransferFile(''param'');', IFACE);
end;

procedure TDLCrInterfaceDispatchBindTest.If3Field;
begin
  CheckSite('FCopy.TransferFile(''field'');', IFACE);
end;

procedure TDLCrInterfaceDispatchBindTest.If4Property;
begin
  CheckSite('Copy.TransferFile(''prop'');', IFACE);
end;

procedure TDLCrInterfaceDispatchBindTest.If5Derived;
begin
  CheckSite('D.TransferFile(''derived'');', IFACE);
end;

procedure TDLCrInterfaceDispatchBindTest.If6MethodResult;
begin
  CheckSite('GetCopy.TransferFile(''method'');', IFACE);
end;

procedure TDLCrInterfaceDispatchBindTest.If7FreeResult;
begin
  CheckSite('MakeCopy.TransferFile(''free'');', IFACE);
end;

procedure TDLCrInterfaceDispatchBindTest.If8FreeResultParens;
begin
  CheckSite('MakeCopy().TransferFile(''parens'');', IFACE);
end;

procedure TDLCrInterfaceDispatchBindTest.NoFanOut;
begin
  var Lines: string:= '';
  for var N: string in ['M.TransferFile(''local'');', 'P.TransferFile(''param'');', 'FCopy.TransferFile(''field'');',
    'Copy.TransferFile(''prop'');', 'D.TransferFile(''derived'');', 'GetCopy.TransferFile(''method'');',
    'MakeCopy.TransferFile(''free'');', 'MakeCopy().TransferFile(''parens'');'] do
    Lines:= Lines + (if Lines = '' then '' else ',') + LineOf(N).ToString;
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COUNT(*) AS n FROM refs r JOIN call_edges e ON e.ref_id = r.id JOIN symbols t ON t.id = e.target_symbol_id ' +
    'WHERE r.name_text = ''TransferFile'' AND r.start_line IN (' + Lines + ') AND t.qualified_name IN (''' + IMPL + ''', ''' + OTHER + ''')');
  Assert.AreEqual('0', R.Cell(0, 'n'), 'implementor edges');
end;

procedure TDLCrInterfaceDispatchBindTest.Cls1ClassLocal;
begin
  CheckSite('C.TransferFile(''class'');', IMPL);
end;

procedure TDLCrInterfaceDispatchBindTest.Cls2Descendant;
begin
  CheckSite('S.TransferFile(''subclass'');', IMPL);
end;

procedure TDLCrInterfaceDispatchBindTest.Cls3ClassResult;
begin
  CheckSite('MakeImpl.TransferFile(''implresult'');', IMPL);
end;

procedure TDLCrInterfaceDispatchBindTest.Cls4ClassMethodResult;
begin
  CheckSite('GetImpl.TransferFile(''implmethod'');', IMPL);
end;

procedure TDLCrInterfaceDispatchBindTest.ShadowLocalWins;
begin
  CheckSite('MakeCopy.TransferFile(''shadow'');', OTHER);
end;

procedure TDLCrInterfaceDispatchBindTest.FindCallersListsAllSites;
begin
  var Out_: string:= TDLEngine.Run(['query', 'find-callers', '--name', 'TransferFile', '--db', FDb], FWork).StdOut;
  var M: TMatch:= TRegEx.Match(Out_, '(\d+) caller\(s\)');
  Assert.IsTrue(M.Success and (StrToInt(M.Groups[1].Value) = SITE_COUNT), M.Value);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrInterfaceDispatchBindTest);

end.
