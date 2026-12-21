unit DLT.CR.InClassFieldBind;

/// <summary>DEC-19: a BARE read of a field of the enclosing class, or of one of its ANCESTORS, binds to
/// that field (refs.symbol_id, a member_accesses row of mode read with no accessor, NO call edge). Nearest
/// declaration wins: a with member, then a local / parameter / outer routine's local (a SHADOW: nothing
/// binds), then the enclosing class and its resolved ancestors; a method / class const / interface property
/// of the same name hides the field; edge shapes bind or decline, never a wrong bind.</summary>
/// <remarks>Twin of tests\callresolve\run_in_class_field_bind.ps1. The old runner has 18 Check lines
/// executing 32 times (index, 8 + 4 loop cases, shadow-with, 3 controls, 6 hide cases, 2 edge shapes,
/// 5 shape loops, 2 log checks); this twin makes 32 tests, one per executed check (32 checks -> 32 tests).
/// Fixtures\infield. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_in_class_field_bind.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@01d3 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('callresolve')]
  TDLCrInClassFieldBindTest = class
  strict private
    type
      TRow = record
        Kind, Sq, Sk, Mode, Acc, Rtq, Edges: string;
      end;
    var
      FWork: string;
      FSrc: string;
      FDb: string;
      FDbBuilt: Boolean;
      FLog: string;
    function RefsAt(const pMarker, pName: string; const pUnit: string = 'uIfUse'): TArray<TRow>;
    function CountSk(const pRows: TArray<TRow>; const pSk: string): Integer;
    function Show(const pRows: TArray<TRow>): string;
  public
    /// <summary>Indexes the fixture once and keeps the index log.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>the fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>A bare read binds the field on the enclosing class chain: mode read, no accessor, no call edge.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Field name.</param>
    /// <param name="pQName">Expected qualified name of the field.</param>
    [Test]
    [TestCase('F-OWN own class', 'F-OWN,FOwn,uIfUse.TIfLeaf.FOwn')]
    [TestCase('F-GETTER own class, inside a getter', 'F-GETTER,FP,uIfUse.TIfLeaf.FP')]
    [TestCase('F-ANC1 parent, another unit', 'F-ANC1,FMid,uIfBase.TIfMiddle.FMid')]
    [TestCase('F-ANC2 grand-parent', 'F-ANC2,FBaseCount,uIfBase.TIfBase.FBaseCount')]
    [TestCase('F-ANC-RCV grand-parent component, receiver of tblFtrs.State', 'F-ANC-RCV,tblFtrs,uIfBase.TIfBase.tblFtrs')]
    [TestCase('F-ANC-CALL grand-parent component, receiver of tblFtrs.Post', 'F-ANC-CALL,tblFtrs,uIfBase.TIfBase.tblFtrs')]
    [TestCase('F-ANC-WITH grand-parent component, a with target', 'F-ANC-WITH,tblFtrs,uIfBase.TIfBase.tblFtrs')]
    [TestCase('F-NESTED read from a nested routine', 'F-NESTED,FOwn,uIfUse.TIfLeaf.FOwn')]
    procedure BareFieldReadBinds(const pMarker, pName, pQName: string);
    /// <summary>A nearer declaration SHADOWS the field: the ref exists and binds to no field.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Name read.</param>
    [Test]
    [TestCase('F-SHADOW-PARAM a parameter', 'F-SHADOW-PARAM,FOwn')]
    [TestCase('F-SHADOW-LOCAL a local', 'F-SHADOW-LOCAL,FMid')]
    [TestCase('F-NESTED the OUTER routine local', 'F-NESTED,FBaseCount')]
    [TestCase('F-UNRELATED an UNRELATED class field (a unit var is meant)', 'F-UNRELATED,FUnitLevel')]
    procedure ShadowBindsNoField(const pMarker, pName: string);
    /// <summary>F-SHADOW-WITH bare FOwn inside with AOther binds the WITH member TIfOther.FOwn, not TIfLeaf.FOwn.</summary>
    [Test] procedure ShadowWithBindsWithMember;
    /// <summary>F-SELF Self.FOwn binds TIfLeaf.FOwn, mode read.</summary>
    [Test] procedure ControlSelfBinds;
    /// <summary>F-PROP bare P binds the PROPERTY TIfLeaf.P with its getter.</summary>
    [Test] procedure ControlPropertyBinds;
    /// <summary>F-WRITE bare FOwn:= N (a write) binds TIfLeaf.FOwn.</summary>
    [Test] procedure ControlWriteBinds;
    /// <summary>H-METHOD a METHOD of TMidH hides TBaseH.FHm: not bound to the field.</summary>
    [Test] procedure HideByMethod;
    /// <summary>H-CONST a class CONST of TMidH hides TBaseH.FHc: not bound to the field.</summary>
    [Test] procedure HideByClassConst;
    /// <summary>H-PROP the PROPERTY TMidH.FHp hides TBaseH.FHp and binds.</summary>
    [Test] procedure HideByProperty;
    /// <summary>H-OWN the OWN field TLeafH.FHo hides TBaseH.FHo and binds.</summary>
    [Test] procedure HideByOwnField;
    /// <summary>H-GLOBAL the own FIELD wins over a unit var of the name.</summary>
    [Test] procedure OwnFieldBeatsUnitVar;
    /// <summary>H-INTF an implemented INTERFACE's property is not in the class scope.</summary>
    [Test] procedure InterfacePropertyNotInClassScope;
    /// <summary>H-CLASSVAR FCv (a class var, kind var): no FIELD bind.</summary>
    [Test] procedure ClassVarNoFieldBind;
    /// <summary>H-AMBIG FAmb beyond an AMBIGUOUS (unresolved) ancestor declines, never guesses.</summary>
    [Test] procedure AmbiguousAncestorDeclines;
    /// <summary>Edge shapes bind (nested type, record, generic, generic descendant, helper) with mode read and the receiver type.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Field name.</param>
    /// <param name="pQName">Expected qualified name.</param>
    /// <param name="pType">Expected receiver type.</param>
    [Test]
    [TestCase('H-NESTED', 'H-NESTED,FIn,uIfHide.TOuterN.TInnerN.FIn,uIfHide.TOuterN.TInnerN')]
    [TestCase('H-RECORD', 'H-RECORD,FA,uIfHide.TRecR.FA,uIfHide.TRecR')]
    [TestCase('H-GENERIC', 'H-GENERIC,FItem,uIfHide.TBoxG.FItem,uIfHide.TBoxG')]
    [TestCase('H-GENERIC-DESC', 'H-GENERIC-DESC,FItem,uIfHide.TBoxG.FItem,uIfHide.TIntBox')]
    [TestCase('H-HELPER', 'H-HELPER,FHo,uIfHide.TLeafH.FHo,uIfHide.TLeafHHelper')]
    procedure EdgeShapeBinds(const pMarker, pName, pQName, pType: string);
    /// <summary>the `member-reads:` counters line is printed.</summary>
    [Test] procedure LogHasMemberReadsLine;
    /// <summary>it no longer carries a `field` decline reason (the reason is gone, not zero).</summary>
    [Test] procedure LogHasNoFieldDeclineReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Json,
  DLT.WorkDir;

function TDLCrInClassFieldBindTest.RefsAt(const pMarker, pName, pUnit: string): TArray<TRow>;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FSrc, pUnit + '.pas'));
  var Ln: Integer:= -1;
  var Hits: Integer:= 0;
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '// ' + TRegEx.Escape(pMarker) + '\s*$') then
    begin
      Inc(Hits);
      Ln:= I + 1;
    end;
  if Hits <> 1 then
    raise EInvalidOpException.Create('marker ''' + pMarker + ''' found ' + IntToStr(Hits) + ' times in the fixture');
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.kind, s.qualified_name AS sq, s.kind AS sk, ma.mode AS mode, ma.accessor_symbol_id AS acc, ' +
    'rt.qualified_name AS rtq, (SELECT COUNT(*) FROM call_edges ce WHERE ce.ref_id = r.id) AS edges FROM refs r ' +
    'JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN member_accesses ma ON ma.ref_id = r.id ' +
    'LEFT JOIN symbols rt ON rt.id = ma.receiver_type_symbol_id WHERE f.path LIKE ''%\' + pUnit + '.pas'' AND r.start_line = ' +
    IntToStr(Ln) + ' AND r.name_text = ''' + pName + ''' AND r.kind IN (''read'', ''write'')');
  SetLength(Result, R.RowCount);
  for var I: Integer:= 0 to R.RowCount - 1 do
  begin
    Result[I].Kind:= R.Cell(I, 'kind');
    Result[I].Sq:= R.Cell(I, 'sq');
    Result[I].Sk:= R.Cell(I, 'sk');
    Result[I].Mode:= R.Cell(I, 'mode');
    Result[I].Acc:= R.Cell(I, 'acc');
    Result[I].Rtq:= R.Cell(I, 'rtq');
    Result[I].Edges:= R.Cell(I, 'edges');
  end;
end;

function TDLCrInClassFieldBindTest.CountSk(const pRows: TArray<TRow>; const pSk: string): Integer;
begin
  Result:= 0;
  for var R: TRow in pRows do
    if R.Sk = pSk then
      Inc(Result);
end;

function TDLCrInClassFieldBindTest.Show(const pRows: TArray<TRow>): string;
begin
  Result:= '';
  for var R: TRow in pRows do
    Result:= Result + R.Kind + ':sid=' + R.Sq + '/ma=' + R.Mode + '/rt=' + R.Rtq + '/edges=' + R.Edges + '; ';
end;

procedure TDLCrInClassFieldBindTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('infield');
  FSrc:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(FSrc);
  for var F: string in TDirectory.GetFiles(TCR.Fixture('infield')) do
    TDLWorkDir.CopyInto(F, FSrc);
  FDb:= TPath.Combine(FWork, 'infield.sqlite');
  FLog:= TCR.Index(FSrc, FDb, FWork).Both;
  FDbBuilt:= TFile.Exists(FDb);
end;

procedure TDLCrInClassFieldBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrInClassFieldBindTest.FixtureIndexed;
begin
  Assert.IsTrue(FDbBuilt, FDb);
end;

procedure TDLCrInClassFieldBindTest.BareFieldReadBinds(const pMarker, pName, pQName: string);
begin
  var R: TArray<TRow>:= RefsAt(pMarker, pName);
  Assert.IsTrue(Length(R) = 1, pMarker + ' rows: ' + Show(R));
  Assert.IsTrue((R[0].Kind = 'read') and (R[0].Sq = pQName) and (R[0].Sk = 'field') and (R[0].Mode = 'read') and  // dl:ok boolean-expression-complexity@32fb -- REVIEWED 2026-12-03 DTEST1a-3: one flat row-match predicate mirroring the old runner check
    (R[0].Acc = '') and (R[0].Rtq = 'uIfUse.TIfLeaf') and (R[0].Edges = '0'), Show(R));
end;

procedure TDLCrInClassFieldBindTest.ShadowBindsNoField(const pMarker, pName: string);
begin
  var R: TArray<TRow>:= RefsAt(pMarker, pName);
  Assert.IsTrue((Length(R) >= 1) and (CountSk(R, 'field') = 0), Show(R));
end;

procedure TDLCrInClassFieldBindTest.ShadowWithBindsWithMember;
begin
  var R: TArray<TRow>:= RefsAt('F-SHADOW-WITH', 'FOwn');
  var A: Integer:= 0;
  var B: Integer:= 0;
  for var X: TRow in R do
  begin
    if X.Sq = 'uIfUse.TIfOther.FOwn' then
      Inc(A);
    if X.Sq = 'uIfUse.TIfLeaf.FOwn' then
      Inc(B);
  end;
  Assert.IsTrue((A = 1) and (B = 0), Show(R));
end;

procedure TDLCrInClassFieldBindTest.ControlSelfBinds;
begin
  var R: TArray<TRow>:= RefsAt('F-SELF', 'FOwn');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Kind = 'read') and (X.Sq = 'uIfUse.TIfLeaf.FOwn') and (X.Mode = 'read') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrInClassFieldBindTest.ControlPropertyBinds;
begin
  var R: TArray<TRow>:= RefsAt('F-PROP', 'P');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Sq = 'uIfUse.TIfLeaf.P') and (X.Mode = 'read') and (X.Acc <> '') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrInClassFieldBindTest.ControlWriteBinds;
begin
  var R: TArray<TRow>:= RefsAt('F-WRITE', 'FOwn');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Kind = 'write') and (X.Sq = 'uIfUse.TIfLeaf.FOwn') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrInClassFieldBindTest.HideByMethod;
begin
  var R: TArray<TRow>:= RefsAt('H-METHOD', 'FHm', 'uIfHide');
  Assert.IsTrue((Length(R) >= 1) and (CountSk(R, 'field') = 0), Show(R));
end;

procedure TDLCrInClassFieldBindTest.HideByClassConst;
begin
  var R: TArray<TRow>:= RefsAt('H-CONST', 'FHc', 'uIfHide');
  Assert.IsTrue((Length(R) >= 1) and (CountSk(R, 'field') = 0), Show(R));
end;

procedure TDLCrInClassFieldBindTest.HideByProperty;
begin
  var R: TArray<TRow>:= RefsAt('H-PROP', 'FHp', 'uIfHide');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Sq = 'uIfHide.TMidH.FHp') and (X.Mode = 'read') then
      Inc(N);
  Assert.IsTrue((N = 1) and (CountSk(R, 'field') = 0), Show(R));
end;

procedure TDLCrInClassFieldBindTest.HideByOwnField;
begin
  var R: TArray<TRow>:= RefsAt('H-OWN', 'FHo', 'uIfHide');
  var N: Integer:= 0;
  for var X: TRow in R do
    if (X.Sq = 'uIfHide.TLeafH.FHo') and (X.Mode = 'read') then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrInClassFieldBindTest.OwnFieldBeatsUnitVar;
begin
  var R: TArray<TRow>:= RefsAt('H-GLOBAL', 'GShadow', 'uIfHide');
  var N: Integer:= 0;
  for var X: TRow in R do
    if X.Sq = 'uIfHide.TLeafH.GShadow' then
      Inc(N);
  Assert.AreEqual(1, N, Show(R));
end;

procedure TDLCrInClassFieldBindTest.InterfacePropertyNotInClassScope;
begin
  var R: TArray<TRow>:= RefsAt('H-INTF', 'FIp', 'uIfHide');
  var N: Integer:= 0;
  for var X: TRow in R do
    if X.Sq = 'uIfHide.IHasFIp.FIp' then
      Inc(N);
  Assert.IsTrue((Length(R) >= 1) and (N = 0), Show(R));
end;

procedure TDLCrInClassFieldBindTest.ClassVarNoFieldBind;
begin
  var R: TArray<TRow>:= RefsAt('H-CLASSVAR', 'FCv', 'uIfHide');
  Assert.IsTrue((Length(R) >= 1) and (CountSk(R, 'field') = 0), Show(R));
end;

procedure TDLCrInClassFieldBindTest.AmbiguousAncestorDeclines;
begin
  var R: TArray<TRow>:= RefsAt('H-AMBIG', 'FAmb', 'uIfHide');
  var Bound: Integer:= 0;
  for var X: TRow in R do
    if X.Sq <> '' then
      Inc(Bound);
  Assert.IsTrue((Length(R) >= 1) and (Bound = 0), Show(R));
end;

procedure TDLCrInClassFieldBindTest.EdgeShapeBinds(const pMarker, pName, pQName, pType: string);
begin
  var R: TArray<TRow>:= RefsAt(pMarker, pName, 'uIfHide');
  Assert.IsTrue(Length(R) = 1, pMarker + ' rows: ' + Show(R));
  Assert.IsTrue((R[0].Sq = pQName) and (R[0].Mode = 'read') and (R[0].Rtq = pType), Show(R));
end;

procedure TDLCrInClassFieldBindTest.LogHasMemberReadsLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLog, 'calls\s+member-reads: '), 'member-reads line missing');
end;

procedure TDLCrInClassFieldBindTest.LogHasNoFieldDeclineReason;
begin
  var First: string:= '';
  for var L: string in FLog.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, 'calls\s+member-reads: ') then
    begin
      First:= L;
      Break;
    end;
  Assert.IsTrue((First <> '') and not TRegEx.IsMatch(First, '\bfield \d'), First);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrInClassFieldBindTest);

end.
