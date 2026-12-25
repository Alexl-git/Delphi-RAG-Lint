unit DLT.V280ask28.Overloads;

/// <summary>`ask who-calls` and `ask path` on an overload set: name one by parameter types or line, and be told that
/// the answer is for one of several.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util,
  DLT.Engine;

type
  [TestFixture]
  [Category('v280ask28')]
  TDLV280ask28OverloadTest = class
  strict private
    FW: TD4Fx;
    function Ask(const pArgs: TArray<string>): TDLRunResult;
  public
    [SetupFixture]
    procedure SetupFixture;
    [TearDownFixture]
    procedure TearDownFixture;
    [Test]
    procedure RefusalSaysHowToNameOne;
    [Test]
    procedure ParameterTypesPickOne;
    [Test]
    procedure LinePicksOne;
    [Test]
    procedure SelectorThatFitsNoneLists;
    [Test]
    procedure PathTakesASelector;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.V280ask28.Fixture;

function TDLV280ask28OverloadTest.Ask(const pArgs: TArray<string>): TDLRunResult;
begin
  var Args: TArray<string>:= ['ask'];
  var Tail: TArray<string>:= ['--db', FW.Db, '--plain', '--out-root', TPath.Combine(FW.Work, 'out')];
  Args:= Args + pArgs + Tail;
  Result:= TDLEngine.Run(Args, FW.Dir);
end;

procedure TDLV280ask28OverloadTest.SetupFixture;
begin
  FW:= NewAskFixture('ask28o');
end;

procedure TDLV280ask28OverloadTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

procedure TDLV280ask28OverloadTest.RefusalSaysHowToNameOne;
begin
  var Run: TDLRunResult:= Ask(['who-calls', '--target', 'uA.TAlpha.Run']);
  Assert.AreEqual(1, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'uA.TAlpha.Run(Integer)');
  Assert.Contains(Run.StdErr, 'uA.TAlpha.Run@');
end;

procedure TDLV280ask28OverloadTest.ParameterTypesPickOne;
begin
  { only Start calls Run(Integer); Run(string) calls Run() }
  var Run: TDLRunResult:= Ask(['who-calls', '--target', 'uA.TAlpha.Run(Integer)', '--depth', '1']);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'uA.TAlpha.Start @uA.pas:');
  Assert.DoesNotContain(Run.StdOut, 'uB.TBeta.Go');
  Assert.Contains(Run.StdErr, 'names 3 routines');
end;

procedure TDLV280ask28OverloadTest.LinePicksOne;
begin
  { line 14 declares Run(const pName: string), which TBeta.Go calls }
  var Run: TDLRunResult:= Ask(['who-calls', '--target', 'uA.TAlpha.Run@14']);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'uB.TBeta.Go');
end;

procedure TDLV280ask28OverloadTest.SelectorThatFitsNoneLists;
begin
  var Run: TDLRunResult:= Ask(['who-calls', '--target', 'uA.TAlpha.Run(Double)']);
  Assert.AreEqual(1, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'fits none of the 3');
end;

procedure TDLV280ask28OverloadTest.PathTakesASelector;
begin
  var Run: TDLRunResult:= Ask(['path', '--target', 'uB.TBeta.Go', '--to', 'uA.TAlpha.Run()']);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, '2 calls on each path');
  Assert.Contains(Run.StdErr, 'names 3 routines');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280ask28OverloadTest);

end.
