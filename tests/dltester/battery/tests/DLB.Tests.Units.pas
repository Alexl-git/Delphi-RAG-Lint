unit DLB.Tests.Units;

/// <summary>Unit tests of the DLBattery building blocks: pattern matching (DLB.Glob) and the
/// Job Object child (DLB.Spawn).</summary>
/// <remarks>DESIGN.txt section 8, T1 and T2. No engine, no repo writes; scratch under the
/// folder DLB_TEST_TEMP names (set by the test runner's caller) or the exe folder.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>T1: PowerShell -like semantics and the comma splitting of -Include / -Exclude.</summary>
  [TestFixture]
  [Category('battery')]
  TGlobTests = class
  public
    /// <summary>A bare word matches as a substring (wrapped *p*).</summary>
    [Test] procedure BareWordIsSubstring;
    /// <summary>A pattern with * or ? is used as written (anchored).</summary>
    [Test] procedure WildcardIsAnchored;
    /// <summary>Matching ignores case, like -like.</summary>
    [Test] procedure CaseInsensitive;
    /// <summary>[set] is a character class, like -like.</summary>
    [Test] procedure CharacterClass;
    /// <summary>'a,b' arrives as one string under pwsh -File and is split; quotes are stripped.</summary>
    [Test] procedure SplitCommaAndQuotes;
    /// <summary>Positive control: no pattern matches nothing.</summary>
    [Test] procedure EmptyListMatchesNothing;
  end;

  /// <summary>T2: the child runs in a Job Object; a timeout kills the whole tree.</summary>
  [TestFixture]
  [Category('battery')]
  TSpawnTests = class
  public
    /// <summary>The exit code of a child that ends on its own is reported.</summary>
    [Test] procedure ExitCodeIsReported;
    /// <summary>stdout and stderr land in the two files named.</summary>
    [Test] procedure OutputGoesToFiles;
    /// <summary>KillTree ends a grandchild too (cmd -> ping -t), not only the child.</summary>
    [Test] procedure KillTreeEndsGrandchild;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLB.Glob,
  DLB.Spawn;

const
  WAIT_SHORT_MS = 30000;
  GRANDCHILD_START_MS = 1500;
  EXIT_SEVEN = 7;

function ScratchDir(const pName: string): string;
begin
  var Base: string:= GetEnvironmentVariable('DLB_TEST_TEMP');
  if Base = '' then Base:= TPath.Combine(ExtractFilePath(ParamStr(0)), 'scratch');
  Result:= TPath.Combine(Base, Format('%s-%d', [pName, GetCurrentProcessId]));
  TDirectory.CreateDirectory(Result);
end;

function CmdExe: string;
begin
  Result:= TDLBChild.FindOnPath('cmd.exe');
end;

{ TGlobTests }

procedure TGlobTests.BareWordIsSubstring;
begin
  Assert.IsTrue(MatchesAny('tests/autodoc/run_doc_cap.ps1', ['autodoc']));
  Assert.IsFalse(MatchesAny('tests/autotest/run_x.ps1', ['autodoc']));
end;

procedure TGlobTests.WildcardIsAnchored;
begin
  Assert.IsTrue(MatchesAny('tests/autodoc/run_doc_cap.ps1', ['tests/auto*']));
  Assert.IsFalse(MatchesAny('tests/autodoc/run_doc_cap.ps1', ['autodoc*']), 'a wildcard pattern is not wrapped');
  Assert.IsTrue(MatchesAny('tests/a/run_x.ps1', ['tests/?/run_x.ps1']));
end;

procedure TGlobTests.CaseInsensitive;
begin
  Assert.IsTrue(MatchesAny('tests/AutoDoc/run_x.ps1', ['autodoc']));
end;

procedure TGlobTests.CharacterClass;
begin
  Assert.IsTrue(MatchesAny('tests/lint/run_b.ps1', ['*run_[ab].ps1']));
  Assert.IsFalse(MatchesAny('tests/lint/run_c.ps1', ['*run_[ab].ps1']));
end;

procedure TGlobTests.SplitCommaAndQuotes;
var
  P: TArray<string>;
begin
  P:= SplitPatterns(['autodoc,''autotest''', ' "lint" ', '', ',,']);
  Assert.AreEqual(3, Integer(Length(P)));
  Assert.AreEqual('autodoc', P[0]);
  Assert.AreEqual('autotest', P[1]);
  Assert.AreEqual('lint', P[2]);
end;

procedure TGlobTests.EmptyListMatchesNothing;
begin
  Assert.IsFalse(MatchesAny('tests/a/run_x.ps1', []));
  Assert.IsTrue(MatchesAny('tests/a/run_x.ps1', ['run_x']), 'positive control');
end;

{ TSpawnTests }

procedure TSpawnTests.ExitCodeIsReported;
begin
  var C: TDLBChild:= TDLBChild.Create;
  try
    C.Start(CmdExe, ['/c', 'exit 7'], '', '', '');
    Assert.IsTrue(C.Wait(WAIT_SHORT_MS), 'child ended');
    Assert.AreEqual(EXIT_SEVEN, C.ExitCode);
    Assert.IsFalse(C.Killed);
  finally
    C.Free;
  end;
end;

procedure TSpawnTests.OutputGoesToFiles;
begin
  var Dir: string:= ScratchDir('spawn-out');
  try
    var C: TDLBChild:= TDLBChild.Create;
    try
      C.Start(CmdExe, ['/c', 'echo to-out& echo to-err 1>&2'], Dir, TPath.Combine(Dir, 'o.log'), TPath.Combine(Dir, 'o.log.err'));
      Assert.IsTrue(C.Wait(WAIT_SHORT_MS));
    finally
      C.Free;
    end;
    Assert.Contains(TFile.ReadAllText(TPath.Combine(Dir, 'o.log')), 'to-out');
    Assert.Contains(TFile.ReadAllText(TPath.Combine(Dir, 'o.log.err')), 'to-err');
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

procedure TSpawnTests.KillTreeEndsGrandchild;
begin
  var Dir: string:= ScratchDir('spawn-kill');
  try
    var Marker: string:= TPath.Combine(Dir, 'gc.pid');
    var C: TDLBChild:= TDLBChild.Create;
    try
      { cmd starts a second cmd that pings forever: the grandchild }
      C.Start(CmdExe, ['/c', 'cmd /c ping -n 600 127.0.0.1 >nul'], Dir, Marker, '');
      Assert.IsFalse(C.Wait(GRANDCHILD_START_MS), 'still running before the kill');
      Assert.IsTrue(C.ActiveProcesses >= 2, Format('child + grandchild in the job (got %d)', [C.ActiveProcesses]));
      C.KillTree;
      Assert.IsTrue(C.Wait(WAIT_SHORT_MS), 'child ended after KillTree');
      Assert.IsTrue(C.Killed);
      Assert.AreEqual(0, C.ActiveProcesses, 'no process of the tree survives');
    finally
      C.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TGlobTests);
  TDUnitX.RegisterTestFixture(TSpawnTests);

end.
