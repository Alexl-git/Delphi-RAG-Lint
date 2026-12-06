unit DLT.T4e4.ReconcileDprSearchPaths;

/// <summary>Twin of run_reconcile_dpr_search_paths.ps1: resolving a .dpr must use the sibling .dproj's DCC_UnitSearchPath (a unit reachable only through it is not EXTRA), and doing so must NOT make EXTRA vacuously empty (a listed-but-unreachable unit is still EXTRA).</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1. The second check is the load-bearing positive control, as in the runner. The engine is a SPAWNED engine (TT3.Go); the fixture lives in a TDLWorkDir folder. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reconcile_dpr_search_paths.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4ReconcileDprSearchPathsTest = class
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
    procedure T1ReconcileDprSearchPathsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e4.Common;

const
  KEYS: array[0..2] of string = (
  'R1',
  'R2',
  'R3');
  CHECKS: array[0..2] of string = (
  'a unit reachable only via the .dproj search path is NOT called EXTRA',
  'a listed-but-unreachable unit IS still reported EXTRA',
  'reconcile exits cleanly');



/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4ReconcileDprSearchPathsTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4ReconcileDprSearchPathsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4reconciledprsearchpaths');
  try
    TT4.Stub(Fx, 'Far.Away', 'sub');
    TT4.Stub(Fx, 'Orphan.Listed');
    Fx.Put('P.dpr', TT4.L(['program P;', '', 'uses', '  Far.Away;', '', 'begin', 'end.']));
    Fx.Put('P.dproj', TT4.Dproj('P.dpr', '<DCC_UnitSearchPath>sub;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>',
      '<DCCReference Include="sub\Far.Away.pas"/><DCCReference Include="Orphan.Listed.pas"/>'));
    var R: TDLProcResult:= TT3.Go(Fx, ['reconcile-project', Fx.P('P.dpr')]);
    Chk('R1', not C4Rx(R.Both, 'EXTRA[\s\S]{0,300}?Far\.Away'), R.Both);
    Chk('R2', C4Rx(R.Both, 'EXTRA[\s\S]{0,300}?Orphan\.Listed'), R.Both);
    Chk('R3', R.ExitCode <= 1, 'exit=' + IntToStr(R.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4ReconcileDprSearchPathsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4ReconcileDprSearchPathsTest.T1ReconcileDprSearchPathsCheck(const pId: string);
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
  TC4Registry.Add('T1ReconcileDprSearchPathsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4ReconcileDprSearchPathsTest);

end.