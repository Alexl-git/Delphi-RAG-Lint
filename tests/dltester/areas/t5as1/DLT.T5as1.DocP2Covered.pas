unit DLT.T5as1.DocP2Covered;

/// <summary>Covered-by fact: exactly the two test callers via both detection rules, no non-test leak, idempotent (run_doc_p2_covered.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p2_covered.ps1 (12 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>Covered-by fact of the docp2 fixtures (run_doc_p2_covered.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocP2CoveredTest = class
  strict private
    FWork: string;
    FRec: TT5Rec;
  public
    /// <summary>Stages the fixtures and runs the engine once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('document --apply #1 exits 0', 'c02')]
    [TestCase('Target decl found', 'c03')]
    [TestCase('Target has a managed block (AUTO_BEGIN)', 'c04')]
    [TestCase('Target has a Covered by: line', 'c05')]
    [TestCase('Covered by is exactly {coveredtest.TTargetTests.TestTarget, coveredfixture.TLegacyCase.CheckTarget}', 'c06')]
    [TestCase('Covered by does NOT include the non-test caller UseTargetDirectly', 'c07')]
    [TestCase('Covered by does NOT include ScanHelper -- a non-test helper inside a *Test-named unit (B10)', 'c08')]
    [TestCase('UseTargetDirectly decl found', 'c09')]
    [TestCase('UseTargetDirectly has a managed block (via its own Calls: fact)', 'c10')]
    [TestCase('UseTargetDirectly has NO Covered by line (nothing calls it)', 'c11')]
    [TestCase('idempotent: file byte-identical after reindex + 2nd apply', 'c12')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

/// <summary>The /// run above the first line matching a declaration pattern; pFound tells whether the declaration exists.</summary>
function BlockOf(const pLines: TArray<string>; const pPattern: string; out pFound: Boolean): string;
begin
  Result:= TD1.BlockAbove(pLines, pPattern);
  pFound:= False;
  for var L: string in pLines do
    if TD1.M(L, pPattern) then
    begin
      pFound:= True;
      Break;
    end;
  Result:= TRegEx.Replace(Result, '</?para>', '');
end;

/// <summary>The text after "label: " to the end of its line; pFound False when the label is absent.</summary>
function SegmentOf(const pBlock, pLabel: string; out pFound: Boolean): string;
begin
  var M: TMatch:= TRegEx.Match(pBlock, pLabel + ': ([^\r\n]*)');
  pFound:= M.Success;
  Result:= '';
  if M.Success then Result:= M.Groups[1].Value;
end;

/// <summary>Order-insensitive exact name-set comparison, tolerant of a trailing (+N more).</summary>
function NamesEqual(const pSegment: string; const pExpected: array of string): Boolean;
begin
  var Actual: TList<string>:= TList<string>.Create;
  var Expect: TList<string>:= TList<string>.Create;
  try
    for var P: string in TRegEx.Replace(pSegment, '\s*\(\+\d+ more\)$', '').Split([',']) do
      if P.Trim <> '' then Actual.Add(P.Trim);
    for var E: string in pExpected do
      Expect.Add(E);
    Actual.Sort;
    Expect.Sort;
    Result:= Actual.Count = Expect.Count;
    if Result then
      for var I: Integer:= 0 to Actual.Count - 1 do
        if Actual[I] <> Expect[I] then Exit(False);
  finally
    Expect.Free;
    Actual.Free;
  end;
end;

procedure TDLT5as1DocP2CoveredTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5cov', ['tests\autodoc\fixtures\docp2\covered.pas', 'tests\autodoc\fixtures\docp2\coveredtest.pas',
    'tests\autodoc\fixtures\docp2\coveredfixture.pas'], Src);
  var Target: string:= Src + '\covered.pas';
  var Db: string:= FWork + '\docp2covered.sqlite';
  FRec.Note('c01', TD1.Idx(Src, Db, FWork) = 0);
  FRec.Note('c02', TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork).ExitCode = 0);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Target));
  var TargetFound, SegFound, UseFound: Boolean;
  var TargetBlock: string:= BlockOf(Lines, '^function Target\(X: Integer\): Integer;', TargetFound);
  FRec.Note('c03', TargetFound);
  FRec.Note('c04', TargetFound and TargetBlock.Contains('<!-- drag-lint:auto BEGIN -->'), TargetBlock);
  var Covered: string:= SegmentOf(TargetBlock, 'Covered by', SegFound);
  FRec.Note('c05', SegFound, TargetBlock);
  FRec.Note('c06', SegFound and NamesEqual(Covered, ['coveredtest.TTargetTests.TestTarget', 'coveredfixture.TLegacyCase.CheckTarget']), Covered);
  FRec.Note('c07', SegFound and not TD1.M(Covered, 'UseTargetDirectly'), Covered);
  FRec.Note('c08', SegFound and not TD1.M(Covered, 'ScanHelper'), Covered);
  var UseBlock: string:= BlockOf(Lines, '^procedure UseTargetDirectly;\s*$', UseFound);
  FRec.Note('c09', UseFound);
  FRec.Note('c10', UseFound and UseBlock.Contains('<!-- drag-lint:auto BEGIN -->'), UseBlock);
  FRec.Note('c11', (not UseFound) or not UseBlock.Contains('Covered by:'), UseBlock);
  var Before: TBytes:= TFile.ReadAllBytes(Target);
  TD1.Idx(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FRec.Note('c12', TT5.BytesEqual(Before, Target), 'bytes differ after reindex + 2nd apply');
end;

procedure TDLT5as1DocP2CoveredTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocP2CoveredTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocP2CoveredTest);

end.
