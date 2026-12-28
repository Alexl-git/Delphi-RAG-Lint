unit DLT.T4e4.ReconcileDpk;

/// <summary>Twin of run_reconcile_dpk.ps1 (v164 CLI-TAILS item 7): reconcile-project accepts a package (.dpk); the package's contains clause is the member list, and --apply on a .dpk writes nothing.</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1 (K1..K3). The runner's SKIP (exit 77) for a missing engine is not a Check: the twin raises on a missing engine. Scratch is a TDLWorkDir folder, not a bare TEMP folder. The engine is a SPAWNED engine (TT3.Go). Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reconcile_dpk.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4ReconcileDpkTest = class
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
    procedure T1ReconcileDpkCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e4.Common;

const
  KEYS: array[0..2] of string = (
  'K1',
  'K2',
  'K3');
  CHECKS: array[0..2] of string = (
  'K1 .dpk accepted, JSON with ''missing'' (exit 0)',
  'K2 PkgC (used by PkgB, in neither list) is missing; PkgB (in contains) is not',
  'K3 --apply on a .dpk writes nothing');



/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4ReconcileDpkTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4ReconcileDpkTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4reconciledpk');
  try
    TT4.Stub(Fx, 'PkgA');
    Fx.Put('PkgB.pas', TT4.L(['unit PkgB;', 'interface', 'uses PkgC;', 'implementation', 'end.']));
    TT4.Stub(Fx, 'PkgC');
    Fx.Put('P.dpk', TT4.L(['package P;', 'requires', '  rtl;', 'contains', '  PkgA in ''PkgA.pas'',', '  PkgB in ''PkgB.pas'';', 'end.']));
    Fx.Put('P.dproj', TT4.Dproj('', '', '<DCCReference Include="PkgA.pas"/>'));
    var Before: string:= TT4.Hashes(Fx.Work);
    var R: TDLProcResult:= TT3.Go(Fx, ['reconcile-project', Fx.P('P.dpk'), '--json']);
    var J: TJSONValue:= TT4.Json(R.StdOut);
    try
      Chk('K1', (R.ExitCode = 0) and (J <> nil) and (J.FindValue('missing') <> nil), 'exit ' + IntToStr(R.ExitCode) + ', json ' + BoolToStr(J <> nil, True));
      { 2.10: the contains clause lists the members of a package, as the uses clause of a program does }
      Chk('K2', (J <> nil) and (TT4.CountWith(J, 'missing', 'unit', 'PkgC') = 1) and (TT4.CountWith(J, 'missing', 'unit', 'PkgB') = 0), TT4.MemberText(J, 'missing'));
    finally
      J.Free;
    end;
    TT3.Go(Fx, ['reconcile-project', Fx.P('P.dpk'), '--apply']);
    Chk('K3', Before = TT4.Hashes(Fx.Work), 'a file changed after --apply');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4ReconcileDpkTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4ReconcileDpkTest.T1ReconcileDpkCheck(const pId: string);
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
  TC4Registry.Add('T1ReconcileDpkCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4ReconcileDpkTest);

end.