unit DLT.T2a1.AnonMethodRhsWriteRef;

/// <summary>`LHost.X := &lt;anonymous method&gt;` counts as a write of X in `usages` (control: a plain integer RHS).</summary>
/// <remarks>Twin of tests\autotest\run_anon_method_rhs_write_ref.ps1 (4 checks -> 4 tests, same expectations; fixture
/// tests\autotest\fixtures\anonrhs, index with --library-db none). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_anon_method_rhs_write_ref.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AnonMethodRhsWriteRefTest = class
  strict private
    FWork: string;
    FDb: string;
    function Writes(const pName: string): Integer;
  public
    /// <summary>Copies the fixture and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>control: LHost.Plain := int counted as 2 writes.</summary>
    [Test] procedure ControlPlainTwoWrites;
    /// <summary>anonymous-method RHS: LHost.FeedHarvest counted as a write.</summary>
    [Test] procedure FeedHarvestIsAWrite;
    /// <summary>anonymous-method RHS: LHost.Counter counted as a write.</summary>
    [Test] procedure CounterIsAWrite;
    /// <summary>anonymous-method RHS: LHost.FeedPaths counted as a write.</summary>
    [Test] procedure FeedPathsIsAWrite;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

function TDLT2a1AnonMethodRhsWriteRefTest.Writes(const pName: string): Integer;
begin
  var O: string:= TDLEngine.Run(['usages', '--name', pName, '--db', FDb], FWork).Both;
  var M: TMatch:= TRegEx.Match(O, 'writes:\s*(\d+)');
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

procedure TDLT2a1AnonMethodRhsWriteRefTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1anonrhs');
  var Fx: string:= TPath.Combine(FWork, 'anonrhs');
  TDirectory.CreateDirectory(Fx);
  TDLWorkDir.CopyInto(TDLPaths.Repo('tests\autotest\fixtures\anonrhs\uAnonRhs.pas'), Fx);
  FDb:= TPath.Combine(FWork, 'a.sqlite');
  TDLEngine.Run(['index', Fx, '--db', FDb, '--library-db', 'none'], FWork);
end;

procedure TDLT2a1AnonMethodRhsWriteRefTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AnonMethodRhsWriteRefTest.ControlPlainTwoWrites;
begin
  Assert.AreEqual(2, Writes('Plain'), 'control: LHost.Plain := <int> counted as 2 writes');
end;

procedure TDLT2a1AnonMethodRhsWriteRefTest.FeedHarvestIsAWrite;
begin
  Assert.AreEqual(1, Writes('FeedHarvest'), 'anonymous-method RHS: LHost.FeedHarvest := ... counted as a write');
end;

procedure TDLT2a1AnonMethodRhsWriteRefTest.CounterIsAWrite;
begin
  Assert.AreEqual(1, Writes('Counter'), 'anonymous-method RHS: LHost.Counter := ... counted as a write');
end;

procedure TDLT2a1AnonMethodRhsWriteRefTest.FeedPathsIsAWrite;
begin
  Assert.AreEqual(1, Writes('FeedPaths'), 'anonymous-method RHS: LHost.FeedPaths := ... counted as a write');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AnonMethodRhsWriteRefTest);

end.
