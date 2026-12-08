unit DLT.T4e5.ReconcileApplyRefusesInc;

/// <summary>Twin of run_reconcile_apply_refuses_inc_files.ps1: reconcile-project --apply must never splice a {$I} include into a uses clause and must still add the units that belong there (App.Helper added, QDefs refused by name, dry run still lists the include, a re-run is stable).</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (one test per Check of the runner, ids in the runner's order). The fixture is written into scratch; --apply rewrites only the scratch Q.dpr. Check 3b is scoped to the "refused" member exactly as the runner (a bare QDefs match would also pass on the unfixed build). Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reconcile_apply_refuses_inc_files.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5ReconcileApplyRefusesIncTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReconcileApplyRefusesIncCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T4e5.Common;

const
  KEYS: array[0..5] of string = (
  'C1',
  'C2',
  'C3',
  'C3B',
  'C4',
  'C5');
  CHECKS: array[0..5] of string = (
  '1. the .dpr uses clause does NOT contain QDefs',
  '2. positive control: the genuine missing unit App.Helper IS added',
  '3. --apply names the refusal (`refused` in JSON)',
  '3b. the refusal names the include specifically',
  '4. the dry-run report still lists QDefs under missing',
  '5. re-running no longer reports App.Helper as missing');

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5ReconcileApplyRefusesIncTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5ReconcileApplyRefusesIncTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5recinc');
  try
    Fx.Put('QDefs.inc', '{ deliberate: an include file, not a unit }' + #10);
    TT5.Stub(Fx, 'App.Helper');
    Fx.Put('App.Core.pas', TT5.L(['unit App.Core;', '{$I QDefs.inc}', 'interface', 'uses', '  App.Helper;', 'implementation', 'end.']));
    Fx.Put('Q.dpr', TT5.L(['program Q;', 'uses', '  App.Core in ''App.Core.pas'';', 'begin', 'end.']));
    Fx.Put('Q.dproj', TT5.Dproj('Q.dpr', '', '<DCCReference Include="App.Core.pas"/>'));
    var Report: string:= TT5.Both(Fx, ['reconcile-project', Fx.P('Q.dproj'), '--json']);
    var ApplyOut: string:= TT5.Both(Fx, ['reconcile-project', Fx.P('Q.dproj'), '--apply', '--json']);
    var DprAfter: string:= Fx.Text('Q.dpr');
    Chk('C1', not C4Rx(DprAfter, '(?m)^\s*QDefs\b') and not C4Rx(DprAfter, 'QDefs\s+in\s'), DprAfter);
    Chk('C2', C4Rx(DprAfter, 'App\.Helper'), DprAfter);
    Chk('C3', C4Rx(ApplyOut, 'refused'), ApplyOut);
    Chk('C3B', C4Rx(ApplyOut, '"refused"[\s\S]{0,300}QDefs'), ApplyOut);
    Chk('C4', C4Rx(Report, 'QDefs'), Report);
    var Report2: string:= TT5.Both(Fx, ['reconcile-project', Fx.P('Q.dproj'), '--json']);
    Chk('C5', not C4Rx(Report2, '"unit"\s*:\s*"App\.Helper"'), Report2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5ReconcileApplyRefusesIncTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5ReconcileApplyRefusesIncTest.T1ReconcileApplyRefusesIncCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1ReconcileApplyRefusesIncCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5ReconcileApplyRefusesIncTest);

end.
