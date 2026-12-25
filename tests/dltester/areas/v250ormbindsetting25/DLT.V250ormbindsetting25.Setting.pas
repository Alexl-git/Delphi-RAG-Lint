unit DLT.V250ormbindsetting25.Setting;

/// <summary>2.5 lane ORMBINDSETTING25: the persistent region 9 timestamp binding (`--timestamp-bind &lt;Unit&gt;.&lt;Routine&gt; --save`
/// stores DL_META 'timestamp_bind'; update-orm and gen-dataservice read it when the option is absent).</summary>
/// <remarks>
/// <para>Scenarios, one engine run each, shared by the tests: (A) a repository whose setting was saved by a gen-dataservice
/// --apply run -- a later update-orm without the option keeps the bind form, a new gen-dataservice uses it, `--timestamp-bind
/// none` overrides it for ONE run (the next run is back on the setting), `none --save` clears it; (B) a repository without
/// the setting -- update-orm of a unit whose hashed region 9 calls the routine is REFUSED (dry run lists it, --apply exits 1,
/// the unit is untouched), `none` regenerates it on purpose, a unit with the default form is not refused (control); (C) a
/// dry run with --save stores nothing.</para>
/// <para>Every scratch folder is a TC4Fx deleted in TearDownFixture. Category v250ormbindsetting25.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step fails.</summary>
  EOrmBindSetting25Setup = class(Exception);

  /// <summary>Persistent region 9 timestamp binding (lane ORMBINDSETTING25).</summary>
  [TestFixture]
  [Category('v250ormbindsetting25')]
  TDLV250OrmBindSetting25 = class
  strict private
    FSetupError: string;
    FA: TC4Fx;
    FB: TC4Fx;
    FSavedUnit: string;
    FKeptUnit: string;
    FKeptExit: Integer;
    FNewUnit: string;
    FNoneUnit: string;
    FBackUnit: string;
    FClearedUnit: string;
    FGuardDryLog: string;
    FGuardDryExit: Integer;
    FGuardApplyLog: string;
    FGuardApplyExit: Integer;
    FGuardUnit: string;
    FNoneApplyExit: Integer;
    FNoneApplyUnit: string;
    FControlLog: string;
    FControlExit: Integer;
    FControlUnit: string;
    FControlBefore: string;
    FDryUnit: string;
    FLegacyLog: string;
    FLegacyBefore: string;
    FLegacyAfter: string;
    procedure RunScenarios;
  public
    /// <summary>Runs the engine scenarios once; an error is kept in FSetupError and each test asserts it is empty first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>`--timestamp-bind X --save --apply` writes the bind form (the saving run itself).</summary>
    [Test] procedure SaveRunWritesBindForm;
    /// <summary>The setting persists: a later update-orm WITHOUT the option leaves the bind form, exit 0, no REFUSED.</summary>
    [Test] procedure SettingKeepsBindFormInLaterUpdate;
    /// <summary>A later gen-dataservice without the option takes the stored routine.</summary>
    [Test] procedure SettingUsedByGenDataservice;
    /// <summary>`--timestamp-bind none` overrides the setting for one run: AsSQLTimeStamp comes back.</summary>
    [Test] procedure NoneOverridesForOneRun;
    /// <summary>The override is per run: the next run without the option is on the setting again (bind form).</summary>
    [Test] procedure OverrideDoesNotChangeSetting;
    /// <summary>`--timestamp-bind none --save --apply` clears the setting: a new gen-dataservice writes AsSQLTimeStamp.</summary>
    [Test] procedure NoneWithSaveClearsSetting;
    /// <summary>No setting, no option, a hashed region 9 calling the routine: the dry run lists REFUSED naming the routine
    /// and the option (exit 0).</summary>
    [Test] procedure GuardDryRunListsRefusal;
    /// <summary>The same with --apply: exit 5 (a unit not written) and the unit is byte-identical (never a silent revert).</summary>
    [Test] procedure GuardApplyRefusesAndKeepsUnit;
    /// <summary>`--timestamp-bind none` on the same unit regenerates it on purpose: exit 0, AsSQLTimeStamp.</summary>
    [Test] procedure NoneAcceptsTheRevert;
    /// <summary>Control: a unit with the default form is not refused without setting and option.</summary>
    [Test] procedure ControlDefaultUnitNotRefused;
    /// <summary>A dry run with --save stores nothing (the next run without the option writes AsSQLTimeStamp).</summary>
    [Test] procedure DryRunSaveStoresNothing;
    /// <summary>The same unit with no hash in its region 9 marker (a legacy unit), no setting and no option: the REFUSED line of
    /// region 9 names the routine and --timestamp-bind, and the unit is unchanged.</summary>
    [Test] procedure LegacyRegionRefusalNamesTheOption;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  BIND = 'uMicNoneDate.BindTimeStamp';
  DDL = 'CREATE TABLE TSB25 (' + #13#10 + '  ID INTEGER NOT NULL,' + #13#10 + '  NAME VARCHAR(40),' + #13#10 +
    '  CTIME TIMESTAMP,' + #13#10 + '  CONSTRAINT PK_TSB25 PRIMARY KEY (ID)' + #13#10 + ');' + #13#10;
  SRV_UNIT = 'uTSB25_SERVER.PAS';
  REPO = 'r.dlrepo';
  MSG_LEN = 600;
  PAT_BIND_CALL = '(?m)^\s*BindTimeStamp\(\w+\.Params\[\d+\],\s*\w+\.CTIME\);';
  PAT_AS_STAMP_SET = '\.Params\[\s*\d+\s*\]\.AsSQLTimeStamp\s*:=';
  PAT_REFUSED = 'REFUSED';
  PAT_HASH_9 = '(DB-RAD 9) hash=[0-9a-f]+';
  PAT_LEGACY_HINT = 'REFUSED region 9, hand code in a region without a hash[^\r\n]*--timestamp-bind <Unit>\.BindTimeStamp';

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EOrmBindSetting25Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + Copy(pR.Both, 1, MSG_LEN));
end;

function RepoPath(pFx: TC4Fx): string;
begin
  Result:= pFx.P(REPO);
end;

{ a fixture with the repository of TSB25 }
function NewFixture(const pName: string): TC4Fx;
begin
  Result:= TC4Fx.Create(pName);
  Result.Put('t.sql', DDL);
  Check(TT3.Go(Result, ['repo', 'init', '--repo', RepoPath(Result)]), 'repo init ' + pName);
  Check(TT3.Go(Result, ['repo', 'seed-fb', '--ddl', Result.P('t.sql'), '--repo', RepoPath(Result), '--apply']), 'repo seed-fb ' + pName);
end;

{ gen-orm into pDir\orm, then gen-dataservice into pDir\srv with pExtra appended; returns the run }
function GenServer(pFx: TC4Fx; const pDir: string; const pExtra: TArray<string>): TDLProcResult;
begin
  TDirectory.CreateDirectory(pFx.P(pDir + '\orm'));
  TDirectory.CreateDirectory(pFx.P(pDir + '\srv'));
  TDirectory.CreateDirectory(pFx.P(pDir + '\cli'));
  Check(TT3.Go(pFx, ['repo', 'gen-orm', '--repo', RepoPath(pFx), '--code-dir', pFx.P(pDir + '\orm'), '--apply', '--no-backup',
    '--no-manifest']), 'gen-orm ' + pDir);
  var Args: TArray<string>:= ['repo', 'gen-dataservice', '--repo', RepoPath(pFx), '--server-dir', pFx.P(pDir + '\srv'),
    '--client-dir', pFx.P(pDir + '\cli'), '--code-dir', pFx.P(pDir + '\orm'), '--no-backup', '--no-manifest'];
  Result:= TT3.Go(pFx, Args + pExtra);
  Check(Result, 'gen-dataservice ' + pDir);
end;

{ update-orm over pDir (orm + srv) with pExtra appended }
function UpdateOrm(pFx: TC4Fx; const pDir: string; const pExtra: TArray<string>): TDLProcResult;
begin
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', RepoPath(pFx), '--code-dir', pFx.P(pDir + '\orm'), '--server-dir',
    pFx.P(pDir + '\srv'), '--no-backup', '--no-manifest'];
  Result:= TT3.Go(pFx, Args + pExtra);
end;

function SrvText(pFx: TC4Fx; const pDir: string): string;
begin
  Result:= pFx.Text(pDir + '\srv\' + SRV_UNIT);
end;

procedure TDLV250OrmBindSetting25.RunScenarios;
begin
  { A: the setting saved by the first run }
  FA:= NewFixture('v250ormbindsettinga');
  GenServer(FA, 'a', ['--timestamp-bind', BIND, '--save', '--apply']);
  FSavedUnit:= SrvText(FA, 'a');
  var R: TDLProcResult:= UpdateOrm(FA, 'a', ['--apply']);
  FKeptExit:= R.ExitCode;
  FKeptUnit:= SrvText(FA, 'a');
  GenServer(FA, 'b', ['--apply']);
  FNewUnit:= SrvText(FA, 'b');
  Check(UpdateOrm(FA, 'a', ['--timestamp-bind', 'none', '--apply']), 'update-orm none (a)');
  FNoneUnit:= SrvText(FA, 'a');
  Check(UpdateOrm(FA, 'a', ['--apply']), 'update-orm back (a)');
  FBackUnit:= SrvText(FA, 'a');
  Check(UpdateOrm(FA, 'a', ['--timestamp-bind', 'none', '--save', '--apply']), 'update-orm none --save (a)');
  GenServer(FA, 'c', ['--apply']);
  FClearedUnit:= SrvText(FA, 'c');

  { B: no setting; a unit whose hashed region 9 holds the bind call, and a default unit as the control }
  FB:= NewFixture('v250ormbindsettingb');
  GenServer(FB, 'g', ['--timestamp-bind', BIND, '--apply']);
  FGuardUnit:= SrvText(FB, 'g');
  R:= UpdateOrm(FB, 'g', []);
  FGuardDryExit:= R.ExitCode;
  FGuardDryLog:= R.Both;
  R:= UpdateOrm(FB, 'g', ['--apply']);
  FGuardApplyExit:= R.ExitCode;
  FGuardApplyLog:= R.Both;
  FGuardUnit:= FGuardUnit + #0 + SrvText(FB, 'g');  // before #0 after the refused apply
  R:= UpdateOrm(FB, 'g', ['--timestamp-bind', 'none', '--apply']);
  FNoneApplyExit:= R.ExitCode;
  FNoneApplyUnit:= SrvText(FB, 'g');
  GenServer(FB, 'd', ['--apply']);
  FControlBefore:= SrvText(FB, 'd');
  R:= UpdateOrm(FB, 'd', ['--apply']);
  FControlExit:= R.ExitCode;
  FControlLog:= R.Both;
  FControlUnit:= SrvText(FB, 'd');

  { C: a dry run with --save stores nothing }
  GenServer(FB, 'e', ['--timestamp-bind', BIND, '--save']);
  GenServer(FB, 'f', ['--apply']);
  FDryUnit:= SrvText(FB, 'f');

  { D: a legacy unit: the bind call in a region 9 without a hash }
  GenServer(FB, 'h', ['--timestamp-bind', BIND, '--apply']);
  FLegacyBefore:= TRegEx.Replace(SrvText(FB, 'h'), PAT_HASH_9, '$1');
  FB.Put('h\srv\' + SRV_UNIT, FLegacyBefore);
  FLegacyLog:= UpdateOrm(FB, 'h', ['--apply']).Both;
  FLegacyAfter:= SrvText(FB, 'h');
end;

procedure TDLV250OrmBindSetting25.SetupFixture;
begin
  try
    RunScenarios;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v250 ORMBINDSETTING25: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV250OrmBindSetting25.TearDownFixture;
begin
  FreeAndNil(FA);
  FreeAndNil(FB);
end;

procedure TDLV250OrmBindSetting25.SaveRunWritesBindForm;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FSavedUnit, PAT_BIND_CALL), 'no BindTimeStamp call: ' + Copy(FSavedUnit, 1, MSG_LEN));
end;

procedure TDLV250OrmBindSetting25.SettingKeepsBindFormInLaterUpdate;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(0, FKeptExit, 'update-orm exit');
  Assert.IsTrue(TRegEx.IsMatch(FKeptUnit, PAT_BIND_CALL), 'bind form lost: ' + Copy(FKeptUnit, 1, MSG_LEN));
  Assert.IsFalse(TRegEx.IsMatch(FKeptUnit, PAT_AS_STAMP_SET), 'AsSQLTimeStamp setter came back');
end;

procedure TDLV250OrmBindSetting25.SettingUsedByGenDataservice;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FNewUnit, PAT_BIND_CALL), 'new unit without the bind call: ' + Copy(FNewUnit, 1, MSG_LEN));
end;

procedure TDLV250OrmBindSetting25.NoneOverridesForOneRun;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FNoneUnit, PAT_AS_STAMP_SET), 'none did not restore AsSQLTimeStamp: ' + Copy(FNoneUnit, 1, MSG_LEN));
  Assert.IsFalse(FNoneUnit.Contains('BindTimeStamp'), 'BindTimeStamp left after none');
end;

procedure TDLV250OrmBindSetting25.OverrideDoesNotChangeSetting;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FBackUnit, PAT_BIND_CALL), 'setting lost after a none run: ' + Copy(FBackUnit, 1, MSG_LEN));
end;

procedure TDLV250OrmBindSetting25.NoneWithSaveClearsSetting;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FClearedUnit, PAT_AS_STAMP_SET), 'setting not cleared: ' + Copy(FClearedUnit, 1, MSG_LEN));
  Assert.IsFalse(FClearedUnit.Contains('BindTimeStamp'), 'BindTimeStamp after none --save');
end;

procedure TDLV250OrmBindSetting25.GuardDryRunListsRefusal;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(0, FGuardDryExit, 'dry run exit');
  Assert.IsTrue(FGuardDryLog.Contains(PAT_REFUSED) and FGuardDryLog.Contains('BindTimeStamp') and
    FGuardDryLog.Contains('--timestamp-bind'), 'no REFUSED naming routine and option: ' + Copy(FGuardDryLog, 1, MSG_LEN));
end;

procedure TDLV250OrmBindSetting25.GuardApplyRefusesAndKeepsUnit;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(5, FGuardApplyExit, 'apply exit: ' + Copy(FGuardApplyLog, 1, MSG_LEN));
  var Parts: TArray<string>:= FGuardUnit.Split([#0]);
  Assert.AreEqual(Parts[0], Parts[1], 'the refused unit changed');
  Assert.IsTrue(TRegEx.IsMatch(Parts[1], PAT_BIND_CALL), 'bind form gone');
end;

procedure TDLV250OrmBindSetting25.NoneAcceptsTheRevert;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(0, FNoneApplyExit, 'none apply exit');
  Assert.IsTrue(TRegEx.IsMatch(FNoneApplyUnit, PAT_AS_STAMP_SET), 'not reverted on purpose: ' + Copy(FNoneApplyUnit, 1, MSG_LEN));
end;

procedure TDLV250OrmBindSetting25.ControlDefaultUnitNotRefused;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(0, FControlExit, 'control exit: ' + Copy(FControlLog, 1, MSG_LEN));
  Assert.IsFalse(FControlLog.Contains(PAT_REFUSED), 'control refused: ' + Copy(FControlLog, 1, MSG_LEN));
  Assert.AreEqual(FControlBefore, FControlUnit, 'control unit changed');
  Assert.IsTrue(TRegEx.IsMatch(FControlUnit, PAT_AS_STAMP_SET), 'control unit lost its default form');
end;

procedure TDLV250OrmBindSetting25.DryRunSaveStoresNothing;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FDryUnit, PAT_AS_STAMP_SET), 'a dry run stored the setting: ' + Copy(FDryUnit, 1, MSG_LEN));
  Assert.IsFalse(FDryUnit.Contains('BindTimeStamp'), 'BindTimeStamp after a dry run --save');
end;

procedure TDLV250OrmBindSetting25.LegacyRegionRefusalNamesTheOption;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FLegacyLog, PAT_LEGACY_HINT), 'the refusal does not name the option: ' + Copy(FLegacyLog, 1, MSG_LEN));
  Assert.AreEqual(FLegacyBefore, FLegacyAfter, 'the refused unit changed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrmBindSetting25);

end.
