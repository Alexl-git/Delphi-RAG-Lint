unit DLT.T170ag.CyclefixC7Typecast;

/// <summary>Twin of the retired tests/autotest/run_cyclefix_c7_typecast_dcc.ps1: a member hand-over plan whose consumer hard-casts the class, TX(Y).M (C7, type-cast), followed, compiles and the program behaves exactly as before.</summary>
/// <remarks>29 checks -> 29 tests, check for check (the runner's Check lines expand per tree: s0, two prep checks and six checks per tree,
/// pc0-pc2, z1). The script runs once in [SetupFixture] into a TC4Rec (DLT.T170ag.MemberRun). Every msbuild goes through the dcc gate;
/// the follower is the native port DLT.T170ag.Follow (2.2 PSF22C2: no pwsh child). The platform library DB is passed read only (the runner copied 3.7 GB per run):
/// s0 asserts it exists and z1 compares the stamps of every library-*.sqlite. RAD Studio or the library DB missing records the runner's
/// SKIP text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_c7_typecast_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixC7TypecastDccTest = class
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
    procedure TT170agCyclefixC7TypecastDccCheck(const pId: string);
  end;

implementation

uses
  DLT.T170ag.Dcc,
  DLT.T170ag.MemberRun;

{ TDLT170agCyclefixC7TypecastDccTest }

procedure TDLT170agCyclefixC7TypecastDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  RunMember(FRec, [
    MemberSpec('castmember', MR_ON_DATA, MR_ON_DATA + '  TDemoGagePort(Sender).Log.Add(''cast'');'#10,
      '  (TComponent(Sender) as IDemoGagePortSurface).Log.Add(''cast'');'),
    MemberSpec('castowner', MR_ATTACH, MR_ATTACH + '  TDemoGagePort(Owner).Log.Add(''attach cast'');'#10,
      '  (Owner as IDemoGagePortSurface).Log.Add(''attach cast'');'),
    MemberSpec('castwrite', MR_ON_DATA, MR_ON_DATA + '  TDemoGagePort(Sender).LastGage := 0;'#10,
      '  (TComponent(Sender) as IDemoGagePortSurface).LastGage := 0;')],
    'cast line', 0, '(TComponent(Sender) as IDemoGagePortSurface).Log.Add(''cast'');',
    '(TComponent(Sender) as IDemoGagePortSurface).Log.Add(''cast2'');');
end;

procedure TDLT170agCyclefixC7TypecastDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixC7TypecastDccTest.TT170agCyclefixC7TypecastDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;


initialization
  TC4Registry.Add('TT170agCyclefixC7TypecastDccCheck', MemberIds(['castmember', 'castowner', 'castwrite']));
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixC7TypecastDccTest);

end.
