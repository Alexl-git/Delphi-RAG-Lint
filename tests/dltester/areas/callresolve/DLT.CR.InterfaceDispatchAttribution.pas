unit DLT.CR.InterfaceDispatchAttribution;

/// <summary>An INTERFACE-dispatched call (`M: ICopy; M.TransferFile(..)`) is attributed to the interface
/// method only (certain, refs.symbol_id set), never fanned out to implementors; implementors are a
/// dispatch_edges query; a class-typed site binds the class method (positive control).</summary>
/// <remarks>Twin of tests\callresolve\run_interface_dispatch_attribution.ps1 (18 checks -> 18 tests, same
/// expectations: 3 setup checks, A1 and A2 for each of the six interface-shaped sites, A1 no-fan-out,
/// A3, A4). Sources in tests\callresolve\fixtures\ifaceattr. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_interface_dispatch_attribution.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrInterfaceDispatchAttributionTest = class
  strict private
    FWork: string;
    FDb: string;
    FRows: TDLSqlResult;
    FIntf: TArray<Integer>;
    FCls: TArray<Integer>;
    procedure CheckA1(pIdx: Integer);
    procedure CheckA2(pIdx: Integer);
  public
    /// <summary>Stages and indexes the project, reads the seven TransferFile sites.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V index built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>V the seven sites were read.</summary>
    [Test] procedure SevenSitesRead;
    /// <summary>V six interface-shaped sites.</summary>
    [Test] procedure SixInterfaceSites;
    /// <summary>A1 local M -> certain ICopy.TransferFile, symbol_id set.</summary>
    [Test] procedure A1Local;
    /// <summary>A2 local M derives dispatch interface.</summary>
    [Test] procedure A2Local;
    /// <summary>A1 parameter AM.</summary>
    [Test] procedure A1Param;
    /// <summary>A2 parameter AM.</summary>
    [Test] procedure A2Param;
    /// <summary>A1 field FCopy.</summary>
    [Test] procedure A1Field;
    /// <summary>A2 field FCopy.</summary>
    [Test] procedure A2Field;
    /// <summary>A1 field of a derived interface (ISub).</summary>
    [Test] procedure A1DerivedInterfaceField;
    /// <summary>A2 field of a derived interface (ISub).</summary>
    [Test] procedure A2DerivedInterfaceField;
    /// <summary>A1 parenless function result (Get).</summary>
    [Test] procedure A1FunctionResult;
    /// <summary>A2 parenless function result (Get).</summary>
    [Test] procedure A2FunctionResult;
    /// <summary>A1 `with M do` over an interface local.</summary>
    [Test] procedure A1WithStatement;
    /// <summary>A2 `with M do` over an interface local.</summary>
    [Test] procedure A2WithStatement;
    /// <summary>A1 no interface-shaped site has an edge to an implementor.</summary>
    [Test] procedure A1NoEdgeToImplementors;
    /// <summary>A3 implementors are a dispatch_edges query: TAlpha + TBeta, implements.</summary>
    [Test] procedure A3ImplementorsAreAQuery;
    /// <summary>A4 POSITIVE CONTROL A.TransferFile (A: TAlpha) -> certain TAlpha.TransferFile, dispatch class.</summary>
    [Test] procedure A4ClassSiteControl;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G1,
  DLT.WorkDir;

procedure TDLCrInterfaceDispatchAttributionTest.SetupFixture;
begin
  var Src: string;
  FWork:= TG1.StageFolder('ifaceattr', 'ifaceattr', Src);
  FDb:= TPath.Combine(FWork, 'rb5.sqlite');
  TG1.IndexProject(TPath.Combine(Src, 'RB5.dpr'), FDb, FWork);
  FRows:= TCR.Sql(FDb, FWork,
    'SELECT r.start_line AS ln, coalesce(r.receiver_text,'''') AS rcv, coalesce(e.confidence,'''') AS conf, ' +
    'coalesce(s.qualified_name,'''') AS tgt, CASE WHEN r.symbol_id = e.target_symbol_id THEN 1 ELSE 0 END AS sid, ' +
    'coalesce(p.kind,'''') AS pk FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = e.target_symbol_id LEFT JOIN symbols p ON p.id = s.parent_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''TransferFile'' ORDER BY r.start_line');
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if FRows.Cell(I, 'rcv') = 'A' then
      FCls:= FCls + [I]
    else
      FIntf:= FIntf + [I];
end;

procedure TDLCrInterfaceDispatchAttributionTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrInterfaceDispatchAttributionTest.CheckA1(pIdx: Integer);
begin
  Assert.IsTrue(pIdx <= High(FIntf), 'site ' + pIdx.ToString + ' missing');
  var I: Integer:= FIntf[pIdx];  // dl:ok index-possibly-out-of-range@3245 -- REVIEWED 2026-12-03 DTEST1a-3: index comes from a fixture table of known size; a miss fails the test
  Assert.IsTrue((FRows.Cell(I, 'conf') = 'certain') and (FRows.Cell(I, 'tgt') = 'uRB5.ICopy.TransferFile') and (FRows.Cell(I, 'sid') = '1'),
    'got ' + FRows.Cell(I, 'conf') + ' ' + FRows.Cell(I, 'tgt') + ' sid=' + FRows.Cell(I, 'sid'));
end;

procedure TDLCrInterfaceDispatchAttributionTest.CheckA2(pIdx: Integer);
begin
  Assert.IsTrue(pIdx <= High(FIntf), 'site ' + pIdx.ToString + ' missing');
  Assert.AreEqual('interface', FRows.Cell(FIntf[pIdx], 'pk'), 'derived dispatch kind');  // dl:ok index-possibly-out-of-range@0f27 -- REVIEWED 2026-12-03 DTEST1a-3: index comes from a fixture table of known size; a miss fails the test
end;

procedure TDLCrInterfaceDispatchAttributionTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'no db: ' + FDb);
end;

procedure TDLCrInterfaceDispatchAttributionTest.SevenSitesRead;
begin
  Assert.IsTrue(FRows.RowCount = 7, 'rows=' + FRows.RowCount.ToString);  // dl:ok magic-literal@5cca -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrInterfaceDispatchAttributionTest.SixInterfaceSites;
begin
  Assert.IsTrue(Length(FIntf) = 6, 'interface-shaped sites=' + Length(FIntf).ToString);  // dl:ok magic-literal@d7b2 -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrInterfaceDispatchAttributionTest.A1Local;
begin
  CheckA1(0);
end;

procedure TDLCrInterfaceDispatchAttributionTest.A2Local;
begin
  CheckA2(0);
end;

procedure TDLCrInterfaceDispatchAttributionTest.A1Param;
begin
  CheckA1(1);
end;

procedure TDLCrInterfaceDispatchAttributionTest.A2Param;
begin
  CheckA2(1);
end;

procedure TDLCrInterfaceDispatchAttributionTest.A1Field;
begin
  CheckA1(2);
end;

procedure TDLCrInterfaceDispatchAttributionTest.A2Field;
begin
  CheckA2(2);
end;

procedure TDLCrInterfaceDispatchAttributionTest.A1DerivedInterfaceField;
begin
  CheckA1(3);  // dl:ok magic-literal@f01a -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrInterfaceDispatchAttributionTest.A2DerivedInterfaceField;
begin
  CheckA2(3);  // dl:ok magic-literal@22ee -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrInterfaceDispatchAttributionTest.A1FunctionResult;
begin
  CheckA1(4);  // dl:ok magic-literal@05d3 -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrInterfaceDispatchAttributionTest.A2FunctionResult;
begin
  CheckA2(4);  // dl:ok magic-literal@b3c7 -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrInterfaceDispatchAttributionTest.A1WithStatement;
begin
  CheckA1(5);  // dl:ok magic-literal@62f5 -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrInterfaceDispatchAttributionTest.A2WithStatement;
begin
  CheckA2(5);  // dl:ok magic-literal@4836 -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrInterfaceDispatchAttributionTest.A1NoEdgeToImplementors;
begin
  for var I: Integer in FIntf do
    Assert.IsFalse(FRows.Cell(I, 'tgt').Contains('TAlpha') or FRows.Cell(I, 'tgt').Contains('TBeta'), 'fan-out: ' + FRows.Cell(I, 'tgt'));
end;

procedure TDLCrInterfaceDispatchAttributionTest.A3ImplementorsAreAQuery;
begin
  var D: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT i.qualified_name AS q, d.kind AS k FROM dispatch_edges d JOIN symbols b ON b.id = d.base_symbol_id ' +
    'JOIN symbols i ON i.id = d.impl_symbol_id WHERE b.qualified_name = ''uRB5.ICopy.TransferFile'' ORDER BY 1');
  var S: string:= '';
  for var I: Integer:= 0 to D.RowCount - 1 do
    S:= S + (if I = 0 then '' else ',') + D.Cell(I, 'q') + '/' + D.Cell(I, 'k');
  Assert.AreEqual('uRB5.TAlpha.TransferFile/implements,uRB5.TBeta.TransferFile/implements', S);
end;

procedure TDLCrInterfaceDispatchAttributionTest.A4ClassSiteControl;
begin
  Assert.IsTrue(Length(FCls) >= 1, 'no class-typed site');
  var I: Integer:= FCls[0];
  Assert.IsTrue((FRows.Cell(I, 'conf') = 'certain') and (FRows.Cell(I, 'tgt') = 'uRB5.TAlpha.TransferFile') and (FRows.Cell(I, 'pk') <> 'interface'),
    'got ' + FRows.Cell(I, 'conf') + ' ' + FRows.Cell(I, 'tgt') + ' parent=' + FRows.Cell(I, 'pk'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrInterfaceDispatchAttributionTest);

end.
