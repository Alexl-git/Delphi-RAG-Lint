unit DLT.T220psfhelp.ParadoxRunnerGate;

/// <summary>run_pipemod_paradox.ps1 skips (exit 77) while a data load runs, before it touches the BDE.</summary>
/// <remarks>The BDE keeps one state for the whole machine; on 2026-12-24 the runner was started beside a load of real data. Only the head of the script
/// runs here, cut off in front of its first step and ended with a line of its own, so this test cannot reach a BDE program whatever the gate does.
/// The "load" is a copy of ping.exe under a name of our own. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The gate at the head of the runner.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpParadoxRunnerGateTest = class
  public
    /// <summary>A running process whose name matches -BusyProcess makes it skip and is named. Control: without one it goes past the gate.</summary>
    [Test] procedure SkipsWhileTheLoadRuns;
    /// <summary>The pattern is Loader* unless the caller names another.</summary>
    [Test] procedure DefaultIsTheLoader;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T220psfhelp.Common,
  DLT.Temp;

const
  RUNNER = 'tests\pipemod\fixtures\paradox\run_pipemod_paradox.ps1';
  FIRST_STEP = '# a Paradox password has at most 15 characters';
  PASSED = 'PAST THE GATE';
  EXIT_SKIP = 77;

{ The script up to its first step. }
function Head: string;
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo(RUNNER), TEncoding.ASCII);
  var At: Integer:= Text.IndexOf(FIRST_STEP);
  Assert.IsTrue(At > 0, 'the line in front of the first step has changed: ' + FIRST_STEP);
  Result:= Text.Substring(0, At);
  for var Danger: string in ['Start-Process', 'Invoke-Bat', 'PdxTests.exe --', '& $'] do
    Assert.IsFalse(Result.Contains(Danger), 'the head starts a program: ' + Danger);
end;

procedure TDLT220psfhelpParadoxRunnerGateTest.SkipsWhileTheLoadRuns;
begin
  var Dir: string:= TDLTemp.NewTestDir('T220psfhelp', 'pdxgate');
  var Script: string:= TPath.Combine(Dir, 'head.ps1');
  TFile.WriteAllText(Script, Head + 'Write-Host ''' + PASSED + ''''#13#10'exit 5'#13#10, TEncoding.ASCII);
  var Load: string:= 'dltpdxload' + GetTickCount64.ToString;
  var Exe: string:= TPath.Combine(Dir, Load + '.exe');
  TFile.Copy(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\ping.exe'), Exe);
  var Args: TArray<string>:= ['-Repo', Dir, '-BusyProcess', 'dltpdxload*'];
  var Before: TDLProcResult:= PsfRunScript(PsfPwshExe, Script, Args, Dir);
  Assert.IsFalse(Before.Both.Contains('is running'), 'control: no such process; ' + Before.Both);
  Assert.IsTrue(Before.Both.Contains(PASSED) or Before.Both.Contains('no BDE installed'), 'control: past the gate; ' + Before.Both);
  var Child: TDLAsyncProcess:= TDLAsyncProcess.Start(Exe, ['-n', '60', '127.0.0.1']);
  try
    var R: TDLProcResult:= PsfRunScript(PsfPwshExe, Script, Args, Dir);
    Assert.AreEqual(EXIT_SKIP, R.ExitCode, R.Both);
    Assert.Contains(R.Both, Format('SKIP paradox: %s (pid %d) is running', [Load, Child.ProcessId]));
    Assert.DoesNotContain(R.Both, PASSED);
  finally
    Child.Free;
  end;
end;

procedure TDLT220psfhelpParadoxRunnerGateTest.DefaultIsTheLoader;
begin
  Assert.Contains(Head, '[string]$BusyProcess = ''Loader*'')');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT220psfhelpParadoxRunnerGateTest);

end.