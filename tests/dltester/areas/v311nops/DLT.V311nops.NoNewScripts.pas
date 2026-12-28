unit DLT.V311nops.NoNewScripts;

/// <summary>No test of this repository is a PowerShell script any more, and none comes back.</summary>
/// <remarks>The list of scripts that may stand in a test folder is tests\PS-TEST-EXCEPTIONS.txt: path or path pattern, TAB, reason.
/// Scripts that are tools (build, release, measurements, chart code) are not tests and not on it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Looks at every script git knows.</summary>
  [TestFixture]
  [Category('v311nops')]
  TV311NoNewScriptsTest = class
  public
    /// <summary>Every script that is a test by its folder or its name is on the list of exceptions.</summary>
    [Test]
    procedure NoScriptIsATest;
    /// <summary>Every row of the list has a reason and still names a script.</summary>
    [Test]
    procedure EveryExceptionIsNeeded;
    /// <summary>A new script in a test folder, or with the name of a test, is found; a tool and a script on the list are not.</summary>
    [Test]
    procedure ANewScriptIsFound;
  end;

implementation

uses
  System.IOUtils,
  System.Masks,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Paths,
  DLT.Process;

const
  LIST_FILE = 'tests\PS-TEST-EXCEPTIONS.txt';
  { a folder of tests, or a name that says so }
  TEST_PATTERN = '(^|/)tests?/|(^|/)(run_|drive-|test[-_.])[^/]*$|[-_](smoke|guard|tests?|selftest|loop)\.ps1$';

type
  TException = record
    Pattern: string;
    Reason: string;
  end;

function ExceptionsIn(const pText: string): TArray<TException>;
begin
  Result:= nil;
  for var Line: string in pText.Split([#10]) do
  begin
    if (Line.Trim = '') or Line.StartsWith('#') then Continue;
    var Parts: TArray<string>:= Line.Trim.Split([#9]);
    var E: TException;
    E.Pattern:= Parts[0].Trim;
    E.Reason:= if Length(Parts) > 1 then Parts[1].Trim else '';
    Result:= Result + [E];
  end;
end;

{ The scripts that are tests and on no row. }
function Unlisted(const pScripts: TArray<string>; const pList: TArray<TException>): string;
begin
  Result:= '';
  var Test: TRegEx:= TRegEx.Create(TEST_PATTERN, [roIgnoreCase]);
  for var S: string in pScripts do
  begin
    if not Test.IsMatch(S) then Continue;
    var Listed: Boolean:= False;
    for var E: TException in pList do Listed:= Listed or MatchesMask(S, E.Pattern);
    if not Listed then Result:= Result + S + ' ';
  end;
end;

function Scripts: TArray<string>;
begin
  Result:= nil;
  var R: TDLProcResult:= TDLProcess.Run(FileSearch('git.exe', GetEnvironmentVariable('PATH')), ['-C', TDLPaths.RepoRoot, 'ls-files', '--cached', '--others', '--exclude-standard', '*.ps1']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  for var Line: string in R.StdOut.Split([#10]) do
    if (Line.Trim <> '') and TFile.Exists(TDLPaths.Repo(Line.Trim.Replace('/', '\'))) then Result:= Result + [Line.Trim];
end;

procedure TV311NoNewScriptsTest.NoScriptIsATest;
begin
  Assert.AreEqual('', Unlisted(Scripts, ExceptionsIn(TFile.ReadAllText(TDLPaths.Repo(LIST_FILE)))), 'write the test in Delphi (tests\dltester\README.md), or give the reason in ' + LIST_FILE);
end;

procedure TV311NoNewScriptsTest.EveryExceptionIsNeeded;
begin
  var All: TArray<string>:= Scripts;
  for var E: TException in ExceptionsIn(TFile.ReadAllText(TDLPaths.Repo(LIST_FILE))) do
  begin
    Assert.AreNotEqual('', E.Reason, 'no reason for ' + E.Pattern);
    var Used: Boolean:= False;
    for var S: string in All do Used:= Used or MatchesMask(S, E.Pattern);
    Assert.IsTrue(Used, 'no script for this row, delete it: ' + E.Pattern);
  end;
end;

procedure TV311NoNewScriptsTest.ANewScriptIsFound;
begin
  var List: TArray<TException>:= ExceptionsIn('# a comment'#13#10'src/x/tests/fixtures/*'#9'input of a test'#13#10);
  Assert.AreEqual('tests/autotest/run_new.ps1 src/x/tests/gui/drive-new.ps1 src/x/run_smoke.ps1 tools/parser-selftest.ps1 ',
    Unlisted(['tests/autotest/run_new.ps1', 'src/x/tests/gui/drive-new.ps1', 'src/x/run_smoke.ps1', 'tools/parser-selftest.ps1', 'src/x/tests/fixtures/make.ps1', 'tools/build.ps1',
      'charts/src/Emit-Page.ps1', 'src/latest/Copy.ps1'], List));
end;

initialization
  TDUnitX.RegisterTestFixture(TV311NoNewScriptsTest);

end.