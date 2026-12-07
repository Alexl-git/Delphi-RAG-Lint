unit DLT.T4ds2.FlowOutArgGateProfile;

/// <summary>Twin of run_flow_out_arg_gate_profile.ps1 (wave 147 PF, E-LINTALL-SLOWER): lint-all must not pay for the OFF out-arg passes. Under DRAGLINT_PROFILE the flow breakdown prints a TOutAwareLiveness solve row only when the second (out-aware) liveness solve ran: a default run has none (the gate), a run with the two ids enabled has some and still reports local-only-out-arg (positive controls).</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (DRAGLINT_PROFILE is set for that call only); --rules-dir is the tree's rules folder, --library-db none as in the runner. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flow_out_arg_gate_profile.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2FlowOutArgGateProfileTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FlowGateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4ds2.Common;

const
  ID_INDEX = 'index built';
  ID_PROF_DEF = 'profile printed the flow breakdown (default run)';
  ID_PROF_ON = 'profile printed the flow breakdown (--enable run)';
  ID_GATE = 'GATE default run skips the out-aware liveness solve';
  ID_CTL_SOLVE = 'CONTROL --enable runs the out-aware liveness solve';
  ID_CTL_REPORT = 'CONTROL --enable still reports local-only-out-arg';
  ID_CTL_DEFAULT = 'CONTROL default reports neither OFF rule';
  SOLVE_RX = 'TOutAwareLiveness\s+[\d.]+ s\s+\([^\r\n]*?(\d+) solve\(s\)\)';

/// <summary>The runner's OutAwareSolves: the solve count of the TOutAwareLiveness row, 0 when the row is absent.</summary>
function OutAwareSolves(const pText: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, SOLVE_RX);
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else 0);
end;

procedure TDLT4ds2FlowOutArgGateProfileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2flowgate');
  try
    TT4s2.PutFix(Fx, 'flow_uGateOut.pas.txt', 'src\uGateOut.pas');
    var Db: string:= Fx.P('gate.sqlite');
    var Out: string:= Fx.P('lintall.txt');
    var Rules: string:= TDLPaths.Repo('rules');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add(ID_INDEX, TFile.Exists(Db), Db);
    var Dflt: string:= TT3.Profiled(Fx, ['lint-all', '--output', Out, '--db', Db, '--rules-dir', Rules, '--library-db', 'none']);
    var On: string:= TT3.Profiled(Fx, ['lint-all', '--output', Out, '--db', Db, '--rules-dir', Rules, '--library-db', 'none',
      '--enable', 'local-only-out-arg,dead-store-before-out-arg']);
    FRec.Add(ID_PROF_DEF, Dflt.Contains('FlowChecker.Check breakdown'), '');
    FRec.Add(ID_PROF_ON, On.Contains('FlowChecker.Check breakdown'), '');
    var S0: Integer:= OutAwareSolves(Dflt);
    var S1: Integer:= OutAwareSolves(On);
    FRec.Add(ID_GATE, S0 = 0, 'TOutAwareLiveness solve(s) = ' + IntToStr(S0));
    FRec.Add(ID_CTL_SOLVE, S1 > 0, 'TOutAwareLiveness solve(s) = ' + IntToStr(S1));
    FRec.Add(ID_CTL_REPORT, On.Contains('local-only-out-arg'), '');
    FRec.Add(ID_CTL_DEFAULT, not Dflt.Contains('local-only-out-arg:') and not Dflt.Contains('dead-store-before-out-arg:'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2FlowOutArgGateProfileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2FlowOutArgGateProfileTest.T1FlowGateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FlowGateCheck', [ID_INDEX, ID_PROF_DEF, ID_PROF_ON, ID_GATE, ID_CTL_SOLVE, ID_CTL_REPORT, ID_CTL_DEFAULT]);
  TDUnitX.RegisterTestFixture(TDLT4ds2FlowOutArgGateProfileTest);

end.
