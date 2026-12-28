unit DLT.V250ormenumtyped25.Typed;

/// <summary>2.5 lane ORMENUMTYPED25 (ORM3 owner, option b): an enumeration with explicit ordinals (stNone = -1,
/// stLetter = 65, gaps; no RTTI) stays a TYPED property of the row interface and the row class, travels without RTTI
/// (ToByte / FromByte, never ReadEnumByte&lt;T&gt;, GetEnumName or TypeInfo) and gets a generated record helper unless the
/// enumeration source already has one.</summary>
/// <remarks>
/// <para>Fixture: a repository (restored from a text backup) with table ENT25 (ID, STATUS: TSampleState explicit without
/// helper, FLAG: TResultFlag explicit with a hand helper, MODE: TPlainMode contiguous = the control, NAME) and the enumeration
/// source MSCTYPES.PAS in the parent of the code folder (where ORM3 keeps it: COMMON\MSCTYPES.PAS beside COMMON\OBJECTS).
/// The compile and round-trip tests use a copy of the ORM3 base folder's IuMicObject without {$M+} (ORM3 removes it).
/// Category v250ormenumtyped25.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step fails.</summary>
  EEnumTyped25Setup = class(Exception);

  /// <summary>Typed enumeration properties for explicit-ordinal enumerations (lane ORMENUMTYPED25).</summary>
  [TestFixture]
  [Category('v250ormenumtyped25')]
  TDLV250EnumTyped25 = class
  strict private
    FSetupError: string;
    FFx: TC4Fx;
    FIntf: string;
    FPas: string;
    FServer: string;
    FHelpers: string;
    FMscBefore: string;
    FMscAfter: string;
    FUpdateLog: string;
    FRunOutput: string;
    FPreDryLog: string;
    FPreDryExit: Integer;
    FPreApplyLog: string;
    FPreIntf: string;
    FPrePas: string;
    procedure RunScenarios;
    { ORM3 acceptance: copies of iENT25 / uENT25 without hashes and with a dl:wiki preamble above 'unit', update-orm dry + --apply }
    procedure RunPreamble;
    { dcc64 of fixture program pDpr; pRun = run it too (its output in FRunOutput): '' = ok, else the error }
    function Compile(const pDpr, pTag: string; pRun: Boolean): string;  // dl:ok boolean-flag-parameter -- REVIEWED 2026-12-23 v250 ORMENUMTYPED25: compile-only or compile-and-run of one fixture program, the only difference
  public
    /// <summary>Runs gen-orm + gen-dataservice + a second update-orm once; an error is kept in FSetupError.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>The row interface and the row class type STATUS as TSampleState; the class lists it in a public section
    /// (a published property of a type without RTTI is E2134) without stored False.</summary>
    [Test] procedure PropertyIsTheEnumInInterfaceAndClass;
    /// <summary>BinRead reads STATUS with TSampleState.FromByte after a member check that raises EMicStreamError naming
    /// ENT25.STATUS; no ReadEnumByte&lt;T&gt; for it, no GetEnumName / TypeInfo in any generated unit.</summary>
    [Test] procedure BinReadUsesFromByteWithNamedCheck;
    /// <summary>The _SERVER Load reads STATUS with the same member check (Get1Byte) and Save writes Set1Byte(.., STATUS.ToByte).</summary>
    [Test] procedure ServerLoadAndSaveWithoutRtti;
    /// <summary>uMicEnumHelpers has TSampleStateHelper with ToInteger, ToByte, FromInteger and FromByte (255 = stNone,
    /// 65 = stLetter, no filler); no helper for TResultFlag (hand-written in MSCTYPES) or TPlainMode (RTTI).</summary>
    [Test] procedure HelperGeneratedOnceAndHandHelperKept;
    /// <summary>The enumeration source is read only: MSCTYPES.PAS is byte-identical after the runs (no fillers, no renumbering).</summary>
    [Test] procedure EnumerationSourceUnchanged;
    /// <summary>No {$M+} in the generated row interface unit.</summary>
    [Test] procedure NoMPlusInInterfaceUnit;
    /// <summary>Control: the contiguous TPlainMode is generated as before (published, stored False, ReadEnumByte&lt;TPlainMode&gt;).</summary>
    [Test] procedure ControlContiguousEnumUnchanged;
    /// <summary>A second update-orm run changes nothing (idempotent).</summary>
    [Test] procedure SecondUpdateOrmChangesNothing;
    /// <summary>dcc64 compiles iENT25 + uENT25 + uENT25_SERVER + uMicEnumHelpers against the fixture enumerations and an
    /// IuMicObject without {$M+}.</summary>
    [Test] procedure GeneratedUnitsCompile;
    /// <summary>Round trip: -1 -> 255 -> stNone, 65 &lt;-&gt; 'A', byte 7 raises EMicStreamError naming ENT25.STATUS.</summary>
    [Test] procedure RoundTripThroughHelperAndBinaryStream;
    /// <summary>ORM3 acceptance: a dl:wiki block (a { } comment, /// lines, a // pointer line) above 'unit' is no hand code:
    /// the dry run refuses nothing and exits 0.</summary>
    [Test] procedure PreambleIsNoHandCode;
    /// <summary>ORM3 acceptance: update-orm --apply regenerates the regions (hashes back) and leaves every byte above the
    /// 'unit' line as it was.</summary>
    [Test] procedure PreambleKeptByteForByteOnApply;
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
  DLT.WorkDir;

const
  FIXTURE = 'tests\dltester\areas\v250ormenumtyped25\fixture';
  TABLE = 'ENT25';
  REPO = 'r.dlrepo';
  CODE_DIR = 'common\orm';
  MSC = 'common\MSCTYPES.PAS';
  INTF_UNIT = CODE_DIR + '\iENT25.PAS';
  PAS_UNIT = CODE_DIR + '\uENT25.PAS';
  HELPER_UNIT = CODE_DIR + '\uMicEnumHelpers.PAS';
  SRV = 'srv\uENT25_SERVER.PAS';
  MSG_LEN = 900;
  COMPILE_DPR = 'CompileEnt25.dpr.txt';
  ROUND_TRIP_DPR = 'EnumTyped25.dpr.txt';
  PAT_CHECK = 'if not \((\w+) in \[0, 1, 65, 255\]\) then\s+begin\s+raise EMicStreamError\.CreateFmt\(''%s: enum byte %d is not a member of %s'', \[''ENT25\.STATUS'', \1, ''TSampleState''\]\);';
  DCC = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe';  // dl:ok hardcoded-absolute-path@203b -- REVIEWED 2026-12-23 v250 ORMENUMTYPED25: the installed Delphi compiler, as in DLT.V250ormbindts25.EnumByte; the test fails naming it when absent
  BDS_DIR = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';  // dl:ok hardcoded-absolute-path@d71b -- REVIEWED 2026-12-23 v250 ORMENUMTYPED25: expands $(BDS) of the IDE library path
  ORM_BASE_DIR = 'C:\Projects\DB\ORM3\COMMON';  // dl:ok hardcoded-absolute-path@cdd4 -- REVIEWED 2026-12-23 v250 ORMENUMTYPED25: the ORM base units, READ only (IuMicObject is copied without {$M+}, dcu output goes to a work folder); the test fails naming it when absent
  LIB_KEY = 'Software\Embarcadero\BDS\37.0\Library\Win64';
  DCC_TIMEOUT_MS = 600000;
  RUN_TIMEOUT_MS = 60000;

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EEnumTyped25Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + Copy(pR.Both, 1, MSG_LEN));
end;

function FieldRow(const pName, pVarType, pAsType, pEnum: string; pPk: Boolean): string;
begin
  Result:= '[DL_FIELDS_INFO ' + TABLE + '|' + pName + ']'#10'VISIBLE=true'#10'TRIGGERED=false'#10'BG_COLOR=false'#10'FG_COLOR=false'#10 +
    'UNIQUE_FLAG=false'#10'FIELD_KIND=1'#10'PRIMARY_KEY=' + (if pPk then 'true' else 'false') +
    #10'CUSTOM_TYPE=false'#10'ISCALCULATED=false'#10'ISLOOKUP=false'#10'ISENUM=' + (if pEnum = '' then 'false' else 'true') + #10 +
    'VAR_TYPE=' + pVarType + #10'FIELD_AS_TYPE=' + pAsType + #10 + (if pEnum = '' then '' else 'ENUMTYPE=' + pEnum + #10) + #10;
end;

procedure TDLV250EnumTyped25.RunScenarios;
begin
  FFx:= TC4Fx.Create('v250enumtyped25');
  FFx.CopyFixture(FIXTURE);
  Check(TT3.Go(FFx, ['repo', 'init', '--repo', FFx.P('empty.dlrepo')]), 'repo init');
  Check(TT3.Go(FFx, ['repo', 'backup', '--repo', FFx.P('empty.dlrepo'), '--output', FFx.P('empty.txt')]), 'repo backup');
  var Text: string:= TFile.ReadAllText(FFx.P('empty.txt'), TEncoding.UTF8).Replace(#13#10, #10).Replace('#end DL_FIELDS_INFO 0'#10,
    FieldRow('ID', 'Integer', 'AsInteger', '', True) + FieldRow('STATUS', 'TSampleState', 'AsByte', 'TSampleState', False) +
    FieldRow('FLAG', 'TResultFlag', 'AsByte', 'TResultFlag', False) + FieldRow('MODE', 'TPlainMode', 'AsByte', 'TPlainMode', False) +
    FieldRow('NAME', 'string', 'AsString', '', False) + '#end DL_FIELDS_INFO 5'#10);
  TFile.WriteAllBytes(FFx.P('r.txt'), TEncoding.UTF8.GetBytes(Text));
  Check(TT3.Go(FFx, ['repo', 'restore', '--repo', FFx.P(REPO), '--in', FFx.P('r.txt')]), 'repo restore');
  for var Dir: string in [CODE_DIR, 'srv', 'cli'] do
    TDirectory.CreateDirectory(FFx.P(Dir));
  TFile.Copy(FFx.P('MSCTYPES.pas.txt'), FFx.P(MSC));
  FMscBefore:= FFx.Text(MSC);
  Check(TT3.Go(FFx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', FFx.P(REPO), '--code-dir', FFx.P(CODE_DIR), '--apply', '--no-backup',
    '--no-manifest']), 'gen-orm');
  Check(TT3.Go(FFx, ['repo', 'gen-dataservice', '--stream-form', 'both', '--repo', FFx.P(REPO), '--server-dir', FFx.P('srv'), '--client-dir',
    FFx.P('cli'), '--code-dir', FFx.P(CODE_DIR), '--apply', '--no-backup', '--no-manifest']), 'gen-dataservice');
  var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P(CODE_DIR), '--server-dir',
    FFx.P('srv'), '--table', TABLE, '--no-backup', '--no-manifest']);
  Check(R, 'update-orm');
  FUpdateLog:= R.Both;
  FIntf:= FFx.Text(INTF_UNIT);
  FPas:= FFx.Text(PAS_UNIT);
  FServer:= FFx.Text(SRV);
  FHelpers:= if TFile.Exists(FFx.P(HELPER_UNIT)) then FFx.Text(HELPER_UNIT) else '';
  FMscAfter:= FFx.Text(MSC);
  RunPreamble;
end;

const
  PRE_DIR = 'common\pre';
  PRE_INTF = '{ dl:wiki Enum test table (ENT25)'#13#10'  Aliases: ENT25, enum test'#13#10'  Body:'#13#10'  One row per test case. }'#13#10 +
    '/// <remarks>'#13#10'/// dl:wiki second block'#13#10'/// </remarks>'#13#10;
  PRE_PAS = '// Meaning of the rows: dl:wiki page "Enum test table (ENT25)" at the top of iENT25.PAS'#13#10;

procedure TDLV250EnumTyped25.RunPreamble;
begin
  TDirectory.CreateDirectory(FFx.P(PRE_DIR));
  { an older generation: no hashes, so update-orm must recognise the regions as generator output }
  FFx.Put(PRE_DIR + '\iENT25.PAS', PRE_INTF + TRegEx.Replace(FIntf, ' hash=[0-9a-f]{16}', ''));
  FFx.Put(PRE_DIR + '\uENT25.PAS', PRE_PAS + TRegEx.Replace(FPas, ' hash=[0-9a-f]{16}', ''));
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P(PRE_DIR), '--table', TABLE,
    '--no-backup', '--no-manifest'];
  var R: TDLProcResult:= TT3.Go(FFx, Args);
  FPreDryLog:= R.Both;
  FPreDryExit:= R.ExitCode;
  R:= TT3.Go(FFx, Args + ['--apply']);
  Check(R, 'update-orm --apply (preamble)');
  FPreApplyLog:= R.Both;
  FPreIntf:= FFx.Text(PRE_DIR + '\iENT25.PAS');
  FPrePas:= FFx.Text(PRE_DIR + '\uENT25.PAS');
end;

{ the Error / Fatal lines of a dcc64 run (its hints and warnings come first and push them out of a tail) }
function ErrorLines(const pOutput: string): string;
var
  Lines: TArray<string>;
begin
  Lines:= nil;
  for var M: TMatch in TRegEx.Matches(pOutput, '(?m)^.*\b(Error|Fatal)\b.*$') do
    Lines:= Lines + [M.Value.Trim];
  Result:= string.Join(' | ', Lines);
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

{ the body of the region pId of pText ('' when absent) }
function RegionBody(const pText, pId: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '\{\$REGION ''DB-RAD ' + pId + '(?: hash=[0-9a-f]+)?''\}(.*?)\{\$ENDREGION ''DB-RAD ' + pId + '''\}',
    [roSingleLine]);
  Result:= if M.Success then M.Groups[1].Value else '';
end;

function TDLV250EnumTyped25.Compile(const pDpr, pTag: string; pRun: Boolean): string;  // dl:ok boolean-flag-parameter@f8f3 -- REVIEWED 2026-12-23 v250 ORMENUMTYPED25: compile-only or compile-and-run of one fixture program, the only difference // dl:ok separate-query-from-modifier@f8f3 -- REVIEWED 2026-12-23 v250 ORMENUMTYPED25: the run's output is kept in FRunOutput for the test that reads it
begin
  FRunOutput:= '';
  if not TFile.Exists(DCC) then
    Exit('no compiler at ' + DCC);
  if not TFile.Exists(TPath.Combine(ORM_BASE_DIR, 'IuMicObject.pas')) then
    Exit('environment: no ORM base units in ' + ORM_BASE_DIR);
  var Work: string:= TDLWorkDir.New('enumtyped25' + pTag);
  try
    TDirectory.CreateDirectory(TPath.Combine(Work, 'stub'));
    // ORM3 drops the M+ switch from IuMicObject (E2134 is inherited from the base interface); the copy here is that form
    var Base: string:= TFile.ReadAllText(TPath.Combine(ORM_BASE_DIR, 'IuMicObject.pas'));
    TFile.WriteAllText(TPath.Combine(Work, 'stub\IuMicObject.pas'), TRegEx.Replace(Base, '\{\$M\+\}', ''), TEncoding.ANSI);
    var Name: string:= TPath.GetFileNameWithoutExtension(TPath.GetFileNameWithoutExtension(pDpr));
    TFile.Copy(FFx.P(pDpr), TPath.Combine(Work, Name + '.dpr'));
    { the stub and the fixture MSCTYPES come before the ORM base folder, which holds the real ones }
    var Search: string:= TPath.Combine(Work, 'stub') + ';' + FFx.P('common') + ';' + FFx.P('srv') + ';' + FFx.P(CODE_DIR) + ';' +
      ORM_BASE_DIR + ';' + LibraryPath + ';' + BDS_DIR + '\lib\Win64\release';
    var R: TDLProcResult:= TDLProcess.Run(DCC, ['-Q', '-CC', '-E' + Work, '-NU' + Work,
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

procedure TDLV250EnumTyped25.SetupFixture;
begin
  try
    RunScenarios;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v250 ORMENUMTYPED25: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV250EnumTyped25.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV250EnumTyped25.PropertyIsTheEnumInInterfaceAndClass;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FIntf, '(?m)^\s*property STATUS\s*:\s*TSampleState\s+read GetSTATUS\s+write SetSTATUS'), 'interface: ' + Copy(FIntf, 1, MSG_LEN));
  var Body: string:= RegionBody(FPas, '2');
  var M: TMatch:= TRegEx.Match(Body, '(?m)^\s*property STATUS\s*:\s*TSampleState read GetSTATUS write SetSTATUS;');
  Assert.IsTrue(M.Success, 'class region 2: ' + Body);
  { the nearest visibility word before the property is public }
  var Before: string:= Copy(Body, 1, M.Index);
  var Vis: TMatchCollection:= TRegEx.Matches(Before, '(?m)^\s*(public|published)\s*$');
  Assert.IsTrue(Vis.Count > 0, 'no visibility line before STATUS: ' + Body);
  Assert.AreEqual('public', Vis[Vis.Count - 1].Groups[1].Value, Body);
  Assert.IsTrue(TRegEx.IsMatch(Body, '(?m)^\s*property FLAG\s*:\s*TResultFlag read GetFLAG write SetFLAG;'), 'FLAG: ' + Body);
end;

procedure TDLV250EnumTyped25.BinReadUsesFromByteWithNamedCheck;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Body: string:= RegionBody(FPas, '19');
  Assert.IsFalse(Body.Contains('ReadEnumByte<TSampleState>'), Body);
  Assert.IsFalse(Body.Contains('ReadEnumByte<TResultFlag>'), Body);
  Assert.IsTrue(TRegEx.IsMatch(Body, PAT_CHECK), 'no named member check: ' + Body);
  Assert.IsTrue(TRegEx.IsMatch(Body, 'fSTATUS\s*:= TSampleState\.FromByte\(\w+\);'), Body);
  Assert.IsTrue(Body.Contains('fSTATUS.ToByte'), 'BinWrite: ' + Body);
  var Rtti: TRegEx:= TRegEx.Create('\b(GetEnumName|TypeInfo)\b');
  for var U: string in [FIntf, FPas, FServer, FHelpers] do
    Assert.IsFalse(Rtti.IsMatch(U), 'RTTI call in a generated unit');
end;

procedure TDLV250EnumTyped25.ServerLoadAndSaveWithoutRtti;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Load: string:= RegionBody(FServer, '8');
  Assert.IsTrue(TRegEx.IsMatch(Load, PAT_CHECK), 'region 8: ' + Load);
  Assert.IsTrue(TRegEx.IsMatch(Load, 'Get1Byte\(\w+\.Fields\[\d+\]\)'), Load);
  Assert.IsTrue(TRegEx.IsMatch(Load, '\.STATUS:= TSampleState\.FromByte\(\w+\);'), Load);
  Assert.IsTrue(TRegEx.IsMatch(RegionBody(FServer, '9'), 'Set1Byte\(\w+\.Params\[\d+\], \w+\.STATUS\.ToByte\);'), RegionBody(FServer, '9'));
end;

procedure TDLV250EnumTyped25.HelperGeneratedOnceAndHandHelperKept;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreNotEqual('', FHelpers, 'no uMicEnumHelpers.PAS');
  Assert.IsTrue(TRegEx.IsMatch(FHelpers, 'TSampleStateHelper = record helper for TSampleState'), FHelpers);
  for var Member: string in ['function ToInteger: Integer;', 'function ToByte: Byte;',
    'class function FromInteger(const pValue: Integer): TSampleState; static;', 'class function FromByte(const pValue: Byte): TSampleState; static;'] do
    Assert.IsTrue(FHelpers.Contains(Member), Member);
  Assert.IsTrue(TRegEx.IsMatch(FHelpers, '255\s*:\s*Result:= stNone;'), FHelpers);
  Assert.IsTrue(TRegEx.IsMatch(FHelpers, '65\s*:\s*Result:= stLetter;'), FHelpers);
  Assert.IsFalse(TRegEx.IsMatch(FHelpers, 'record helper for (TResultFlag|TPlainMode)\b'), 'duplicate helper: ' + FHelpers);
  Assert.IsFalse(TRegEx.IsMatch(FHelpers, '(?i)filler|_F\d\d\b'), 'filler: ' + FHelpers);
  Assert.IsFalse(FHelpers.Contains('{$M+}'), FHelpers);
end;

procedure TDLV250EnumTyped25.EnumerationSourceUnchanged;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(FMscBefore, FMscAfter);
end;

procedure TDLV250EnumTyped25.NoMPlusInInterfaceUnit;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(FIntf.Contains('{$M+}'), FIntf);
end;

procedure TDLV250EnumTyped25.ControlContiguousEnumUnchanged;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(RegionBody(FPas, '19').Contains('AReader.ReadEnumByte<TPlainMode>(''MODE'')'), RegionBody(FPas, '19'));
  var Body: string:= RegionBody(FPas, '2');
  var M: TMatch:= TRegEx.Match(Body, '(?m)^\s*property MODE\s*:\s*TPlainMode read GetMODE write SetMODE stored False;');
  Assert.IsTrue(M.Success, Body);
  Assert.IsFalse(TRegEx.IsMatch(Copy(Body, 1, M.Index), '(?m)^\s*public\s*$'), 'MODE left the published section: ' + Body);
  Assert.IsTrue(RegionBody(FServer, '8').Contains('TPlainMode.FromByte(Get1Byte('), RegionBody(FServer, '8'));
end;

procedure TDLV250EnumTyped25.SecondUpdateOrmChangesNothing;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FUpdateLog, '0 changed'), Copy(FUpdateLog, 1, MSG_LEN));
  Assert.IsFalse(FUpdateLog.Contains('REFUSED'), Copy(FUpdateLog, 1, MSG_LEN));
end;

procedure TDLV250EnumTyped25.GeneratedUnitsCompile;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', Compile(COMPILE_DPR, 'c', False));
end;

procedure TDLV250EnumTyped25.RoundTripThroughHelperAndBinaryStream;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', Compile(ROUND_TRIP_DPR, 'rt', True));
  Assert.IsTrue(FRunOutput.Contains('ROUNDTRIP OK'), FRunOutput);
  Assert.IsTrue(FRunOutput.Contains('NONE byte=255'), FRunOutput);
  Assert.IsTrue(FRunOutput.Contains('NONMEMBER ENT25.STATUS'), FRunOutput);
end;

procedure TDLV250EnumTyped25.PreambleIsNoHandCode;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(0, FPreDryExit, Copy(FPreDryLog, 1, MSG_LEN));
  Assert.IsFalse(FPreDryLog.Contains('REFUSED'), Copy(FPreDryLog, 1, MSG_LEN));
  Assert.IsTrue(TRegEx.IsMatch(FPreDryLog, '\b2 changed'), 'the unhashed regions were not regenerated: ' + Copy(FPreDryLog, 1, MSG_LEN));
end;

procedure TDLV250EnumTyped25.PreambleKeptByteForByteOnApply;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(FPreApplyLog.Contains('REFUSED'), Copy(FPreApplyLog, 1, MSG_LEN));
  Assert.IsTrue(FPreIntf.StartsWith(PRE_INTF + 'unit iENT25;'), 'interface preamble: ' + Copy(FPreIntf, 1, MSG_LEN));
  Assert.IsTrue(FPrePas.StartsWith(PRE_PAS + 'unit uENT25;'), 'unit preamble: ' + Copy(FPrePas, 1, MSG_LEN));
  Assert.IsTrue(TRegEx.IsMatch(FPreIntf, '\{\$REGION ''DB-RAD 2 hash=[0-9a-f]{16}''\}'), 'interface region 2 not regenerated');
  Assert.IsTrue(TRegEx.IsMatch(FPrePas, '\{\$REGION ''DB-RAD 19 hash=[0-9a-f]{16}''\}'), 'region 19 not regenerated');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250EnumTyped25);

end.
