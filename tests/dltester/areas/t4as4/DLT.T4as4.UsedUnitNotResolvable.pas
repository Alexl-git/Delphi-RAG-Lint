unit DLT.T4as4.UsedUnitNotResolvable;

/// <summary>Twin of run_used_unit_not_resolvable.ps1: `lint-project --rule used-unit-not-resolvable` flags a used unit that resolves nowhere (ovctcmmn) on the line of the uses clause, and stays silent for project members, RTL units, dotted project units and sibling server units.</summary>
/// <remarks>Same 8 checks as the runner: one spawned `index` of the three-unit fixture and one spawned `lint-project` (stdout and stderr merged). Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_used_unit_not_resolvable.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UsedUnitNotResolvableTest = class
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
    procedure T4UnresolvableCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as4.Fixtures;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT4as4UsedUnitNotResolvableTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4unres');
  try
    Fx.Put('fixture\TakeJob.pas', TT44Fix.UsedUnitNotResolvable1);
    Fx.Put('fixture\App.Helpers.pas', TT44Fix.UsedUnitNotResolvable2);
    Fx.Put('fixture\VarInsp.pas', TT44Fix.UsedUnitNotResolvable3);
    var Idx: TDLProcResult:= TT4.Go(Fx, ['index', Fx.P('fixture'), '--db', Fx.Db]);
    FRec.Add('index exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    { 2.8: the rule judges nothing without a platform library }
    Fx.Put('lib\uRtlStandIn.pas', 'unit uRtlStandIn;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    TT4.Go(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]);
    var Out: string:= TT4.Go(Fx, ['lint-project', '--db', Fx.Db, '--library-db', Fx.P('lib.sqlite'), '--rule', 'used-unit-not-resolvable']).Both.Replace(#13#10, #10);
    FRec.Add('flags ovctcmmn', Rx(Out, 'ovctcmmn'), 'out=' + Out);
    FRec.Add('does NOT flag TakeJob (project member)', not Rx(Out, '\bTakeJob\b.*used-unit-not-resolvable'), 'out=' + Out);
    FRec.Add('does NOT flag System.SysUtils (RTL net)', not Rx(Out, 'SysUtils'), 'out=' + Out);
    FRec.Add('does NOT flag App.Helpers (dotted project member)', not Rx(Out, 'App\.Helpers'), 'out=' + Out);
    FRec.Add('does NOT flag Payroll_SERVER (sibling server skip)', not Rx(Out, 'Payroll_SERVER'), 'out=' + Out);
    FRec.Add('finding is on VarInsp.pas (uses file)', Rx(Out, 'VarInsp\.pas:\d+:\d+'), 'out=' + Out);
    FRec.Add('ovctcmmn finding line is 5', Rx(Out, 'VarInsp\.pas:5:'), 'out=' + Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UsedUnitNotResolvableTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UsedUnitNotResolvableTest.T4UnresolvableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4UnresolvableCheck', ['index exits 0', 'flags ovctcmmn', 'does NOT flag TakeJob (project member)', 'does NOT flag System.SysUtils (RTL net)',
    'does NOT flag App.Helpers (dotted project member)', 'does NOT flag Payroll_SERVER (sibling server skip)', 'finding is on VarInsp.pas (uses file)', 'ovctcmmn finding line is 5']);
  TDUnitX.RegisterTestFixture(TDLT4as4UsedUnitNotResolvableTest);

end.
