unit DLT.CR.ResultReceiverBind;

/// <summary>`Result` as a receiver binds to the function's return type (member access, write /
/// read mode, call edge), not inside anonymous functions of another type, with inline-var
/// shadowing and address-of procedure values producing no call edge.</summary>
/// <remarks>Twin of tests\callresolve\run_result_receiver_bind.ps1 (18 checks -> 18 tests, same
/// expectations; fixture fixtures\resultrecv\uResRecv.pas). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_result_receiver_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrResultReceiverBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FSrc: string;
    FIndexExit: Integer;
    function At(const pMarker, pKind, pName: string): TDLSqlResult;
    function EdgesAt(const pMarker, pName: string): TDLSqlResult;
    function CountSq(const pRes: TDLSqlResult; const pSq, pMode: string): Integer;
    function Show(const pRes: TDLSqlResult): string;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>POS-WRITE: Result.Streaming := binds TJob.Streaming, mode write.</summary>
    [Test] procedure PosWrite;
    /// <summary>POS-READ: if Result.Streaming binds TJob.Streaming, mode read.</summary>
    [Test] procedure PosRead;
    /// <summary>POS-CALL: Result.Start() has a call edge to TJob.Start.</summary>
    [Test] procedure PosCall;
    /// <summary>NEG-LOCAL: a local Result: TOtherJob binds TOtherJob.Streaming, never TJob's.</summary>
    [Test] procedure NegLocal;
    /// <summary>NEG-ANON: Result inside an anonymous function never binds TJob.Streaming.</summary>
    [Test] procedure NegAnon;
    /// <summary>POS-AFTER-ANON: Result after the anonymous method closes still binds TJob.Streaming.</summary>
    [Test] procedure PosAfterAnon;
    /// <summary>RCV-DUP-FIRST: J (first inline var, TJob) binds TJob.Streaming.</summary>
    [Test] procedure RcvDupFirst;
    /// <summary>RCV-DUP-SECOND: J (second inline var, TOtherJob) binds TOtherJob.Streaming.</summary>
    [Test] procedure RcvDupSecond;
    /// <summary>RCV-LATE: GPeer before the inline GPeer is declared never binds TOtherJob.Streaming.</summary>
    [Test] procedure RcvLate;
    /// <summary>RCV-INNER-LATE: the inline GPeer: TOtherJob binds TOtherJob.Streaming.</summary>
    [Test] procedure RcvInnerLate;
    /// <summary>PV-ANON-CALL: Result := GetNum inside an anonymous function (Integer) is a call edge to GetNum.</summary>
    [Test] procedure PvAnonCall;
    /// <summary>PV-OUTER-ADDR: Result := GetNum in a function returning TNumFn is no call edge (since 1.68 EXT168-GH24ADDR: one 'address' edge to GetNum).</summary>
    [Test] procedure PvOuterAddr;
    /// <summary>POS-ANON-SAME: Result inside an anonymous function, TJob in a TJob function, binds TJob.Streaming.</summary>
    [Test] procedure PosAnonSame;
    /// <summary>PV-ANON-SAME-ADDR: Result := GetNum inside an anonymous function, TNumFn: no call edge (one 'address' edge, 1.68).</summary>
    [Test] procedure PvAnonSameAddr;
    /// <summary>QUAL-POS-ANON: uResRecv.TJob in a TJob function binds TJob.Streaming.</summary>
    [Test] procedure QualPosAnon;
    /// <summary>QUAL-PV-ANON-ADDR: TNumFn in a uResRecv.TNumFn function is no call edge (one 'address' edge, 1.68).</summary>
    [Test] procedure QualPvAnonAddr;
    /// <summary>QUAL-NEG-ANON: uResRecv.TOtherJob in a TJob function never binds TJob.Streaming.</summary>
    [Test] procedure QualNegAnon;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G3Util,
  DLT.WorkDir;

const
  STREAMING = 'uResRecv.TJob.Streaming';
  OTHER_STREAMING = 'uResRecv.TOtherJob.Streaming';

procedure TDLCrResultReceiverBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('resultrecv', ['resultrecv\uResRecv.pas'], Src);
  FSrc:= TPath.Combine(Src, 'uResRecv.pas');
  FDb:= TPath.Combine(FWork, 'resultrecv.sqlite');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
end;

procedure TDLCrResultReceiverBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrResultReceiverBindTest.At(const pMarker, pKind, pName: string): TDLSqlResult;
begin
  Result:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id, coalesce(s.qualified_name, '''') AS sq, coalesce(ma.mode, '''') AS mode, coalesce(t.qualified_name, '''') AS tq FROM refs r ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN member_accesses ma ON ma.ref_id = r.id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'WHERE r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(TG3.LineOf(FSrc, '// ' + pMarker)));
end;

function TDLCrResultReceiverBindTest.EdgesAt(const pMarker, pName: string): TDLSqlResult;
begin
  Result:= TCR.Sql(FDb, FWork,
    'SELECT t.qualified_name AS tq, coalesce(ce.edge_kind, '''') AS ek FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
    'JOIN symbols t ON t.id = ce.target_symbol_id WHERE r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(TG3.LineOf(FSrc, '// ' + pMarker)));
end;

/// <summary>Edges of an EdgesAt result with this edge kind ('' = a CALL edge, 'address' = an address-taken routine, 1.68
/// EXT168-GH24ADDR) and, when pTq is not empty, this target.</summary>
function CountEdges(const pRes: TDLSqlResult; const pEk, pTq: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pRes.RowCount - 1 do
    if (pRes.Cell(I, 'ek') = pEk) and ((pTq = '') or (pRes.Cell(I, 'tq') = pTq)) then
      Inc(Result);
end;

/// <summary>The runner's address check: no CALL edge, exactly one 'address' edge to uResRecv.GetNum.</summary>
procedure AssertAddressOnly(const pRes: TDLSqlResult);
begin
  var Kinds: string:= '';
  for var I: Integer:= 0 to pRes.RowCount - 1 do
    Kinds:= Kinds + (if I > 0 then ',' else '') + pRes.Cell(I, 'ek');
  Assert.IsTrue((CountEdges(pRes, '', '') = 0) and (CountEdges(pRes, 'address', 'uResRecv.GetNum') = 1),
    'edges=' + IntToStr(pRes.RowCount) + ' kinds=' + Kinds);
end;

function TDLCrResultReceiverBindTest.CountSq(const pRes: TDLSqlResult; const pSq, pMode: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pRes.RowCount - 1 do
    if (pRes.Cell(I, 'sq') = pSq) and ((pMode = '') or (pRes.Cell(I, 'mode') = pMode)) then
      Inc(Result);
end;

function TDLCrResultReceiverBindTest.Show(const pRes: TDLSqlResult): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pRes.RowCount - 1 do
    Result:= Result + 'sq=' + pRes.Cell(I, 'sq') + ' mode=' + pRes.Cell(I, 'mode') + ' tq=' + pRes.Cell(I, 'tq') + '; ';
end;

procedure TDLCrResultReceiverBindTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrResultReceiverBindTest.PosWrite;
begin
  var R: TDLSqlResult:= At('POS-WRITE', 'member-access', 'Streaming');
  Assert.AreEqual(1, CountSq(R, STREAMING, 'write'), Show(R));
end;

procedure TDLCrResultReceiverBindTest.PosRead;
begin
  var R: TDLSqlResult:= At('POS-READ', 'member-access', 'Streaming');
  Assert.AreEqual(1, CountSq(R, STREAMING, 'read'), Show(R));
end;

procedure TDLCrResultReceiverBindTest.PosCall;
begin
  var R: TDLSqlResult:= At('POS-CALL', 'call', 'Start');
  Assert.AreEqual(1, TCR.CountEq(R, 'tq', 'uResRecv.TJob.Start'), Show(R));
end;

procedure TDLCrResultReceiverBindTest.NegLocal;
begin
  var R: TDLSqlResult:= At('NEG-LOCAL', 'member-access', 'Streaming');
  Assert.IsTrue((CountSq(R, OTHER_STREAMING, '') = 1) and (CountSq(R, STREAMING, '') = 0), Show(R));
end;

procedure TDLCrResultReceiverBindTest.NegAnon;
begin
  var R: TDLSqlResult:= At('NEG-ANON', 'member-access', 'Streaming');
  Assert.AreEqual(0, CountSq(R, STREAMING, ''), Show(R));
end;

procedure TDLCrResultReceiverBindTest.PosAfterAnon;
begin
  var R: TDLSqlResult:= At('POS-AFTER-ANON', 'member-access', 'Streaming');
  Assert.AreEqual(1, CountSq(R, STREAMING, 'write'), Show(R));
end;

procedure TDLCrResultReceiverBindTest.RcvDupFirst;
begin
  var R: TDLSqlResult:= At('RCV-DUP-FIRST', 'member-access', 'Streaming');
  Assert.AreEqual(1, CountSq(R, STREAMING, ''), Show(R));
end;

procedure TDLCrResultReceiverBindTest.RcvDupSecond;
begin
  var R: TDLSqlResult:= At('RCV-DUP-SECOND', 'member-access', 'Streaming');
  Assert.AreEqual(1, CountSq(R, OTHER_STREAMING, ''), Show(R));
end;

procedure TDLCrResultReceiverBindTest.RcvLate;
begin
  var R: TDLSqlResult:= At('RCV-LATE', 'member-access', 'Streaming');
  Assert.AreEqual(0, CountSq(R, OTHER_STREAMING, ''), Show(R));
end;

procedure TDLCrResultReceiverBindTest.RcvInnerLate;
begin
  var R: TDLSqlResult:= At('RCV-INNER-LATE', 'member-access', 'Streaming');
  Assert.AreEqual(1, CountSq(R, OTHER_STREAMING, ''), Show(R));
end;

procedure TDLCrResultReceiverBindTest.PvAnonCall;
begin
  var R: TDLSqlResult:= EdgesAt('PV-ANON-CALL', 'GetNum');
  Assert.AreEqual(1, CountEdges(R, '', 'uResRecv.GetNum'), 'edges=' + IntToStr(R.RowCount));
end;

procedure TDLCrResultReceiverBindTest.PvOuterAddr;
begin
  AssertAddressOnly(EdgesAt('PV-OUTER-ADDR', 'GetNum'));
end;

procedure TDLCrResultReceiverBindTest.PosAnonSame;
begin
  var R: TDLSqlResult:= At('POS-ANON-SAME', 'member-access', 'Streaming');
  Assert.AreEqual(1, CountSq(R, STREAMING, 'write'), Show(R));
end;

procedure TDLCrResultReceiverBindTest.PvAnonSameAddr;
begin
  AssertAddressOnly(EdgesAt('PV-ANON-SAME-ADDR', 'GetNum'));
end;

procedure TDLCrResultReceiverBindTest.QualPosAnon;
begin
  var R: TDLSqlResult:= At('QUAL-POS-ANON', 'member-access', 'Streaming');
  Assert.AreEqual(1, CountSq(R, STREAMING, 'write'), Show(R));
end;

procedure TDLCrResultReceiverBindTest.QualPvAnonAddr;
begin
  AssertAddressOnly(EdgesAt('QUAL-PV-ANON-ADDR', 'GetNum'));
end;

procedure TDLCrResultReceiverBindTest.QualNegAnon;
begin
  var R: TDLSqlResult:= At('QUAL-NEG-ANON', 'member-access', 'Streaming');
  Assert.AreEqual(0, CountSq(R, STREAMING, ''), Show(R));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrResultReceiverBindTest);

end.
