unit DLT.T2a3.CheckInitMemberwrite;

/// <summary>A target written ONLY through a member access (`TCounter.Hits := 3` class var via class name,
/// `mwData.GUnitQ := 4` unit-qualified global) is a WRITER in check-init, never a use, so it never answers
/// NEVER-SET; positive control: GNever (read, never written) still answers NEVER-SET with no writers.</summary>
/// <remarks>Twin of tests\autotest\run_check_init_memberwrite.ps1 (10 checks -> 10 tests, same expectations);
/// fixture tests\fixtures\happens-before\events-memberwrite. Category t2a3.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_check_init_memberwrite.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CheckInitMemberwriteTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexed: Boolean;
    function Answer(const pTarget: string): TJSONObject;
    function HasSite(const pRows: TJSONValue; pLine: Integer): Boolean;
    procedure CheckWriter(const pTarget: string; pLine: Integer);
    procedure CheckNotUse(const pTarget: string; pLine: Integer);
    procedure CheckNotNeverSet(const pTarget: string);
  public
    /// <summary>Copies the fixture and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture is indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>TCounter.Hits has a writer at mwData.pas:25.</summary>
    [Test] procedure HitsHasWriter;
    /// <summary>TCounter.Hits member write is not a use.</summary>
    [Test] procedure HitsWriteIsNotUse;
    /// <summary>TCounter.Hits is not NEVER-SET.</summary>
    [Test] procedure HitsNotNeverSet;
    /// <summary>GUnitQ has a writer at mwData.pas:26.</summary>
    [Test] procedure UnitQHasWriter;
    /// <summary>GUnitQ member write is not a use.</summary>
    [Test] procedure UnitQWriteIsNotUse;
    /// <summary>GUnitQ is not NEVER-SET.</summary>
    [Test] procedure UnitQNotNeverSet;
    /// <summary>control: GNever answers NEVER-SET.</summary>
    [Test] procedure ControlNeverSetAlive;
    /// <summary>control: GNever has no writers.</summary>
    [Test] procedure ControlNoWriters;
    /// <summary>control: GNever has its use.</summary>
    [Test] procedure ControlHasUse;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.T2a3.Util,
  DLT.WorkDir;

const
  HITS_LINE = 25;  // mwData.pas line of the class-var member write TCounter.Hits := 3
  UNITQ_LINE = 26;  // mwData.pas line of the unit-qualified write mwData.GUnitQ := 4

function TDLT2a3CheckInitMemberwriteTest.Answer(const pTarget: string): TJSONObject;
begin
  var R: TDLRunResult:= TDLEngine.Run(['check-init', pTarget, '--db', FDb, '--json'], FWork);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  if V is not TJSONObject then
  begin
    V.Free;
    raise EInvalidOpException.Create('check-init ' + pTarget + ' gave no JSON object: ' + R.StdOut + R.StdErr);
  end;
  Result:= V as TJSONObject;
end;

function TDLT2a3CheckInitMemberwriteTest.HasSite(const pRows: TJSONValue; pLine: Integer): Boolean;
begin
  Result:= False;
  if pRows is not TJSONArray then
    Exit;
  for var Row: TJSONValue in (pRows as TJSONArray) do
    if TT2a3.Rx((Row as TJSONObject).GetValue<string>('file', ''), 'mwData\.pas$')
      and ((Row as TJSONObject).GetValue<Integer>('line', 0) = pLine) then
      Exit(True);
end;

procedure TDLT2a3CheckInitMemberwriteTest.CheckWriter(const pTarget: string; pLine: Integer);
begin
  var A: TJSONObject:= Answer(pTarget);
  try
    Assert.IsTrue(HasSite(A.GetValue('writers'), pLine), pTarget + ' writers=' + A.GetValue('writers').ToJSON);
  finally
    A.Free;
  end;
end;

procedure TDLT2a3CheckInitMemberwriteTest.CheckNotUse(const pTarget: string; pLine: Integer);
begin
  var A: TJSONObject:= Answer(pTarget);
  try
    Assert.IsFalse(HasSite(A.GetValue('uses'), pLine), pTarget + ' uses=' + A.GetValue('uses').ToJSON);
  finally
    A.Free;
  end;
end;

procedure TDLT2a3CheckInitMemberwriteTest.CheckNotNeverSet(const pTarget: string);
begin
  var A: TJSONObject:= Answer(pTarget);
  try
    Assert.AreNotEqual('NEVER-SET', A.GetValue<string>('verdict'), pTarget + ' verdict');
  finally
    A.Free;
  end;
end;

procedure TDLT2a3CheckInitMemberwriteTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-hbmw');
  var Fx: string:= TDLPaths.Repo('tests\fixtures\happens-before\events-memberwrite');
  for var F: string in TDirectory.GetFiles(Fx) do
    TDLWorkDir.CopyInto(F, FWork);
  FDb:= TPath.Combine(FWork, 'mw.sqlite');
  TDLEngine.Run(['index', FWork, '--db', FDb], FWork);
  FIndexed:= TFile.Exists(FDb);
end;

procedure TDLT2a3CheckInitMemberwriteTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CheckInitMemberwriteTest.FixtureIndexed;
begin
  Assert.IsTrue(FIndexed, FDb);
end;

procedure TDLT2a3CheckInitMemberwriteTest.HitsHasWriter;
begin
  CheckWriter('TCounter.Hits', HITS_LINE);
end;

procedure TDLT2a3CheckInitMemberwriteTest.HitsWriteIsNotUse;
begin
  CheckNotUse('TCounter.Hits', HITS_LINE);
end;

procedure TDLT2a3CheckInitMemberwriteTest.HitsNotNeverSet;
begin
  CheckNotNeverSet('TCounter.Hits');
end;

procedure TDLT2a3CheckInitMemberwriteTest.UnitQHasWriter;
begin
  CheckWriter('GUnitQ', UNITQ_LINE);
end;

procedure TDLT2a3CheckInitMemberwriteTest.UnitQWriteIsNotUse;
begin
  CheckNotUse('GUnitQ', UNITQ_LINE);
end;

procedure TDLT2a3CheckInitMemberwriteTest.UnitQNotNeverSet;
begin
  CheckNotNeverSet('GUnitQ');
end;

procedure TDLT2a3CheckInitMemberwriteTest.ControlNeverSetAlive;
begin
  var A: TJSONObject:= Answer('GNever');
  try
    Assert.AreEqual('NEVER-SET', A.GetValue<string>('verdict'), 'GNever verdict');
  finally
    A.Free;
  end;
end;

procedure TDLT2a3CheckInitMemberwriteTest.ControlNoWriters;
begin
  var A: TJSONObject:= Answer('GNever');
  try
    Assert.AreEqual(0, (A.GetValue('writers') as TJSONArray).Count, 'GNever writers');
  finally
    A.Free;
  end;
end;

procedure TDLT2a3CheckInitMemberwriteTest.ControlHasUse;
begin
  var A: TJSONObject:= Answer('GNever');
  try
    Assert.IsTrue((A.GetValue('uses') as TJSONArray).Count >= 1, 'GNever uses');
  finally
    A.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CheckInitMemberwriteTest);

end.
