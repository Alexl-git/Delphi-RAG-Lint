unit DLT.Dlbattery.Checks;

/// <summary>The lists of check names: a check that is gone or renamed makes a run red, evidence a caller names stays as it is, skips are counted by reason.</summary>
/// <remarks>The end-to-end tests start DLBattery.exe on category hygplant of this tester with the lists in a scratch folder. Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>Names, lists and their comparison.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryChecksTest = class
  strict private
    class function RunPlant(const pChecksDir: string; const pMore: array of string): TDLProcResult;
  public
    /// <summary>The running number at the end of a case name is no part of the check. Control: a number that is part of the label stays.</summary>
    [Test] procedure RunningNumberIsNoPartOfTheName;
    /// <summary>A written list reads back as the same names, twins included; the order of the input does not matter.</summary>
    [Test] procedure ListReadsBackAsWritten;
    /// <summary>A name that did not run is lost, a renamed one is lost and new, one of two equal names is lost. Control: a case added in the middle, which
    /// renumbers those after it, loses nothing.</summary>
    [Test] procedure CompareNamesTheLoss;
    /// <summary>A check of two categories is expected once when one process runs both.</summary>
    [Test] procedure UnionExpectsASharedCheckOnce;
    /// <summary>Skips are counted by their text, the most frequent first; passes and failures are not in it.</summary>
    [Test] procedure SkipsAreCountedByReason;
    /// <summary>End to end: --update-checks writes the list and the next run is green; with one check planted into the list the run is red (exit 1), names it as
    /// Lost and counts it as failed; a run of a single test does not compare; --update-checks takes the plant out again and says so.</summary>
    [Test] procedure PlantedLossMakesTheRunRed;
    /// <summary>A check that is in no list is named with the command that adds it, and the run stays green.</summary>
    [Test] procedure UnlistedCheckIsNamed;
    /// <summary>`run` with a name that selects nothing ends with exit 5 and names it: alone, beside a good name in one --run or in two, as category and as
    /// area. Control: the good name alone is green.</summary>
    [Test] procedure WrongNameHasItsOwnExitCode;
    /// <summary>--categories beside --run or --include would be ignored: refused, exit 2.</summary>
    [Test] procedure CategoriesBesideRunIsRefused;
    /// <summary>A tester that writes nothing after its start is ended and started once more: the run is green and names it. One that is silent twice is a failure
    /// (exit 2) that says so. Control: a tester that speaks starts once.</summary>
    [Test] procedure SilentTesterIsStartedOnceMore;
    /// <summary>The lists of the repo are those of this tester, category by category: a check taken out or renamed, one that was added and not listed, and a
    /// list without a category are each named. Runs no check, so it sees the areas that cannot run here too.</summary>
    [Test] procedure ListsMatchTheTester;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLB.Checks,
  DLB.TestXml,
  DLB.Tester,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  PLANT_CATEGORY = 'hygplant';
  PLANTED = 'THygPlantTests.LostOnPurpose';
  RUN_LIMIT_MS = 180000;

class function TDLTDlbatteryChecksTest.RunPlant(const pChecksDir: string; const pMore: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--tester', TPath.GetFileNameWithoutExtension(ParamStr(0)),
    '--exe', TDLPaths.EngineExe, '--checks-dir', pChecksDir];
  for var S: string in pMore do A:= A + [S];
  Result:= RunDLBattery(A, '', RUN_LIMIT_MS);
end;

procedure TDLTDlbatteryChecksTest.RunningNumberIsNoPartOfTheName;
begin
  Assert.AreEqual('TFoo.Bar.a case', TDLBChecks.Key('TFoo.Bar.a case (07)'));
  Assert.AreEqual('TFoo.Bar.a case', TDLBChecks.Key('TFoo.Bar.a case (123)'));
  Assert.AreEqual('TFoo.Bar.exit (2)', TDLBChecks.Key('TFoo.Bar.exit (2)'), 'control: one digit is no running number');
  Assert.AreEqual('TFoo.Bar.(07) first', TDLBChecks.Key('TFoo.Bar.(07) first'), 'control: only at the end');
end;

procedure TDLTDlbatteryChecksTest.ListReadsBackAsWritten;
begin
  var Names: TArray<string>:= ['TB.Two.x (02)', 'TA.One', 'TB.Two.x (03)', 'TB.Two.a: "b" @c (01)', 'no fixture'];
  var Text: string:= TDLBChecks.Format(Names);
  Assert.AreEqual(Text, TDLBChecks.Format([Names[4], Names[3], Names[2], Names[1], Names[0]]), 'the order of the run does not matter');
  Assert.AreEqual('TA.One|TB.Two.a: "b" @c|TB.Two.x|TB.Two.x|no fixture', string.Join('|', TDLBChecks.Parse(Text)));
  Assert.IsTrue(Text.Contains('@TB.Two'#13#10#9'.a: "b" @c'#13#10), 'the cases stand below their test; ' + Text);
end;

procedure TDLTDlbatteryChecksTest.CompareNamesTheLoss;
begin
  var D: TDLBCheckDiff:= TDLBChecks.Compare(['T.A.x', 'T.A.y', 'T.B', 'T.C.z', 'T.C.z'], TDLBChecks.Keys(['T.A.x (01)', 'T.A.why (02)', 'T.C.z (01)']));
  Assert.AreEqual('T.A.y|T.B|T.C.z', string.Join('|', D.Lost));
  Assert.AreEqual('T.A.why', string.Join('|', D.Unlisted));
  D:= TDLBChecks.Compare(['T.A.row (22)'], TDLBChecks.Parse(TDLBChecks.Format(['T.A.row (22) (07)'])));
  Assert.AreEqual(0, Integer(Length(D.Lost) + Length(D.Unlisted)), 'a label that ends in a number itself');
  D:= TDLBChecks.Compare(['T.A.x', 'T.A.y'], TDLBChecks.Keys(['T.A.x (01)', 'T.A.new (02)', 'T.A.y (03)']));
  Assert.AreEqual(0, Integer(Length(D.Lost)), 'control: a new number is no loss');
end;

procedure TDLTDlbatteryChecksTest.UnionExpectsASharedCheckOnce;
begin
  Assert.AreEqual('T.A|T.B|T.B|T.C', string.Join('|', TDLBChecks.Union([['T.A', 'T.B', 'T.B'], ['T.B', 'T.C']])));
end;

procedure TDLTDlbatteryChecksTest.SkipsAreCountedByReason;

  function C(pVerdict: TDLBVerdict; const pText: string): TDLBTestCase;
  begin
    Result:= Default(TDLBTestCase);
    Result.Verdict:= pVerdict;
    Result.Text:= pText;
  end;

begin
  Assert.AreEqual('    2 x SKIP: no b|    1 x (no reason given)|    1 x SKIP: no a',
    string.Join('|', TDLBTestXml.SkipReasons([C(tvSkip, 'SKIP: no a'), C(tvSkip, 'SKIP: no b'), C(tvPass, ''), C(tvFail, 'red'), C(tvSkip, 'SKIP: no b'), C(tvSkip, '')])));
end;

procedure TDLTDlbatteryChecksTest.SilentTesterIsStartedOnceMore;
const
  ENV_PLANT = 'DLTESTER_PLANT_SILENCE';
  ENV_LIMIT = 'DLBATTERY_SILENT_START_S';
begin
  var Dir: string:= TDLTemp.NewTestDir('DlbChecks', 'silent');
  var Lists: string:= TPath.Combine(Dir, 'lists');
  TDirectory.CreateDirectory(Lists);
  var R: TDLProcResult:= RunPlant(Lists, ['--categories', PLANT_CATEGORY, '--update-checks']);
  Assert.AreEqual(0, R.ExitCode, 'the list is written; ' + R.Both);
  SetEnvironmentVariable(ENV_PLANT, PChar(Dir));
  SetEnvironmentVariable(ENV_LIMIT, '100'); { more than a start takes on a full machine: the second tester has to speak in time }
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'once.txt'), '');
    R:= RunPlant(Lists, ['--categories', PLANT_CATEGORY]);
    Assert.AreEqual(0, R.ExitCode, 'the second start does the work; ' + R.Both);
    Assert.IsTrue(R.Both.Contains('RESTARTED ') and R.Both.Contains('shard ' + PLANT_CATEGORY + ' was started twice'), 'and the report says so; ' + R.Both);
    TFile.WriteAllText(TPath.Combine(Dir, 'always.txt'), '');
    SetEnvironmentVariable(ENV_LIMIT, '5'); { here nobody speaks }
    R:= RunPlant(Lists, ['--categories', PLANT_CATEGORY]);
    Assert.AreEqual(2, R.ExitCode, 'silent twice; ' + R.Both);
    Assert.IsTrue(R.Both.Contains('it hangs before its first line'), R.Both);
    TFile.Delete(TPath.Combine(Dir, 'always.txt'));
    SetEnvironmentVariable(ENV_LIMIT, '100');
    R:= RunPlant(Lists, ['--categories', PLANT_CATEGORY]);
    Assert.AreEqual(0, R.ExitCode, 'control: ' + R.Both);
    Assert.IsFalse(R.Both.Contains('RESTARTED '), 'control: a tester that speaks starts once; ' + R.Both);
  finally
    SetEnvironmentVariable(ENV_PLANT, nil);
    SetEnvironmentVariable(ENV_LIMIT, nil);
  end;
end;

procedure TDLTDlbatteryChecksTest.PlantedLossMakesTheRunRed;
begin
  var Dir: string:= TDLTemp.NewTestDir('DlbChecks', 'planted');
  var List: string:= TDLBChecks.FileOf(Dir, PLANT_CATEGORY);
  var R: TDLProcResult:= RunPlant(Dir, ['--categories', PLANT_CATEGORY, '--update-checks']);
  Assert.AreEqual(0, R.ExitCode, 'the list is written; ' + R.Both);
  var Text: string:= TFile.ReadAllText(List);
  R:= RunPlant(Dir, ['--categories', PLANT_CATEGORY]);
  Assert.AreEqual(0, R.ExitCode, 'control: with its own list the category is green; ' + R.Both);
  Assert.IsFalse(R.Both.Contains('in no list'), 'control: and complete; ' + R.Both);
  TFile.WriteAllText(List, Text + '@' + PLANTED + #13#10#9'.x'#13#10, TEncoding.ASCII);
  R:= RunPlant(Dir, ['--categories', PLANT_CATEGORY]);
  Assert.AreEqual(1, R.ExitCode, 'a listed check that did not run is red; ' + R.Both);
  Assert.IsTrue(R.Both.Contains('[FAIL] ' + PLANTED + '.x') and R.Both.Contains('has no result: lost, renamed'), 'it is named; ' + R.Both);
  Assert.IsTrue(R.Both.Contains(' fail=1 '), 'and counted; ' + R.Both);
  R:= RunPlant(Dir, ['--run', 'DLT.Hyg.Plant.THygPlantTests.Slow1']);
  Assert.IsFalse(R.Both.Contains(PLANTED), 'control: a run of one test misses nothing; ' + R.Both);
  R:= RunPlant(Dir, ['--categories', PLANT_CATEGORY, '--update-checks']);
  Assert.IsTrue(R.Both.Contains('CHECK REMOVED ' + PLANTED + '.x'), 'the update says what it takes out; ' + R.Both);
  Assert.AreEqual(Text, TFile.ReadAllText(List), 'and the list is the first one again');
end;

procedure TDLTDlbatteryChecksTest.UnlistedCheckIsNamed;
begin
  var Dir: string:= TDLTemp.NewTestDir('DlbChecks', 'unlisted');
  TFile.WriteAllText(TDLBChecks.FileOf(Dir, PLANT_CATEGORY), '# empty'#13#10, TEncoding.ASCII);
  var R: TDLProcResult:= RunPlant(Dir, ['--categories', PLANT_CATEGORY]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsTrue(R.Both.Contains(' check(s) of ' + PLANT_CATEGORY + ' are in no list') and R.Both.Contains('--update-checks --categories ' + PLANT_CATEGORY), R.Both);
end;

procedure TDLTDlbatteryChecksTest.WrongNameHasItsOwnExitCode;
const
  GOOD = 'DLT.SelfTest.RunNameFilter.TDLRunNameFilterCases';
  WRONG = 'DLT.No.Such';
  WRONG_AREA = 'nosucharea';
begin
  var Dir: string:= TDLTemp.NewTestDir('DlbChecks', 'wrongname');
  var R: TDLProcResult:= RunPlant(Dir, ['--run', GOOD]);
  Assert.AreEqual(0, R.ExitCode, 'control; ' + R.Both);
  var Cases: TArray<TArray<string>>:= [['--run', WRONG], ['--run', GOOD + ',' + WRONG], ['--run', WRONG, '--run', GOOD],
    ['--categories', WRONG_AREA], ['--categories', PLANT_CATEGORY + ',' + WRONG_AREA], ['--include', PLANT_CATEGORY + ',' + WRONG_AREA]];
  for var C: TArray<string> in Cases do
  begin
    R:= RunPlant(Dir, C);
    Assert.AreEqual(DLB_EXIT_NO_MATCH, Integer(R.ExitCode), string.Join(' ', C) + '; ' + R.Both);
    Assert.Contains(R.Both, if C[0] = '--run' then '--run:' + WRONG + ' selects no test' else WRONG_AREA);
  end;
end;

procedure TDLTDlbatteryChecksTest.CategoriesBesideRunIsRefused;
const
  EXIT_REFUSED = 2;
begin
  var R: TDLProcResult:= RunPlant(TDLTemp.NewTestDir('DlbChecks', 'both'), ['--categories', PLANT_CATEGORY, '--include', PLANT_CATEGORY, '--plan-only']);
  Assert.AreEqual(EXIT_REFUSED, Integer(R.ExitCode), R.Both);
  Assert.Contains(R.Both, '--categories');
end;

procedure TDLTDlbatteryChecksTest.ListsMatchTheTester;
const
  SHOWN = 10;
begin
  var Now: string:= TDLTemp.NewTestDir('DlbChecks', 'now');
  var R: TDLProcResult:= RunPlant(Now, ['--update-checks']);
  Assert.AreEqual(0, R.ExitCode, 'premise: the tester names its checks; ' + R.Both);
  var Dir: string:= TDLBChecks.Dir(TDLPaths.RepoRoot);
  var Files: TArray<string>:= TDirectory.GetFiles(Now, '*.txt');
  Assert.IsTrue(Length(Files) > 1, 'premise: more than one category');
  var Bad: TArray<string>:= nil;
  for var F: string in Files do
  begin
    var Category: string:= TPath.GetFileNameWithoutExtension(F);
    var Mine: string:= TDLBChecks.FileOf(Dir, Category);
    var Listed: TArray<string>:= if TFile.Exists(Mine) then TDLBChecks.Parse(TFile.ReadAllText(Mine, TEncoding.UTF8)) else nil;
    var D: TDLBCheckDiff:= TDLBChecks.Compare(Listed, TDLBChecks.Parse(TFile.ReadAllText(F, TEncoding.UTF8)));
    for var N: string in D.Lost do Bad:= Bad + [Category + ' lost: ' + N];
    for var N: string in D.Unlisted do Bad:= Bad + [Category + ' not listed: ' + N];
  end;
  for var F: string in TDirectory.GetFiles(Dir, '*.txt') do
    if not TFile.Exists(TPath.Combine(Now, ExtractFileName(F))) then Bad:= Bad + ['no test has the category of ' + F];
  Assert.AreEqual('', string.Join(sLineBreak, Copy(Bad, 0, SHOWN)), Format('%d difference(s); when they are meant: DLBattery.exe run --update-checks, then read the diff', [Length(Bad)]));
end;
initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryChecksTest);

end.