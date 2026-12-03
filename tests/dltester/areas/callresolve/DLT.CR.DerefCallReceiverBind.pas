unit DLT.CR.DerefCallReceiverBind;

/// <summary>A member read through a postfix dereference of a CALL or a HARD CAST receiver
/// (`F()^.M`, `G(1, 2)^.N`, `PRec(P)^.K`) is typed and bound; an untyped Pointer result stays unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_deref_call_receiver_bind.ps1 (6 checks -> 6 tests, same
/// expectations; sources in tests\callresolve\fixtures\derefcall). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_deref_call_receiver_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrDerefCallReceiverBindTest = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    function RefAt(const pMarker, pName: string): TDLSqlResult;
    function BoundTo(const pMarker, pName, pQn: string; out pDetail: string): Boolean;
  public
    /// <summary>Stages the fixture and indexes the project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>C1 F().L (implicit deref): bound to uD.TRec.L (positive control).</summary>
    [Test] procedure C1ImplicitDerefBinds;
    /// <summary>D1 F()^.M: bound to uD.TRec.M.</summary>
    [Test] procedure D1CallDerefBinds;
    /// <summary>D2 G(1, 2)^.N: bound to uD.TRec.N.</summary>
    [Test] procedure D2CallWithArgsDerefBinds;
    /// <summary>D3 PRec(P)^.K: bound to uD.TRec.K.</summary>
    [Test] procedure D3HardCastDerefBinds;
    /// <summary>N1 Q()^.M (Q: Pointer): stays unbound (negative control).</summary>
    [Test] procedure N1UntypedPointerStaysUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G1,
  DLT.WorkDir;

function TDLCrDerefCallReceiverBindTest.RefAt(const pMarker, pName: string): TDLSqlResult;
begin
  var Ln: Integer:= TG1.LineOfMarker(TPath.Combine(FSrc, 'uD.pas'), pMarker);
  Result:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.kind, r.symbol_id AS sid, s.qualified_name AS qn, r.receiver_type_text AS rt FROM refs r ' +
    'JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.name_text = ''' + pName + ''' AND r.start_line = ' + Ln.ToString + ' AND f.path LIKE ''%\uD.pas''');
end;

function TDLCrDerefCallReceiverBindTest.BoundTo(const pMarker, pName, pQn: string; out pDetail: string): Boolean;
begin
  var R: TDLSqlResult:= RefAt(pMarker, pName);
  Result:= False;
  pDetail:= 'rows=' + R.RowCount.ToString;
  for var I: Integer:= 0 to R.RowCount - 1 do
    if R.Cell(I, 'qn') = pQn then
      Result:= True;
end;

procedure TDLCrDerefCallReceiverBindTest.SetupFixture;
begin
  FWork:= TG1.StageFolder('derefcall', 'derefcall', FSrc);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TG1.IndexProject(TPath.Combine(FSrc, 'App.dpr'), FDb, FWork);
end;

procedure TDLCrDerefCallReceiverBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrDerefCallReceiverBindTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'no db: ' + FDb);
end;

procedure TDLCrDerefCallReceiverBindTest.C1ImplicitDerefBinds;
begin
  var D: string;
  Assert.IsTrue(BoundTo('C1', 'L', 'uD.TRec.L', D), D);
end;

procedure TDLCrDerefCallReceiverBindTest.D1CallDerefBinds;
begin
  var D: string;
  Assert.IsTrue(BoundTo('D1', 'M', 'uD.TRec.M', D), D);
end;

procedure TDLCrDerefCallReceiverBindTest.D2CallWithArgsDerefBinds;
begin
  var D: string;
  Assert.IsTrue(BoundTo('D2', 'N', 'uD.TRec.N', D), D);
end;

procedure TDLCrDerefCallReceiverBindTest.D3HardCastDerefBinds;
begin
  var D: string;
  Assert.IsTrue(BoundTo('D3', 'K', 'uD.TRec.K', D), D);
end;

procedure TDLCrDerefCallReceiverBindTest.N1UntypedPointerStaysUnbound;
begin
  var R: TDLSqlResult:= RefAt('N1', 'M');
  Assert.IsTrue(R.RowCount >= 1, 'positive control: the ref exists, rows=' + R.RowCount.ToString);
  for var I: Integer:= 0 to R.RowCount - 1 do
    Assert.AreEqual('', R.Cell(I, 'sid'), 'a ref of Q()^.M is bound');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrDerefCallReceiverBindTest);

end.
