unit DLT.T2c3.Atomic;

/// <summary>`convert-apply` atomicity: nested parent/children blocks, three levels, adjacent blocks,
/// rollback of a failing write (and of a failing rollback), --only on a parent, and the
/// all-or-nothing refusal of an overlapping edit set.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_atomic.ps1 (V, A1-A8, E1-E5, D1-D3, B1-B5 = 22
/// checks -> 22 tests, same expectations). NOT twinned: C1 (dcc64 compile of the converted modules)
/// and LOAD1 (Delphi DfmLoadCheck driver) -- both spawn the Delphi compiler (see TWINNED.txt).
/// Fixtures areas\t2c3\fixtures\atomic. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  System.Generics.Collections;

type
  /// <summary>run_convert_apply_atomic.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@19f1 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3AtomicTest = class
  strict private
    FWork: string;
    FDb: string;
    FCode: TDictionary<string, Integer>;
    FOut: TDictionary<string, string>;
    FTxt: TDictionary<string, string>;
    FJ: TDictionary<string, TJSONValue>;
    function P(const pName: string): string;
    procedure Apply(const pKey: string; const pUnits: array of string; const pExtra: array of string);
    function Dfm(const pKey: string): string;
  public
    /// <summary>Writes the fixtures, indexes them and runs every scenario once, in the runner's order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees parsed reports and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>A1: NestDM dry run: exit 0, ok, five instances converted.</summary>
    [Test] procedure A1_NestDryRun;
    /// <summary>A2: --apply exit 0 and no refused edit set.</summary>
    [Test] procedure A2_ApplyNoRefusal;
    /// <summary>A3: the .dfm holds each block once with its To type.</summary>
    [Test] procedure A3_DfmEachBlockOnce;
    /// <summary>A4: children stay nested, each written by its own re-emit.</summary>
    [Test] procedure A4_ChildrenNested;
    /// <summary>A5: the .pas fields retyped, LibB once, access sites rewritten once.</summary>
    [Test] procedure A5_PasRetyped;
    /// <summary>A6: three levels converted once, grandchild inside the child.</summary>
    [Test] procedure A6_ThreeLevels;
    /// <summary>A7: the mixed parent keeps its plain child verbatim.</summary>
    [Test] procedure A7_MixedParent;
    /// <summary>A8: twelve adjacent converted blocks each land intact in order.</summary>
    [Test] procedure A8_AdjacentBlocks;
    /// <summary>E1: a write failing after the first file: exit 2, rolled back.</summary>
    [Test] procedure E1_WriteFailRollsBack;
    /// <summary>E2: both files byte-identical to the originals.</summary>
    [Test] procedure E2_FilesRestored;
    /// <summary>E3: the .BCK backups exist and equal the originals.</summary>
    [Test] procedure E3_BackupsEqualOriginals;
    /// <summary>E4: --no-backup rolls back from the bytes read before the write.</summary>
    [Test] procedure E4_NoBackupRollback;
    /// <summary>E5: a rollback that itself fails reports PARTLY converted and the .BCK pointer.</summary>
    [Test] procedure E5_RollbackFails;
    /// <summary>D1: --only tbl: matched, included children, three instances.</summary>
    [Test] procedure D1_OnlyJson;
    /// <summary>D2: text mode names each included child.</summary>
    [Test] procedure D2_OnlyText;
    /// <summary>D3: --apply --only tbl: .dfm and .pas agree.</summary>
    [Test] procedure D3_OnlyApply;
    /// <summary>B1: dry run of a refused edit set: exit 1, ok=false, error names the refusal.</summary>
    [Test] procedure B1_RefusedDryRun;
    /// <summary>B2: --apply: exit 1, an ERROR line naming the refusal.</summary>
    [Test] procedure B2_RefusedApply;
    /// <summary>B3: --apply wrote nothing.</summary>
    [Test] procedure B3_NothingWritten;
    /// <summary>B4: with backups: nothing written, no .BCK, no recovery record added.</summary>
    [Test] procedure B4_NoBackupsNoRecovery;
    /// <summary>B5: batch: only DupForm fails, PlainDM is converted.</summary>
    [Test] procedure B5_BatchPartial;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.T2c3.Common,
  DLT.WorkDir;

const
  SET_NAME = 'atomic';
  CRLF = #13#10;
  ADJ_COUNT = 12;

function TDLT2c3AtomicTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TDLT2c3AtomicTest.Dfm(const pKey: string): string;
begin
  Result:= FTxt[pKey];  // dl:ok dictionary-get-without-check@cacc -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
end;

procedure TDLT2c3AtomicTest.Apply(const pKey: string; const pUnits: array of string; const pExtra: array of string);
begin
  var Args: TArray<string>:= TCA.Conv(FWork, pUnits, ['--rules', P('nest.rules'), '--db', FDb]);
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TCA.Run(Args, FWork);
  FCode.AddOrSetValue(pKey, R.ExitCode);
  FOut.AddOrSetValue(pKey, R.Both);
  var J: TJSONValue:= TCA.Json(R.Both);
  if FJ.ContainsKey(pKey) then  // dl:ok double-dictionary-lookup@8d02 -- REVIEWED 2026-12-03 DTEST2c: fixture bookkeeping, not a hot path
    FJ[pKey].Free;
  FJ.AddOrSetValue(pKey, J);
end;

procedure TDLT2c3AtomicTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-atomic');
  FCode:= TDictionary<string, Integer>.Create;
  FOut:= TDictionary<string, string>.Create;
  FTxt:= TDictionary<string, string>.Create;
  FJ:= TDictionary<string, TJSONValue>.Create;
  TCA.Put(FWork, SET_NAME, ['LibA.pas', 'LibB.pas', 'NestDM.pas', 'NestDM.dfm', 'Nest3DM.pas', 'Nest3DM.dfm', 'DupForm.pas',
    'DupForm.dfm', 'PlainDM.pas', 'PlainDM.dfm', 'nest.rules']);
  var AdjPas: string:= 'unit AdjDM;'#10#10'interface'#10#10'uses'#10'  System.Classes, LibA;'#10#10'type'#10'  TAdjDM = class(TDataModule)'#10;
  var AdjDfm: string:= 'object AdjDM: TAdjDM'#10;
  for var Q: Integer:= 1 to ADJ_COUNT do
  begin
    AdjPas:= AdjPas + Format('    t%d: TSrcTable;'#10'    t%df: TSrcField;'#10, [Q, Q]);  // dl:ok concat-in-loop@d766 -- REVIEWED 2026-12-03 DTEST2c: builds a short diagnostic or test-data string of a few items
    AdjDfm:= AdjDfm + Format('  object t%d: TSrcTable'#10'    Caption = ''t%d'''#10'    object t%df: TSrcField'#10 +  // dl:ok concat-in-loop@eb59 -- REVIEWED 2026-12-03 DTEST2c: builds a short diagnostic or test-data string of a few items
      '      Caption = ''f%d'''#10'    end'#10'  end'#10, [Q, Q, Q, Q]);
  end;
  TCA.Write(P('AdjDM.pas'), AdjPas + '  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
  TCA.Write(P('AdjDM.dfm'), AdjDfm + 'end'#10);
  for var Rb: string in ['RollA', 'RollB', 'RollC'] do
  begin
    TCA.Write(P(Rb + '.pas'), 'unit ' + Rb + ';'#10#10'interface'#10#10'uses'#10'  System.Classes, LibA;'#10#10'type'#10 +
      '  T' + Rb + ' = class(TDataModule)'#10'    rt: TSrcTable;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
    TCA.Write(P(Rb + '.dfm'), 'object ' + Rb + ': T' + Rb + #10'  object rt: TSrcTable'#10'    Caption = ''r'''#10'  end'#10'end'#10);
  end;
  TCA.Write(P('NestOnly.pas'), TCA.Text(P('NestDM.pas')).Replace('NestDM', 'NestOnly'));
  TCA.Write(P('NestOnly.dfm'), TCA.Text(P('NestDM.dfm')).Replace('NestDM', 'NestOnly'));
  FDb:= P('fx.sqlite');
  FCode.Add('V', TDLEngine.Run(['index', FWork, '--db', FDb], FWork).ExitCode);
  // (a) nested parent + children
  Apply('A1', ['NestDM.pas'], ['--format', 'json']);
  Apply('A2', ['NestDM.pas'], ['--apply', '--no-backup']);
  FTxt.Add('NestDM.dfm', TCA.Text(P('NestDM.dfm')));
  FTxt.Add('NestDM.pas', TCA.Text(P('NestDM.pas')));
  // (a2) three levels
  Apply('A6', ['Nest3DM.pas'], ['--apply', '--no-backup']);
  FTxt.Add('Nest3DM.dfm', TCA.Text(P('Nest3DM.dfm')));
  FTxt.Add('Nest3DM.pas', TCA.Text(P('Nest3DM.pas')));
  // (a3) adjacent blocks
  Apply('A8', ['AdjDM.pas'], ['--apply', '--no-backup']);
  FTxt.Add('AdjDM.dfm', TCA.Text(P('AdjDM.dfm')));
  // (e) rollback
  FTxt.Add('RollA.pas', TCA.Hash(P('RollA.pas')));
  FTxt.Add('RollA.dfm', TCA.Hash(P('RollA.dfm')));
  TCA.Env('DRAGLINT_TEST_FAIL_WRITE_AT', '2');
  try
    Apply('E1', ['RollA.pas'], ['--apply']);
  finally
    TCA.Env('DRAGLINT_TEST_FAIL_WRITE_AT', '');
  end;
  FTxt.Add('RollA.pas.after', TCA.Hash(P('RollA.pas')));
  FTxt.Add('RollA.dfm.after', TCA.Hash(P('RollA.dfm')));
  FTxt.Add('RollA.bck', IntToStr(TCA.FileCount(FWork, 'RollA.*.BCK*')));
  var BckOk: Boolean:= True;
  for var B: string in TDirectory.GetFiles(FWork, 'RollA.*.BCK*') do
    if (TCA.Hash(B) <> FTxt['RollA.pas']) and (TCA.Hash(B) <> FTxt['RollA.dfm']) then
      BckOk:= False;
  FTxt.Add('RollA.bckok', BoolToStr(BckOk, True));
  FTxt.Add('RollB.pas', TCA.Hash(P('RollB.pas')));
  FTxt.Add('RollB.dfm', TCA.Hash(P('RollB.dfm')));
  TCA.Env('DRAGLINT_TEST_FAIL_WRITE_AT', '2');
  try
    Apply('E4', ['RollB.pas'], ['--apply', '--no-backup']);
  finally
    TCA.Env('DRAGLINT_TEST_FAIL_WRITE_AT', '');
  end;
  FTxt.Add('RollB.pas.after', TCA.Hash(P('RollB.pas')));
  FTxt.Add('RollB.dfm.after', TCA.Hash(P('RollB.dfm')));
  TCA.Env('DRAGLINT_TEST_FAIL_WRITE_AT', '2');
  TCA.Env('DRAGLINT_TEST_FAIL_ROLLBACK', '1');
  try
    Apply('E5', ['RollC.pas'], ['--apply']);
  finally
    TCA.Env('DRAGLINT_TEST_FAIL_WRITE_AT', '');
    TCA.Env('DRAGLINT_TEST_FAIL_ROLLBACK', '');
  end;
  // (c) --only a parent
  Apply('D1', ['NestOnly.pas'], ['--only', 'tbl', '--format', 'json']);
  Apply('D2', ['NestOnly.pas'], ['--only', 'tbl']);
  Apply('D3', ['NestOnly.pas'], ['--only', 'tbl', '--apply', '--no-backup']);
  FTxt.Add('NestOnly.dfm', TCA.Text(P('NestOnly.dfm')));
  FTxt.Add('NestOnly.pas', TCA.Text(P('NestOnly.pas')));
  // (b) all-or-nothing
  FTxt.Add('Dup.pas', TCA.Hash(P('DupForm.pas')));
  FTxt.Add('Dup.dfm', TCA.Hash(P('DupForm.dfm')));
  Apply('B1', ['DupForm.pas'], ['--format', 'json']);
  Apply('B2', ['DupForm.pas'], ['--apply', '--no-backup']);
  FTxt.Add('Dup.pas.b2', TCA.Hash(P('DupForm.pas')));
  FTxt.Add('Dup.dfm.b2', TCA.Hash(P('DupForm.dfm')));
  var Rec0: string:= if TFile.Exists(P('recovery.txt')) then TCA.Hash(P('recovery.txt')) else '';
  Apply('B4', ['DupForm.pas'], ['--apply']);
  FTxt.Add('Rec0', Rec0);
  FTxt.Add('Rec1', if TFile.Exists(P('recovery.txt')) then TCA.Hash(P('recovery.txt')) else '');
  FTxt.Add('Dup.pas.b4', TCA.Hash(P('DupForm.pas')));
  FTxt.Add('Dup.dfm.b4', TCA.Hash(P('DupForm.dfm')));
  FTxt.Add('Dup.bck', IntToStr(TCA.FileCount(FWork, 'DupForm.*.BCK*')));
  FTxt.Add('Plain.pas', TCA.Hash(P('PlainDM.pas')));
  Apply('B5', ['DupForm.pas', 'PlainDM.pas'], ['--apply', '--no-backup', '--format', 'json']);
  FTxt.Add('Plain.pas.after', TCA.Hash(P('PlainDM.pas')));
  FTxt.Add('Dup.pas.b5', TCA.Hash(P('DupForm.pas')));
  FTxt.Add('PlainDM.dfm', TCA.Text(P('PlainDM.dfm')));
end;

procedure TDLT2c3AtomicTest.TearDownFixture;
begin
  for var V: TJSONValue in FJ.Values do
    V.Free;
  FJ.Free;
  FCode.Free;
  FOut.Free;
  FTxt.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3AtomicTest.V_IndexBuilt;
begin
  Assert.AreEqual(0, FCode['V'], 'index exit code');  // dl:ok dictionary-get-without-check@6638 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3AtomicTest.A1_NestDryRun;
begin
  Assert.AreEqual(0, FCode['A1'], FOut['A1']);  // dl:ok dictionary-get-without-check@f729 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsNotNull(FJ['A1'], 'json parses');  // dl:ok dictionary-get-without-check@bda4 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual('true', TCA.Str(FJ['A1'], 'ok'), 'ok');
  Assert.AreEqual(5, TCA.Count(FJ['A1'], 'converted'), FOut['A1']);  // dl:ok magic-literal@fc5a -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

procedure TDLT2c3AtomicTest.A2_ApplyNoRefusal;
begin
  Assert.AreEqual(0, FCode['A2'], FOut['A2']);  // dl:ok dictionary-get-without-check@320c -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsFalse(TCA.Rx(FOut['A2'], 'refused \d+ edit'), FOut['A2']);
end;

procedure TDLT2c3AtomicTest.A3_DfmEachBlockOnce;
begin
  var D: string:= Dfm('NestDM.dfm');
  Assert.AreEqual(1, TCA.RxCount(D, 'object tbl: TDstTable'), D);
  Assert.AreEqual(1, TCA.RxCount(D, 'object tblID: TDstField'), D);
  Assert.AreEqual(1, TCA.RxCount(D, 'object tblName: TDstField'), D);
  Assert.AreEqual(1, TCA.RxCount(D, 'object tbl2: TDstTable'), D);
  Assert.AreEqual(1, TCA.RxCount(D, 'object tbl2ID: TDstField'), D);
  Assert.IsFalse(TCA.Rx(D, 'TSrc'), D);
end;

procedure TDLT2c3AtomicTest.A4_ChildrenNested;
begin
  Assert.Contains(Dfm('NestDM.dfm'), '  object tbl: TDstTable' + CRLF + '    Title = ''t''' + CRLF + '    object tblID: TDstField' + CRLF +
    '      Title = ''id''' + CRLF + '      Flag2 = True' + CRLF + '    end' + CRLF + '    object tblName: TDstField' + CRLF +
    '      Title = ''name''' + CRLF + '      Flag2 = True' + CRLF + '    end' + CRLF + '  end' + CRLF, Dfm('NestDM.dfm'));
end;

procedure TDLT2c3AtomicTest.A5_PasRetyped;
begin
  var S: string:= FTxt['NestDM.pas'];  // dl:ok dictionary-get-without-check@adc1 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsTrue(TCA.Rx(S, 'tbl: TDstTable;') and TCA.Rx(S, 'tblID: TDstField;') and TCA.Rx(S, 'tblName: TDstField;') and
    TCA.Rx(S, 'tbl2ID: TDstField;'), S);
  Assert.AreEqual(1, TCA.RxCount(S, '\bLibB\b'), 'LibB once: ' + S);
  Assert.IsTrue(TCA.Rx(S, 'tbl\.Title := tblID\.Title \+ tbl2ID\.Title;'), S);
end;

procedure TDLT2c3AtomicTest.A6_ThreeLevels;
begin
  var D: string:= Dfm('Nest3DM.dfm');
  Assert.AreEqual(0, FCode['A6'], FOut['A6']);  // dl:ok dictionary-get-without-check@7709 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.Contains(D, '  object tbl: TDstTable' + CRLF + '    Title = ''t''' + CRLF + '    object fld: TDstField' + CRLF +
    '      Title = ''f''' + CRLF + '      Flag2 = True' + CRLF + '      object sub: TDstField' + CRLF + '        Title = ''s''' + CRLF +
    '        Flag2 = True' + CRLF + '      end' + CRLF + '    end' + CRLF, D);
  Assert.AreEqual(1, TCA.RxCount(D, 'object sub:'), D);
end;

procedure TDLT2c3AtomicTest.A7_MixedParent;
begin
  var D: string:= Dfm('Nest3DM.dfm');
  var S: string:= FTxt['Nest3DM.pas'];  // dl:ok dictionary-get-without-check@83bc -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.Contains(D, '    object plain: TPlainChild' + CRLF + '      Caption = ''p''' + CRLF + '    end' + CRLF + '  end' + CRLF, D);
  Assert.IsTrue(TCA.Rx(S, 'fld: TDstField;') and TCA.Rx(S, 'sub: TDstField;') and TCA.Rx(S, 'plain: TPlainChild;'), S);
end;

procedure TDLT2c3AtomicTest.A8_AdjacentBlocks;
begin
  var D: string:= Dfm('AdjDM.dfm');
  Assert.AreEqual(0, FCode['A8'], FOut['A8']);  // dl:ok dictionary-get-without-check@d054 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  for var Q: Integer:= 1 to ADJ_COUNT do
    Assert.Contains(D, Format('  object t%d: TDstTable' + CRLF + '    Title = ''t%d''' + CRLF + '    object t%df: TDstField' + CRLF +
      '      Title = ''f%d''' + CRLF + '      Flag2 = True' + CRLF + '    end' + CRLF + '  end' + CRLF, [Q, Q, Q, Q]), 'block ' + IntToStr(Q));
  Assert.IsFalse(TCA.Rx(D, 'TSrc'), D);
end;

procedure TDLT2c3AtomicTest.E1_WriteFailRollsBack;
begin
  Assert.AreEqual(2, FCode['E1'], FOut['E1']);  // dl:ok dictionary-get-without-check@a0e3 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsTrue(TCA.Rx(FOut['E1'], 'write failed for RollA\.pas: EWriteStopped: .*Every file of this change has its old text again\.\s+\[[^\]]*RollA\.(pas|dfm)\] -- rolled back, unit not changed'), FOut['E1']);
end;

procedure TDLT2c3AtomicTest.E2_FilesRestored;
begin
  Assert.AreEqual(FTxt['RollA.pas'], FTxt['RollA.pas.after'], 'RollA.pas hash');  // dl:ok dictionary-get-without-check@e2d5 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual(FTxt['RollA.dfm'], FTxt['RollA.dfm.after'], 'RollA.dfm hash');
end;

procedure TDLT2c3AtomicTest.E3_BackupsEqualOriginals;
begin
  Assert.AreEqual('2', FTxt['RollA.bck'], 'number of .BCK files');  // dl:ok dictionary-get-without-check@5518 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual('True', FTxt['RollA.bckok'], 'every .BCK equals an original');
end;

procedure TDLT2c3AtomicTest.E4_NoBackupRollback;
begin
  Assert.AreEqual(2, FCode['E4'], FOut['E4']);  // dl:ok dictionary-get-without-check@7e2d -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsTrue(TCA.Rx(FOut['E4'], 'rolled back, unit not changed'), FOut['E4']);
  Assert.AreEqual(FTxt['RollB.pas'], FTxt['RollB.pas.after'], 'RollB.pas hash');  // dl:ok dictionary-get-without-check@b663 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual(FTxt['RollB.dfm'], FTxt['RollB.dfm.after'], 'RollB.dfm hash');
end;

procedure TDLT2c3AtomicTest.E5_RollbackFails;
begin
  Assert.AreEqual(2, FCode['E5'], FOut['E5']);  // dl:ok dictionary-get-without-check@cde9 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsTrue(TCA.Rx(FOut['E5'], 'rollback FAILED for .*RollC\.(pas|dfm): the unit may be PARTLY converted; restore it from the \.BCK backups'),
    FOut['E5']);
end;

procedure TDLT2c3AtomicTest.D1_OnlyJson;
begin
  Assert.AreEqual(0, FCode['D1'], FOut['D1']);  // dl:ok dictionary-get-without-check@43cc -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsNotNull(FJ['D1'], 'json parses');  // dl:ok dictionary-get-without-check@5fab -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual('tbl', TCA.Join(TCA.Pluck(FJ['D1'], 'only_matched', ''), ','), 'only_matched');
  var Inc: TArray<string>:= nil;
  var Arr: TJSONArray:= TCA.Node(FJ['D1'], 'only_included') as TJSONArray;
  if Arr <> nil then
    for var E: TJSONValue in Arr do
      Inc:= Inc + [TCA.Str(E, 'name') + '<' + TCA.Str(E, 'parent')];
  Assert.AreEqual('tblID<tbl,tblName<tbl', TCA.Join(Inc, ','), 'only_included');
  Assert.AreEqual(3, TCA.Count(FJ['D1'], 'converted'), FOut['D1']);  // dl:ok magic-literal@1a9c -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

procedure TDLT2c3AtomicTest.D2_OnlyText;
begin
  Assert.AreEqual(0, FCode['D2'], FOut['D2']);  // dl:ok dictionary-get-without-check@c25a -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsTrue(TCA.Rx(FOut['D2'], '(?m)^--only: tblID converts too -- nested in tbl'), FOut['D2']);
  Assert.IsTrue(TCA.Rx(FOut['D2'], '(?m)^--only: tblName converts too -- nested in tbl'), FOut['D2']);
end;

procedure TDLT2c3AtomicTest.D3_OnlyApply;
begin
  var D: string:= FTxt['NestOnly.dfm'];  // dl:ok dictionary-get-without-check@a488 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  var S: string:= FTxt['NestOnly.pas'];
  Assert.AreEqual(0, FCode['D3'], FOut['D3']);  // dl:ok dictionary-get-without-check@7b59 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsTrue(TCA.Rx(D, 'object tblID: TDstField') and TCA.Rx(S, 'tblID: TDstField;') and TCA.Rx(S, 'tblName: TDstField;'), D + CRLF + S);
  Assert.IsTrue(TCA.Rx(D, 'object tbl2: TSrcTable') and TCA.Rx(D, 'object tbl2ID: TSrcField') and TCA.Rx(S, 'tbl2ID: TSrcField;'), D + CRLF + S);
end;

procedure TDLT2c3AtomicTest.B1_RefusedDryRun;
begin
  Assert.AreEqual(1, FCode['B1'], FOut['B1']);  // dl:ok dictionary-get-without-check@30cd -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsNotNull(FJ['B1'], 'json parses');  // dl:ok dictionary-get-without-check@22b3 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual('false', TCA.Str(FJ['B1'], 'ok'), 'ok');
  Assert.IsTrue(TCA.Rx(TCA.Str(FJ['B1'], 'error'), 'refused \d+ edit\(s\) to .*DupForm\.dfm -- overlapping delete ranges'), FOut['B1']);
  Assert.IsTrue(TCA.Rx(TCA.Str(FJ['B1'], 'error'), 'unit not changed, nothing written'), FOut['B1']);
end;

procedure TDLT2c3AtomicTest.B2_RefusedApply;
begin
  Assert.AreEqual(1, FCode['B2'], FOut['B2']);  // dl:ok dictionary-get-without-check@cccd -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsTrue(TCA.Rx(FOut['B2'], '(?m)^ERROR: .*overlapping delete ranges'), FOut['B2']);
end;

procedure TDLT2c3AtomicTest.B3_NothingWritten;
begin
  Assert.AreEqual(FTxt['Dup.pas'], FTxt['Dup.pas.b2'], 'DupForm.pas hash');  // dl:ok dictionary-get-without-check@f796 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual(FTxt['Dup.dfm'], FTxt['Dup.dfm.b2'], 'DupForm.dfm hash');
end;

procedure TDLT2c3AtomicTest.B4_NoBackupsNoRecovery;
begin
  Assert.AreEqual(1, FCode['B4'], FOut['B4']);  // dl:ok dictionary-get-without-check@6c0c -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual(FTxt['Dup.pas'], FTxt['Dup.pas.b4'], 'DupForm.pas hash');  // dl:ok dictionary-get-without-check@ed52 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual(FTxt['Dup.dfm'], FTxt['Dup.dfm.b4'], 'DupForm.dfm hash');
  Assert.AreEqual('0', FTxt['Dup.bck'], 'DupForm .BCK files');
  Assert.AreEqual(FTxt['Rec0'], FTxt['Rec1'], 'recovery.txt unchanged');
end;

procedure TDLT2c3AtomicTest.B5_BatchPartial;
begin
  Assert.AreEqual(1, FCode['B5'], FOut['B5']);  // dl:ok dictionary-get-without-check@2f97 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual(2, TCA.Count(FJ['B5'], 'units'), FOut['B5']);  // dl:ok dictionary-get-without-check@5dcd -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual('false', TCA.Str(FJ['B5'], 'units[0].ok'), 'DupForm ok');
  Assert.AreEqual('true', TCA.Str(FJ['B5'], 'units[1].ok'), 'PlainDM ok');
  Assert.AreEqual(FTxt['Dup.pas'], FTxt['Dup.pas.b5'], 'DupForm.pas hash');  // dl:ok dictionary-get-without-check@94b3 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreNotEqual(FTxt['Plain.pas'], FTxt['Plain.pas.after'], 'PlainDM.pas changed');
  Assert.IsTrue(TCA.Rx(FTxt['PlainDM.dfm'], 'object ptbl: TDstTable'), FTxt['PlainDM.dfm']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3AtomicTest);

end.
