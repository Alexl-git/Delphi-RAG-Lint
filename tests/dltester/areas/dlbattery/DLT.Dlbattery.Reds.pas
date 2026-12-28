unit DLT.Dlbattery.Reds;

/// <summary>A failed test is shown in one line with the test, what was expected, what came and the source line; all of them once more at the end and in a file of their own.</summary>
/// <remarks>White-box on DLB.Reds; the run uses the category hygplant with a planted wrong number. Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>How reds are reported.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryRedsTest = class
  public
    /// <summary>The texts of DUnitX are taken apart; one that names no expectation is shown whole.</summary>
    /// <param name="pOutcome">Result word.</param>
    /// <param name="pText">Failure text.</param>
    /// <param name="pExpected">What was expected.</param>
    /// <param name="pGot">What came.</param>
    /// <param name="pNote">What the test adds.</param>
    [Test]
    [TestCase('Equal', 'Failure;Expected [388] but got [368] controls outside;388;368;controls outside', ';')]
    [TestCase('Brackets', 'Failure;Expected [a[0]] but got [b[1]] x;a[0];b[1];x', ';')]
    [TestCase('Empty', 'Failure;Expected [] but got [folder] left;;folder;left', ';')]
    [TestCase('Array', 'Failure;Arrays are different at position [2]. Expected [a] but got [b] ;a;b;Arrays are different at position [2].', ';')]
    [TestCase('NotEqual', 'Failure;Expected [0] equals actual [0] the bar is gone;not [0];0;the bar is gone', ';')]
    [TestCase('IsTrue', 'Failure;Condition is False when True expected. [the menu is there];True;False;the menu is there', ';')]
    [TestCase('IsFalse', 'Failure;Condition is True when False expected. it lives;False;True;it lives', ';')]
    [TestCase('Contains', 'Failure;[abc] does not contain [x] why;contain [x];abc;why', ';')]
    [TestCase('Nil', 'Failure;Object is Nil when Not Nil expected. no form;Not Nil;Nil;no form', ';')]
    [TestCase('Exception', 'Error;Access violation;no exception;Access violation;', ';')]
    [TestCase('Lost', 'Lost;not in the results;a result;none;not in the results', ';')]
    [TestCase('Other', 'Failure;three of nine are red;;three of nine are red;', ';')]
    procedure TextIsTakenApart(const pOutcome, pText, pExpected, pGot, pNote: string);
    /// <summary>The place is the line of the method in its unit, also for a named case. Controls: a class that is nowhere has none; the name of a dead shard has none.</summary>
    [Test] procedure PlaceIsTheLineOfTheMethod;
    /// <summary>A run with one wrong number: the first line holds all four facts, the red list stands after the totals and before the verdict, and the file holds the
    /// red only. Control: a green run writes the named file empty and no list.</summary>
    [Test] procedure RedsAreListedAtTheEnd;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLB.Reds,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp;

procedure TDLTDlbatteryRedsTest.TextIsTakenApart(const pOutcome, pText, pExpected, pGot, pNote: string);
begin
  var T: TDLBRedText:= TDLBReds.Split(pOutcome, pText);
  Assert.AreEqual(pExpected, T.Expected, 'expected');
  Assert.AreEqual(pGot, T.Got, 'got');
  Assert.AreEqual(pNote, T.Note, 'note');
end;

procedure TDLTDlbatteryRedsTest.PlaceIsTheLineOfTheMethod;
const
  UNIT_FILE = 'tests\dltester\areas\dlbattery\DLT.Dlbattery.Reds.pas';
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(UNIT_FILE));
  for var Name: string in ['PlaceIsTheLineOfTheMethod', 'TextIsTakenApart.Equal(1,2)'] do
  begin
    var At: string:= TDLBReds.Where(ClassName + '.' + Name, TDLPaths.RepoRoot);
    Assert.IsTrue(At.StartsWith(UNIT_FILE + ':'), At);
    Assert.Contains(Lines[At.Substring(UNIT_FILE.Length + 1).ToInteger - 1], 'procedure ' + ClassName + '.' + Name.Split(['.'])[0]);
  end;
  Assert.AreEqual('', TDLBReds.Where('TNoSuchClassAnywhere.Test', TDLPaths.RepoRoot), 'control');
  Assert.AreEqual('', TDLBReds.Where('tests', TDLPaths.RepoRoot), 'control: no method');
end;

procedure TDLTDlbatteryRedsTest.RedsAreListedAtTheEnd;
const
  RED_VAR = 'DLTESTER_PLANT_RED';
  LIMIT_MS = 300_000;
  SHOWN = 'THygPlantTests\.Slow1  expected: 388 \| got: 368 \| planted \| tests\\dltester\\areas\\hyg\\DLT\.Hyg\.Plant\.pas:\d+';
begin
  var F: string:= TPath.Combine(TDLTemp.NewTestDir('DlbReds', 'run'), 'reds.txt');
  for var Red: Boolean in [True, False] do
  begin
    SetEnvironmentVariable(RED_VAR, if Red then PChar('1') else nil);
    var R: TDLProcResult;
    try
      R:= RunDLBattery(['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--tester', TPath.GetFileNameWithoutExtension(ParamStr(0)), '--exe', TDLPaths.EngineExe,
        '--include', 'hygplant', '--reds-file', F], '', LIMIT_MS);
    finally
      SetEnvironmentVariable(RED_VAR, nil);
    end;
    var Text: string:= TFile.ReadAllText(F);
    if not Red then
    begin
      Assert.AreEqual(0, R.ExitCode, 'control; ' + R.Both);
      Assert.AreEqual('', Text.Trim, 'control: the old file does not stay');
      Assert.DoesNotContain(R.StdOut, '=== RED');
      Continue;
    end;
    Assert.AreEqual(1, R.ExitCode, R.Both);
    Assert.IsMatch('\[FAIL\] ' + SHOWN, R.StdOut);
    Assert.IsMatch('(?s) shard=hygplant tests=6 .*=== RED: 1 ===\r?\nRED ' + SHOWN + '.*\r?\nFAIL\r?\n', R.StdOut);
    Assert.IsMatch('^' + SHOWN + '\r?\n +Fail\w*: Expected \[388\] but got \[368\] planted\s*$', Text);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryRedsTest);

end.