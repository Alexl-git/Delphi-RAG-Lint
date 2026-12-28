unit DLT.T4e4.V166TailsReconcileDprojDpk;

/// <summary>Twin of run_v166_TAILS_reconcile_dproj_dpk.ps1 (1.66 TAILS166): reconcile-project X.dproj whose MainSource is a package (X.dpk) reconciles instead of dying "Project file not found: X.dpr"; the main source follows MainSource, else the sibling .dpr, else the sibling .dpk.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (D1 x2, D2 x2, D3, D4). The runner's ids carry run-time values (exit code, missing list); the twin's ids are fixed and the values go into the failure message. The engine is a SPAWNED engine (TT3.Go); scratch is a TDLWorkDir folder. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_TAILS_reconcile_dproj_dpk.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4V166TailsReconcileDprojDpkTest = class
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
    procedure T1V166TailsReconcileDprojDpkCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e4.Common;

const
  KEYS: array[0..5] of string = (
  'D1a',
  'D1b',
  'D2a',
  'D2b',
  'D3',
  'D4');
  CHECKS: array[0..5] of string = (
  'D1 package .dproj reconciles (exit 0, no ''not found'')',
  'D1 PkgC (used by PkgB, in neither list) is missing; PkgB (in contains) is not',
  'D2 --apply on the package .dproj exits 0',
  'D2 --apply wrote nothing (all files byte-identical)',
  'D3 <MainSource> App.dpr wins over sibling Q.dpr',
  'D4 control: program .dproj with only a sibling .dpr reports uDep (used by uMain, unlisted) missing');

  DC_REF = '<DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>';

function Missing(pJ: TJSONValue): string;
begin
  Result:= string.Join(',', TT4.Values(pJ, 'missing', 'unit'));
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4V166TailsReconcileDprojDpkTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4V166TailsReconcileDprojDpkTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4v166tailsreconciledprojdpk');
  try
    // D1/D2: package project
    Fx.Put('pkg\P.dpk', TT4.L(['package P;', 'requires', '  rtl;', 'contains', '  PkgA in ''PkgA.pas'',', '  PkgB in ''PkgB.pas'';', 'end.']));
    Fx.Put('pkg\P.dproj', TT4.Dproj('P.dpk', '', DC_REF + '<DCCReference Include="PkgA.pas"/>'));
    TT4.Stub(Fx, 'PkgA', 'pkg');
    Fx.Put('pkg\PkgB.pas', TT4.L(['unit PkgB;', 'interface', 'uses PkgC;', 'implementation', 'end.']));
    TT4.Stub(Fx, 'PkgC', 'pkg');
    var R: TDLProcResult:= TT3.Go(Fx, ['reconcile-project', Fx.P('pkg\P.dproj'), '--json']);
    var J: TJSONValue:= TT4.Json(R.Both);
    try
      Chk('D1a', (R.ExitCode = 0) and not ContainsText(R.Both, 'not found') and (J <> nil), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
      Chk('D1b', (TT4.CountWith(J, 'missing', 'unit', 'PkgC') = 1) and (TT4.CountWith(J, 'missing', 'unit', 'PkgB') = 0), 'missing: ' + Missing(J));
    finally
      J.Free;
    end;
    var Before: string:= TT4.Hashes(Fx.P('pkg'));
    R:= TT3.Go(Fx, ['reconcile-project', Fx.P('pkg\P.dproj'), '--apply']);
    Chk('D2a', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    Chk('D2b', (Before = TT4.Hashes(Fx.P('pkg'))) and not TFile.Exists(Fx.P('pkg\P.dpr')), 'a file changed or P.dpr appeared');

    // D3: <MainSource> names App.dpr; a stale sibling Q.dpr of the .dproj's own base name must not be read
    Fx.Put('main\App.dpr', TT4.L(['program App;', 'uses', '  uReal in ''uReal.pas'';', 'begin', 'end.']));
    Fx.Put('main\Q.dpr', TT4.L(['program Q;', 'uses', '  uStaleOnly in ''uStaleOnly.pas'';', 'begin', 'end.']));
    Fx.Put('main\Q.dproj', TT4.Dproj('App.dpr', '', DC_REF));
    Fx.Put('main\uReal.pas', TT4.L(['unit uReal;', 'interface', 'uses uRealDep;', 'implementation', 'end.']));
    TT4.Stub(Fx, 'uRealDep', 'main');
    Fx.Put('main\uStaleOnly.pas', TT4.L(['unit uStaleOnly;', 'interface', 'uses uStaleDep;', 'implementation', 'end.']));
    TT4.Stub(Fx, 'uStaleDep', 'main');
    R:= TT3.Go(Fx, ['reconcile-project', Fx.P('main\Q.dproj'), '--json']);
    J:= TT4.Json(R.Both);
    try
      var Miss: TArray<string>:= TT4.Values(J, 'missing', 'unit');
      Chk('D3', (R.ExitCode = 0) and TT4.Has(Miss, 'uRealDep') and not TT4.Has(Miss, 'uStaleDep'), 'missing: ' + string.Join(',', Miss));
    finally
      J.Free;
    end;

    // D4: control -- plain program project, sibling .dpr, no MainSource element
    Fx.Put('plain\App.dpr', TT4.L(['program App;', 'uses', '  uMain in ''uMain.pas'';', 'begin', 'end.']));
    Fx.Put('plain\App.dproj', TT4.Dproj('', '', ''));
    Fx.Put('plain\uMain.pas', TT4.L(['unit uMain;', 'interface', 'uses uDep;', 'implementation', 'end.']));
    TT4.Stub(Fx, 'uDep', 'plain');
    R:= TT3.Go(Fx, ['reconcile-project', Fx.P('plain\App.dproj'), '--json']);
    J:= TT4.Json(R.Both);
    try
      Chk('D4', (R.ExitCode = 0) and (TT4.CountWith(J, 'missing', 'unit', 'uDep') = 1), 'missing: ' + Missing(J));
    finally
      J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4V166TailsReconcileDprojDpkTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4V166TailsReconcileDprojDpkTest.T1V166TailsReconcileDprojDpkCheck(const pId: string);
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
  TC4Registry.Add('T1V166TailsReconcileDprojDpkCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4V166TailsReconcileDprojDpkTest);

end.