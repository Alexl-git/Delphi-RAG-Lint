unit DLT.T2c3.BackupSet;

/// <summary>`convert-apply` backup set of a .dfm-only conversion: the untouched .pas is backed up
/// and recorded beside the .dfm, the stamp names both backups, and a read-only .pas is refused
/// before any write (but not under --no-backup).</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_backup_set.ps1 (7 checks -> 7 tests, same
/// expectations; fixtures are written from text in the unit). Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_convert_apply_backup_set.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3BackupSetTest = class
  strict private
    FWork: string;
    FBCode: Integer;
    FBOut: string;
    FBDfm: string;
    FBBckEqual: Boolean;
    FBRec: string;
    FBStamp: string;
    FRCode: Integer;
    FROut: string;
    FRIntact: Boolean;
    FRBckCount: Integer;
    FRRecovery: Boolean;
    FNCode: Integer;
    FNOut: string;
    FNPasIntact: Boolean;
    FNDfm: string;
    function MakeFixture(const pName: string): string;
    function Apply(const pDir: string; const pExtra: array of string; out pOut: string): Integer;
  public
    /// <summary>Runs the three scenarios (backed up, read-only, read-only --no-backup) once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Clears read-only flags and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>B1: --apply exit 0 and the .dfm converted.</summary>
    [Test] procedure B1_ApplyConverted;
    /// <summary>B2: OnlyDfm.pas.BCK1 exists and equals the original .pas.</summary>
    [Test] procedure B2_PasBackupEqualsOriginal;
    /// <summary>B3: recovery.txt maps OnlyDfm.pas to its backup.</summary>
    [Test] procedure B3_RecoveryMapsPas;
    /// <summary>B4: the stamp names the .pas and .dfm backups.</summary>
    [Test] procedure B4_StampNamesBackups;
    /// <summary>B5: control: the .dfm is backed up and recorded too.</summary>
    [Test] procedure B5_DfmBackedUpToo;
    /// <summary>R1: a read-only .pas is refused before any write.</summary>
    [Test] procedure R1_ReadOnlyRefused;
    /// <summary>R2: control: read-only .pas under --no-backup converts the .dfm only.</summary>
    [Test] procedure R2_ReadOnlyNoBackup;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.T2c3.Common,
  DLT.WorkDir;

function TDLT2c3BackupSetTest.MakeFixture(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(Result);
  TCA.Write(TPath.Combine(Result, 'LibA.pas'), 'unit LibA;'#10'interface'#10'uses System.Classes;'#10'type'#10 +
    '  TSrcTable = class(TComponent)'#10'  private'#10'    FCaption: string;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  end;'#10'implementation'#10'end.'#10);
  TCA.Write(TPath.Combine(Result, 'LibB.pas'), 'unit LibB;'#10'interface'#10'uses System.Classes;'#10'type'#10 +
    '  TDstTable = class(TComponent)'#10'  private'#10'    FTitle: string;'#10'  published'#10 +
    '    property Title: string read FTitle write FTitle;'#10'  end;'#10'implementation'#10'end.'#10);
  TCA.Write(TPath.Combine(Result, 'OnlyDfm.pas'), 'unit OnlyDfm;'#10#10'interface'#10#10'uses'#10'  System.Classes, LibA, LibB;'#10#10 +
    'type'#10'  TOnlyDfm = class(TDataModule)'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
  TCA.Write(TPath.Combine(Result, 'OnlyDfm.dfm'), 'object OnlyDfm: TOnlyDfm'#10'  object tbl: TSrcTable'#10'    Caption = ''t'''#10'  end'#10'end'#10);
  TCA.Write(TPath.Combine(Result, 'r.rules'), '#convert LibA.TSrcTable -> LibB.TDstTable, LibB'#10'#link Title <- Caption'#10);
  TDLEngine.Run(['index', Result, '--db', TPath.Combine(Result, 'fx.sqlite')], FWork);
end;

function TDLT2c3BackupSetTest.Apply(const pDir: string; const pExtra: array of string; out pOut: string): Integer;
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(pDir, 'OnlyDfm.pas'), '--rules', TPath.Combine(pDir, 'r.rules'),
    '--db', TPath.Combine(pDir, 'fx.sqlite'), '--apply'];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TCA.Run(Args, FWork);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

procedure TDLT2c3BackupSetTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-backupset');
  var D: string:= MakeFixture('b');
  var PasOrig: string:= TCA.Hash(TPath.Combine(D, 'OnlyDfm.pas'));
  FBCode:= Apply(D, [], FBOut);
  FBDfm:= TCA.Text(TPath.Combine(D, 'OnlyDfm.dfm'));
  FBBckEqual:= TFile.Exists(TPath.Combine(D, 'OnlyDfm.pas.BCK1')) and (TCA.Hash(TPath.Combine(D, 'OnlyDfm.pas.BCK1')) = PasOrig);
  FBRec:= if TFile.Exists(TPath.Combine(D, 'recovery.txt')) then TCA.Text(TPath.Combine(D, 'recovery.txt')) else '';
  var Head: TArray<string>:= TFile.ReadAllLines(TPath.Combine(D, 'OnlyDfm.pas'));
  FBStamp:= Head[0] + #10 + Head[1];
  D:= MakeFixture('r');
  var Hp: string:= TCA.Hash(TPath.Combine(D, 'OnlyDfm.pas'));
  var Hd: string:= TCA.Hash(TPath.Combine(D, 'OnlyDfm.dfm'));
  TFile.SetAttributes(TPath.Combine(D, 'OnlyDfm.pas'), [TFileAttribute.faReadOnly]);
  FRCode:= Apply(D, [], FROut);
  FRIntact:= (TCA.Hash(TPath.Combine(D, 'OnlyDfm.pas')) = Hp) and (TCA.Hash(TPath.Combine(D, 'OnlyDfm.dfm')) = Hd);
  FRBckCount:= TCA.FileCount(D, '*.BCK*');
  FRRecovery:= TFile.Exists(TPath.Combine(D, 'recovery.txt'));
  D:= MakeFixture('n');
  Hp:= TCA.Hash(TPath.Combine(D, 'OnlyDfm.pas'));
  TFile.SetAttributes(TPath.Combine(D, 'OnlyDfm.pas'), [TFileAttribute.faReadOnly]);
  FNCode:= Apply(D, ['--no-backup'], FNOut);
  FNPasIntact:= TCA.Hash(TPath.Combine(D, 'OnlyDfm.pas')) = Hp;
  FNDfm:= TCA.Text(TPath.Combine(D, 'OnlyDfm.dfm'));
end;

procedure TDLT2c3BackupSetTest.TearDownFixture;
begin
  for var F: string in TDirectory.GetFiles(FWork, '*', TSearchOption.soAllDirectories) do
    TFile.SetAttributes(F, []);
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3BackupSetTest.B1_ApplyConverted;
begin
  Assert.AreEqual(0, FBCode, FBOut);
  Assert.IsTrue(TCA.Rx(FBDfm, 'object tbl: TDstTable'), FBOut);
end;

procedure TDLT2c3BackupSetTest.B2_PasBackupEqualsOriginal;
begin
  Assert.IsTrue(FBBckEqual, 'OnlyDfm.pas.BCK1 exists and equals the original');
end;

procedure TDLT2c3BackupSetTest.B3_RecoveryMapsPas;
begin
  Assert.IsTrue(TCA.Rx(FBRec, 'OnlyDfm\.pas -> \S*OnlyDfm\.pas\.BCK1'), FBRec);
end;

procedure TDLT2c3BackupSetTest.B4_StampNamesBackups;
begin
  Assert.IsTrue(TCA.Rx(FBStamp, '//   backup: \S*OnlyDfm\.pas\.BCK1 / \S*OnlyDfm\.dfm\.BCK1 ; rules: '), FBStamp);
end;

procedure TDLT2c3BackupSetTest.B5_DfmBackedUpToo;
begin
  Assert.IsTrue(TCA.Rx(FBRec, 'OnlyDfm\.dfm -> \S*OnlyDfm\.dfm\.BCK1'), FBRec);
end;

procedure TDLT2c3BackupSetTest.R1_ReadOnlyRefused;
begin
  Assert.AreEqual(2, FRCode, FROut);
  Assert.IsTrue(TCA.Rx(FROut, 'read-only'), FROut);
  Assert.IsTrue(FRIntact, 'both files intact');
  Assert.AreEqual(0, FRBckCount, 'no .BCK files');
  Assert.IsFalse(FRRecovery, 'no recovery.txt');
end;

procedure TDLT2c3BackupSetTest.R2_ReadOnlyNoBackup;
begin
  Assert.AreEqual(0, FNCode, FNOut);
  Assert.IsTrue(FNPasIntact, '.pas untouched');
  Assert.IsTrue(TCA.Rx(FNDfm, 'object tbl: TDstTable'), FNOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3BackupSetTest);

end.
