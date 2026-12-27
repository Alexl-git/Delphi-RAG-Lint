unit DLT.SelfTest.RunNameFilter;

/// <summary>Pins the tester's --run filter (DLT.NameFilter): a name selects what it names whole, never a longer
/// sibling that starts with the same letters (the DUnitX that ships with Delphi 13 matched by prefix).</summary>
/// <remarks>New contract, no PowerShell twin. Category selftest. The end-to-end test starts this very exe with a
/// cut-off name; the child selects only the pure TDLRunNameFilterCases fixture, which does not spawn, so there is no recursion.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Whole-segment matching rule (pure; the child process of the end-to-end test runs only this fixture).</summary>
  [TestFixture]
  [Category('selftest')]
  TDLRunNameFilterCases = class
  public
    /// <summary>SelectsWhole: equal, '.', '(' and '&lt;' continue a name; letters do not; case is ignored.</summary>
    [Test] procedure SegmentCases;
  end;

  /// <summary>--run end to end: this exe started with a cut-off fixture name.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLRunNameFilterE2E = class
  public
    /// <summary>A cut-off fixture name given to --run selects 0 tests; the whole test name selects 1 (positive control).</summary>
    [Test] procedure CutOffNameSelectsNothing;
    /// <summary>A name or category without a test ends with exit code 5 (not 1, a failed test) and is named, also beside one that has tests.</summary>
    /// <param name="pArg">The option given to the child.</param>
    /// <param name="pNamed">What the error line names.</param>
    [Test]
    [TestCase('Name', '--run:DLT.No.Such|--run:DLT.No.Such selects no test', '|')]
    [TestCase('NameBesideAGoodOne', '--run:DLT.SelfTest.RunNameFilter.TDLRunNameFilterCases,DLT.No.Such|--run:DLT.No.Such selects no test', '|')]
    [TestCase('Category', '--include:nosucharea|--include:nosucharea selects no test', '|')]
    [TestCase('TwoWordsAreNoCategory', '--include:nosuch area|no test ran', '|')]
    procedure NothingSelectedIsAnError(const pArg, pNamed: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.NameFilter,
  DLT.Process;

const
  CUT_OFF = 3;  { letters cut from the end of the fixture name }
  EXIT_NO_MATCH = 5;
  FIXTURE_NAME = 'DLT.SelfTest.RunNameFilter.TDLRunNameFilterCases';

procedure TDLRunNameFilterCases.SegmentCases;
begin
  Assert.IsTrue(TDLNameFilter.SelectsWhole('A.B', 'A.B'), 'equal');
  Assert.IsTrue(TDLNameFilter.SelectsWhole('A.B', 'A.B.C'), 'dot continues');
  Assert.IsTrue(TDLNameFilter.SelectsWhole('A.B.C', 'A.B.C(1,2)'), 'a test case continues its test');
  Assert.IsTrue(TDLNameFilter.SelectsWhole('A.B', 'A.B<System.Integer>'), 'generic arguments continue a fixture');
  Assert.IsTrue(TDLNameFilter.SelectsWhole('a.b', 'A.B.C'), 'case-insensitive');
  Assert.IsFalse(TDLNameFilter.SelectsWhole('A.B', 'A.BC'), 'a longer sibling is not selected');
  Assert.IsFalse(TDLNameFilter.SelectsWhole('A.Bc', 'A.B'), 'a name longer than the full name');
  Assert.IsFalse(TDLNameFilter.SelectsWhole('', 'A.B'), 'empty name selects nothing');
end;

procedure TDLRunNameFilterE2E.CutOffNameSelectsNothing;
begin
  var Cut: TDLProcResult:= TDLProcess.Run(ParamStr(0), ['--run:' + Copy(FIXTURE_NAME, 1, Length(FIXTURE_NAME) - CUT_OFF), '--exitbehavior:Continue']);
  var Found: TMatch:= TRegEx.Match(Cut.Both, 'Tests Found\s*:\s*(\d+)');
  Assert.IsTrue(Found.Success, 'child printed a summary: ' + Cut.Both);
  Assert.AreEqual('0', Found.Groups[1].Value, 'cut-off name selects no test');
  Assert.AreEqual(EXIT_NO_MATCH, Cut.ExitCode, 'a run of no test is an error');
  var Whole: TDLProcResult:= TDLProcess.Run(ParamStr(0), ['--run:' + FIXTURE_NAME, '--exitbehavior:Continue']);
  Found:= TRegEx.Match(Whole.Both, 'Tests Found\s*:\s*(\d+)');
  Assert.AreEqual('1', Found.Groups[1].Value, 'the whole fixture name selects exactly its one test (positive control)');
  Assert.AreEqual(0, Whole.ExitCode, 'child passed');
end;

procedure TDLRunNameFilterE2E.NothingSelectedIsAnError(const pArg, pNamed: string);
begin
  var Child: TDLProcResult:= TDLProcess.Run(ParamStr(0), [pArg, '--exitbehavior:Continue']);
  Assert.AreEqual(EXIT_NO_MATCH, Child.ExitCode, Child.Both);
  Assert.Contains(Child.Both, 'DLTester1: ERROR ' + pNamed);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLRunNameFilterCases);
  TDUnitX.RegisterTestFixture(TDLRunNameFilterE2E);

end.
