unit DLT.V250ormbindts25.EnumByte;

/// <summary>2.5 lane ORMBINDTS25 (controller addendum): region 9 binds a one-byte enumeration column (FIELD_AS_TYPE
/// AsByte, a BINARY(1) column) with `Set1Byte(&lt;param&gt;, &lt;obj&gt;.X.ToByte)` in either save form -- `.AsByte:=` raises
/// FireDAC [Stan]-19 on a BINARY(1) parameter -- and update-orm takes the old `.AsByte:= Obj.X.ToByte` line of an unhashed
/// region as generator output and replaces it.</summary>
/// <remarks>
/// <para>Fixture: a repository (restored from a text backup) with table ENB25 (ID, FLAG: TResultFlag AsByte, NAME), the
/// stub units in areas\v250ormbindts25\fixture. The round trip program runs every byte 0..255 through Set1Byte, a one-byte
/// TBytesField and Get1Byte (copies of the ORM3 MStreams routines) and an enumeration in the enum-gen form (-1 = ordinal
/// 255). The generated pair compiles against that enumeration; the control is the explicit-ordinal form (= -1), which has no
/// RTTI and fails E2134 in the {$M+} row interface. Category v250ormbindts25.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step fails.</summary>
  EEnumByte25Setup = class(Exception);

  /// <summary>One-byte enumeration columns in region 9 (lane ORMBINDTS25).</summary>
  [TestFixture]
  [Category('v250ormbindts25')]
  TDLV250EnumByte25 = class
  strict private
    FSetupError: string;
    FFx: TC4Fx;
    FServer: string;
    FKeyServer: string;
    FLegacyLog: string;
    FLegacyExit: Integer;
    FLegacyAfter: string;
    FHandLog: string;
    FHandExit: Integer;
    FRunOutput: string;
    procedure RunScenarios;
    { dcc64 of fixture program pDpr with pStub as MSCTYPES; pRun = run it too (its output in FRunOutput): '' = ok, else the error }
    function Compile(const pDpr, pStub, pTag: string; pRun: Boolean): string;  // dl:ok primitive-obsession@7100 -- REVIEWED 2026-12-23 v250 ORMBINDTS25: three fixture file names and a work-folder tag of one test helper; a record would only rename them
  public
    /// <summary>Runs gen-orm + gen-dataservice and the two update-orm scenarios once; an error is kept in FSetupError.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>A new _SERVER unit binds the AsByte enumeration with Set1Byte(&lt;param&gt;, &lt;obj&gt;.FLAG.ToByte) and has
    /// no `.AsByte:=` setter.</summary>
    [Test] procedure SaveBindsEnumByteWithSet1Byte;
    /// <summary>A one-byte enumeration KEY is bound on Load with Set1Byte(&lt;query&gt;.ParamByName('KIND'), &lt;obj&gt;.KIND.ToByte),
    /// never .AsByte:=.</summary>
    [Test] procedure LoadKeyBindsEnumByteWithSet1Byte;
    /// <summary>update-orm takes the old `.AsByte:= Obj.FLAG.ToByte` line of an unhashed region 9 as generator output: no
    /// REFUSED line, exit 0 with --apply, and the region then holds Set1Byte.</summary>
    [Test] procedure LegacyAsByteLineIsRegenerated;
    /// <summary>Control: a hand-changed line in the same place (`.ToByte + 1`) is still hand code (REFUSED region 9).</summary>
    [Test] procedure ControlHandLineStaysRefused;
    /// <summary>Every byte 0..255 survives Set1Byte -> TBytesField -> Get1Byte, and None (-1) is stored as 255.</summary>
    [Test] procedure ByteRoundTripThroughParamAndField;
    /// <summary>The generated pair (uENB25 + uENB25_SERVER) compiles against the enum-gen form (fillers, -1 = 255).</summary>
    [Test] procedure GeneratedPairCompilesWithFillerEnum;
    /// <summary>Control: against the explicit-ordinal form (None = -1, no RTTI) the row interface fails E2134.</summary>
    [Test] procedure ControlExplicitOrdinalEnumHasNoTypeInfo;
    /// <summary>A compiler that ends with exit code 1 and no message was killed, not beaten by the source: it runs once more, and the second time the text
    /// says so. Controls: one that printed an error, and one that succeeded, run once.</summary>
    [Test] procedure KilledCompilerRunsOnceMore;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Win.Registry,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc,
  DLT.WorkDir;

const
  FIXTURE = 'tests\dltester\areas\v250ormbindts25\fixture';
  TABLE = 'ENB25';
  REPO = 'r.dlrepo';
  SRV = 'srv\uENB25_SERVER.PAS';
  KEY_TABLE = 'ENK25';
  KEY_SRV = 'srv\uENK25_SERVER.PAS';
  PAT_KEY_SET1BYTE = '(?m)^\s*Set1Byte\(\w+\.ParamByName\(''KIND''\),\s*\w+\.KIND\.ToByte\);';
  MSG_LEN = 600;
  PAT_SET1BYTE = '(?m)^\s*Set1Byte\((\w+)\.Params\[(\d+)\],\s*(\w+)\.FLAG\.ToByte\);';
  PAT_ASBYTE_SET = '\.Params\[\s*\d+\s*\]\.AsByte\s*:=';
  PAT_HASH = ' hash=[0-9a-f]{16}';
  REFUSED_9 = 'REFUSED region 9';
  STUB_FILLERS = 'MSCTYPES-fillers.pas.txt';
  STUB_EXPLICIT = 'MSCTYPES-explicit.pas.txt';
  ROUND_TRIP_DPR = 'EnumRoundTrip25.dpr.txt';
  COMPILE_DPR = 'CompileEnb25.dpr.txt';
  DCC = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe';  // dl:ok hardcoded-absolute-path@203b -- REVIEWED 2026-12-23 v250 ORMBINDTS25: the installed Delphi compiler, as in DLT.V240ormgen24.Templates; the test fails naming it when absent
  BDS_DIR = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';  // dl:ok hardcoded-absolute-path@d71b -- REVIEWED 2026-12-23 v250 ORMBINDTS25: expands $(BDS) of the IDE library path
  ORM_BASE_DIR = 'C:\Projects\DB\ORM3\COMMON';  // dl:ok hardcoded-absolute-path@cdd4 -- REVIEWED 2026-12-23 v250 ORMBINDTS25: the ORM base units, READ only (dcu output goes to a work folder); the test fails naming it when absent
  LIB_KEY = 'Software\Embarcadero\BDS\37.0\Library\Win64';
  DCC_TIMEOUT_MS = 600000;
  RUN_TIMEOUT_MS = 60000;

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EEnumByte25Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + Copy(pR.Both, 1, MSG_LEN));
end;

function FieldRow(const pTable, pName, pVarType, pAsType, pEnum: string; pPk: Boolean): string;
begin
  Result:= '[DL_FIELDS_INFO ' + pTable + '|' + pName + ']'#10'VISIBLE=true'#10'TRIGGERED=false'#10'BG_COLOR=false'#10'FG_COLOR=false'#10 +
    'UNIQUE_FLAG=false'#10'FIELD_KIND=1'#10'PRIMARY_KEY=' + (if pPk then 'true' else 'false') +
    #10'CUSTOM_TYPE=false'#10'ISCALCULATED=false'#10'ISLOOKUP=false'#10'ISENUM=' + (if pEnum = '' then 'false' else 'true') + #10 +
    'VAR_TYPE=' + pVarType + #10'FIELD_AS_TYPE=' + pAsType + #10 + (if pEnum = '' then '' else 'ENUMTYPE=' + pEnum + #10) + #10;
end;

{ update-orm of srv\ (and orm\) ; pApply writes }
function UpdateOrm(pFx: TC4Fx; pApply: Boolean; out pExit: Integer): string;  // dl:ok boolean-flag-parameter@aac5 -- REVIEWED 2026-12-23 v250 ORMBINDTS25: pApply is the verb's own --apply switch, passed through to one argument list
begin
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', pFx.P(REPO), '--code-dir', pFx.P('orm'), '--server-dir',
    pFx.P('srv'), '--table', TABLE, '--no-backup', '--no-manifest'];
  if pApply then
    Args:= Args + ['--apply'];
  var R: TDLProcResult:= TT3.Go(pFx, Args);
  pExit:= R.ExitCode;
  Result:= R.Both;
end;

procedure TDLV250EnumByte25.RunScenarios;
begin
  FFx:= TC4Fx.Create('v250enumbyte25');
  FFx.CopyFixture(FIXTURE);
  Check(TT3.Go(FFx, ['repo', 'init', '--repo', FFx.P('empty.dlrepo')]), 'repo init');
  Check(TT3.Go(FFx, ['repo', 'backup', '--repo', FFx.P('empty.dlrepo'), '--output', FFx.P('empty.txt')]), 'repo backup');
  var Text: string:= TFile.ReadAllText(FFx.P('empty.txt'), TEncoding.UTF8).Replace(#13#10, #10).Replace('#end DL_FIELDS_INFO 0'#10,
    FieldRow(TABLE, 'ID', 'Integer', 'AsInteger', '', True) + FieldRow(TABLE, 'FLAG', 'TResultFlag', 'AsByte', 'TResultFlag', False) +
    FieldRow(TABLE, 'NAME', 'string', 'AsString', '', False) + FieldRow(KEY_TABLE, 'KIND', 'TResultFlag', 'AsByte', 'TResultFlag', True) +
    FieldRow(KEY_TABLE, 'NAME', 'string', 'AsString', '', False) + '#end DL_FIELDS_INFO 5'#10);
  TFile.WriteAllBytes(FFx.P('r.txt'), TEncoding.UTF8.GetBytes(Text));
  Check(TT3.Go(FFx, ['repo', 'restore', '--repo', FFx.P(REPO), '--in', FFx.P('r.txt')]), 'repo restore');
  for var Dir: string in ['orm', 'srv', 'cli'] do
    TDirectory.CreateDirectory(FFx.P(Dir));
  Check(TT3.Go(FFx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', FFx.P(REPO), '--code-dir', FFx.P('orm'), '--apply', '--no-backup',
    '--no-manifest']), 'gen-orm');
  Check(TT3.Go(FFx, ['repo', 'gen-dataservice', '--stream-form', 'both', '--repo', FFx.P(REPO), '--server-dir', FFx.P('srv'), '--client-dir',
    FFx.P('cli'), '--code-dir', FFx.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-dataservice');
  FServer:= FFx.Text(SRV);
  FKeyServer:= FFx.Text(KEY_SRV);

  { the unit as an older generation wrote it: no hashes, the AsByte line; the generated text is either form }
  var Unhashed: string:= TRegEx.Replace(FServer, PAT_HASH, '');
  var Legacy: string:= TRegEx.Replace(Unhashed, PAT_SET1BYTE, '      $1.Params[$2].AsByte:= $3.FLAG.ToByte ;');
  if not TRegEx.IsMatch(Legacy, PAT_ASBYTE_SET) then
    raise EEnumByte25Setup.Create('fixture: no AsByte line to start from: ' + Copy(Legacy, 1, MSG_LEN));
  FFx.Put(SRV, TRegEx.Replace(Legacy, '(\.AsByte:= \w+\.FLAG\.ToByte) ;', '$1 + 1;'));
  FHandLog:= UpdateOrm(FFx, False, FHandExit);
  FFx.Put(SRV, Legacy);
  FLegacyLog:= UpdateOrm(FFx, True, FLegacyExit);
  FLegacyAfter:= FFx.Text(SRV);
end;

{ the Error / Fatal lines of a dcc64 run (its hints and warnings come first and push them out of a tail); the tail when there are none }
function ErrorLines(const pOutput: string): string;
var
  Lines: TArray<string>;
begin
  Lines:= nil;
  for var M: TMatch in TRegEx.Matches(pOutput, '(?m)^.*\b(Error|Fatal)\b.*$') do
    Lines:= Lines + [M.Value.Trim];
  Result:= string.Join(' | ', Lines);
  if Result = '' then Result:= 'no error line, the output ends: ' + Copy(pOutput, Length(pOutput) - MSG_LEN, MSG_LEN + 1).Trim;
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

function TDLV250EnumByte25.Compile(const pDpr, pStub, pTag: string; pRun: Boolean): string;  // dl:ok boolean-flag-parameter@4908 -- REVIEWED 2026-12-23 v250 ORMBINDTS25: compile-only or compile-and-run of one fixture program, the only difference // dl:ok separate-query-from-modifier@4908 -- REVIEWED 2026-12-23 v250 ORMBINDTS25: the run's output is kept in FRunOutput for the test that reads it
begin
  FRunOutput:= '';
  if not TFile.Exists(DCC) then
    Exit('no compiler at ' + DCC);
  if not TFile.Exists(TPath.Combine(ORM_BASE_DIR, 'MStreams.pas')) then
    Exit('environment: no ORM base units in ' + ORM_BASE_DIR);
  var Work: string:= TDLWorkDir.New('enumbyte25' + pTag);
  try
    TDirectory.CreateDirectory(TPath.Combine(Work, 'stub'));
    TFile.Copy(FFx.P(pStub), TPath.Combine(Work, 'stub\MSCTYPES.pas'));
    var Name: string:= TPath.GetFileNameWithoutExtension(TPath.GetFileNameWithoutExtension(pDpr));
    TFile.Copy(FFx.P(pDpr), TPath.Combine(Work, Name + '.dpr'));
    { the stub comes before the ORM base folder, which holds the real MSCTYPES }
    var Search: string:= TPath.Combine(Work, 'stub') + ';' + FFx.P('srv') + ';' + FFx.P('orm') + ';' + ORM_BASE_DIR + ';' +
      LibraryPath + ';' + BDS_DIR + '\lib\Win64\release';
    var R: TDLProcResult:= TT4eDcc.RunCompiler(DCC, ['-Q', '-CC', '-E' + Work, '-NU' + Work,
      '-NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml', '-U' + Search, '-I' + Search, '-R' + BDS_DIR + '\lib\Win64\release',
      TPath.Combine(Work, Name + '.dpr')], Work, DCC_TIMEOUT_MS);
    if (R.ExitCode <> 0) or R.TimedOut then
      Exit('dcc64 exit ' + IntToStr(R.ExitCode) + ': ' + ErrorLines(R.Both));
    Result:= '';
    if pRun then
    begin
      R:= TDLProcess.Run(TPath.Combine(Work, Name + '.exe'), [], Work, RUN_TIMEOUT_MS);
      FRunOutput:= R.Both;
      if (R.ExitCode <> 0) or R.TimedOut then
        Result:= Name + ' exit ' + IntToStr(R.ExitCode) + ': ' + Copy(R.Both, 1, MSG_LEN);
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV250EnumByte25.SetupFixture;
begin
  try
    RunScenarios;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v250 ORMBINDTS25: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV250EnumByte25.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV250EnumByte25.SaveBindsEnumByteWithSet1Byte;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FServer, PAT_SET1BYTE), 'no Set1Byte for FLAG: ' + Copy(FServer, 1, MSG_LEN));
  Assert.IsFalse(TRegEx.IsMatch(FServer, PAT_ASBYTE_SET), 'an AsByte setter is left');
end;

procedure TDLV250EnumByte25.LoadKeyBindsEnumByteWithSet1Byte;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FKeyServer, PAT_KEY_SET1BYTE), 'no Set1Byte for the KIND key: ' + Copy(FKeyServer, 1, MSG_LEN));
  Assert.IsFalse(TRegEx.IsMatch(FKeyServer, '\.AsByte\s*:='), 'an AsByte setter is left');
end;

procedure TDLV250EnumByte25.LegacyAsByteLineIsRegenerated;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(FLegacyLog.Contains(REFUSED_9), Copy(FLegacyLog, 1, MSG_LEN));
  Assert.AreEqual(0, FLegacyExit, Copy(FLegacyLog, 1, MSG_LEN));
  Assert.IsTrue(TRegEx.IsMatch(FLegacyAfter, PAT_SET1BYTE), 'region 9 not regenerated: ' + Copy(FLegacyAfter, 1, MSG_LEN));
  Assert.IsFalse(TRegEx.IsMatch(FLegacyAfter, PAT_ASBYTE_SET), 'the AsByte setter is still there');
end;

procedure TDLV250EnumByte25.ControlHandLineStaysRefused;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(FHandLog.Contains(REFUSED_9 + ', hand code'), Copy(FHandLog, 1, MSG_LEN));
  Assert.AreEqual(0, FHandExit, 'a dry run lists REFUSED lines and exits 0');
end;

procedure TDLV250EnumByte25.ByteRoundTripThroughParamAndField;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', Compile(ROUND_TRIP_DPR, STUB_FILLERS, 'rt', True));
  Assert.IsTrue(FRunOutput.Contains('ROUNDTRIP OK'), FRunOutput);
  Assert.IsTrue(FRunOutput.Contains('NONE byte=255'), FRunOutput);
end;

procedure TDLV250EnumByte25.GeneratedPairCompilesWithFillerEnum;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', Compile(COMPILE_DPR, STUB_FILLERS, 'ok', False));
end;

procedure TDLV250EnumByte25.ControlExplicitOrdinalEnumHasNoTypeInfo;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Err: string:= Compile(COMPILE_DPR, STUB_EXPLICIT, 'ex', False);
  Assert.IsTrue(Err.Contains('E2134'), 'expected E2134 (no type info): ' + Err);
end;

procedure TDLV250EnumByte25.KilledCompilerRunsOnceMore;

  { a stand-in for the compiler that notes each run }
  function Runs(const pText, pExit: string; out pBoth: string): Integer;
  begin
    var Work: string:= TDLWorkDir.New('enumbyte25kill');
    try
      pBoth:= TT4eDcc.RunCompiler('cmd.exe', ['/c', 'echo ' + pText + '& echo x>>runs.txt& exit ' + pExit], Work, RUN_TIMEOUT_MS).Both;
      Result:= Length(TFile.ReadAllLines(TPath.Combine(Work, 'runs.txt')));
    finally
      TDLWorkDir.Drop(Work);
    end;
  end;

begin
  var Text: string;
  var Count: Integer:= Runs('Hint: H2675 Directory not found', '1', Text);
  Assert.AreEqual(2, Count, 'killed: ' + Text);
  Assert.IsTrue(Text.Contains('ended from outside, twice: exit code 1'), Text);
  Count:= Runs('U.pas(3) Error: E2134 no type info', '1', Text);
  Assert.AreEqual(1, Count, 'control: a real error is final');
  Assert.IsFalse(Text.Contains('ended from outside'), Text);
  Count:= Runs('9 lines', '0', Text);
  Assert.AreEqual(1, Count, 'control: a success is final');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250EnumByte25);

end.
