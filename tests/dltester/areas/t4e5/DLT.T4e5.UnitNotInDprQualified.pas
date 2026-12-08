unit DLT.T4e5.UnitNotInDprQualified;

/// <summary>Twin of run_unit_not_in_dpr_qualified.ps1: unit-not-in-dpr compares QUALIFIED unit names, so two units sharing a last dot-segment are not confused (Lib.Drift reported; App.Drift, FP-9 Vcl.Legacy and a loose .pas not; the closure-only Hidden.Helper reported; exactly two findings).</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (one test per Check of the runner, ids in the runner's order). The fixture is written into scratch, indexed (`index <dir> --db`) and linted with `lint --project P.dproj --rule unit-not-in-dpr` (stdout only, as the runner). Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_not_in_dpr_qualified.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5UnitNotInDprQualifiedTest = class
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
    procedure T1UnitNotInDprQualifiedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T3s1.Common,
  DLT.T4e5.Common;

const
  KEYS: array[0..5] of string = (
  'C1',
  'C2',
  'C3',
  'C4',
  'C5',
  'C6');
  CHECKS: array[0..5] of string = (
  'Lib.Drift IS reported (it is in the .dproj, not the .dpr)',
  'App.Drift is NOT reported (it IS in the .dpr)',
  'FP-9: an unqualified .dpr name still matches a qualified reference',
  'a unit in the closure but in NEITHER project file IS reported',
  'a loose .pas NOT in the closure is NOT reported',
  'EXACTLY two findings -- no direction gained a false positive');

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5UnitNotInDprQualifiedTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5UnitNotInDprQualifiedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5dprqual');
  try
    TT5.Stub(Fx, 'Hidden.Helper');
    TT5.Stub(Fx, 'Loose.Orphan');
    TT5.Stub(Fx, 'Lib.Drift');
    TT5.Stub(Fx, 'Vcl.Legacy');
    Fx.Put('App.Drift.pas', TT5.L(['unit App.Drift;', 'interface', 'uses', '  Hidden.Helper;', 'implementation', 'end.']));
    Fx.Put('P.dpr', TT5.L(['program P;', 'uses', '  App.Drift in ''App.Drift.pas'',', '  Legacy in ''Vcl.Legacy.pas'';', 'begin', 'end.']));
    Fx.Put('P.dproj', TT5.Dproj('P.dpr', '', '<DCCReference Include="App.Drift.pas"/><DCCReference Include="Lib.Drift.pas"/><DCCReference Include="Vcl.Legacy.pas"/>'));
    TT5.Both(Fx, ['index', Fx.Work, '--db', Fx.P('p.sqlite')]);
    var Out: string:= TT3.Go(Fx, ['lint', '--project', Fx.P('P.dproj'), '--rule', 'unit-not-in-dpr']).StdOut;
    Chk('C1', C4Rx(Out, 'Lib\.Drift'), Out);
    Chk('C2', not C4Rx(Out, 'App\.Drift'), Out);
    Chk('C3', not C4Rx(Out, 'Vcl\.Legacy'), Out);
    Chk('C4', C4Rx(Out, 'Hidden\.Helper[\s\S]{0,200}compile closure'), Out);
    Chk('C5', not C4Rx(Out, 'Loose\.Orphan'), Out);
    var Found: Integer:= C4Cnt(Out, 'unit-not-in-dpr:');
    Chk('C6', Found = 2, 'count=' + IntToStr(Found) + '; ' + Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5UnitNotInDprQualifiedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5UnitNotInDprQualifiedTest.T1UnitNotInDprQualifiedCheck(const pId: string);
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
  TC4Registry.Add('T1UnitNotInDprQualifiedCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5UnitNotInDprQualifiedTest);

end.
