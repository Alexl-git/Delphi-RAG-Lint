unit DLT.CR.SelectorChainTyping;

/// <summary>A selector chain (`FArr[0].V`, `H.Get.Items[0].V`, `TRunner.Create.Run`, `MakeItems()[0].V`,
/// `RD['a'].V`, an inline `var Y := Default(TRec)`) is typed hop by hop when every hop is proven; a hop that
/// needs an argument (`GetP`) or whose type is not indexed leaves the member unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_selector_chain_typing.ps1. The old runner has 3 Check lines
/// executing 11 times (V, 8 binding cases, 2 negatives); this twin makes 11 tests, one per executed check
/// (11 checks -> 11 tests). The embedded fixture was extracted verbatim to
/// tests\callresolve\fixtures\selector-chain. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_selector_chain_typing.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrSelectorChainTypingTest = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    FDbBuilt: Boolean;
    function RefAt(const pMarker, pKind, pName: string): TArray<TArray<string>>;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>The ref at the marker binds the target (a call ref via its edge, others via refs.symbol_id).</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pKind">Ref kind.</param>
    /// <param name="pName">Ref name.</param>
    /// <param name="pTarget">Expected qualified name.</param>
    [Test]
    [TestCase('S1 class-level var head (D12)', 'S1,member-access,V,uS.TItem.V')]
    [TestCase('S2 parameterless method hop in a selector chain', 'S2,member-access,V,uS.TItem.V')]
    [TestCase('S3 inherited TObject.Create hop in a chain', 'S3,call,Run,uS.TRunner.Run')]
    [TestCase('S3b declared argument-less constructor hop', 'S3b,call,Run,uS.TRunner2.Run')]
    [TestCase('S4 call head then a subscript', 'S4,member-access,V,uS.TItem.V')]
    [TestCase('S5 IReadOnlyDictionary element', 'S5,member-access,V,uS.TItem.V')]
    [TestCase('S6 inline var := Default(T)', 'S6,member-access,V,uS.TRec.V')]
    [TestCase('C5 IDictionary control', 'C5,member-access,V,uS.TItem.V')]
    procedure Binds(const pMarker, pKind, pName, pTarget: string);
    /// <summary>V stays unbound (exactly one ref, no symbol).</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    [Test]
    [TestCase('N1 GetP needs an argument', 'N1')]
    [TestCase('N2 Q has an unindexed type', 'N2')]
    procedure StaysUnbound(const pMarker: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function TDLCrSelectorChainTypingTest.RefAt(const pMarker, pKind, pName: string): TArray<TArray<string>>;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FSrc, 'uS.pas'));
  var Ln: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '// ' + TRegEx.Escape(pMarker) + '$') then
    begin
      Ln:= I + 1;
      Break;
    end;
  Assert.IsTrue(Ln > 0, 'no marker ' + pMarker);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.receiver_text AS rt, r.receiver_type_text AS rtt, s.qualified_name AS sq, ' +
    '(SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id) AS tq ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(Ln) +
    ' AND f.path LIKE ''%\uS.pas''');
  Result:= nil;
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + [[R.Cell(I, 'sq'), R.Cell(I, 'tq'), R.Cell(I, 'rt'), R.Cell(I, 'rtt')]];
end;

procedure TDLCrSelectorChainTypingTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('selchain');
  FSrc:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(FSrc);
  for var F: string in TDirectory.GetFiles(TCR.Fixture('selector-chain')) do
    TDLWorkDir.CopyInto(F, FSrc);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FSrc, 'App.dpr'), '--db', FDb], FWork);
  FDbBuilt:= TFile.Exists(FDb);
end;

procedure TDLCrSelectorChainTypingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrSelectorChainTypingTest.IndexBuilt;
begin
  Assert.IsTrue(FDbBuilt, FDb);
end;

procedure TDLCrSelectorChainTypingTest.Binds(const pMarker, pKind, pName, pTarget: string);
begin
  var R: TArray<TArray<string>>:= RefAt(pMarker, pKind, pName);
  Assert.IsTrue(Length(R) = 1, pMarker + ' rows');
  var Got: string:= if pKind = 'call' then R[0][1] else R[0][0];
  Assert.IsTrue(Got = pTarget, pMarker + ' ' + pName + ' binds ' + pTarget + ': got ' + Got + ' rt=' + R[0][2] + ' rtt=' + R[0][3]);
end;

procedure TDLCrSelectorChainTypingTest.StaysUnbound(const pMarker: string);
begin
  var R: TArray<TArray<string>>:= RefAt(pMarker, 'member-access', 'V');
  Assert.IsTrue(Length(R) = 1, pMarker + ' rows');
  Assert.IsTrue(R[0][0] = '', pMarker + ' V stays unbound: got ' + R[0][0] + ' rt=' + R[0][2] + ' rtt=' + R[0][3]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrSelectorChainTypingTest);

end.
