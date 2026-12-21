unit DLT.CR.CallsiteKindUniverse;

/// <summary>T3i / register item E1: every consumer of an UNRESOLVED call site takes the complement of the
/// resolved call_edges inside ONE call-site universe. `ambiguous-calls` reports exactly one row per
/// unresolved SITE (no property read, no resolved call, no co-located member-access double), `document`'s
/// Called-from agrees with it (plain entry for the certain edge, trailing ? for the untypable one, each
/// once), non-routine kinds list their references under "Used by:" (never "Called from:"), the paren-less
/// expression call is a first-class call site, and kind-blind find-callers still finds it.</summary>
/// <remarks>Twin of tests\callresolve\run_callsite_kind_universe.ps1. The old runner has 25 Check lines
/// executing 36 times (the document-resolves control runs for each of 8 document calls, the boundary
/// checks run for 3 kinds); this twin makes 36 tests, one per executed check (36 checks -> 36 tests).
/// Fixture callsitekind.pas. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_callsite_kind_universe.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrCallsiteKindUniverseTest = class
  strict private
    FWork: string;
    FTarget: string;
    FDb: string;
    FIndexExit: Integer;
    FIndexOut: string;
    FAcExit: Integer;
    FAcRaw: string;
    FEncl: TArray<string>;
    function DocOut(const pQName: string; out pExit: Integer): string;
    function CalledFromLine(const pQName: string): string;
    function EnclCount(const pName: string): Integer;
  public
    /// <summary>Indexes the fixture and runs ambiguous-calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>index reported no parse errors.</summary>
    [Test] procedure IndexReportedNoParseErrors;
    /// <summary>ambiguous-calls exits 0.</summary>
    [Test] procedure AmbiguousCallsExitsZero;
    /// <summary>CONTROL: ambiguous-calls produced the expected positive row (absence below is meaningful).</summary>
    [Test] procedure ControlAmbiguousCallsPositiveRow;
    /// <summary>ambiguous-calls: exactly 1 row for the file (one row per unresolved SITE).</summary>
    [Test] procedure AmbiguousCallsExactlyOneRow;
    /// <summary>ambiguous-calls: the row is CallsUnknown (untypable receiver).</summary>
    [Test] procedure AmbiguousCallsRowIsCallsUnknown;
    /// <summary>ambiguous-calls: CallsUnknown counted ONCE, not once per ref kind.</summary>
    [Test] procedure AmbiguousCallsCountedOnce;
    /// <summary>ambiguous-calls: EXCLUDES ReadsProperty (property read, name collides with a routine).</summary>
    [Test] procedure AmbiguousCallsExcludesPropertyRead;
    /// <summary>ambiguous-calls: EXCLUDES CallsFire (resolved certain, no phantom second row).</summary>
    [Test] procedure AmbiguousCallsExcludesResolved;
    /// <summary>ambiguous-calls: EXCLUDES ParenlessExpr (the paren-less call has its own resolved edge).</summary>
    [Test] procedure AmbiguousCallsExcludesParenlessExpr;
    /// <summary>CONTROL: document --qname resolved and exited 0 (a miss would make every "no line" assertion vacuous).</summary>
    /// <param name="pQName">Qualified name documented.</param>
    [Test]
    [TestCase('TProbe.Fire', 'callsitekind.TProbe.Fire')]
    [TestCase('Count', 'callsitekind.Count')]
    [TestCase('TProbe class boundary', 'callsitekind.TProbe')]
    [TestCase('TProbeKind enum boundary', 'callsitekind.TProbeKind')]
    [TestCase('TProbeAlias alias boundary', 'callsitekind.TProbeAlias')]
    [TestCase('TProbe units fact', 'callsitekind.TProbe ')]
    [TestCase('TProbeKind units fact', 'callsitekind.TProbeKind ')]
    [TestCase('TProbe.Make', 'callsitekind.TProbe.Make')]
    procedure ControlDocumentResolved(const pQName: string);
    /// <summary>Called-from(TProbe.Fire): line present.</summary>
    [Test] procedure FireLinePresent;
    /// <summary>Called-from(TProbe.Fire): CallsFire present and PLAIN (resolved certain).</summary>
    [Test] procedure FireCallsFirePlain;
    /// <summary>Called-from(TProbe.Fire): CallsUnknown present WITH trailing ? (untypable receiver).</summary>
    [Test] procedure FireCallsUnknownWithQuestionMark;
    /// <summary>AGREEMENT: CallsFire appears ONCE, not also as an unverified twin.</summary>
    [Test] procedure AgreementCallsFireOnce;
    /// <summary>AGREEMENT: CallsUnknown appears ONCE, not once per ref kind.</summary>
    [Test] procedure AgreementCallsUnknownOnce;
    /// <summary>Called-from(Count): no Called-from line at all (its only name-match is a PROPERTY read).</summary>
    [Test] procedure CountHasNoCalledFromLine;
    /// <summary>BOUNDARY: a CLASS / ENUM / ALIAS still lists its references under "Used by:".</summary>
    /// <param name="pQName">Qualified name documented.</param>
    [Test]
    [TestCase('CLASS', 'callsitekind.TProbe')]
    [TestCase('ENUM', 'callsitekind.TProbeKind')]
    [TestCase('ALIAS', 'callsitekind.TProbeAlias')]
    procedure BoundaryListsReferences(const pQName: string);
    /// <summary>BOUNDARY: a CLASS / ENUM / ALIAS does NOT say Called from: (v(ADP3 T4) relabel).</summary>
    /// <param name="pQName">Qualified name documented.</param>
    [Test]
    [TestCase('CLASS', 'callsitekind.TProbe')]
    [TestCase('ENUM', 'callsitekind.TProbeKind')]
    [TestCase('ALIAS', 'callsitekind.TProbeAlias')]
    procedure BoundaryDoesNotSayCalledFrom(const pQName: string);
    /// <summary>BOUNDARY: the class also still gets its proper Used in units: fact.</summary>
    [Test] procedure BoundaryClassKeepsUnitsFact;
    /// <summary>BOUNDARY: the enum gets NO Used in units: fact (that gate must not widen as a side effect).</summary>
    [Test] procedure BoundaryEnumHasNoUnitsFact;
    /// <summary>Called-from(TProbe.Make): INCLUDES ParenlessExpr (gap CLOSED, paren-less calls are first-class).</summary>
    [Test] procedure MakeIncludesParenlessExpr;
    /// <summary>CONTROL: the paren-less call site was located in fixture CODE (not its header comment).</summary>
    [Test] procedure ControlParenlessSiteLocated;
    /// <summary>query find-callers exits 0.</summary>
    [Test] procedure FindCallersExitsZero;
    /// <summary>BOUND: kind-blind `query find-callers --name Make` STILL finds ParenlessExpr.</summary>
    [Test] procedure FindCallersFindsParenlessExpr;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

function TDLCrCallsiteKindUniverseTest.DocOut(const pQName: string; out pExit: Integer): string;
begin
  var R:= TCR.Document(['document', '--qname', pQName.Trim, '--db', FDb], FWork);
  pExit:= R.ExitCode;
  Result:= R.Both;
end;

function TDLCrCallsiteKindUniverseTest.CalledFromLine(const pQName: string): string;
begin
  var X: Integer;
  Result:= '';
  for var L: string in DocOut(pQName, X).Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '(Called from:|Used by:)') then
      Exit(L);
end;

function TDLCrCallsiteKindUniverseTest.EnclCount(const pName: string): Integer;
begin
  Result:= 0;
  for var E: string in FEncl do
    if E = pName then
      Inc(Result);
end;

procedure TDLCrCallsiteKindUniverseTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('callsitekind', ['callsitekind.pas'], Src);
  FTarget:= TPath.Combine(Src, 'callsitekind.pas');
  FDb:= TPath.Combine(FWork, 'ck.sqlite');
  var Idx: TDLRunResult:= TCR.Index(Src, FDb, FWork);
  FIndexExit:= Idx.ExitCode;
  FIndexOut:= Idx.Both;
  var Ac: TDLRunResult:= TDLEngine.Run(['ambiguous-calls', '--file', FTarget, '--json', '--db', FDb], FWork);
  FAcExit:= Ac.ExitCode;
  FAcRaw:= Ac.Both;
  var B: Integer:= Ac.StdOut.IndexOf('[');
  if B >= 0 then
  begin
    var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Ac.StdOut.Substring(B));
    try
      if Arr is TJSONArray then
        for var Item: TJSONValue in TJSONArray(Arr) do
          FEncl:= FEncl + [Item.GetValue<string>('enclosing_qname', '')];
    finally
      Arr.Free;
    end;
  end;
end;

procedure TDLCrCallsiteKindUniverseTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrCallsiteKindUniverseTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrCallsiteKindUniverseTest.IndexReportedNoParseErrors;
begin
  Assert.IsTrue(TRegEx.IsMatch(FIndexOut, '0 errors'), FIndexOut);
end;

procedure TDLCrCallsiteKindUniverseTest.AmbiguousCallsExitsZero;
begin
  Assert.IsTrue(FAcExit = 0, FAcRaw);
end;

procedure TDLCrCallsiteKindUniverseTest.ControlAmbiguousCallsPositiveRow;
begin
  Assert.IsTrue(EnclCount('callsitekind.TDriver.CallsUnknown') >= 1, FAcRaw);
end;

procedure TDLCrCallsiteKindUniverseTest.AmbiguousCallsExactlyOneRow;
begin
  Assert.IsTrue(Length(FEncl) = 1, 'rows');
end;

procedure TDLCrCallsiteKindUniverseTest.AmbiguousCallsRowIsCallsUnknown;
begin
  Assert.IsTrue(EnclCount('callsitekind.TDriver.CallsUnknown') >= 1, FAcRaw);
end;

procedure TDLCrCallsiteKindUniverseTest.AmbiguousCallsCountedOnce;
begin
  Assert.AreEqual(1, EnclCount('callsitekind.TDriver.CallsUnknown'), 'CallsUnknown rows');
end;

procedure TDLCrCallsiteKindUniverseTest.AmbiguousCallsExcludesPropertyRead;
begin
  Assert.IsTrue(Length(FEncl) > 0, 'positive control: rows were read');
  Assert.AreEqual(0, EnclCount('callsitekind.TDriver.ReadsProperty'), 'ReadsProperty rows');
end;

procedure TDLCrCallsiteKindUniverseTest.AmbiguousCallsExcludesResolved;
begin
  Assert.IsTrue(Length(FEncl) > 0, 'positive control: rows were read');
  Assert.AreEqual(0, EnclCount('callsitekind.TDriver.CallsFire'), 'CallsFire rows');
end;

procedure TDLCrCallsiteKindUniverseTest.AmbiguousCallsExcludesParenlessExpr;
begin
  Assert.IsTrue(Length(FEncl) > 0, 'positive control: rows were read');
  Assert.AreEqual(0, EnclCount('callsitekind.TDriver.ParenlessExpr'), 'ParenlessExpr rows');
end;

procedure TDLCrCallsiteKindUniverseTest.ControlDocumentResolved(const pQName: string);
begin
  var X: Integer;
  var Out_: string:= DocOut(pQName, X);
  Assert.IsTrue((X = 0) and TRegEx.IsMatch(Out_, 'File:.*callsitekind\.pas'), Out_);
end;

procedure TDLCrCallsiteKindUniverseTest.FireLinePresent;
begin
  Assert.IsTrue(CalledFromLine('callsitekind.TProbe.Fire') <> '', 'no Called-from line');
end;

procedure TDLCrCallsiteKindUniverseTest.FireCallsFirePlain;
begin
  var L: string:= CalledFromLine('callsitekind.TProbe.Fire');
  Assert.IsTrue(TRegEx.IsMatch(L, 'callsitekind\.TDriver\.CallsFire \(callsitekind\.pas\)(?! \?)'), L);
end;

procedure TDLCrCallsiteKindUniverseTest.FireCallsUnknownWithQuestionMark;
begin
  var L: string:= CalledFromLine('callsitekind.TProbe.Fire');
  Assert.IsTrue(TRegEx.IsMatch(L, 'callsitekind\.TDriver\.CallsUnknown \(callsitekind\.pas\) \?'), L);
end;

procedure TDLCrCallsiteKindUniverseTest.AgreementCallsFireOnce;
begin
  var L: string:= CalledFromLine('callsitekind.TProbe.Fire');
  Assert.IsTrue(TRegEx.Matches(L, 'CallsFire').Count = 1, L);
end;

procedure TDLCrCallsiteKindUniverseTest.AgreementCallsUnknownOnce;
begin
  var L: string:= CalledFromLine('callsitekind.TProbe.Fire');
  Assert.IsTrue(TRegEx.Matches(L, 'CallsUnknown').Count = 1, L);
end;

procedure TDLCrCallsiteKindUniverseTest.CountHasNoCalledFromLine;
begin
  Assert.AreEqual('', CalledFromLine('callsitekind.Count'), False, 'Called-from line for Count');
end;

procedure TDLCrCallsiteKindUniverseTest.BoundaryListsReferences(const pQName: string);
begin
  var X: Integer;
  var Out_: string:= DocOut(pQName, X);
  Assert.IsTrue(Out_.Contains('Used by:'), Out_);
end;

procedure TDLCrCallsiteKindUniverseTest.BoundaryDoesNotSayCalledFrom(const pQName: string);
begin
  var X: Integer;
  var Out_: string:= DocOut(pQName, X);
  Assert.IsTrue(Out_.Contains('Used by:'), 'positive control: the document reached the fixture: ' + Out_);
  Assert.IsFalse(Out_.Contains('Called from:'), Out_);
end;

procedure TDLCrCallsiteKindUniverseTest.BoundaryClassKeepsUnitsFact;
begin
  var X: Integer;
  var Out_: string:= DocOut('callsitekind.TProbe', X);
  Assert.IsTrue(Out_.Contains('Used in units:'), Out_);
end;

procedure TDLCrCallsiteKindUniverseTest.BoundaryEnumHasNoUnitsFact;
begin
  var X: Integer;
  var Out_: string:= DocOut('callsitekind.TProbeKind', X);
  Assert.IsTrue(Out_.Contains('File:') and not Out_.Contains('Used in units:'), Out_);
end;

procedure TDLCrCallsiteKindUniverseTest.MakeIncludesParenlessExpr;
begin
  var L: string:= CalledFromLine('callsitekind.TProbe.Make');
  Assert.IsTrue(TRegEx.IsMatch(L, 'callsitekind\.TDriver\.ParenlessExpr'), L);
end;

procedure TDLCrCallsiteKindUniverseTest.ControlParenlessSiteLocated;
begin
  var Src: TArray<string>:= TFile.ReadAllLines(FTarget);
  var No: Integer:= 0;
  for var I: Integer:= 0 to High(Src) do
  begin
    if Src[I].TrimLeft.StartsWith('//') then
      Continue;
    if Src[I].Contains('FProbe.Make') then
    begin
      No:= I + 1;
      Break;
    end;
  end;
  Assert.IsTrue((No > 0) and not Src[No - 1].TrimLeft.StartsWith('//'), 'line=' + IntToStr(No));
end;

procedure TDLCrCallsiteKindUniverseTest.FindCallersExitsZero;
begin
  var R: TDLRunResult:= TDLEngine.Run(['query', 'find-callers', '--name', 'Make', '--db', FDb], FWork);
  Assert.IsTrue(R.ExitCode = 0, R.Both);
end;

procedure TDLCrCallsiteKindUniverseTest.FindCallersFindsParenlessExpr;
begin
  var Src: TArray<string>:= TFile.ReadAllLines(FTarget);
  var No: Integer:= 0;
  for var I: Integer:= 0 to High(Src) do
    if not Src[I].TrimLeft.StartsWith('//') and Src[I].Contains('FProbe.Make') then
    begin
      No:= I + 1;
      Break;
    end;
  var R: TDLRunResult:= TDLEngine.Run(['query', 'find-callers', '--name', 'Make', '--db', FDb], FWork);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, 'callsitekind\.pas:' + IntToStr(No) + '\b'), R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrCallsiteKindUniverseTest);

end.
