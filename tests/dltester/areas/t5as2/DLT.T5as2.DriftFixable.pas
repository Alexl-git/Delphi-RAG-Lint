unit DLT.T5as2.DriftFixable;

/// <summary>Auto-Document phase 3: doc-drift fixability. A returns that can be mined is fixable, one with nothing to mine or a human blank slot is report-only, a marked returns is no drift; lint-all --fix --apply writes only the fixable ones, repairs a stale facts block on a remarks-only declaration, and is idempotent.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_drift_fixable.ps1 (34 checks -> 34 tests, one scenario recorded once in SetupFixture through TD2Rec). Category t5as2. doc-drift and lint-all run as spawned engines.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.Doc2.Util;

type
  /// <summary>run_doc_p3_drift_fixable.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@0f8c -- REVIEWED 2026-12-07 DTEST5A: one fixture class twins one runner; its checks are the class surface
  [Category('t5as2')]
  TDLT5as2DriftFixableTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
    procedure Expect(const pKey: string);
  public
    /// <summary>Stages the fixture and runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>FIXTURE: both implementation bodies were located</summary>
    [Test] procedure FixtureBodiesLocated;
    /// <summary>FIXTURE: NoMinableReturn body assigns neither Result nor Exit(value)</summary>
    [Test] procedure FixtureNoMinBody;
    /// <summary>FIXTURE: BlankReturnsSlot body does assign Result</summary>
    [Test] procedure FixtureBlankBody;
    /// <summary>doc-drift MinableReturn exits 0</summary>
    [Test] procedure MinableDriftExit;
    /// <summary>D2 MinableReturn: ddValueButNoReturns present and fixable</summary>
    [Test] procedure MinableFixable;
    /// <summary>doc-drift NoMinableReturn exits 0</summary>
    [Test] procedure NoMinDriftExit;
    /// <summary>D2 NoMinableReturn: ddValueButNoReturns present but report-only</summary>
    [Test] procedure NoMinReportOnly;
    /// <summary>doc-drift BlankReturnsSlot exits 0</summary>
    [Test] procedure BlankDriftExit;
    /// <summary>D2 BlankReturnsSlot: ddValueButNoReturns present but report-only</summary>
    [Test] procedure BlankReportOnly;
    /// <summary>doc-drift MarkedReturns exits 0</summary>
    [Test] procedure MarkedDriftExit;
    /// <summary>D3 MarkedReturns emits at least one row</summary>
    [Test] procedure MarkedEmitsRow;
    /// <summary>D3 MarkedReturns: no ddValueButNoReturns</summary>
    [Test] procedure MarkedLacksKind;
    /// <summary>D4 FIXTURE: the remarks-only doc block was located</summary>
    [Test] procedure RemarksOnlyLocated;
    /// <summary>D4 lint-all --json before fix exits 1</summary>
    [Test] procedure LintAllExitsOne;
    /// <summary>D4 lint-all reports the stale facts block on the remarks-only decl</summary>
    [Test] procedure StaleBlockReported;
    /// <summary>D4 the finding is anchored on the remarks-only decl's own line</summary>
    [Test] procedure StaleBlockAnchored;
    /// <summary>pre-apply: all three protected doc blocks were located</summary>
    [Test] procedure PreApplyLocated;
    /// <summary>lint-all --fix --apply exits 0</summary>
    [Test] procedure FixApplyExitsZero;
    /// <summary>D2 kept promise: MinableReturn gained a marked returns</summary>
    [Test] procedure MinableGainedReturns;
    /// <summary>D2 kept promise: the mined case was written</summary>
    [Test] procedure MinableMinedCase;
    /// <summary>D2 no false promise: NoMinableReturn block byte-identical</summary>
    [Test] procedure NoMinByteIdentical;
    /// <summary>D2 no false promise: BlankReturnsSlot block byte-identical</summary>
    [Test] procedure BlankByteIdentical;
    /// <summary>D3 MarkedReturns block byte-identical</summary>
    [Test] procedure MarkedByteIdentical;
    /// <summary>D4 the stale hand-written fact line is gone</summary>
    [Test] procedure StaleFactGone;
    /// <summary>re-index after fix exits 0</summary>
    [Test] procedure ReindexExitsZero;
    /// <summary>doc-drift MinableReturn (after fix) exits 0</summary>
    [Test] procedure MinableDrift2Exit;
    /// <summary>D2 after fix: MinableReturn has no ddValueButNoReturns</summary>
    [Test] procedure MinableDischarged;
    /// <summary>doc-drift NoMinableReturn (after fix) exits 0</summary>
    [Test] procedure NoMinDrift2Exit;
    /// <summary>D2 after fix: NoMinableReturn still reports, still report-only</summary>
    [Test] procedure NoMinStillReported;
    /// <summary>D2 after fix: NoMinableReturn has zero fixable findings</summary>
    [Test] procedure NoMinZeroFixable;
    /// <summary>idempotency: 2nd fix apply exits 0</summary>
    [Test] procedure SecondFixExitsZero;
    /// <summary>idempotent: 2nd fix apply byte-identical</summary>
    [Test] procedure SecondFixIdentical;
    /// <summary>every byte written back is 7-bit ASCII</summary>
    [Test] procedure EncodingAscii;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Json,
  DLT.Process,
  DLT.T5as2.Common,
  DLT.WorkDir;

const
  PAT_MINABLE = '^function MinableReturn\(Key: Integer\): string;';
  PAT_NOMIN = '^function NoMinableReturn\(Key: Integer\): string;';
  PAT_BLANK = '^function BlankReturnsSlot\(Key: Integer\): string;';
  PAT_MARKED = '^function MarkedReturns\(Key: Integer\): string;';
  KIND_VALUE = 'ddValueButNoReturns';
  STALE_MSG = 'managed facts block is out of date';

/// <summary>The body text between the CRLF-begin and CRLF-end of the LAST implementation of a function, // comments cut off; '' when not found.</summary>
function ImplBody(const pText, pName: string): string;
begin
  Result:= '';
  var Ms: TMatchCollection:= TRegEx.Matches(pText, '(?m)^function ' + TRegEx.Escape(pName) + '\(');
  if Ms.Count < 1 then
    Exit;
  var Start: Integer:= Ms[Ms.Count - 1].Index;
  var BeginIdx: Integer:= pText.IndexOf(#13#10 + 'begin', Start);
  if BeginIdx < 0 then
    Exit;
  var EndIdx: Integer:= pText.IndexOf(#13#10 + 'end;', BeginIdx);
  if EndIdx < 0 then
    Exit;
  for var L: string in pText.Substring(BeginIdx, EndIdx - BeginIdx).Split([#10]) do
    Result:= Result + L.Split(['//'])[0] + #10;
end;

/// <summary>1-based line of the first /// line of the block above the first declaration matching a pattern; -1 when none.</summary>
function DocStartLine(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pPattern) then
    begin
      var First: Integer:= I;
      var J: Integer:= I - 1;
      while (J >= 0) and TRegEx.IsMatch(pLines[J], '^\s*///') do
      begin
        First:= J;
        Dec(J);
      end;
      if First <> I then
        Result:= First + 1;
      Exit;
    end;
end;

function Drift(const pDb, pWork, pQname: string; out pRc: Integer): string;
begin
  var R: TDLProcResult:= T5S2.Spawn(['doc-drift', '--qname', pQname, '--db', pDb, '--json'], pWork);
  pRc:= R.ExitCode;
  Result:= R.StdOut;
end;

function BlockOf(const pFile, pPattern: string): string;
begin
  Result:= TD2.BlockAbove(TFile.ReadAllLines(pFile), pPattern);
end;

procedure TDLT5as2DriftFixableTest.Expect(const pKey: string);
begin
  Assert.IsTrue(FRec.Passed(pKey), FRec.Detail(pKey));
end;

procedure TDLT5as2DriftFixableTest.SetupFixture;
begin
  FRec:= TD2Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5as2driftfix', ['tests\autodoc\fixtures\docp3\driftfixable.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'driftfixable.pas');
  var Db: string:= TPath.Combine(FWork, 'docp3driftfixable.sqlite');
  FRec.Check('IndexExitsZero', TFX.Index(Src, Db, FWork).ExitCode = 0);
  var SrcText: string:= TFile.ReadAllText(Target);
  var NoMinBody: string:= ImplBody(SrcText, 'NoMinableReturn');
  var BlankBody: string:= ImplBody(SrcText, 'BlankReturnsSlot');
  FRec.Check('FixtureBodiesLocated', (NoMinBody <> '') and (BlankBody <> ''));
  FRec.Check('FixtureNoMinBody', (NoMinBody <> '') and not TRegEx.IsMatch(NoMinBody, '(?i)Result\s*:=') and not TRegEx.IsMatch(NoMinBody, '(?i)\bExit\('), NoMinBody);
  FRec.Check('FixtureBlankBody', (BlankBody <> '') and TRegEx.IsMatch(BlankBody, '(?i)Result\s*:='), BlankBody);

  var Rc: Integer;
  var Minable: string:= Drift(Db, FWork, 'driftfixable.MinableReturn', Rc);
  FRec.Check('MinableDriftExit', Rc = 0);
  FRec.Check('MinableFixable', T5S2.DriftCount(Minable, KIND_VALUE, True, False) > 0, Minable);
  var NoMin: string:= Drift(Db, FWork, 'driftfixable.NoMinableReturn', Rc);
  FRec.Check('NoMinDriftExit', Rc = 0);
  FRec.Check('NoMinReportOnly', T5S2.DriftCount(NoMin, KIND_VALUE, False, False) > 0, NoMin);
  var Blank: string:= Drift(Db, FWork, 'driftfixable.BlankReturnsSlot', Rc);
  FRec.Check('BlankDriftExit', Rc = 0);
  FRec.Check('BlankReportOnly', T5S2.DriftCount(Blank, KIND_VALUE, False, False) > 0, Blank);
  var Marked: string:= Drift(Db, FWork, 'driftfixable.MarkedReturns', Rc);
  FRec.Check('MarkedDriftExit', Rc = 0);
  FRec.Check('MarkedEmitsRow', T5S2.DriftCount(Marked, '', False, True) >= 1, Marked);
  FRec.Check('MarkedLacksKind', T5S2.DriftCount(Marked, KIND_VALUE, False, True) = 0, Marked);

  var RemarksLine: Integer:= DocStartLine(TFile.ReadAllLines(Target), '^procedure RemarksOnlyStaleFacts;');
  FRec.Check('RemarksOnlyLocated', RemarksLine > 0, 'line=' + IntToStr(RemarksLine));
  var Lint: TDLProcResult:= T5S2.Spawn(['lint-all', '--db', Db, '--json'], FWork);
  FRec.Check('LintAllExitsOne', Lint.ExitCode = 1, 'exit=' + IntToStr(Lint.ExitCode));
  var Stale: Integer:= 0;
  var Anchored: Integer:= 0;
  for var F: TDLFinding in TD2.FindingsOf(Lint.StdOut).Items do
    if (F.Rule = 'doc-engine-refresh') and F.Message.Contains(STALE_MSG) then
    begin
      Inc(Stale);
      if F.FilePath.EndsWith('driftfixable.pas') and (F.StartLine = RemarksLine) then
        Inc(Anchored);
    end;
  FRec.Check('StaleBlockReported', Stale >= 1, 'doc-engine-refresh stale findings=' + IntToStr(Stale));
  FRec.Check('StaleBlockAnchored', Anchored >= 1, 'expected doc line ' + IntToStr(RemarksLine));

  var NoMinBefore: string:= BlockOf(Target, PAT_NOMIN);
  var BlankBefore: string:= BlockOf(Target, PAT_BLANK);
  var MarkedBefore: string:= BlockOf(Target, PAT_MARKED);
  FRec.Check('PreApplyLocated', (NoMinBefore <> '') and (BlankBefore <> '') and (MarkedBefore <> ''));
  FRec.Check('FixApplyExitsZero', T5S2.Spawn(['lint-all', '--db', Db, '--fix', '--apply', '--no-compile-gate', '--no-backup'], FWork).ExitCode = 0);
  var MinableAfter: string:= BlockOf(Target, PAT_MINABLE);
  FRec.Check('MinableGainedReturns', MinableAfter.Contains('<returns><!-- drag-lint:auto -->'), MinableAfter);
  FRec.Check('MinableMinedCase', MinableAfter.Contains('IntToStr(Key)'), MinableAfter);
  FRec.Check('NoMinByteIdentical', BlockOf(Target, PAT_NOMIN) = NoMinBefore);
  FRec.Check('BlankByteIdentical', BlockOf(Target, PAT_BLANK) = BlankBefore);
  FRec.Check('MarkedByteIdentical', BlockOf(Target, PAT_MARKED) = MarkedBefore);
  FRec.Check('StaleFactGone', not TFile.ReadAllText(Target).Contains('NoSuchCallerAnyMore'));

  FRec.Check('ReindexExitsZero', TFX.Index(Src, Db, FWork).ExitCode = 0);
  Minable:= Drift(Db, FWork, 'driftfixable.MinableReturn', Rc);
  FRec.Check('MinableDrift2Exit', Rc = 0);
  FRec.Check('MinableDischarged', T5S2.DriftCount(Minable, KIND_VALUE, False, True) = 0, Minable);
  NoMin:= Drift(Db, FWork, 'driftfixable.NoMinableReturn', Rc);
  FRec.Check('NoMinDrift2Exit', Rc = 0);
  FRec.Check('NoMinStillReported', T5S2.DriftCount(NoMin, KIND_VALUE, False, False) > 0, NoMin);
  FRec.Check('NoMinZeroFixable', T5S2.DriftCount(NoMin, '', True, False) = 0, NoMin);
  var Bytes1: TArray<Byte>:= TFile.ReadAllBytes(Target);
  FRec.Check('SecondFixExitsZero', T5S2.Spawn(['lint-all', '--db', Db, '--fix', '--apply', '--no-compile-gate', '--no-backup'], FWork).ExitCode = 0);
  FRec.Check('SecondFixIdentical', T5S2.SameBytes(Bytes1, TFile.ReadAllBytes(Target)));
  FRec.Check('EncodingAscii', TD2.IsAscii(Target));
end;

procedure TDLT5as2DriftFixableTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as2DriftFixableTest.IndexExitsZero;
begin
  Expect('IndexExitsZero');
end;

procedure TDLT5as2DriftFixableTest.FixtureBodiesLocated;
begin
  Expect('FixtureBodiesLocated');
end;

procedure TDLT5as2DriftFixableTest.FixtureNoMinBody;
begin
  Expect('FixtureNoMinBody');
end;

procedure TDLT5as2DriftFixableTest.FixtureBlankBody;
begin
  Expect('FixtureBlankBody');
end;

procedure TDLT5as2DriftFixableTest.MinableDriftExit;
begin
  Expect('MinableDriftExit');
end;

procedure TDLT5as2DriftFixableTest.MinableFixable;
begin
  Expect('MinableFixable');
end;

procedure TDLT5as2DriftFixableTest.NoMinDriftExit;
begin
  Expect('NoMinDriftExit');
end;

procedure TDLT5as2DriftFixableTest.NoMinReportOnly;
begin
  Expect('NoMinReportOnly');
end;

procedure TDLT5as2DriftFixableTest.BlankDriftExit;
begin
  Expect('BlankDriftExit');
end;

procedure TDLT5as2DriftFixableTest.BlankReportOnly;
begin
  Expect('BlankReportOnly');
end;

procedure TDLT5as2DriftFixableTest.MarkedDriftExit;
begin
  Expect('MarkedDriftExit');
end;

procedure TDLT5as2DriftFixableTest.MarkedEmitsRow;
begin
  Expect('MarkedEmitsRow');
end;

procedure TDLT5as2DriftFixableTest.MarkedLacksKind;
begin
  Expect('MarkedLacksKind');
end;

procedure TDLT5as2DriftFixableTest.RemarksOnlyLocated;
begin
  Expect('RemarksOnlyLocated');
end;

procedure TDLT5as2DriftFixableTest.LintAllExitsOne;
begin
  Expect('LintAllExitsOne');
end;

procedure TDLT5as2DriftFixableTest.StaleBlockReported;
begin
  Expect('StaleBlockReported');
end;

procedure TDLT5as2DriftFixableTest.StaleBlockAnchored;
begin
  Expect('StaleBlockAnchored');
end;

procedure TDLT5as2DriftFixableTest.PreApplyLocated;
begin
  Expect('PreApplyLocated');
end;

procedure TDLT5as2DriftFixableTest.FixApplyExitsZero;
begin
  Expect('FixApplyExitsZero');
end;

procedure TDLT5as2DriftFixableTest.MinableGainedReturns;
begin
  Expect('MinableGainedReturns');
end;

procedure TDLT5as2DriftFixableTest.MinableMinedCase;
begin
  Expect('MinableMinedCase');
end;

procedure TDLT5as2DriftFixableTest.NoMinByteIdentical;
begin
  Expect('NoMinByteIdentical');
end;

procedure TDLT5as2DriftFixableTest.BlankByteIdentical;
begin
  Expect('BlankByteIdentical');
end;

procedure TDLT5as2DriftFixableTest.MarkedByteIdentical;
begin
  Expect('MarkedByteIdentical');
end;

procedure TDLT5as2DriftFixableTest.StaleFactGone;
begin
  Expect('StaleFactGone');
end;

procedure TDLT5as2DriftFixableTest.ReindexExitsZero;
begin
  Expect('ReindexExitsZero');
end;

procedure TDLT5as2DriftFixableTest.MinableDrift2Exit;
begin
  Expect('MinableDrift2Exit');
end;

procedure TDLT5as2DriftFixableTest.MinableDischarged;
begin
  Expect('MinableDischarged');
end;

procedure TDLT5as2DriftFixableTest.NoMinDrift2Exit;
begin
  Expect('NoMinDrift2Exit');
end;

procedure TDLT5as2DriftFixableTest.NoMinStillReported;
begin
  Expect('NoMinStillReported');
end;

procedure TDLT5as2DriftFixableTest.NoMinZeroFixable;
begin
  Expect('NoMinZeroFixable');
end;

procedure TDLT5as2DriftFixableTest.SecondFixExitsZero;
begin
  Expect('SecondFixExitsZero');
end;

procedure TDLT5as2DriftFixableTest.SecondFixIdentical;
begin
  Expect('SecondFixIdentical');
end;

procedure TDLT5as2DriftFixableTest.EncodingAscii;
begin
  Expect('EncodingAscii');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2DriftFixableTest);

end.
