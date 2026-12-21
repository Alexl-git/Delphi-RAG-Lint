unit DLT.CR.UnitQualifiedValueBind;

/// <summary>A unit-qualified VALUE (`Qual.Lib.GLimit`, `Qual.Lib.CMax`, `uQualHelp.GLimit`) binds its
/// member-access to the unit's var / const with NO call edge, in the right read / write mode; a typed,
/// untyped or `with` shadow binds no unit-level GLimit; the calls-stage log reports the unit-values count
/// with resolver and store agreeing; find-callers shows each site as one row with its mode.</summary>
/// <remarks>Twin of tests\callresolve\run_unit_qualified_value_bind.ps1. The old runner has 11 Check lines
/// executing 21 times (4 + 3 bind checks, 2 bare-write checks, 4 log checks, 4 member_accesses rows,
/// 4 find-callers rows); this twin makes 21 tests, one per executed check (21 checks -> 21 tests).
/// Fixtures\unitqual. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_unit_qualified_value_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrUnitQualifiedValueBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FUse: TArray<string>;
    FLog: string;
    function LineOf(const pMarker: string): Integer;
    function SymbolId(const pQName: string): string;
    function RefsAt(pLine: Integer; const pName: string): TArray<TArray<string>>;
    function Describe(const pRefs: TArray<TArray<string>>): string;
  public
    /// <summary>Indexes the fixture once and keeps the index log.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>check 1: the member-access ref binds to the unit-level symbol, no call edge.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Ref name.</param>
    /// <param name="pQName">Expected qualified name.</param>
    [Test]
    [TestCase('MARK-READ', 'MARK-READ,GLimit,Qual.Lib.GLimit')]
    [TestCase('MARK-CONST', 'MARK-CONST,CMax,Qual.Lib.CMax')]
    [TestCase('MARK-WRITE', 'MARK-WRITE,GLimit,Qual.Lib.GLimit')]
    [TestCase('MARK-SIMPLE-UNIT', 'MARK-SIMPLE-UNIT,GLimit,uQualHelp.GLimit')]
    procedure MemberAccessBinds(const pMarker, pName, pQName: string);
    /// <summary>check 2: the ref exists and binds to no unit-level GLimit.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    [Test]
    [TestCase('NEG-VALUE-TYPED', 'NEG-VALUE-TYPED')]
    [TestCase('NEG-VALUE-UNTYPED', 'NEG-VALUE-UNTYPED')]
    [TestCase('NEG-VALUE-WITH', 'NEG-VALUE-WITH')]
    procedure ShadowBindsNoUnitVar(const pMarker: string);
    /// <summary>check 3: POS-BARE-UNIT the unshadowed bare write binds to Qual.Lib.GSole (reachability control).</summary>
    [Test] procedure BareWriteUnshadowedBindsUnitVar;
    /// <summary>check 3: NEG-BARE-SHADOW the shadowed bare write binds to the LOCAL, not Qual.Lib.GSole.</summary>
    [Test] procedure BareWriteShadowedBindsLocal;
    /// <summary>check 4: enum-values reports 0 qualified bound (a unit var is not an enum value).</summary>
    [Test] procedure EnumValuesQualifiedZero;
    /// <summary>check 4: the enum reconciliation line is present and is not the WARNING form.</summary>
    [Test] procedure EnumReconciliationLinePresent;
    /// <summary>check 4: unit-values counts the bound refs, resolver and store agree.</summary>
    [Test] procedure UnitValuesCountAgrees;
    /// <summary>check 4: no "resolver counted ... but the store wrote" WARNING in the calls log.</summary>
    [Test] procedure NoResolverStoreWarning;
    /// <summary>check 5: one member_accesses row, the member's id, the mode, no accessor.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pQName">Qualified name of the expected member.</param>
    /// <param name="pMode">Expected access mode.</param>
    [Test]
    [TestCase('MARK-READ', 'MARK-READ,Qual.Lib.GLimit,read')]
    [TestCase('MARK-CONST', 'MARK-CONST,Qual.Lib.CMax,read')]
    [TestCase('MARK-WRITE', 'MARK-WRITE,Qual.Lib.GLimit,write')]
    [TestCase('MARK-SIMPLE-UNIT', 'MARK-SIMPLE-UNIT,uQualHelp.GLimit,write')]
    procedure MemberAccessRow(const pMarker, pQName, pMode: string);
    /// <summary>check 5: find-callers lists the site as ONE row with the mode.</summary>
    /// <param name="pName">Name searched.</param>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pMode">Expected mode.</param>
    [Test]
    [TestCase('GLimit MARK-READ', 'GLimit,MARK-READ,read')]
    [TestCase('GLimit MARK-WRITE', 'GLimit,MARK-WRITE,write')]
    [TestCase('GLimit MARK-SIMPLE-UNIT', 'GLimit,MARK-SIMPLE-UNIT,write')]
    [TestCase('CMax MARK-CONST', 'CMax,MARK-CONST,read')]
    procedure FindCallersRow(const pName, pMarker, pMode: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function TDLCrUnitQualifiedValueBindTest.LineOf(const pMarker: string): Integer;
begin
  Result:= -1;
  var Hits: Integer:= 0;
  for var I: Integer:= 0 to High(FUse) do
    if FUse[I].Contains('// ' + pMarker) then
    begin
      Inc(Hits);
      Result:= I + 1;
    end;
  if Hits <> 1 then
    raise EInvalidOpException.Create('marker ''' + pMarker + ''' found ' + IntToStr(Hits) + ' times in the fixture');
end;

function TDLCrUnitQualifiedValueBindTest.SymbolId(const pQName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, 'SELECT id FROM symbols WHERE qualified_name = ''' + pQName + '''');  // dl:ok sql-injection-concat@8180 -- REVIEWED 2026-12-03 DTEST1a-3: SQL text is built from test-controlled constants against a throwaway fixture DB, never user input
  if R.RowCount <> 1 then
    raise EInvalidOpException.Create('expected ONE symbol ''' + pQName + ''', found ' + IntToStr(R.RowCount));
  Result:= R.Cell(0, 'id');
end;

function TDLCrUnitQualifiedValueBindTest.RefsAt(pLine: Integer; const pName: string): TArray<TArray<string>>;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.kind, r.symbol_id, (SELECT COUNT(*) FROM call_edges ce WHERE ce.ref_id = r.id) AS edges ' +
    'FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%uQualUse.pas'' AND r.start_line = ' + IntToStr(pLine) +
    ' AND r.name_text = ''' + pName + '''');
  Result:= nil;
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + [[R.Cell(I, 'kind'), R.Cell(I, 'symbol_id'), R.Cell(I, 'edges')]];
end;

function TDLCrUnitQualifiedValueBindTest.Describe(const pRefs: TArray<TArray<string>>): string;
begin
  Result:= 'refs=';
  for var R: TArray<string> in pRefs do
    Result:= Result + R[0] + ':sid=' + R[1] + ':edges=' + R[2] + ',';
end;

procedure TDLCrUnitQualifiedValueBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('unitqualval', ['unitqual\Qual.Lib.pas', 'unitqual\uQualHelp.pas', 'unitqual\uQualUse.pas'], Src);
  FDb:= TPath.Combine(FWork, 'unitqual.sqlite');
  FLog:= TCR.Index(Src, FDb, FWork).Both;
  FUse:= TFile.ReadAllLines(TPath.Combine(Src, 'uQualUse.pas'));
end;

procedure TDLCrUnitQualifiedValueBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrUnitQualifiedValueBindTest.MemberAccessBinds(const pMarker, pName, pQName: string);
begin
  var Refs: TArray<TArray<string>>:= RefsAt(LineOf(pMarker), pName);
  var Id: string:= SymbolId(pQName);
  var Hits: Integer:= 0;
  var Ok: Boolean:= False;
  for var R: TArray<string> in Refs do
    if R[0] = 'member-access' then
    begin
      Inc(Hits);
      Ok:= (R[1] = Id) and (R[2] = '0');
    end;
  Assert.IsTrue((Hits = 1) and Ok, pMarker + ' binds to ' + pQName + ' (id ' + Id + '), no call edge; ' + Describe(Refs));
end;

procedure TDLCrUnitQualifiedValueBindTest.ShadowBindsNoUnitVar(const pMarker: string);
begin
  var Refs: TArray<TArray<string>>:= RefsAt(LineOf(pMarker), 'GLimit');
  Assert.IsTrue(Length(Refs) >= 1, pMarker + ' the ref exists: ' + Describe(Refs));
  var A: string:= SymbolId('Qual.Lib.GLimit');
  var B: string:= SymbolId('uQualHelp.GLimit');
  for var R: TArray<string> in Refs do
    Assert.IsFalse((R[1] = A) or (R[1] = B), pMarker + ' binds a unit-level GLimit: ' + Describe(Refs));
end;

procedure TDLCrUnitQualifiedValueBindTest.BareWriteUnshadowedBindsUnitVar;
begin
  var Writes: Integer:= 0;
  var Ok: Boolean:= False;
  for var R: TArray<string> in RefsAt(LineOf('POS-BARE-UNIT'), 'GSole') do
    if R[0] = 'write' then
    begin
      Inc(Writes);
      Ok:= R[1] = SymbolId('Qual.Lib.GSole');
    end;
  Assert.IsTrue((Writes = 1) and Ok, 'writes=' + IntToStr(Writes));
end;

procedure TDLCrUnitQualifiedValueBindTest.BareWriteShadowedBindsLocal;
begin
  var Writes: Integer:= 0;
  var Ok: Boolean:= False;
  for var R: TArray<string> in RefsAt(LineOf('NEG-BARE-SHADOW'), 'GSole') do
    if R[0] = 'write' then
    begin
      Inc(Writes);
      Ok:= R[1] = SymbolId('uQualUse.DriverValuesBareShadow.GSole');
    end;
  Assert.IsTrue((Writes = 1) and Ok, 'writes=' + IntToStr(Writes));
end;

procedure TDLCrUnitQualifiedValueBindTest.EnumValuesQualifiedZero;
begin
  var Joined: string:= '';
  for var L: string in FLog.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('enum-values:') and L.Contains('bare read') then
      Joined:= Joined + (if Joined = '' then '' else ' | ') + L;
  var M: TMatch:= TRegEx.Match(Joined, '(\d+) qualified bound');
  Assert.IsTrue(M.Success and (M.Groups[1].Value = '0'), 'line=' + Joined);
end;

procedure TDLCrUnitQualifiedValueBindTest.EnumReconciliationLinePresent;
begin
  var Hits: Integer:= 0;
  var Warn: Boolean:= False;
  for var L: string in FLog.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('enum-values:') and (L.Contains('total bound') or L.Contains('WARNING')) then
    begin
      Inc(Hits);
      Warn:= L.Contains('WARNING');
    end;
  Assert.IsTrue((Hits = 1) and not Warn, 'hits=' + IntToStr(Hits));
end;

procedure TDLCrUnitQualifiedValueBindTest.UnitValuesCountAgrees;
const
  EXPECTED_BOUND = 4;
begin
  var Hits: Integer:= 0;
  var Text: string:= '';
  for var L: string in FLog.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('unit-values:') then
    begin
      Inc(Hits);
      Text:= Text + L + ' ';
    end;
  var M: TMatch:= TRegEx.Match(Text, '(\d+) unit-qualified var/const ref\(s\) bound');
  Assert.IsTrue((Hits = 1) and M.Success and (M.Groups[1].Value = IntToStr(EXPECTED_BOUND)) and
    Text.Contains('resolver and store agree') and not Text.Contains('WARNING'), 'line=' + Text);
end;

procedure TDLCrUnitQualifiedValueBindTest.NoResolverStoreWarning;
begin
  Assert.IsTrue(FLog.Contains('unit-values:'), 'positive control: the calls log was read');
  Assert.IsFalse(TRegEx.IsMatch(FLog, 'resolver counted .* but the store wrote'), 'WARNING present');
end;

procedure TDLCrUnitQualifiedValueBindTest.MemberAccessRow(const pMarker, pQName, pMode: string);
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT ma.mode AS mode, ma.member_symbol_id AS mid, ma.accessor_symbol_id AS aid FROM member_accesses ma ' +
    'JOIN refs r ON r.id = ma.ref_id JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%uQualUse.pas'' AND r.start_line = ' +
    IntToStr(LineOf(pMarker)));
  Assert.AreEqual(1, R.RowCount, pMarker + ' member_accesses rows');
  Assert.IsTrue((R.Cell(0, 'mid') = SymbolId(pQName)) and (R.Cell(0, 'mode') = pMode) and (R.Cell(0, 'aid') = ''),
    'mid=' + R.Cell(0, 'mid') + ':mode=' + R.Cell(0, 'mode') + ':aid=' + R.Cell(0, 'aid'));
end;

procedure TDLCrUnitQualifiedValueBindTest.FindCallersRow(const pName, pMarker, pMode: string);
begin
  var Raw: string:= TDLEngine.Run(['query', 'find-callers', '--name', pName, '--resolved', '--json', '--db', FDb], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  Assert.IsTrue(B >= 0, 'no JSON array: ' + Raw);
  var Ln: Integer:= LineOf(pMarker);
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(B));
  try
    Assert.IsTrue(Arr is TJSONArray, 'not an array');
    var Hits: Integer:= 0;
    var Mode: string:= '';
    for var Item: TJSONValue in TJSONArray(Arr) do
      if Item.GetValue<Integer>('line', -1) = Ln then
      begin
        Inc(Hits);
        Mode:= Item.GetValue<string>('mode', '');
      end;
    Assert.IsTrue((Hits = 1) and (Mode = pMode), pName + ' ' + pMarker + ' (line ' + IntToStr(Ln) + ') rows=' + IntToStr(Hits) + ' mode=' + Mode);
  finally
    Arr.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrUnitQualifiedValueBindTest);

end.
