unit DLT.Ps2512.ProtocolVerb;

/// <summary>Twin of run_protocol_verb.ps1: `drag-lint protocol register|unregister|status` against a SCRATCH registry root (usage, root safety, none / handler-missing / default handler, dry run, worktree refusal, register, legacy and foreign registrations, bare and non-string keys, unregister, golden parity with the retired Register-DragLintProtocol.ps1), and the real HKCU\Software\Classes\draglint key and legacy copy unchanged.</summary>
/// <remarks>Check for check with the runner: the same check names in the same order. THE REAL KEY IS NEVER WRITTEN: every engine run goes through Invoke, which sets DRAGLINT_PROTOCOL_TEST_ROOT=Software\drag-lint-test\protocol-&lt;stamp&gt; in this process first (the child inherits it) and refuses to run without it; the twin's own seeds (TRegistry) write only under that root. The real key is exported (reg.exe export) before and after and the two exports must be byte-identical (or the key absent both times); the scratch root is deleted in a finally block, pass or fail. Engine: TT3.Exe; handler: UhHandlerExe (DLT.Ps2512.UriHandler).</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok uses-movable-to-implementation@0925 -- REVIEWED 2026-12-23 PS25-12: FP -- the interface attributes [TestFixture] [Category] [Test] [TestCaseProvider] resolve from DUnitX.TestFramework, so it cannot move (FP-CANDIDATES.md row)
  DLT.T2c4.Common;

type
  /// <summary>run_protocol_verb.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@bb18 -- REVIEWED 2026-12-23 PS25-12: DLTester twin house shape (TC4Rec recorder + TestCaseProvider), the fixture forwards to the recorder by design
  [Category('ps2512')]
  TDLPs2512ProtocolVerbTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every section of the runner once and records every check.</summary>
    /// <exception cref="EFileNotFoundException">No engine or no drag-lint-open.exe (the runner's SETUP exit 2).</exception>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check name, as the runner prints it.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2512ProtocolVerbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  System.Win.Registry,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.Ps2512.UriHandler;

const
  ENV_ROOT = 'DRAGLINT_PROTOCOL_TEST_ROOT';
  REAL_KEY = 'HKCU\Software\Classes\draglint';
  SCRATCH_PARENT = 'Software\drag-lint-test';
  NONSTRING_VALUE = 7;
  /// Engine arguments the checks repeat.
  ARG_HANDLER = '--handler';
  ARG_DRY = '--dry-run';
  VERB_UNREG = 'unregister';
  /// Exit codes of `drag-lint protocol`: done, refused / not ours, usage / setup.
  EXIT_OK = 0;
  EXIT_REFUSED = 1;
  EXIT_USAGE = 2;
  /// Test roots that are, or resolve to, the real tree: refused before anything is opened.
  BAD_ROOTS: array[0..7] of string = ('\Software', 'Software\', ' \\Software\\ ', 'Software\Classes',
    'software\classes\draglint-x', ' ', '\', '  \\  ');

type
  /// <summary>One engine run: exit code, stdout, stderr.</summary>
  TPvRes = record
    Code: Integer;
    Out: string;
    Err: string;
    /// <summary>The run's exit code with a short detail, the runner's "exit N".</summary>
    /// <returns>"exit N".</returns>
    function Detail: string;
  end;

  /// <summary>One run of the runner's sections over one scratch registry root and one scratch folder.</summary>
  TPvRun = class  // dl:ok high-response@99b2 -- REVIEWED 2026-12-23 PS25-12: one run class per retired runner, check for check; its sections are already split
  strict private
    FRec: TC4Rec;
    FExe: string;
    FHandler: string;
    FTestRoot: string;
    FTestKey: string;
    FCmdKey: string;
    FWork: string;
    FRealCopy: string;
    FGood: string;
    FWt: string;
    FExpectCmd: string;
    procedure Chk(const pId: string; pOk: Boolean; const pDetail: string = '');
    function Invoke(const pArgs: array of string): TPvRes; overload;
    function Invoke(const pArgs: array of string; const pRoot: string): TPvRes; overload;
    function Cmd: string;
    function Written: Boolean;
    procedure Seed(const pCmd: string);
    function CopyFingerprint: string;
    procedure SecUsage;
    procedure SecRootSafe;
    procedure SecHandler;
    procedure SecRegister;
    procedure SecLegacy;
    procedure SecForeign;
    procedure SecBareAndNonString;
    procedure SecUnregister;
    procedure SecParity;
    procedure DropScratch;
  public
    /// <summary>Finds the engine and the handler, names the scratch root and folder.</summary>
    /// <param name="pRec">The recorder every check goes to.</param>
    /// <exception cref="EFileNotFoundException">No engine or no handler.</exception>
    constructor Create(pRec: TC4Rec);
    /// <summary>Runs every section in the runner's order, then the real-key checks.</summary>
    procedure Run;
  end;

function TPvRes.Detail: string;
begin
  Result:= 'exit ' + Code.ToString;
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

/// <summary>Ordinal, case-sensitive equality (the runner's -ceq).</summary>
function Same(const pA, pB: string): Boolean;
begin
  Result:= string.CompareOrdinal(pA, pB) = 0;
end;

function Ids: TArray<string>;
begin
  Result:= ['PV-USAGE (none)', 'PV-USAGE (unknown)', 'PV-USAGE (flag)', 'PV-USAGE (--handler no value)'];
  for var B: string in BAD_ROOTS do
  begin
    Result:= Result + ['PV-ROOTSAFE ''' + B + ''''];
  end;
  Result:= Result + ['PV-NONE', 'PV-NOHANDLER', 'PV-DEFAULT', 'PV-DRY', 'PV-WT (refused)', 'PV-WT (--force)',
    'PV-REG (register)', 'PV-REG (default)', 'PV-REG (URL Protocol)', 'PV-REG (command)', 'PV-REG (status ours)',
    'PV-REG (status --json)', 'PV-LEGACY (status)', 'PV-LEGACY (dry over legacy)', 'PV-LEGACY (unregister)',
    'PV-LEGACY (replaced)', 'PV-FOREIGN (status)', 'PV-FOREIGN (refused)', 'PV-FOREIGN (unreg refused)',
    'PV-FOREIGN (unreg --force)', 'PV-FOREIGN (--force)', 'PV-BARE (kept)', 'PV-BARE (--force)', 'PV-NONSTRING',
    'PV-NONSTRING (--force)', 'PV-UNREG (dry)', 'PV-UNREG (remove)', 'PV-UNREG (again)', 'PV-PARITY',
    'PV-SCRATCH (cleaned)', 'PV-REALKEY', 'PV-REALCOPY'];
end;

function NewReg: TRegistry;
begin
  Result:= TRegistry.Create(KEY_ALL_ACCESS);
  Result.RootKey:= HKEY_CURRENT_USER;
end;

function KeyExists(const pKey: string): Boolean;
begin
  var R: TRegistry:= NewReg;
  try
    Result:= R.KeyExists(pKey);
  finally
    R.Free;
  end;
end;

procedure DeleteTree(const pKey: string);
begin
  var R: TRegistry:= NewReg;
  try
    if R.KeyExists(pKey) then
    begin
      R.DeleteKey(pKey);
    end;
  finally
    R.Free;
  end;
end;

/// <summary>Opens pKey under HKCU for writing, creating it when absent.</summary>
function OpenForWrite(const pKey: string): TRegistry;
begin
  Result:= NewReg;
  if not Result.OpenKey(pKey, True) then
  begin
    Result.Free;
    raise ERegistryException.Create('cannot create ' + pKey);
  end;
end;

/// <summary>Writes the default value of pKey (created when absent) as a string.</summary>
procedure WriteDefaultString(const pKey, pText: string);
begin
  var R: TRegistry:= OpenForWrite(pKey);
  try
    R.WriteString('', pText);
  finally
    R.Free;
  end;
end;

/// <summary>Writes the default value of pKey (created when absent) as a DWORD (a non-string command).</summary>
procedure WriteDefaultDword(const pKey: string);
begin
  var R: TRegistry:= OpenForWrite(pKey);
  try
    R.WriteInteger('', NONSTRING_VALUE);
  finally
    R.Free;
  end;
end;

/// <summary>reg.exe export of the real key into pTo (read-only on the registry).</summary>
/// <returns>False when the key is absent; else True with the export's bytes.</returns>
function ExportReal(const pTo: string; out pBytes: TBytes): Boolean;
begin
  pBytes:= nil;
  if TDLProcess.Run('reg.exe', ['query', REAL_KEY]).ExitCode <> 0 then
  begin
    Exit(False);
  end;
  if TDLProcess.Run('reg.exe', ['export', REAL_KEY, pTo, '/y']).ExitCode <> 0 then
  begin
    raise EInOutError.Create('reg export ' + REAL_KEY + ' failed');
  end;
  pBytes:= TFile.ReadAllBytes(pTo);
  Result:= True;
end;

constructor TPvRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FExe:= TT3.Exe;
  if not TFile.Exists(FExe) then
  begin
    raise EFileNotFoundException.Create('SETUP: not found: ' + FExe);
  end;
  FHandler:= UhHandlerExe;
  var Stamp: string:= FormatDateTime('yyyymmddhhnnss', Now) + '-' + IntToStr(GetCurrentProcessId);
  FTestRoot:= SCRATCH_PARENT + '\protocol-' + Stamp;
  FTestKey:= FTestRoot + '\Classes\draglint';
  FCmdKey:= FTestKey + '\shell\open\command';
  FWork:= TPath.Combine(TPath.GetTempPath, 'drag-lint-protocol-guard-' + Stamp);
  if FWork.Contains('-wt\') then
  begin
    raise EInvalidOpException.Create('SETUP: temp path ' + FWork + ' contains -wt\');
  end;
  var Lad: string:= GetEnvironmentVariable('LOCALAPPDATA');
  FRealCopy:= if Lad = '' then '' else TPath.Combine(Lad, 'drag-lint\Open-DragLintUri.ps1');
end;

procedure TPvRun.Chk(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

function TPvRun.Invoke(const pArgs: array of string): TPvRes;
begin
  Result:= Invoke(pArgs, FTestRoot);
end;

function TPvRun.Invoke(const pArgs: array of string; const pRoot: string): TPvRes;
begin
  { every engine run goes through here: the test root is set FIRST, and a run without it is refused }
  if pRoot = '' then
  begin
    raise EInvalidOpException.Create('empty test root -- refusing to run the verb');
  end;
  if not SetEnvironmentVariable(ENV_ROOT, PChar(pRoot)) or not Same(GetEnvironmentVariable(ENV_ROOT), pRoot) then
  begin
    raise EInvalidOpException.Create('test root not set -- refusing to run the verb');
  end;
  var A: TArray<string>:= ['protocol'];
  for var S: string in pArgs do
  begin
    A:= A + [S];
  end;
  var P: TDLProcResult:= TDLProcess.Run(FExe, A, FWork);
  Result.Code:= P.ExitCode;
  Result.Out:= P.StdOut;
  Result.Err:= P.StdErr;
end;

function TPvRun.Cmd: string;
begin
  Result:= '';
  var R: TRegistry:= NewReg;
  try
    if R.OpenKeyReadOnly(FCmdKey) and R.ValueExists('') and (R.GetDataType('') in [rdString, rdExpandString]) then
    begin
      Result:= R.ReadString('');
    end;
  finally
    R.Free;
  end;
end;

function TPvRun.Written: Boolean;
begin
  Result:= KeyExists(FTestKey);
end;

procedure TPvRun.Seed(const pCmd: string);
begin
  WriteDefaultString(FCmdKey, pCmd);
end;

function TPvRun.CopyFingerprint: string;
begin
  Result:= if (FRealCopy <> '') and TFile.Exists(FRealCopy) then THashSHA2.GetHashStringFromFile(FRealCopy).ToUpper else '(absent)';
end;

procedure TPvRun.DropScratch;
begin
  DeleteTree(FTestRoot);
  var R: TRegistry:= NewReg;
  try
    if R.OpenKeyReadOnly(SCRATCH_PARENT) then
    begin
      var Info: TRegKeyInfo;
      var Empty: Boolean:= R.GetKeyInfo(Info) and (Info.NumSubKeys = 0) and (Info.NumValues = 0);
      R.CloseKey;
      if Empty then
      begin
        R.DeleteKey(SCRATCH_PARENT);
      end;
    end;
  finally
    R.Free;
  end;
  SetEnvironmentVariable(ENV_ROOT, nil);
end;

procedure TPvRun.SecUsage;
begin
  var R: TPvRes:= Invoke([]);
  var Clean: Boolean:= not Written;
  Chk('PV-USAGE (none)', (R.Code = EXIT_USAGE) and Rx(R.Err, 'drag-lint protocol register') and Clean, R.Detail);
  var R2: TPvRes:= Invoke(['frobnicate']);
  var Clean2: Boolean:= not Written;
  Chk('PV-USAGE (unknown)', (R2.Code = EXIT_USAGE) and Rx(R2.Err, 'drag-lint protocol') and Clean2, R2.Detail);
  var R3: TPvRes:= Invoke(['status', '--bogus']);
  var Clean3: Boolean:= not Written;
  Chk('PV-USAGE (flag)', (R3.Code = EXIT_USAGE) and Rx(R3.Err, '--bogus') and Clean3, R3.Detail);
  var R4: TPvRes:= Invoke(['register', ARG_HANDLER]);
  var Clean4: Boolean:= not Written;
  Chk('PV-USAGE (--handler no value)', (R4.Code = EXIT_USAGE) and Rx(R4.Err, '--handler needs a value') and Clean4, R4.Detail);
end;

procedure TPvRun.SecRootSafe;
begin
  { a test root that resolves to the REAL tree is refused before anything is opened; read-only verbs only,
    so even a broken refusal writes nothing (PV-REALKEY still byte-compares the real key) }
  for var Bad: string in BAD_ROOTS do
  begin
    var R1: TPvRes:= Invoke(['status'], Bad);
    var R2: TPvRes:= Invoke(['register', ARG_HANDLER, FHandler, ARG_DRY, '--force'], Bad);
    var Codes: Boolean:= (R1.Code = EXIT_USAGE) and (R2.Code = EXIT_USAGE);
    var Silent: Boolean:= R1.Out.IsEmpty and R2.Out.IsEmpty;
    Chk('PV-ROOTSAFE ''' + Bad + '''', Codes and Rx(R1.Err, 'refusing') and Silent, Format('exit %d/%d', [R1.Code, R2.Code]));
  end;
end;

procedure TPvRun.SecHandler;
begin
  var R: TPvRes:= Invoke(['status']);
  Chk('PV-NONE', (R.Code = EXIT_REFUSED) and Rx(R.Out, 'draglint://: none'), Format('exit %d out=%s', [R.Code, R.Out.Trim]));
  var R2: TPvRes:= Invoke(['register', ARG_HANDLER, TPath.Combine(FWork, 'nope\drag-lint-open.exe')]);
  var Clean: Boolean:= not Written;
  Chk('PV-NOHANDLER', (R2.Code = EXIT_USAGE) and Rx(R2.Out + R2.Err, 'handler not found: ') and Clean, R2.Detail);
  var DefaultHandler: string:= TPath.Combine(ExtractFileDir(FExe), 'drag-lint-open.exe');
  var R3: TPvRes:= Invoke(['register', ARG_DRY, '--force']);
  var Clean2: Boolean:= not Written;
  Chk('PV-DEFAULT', (R3.Out + R3.Err).Contains(DefaultHandler) and Clean2, R3.Detail);
  var R4: TPvRes:= Invoke(['register', ARG_HANDLER, FGood, ARG_DRY]);
  var Clean3: Boolean:= not Written;
  var Plan: Boolean:= Rx(R4.Out, 'would register') and Rx(R4.Out, 'current : \(none\)') and R4.Out.Contains(FExpectCmd);
  Chk('PV-DRY', (R4.Code = EXIT_OK) and Plan and Clean3, R4.Detail);
  var R5: TPvRes:= Invoke(['register', ARG_HANDLER, FWt]);
  var Clean4: Boolean:= not Written;
  Chk('PV-WT (refused)', (R5.Code = EXIT_REFUSED) and Rx(R5.Out + R5.Err, 'worktree') and Clean4, R5.Detail);
  var R6: TPvRes:= Invoke(['register', ARG_HANDLER, FWt, '--force']);
  var CmdNow: string:= Cmd;
  Chk('PV-WT (--force)', (R6.Code = EXIT_OK) and SameText(CmdNow, Format('"%s" "%%1"', [FWt])), Format('exit %d cmd=%s', [R6.Code, CmdNow]));
end;

procedure TPvRun.SecRegister;
begin
  var R: TPvRes:= Invoke(['register', ARG_HANDLER, FGood]);
  var RootDefault: string:= '';
  var UrlExists: Boolean:= False;
  var UrlValue: string:= '';
  var UrlKind: TRegDataType:= rdUnknown;
  var CmdKind: TRegDataType:= rdUnknown;
  var Reg: TRegistry:= NewReg;
  try
    if Reg.OpenKeyReadOnly(FTestKey) then
    begin
      if Reg.ValueExists('') then
      begin
        RootDefault:= Reg.ReadString('');
      end;
      UrlExists:= Reg.ValueExists('URL Protocol');
      if UrlExists then
      begin
        UrlKind:= Reg.GetDataType('URL Protocol');
        UrlValue:= Reg.ReadString('URL Protocol');
      end;
      Reg.CloseKey;
    end;
    if Reg.OpenKeyReadOnly(FCmdKey) then
    begin
      CmdKind:= Reg.GetDataType('');
      Reg.CloseKey;
    end;
  finally
    Reg.Free;
  end;
  var CmdNow: string:= Cmd;
  Chk('PV-REG (register)', (R.Code = EXIT_OK) and Rx(R.Out, 'registered: HKCU\\') and Rx(R.Out, 'undo    : drag-lint protocol unregister'), R.Detail);
  Chk('PV-REG (default)', Same(RootDefault, 'URL:drag-lint protocol'), RootDefault);
  Chk('PV-REG (URL Protocol)', UrlExists and UrlValue.IsEmpty and (UrlKind = rdString));
  Chk('PV-REG (command)', Same(CmdNow, FExpectCmd) and (CmdKind = rdString), Format('%s (%s)', [CmdNow, if CmdKind = rdString then 'String' else 'not String']));
  var R2: TPvRes:= Invoke(['status']);
  Chk('PV-REG (status ours)', (R2.Code = EXIT_OK) and Rx(R2.Out, 'draglint://: ours') and R2.Out.Contains(FExpectCmd), R2.Detail);
  var R3: TPvRes:= Invoke(['status', '--json']);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R3.Out.Trim);
  try
    var Shape: Boolean:= (J is TJSONObject) and SameText(C4Str(J, 'schema'), 'protocol/1') and C4IsTrue(J, 'registered');
    var Values: Boolean:= Shape and SameText(C4Str(J, 'class'), 'ours') and SameText(C4Str(J, 'command'), FExpectCmd);
    Chk('PV-REG (status --json)', (R3.Code = EXIT_OK) and Values and SameText(C4Str(J, 'handler'), FGood), R3.Out.Trim);
  finally
    J.Free;
  end;
end;

procedure TPvRun.SecLegacy;
begin
  var Legacy: string:= Format('"C:\Program Files\PowerShell\7\pwsh.exe" -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "%s" "%%1"',
    [TPath.Combine(FWork, 'Open-DragLintUri.ps1')]);
  Seed(Legacy);
  var R: TPvRes:= Invoke(['status']);
  Chk('PV-LEGACY (status)', (R.Code = EXIT_REFUSED) and Rx(R.Out, 'draglint://: legacy-powershell'), R.Detail);
  var R2: TPvRes:= Invoke(['register', ARG_HANDLER, FGood, ARG_DRY]);
  var Kept: Boolean:= Same(Cmd, Legacy);
  Chk('PV-LEGACY (dry over legacy)', (R2.Code = EXIT_OK) and Rx(R2.Out, 'would register') and R2.Out.Contains('current : ' + Legacy) and Kept, R2.Detail);
  var R3: TPvRes:= Invoke([VERB_UNREG]);
  var Clean: Boolean:= not Written;
  Chk('PV-LEGACY (unregister)', (R3.Code = EXIT_OK) and Rx(R3.Out, 'unregistered: ') and Rx(R3.Out, 'left in place') and Clean, R3.Detail);
  Seed(Legacy);
  var R4: TPvRes:= Invoke(['register', ARG_HANDLER, FGood]);
  var Replaced: Boolean:= Same(Cmd, FExpectCmd);
  Chk('PV-LEGACY (replaced)', (R4.Code = EXIT_OK) and Replaced and Rx(R4.Out, 'left in place \(DRAGLINT_PROTOCOL_TEST_ROOT is set\)'),
    Format('exit %d out=%s', [R4.Code, R4.Out.Trim]));
end;

procedure TPvRun.SecForeign;
begin
  var Foreign: string:= '"C:\Other\handler.exe" "%1"';
  Seed(Foreign);
  var R: TPvRes:= Invoke(['status']);
  Chk('PV-FOREIGN (status)', (R.Code = EXIT_REFUSED) and Rx(R.Out, 'draglint://: foreign'), R.Detail);
  var R2: TPvRes:= Invoke(['register', ARG_HANDLER, FGood]);
  var Kept: Boolean:= Same(Cmd, Foreign);
  Chk('PV-FOREIGN (refused)', (R2.Code = EXIT_REFUSED) and (R2.Out + R2.Err).Contains('refusing: draglint:// is registered to ' + Foreign + '; pass --force to replace it') and Kept, R2.Detail);
  var R3: TPvRes:= Invoke([VERB_UNREG]);
  var Kept2: Boolean:= Same(Cmd, Foreign);
  Chk('PV-FOREIGN (unreg refused)', (R3.Code = EXIT_REFUSED) and Kept2, R3.Detail);
  var R4: TPvRes:= Invoke([VERB_UNREG, '--force']);
  var Clean: Boolean:= not Written;
  Chk('PV-FOREIGN (unreg --force)', (R4.Code = EXIT_OK) and Clean, R4.Detail);
  Seed(Foreign);
  var R5: TPvRes:= Invoke(['register', ARG_HANDLER, FGood, '--force']);
  var Replaced: Boolean:= Same(Cmd, FExpectCmd);
  Chk('PV-FOREIGN (--force)', (R5.Code = EXIT_OK) and Replaced, R5.Detail);
end;

procedure TPvRun.SecBareAndNonString;
begin
  DeleteTree(FTestKey);
  WriteDefaultString(FTestKey, 'someone else');
  var R: TPvRes:= Invoke([VERB_UNREG]);
  var There: Boolean:= Written;
  Chk('PV-BARE (kept)', (R.Code = EXIT_OK) and Rx(R.Out, 'nothing to remove') and There, R.Detail);
  var R2: TPvRes:= Invoke([VERB_UNREG, '--force']);
  var There2: Boolean:= Written;
  Chk('PV-BARE (--force)', (R2.Code = EXIT_OK) and not There2, R2.Detail);
  WriteDefaultDword(FCmdKey);
  var R3: TPvRes:= Invoke(['status']);
  Chk('PV-NONSTRING', (R3.Code = EXIT_REFUSED) and Rx(R3.Out, 'draglint://: foreign'), Format('exit %d out=%s err=%s', [R3.Code, R3.Out.Trim, R3.Err.Trim]));
  var R4: TPvRes:= Invoke(['register', ARG_HANDLER, FGood, '--force']);
  var Replaced: Boolean:= Same(Cmd, FExpectCmd);
  Chk('PV-NONSTRING (--force)', (R4.Code = EXIT_OK) and Replaced, R4.Detail);
end;

procedure TPvRun.SecUnregister;
begin
  var R: TPvRes:= Invoke([VERB_UNREG, ARG_DRY]);
  var Kept: Boolean:= Same(Cmd, FExpectCmd);
  Chk('PV-UNREG (dry)', (R.Code = EXIT_OK) and Rx(R.Out, 'would remove: HKCU\\') and Kept, R.Detail);
  var R2: TPvRes:= Invoke([VERB_UNREG]);
  var Clean: Boolean:= not Written;
  Chk('PV-UNREG (remove)', (R2.Code = EXIT_OK) and Rx(R2.Out, 'unregistered: ') and Clean, R2.Detail);
  var R3: TPvRes:= Invoke([VERB_UNREG]);
  Chk('PV-UNREG (again)', (R3.Code = EXIT_OK) and Rx(R3.Out, 'nothing to remove'), R3.Detail);
end;

procedure TPvRun.SecParity;
begin
  { the key the retired Register-DragLintProtocol.ps1 -DryRun named (frozen from its last green parity run, 2026-10-14) }
  var ScriptKey: string:= 'HKCU\Software\Classes\draglint\shell\open\command';
  var R: TPvRes:= Invoke(['register', ARG_HANDLER, FGood, ARG_DRY]);
  var M: TMatch:= TRegEx.Match(R.Out, 'key     : (\S+)');
  var VerbKey: string:= M.Groups[1].Value.Replace('HKCU\' + FTestRoot + '\Classes\', 'HKCU\Software\Classes\');
  Chk('PV-PARITY', M.Success and SameText(VerbKey, ScriptKey), Format('verb=%s script(golden)=%s', [VerbKey, ScriptKey]));
end;

procedure TPvRun.Run;
begin
  TDirectory.CreateDirectory(FWork);
  try
    var RealBefore: TBytes;
    var HadBefore: Boolean:= ExportReal(TPath.Combine(FWork, 'real-before.reg'), RealBefore);
    var CopyBefore: string:= CopyFingerprint;
    try
      FGood:= TPath.Combine(FWork, 'bin\drag-lint-open.exe');
      TDirectory.CreateDirectory(ExtractFileDir(FGood));
      TFile.Copy(FHandler, FGood, True);  // dl:ok taint-path-traversal@6180 -- REVIEWED 2026-12-23 PS25-12: test harness; the path is the tester own handler build (DLTESTER_URI_HANDLER_EXE or this tree), no untrusted input
      FWt:= TPath.Combine(FWork, 'repo-wt\bin\drag-lint-open.exe');
      TDirectory.CreateDirectory(ExtractFileDir(FWt));
      TFile.Copy(FHandler, FWt, True);  // dl:ok taint-path-traversal@5645 -- REVIEWED 2026-12-23 PS25-12: test harness; the path is the tester own handler build (DLTESTER_URI_HANDLER_EXE or this tree), no untrusted input
      FExpectCmd:= Format('"%s" "%%1"', [FGood]);
      SecUsage;
      SecRootSafe;
      SecHandler;
      SecRegister;
      SecLegacy;
      SecForeign;
      SecBareAndNonString;
      SecUnregister;
      SecParity;
    finally
      DropScratch;
    end;
    Chk('PV-SCRATCH (cleaned)', not KeyExists(FTestRoot));
    var RealAfter: TBytes;
    var HadAfter: Boolean:= ExportReal(TPath.Combine(FWork, 'real-after.reg'), RealAfter);
    var RealSame: Boolean:= ((not HadBefore) and (not HadAfter)) or (HadBefore and HadAfter and C4SameBytes(RealBefore, RealAfter));
    Chk('PV-REALKEY', RealSame, if HadBefore then Format('%d bytes before', [Length(RealBefore)]) else 'absent before');
    Chk('PV-REALCOPY', SameStr(CopyFingerprint, CopyBefore), CopyBefore);
  finally
    if TDirectory.Exists(FWork) then
    begin
      TDirectory.Delete(FWork, True);
    end;
  end;
end;

procedure TDLPs2512ProtocolVerbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Run: TPvRun:= TPvRun.Create(FRec);
  try
    Run.Run;
  finally
    Run.Free;
  end;
end;

procedure TDLPs2512ProtocolVerbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2512ProtocolVerbTest.TPs2512ProtocolVerbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2512ProtocolVerbCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2512ProtocolVerbTest);

end.
