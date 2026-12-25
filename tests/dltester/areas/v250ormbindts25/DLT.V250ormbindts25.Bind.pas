unit DLT.V250ormbindts25.Bind;

/// <summary>2.5 lane ORMBINDTS25: the opt-in region 9 timestamp binding (`repo update-orm` / `repo gen-dataservice`
/// `--timestamp-bind &lt;Unit&gt;.&lt;Routine&gt;`).</summary>
/// <remarks>
/// <para>Without the option region 9 binds a TSQLTimeStamp as before (`QRYSave.Params[n].AsSQLTimeStamp:= Obj.X`). With
/// `--timestamp-bind uMicNoneDate.BindTimeStamp` it writes `BindTimeStamp(QRYSave.Params[n], Obj.X);`, a new _SERVER unit
/// lists uMicNoneDate in its implementation uses, and update-orm takes an unhashed region 9 holding that call as
/// generated (no `REFUSED region 9, hand code`) and adds the unit when the uses clause lacks it, also without --db.</para>
/// <para>The generated _SERVER unit compiles with dcc64 against a stub uMicNoneDate; the control is a stub without
/// BindTimeStamp, which must fail. Every scratch folder is a TC4Fx deleted in TearDownFixture. Category v250ormbindts25.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step fails.</summary>
  EOrmBind25Setup = class(Exception);

  /// <summary>Opt-in region 9 timestamp binding (lane ORMBINDTS25).</summary>
  [TestFixture]
  [Category('v250ormbindts25')]
  TDLV250OrmBindTs25 = class
  strict private
    FSetupError: string;
    FGen: TC4Fx;
    FUpd: TC4Fx;
    FDefaultUnit: string;
    FBindUnit: string;
    FNoOptLog: string;
    FNoOptExit: Integer;
    FOptLog: string;
    FOptExit: Integer;
    FUpdated: string;
    FBadLog: string;
    FBadExit: Integer;
    procedure RunScenarios;
    { dcc64 over a program that uses the bind-generated _SERVER unit, with pStub as uMicNoneDate: '' = compiled }
    function CompileWith(const pStub, pTag: string): string;
  public
    /// <summary>Runs the engine scenarios once (gen-dataservice with and without the option, update-orm of an unhashed
    /// bind region with and without it, a malformed value); an error is kept in FSetupError and each test asserts it is
    /// empty first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>Control (default unchanged): without the option region 9 binds the timestamp with AsSQLTimeStamp and the
    /// unit names neither BindTimeStamp nor uMicNoneDate.</summary>
    [Test] procedure DefaultKeepsAsSqlTimeStamp;
    /// <summary>With the option region 9 calls BindTimeStamp(&lt;param&gt;, &lt;obj&gt;.CTIME) and no AsSQLTimeStamp setter.</summary>
    [Test] procedure OptionWritesBindTimeStamp;
    /// <summary>With the option the new _SERVER unit lists uMicNoneDate in its implementation uses clause.</summary>
    [Test] procedure OptionListsHelperInImplementationUses;
    /// <summary>Control: without the option update-orm refuses an unhashed region 9 holding BindTimeStamp as hand code (a dry run:
    /// listed, exit 0).</summary>
    [Test] procedure UpdateWithoutOptionRefusesBindRegion;
    /// <summary>With the option the same region is generator output: no REFUSED line, the --apply run exits 0.</summary>
    [Test] procedure UpdateWithOptionAcceptsBindRegion;
    /// <summary>With the option update-orm (no --db) adds uMicNoneDate to a uses clause that lacks it.</summary>
    [Test] procedure UpdateWithOptionAddsHelperUnit;
    /// <summary>A value that is not a (qualified) identifier is refused with exit 1 and names the form.</summary>
    [Test] procedure MalformedValueIsRefused;
    /// <summary>The bind-generated _SERVER unit compiles (dcc64) with a stub uMicNoneDate declaring BindTimeStamp.</summary>
    [Test] procedure GeneratedUnitCompilesWithStub;
    /// <summary>Control: the same unit does not compile with a stub that lacks BindTimeStamp (the call binds to it).</summary>
    [Test] procedure ControlCompileFailsWithoutRoutine;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  System.Win.Registry,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc,
  DLT.WorkDir;

const
  BIND = 'uMicNoneDate.BindTimeStamp';
  DDL = 'CREATE TABLE TSB25 (' + #13#10 + '  ID INTEGER NOT NULL,' + #13#10 + '  NAME VARCHAR(40),' + #13#10 +
    '  CTIME TIMESTAMP,' + #13#10 + '  CONSTRAINT PK_TSB25 PRIMARY KEY (ID)' + #13#10 + ');' + #13#10;
  SRV_UNIT = 'uTSB25_SERVER.PAS';
  REPO = 'r.dlrepo';
  MSG_LEN = 600;
  PAT_BIND_CALL = '(?m)^\s*BindTimeStamp\(\w+\.Params\[\d+\],\s*\w+\.CTIME\);';
  PAT_AS_STAMP_SET = '\.Params\[\s*\d+\s*\]\.AsSQLTimeStamp\s*:=';
  PAT_IMPL_USES = '(?is)\bimplementation\s+uses\b([^;]*);';
  PAT_HASH = ' hash=[0-9a-f]{16}';
  PAT_REFUSED_9 = 'REFUSED region 9, hand code';
  STUB_OK = 'unit uMicNoneDate;' + #13#10 + #13#10 + 'interface' + #13#10 + #13#10 + 'uses' + #13#10 +
    '  Data.SqlTimSt, FireDAC.Stan.Param;' + #13#10 + #13#10 +
    'procedure BindTimeStamp(pParam: TFDParam; const pValue: TSQLTimeStamp);' + #13#10 + #13#10 + 'implementation' + #13#10 +
    #13#10 + 'procedure BindTimeStamp(pParam: TFDParam; const pValue: TSQLTimeStamp);' + #13#10 + 'begin' + #13#10 +
    '  pParam.AsSQLTimeStamp:= pValue;' + #13#10 + 'end;' + #13#10 + #13#10 + 'end.' + #13#10;
  STUB_NONE = 'unit uMicNoneDate;' + #13#10 + #13#10 + 'interface' + #13#10 + #13#10 + 'implementation' + #13#10 + #13#10 +
    'end.' + #13#10;
  PROGRAM_TEXT = 'program P25;' + #13#10 + #13#10 + '{$APPTYPE CONSOLE}' + #13#10 + #13#10 + 'uses' + #13#10 +
    '  uTSB25_SERVER;' + #13#10 + #13#10 + 'begin' + #13#10 + 'end.' + #13#10;
  DCC = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe';  // dl:ok hardcoded-absolute-path@203b -- REVIEWED 2026-12-23 v250 ORMBINDTS25: the installed Delphi compiler, as in DLT.V240ormgen24.Templates; the test fails naming it when absent
  BDS_DIR = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';  // dl:ok hardcoded-absolute-path@d71b -- REVIEWED 2026-12-23 v250 ORMBINDTS25: expands $(BDS) of the IDE library path
  ORM_BASE_DIR = 'C:\Projects\DB\ORM3\COMMON';  // dl:ok hardcoded-absolute-path@cdd4 -- REVIEWED 2026-12-23 v250 ORMBINDTS25: the ORM base units, READ only (dcu output goes to a work folder); the test fails naming it when absent
  LIB_KEY = 'Software\Embarcadero\BDS\37.0\Library\Win64';
  DCC_TIMEOUT_MS = 600000;

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EOrmBind25Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + Copy(pR.Both, 1, MSG_LEN));
end;

function ImplUses(const pText: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, PAT_IMPL_USES);
  Result:= if M.Success then M.Groups[1].Value else '';
end;

{ gen-dataservice of TSB25 into pDir\srv (and gen-orm into pDir\orm, the units it names); pBind '' = no option }
function GenServer(pFx: TC4Fx; const pDir, pBind: string): string;
begin
  TDirectory.CreateDirectory(pFx.P(pDir + '\orm'));
  TDirectory.CreateDirectory(pFx.P(pDir + '\srv'));
  TDirectory.CreateDirectory(pFx.P(pDir + '\cli'));
  Check(TT3.Go(pFx, ['repo', 'gen-orm', '--repo', pFx.P(REPO), '--code-dir', pFx.P(pDir + '\orm'), '--apply', '--no-backup',
    '--no-manifest']), 'gen-orm ' + pDir);
  var Args: TArray<string>:= ['repo', 'gen-dataservice', '--repo', pFx.P(REPO), '--server-dir', pFx.P(pDir + '\srv'),
    '--client-dir', pFx.P(pDir + '\cli'), '--code-dir', pFx.P(pDir + '\orm'), '--apply', '--no-backup', '--no-manifest'];
  if pBind <> '' then
    Args:= Args + ['--timestamp-bind', pBind];
  Check(TT3.Go(pFx, Args), 'gen-dataservice ' + pDir);
  Result:= pFx.Text(pDir + '\srv\' + SRV_UNIT);
end;

{ update-orm over pDir (orm + srv); pBind '' = no option; pApply writes }
function UpdateOrm(pFx: TC4Fx; const pDir, pBind: string; pApply: Boolean; out pExit: Integer): string;  // dl:ok boolean-flag-parameter@92a5 -- REVIEWED 2026-12-23 v250 ORMBINDTS25: pApply is the verb's own --apply switch, passed through to one argument list
begin
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', pFx.P(REPO), '--code-dir', pFx.P(pDir + '\orm'), '--server-dir',
    pFx.P(pDir + '\srv'), '--no-backup', '--no-manifest'];
  if pApply then
    Args:= Args + ['--apply'];
  if pBind <> '' then
    Args:= Args + ['--timestamp-bind', pBind];
  var R: TDLProcResult:= TT3.Go(pFx, Args);
  pExit:= R.ExitCode;
  Result:= R.Both;
end;

procedure TDLV250OrmBindTs25.RunScenarios;
begin
  FGen:= TC4Fx.Create('v250ormbindts25g');
  FGen.Put('t.sql', DDL);
  Check(TT3.Go(FGen, ['repo', 'init', '--repo', FGen.P(REPO)]), 'repo init');
  Check(TT3.Go(FGen, ['repo', 'seed-fb', '--ddl', FGen.P('t.sql'), '--repo', FGen.P(REPO), '--apply']), 'repo seed-fb');
  FDefaultUnit:= GenServer(FGen, 'def', '');
  FBindUnit:= GenServer(FGen, 'bind', BIND);

  { U: the bind unit as an older generation left it -- markers without a hash (hand code is judged line by line) and
    uMicNoneDate not in its uses clause }
  FUpd:= TC4Fx.Create('v250ormbindts25u');
  FUpd.Put('t.sql', DDL);
  Check(TT3.Go(FUpd, ['repo', 'init', '--repo', FUpd.P(REPO)]), 'repo init (u)');
  Check(TT3.Go(FUpd, ['repo', 'seed-fb', '--ddl', FUpd.P('t.sql'), '--repo', FUpd.P(REPO), '--apply']), 'repo seed-fb (u)');
  var Old: string:= TRegEx.Replace(GenServer(FUpd, 'w', BIND), PAT_HASH, '');
  Old:= TRegEx.Replace(Old, '(?m)^\s*uMicNoneDate,\r?\n', '');
  if ImplUses(Old).Contains('uMicNoneDate') or not TRegEx.IsMatch(Old, PAT_BIND_CALL) then
    raise EOrmBind25Setup.Create('fixture: could not build the unhashed bind unit without uMicNoneDate: ' + Copy(Old, 1, MSG_LEN));
  FUpd.Put('w\srv\' + SRV_UNIT, Old);
  FNoOptLog:= UpdateOrm(FUpd, 'w', '', False, FNoOptExit);
  FOptLog:= UpdateOrm(FUpd, 'w', BIND, True, FOptExit);
  FUpdated:= FUpd.Text('w\srv\' + SRV_UNIT);

  var R: TDLProcResult:= TT3.Go(FUpd, ['repo', 'update-orm', '--repo', FUpd.P(REPO), '--code-dir', FUpd.P('w\orm'),
    '--timestamp-bind', 'uMicNoneDate.Bind TimeStamp']);
  FBadExit:= R.ExitCode;
  FBadLog:= R.Both;
end;

function LibraryPath: string;
var
  Reg: TRegistry;
begin
  Result:= '';
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(LIB_KEY) then
      Result:= Reg.ReadString('Search Path');
  finally
    Reg.Free;
  end;
  Result:= Result.Replace('$(BDSLIB)', BDS_DIR + '\lib').Replace('$(BDS)', BDS_DIR).Replace('$(Platform)', 'Win64');
end;

function TDLV250OrmBindTs25.CompileWith(const pStub, pTag: string): string;
begin
  if not TFile.Exists(DCC) then
    Exit('no compiler at ' + DCC);
  if not TFile.Exists(TPath.Combine(ORM_BASE_DIR, 'uMicObjectBase.pas')) then
    Exit('environment: no ORM base units in ' + ORM_BASE_DIR);
  var Work: string:= TDLWorkDir.New('ormbindts25' + pTag);
  try
    TDirectory.CreateDirectory(TPath.Combine(Work, 'stub'));
    TFile.WriteAllText(TPath.Combine(Work, 'stub\uMicNoneDate.pas'), pStub, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Work, 'P25.dpr'), PROGRAM_TEXT, TEncoding.ASCII);
    { the stub folder comes before the ORM base folder, which holds a real uMicNoneDate }
    var Search: string:= FGen.P('bind\srv') + ';' + FGen.P('bind\orm') + ';' + TPath.Combine(Work, 'stub') + ';' +
      ORM_BASE_DIR + ';' + LibraryPath + ';' + BDS_DIR + '\lib\Win64\release';
    var R: TDLProcResult:= TT4eDcc.RunCompiler(DCC, ['-Q', '-CC', '-E' + Work, '-NU' + Work,
      '-NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml', '-U' + Search, '-I' + Search, '-R' + BDS_DIR + '\lib\Win64\release',
      TPath.Combine(Work, 'P25.dpr')], Work, DCC_TIMEOUT_MS);
    Result:= if (R.ExitCode = 0) and not R.TimedOut then '' else
      'dcc64 exit ' + IntToStr(R.ExitCode) + ': ' + Copy(R.Both, Max(1, Length(R.Both) - MSG_LEN), MaxInt);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV250OrmBindTs25.SetupFixture;
begin
  try
    RunScenarios;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v250 ORMBINDTS25: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV250OrmBindTs25.TearDownFixture;
begin
  FreeAndNil(FGen);
  FreeAndNil(FUpd);
end;

procedure TDLV250OrmBindTs25.DefaultKeepsAsSqlTimeStamp;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FDefaultUnit, PAT_AS_STAMP_SET), 'no AsSQLTimeStamp setter: ' + Copy(FDefaultUnit, 1, MSG_LEN));
  Assert.IsFalse(FDefaultUnit.Contains('BindTimeStamp'), 'BindTimeStamp without the option');
  Assert.IsFalse(FDefaultUnit.Contains('uMicNoneDate'), 'uMicNoneDate without the option');
end;

procedure TDLV250OrmBindTs25.OptionWritesBindTimeStamp;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FBindUnit, PAT_BIND_CALL), 'no BindTimeStamp call: ' + Copy(FBindUnit, 1, MSG_LEN));
  Assert.IsFalse(TRegEx.IsMatch(FBindUnit, PAT_AS_STAMP_SET), 'an AsSQLTimeStamp setter is left');
end;

procedure TDLV250OrmBindTs25.OptionListsHelperInImplementationUses;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(ImplUses(FBindUnit), '\buMicNoneDate\b'), 'implementation uses: ' + ImplUses(FBindUnit));
end;

procedure TDLV250OrmBindTs25.UpdateWithoutOptionRefusesBindRegion;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(FNoOptLog.Contains(PAT_REFUSED_9) and FNoOptLog.Contains('BindTimeStamp'), Copy(FNoOptLog, 1, MSG_LEN));
  Assert.AreEqual(0, FNoOptExit, 'a dry run lists REFUSED lines and exits 0');
end;

procedure TDLV250OrmBindTs25.UpdateWithOptionAcceptsBindRegion;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(FOptLog.Contains('REFUSED'), Copy(FOptLog, 1, MSG_LEN));
  Assert.AreEqual(0, FOptExit, Copy(FOptLog, 1, MSG_LEN));
  Assert.IsTrue(TRegEx.IsMatch(FUpdated, PAT_BIND_CALL), 'region 9 lost the call: ' + Copy(FUpdated, 1, MSG_LEN));
end;

procedure TDLV250OrmBindTs25.UpdateWithOptionAddsHelperUnit;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FUpdated, '\buMicNoneDate\b'), 'uMicNoneDate not added: ' + Copy(FOptLog, 1, MSG_LEN));
end;

procedure TDLV250OrmBindTs25.MalformedValueIsRefused;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(1, FBadExit, FBadLog);
  Assert.IsTrue(FBadLog.Contains('--timestamp-bind takes <Unit>.<Routine>'), FBadLog);
end;

procedure TDLV250OrmBindTs25.GeneratedUnitCompilesWithStub;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', CompileWith(STUB_OK, 'ok'));
end;

procedure TDLV250OrmBindTs25.ControlCompileFailsWithoutRoutine;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Err: string:= CompileWith(STUB_NONE, 'none');
  Assert.IsTrue(Err.Contains('BindTimeStamp'), 'expected an undeclared BindTimeStamp: ' + Err);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrmBindTs25);

end.
