unit DLT.T4e4.ReconcileBackupName;

/// <summary>Twin of run_reconcile_backup_name.ps1 (RECONCILE-BACKUP-NAME-FP): reconcile-project must not call a LIVE unit stale because its NAME contains "backup" (Conv.Backup); a backup-shaped name (uCache_BACKUP) must still be stale (positive control).</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1. The runner copies the engine beside no drag-lint.json so the manifest glob "*BACKUP*" cannot add a second source of the false positive; the twin uses the hermetic engine of TT3 (TT3.Go pHermetic = True: exe, dlls, castlib and rules, no manifest). Scratch is a TDLWorkDir folder. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reconcile_backup_name.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4ReconcileBackupNameTest = class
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
    procedure T1ReconcileBackupNameCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T4e4.Common;

const
  KEYS: array[0..2] of string = (
  'C1',
  'C2',
  'C3');
  CHECKS: array[0..2] of string = (
  'both units reach the report as MISSING (scenario fires)',
  'a backup-shaped name stays STALE (positive control)',
  'a live unit whose name merely contains Backup is NOT stale');



/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4ReconcileBackupNameTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4ReconcileBackupNameTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4reconcilebackupname');
  try
    Fx.Put('App.dpr', TT4.L(['program App;', 'uses', '  uMain in ''uMain.pas'';', 'begin', 'end.']));
    Fx.Put('App.dproj', TT4.Dproj('', '', '<DCCReference Include="uMain.pas"/>'));
    Fx.Put('uMain.pas', TT4.L(['unit uMain;', 'interface', 'uses Conv.Backup, uCache_BACKUP;', 'implementation', 'end.']));
    TT4.Stub(Fx, 'Conv.Backup');
    TT4.Stub(Fx, 'uCache_BACKUP');
    var Rep: string:= TT4.Both(Fx, ['reconcile-project', Fx.P('App.dpr')], True);
    Chk('C1', C4Rx(Rep, 'MISSING[\s\S]*Conv\.Backup') and C4Rx(Rep, 'MISSING[\s\S]*uCache_BACKUP'), Rep);
    var Stale: string:= TT4.Slice(Rep, 'STALE', 'SUGGESTED');
    Chk('C2', C4Rx(Stale, 'uCache_BACKUP'), Stale);
    Chk('C3', (Stale <> '') and not C4Rx(Stale, 'Conv\.Backup'), Stale);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4ReconcileBackupNameTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4ReconcileBackupNameTest.T1ReconcileBackupNameCheck(const pId: string);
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
  TC4Registry.Add('T1ReconcileBackupNameCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4ReconcileBackupNameTest);

end.