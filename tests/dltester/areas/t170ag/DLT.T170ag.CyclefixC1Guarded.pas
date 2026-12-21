unit DLT.T170ag.CyclefixC1Guarded;

/// <summary>Twin of the retired tests/autotest/run_cyclefix_c1_guarded_dcc.ps1: a member hand-over plan whose consumer casts a receiver of unknown static type behind its own is guard (C1 rest, receiver-unknown), followed, compiles and the program behaves exactly as before.</summary>
/// <remarks>21 checks -> 21 tests, check for check (the runner's Check lines expand per tree: s0, two prep checks and six checks per tree,
/// pc0-pc2, z1). The script runs once in [SetupFixture] into a TC4Rec (DLT.T170ag.MemberRun). Every msbuild goes through the dcc gate;
/// the follower is the native port DLT.T170ag.Follow (2.2 PSF22C2: no pwsh child). The platform library DB is passed read only (the runner copied 3.7 GB per run):
/// s0 asserts it exists and z1 compares the stamps of every library-*.sqlite. RAD Studio or the library DB missing records the runner's
/// SKIP text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_c1_guarded_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixC1GuardedDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT170agCyclefixC1GuardedDccCheck(const pId: string);
  end;

implementation

uses
  DLT.T170ag.Dcc,
  DLT.T170ag.MemberRun;

{ TDLT170agCyclefixC1GuardedDccTest }

procedure TDLT170agCyclefixC1GuardedDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  RunMember(FRec, [
    MemberSpec('guardedas', MR_ATTACH_WITH, '  if not (GetOwner is TDemoGagePort) then'#10'    Exit;'#10'  with GetOwner as TDemoGagePort do'#10,
      '  with TComponent(GetOwner) as IDemoGagePortSurface do'),
    MemberSpec('guardedcast', MR_ON_DATA, MR_ON_DATA + '  if not (GetOwner is TDemoGagePort) then'#10'    Exit;'#10 +
      '  TDemoGagePort(GetOwner).Log.Add(''g'');'#10, '  (TComponent(GetOwner) as IDemoGagePortSurface).Log.Add(''g'');')],
    'guarded cast', 1, '(TComponent(GetOwner) as IDemoGagePortSurface).Log.Add(''g'');',
    '(TComponent(GetOwner) as IDemoGagePortSurface).Log.Add(''g2'');');
end;

procedure TDLT170agCyclefixC1GuardedDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixC1GuardedDccTest.TT170agCyclefixC1GuardedDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;


initialization
  TC4Registry.Add('TT170agCyclefixC1GuardedDccCheck', MemberIds(['guardedas', 'guardedcast']));
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixC1GuardedDccTest);

end.
