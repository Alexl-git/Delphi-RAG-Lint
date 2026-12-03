unit DLT.CR.InterfaceDispatchGeneric;

/// <summary>Calls through a GENERIC interface (`IStore&lt;Integer&gt;`) bind to the interface method, the
/// implements edges pair each implementor of the generic interface without leaking to an unrelated
/// store, and same-arity overloads pair by parameter types.</summary>
/// <remarks>Twin of tests\callresolve\run_interface_dispatch_generic.ps1 (18 checks -> 18 tests, same
/// expectations). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_interface_dispatch_generic.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrInterfaceDispatchGenericTest = class
  strict private
    FWork: string;
    FDb: string;
    FSrc: string;
    FIndexExit: Integer;
    FBase: TDLSqlResult;
    FOvl: TDLSqlResult;
    procedure CheckBind(const pName, pNeedle, pWant: string);
    function ImplsOf(const pBase: string): TDLSqlResult;
    procedure CheckImpl(const pMethod, pClass: string);
    procedure CheckNoLeak(const pMethod: string);
    procedure CheckOverload(pIdx: Integer);
  public
    /// <summary>Stages and indexes the fixture; reads the IReader overload signatures.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>BIND1 local L: IStore&lt;Integer&gt;.</summary>
    [Test] procedure Bind1Local;
    /// <summary>BIND2 param P: IStore&lt;Integer&gt;.</summary>
    [Test] procedure Bind2Param;
    /// <summary>BIND3 field FStore: IStore&lt;string&gt;.</summary>
    [Test] procedure Bind3Field;
    /// <summary>BIND4 param P.Put.</summary>
    [Test] procedure Bind4ParamPut;
    /// <summary>BIND5 control O: IOther.</summary>
    [Test] procedure Bind5Control;
    /// <summary>IMPL IStore.Get -> TIntStore.Get implements certain.</summary>
    [Test] procedure ImplGetIntStore;
    /// <summary>IMPL IStore.Get -> TListStore.Get implements certain.</summary>
    [Test] procedure ImplGetListStore;
    /// <summary>NOLEAK IStore.Get has no edge to TOtherStore.</summary>
    [Test] procedure NoLeakGet;
    /// <summary>IMPL IStore.Put -> TIntStore.Put implements certain.</summary>
    [Test] procedure ImplPutIntStore;
    /// <summary>IMPL IStore.Put -> TListStore.Put implements certain.</summary>
    [Test] procedure ImplPutListStore;
    /// <summary>NOLEAK IStore.Put has no edge to TOtherStore.</summary>
    [Test] procedure NoLeakPut;
    /// <summary>CTRL IOther.Get -> TOtherStore.Get only, certain.</summary>
    [Test] procedure ControlOtherStoreOnly;
    /// <summary>OVL fixture has 4 IReader overloads.</summary>
    [Test] procedure FourReaderOverloads;
    /// <summary>OVL1 IReader overload 1 -> one certain edge, same types.</summary>
    [Test] procedure Overload1;
    /// <summary>OVL2 IReader overload 2 -> one certain edge, same types.</summary>
    [Test] procedure Overload2;
    /// <summary>OVL3 IReader overload 3 -> one certain edge, same types.</summary>
    [Test] procedure Overload3;
    /// <summary>OVL4 IReader overload 4 -> one certain edge, same types.</summary>
    [Test] procedure Overload4;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G1,
  DLT.WorkDir;

procedure TDLCrInterfaceDispatchGenericTest.CheckBind(const pName, pNeedle, pWant: string);
begin
  var Ln: Integer:= TG1.LineOfTrimmed(TPath.Combine(FSrc, 'uGenUser.pas'), pNeedle);
  Assert.IsTrue(Ln <> -1, 'fixture line not found: ' + pNeedle);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(t.qualified_name, '''') AS q, COALESCE(e.confidence, '''') AS c FROM refs r ' +
    'LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols t ON t.id = e.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + Ln.ToString);
  Assert.IsTrue(R.RowCount = 1, '<' + R.RowCount.ToString + ' call refs>');
  Assert.IsTrue((R.Cell(0, 'q') = pWant) and (R.Cell(0, 'c') = 'certain'), 'edge=' + R.Cell(0, 'q') + ' conf=' + R.Cell(0, 'c'));
end;

function TDLCrInterfaceDispatchGenericTest.ImplsOf(const pBase: string): TDLSqlResult;
begin
  Result:= TCR.Sql(FDb, FWork,
    'SELECT i.qualified_name AS impl, d.kind AS k, d.confidence AS c FROM dispatch_edges d ' +
    'JOIN symbols b ON b.id = d.base_symbol_id JOIN symbols i ON i.id = d.impl_symbol_id ' +
    'WHERE b.qualified_name = ''' + pBase + ''' ORDER BY i.qualified_name');
end;

procedure TDLCrInterfaceDispatchGenericTest.CheckImpl(const pMethod, pClass: string);
begin
  var R: TDLSqlResult:= ImplsOf('uGenStore.IStore.' + pMethod);
  var Hit: Integer:= 0;
  for var I: Integer:= 0 to R.RowCount - 1 do
    if (R.Cell(I, 'impl') = 'uGenStore.' + pClass + '.' + pMethod) and (R.Cell(I, 'k') = 'implements') and (R.Cell(I, 'c') = 'certain') then
      Inc(Hit);
  Assert.IsTrue(Hit = 1, 'hits=' + Hit.ToString);
end;

procedure TDLCrInterfaceDispatchGenericTest.CheckNoLeak(const pMethod: string);
begin
  var R: TDLSqlResult:= ImplsOf('uGenStore.IStore.' + pMethod);
  for var I: Integer:= 0 to R.RowCount - 1 do
    Assert.IsFalse(R.Cell(I, 'impl').StartsWith('uGenStore.TOtherStore.'), 'leak: ' + R.Cell(I, 'impl'));
end;

procedure TDLCrInterfaceDispatchGenericTest.CheckOverload(pIdx: Integer);
begin
  Assert.IsTrue(pIdx < FBase.RowCount, 'overload ' + pIdx.ToString + ' missing');
  var Sig: string:= FBase.Cell(pIdx, 'bs');
  var Mine: Integer:= 0;
  var Same: Integer:= 0;
  for var I: Integer:= 0 to FOvl.RowCount - 1 do
    if FOvl.Cell(I, 'bs') = Sig then
    begin
      Inc(Mine);
      if (StringReplace(FOvl.Cell(I, 'isig'), ' ', '', [rfReplaceAll]) = StringReplace(Sig, ' ', '', [rfReplaceAll])) and (FOvl.Cell(I, 'c') = 'certain') then
        Inc(Same);
    end;
  Assert.IsTrue((Mine = 1) and (Same = 1), 'edges=' + Mine.ToString + ' same-signature certain=' + Same.ToString);
end;

procedure TDLCrInterfaceDispatchGenericTest.SetupFixture;
begin
  FWork:= TG1.StageFolder('ifacegeneric', 'ifacedispatch-generic', FSrc);
  FDb:= TPath.Combine(FWork, 'ifacedispatch-generic.sqlite');
  FIndexExit:= TCR.Index(FSrc, FDb, FWork).ExitCode;
  FOvl:= TCR.Sql(FDb, FWork,
    'SELECT b.signature AS bs, i.signature AS isig, d.confidence AS c FROM dispatch_edges d ' +
    'JOIN symbols b ON b.id = d.base_symbol_id JOIN symbols bp ON bp.id = b.parent_id AND bp.name = ''IReader'' ' +
    'JOIN symbols i ON i.id = d.impl_symbol_id');
  FBase:= TCR.Sql(FDb, FWork,
    'SELECT b.name AS n, b.signature AS bs FROM symbols b JOIN symbols bp ON bp.id = b.parent_id AND bp.name = ''IReader'' ' +
    'WHERE b.kind = ''method'' ORDER BY b.id');
end;

procedure TDLCrInterfaceDispatchGenericTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrInterfaceDispatchGenericTest.IndexExitsZero;
begin
  Assert.IsTrue(FIndexExit = 0, 'exit ' + FIndexExit.ToString);
end;

procedure TDLCrInterfaceDispatchGenericTest.Bind1Local;
begin
  CheckBind('Get', 'N:= L.Get(1);', 'uGenStore.IStore.Get');
end;

procedure TDLCrInterfaceDispatchGenericTest.Bind2Param;
begin
  CheckBind('Get', 'N:= P.Get(2);', 'uGenStore.IStore.Get');
end;

procedure TDLCrInterfaceDispatchGenericTest.Bind3Field;
begin
  CheckBind('Put', 'FStore.Put(''field'');', 'uGenStore.IStore.Put');
end;

procedure TDLCrInterfaceDispatchGenericTest.Bind4ParamPut;
begin
  CheckBind('Put', 'P.Put(N);', 'uGenStore.IStore.Put');
end;

procedure TDLCrInterfaceDispatchGenericTest.Bind5Control;
begin
  CheckBind('Get', 'N:= O.Get(3);', 'uGenStore.IOther.Get');
end;

procedure TDLCrInterfaceDispatchGenericTest.ImplGetIntStore;
begin
  CheckImpl('Get', 'TIntStore');
end;

procedure TDLCrInterfaceDispatchGenericTest.ImplGetListStore;
begin
  CheckImpl('Get', 'TListStore');
end;

procedure TDLCrInterfaceDispatchGenericTest.NoLeakGet;
begin
  CheckNoLeak('Get');
end;

procedure TDLCrInterfaceDispatchGenericTest.ImplPutIntStore;
begin
  CheckImpl('Put', 'TIntStore');
end;

procedure TDLCrInterfaceDispatchGenericTest.ImplPutListStore;
begin
  CheckImpl('Put', 'TListStore');
end;

procedure TDLCrInterfaceDispatchGenericTest.NoLeakPut;
begin
  CheckNoLeak('Put');
end;

procedure TDLCrInterfaceDispatchGenericTest.ControlOtherStoreOnly;
begin
  var R: TDLSqlResult:= ImplsOf('uGenStore.IOther.Get');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'impl') = 'uGenStore.TOtherStore.Get') and (R.Cell(0, 'c') = 'certain'), 'rows=' + R.RowCount.ToString);
end;

procedure TDLCrInterfaceDispatchGenericTest.FourReaderOverloads;
begin
  Assert.IsTrue(FBase.RowCount = 4, 'n=' + FBase.RowCount.ToString);  // dl:ok magic-literal@d01c -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrInterfaceDispatchGenericTest.Overload1;
begin
  CheckOverload(0);
end;

procedure TDLCrInterfaceDispatchGenericTest.Overload2;
begin
  CheckOverload(1);
end;

procedure TDLCrInterfaceDispatchGenericTest.Overload3;
begin
  CheckOverload(2);
end;

procedure TDLCrInterfaceDispatchGenericTest.Overload4;
begin
  CheckOverload(3);  // dl:ok magic-literal@fd7e -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrInterfaceDispatchGenericTest);

end.
