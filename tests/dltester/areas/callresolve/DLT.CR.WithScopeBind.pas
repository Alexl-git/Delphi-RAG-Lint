unit DLT.CR.WithScopeBind;

/// <summary>D14: a `with` member WINS over the ordinary scope (the innermost target, last-listed entity
/// first); undecidable with targets bind nothing; a bare own-class property / field read binds (D16a,
/// DEC-19); `Self.X` names the class member; the calls-stage log prints the with-scope and member-reads
/// counters.</summary>
/// <remarks>Twin of tests\callresolve\run_with_scope_bind.ps1. The old runner has 18 Check lines executing
/// 26 times (2 controls, 5 with-member cases, 8 single checks, 2 ordering, 2 enum, 3 undecidable, 3 own-class,
/// 3 Self, 2 log); this twin makes 26 tests, one per executed check (26 checks -> 26 tests). Fixtures\withscope.
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_with_scope_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrWithScopeBindTest = class
  strict private
    type
      TRow = record
        Kind, Sq, Sk, Tq, Conf, Rtq, Mode, Aq: string;
      end;
    var
      FWork: string;
      FDb: string;
      FUse: TArray<string>;
      FLog: string;
    function LineOf(const pMarker: string): Integer;
    function RefsAt(const pMarker, pName: string): TArray<TRow>;
    function EdgeCount(const pRows: TArray<TRow>): Integer;
    function BoundCount(const pRows: TArray<TRow>): Integer;
    function Show(const pRows: TArray<TRow>): string;
  public
    /// <summary>Indexes the fixture once and keeps the index log.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>CTRL-OUTSIDE bare Execute outside a with binds TWsHost.Execute.</summary>
    [Test] procedure CtrlOutsideBindsHost;
    /// <summary>CTRL-ENUM bare Kind outside a with binds the enum value TWsMode.Kind.</summary>
    [Test] procedure CtrlEnumBindsEnumValue;
    /// <summary>D14: the bare call binds the with member (certain edge, receiver type).</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name.</param>
    /// <param name="pTarget">Expected edge target.</param>
    /// <param name="pReceiver">Expected receiver type.</param>
    [Test]
    [TestCase('W-CALL-OBJ', 'W-CALL-OBJ,Execute,uWsLib.TWsObj.Execute,uWsLib.TWsObj')]
    [TestCase('W-CALL-REC', 'W-CALL-REC,Reset,uWsLib.TWsRec.Reset,uWsLib.TWsRec')]
    [TestCase('W-NESTED', 'W-NESTED,Execute,uWsLib.TWsOther.Execute,uWsLib.TWsOther')]
    [TestCase('W-CREATE', 'W-CREATE,Execute,uWsLib.TWsObj.Execute,uWsLib.TWsObj')]
    [TestCase('W-INCOMPLETE-OWN', 'W-INCOMPLETE-OWN,Own,uWsLib.TWsDerived.Own,uWsLib.TWsDerived')]
    procedure BareCallBindsWithMember(const pMarker, pName, pTarget, pReceiver: string);
    /// <summary>W-RCV Inner.Ping: the receiver Inner is typed THROUGH the with target.</summary>
    [Test] procedure WRcvReceiverTypedThroughWith;
    /// <summary>W-PARENLESS N := Total inside with ARec is a parenless call to TWsRec.Total.</summary>
    [Test] procedure WParenlessCall;
    /// <summary>W-READ-FIELD N := Count inside with ARec binds the FIELD TWsRec.Count, mode read.</summary>
    [Test] procedure WReadField;
    /// <summary>W-PROP N := Size inside with AObj binds the PROPERTY TWsObj.Size, its getter recorded.</summary>
    [Test] procedure WProperty;
    /// <summary>W-ORDER with AObj, ARec: Count is ARec's field, not AObj's function.</summary>
    [Test] procedure WOrderLastListedFirst;
    /// <summary>W-ORDER2 with ARec, AObj: Count is AObj's function (a parenless call).</summary>
    [Test] procedure WOrderReversed;
    /// <summary>W-ENUM M := Kind inside with ARec binds TWsRec.Kind, NOT the enum value.</summary>
    [Test] procedure WEnumShadowedByMember;
    /// <summary>W-ENUM-UNDECIDED under an unresolvable target the enum value keeps its binding (documented residual).</summary>
    [Test] procedure WEnumUndecidedKeepsEnumValue;
    /// <summary>An undecidable with target binds NOTHING (no edge, no symbol_id).</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name.</param>
    [Test]
    [TestCase('W-UNKNOWN', 'W-UNKNOWN,Execute')]
    [TestCase('W-INCOMPLETE', 'W-INCOMPLETE,Execute')]
    [TestCase('W-FREE', 'W-FREE,Free')]
    procedure UndecidableStaysUnbound(const pMarker, pName: string);
    /// <summary>OWN-PROP N := TotalP binds TWsHost.TotalP, mode read, getter GetTotalP with a call edge.</summary>
    [Test] procedure OwnPropertyRead;
    /// <summary>OWN-FIELD a bare own-class FIELD read binds TWsHost.FCountH, mode read, no accessor (DEC-19).</summary>
    [Test] procedure OwnFieldRead;
    /// <summary>OWN-SHADOW a local named TotalP shadows the property: never bound to it.</summary>
    [Test] procedure OwnLocalShadowsProperty;
    /// <summary>Self.X binds the class member, mode read.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Member name.</param>
    /// <param name="pTarget">Expected qualified name.</param>
    [Test]
    [TestCase('SELF-FIELD', 'SELF-FIELD,FCountH,uWsUse.TWsHost.FCountH')]
    [TestCase('SELF-FIELD-LOCAL', 'SELF-FIELD-LOCAL,FCountH,uWsUse.TWsHost.FCountH')]
    [TestCase('SELF-PROP', 'SELF-PROP,TotalP,uWsUse.TWsHost.TotalP')]
    procedure SelfQualifiedMember(const pMarker, pName, pTarget: string);
    /// <summary>the `with-scope:` counters line is printed.</summary>
    [Test] procedure LogHasWithScopeLine;
    /// <summary>the `member-reads:` counters line is printed.</summary>
    [Test] procedure LogHasMemberReadsLine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Json,
  DLT.WorkDir;

function TDLCrWithScopeBindTest.LineOf(const pMarker: string): Integer;
begin
  Result:= -1;
  var Hits: Integer:= 0;
  for var I: Integer:= 0 to High(FUse) do
    if TRegEx.IsMatch(FUse[I], '// ' + TRegEx.Escape(pMarker) + '\s*$') then
    begin
      Inc(Hits);
      Result:= I + 1;
    end;
  if Hits <> 1 then
    raise EInvalidOpException.Create('marker ''' + pMarker + ''' found ' + IntToStr(Hits) + ' times in the fixture');
end;

function TDLCrWithScopeBindTest.RefsAt(const pMarker, pName: string): TArray<TRow>;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.kind, s.qualified_name AS sq, s.kind AS sk, t.qualified_name AS tq, ce.confidence AS conf, ' +
    'rt.qualified_name AS rtq, ma.mode AS mode, acc.qualified_name AS aq FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'LEFT JOIN symbols t ON t.id = ce.target_symbol_id LEFT JOIN symbols rt ON rt.id = ce.receiver_type_symbol_id ' +
    'LEFT JOIN member_accesses ma ON ma.ref_id = r.id LEFT JOIN symbols acc ON acc.id = ma.accessor_symbol_id ' +
    'WHERE f.path LIKE ''%uWsUse.pas'' AND r.start_line = ' + IntToStr(LineOf(pMarker)) + ' AND r.name_text = ''' + pName + '''');
  SetLength(Result, R.RowCount);
  for var I: Integer:= 0 to R.RowCount - 1 do
  begin
    Result[I].Kind:= R.Cell(I, 'kind');
    Result[I].Sq:= R.Cell(I, 'sq');
    Result[I].Sk:= R.Cell(I, 'sk');
    Result[I].Tq:= R.Cell(I, 'tq');
    Result[I].Conf:= R.Cell(I, 'conf');
    Result[I].Rtq:= R.Cell(I, 'rtq');
    Result[I].Mode:= R.Cell(I, 'mode');
    Result[I].Aq:= R.Cell(I, 'aq');
  end;
end;

function TDLCrWithScopeBindTest.EdgeCount(const pRows: TArray<TRow>): Integer;
begin
  Result:= 0;
  for var R: TRow in pRows do
    if R.Tq <> '' then
      Inc(Result);
end;

function TDLCrWithScopeBindTest.BoundCount(const pRows: TArray<TRow>): Integer;
begin
  Result:= 0;
  for var R: TRow in pRows do
    if (R.Tq <> '') or (R.Sq <> '') then
      Inc(Result);
end;

function TDLCrWithScopeBindTest.Show(const pRows: TArray<TRow>): string;
begin
  Result:= '';
  for var R: TRow in pRows do
    Result:= Result + R.Kind + ':sid=' + R.Sq + '/edge=' + R.Tq + '/' + R.Conf + '/rt=' + R.Rtq + '/ma=' + R.Mode + '; ';
end;

procedure TDLCrWithScopeBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('withscope', ['withscope\uWsLib.pas', 'withscope\uWsUse.pas'], Src);
  FDb:= TPath.Combine(FWork, 'withscope.sqlite');
  FLog:= TCR.Index(Src, FDb, FWork).Both;
  FUse:= TFile.ReadAllLines(TPath.Combine(Src, 'uWsUse.pas'));
end;

procedure TDLCrWithScopeBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrWithScopeBindTest.CtrlOutsideBindsHost;
begin
  var R: TArray<TRow>:= RefsAt('CTRL-OUTSIDE', 'Execute');
  var N: Integer:= 0;
  for var X: TRow in R do
    if X.Tq = 'uWsUse.TWsHost.Execute' then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.CtrlEnumBindsEnumValue;
begin
  var R: TArray<TRow>:= RefsAt('CTRL-ENUM', 'Kind');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Sk = 'enum_value') and X.Sq.EndsWith('TWsMode.Kind') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.BareCallBindsWithMember(const pMarker, pName, pTarget, pReceiver: string);
begin
  var R: TArray<TRow>:= RefsAt(pMarker, pName);
  var E: TRow;
  var N: Integer:= 0;
  for var X: TRow in R do
    if X.Tq <> '' then
    begin
      Inc(N);
      E:= X;
    end;
  Assert.IsTrue((N = 1) and (E.Tq = pTarget) and (E.Conf = 'certain') and (E.Rtq = pReceiver), Show(R));
end;

procedure TDLCrWithScopeBindTest.WRcvReceiverTypedThroughWith;
begin
  var R: TArray<TRow>:= RefsAt('W-RCV', 'Ping');
  var N: Integer:= 0;
  for var X: TRow in R do
    if X.Tq = 'uWsLib.TWsInner.Ping' then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.WParenlessCall;
begin
  var R: TArray<TRow>:= RefsAt('W-PARENLESS', 'Total');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Tq = 'uWsLib.TWsRec.Total') and (X.Conf = 'certain') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.WReadField;
begin
  var R: TArray<TRow>:= RefsAt('W-READ-FIELD', 'Count');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Sq = 'uWsLib.TWsRec.Count') and (X.Mode = 'read') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.WProperty;
begin
  var R: TArray<TRow>:= RefsAt('W-PROP', 'Size');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Sq = 'uWsLib.TWsObj.Size') and (X.Mode = 'read') and (X.Aq = 'uWsLib.TWsObj.GetSize') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.WOrderLastListedFirst;
begin
  var R: TArray<TRow>:= RefsAt('W-ORDER', 'Count');
  var N: Integer:= 0;
  for var X: TRow in R do
    if X.Sq = 'uWsLib.TWsRec.Count' then
      Inc(N);
  Assert.IsTrue((N = 1) and (EdgeCount(R) = 0), Show(R));
end;

procedure TDLCrWithScopeBindTest.WOrderReversed;
begin
  var R: TArray<TRow>:= RefsAt('W-ORDER2', 'Count');
  var N: Integer:= 0;
  for var X: TRow in R do
    if X.Tq = 'uWsLib.TWsObj.Count' then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.WEnumShadowedByMember;
begin
  var R: TArray<TRow>:= RefsAt('W-ENUM', 'Kind');
  var Member: Integer:= 0;
  var Enum: Integer:= 0;
  for var X: TRow in R do
  begin
    if X.Sq = 'uWsLib.TWsRec.Kind' then
      Inc(Member);
    if X.Sk = 'enum_value' then
      Inc(Enum);
  end;
  Assert.IsTrue((Member = 1) and (Enum = 0), Show(R));
end;

procedure TDLCrWithScopeBindTest.WEnumUndecidedKeepsEnumValue;
begin
  var R: TArray<TRow>:= RefsAt('W-ENUM-UNDECIDED', 'wmBeta');
  var N: Integer:= 0;
  for var X: TRow in R do
    if X.Sk = 'enum_value' then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.UndecidableStaysUnbound(const pMarker, pName: string);
begin
  var R: TArray<TRow>:= RefsAt(pMarker, pName);
  Assert.IsTrue((Length(R) >= 1) and (BoundCount(R) = 0), Show(R));
end;

procedure TDLCrWithScopeBindTest.OwnPropertyRead;
begin
  var R: TArray<TRow>:= RefsAt('OWN-PROP', 'TotalP');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Sq = 'uWsUse.TWsHost.TotalP') and (X.Mode = 'read') and (X.Aq = 'uWsUse.TWsHost.GetTotalP') and
      (X.Tq = 'uWsUse.TWsHost.GetTotalP') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.OwnFieldRead;  // dl:ok duplicate-code@c431 -- REVIEWED 2026-12-03 DTEST1a-3: fixture/test scaffolding repeated per twin on purpose; each twin stays standalone like its old runner
begin
  var R: TArray<TRow>:= RefsAt('OWN-FIELD', 'FCountH');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Kind = 'read') and (X.Sq = 'uWsUse.TWsHost.FCountH') and (X.Mode = 'read') and (X.Aq = '') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.OwnLocalShadowsProperty;
begin
  var R: TArray<TRow>:= RefsAt('OWN-SHADOW', 'TotalP');
  var Wrong: Integer:= 0;
  for var X: TRow in R do
    if (X.Kind = 'read') and (X.Sq <> '') and (X.Sq <> 'uWsUse.TWsHost.Shadow.TotalP') then
      Inc(Wrong);
  Assert.IsTrue((Length(R) >= 1) and (Wrong = 0), Show(R));
end;

procedure TDLCrWithScopeBindTest.SelfQualifiedMember(const pMarker, pName, pTarget: string);
begin
  var R: TArray<TRow>:= RefsAt(pMarker, pName);
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Kind = 'read') and (X.Sq = pTarget) and (X.Mode = 'read') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrWithScopeBindTest.LogHasWithScopeLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLog, 'calls\s+with-scope: '), 'with-scope line missing');
end;

procedure TDLCrWithScopeBindTest.LogHasMemberReadsLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLog, 'calls\s+member-reads: '), 'member-reads line missing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrWithScopeBindTest);

end.
