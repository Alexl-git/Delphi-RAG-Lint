unit DLT.T4fs18.McpConfigVerb;

/// <summary>Twin of run_mcp_config_verb.ps1: `drag-lint mcp-config`, the verb that replaced charts\src\Set-DragLintMcpConfig.ps1, run ONLY against scratch copies.
/// Covers usage errors (no target, unknown flag, flag without value, --all with --config-path, bad --name), a missing --db, add to a missing / empty / blank file,
/// add beside another server (numbers' text and the LF style kept, backup bytes, no .tmp- left), unchanged on a second run, --dry-run, update of an entry with a user env
/// (values masked as ***, the secret never reaches stdout or stderr in text, --json and --dry-run), remove and absent, refusals that write nothing (not ours, comments,
/// trailing commas, invalid JSON, wrong container, top-level array), foreign HTTP entries with tokens never printed, headers and string env masked, CRLF stays CRLF,
/// a BOM input leaves no BOM, --all with no client installed, the .claude folder, CLAUDE_CONFIG_DIR winning over the user profile (2.7: an explicit --home-dir wins over it), Cursor (absent skipped, present added,
/// unchanged, --remove --dry-run, --remove --json), the default engine path, the --json shape, the golden PARITY-ACTION / PARITY-TREE pair of every case (the Action
/// words and the parsed tree the retired Set-DragLintMcpConfig.ps1 produced) and the fingerprints of the real client files before and after.</summary>
/// <remarks>Twin of run_mcp_config_verb.ps1, check for check (the same labels, multiplicities and golden pairs). THE REAL FILES ARE NEVER TOUCHED: every engine run goes
/// through TMcpRunner.Invoke, which refuses to start unless the command line carries --config-path, or BOTH --home-dir and --appdata-dir pointed into the scratch folder,
/// exactly as the runner's Invoke-McpConfig; CLAUDE_CONFIG_DIR is cleared for the whole run (restored afterwards) and only ever set to a scratch folder. The real
/// ~\.claude.json, %APPDATA%\Code\User\mcp.json and ~\.cursor\mcp.json are only READ (a shared-read SHA-256) before and after, as the runner does; MC-REAL-CCD is taken
/// when CLAUDE_CONFIG_DIR is set in the environment, as in the runner. JSON trees are compared with System.JSON (member order significant, numbers as their text).
/// The fixtures are tests\fixtures\mcp-config. Category T4fs18.</remarks>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_config_verb.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18McpConfigVerbTest = class
  strict private
    FRec: TC4Rec;
    FSkipCcd: Boolean;
  public
    /// <summary>Runs the runner's script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18McpConfigCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T4fs18.H2Common;

const
  SECRET = 'S3cr3t-Value-MCV';  // dl:ok hardcoded-credential@1f63 -- REVIEWED 2026-12-09 DTEST4F: fake secret seeded by the runner to prove it never reaches stdout or stderr
  TOKEN = 'TOPSECRET';
  SLEEP_MS = 1100;

type
  /// <summary>One run of the verb: exit code, stdout lines joined by LF, stderr.</summary>
  TMcpRun = record
    Code: Integer;
    Out_: string;
    Err: string;
  end;

  /// <summary>The runner's tree: nothing (no file / blank), the raw text of an unparsable file, or a parsed JSON value.</summary>
  TTree = class
  public
    IsNone: Boolean;
    IsRaw: Boolean;
    Raw: string;
    Json: TJSONValue;
    destructor Destroy; override;
  end;

  /// <summary>One refusal case: name, fixture, expected stderr pattern, extra flags (space separated).</summary>
  TRefusal = record
    Case_: string;
    Fx: string;
    Rx: string;
    Extra: string;
  end;
  /// <summary>The real-file fingerprints taken before the run.</summary>
  TRealState = record
    ClaudePrint, ClaudeServers, VSCodePrint, CursorPrint, ClaudeSibs, VSCodeSibs, CcdPrint, CcdServers, CcdSibs: string;
  end;

  /// <summary>The runner's script over one scratch folder; every check goes through FRec.</summary>
  TMcpRunner = class  // dl:ok high-response@63dd -- REVIEWED 2026-12-09 DTEST4F: runner class carries the whole fixed script of the PowerShell runner
  strict private
    FRec: TC4Rec;
    FWork: string;
    FBin: string;
    FEDir: string;
    FFixtures: string;
    FEng: string;
    FDb1: string;
    FDb2: string;
    FTrees: TObjectList<TTree>;
    function Invoke(const pArgs: array of string): TMcpRun;
    function Actions(const pOut: string): TArray<string>;
    function Act(const pRun: TMcpRun): string;
    function NewTree: TTree;
    function TextTree(const pText: string; pHasText: Boolean): TTree;
    function GetTree(const pPath: string): TTree;
    function SameTree(pA, pB: TTree): Boolean;
    function Expected(const pName: string): TTree;
    function SetPair(const pName: string; pHasText: Boolean; const pText: string; pBom: Boolean = False): string;
    function GetFixture(const pName: string): string;
    function Baks(const pPath: string): TArray<string>;
    function Tmps(const pPath: string): TArray<string>;
    function HashOf(const pPath: string): string;
    procedure Parity(const pCase: string; const pRun: TMcpRun; const pScriptActions, pPath: string; pHasPath: Boolean; pScriptTree: TTree);
    procedure Usage;
    procedure NoDbAndAdds;
    procedure DryRunBesideUnchanged;
    procedure RemoveUpdate;
    procedure Refusals;
    procedure ForeignHttpHeaders;
    procedure EolBom;
    procedure AllSkipDotClaudeCcd;
    procedure CursorEngineJson;
  public
    constructor Create(pRec: TC4Rec; const pWork: string);
    destructor Destroy; override;
    procedure Run;
    procedure RealChecks(const pBefore: TRealState; const pCcdDir: string);
    function RealBefore(const pCcdDir: string): TRealState;
  end;

destructor TTree.Destroy;
begin
  Json.Free;
  inherited;
end;

/// <summary>PowerShell -match: case-insensitive.</summary>
function Hit(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

/// <summary>The runner's Get-Print: SHA-256 of a file read with a shared read, 'absent' when missing, 'unreadable' when it cannot be read.</summary>
function GetPrint(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then Exit('absent');
  try
    var Fs: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
    try
      var B: TBytes;
      SetLength(B, Fs.Size);
      if Length(B) > 0 then
        Fs.ReadBuffer(B[0], Length(B));
      var Sha: THashSHA2:= THashSHA2.Create;
      Sha.Update(B);
      Result:= Sha.HashAsString;
    finally
      Fs.Free;
    end;
  except  // dl:ok bare-except@d651 -- REVIEWED 2026-12-09 DTEST4F: parse or probe failure is the checked outcome: the runner treats it as absent/unparsable
    Result:= 'unreadable';
  end;
end;

/// <summary>The runner's Get-Siblings: names of the .bak-* / .tmp-* files beside a file, sorted, '|'-joined.</summary>
function GetSiblings(const pPath: string): string;
begin
  Result:= '';
  var Dir: string:= TPath.GetDirectoryName(pPath);
  if not TDirectory.Exists(Dir) then Exit;
  var Leaf: string:= TPath.GetFileName(pPath).ToLower;
  var Names: TArray<string>:= nil;
  for var F: string in TDirectory.GetFiles(Dir) do
  begin
    var N: string:= TPath.GetFileName(F);
    if N.ToLower.StartsWith(Leaf + '.bak-') or N.ToLower.StartsWith(Leaf + '.tmp-') then
      Names:= Names + [N];
  end;
  Result:= TH2s18.Join(TH2s18.Sorted(Names), '|');
end;

/// <summary>The runner's Get-ServersText: 'absent' / 'unparsable' / 'none' / the compact mcpServers value.</summary>
function GetServersText(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then Exit('absent');
  Result:= 'unparsable';
  try
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath, TEncoding.UTF8));
    try
      if J is TJSONObject then
      begin
        var S: TJSONValue:= TJSONObject(J).GetValue('mcpServers');
        Result:= (if S = nil then 'none' else S.ToJSON);
      end;
    finally
      J.Free;
    end;
  except  // dl:ok bare-except@8425 -- REVIEWED 2026-12-09 DTEST4F: parse or probe failure is the checked outcome: the runner treats it as absent/unparsable
    Result:= 'unparsable';
  end;
end;

/// <summary>Deep compare of two JSON values: member order significant, strings as values, numbers and literals as their text; nil means JSON null / absent.</summary>
function SameJson(pA, pB: TJSONValue): Boolean;  // dl:ok too-many-exit-points@9def -- REVIEWED 2026-12-09 DTEST4F: deep compare with early Exit per differing shape, the clearest form
begin
  if (pA = nil) or (pB = nil) then Exit((pA = nil) and (pB = nil));
  if pA is TJSONObject then
  begin
    if (pB is not TJSONObject) or (TJSONObject(pA).Count <> TJSONObject(pB).Count) then Exit(False);
    for var I: Integer:= 0 to TJSONObject(pA).Count - 1 do
    begin
      var PairA: TJSONPair:= TJSONObject(pA).Pairs[I];
      var PairB: TJSONPair:= TJSONObject(pB).Pairs[I];
      if (PairA.JsonString.Value <> PairB.JsonString.Value) or not SameJson(PairA.JsonValue, PairB.JsonValue) then Exit(False);
    end;
    Exit(True);
  end;
  if pA is TJSONArray then
  begin
    if (pB is not TJSONArray) or (TJSONArray(pA).Count <> TJSONArray(pB).Count) then Exit(False);
    for var I: Integer:= 0 to TJSONArray(pA).Count - 1 do
      if not SameJson(TJSONArray(pA).Items[I], TJSONArray(pB).Items[I]) then Exit(False);
    Exit(True);
  end;
  if (pB is TJSONObject) or (pB is TJSONArray) then Exit(False);
  if pA.ClassType <> pB.ClassType then Exit(False);
  if pA is TJSONString then Exit(pA.Value = pB.Value);
  Result:= pA.ToString = pB.ToString;
end;

/// <summary>A member of a JSON object value (nil when absent or the value is no object).</summary>
function Member(pV: TJSONValue; const pKey: string): TJSONValue;
begin
  Result:= nil;
  if pV is TJSONObject then
    Result:= TJSONObject(pV).GetValue(pKey);
end;

/// <summary>The member of a tree's top-level object.</summary>
function TreeMember(pT: TTree; const pKey: string): TJSONValue;
begin
  Result:= nil;
  if (pT <> nil) and not pT.IsNone and not pT.IsRaw then
    Result:= Member(pT.Json, pKey);
end;

/// <summary>One refusal case of the runner's table.</summary>
function Refusal(const pCase, pFx, pRx, pExtra: string): TRefusal;
begin
  Result.Case_:= pCase;
  Result.Fx:= pFx;
  Result.Rx:= pRx;
  Result.Extra:= pExtra;
end;

/// <summary>How many entries of a list contain a text (ordinal, case-sensitive; empty entries never count).</summary>
function CountContaining(const pList: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if (S <> '') and S.Contains(pText) then
      Inc(Result);
end;

/// <summary>A string member of a JSON object ('' when absent); with an empty key, the value itself.</summary>
function MStr(pV: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  var V: TJSONValue:= (if pKey = '' then pV else Member(pV, pKey));
  if V is TJSONString then
    Result:= V.Value;
end;

/// <summary>True when the member is a JSON string and empty (the runner's `-eq ''`; a JSON null is not equal to '').</summary>
function MIsEmptyString(pV: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= Member(pV, pKey);
  Result:= (V is TJSONString) and (V.Value = '');
end;

/// <summary>True when the member is the JSON number 0.</summary>
function MIsZero(pV: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= Member(pV, pKey);
  Result:= (V is TJSONNumber) and (V.Value = '0');
end;

/// <summary>The real ~\.claude.json.</summary>
function RealClaude: string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('USERPROFILE'), '.claude.json');
end;

/// <summary>The real %APPDATA%\Code\User\mcp.json.</summary>
function RealVSCode: string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Code\User\mcp.json');
end;

/// <summary>The real ~\.cursor\mcp.json.</summary>
function RealCursor: string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('USERPROFILE'), '.cursor\mcp.json');
end;
constructor TMcpRunner.Create(pRec: TC4Rec; const pWork: string);
begin
  inherited Create;
  FRec:= pRec;
  FWork:= pWork;
  FBin:= TPath.Combine(pWork, 'bin');
  FEDir:= TPath.Combine(pWork, 'e');
  FFixtures:= TDLPaths.Repo('tests\fixtures\mcp-config');
  FTrees:= TObjectList<TTree>.Create(True);
  TDirectory.CreateDirectory(FBin);
  TDirectory.CreateDirectory(FEDir);
  FEng:= TPath.Combine(FBin, 'drag-lint.exe');
  TFile.WriteAllText(FEng, 'dummy');
  FDb1:= TPath.Combine(FBin, 'One.sqlite');
  TFile.WriteAllText(FDb1, 'dummy');
  FDb2:= TPath.Combine(FBin, 'Two.sqlite');
  TFile.WriteAllText(FDb2, 'dummy');
end;

destructor TMcpRunner.Destroy;
begin
  FTrees.Free;
  inherited;
end;

function ArgsOf(const pPath, pEngine, pExtra: string): TArray<string>;
begin
  Result:= ['--vscode', '--config-path', pPath, '--engine', pEngine] + pExtra.Split([' '], TStringSplitOptions.ExcludeEmpty);
end;

function TMcpRunner.Invoke(const pArgs: array of string): TMcpRun;
begin
  var A: TArray<string>:= nil;
  for var S: string in pArgs do
    A:= A + [S];
  var HasPath: Boolean:= TArray.IndexOf<string>(A, '--config-path') >= 0;
  var HasDirs: Boolean:= (TArray.IndexOf<string>(A, '--home-dir') >= 0) and (TArray.IndexOf<string>(A, '--appdata-dir') >= 0);
  var Targets: Integer:= 0;
  for var S: string in A do
    if (S = '--claude-code') or (S = '--vscode') or (S = '--cursor') or (S = '--all') then
      Inc(Targets);
  var UsageCase: Boolean:= (Targets = 0) or (TArray.IndexOf<string>(A, '--bogus') >= 0);
  { 2.7: the CLAUDE_CONFIG_DIR case runs without --home-dir; only Claude Code, with the variable AND the user profile
    both redirected into the scratch folder }
  var Redirected: Boolean:= (Targets = 1) and (TArray.IndexOf<string>(A, '--claude-code') >= 0)
    and GetEnvironmentVariable('CLAUDE_CONFIG_DIR').ToLower.StartsWith(FWork.ToLower)
    and GetEnvironmentVariable('USERPROFILE').ToLower.StartsWith(FWork.ToLower);
  if not (HasPath or HasDirs or UsageCase or Redirected) then
    raise EInvalidOpException.Create('GUARD BUG: engine run without --config-path or scratch dirs: ' + TTwinKit.Join(A));
  for var Flag: string in ['--config-path', '--home-dir', '--appdata-dir'] do
  begin
    var I: Integer:= TArray.IndexOf<string>(A, Flag);
    if (I >= 0) and (I + 1 <= High(A)) and not TPath.GetFullPath(A[I + 1]).ToLower.StartsWith(FWork.ToLower) then
      raise EInvalidOpException.Create('GUARD BUG: ' + Flag + ' outside the scratch folder: ' + A[I + 1]);
  end;
  var Ccd: string:= GetEnvironmentVariable('CLAUDE_CONFIG_DIR');
  if (Ccd <> '') and not Ccd.ToLower.StartsWith(FWork.ToLower) then
    raise EInvalidOpException.Create('GUARD BUG: CLAUDE_CONFIG_DIR points outside the scratch folder');
  var Full: TArray<string>:= ['mcp-config'] + A;
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, Full, FWork);
  Result.Code:= R.ExitCode;
  Result.Out_:= R.StdOut.Replace(#13#10, #10).TrimRight([#10]);
  Result.Err:= R.StdErr;
end;

function TMcpRunner.Actions(const pOut: string): TArray<string>;  // dl:ok method-could-be-static@6f98 -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pOut, '^Action: (\S+)', [roMultiLine]) do
    Result:= Result + [M.Groups[1].Value];
end;

function TMcpRunner.Act(const pRun: TMcpRun): string;
begin
  Result:= string.Join(',', Actions(pRun.Out_));
end;

function TMcpRunner.NewTree: TTree;
begin
  Result:= TTree.Create;
  FTrees.Add(Result);
end;

function TMcpRunner.TextTree(const pText: string; pHasText: Boolean): TTree;  // dl:ok boolean-flag-parameter@4ac8 -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner helper signature with a has-text switch; a split would double the call sites
begin
  Result:= NewTree;
  if (not pHasText) or (pText.Replace(#$FEFF, '').Trim = '') then
  begin
    Result.IsNone:= True;
    Exit;
  end;
  var J: TJSONValue:= nil;
  try
    J:= TJSONObject.ParseJSONValue(pText);
  except  // dl:ok bare-except@78ab -- REVIEWED 2026-12-09 DTEST4F: parse or probe failure is the checked outcome: the runner treats it as absent/unparsable
    J:= nil;
  end;
  if J = nil then
  begin
    Result.IsRaw:= True;
    Result.Raw:= 'RAW:' + pText;
  end
  else
    Result.Json:= J;
end;

function TMcpRunner.GetTree(const pPath: string): TTree;
begin
  if not TFile.Exists(pPath) then
    Exit(TextTree('', False));
  Result:= TextTree(TFile.ReadAllText(pPath, TEncoding.UTF8), True);
end;

function TMcpRunner.SameTree(pA, pB: TTree): Boolean;  // dl:ok method-could-be-static@96a6 -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  if pA.IsNone or pB.IsNone then Exit(pA.IsNone and pB.IsNone);
  if pA.IsRaw or pB.IsRaw then Exit(pA.IsRaw and pB.IsRaw and (pA.Raw = pB.Raw));
  Result:= SameJson(pA.Json, pB.Json);
end;

function TMcpRunner.Expected(const pName: string): TTree;
begin
  var T: string:= TFile.ReadAllText(TPath.Combine(FFixtures, pName), TEncoding.UTF8);
  T:= T.Replace('{{ENGINE}}', FEng.Replace('\', '\\')).Replace('{{DB1}}', FDb1.Replace('\', '\\')).Replace('{{DB2}}', FDb2.Replace('\', '\\'));
  Result:= NewTree;
  Result.Json:= TJSONObject.ParseJSONValue(T);
end;

function TMcpRunner.SetPair(const pName: string; pHasText: Boolean; const pText: string; pBom: Boolean): string;  // dl:ok boolean-flag-parameter@b134 -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner helper signature with a has-text switch; a split would double the call sites
begin
  Result:= TPath.Combine(FEDir, pName);
  for var F: string in TDirectory.GetFiles(FEDir, pName + '*') do
    TFile.Delete(F);
  if pHasText then
    TFile.WriteAllText(Result, pText, TUTF8Encoding.Create(pBom));
end;

function TMcpRunner.GetFixture(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(FFixtures, pName), TEncoding.UTF8).Replace(#13#10, #10);
end;

function TMcpRunner.Baks(const pPath: string): TArray<string>;  // dl:ok method-could-be-static@03a2 -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(TPath.GetDirectoryName(pPath), TPath.GetFileName(pPath) + '.bak-*') do
    Result:= Result + [F];
end;

function TMcpRunner.Tmps(const pPath: string): TArray<string>;  // dl:ok method-could-be-static@325b -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(TPath.GetDirectoryName(pPath), TPath.GetFileName(pPath) + '.tmp-*') do
    Result:= Result + [F];
end;

function TMcpRunner.HashOf(const pPath: string): string;  // dl:ok method-could-be-static@40be -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  Result:= (if TFile.Exists(pPath) then TTwinKit.HashOf(pPath) else 'absent');
end;

procedure TMcpRunner.Parity(const pCase: string; const pRun: TMcpRun; const pScriptActions, pPath: string; pHasPath: Boolean; pScriptTree: TTree);  // dl:ok boolean-flag-parameter@3dee -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner helper signature with a has-text switch; a split would double the call sites
begin
  var Ea: string:= (if (pRun.Code <> 0) and (Length(Actions(pRun.Out_)) = 0) then 'refused' else Act(pRun));
  FRec.Add(pCase + '-PARITY-ACTION', Ea = pScriptActions, 'engine=' + Ea + ' script(golden)=' + pScriptActions);
  if pHasPath then
    FRec.Add(pCase + '-PARITY-TREE', SameTree(GetTree(pPath), pScriptTree), '');
end;

procedure TMcpRunner.Usage;
begin
  var R: TMcpRun:= Invoke([]);
  FRec.Add('MC-USAGE-NOTARGET', (R.Code = 2) and Hit(R.Err, 'name a target') and Hit(R.Err, 'usage:'), 'exit=' + IntToStr(R.Code));
  R:= Invoke(['--bogus']);
  FRec.Add('MC-USAGE-FLAG', (R.Code = 2) and Hit(R.Err, 'unknown option --bogus for mcp-config'), 'exit=' + IntToStr(R.Code));
  var U: string:= SetPair('usage.json', False, '');
  R:= Invoke(['--vscode', '--config-path', U, '--name']);
  FRec.Add('MC-USAGE-NOVALUE', (R.Code = 2) and Hit(R.Err, '--name needs a value'), 'exit=' + IntToStr(R.Code));
  R:= Invoke(['--all', '--config-path', U]);
  FRec.Add('MC-USAGE-ALLPATH', (R.Code = 2) and Hit(R.Err, 'exactly one of'), 'exit=' + IntToStr(R.Code));
  R:= Invoke(['--vscode', '--config-path', U, '--name', 'bad name!']);
  FRec.Add('MC-USAGE-NAME', (R.Code = 2) and Hit(R.Err, 'must be letters, digits'), 'exit=' + IntToStr(R.Code));
  FRec.Add('MC-USAGE-NOFILE', not TFile.Exists(U), '');
end;

procedure TMcpRunner.NoDbAndAdds;
begin
  // ---- MC-NODB
  var P: string:= SetPair('nodb.json', False, '');
  var Missing: string:= TPath.Combine(FBin, 'nope.sqlite');
  var R: TMcpRun:= Invoke(['--vscode', '--config-path', P, '--engine', FEng, '--db', Missing]);
  FRec.Add('MC-NODB', (R.Code = 2) and Hit(R.Err, 'does not exist') and not TFile.Exists(P), 'exit=' + IntToStr(R.Code));
  Parity('MC-NODB', R, 'refused', P, True, TextTree('', False));
  // ---- MC-ADD-MISS
  P:= SetPair('add-missing.json', False, '');
  R:= Invoke(['--vscode', '--config-path', P, '--engine', FEng, '--db', FDb1]);
  FRec.Add('MC-ADD-MISS', (R.Code = 0) and (Act(R) = 'added'), 'exit=' + IntToStr(R.Code) + ' ' + R.Err);
  FRec.Add('MC-ADD-MISS-NOBAK', Length(Baks(P)) = 0, '');
  var Bytes: TBytes:= (if TFile.Exists(P) then TFile.ReadAllBytes(P) else nil);
  FRec.Add('MC-ADD-MISS-NOBOM', (Length(Bytes) > 0) and not ((Length(Bytes) >= 3) and (Bytes[0] = $EF)), '');  // dl:ok magic-literal@152d -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
  FRec.Add('MC-ADD-MISS-TREE', SameTree(GetTree(P), Expected('add-missing.vscode.expected.json')), '');
  FRec.Add('MC-ADD-MISS-CRLF', (Length(Bytes) > 0) and not TRegEx.IsMatch(TEncoding.UTF8.GetString(Bytes), '(?<!\r)\n'), 'a new file is written CRLF');
  Parity('MC-ADD-MISS', R, 'added', P, True, Expected('add-missing.vscode.expected.json'));
  // ---- MC-ADD-EMPTY
  var Inp: string:= GetFixture('empty-object.json');
  P:= SetPair('empty.json', True, Inp);
  R:= Invoke(['--claude-code', '--config-path', P, '--engine', FEng]);
  FRec.Add('MC-ADD-EMPTY', (R.Code = 0) and (Act(R) = 'added'), 'exit=' + IntToStr(R.Code) + ' ' + R.Err);
  FRec.Add('MC-ADD-EMPTY-TREE', SameTree(GetTree(P), Expected('empty-object.claude.expected.json')), '');
  var Bk: TArray<string>:= Baks(P);
  FRec.Add('MC-ADD-EMPTY-BAK', (Length(Bk) = 1) and (TFile.ReadAllText(Bk[0], TEncoding.UTF8) = Inp), 'backups=' + IntToStr(Length(Bk)));
  Parity('MC-ADD-EMPTY', R, 'added', P, True, Expected('empty-object.claude.expected.json'));
  // ---- MC-ADD-BLANK
  P:= SetPair('blank.json', True, '');
  R:= Invoke(['--vscode', '--config-path', P, '--engine', FEng]);
  FRec.Add('MC-ADD-BLANK', (R.Code = 0) and (Act(R) = 'added'), 'exit=' + IntToStr(R.Code) + ' ' + R.Err);
  Parity('MC-ADD-BLANK', R, 'added', P, True, Expected('add-blank.vscode.expected.json'));
end;

procedure TMcpRunner.DryRunBesideUnchanged;
begin
  // ---- MC-DRYRUN
  var Inp: string:= GetFixture('beside-other.json');
  var P: string:= SetPair('dry.json', True, Inp);
  var H: string:= HashOf(P);
  var R: TMcpRun:= Invoke(['--claude-code', '--config-path', P, '--engine', FEng, '--db', FDb1, '--dry-run']);
  FRec.Add('MC-DRYRUN', (R.Code = 0) and (Act(R) = 'would-add') and (HashOf(P) = H) and (Length(Baks(P)) = 0), 'exit=' + IntToStr(R.Code));
  FRec.Add('MC-DRYRUN-AFTER', TRegEx.IsMatch(R.Out_, '^After : \{.*"--db"', [roMultiLine, roIgnoreCase]), 'prints the entry it would write');
  var P2: string:= SetPair('dry-missing.json', False, '');
  R:= Invoke(['--vscode', '--config-path', P2, '--engine', FEng, '--dry-run']);
  FRec.Add('MC-DRYRUN-MISSING', (R.Code = 0) and not TFile.Exists(P2), '');
  Parity('MC-DRYRUN', Invoke(['--claude-code', '--config-path', P, '--engine', FEng, '--db', FDb1, '--dry-run']), 'would-add', P, True, TextTree(Inp, True));
  // ---- MC-BESIDE
  Inp:= GetFixture('beside-other.json');
  P:= SetPair('beside.json', True, Inp);
  R:= Invoke(['--claude-code', '--config-path', P, '--engine', FEng, '--db', FDb1]);
  FRec.Add('MC-BESIDE', (R.Code = 0) and (Act(R) = 'added'), 'exit=' + IntToStr(R.Code) + ' ' + R.Err);
  var After: TTree:= GetTree(P);
  var Orig: TTree:= TextTree(Inp, True);
  FRec.Add('MC-BESIDE-OTHER', SameJson(Member(TreeMember(After, 'mcpServers'), 'keep-me'), Member(TreeMember(Orig, 'mcpServers'), 'keep-me')), 'the other server is unchanged');
  for var K: string in ['numStartups', 'big', 'name', 'projects'] do
    FRec.Add('MC-BESIDE-KEEP-' + K, SameJson(TreeMember(After, K), TreeMember(Orig, K)), '');
  var Txt: string:= (if TFile.Exists(P) then TFile.ReadAllText(P, TEncoding.UTF8) else '');
  FRec.Add('MC-BESIDE-NUMTEXT', Hit(Txt, '"numStartups": 1\.50') and Hit(Txt, '12345678901234567890'), 'number text kept');
  FRec.Add('MC-EOL-LF', not Txt.Contains(#13#10), 'an LF file stays LF');
  FRec.Add('MC-BESIDE-TREE', SameTree(After, Expected('beside-other.claude.expected.json')), '');
  var Bk: TArray<string>:= Baks(P);
  FRec.Add('MC-BESIDE-BAK', (Length(Bk) = 1) and (TFile.ReadAllText(Bk[0], TEncoding.UTF8) = Inp), 'backups=' + IntToStr(Length(Bk)));
  FRec.Add('MC-BESIDE-NOTMP', Length(Tmps(P)) = 0, '');
  Parity('MC-BESIDE', R, 'added', P, True, Expected('beside-other.claude.expected.json'));
  // ---- MC-UNCHANGED
  H:= HashOf(P);
  var M: TDateTime:= TFile.GetLastWriteTimeUtc(P);
  Sleep(SLEEP_MS);
  R:= Invoke(['--claude-code', '--config-path', P, '--engine', FEng, '--db', FDb1]);
  FRec.Add('MC-UNCHANGED', (R.Code = 0) and (Act(R) = 'unchanged'), 'exit=' + IntToStr(R.Code));
  FRec.Add('MC-UNCHANGED-NOWRITE', (HashOf(P) = H) and (TFile.GetLastWriteTimeUtc(P) = M) and (Length(Baks(P)) = 1), '');  // dl:ok float-equality-comparison@0ac0 -- REVIEWED 2026-12-09 DTEST4F: file time compared for exact equality on purpose: unchanged means not rewritten
  Parity('MC-UNCHANGED', R, 'unchanged', P, True, Expected('beside-other.claude.expected.json'));
  // ---- MC-REMOVE / MC-ABSENT
  Sleep(SLEEP_MS);
  R:= Invoke(['--claude-code', '--config-path', P, '--remove']);
  FRec.Add('MC-REMOVE', (R.Code = 0) and (Act(R) = 'removed'), 'exit=' + IntToStr(R.Code) + ' ' + R.Err);
  FRec.Add('MC-REMOVE-TREE', SameTree(GetTree(P), Orig), 'only our entry went');
  Parity('MC-REMOVE', R, 'removed', P, True, Orig);
  H:= HashOf(P);
  var Nb: Integer:= Length(Baks(P));
  R:= Invoke(['--claude-code', '--config-path', P, '--remove']);
  FRec.Add('MC-ABSENT', (R.Code = 0) and (Act(R) = 'absent') and (HashOf(P) = H) and (Length(Baks(P)) = Nb), 'exit=' + IntToStr(R.Code));
  Parity('MC-ABSENT', R, 'absent', P, True, Orig);
end;

procedure TMcpRunner.RemoveUpdate;
begin
  // ---- MC-UPDATE (user env kept, values masked everywhere)
  var Inp: string:= GetFixture('user-env.json');
  var P: string:= SetPair('update.json', True, Inp);
  var Outs: TArray<string>:= nil;
  var R: TMcpRun:= Invoke(['--claude-code', '--config-path', P, '--engine', FEng, '--db', FDb2, '--dry-run']);
  Outs:= Outs + [R.Out_, R.Err];
  R:= Invoke(['--claude-code', '--config-path', P, '--engine', FEng, '--db', FDb2, '--dry-run', '--json']);
  Outs:= Outs + [R.Out_, R.Err];
  R:= Invoke(['--claude-code', '--config-path', P, '--engine', FEng, '--db', FDb2]);
  Outs:= Outs + [R.Out_, R.Err];
  FRec.Add('MC-UPDATE', (R.Code = 0) and (Act(R) = 'updated'), 'exit=' + IntToStr(R.Code) + ' ' + R.Err);
  FRec.Add('MC-UPDATE-MASK', TRegEx.IsMatch(R.Out_, '^Before: .*"API_KEY":"\*\*\*"', [roMultiLine, roIgnoreCase]) and TRegEx.IsMatch(R.Out_, '^After : .*"API_KEY":"\*\*\*"', [roMultiLine, roIgnoreCase]),
    'Before/After show the key, value ***');
  FRec.Add('MC-UPDATE-TREE', SameTree(GetTree(P), Expected('user-env.claude.expected.json')), 'env + timeout kept, args replaced');
  var Leaks: Integer:= 0;
  for var O: string in Outs do
    if (O <> '') and O.Contains(SECRET) then
      Inc(Leaks);
  FRec.Add('MC-UPDATE-NOLEAK', Leaks = 0, 'the env value never reaches stdout/stderr (text, --json, --dry-run)');
  Parity('MC-UPDATE', R, 'updated', P, True, Expected('user-env.claude.expected.json'));
end;

procedure TMcpRunner.Refusals;
begin
  var Cases: TArray<TRefusal>:= nil;
  Cases:= Cases + [Refusal('MC-NOTOURS', 'not-ours.json', 'runs ''C:\\x\\other\.exe'', not drag-lint\.exe, so it is not this verb''s to update', '')];
  Cases:= Cases + [Refusal('MC-NOTOURS-RM', 'not-ours.json', 'not this verb''s to remove', '--remove')];
  Cases:= Cases + [Refusal('MC-COMMENTS', 'comments.json', 'comments or trailing commas.*Add this entry by hand instead:\s+"servers": \{ "drag-lint": \{"type":"stdio"', '')];
  Cases:= Cases + [Refusal('MC-TRAILING', 'trailing-commas.json', 'comments or trailing commas', '')];
  Cases:= Cases + [Refusal('MC-INVALID', 'invalid.json', 'is not valid JSON, so nothing was written', '')];
  Cases:= Cases + [Refusal('MC-CONTAINER', 'container-array.json', '"servers" is not a JSON object', '')];
  Cases:= Cases + [Refusal('MC-TOPARRAY', 'top-array.json', 'top level is not a JSON object', '')];
  for var C: TRefusal in Cases do
  begin
    var P: string:= SetPair(C.Case_ + '.json', True, GetFixture(C.Fx));
    var H: string:= HashOf(P);
    var R: TMcpRun:= Invoke(ArgsOf(P, FEng, C.Extra));
    FRec.Add(C.Case_, (R.Code = 1) and TRegEx.IsMatch(R.Err, C.Rx, [roSingleLine]), 'exit=' + IntToStr(R.Code) + ' err=' + R.Err.Trim);
    FRec.Add(C.Case_ + '-NOWRITE', (HashOf(P) = H) and (Length(Baks(P)) = 0) and (Length(Tmps(P)) = 0), '');
    Parity(C.Case_, R, 'refused', P, True, TextTree(GetFixture(C.Fx), True));
  end;
end;

procedure TMcpRunner.ForeignHttpHeaders;
begin
  // ---- MC-NOLEAK: a refused foreign entry's body is never printed; headers / non-object env masked
  var P: string:= SetPair('foreign-http.json', True, GetFixture('not-ours-http.json'));
  var H: string:= HashOf(P);
  var Outs: TArray<string>:= nil;
  for var Extra: string in ['', '--json', '--remove', '--remove --json'] do
  begin
    var R: TMcpRun:= Invoke(ArgsOf(P, FEng, Extra));
    FRec.Add('MC-NOTOURS-HTTP ' + Extra, R.Code = 1, 'exit=' + IntToStr(R.Code));
    Outs:= Outs + [R.Out_, R.Err];
  end;
  FRec.Add('MC-NOTOURS-NOLEAK', CountContaining(Outs, TOKEN) = 0, 'the foreign entry''s token / url never reach stdout or stderr (text, --json)');
  FRec.Add('MC-NOTOURS-BEFORE', TRegEx.IsMatch(Outs[0], '^Before: \(not ours\)', [roMultiLine, roIgnoreCase]), 'Before is (not ours), never the body');
  FRec.Add('MC-NOTOURS-HTTP-NOWRITE', (HashOf(P) = H) and (Length(Baks(P)) = 0), '');
  Parity('MC-NOTOURS-HTTP', Invoke(['--vscode', '--config-path', P, '--engine', FEng]), 'refused', P, True, TextTree(GetFixture('not-ours-http.json'), True));
  P:= SetPair('ours-http.json', True, GetFixture('ours-http.json'));
  Outs:= nil;
  var R: TMcpRun:= Default(TMcpRun);
  for var Extra: string in ['--dry-run', '--dry-run --json', ''] do
  begin
    R:= Invoke(ArgsOf(P, FEng, Extra));
    Outs:= Outs + [R.Out_, R.Err];
  end;
  FRec.Add('MC-HEADERS', (R.Code = 0) and (Act(R) = 'updated'), 'exit=' + IntToStr(R.Code) + ' ' + R.Err);
  FRec.Add('MC-HEADERS-MASK', TRegEx.IsMatch(R.Out_, '^Before: .*"Authorization":"\*\*\*".*"env":"\*\*\*"', [roMultiLine, roIgnoreCase]) and
    TRegEx.IsMatch(R.Out_, '^After : .*"Authorization":"\*\*\*".*"env":"\*\*\*"', [roMultiLine, roIgnoreCase]), 'headers values and a string env read ***');
  FRec.Add('MC-HEADERS-NOLEAK', (CountContaining(Outs, TOKEN) = 0) and (CountContaining(Outs, 'ENVSECRET') = 0), 'text, --json and --dry-run');
  FRec.Add('MC-HEADERS-TREE', SameTree(GetTree(P), Expected('ours-http.vscode.expected.json')), 'type/command replaced in place, args appended, headers + env kept');
  Parity('MC-HEADERS', R, 'updated', P, True, Expected('ours-http.vscode.expected.json'));
  // --remove on a commented file: the advice is to delete the entry, not to paste "(none)"
  P:= SetPair('comments-rm.json', True, GetFixture('comments.json'));
  R:= Invoke(['--vscode', '--config-path', P, '--remove']);
  FRec.Add('MC-COMMENTS-RM', (R.Code = 1) and Hit(R.Err, 'Delete the "drag-lint" entry under "servers" by hand instead') and not Hit(R.Err, '\(none\)'), 'err=' + R.Err.Trim);
end;

procedure TMcpRunner.EolBom;
begin
  var Inp: string:= GetFixture('beside-other.json').Replace(#10, #13#10);
  var P: string:= SetPair('crlf.json', True, Inp);
  var R: TMcpRun:= Invoke(['--claude-code', '--config-path', P, '--engine', FEng, '--db', FDb1]);
  var Txt: string:= (if TFile.Exists(P) then TFile.ReadAllText(P, TEncoding.UTF8) else '');
  FRec.Add('MC-EOL-CRLF', (R.Code = 0) and Txt.Contains(#13#10) and not TRegEx.IsMatch(Txt, '(?<!\r)\n'), 'a CRLF file stays CRLF');
  Parity('MC-EOL-CRLF', R, 'added', P, True, Expected('beside-other.claude.expected.json'));
  P:= SetPair('bom.json', True, GetFixture('empty-object.json'), True);
  R:= Invoke(['--vscode', '--config-path', P, '--engine', FEng]);
  var Bytes: TBytes:= TBytes.Create($EF, $BB);  // dl:ok magic-literal@8295 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
  if TFile.Exists(P) then
    Bytes:= TFile.ReadAllBytes(P);
  FRec.Add('MC-BOM', (R.Code = 0) and (Act(R) = 'added') and not ((Length(Bytes) >= 2) and (Bytes[0] = $EF) and (Bytes[1] = $BB)), 'exit=' + IntToStr(R.Code));  // dl:ok magic-literal@5299 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
  Parity('MC-BOM', R, 'added', P, True, Expected('add-blank.vscode.expected.json'));
end;

procedure TMcpRunner.AllSkipDotClaudeCcd;
begin
  var Eh: string:= TPath.Combine(FWork, 'e-home');
  var Ea: string:= TPath.Combine(FWork, 'e-appdata');
  TDirectory.CreateDirectory(Eh);
  TDirectory.CreateDirectory(Ea);
  var R: TMcpRun:= Invoke(['--all', '--home-dir', Eh, '--appdata-dir', Ea, '--engine', FEng]);
  FRec.Add('MC-ALL-SKIP', (R.Code = 0) and (Act(R) = 'skipped,skipped,skipped'), 'exit=' + IntToStr(R.Code) + ' ' + Act(R));
  FRec.Add('MC-ALL-SKIP-NOFILE', not TFile.Exists(TPath.Combine(Eh, '.claude.json')) and not TDirectory.Exists(TPath.Combine(Ea, 'Code')) and
    not TDirectory.Exists(TPath.Combine(Eh, '.cursor')), '');
  // (the golden words are the retired script's two targets plus Cursor, which is new: skipped like VS Code)
  Parity('MC-ALL-SKIP', R, 'skipped,skipped,skipped', '', False, nil);
  R:= Invoke(['--claude-code', '--home-dir', Eh, '--appdata-dir', Ea, '--engine', FEng]);
  FRec.Add('MC-NAMED-NOTINSTALLED', (R.Code = 2) and Hit(R.Err, 'is the client installed'), 'exit=' + IntToStr(R.Code));
  Parity('MC-NAMED-NOTINSTALLED', R, 'refused', '', False, nil);
  TDirectory.CreateDirectory(TPath.Combine(Eh, '.claude'));
  R:= Invoke(['--all', '--home-dir', Eh, '--appdata-dir', Ea, '--engine', FEng]);
  FRec.Add('MC-DOTCLAUDE', (R.Code = 0) and (Act(R) = 'added,skipped,skipped') and R.Out_.ToLower.Contains(('Path  : ' + TPath.Combine(Eh, '.claude.json')).ToLower), Act(R));
  Parity('MC-DOTCLAUDE', R, 'added,skipped,skipped', TPath.Combine(Eh, '.claude.json'), True, Expected('empty-object.claude.expected.json'));
  var CcdE: string:= TPath.Combine(FWork, 'e-ccd');
  TDirectory.CreateDirectory(CcdE);
  var Profile: string:= GetEnvironmentVariable('USERPROFILE');
  try
    SetEnvironmentVariable('CLAUDE_CONFIG_DIR', PChar(CcdE));
    SetEnvironmentVariable('USERPROFILE', PChar(TPath.Combine(FWork, 'none-home')));
    R:= Invoke(['--claude-code', '--appdata-dir', Ea, '--engine', FEng]);
    FRec.Add('MC-CCD', (R.Code = 0) and R.Out_.ToLower.Contains(('Path  : ' + TPath.Combine(CcdE, '.claude.json')).ToLower) and TFile.Exists(TPath.Combine(CcdE, '.claude.json')),
      'exit=' + IntToStr(R.Code) + ' ' + R.Err);
    Parity('MC-CCD', R, 'added', TPath.Combine(CcdE, '.claude.json'), True, Expected('empty-object.claude.expected.json'));
  finally
    SetEnvironmentVariable('CLAUDE_CONFIG_DIR', nil);
    SetEnvironmentVariable('USERPROFILE', PChar(Profile));
  end;
end;

procedure TMcpRunner.CursorEngineJson;
begin
  // ---- MC-CURSOR (item 8): ~\.cursor\mcp.json, container "mcpServers", the VS Code entry shape
  var Ea: string:= TPath.Combine(FWork, 'e-appdata');
  var Ch: string:= TPath.Combine(FWork, 'e-home-cursor');
  TDirectory.CreateDirectory(Ch);
  var Cf: string:= TPath.Combine(Ch, '.cursor\mcp.json');
  var R: TMcpRun:= Invoke(['--all', '--home-dir', Ch, '--appdata-dir', Ea, '--engine', FEng, '--db', FDb1]);
  FRec.Add('MC-CURSOR-CONTROL-ABSENT', (R.Code = 0) and (Act(R) = 'skipped,skipped,skipped') and not TDirectory.Exists(TPath.Combine(Ch, '.cursor')), Act(R));
  TDirectory.CreateDirectory(TPath.Combine(Ch, '.cursor'));
  R:= Invoke(['--all', '--home-dir', Ch, '--appdata-dir', Ea, '--engine', FEng, '--db', FDb1]);
  FRec.Add('MC-CURSOR-ADDED', (R.Code = 0) and (Act(R) = 'skipped,skipped,added') and R.Out_.ToLower.Contains(('Path  : ' + Cf).ToLower), 'exit=' + IntToStr(R.Code) + ' ' + Act(R));
  FRec.Add('MC-CURSOR-TREE', SameTree(GetTree(Cf), Expected('cursor-add.expected.json')), '');
  var Before: string:= HashOf(Cf);
  R:= Invoke(['--cursor', '--home-dir', Ch, '--appdata-dir', Ea, '--engine', FEng, '--db', FDb1]);
  FRec.Add('MC-CURSOR-UNCHANGED', (R.Code = 0) and (Act(R) = 'unchanged') and (HashOf(Cf) = Before), Act(R));
  R:= Invoke(['--cursor', '--home-dir', Ch, '--appdata-dir', Ea, '--engine', FEng, '--db', FDb1, '--remove', '--dry-run']);
  FRec.Add('MC-CURSOR-DRYRUN-REMOVE', (R.Code = 0) and (Act(R) = 'would-remove') and (HashOf(Cf) = Before), Act(R));
  R:= Invoke(['--cursor', '--home-dir', Ch, '--appdata-dir', Ea, '--engine', FEng, '--json', '--remove']);
  var Ok: Boolean:= False;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.Out_);
  try
    if (J is TJSONArray) and (TJSONArray(J).Count = 1) then
    begin
      var O: TJSONValue:= TJSONArray(J).Items[0];
      Ok:= (R.Code = 0) and SameText(MStr(O, 'Target'), 'Cursor') and SameText(MStr(O, 'Action'), 'removed') and SameText(MStr(O, 'Path'), Cf) and  // dl:ok boolean-expression-complexity@2dd8 -- REVIEWED 2026-12-09 DTEST4F: one assertion ported check for check from the runner; each operand is one runner condition
        MIsEmptyString(O, 'Error') and MIsZero(O, 'ExitCode');
    end;
  finally
    J.Free;
  end;
  FRec.Add('MC-CURSOR-JSON-REMOVE', Ok, 'out=' + R.Out_);
  R:= Invoke(['--cursor', '--vscode', '--config-path', TPath.Combine(FWork, 'x.json')]);
  FRec.Add('MC-CURSOR-CONFIGPATH-ONE', (R.Code = 2) and Hit(R.Err, 'exactly one of'), 'exit=' + IntToStr(R.Code));
  // ---- MC-ENGINE / MC-JSON
  var P: string:= SetPair('engine.json', False, '');
  R:= Invoke(['--vscode', '--config-path', P]);
  var T: TTree:= GetTree(P);
  var Cmd: string:= MStr(Member(Member(TreeMember(T, 'servers'), 'drag-lint'), 'command'), '');
  FRec.Add('MC-ENGINE', (R.Code = 0) and SameText(Cmd, TDLPaths.EngineExe), 'command=' + Cmd);
  P:= SetPair('json.json', True, GetFixture('empty-object.json'));
  R:= Invoke(['--vscode', '--config-path', P, '--engine', FEng, '--json']);
  Ok:= False;
  J:= TJSONObject.ParseJSONValue(R.Out_);
  try
    if (R.Code = 0) and (J is TJSONArray) and (TJSONArray(J).Count = 1) then
    begin
      var O: TJSONValue:= TJSONArray(J).Items[0];
      Ok:= SameText(MStr(O, 'Target'), 'VSCode') and SameText(MStr(O, 'Action'), 'added') and SameText(MStr(O, 'Path'), P) and  // dl:ok boolean-expression-complexity@deff -- REVIEWED 2026-12-09 DTEST4F: one assertion ported check for check from the runner; each operand is one runner condition
        MStr(O, 'Backup').ToLower.StartsWith((P + '.bak-').ToLower) and SameText(MStr(O, 'Before'), '(none)') and MStr(O, 'After').StartsWith('{"type":"stdio"') and
        MIsEmptyString(O, 'Error') and MIsZero(O, 'ExitCode');
    end;
  finally
    J.Free;
  end;
  FRec.Add('MC-JSON', Ok, 'out=' + R.Out_);
end;

procedure TMcpRunner.Run;
begin
  Usage;
  NoDbAndAdds;
  DryRunBesideUnchanged;
  RemoveUpdate;
  Refusals;
  ForeignHttpHeaders;
  EolBom;
  AllSkipDotClaudeCcd;
  CursorEngineJson;
end;

function TMcpRunner.RealBefore(const pCcdDir: string): TRealState;  // dl:ok method-could-be-static@ef7f -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  Result.ClaudePrint:= GetPrint(RealClaude);
  Result.ClaudeServers:= GetServersText(RealClaude);
  Result.VSCodePrint:= GetPrint(RealVSCode);
  Result.CursorPrint:= GetPrint(RealCursor);
  Result.ClaudeSibs:= GetSiblings(RealClaude);
  Result.VSCodeSibs:= GetSiblings(RealVSCode);
  Result.CcdPrint:= '';
  Result.CcdServers:= '';
  Result.CcdSibs:= '';
  if pCcdDir <> '' then
  begin
    var Ccd: string:= TPath.Combine(pCcdDir, '.claude.json');
    Result.CcdPrint:= GetPrint(Ccd);
    Result.CcdServers:= GetServersText(Ccd);
    Result.CcdSibs:= GetSiblings(Ccd);
  end;
end;

procedure TMcpRunner.RealChecks(const pBefore: TRealState; const pCcdDir: string);
begin
  FRec.Add('MC-REAL-CURSOR', GetPrint(RealCursor) = pBefore.CursorPrint, RealCursor + ' byte-identical (or absent both times)');
  FRec.Add('MC-REAL-VSCODE', GetPrint(RealVSCode) = pBefore.VSCodePrint, RealVSCode + ' byte-identical (or absent both times)');
  FRec.Add('MC-REAL-CLAUDE', (GetPrint(RealClaude) = pBefore.ClaudePrint) or (GetServersText(RealClaude) = pBefore.ClaudeServers),
    RealClaude + ' changed during the run; its mcpServers object differs');
  FRec.Add('MC-REAL-NOSIBLINGS', (GetSiblings(RealClaude) = pBefore.ClaudeSibs) and (GetSiblings(RealVSCode) = pBefore.VSCodeSibs), 'no .bak-* / .tmp-* appeared beside the real files');
  if pCcdDir <> '' then
  begin
    var Ccd: string:= TPath.Combine(pCcdDir, '.claude.json');
    FRec.Add('MC-REAL-CCD', ((GetPrint(Ccd) = pBefore.CcdPrint) or (GetServersText(Ccd) = pBefore.CcdServers)) and (GetSiblings(Ccd) = pBefore.CcdSibs),
      Ccd + ' (your CLAUDE_CONFIG_DIR) unchanged or its mcpServers identical; no .bak-*/.tmp-* beside it');
  end;
end;

procedure TDLT4fs18McpConfigVerbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var PrevCcd: string:= GetEnvironmentVariable('CLAUDE_CONFIG_DIR');
  FSkipCcd:= PrevCcd = '';
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-mcpconfig');
  var M: TMcpRunner:= TMcpRunner.Create(FRec, Fx.Work);
  try
    var Before: TRealState:= M.RealBefore(PrevCcd);
    SetEnvironmentVariable('CLAUDE_CONFIG_DIR', nil);
    try
      M.Run;
    finally
      if PrevCcd <> '' then
        SetEnvironmentVariable('CLAUDE_CONFIG_DIR', PChar(PrevCcd))
      else
        SetEnvironmentVariable('CLAUDE_CONFIG_DIR', nil);
      M.RealChecks(Before, PrevCcd);
    end;
  finally
    M.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs18McpConfigVerbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18McpConfigVerbTest.T1S18McpConfigCheck(const pId: string);
begin
  if FSkipCcd and (pId = 'MC-REAL-CCD') then
    Assert.Pass('SKIP: the MC-REAL-CCD check exists only when CLAUDE_CONFIG_DIR is set in the environment, as in the runner');
  FRec.AssertCheck(pId);
end;

/// <summary>All check ids of the runner, in its order.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  Result:= Result + ['MC-USAGE-NOTARGET', 'MC-USAGE-FLAG', 'MC-USAGE-NOVALUE', 'MC-USAGE-ALLPATH', 'MC-USAGE-NAME', 'MC-USAGE-NOFILE'];
  Result:= Result + ['MC-NODB', 'MC-NODB-PARITY-ACTION', 'MC-NODB-PARITY-TREE'];
  Result:= Result + ['MC-ADD-MISS', 'MC-ADD-MISS-NOBAK', 'MC-ADD-MISS-NOBOM', 'MC-ADD-MISS-TREE', 'MC-ADD-MISS-CRLF', 'MC-ADD-MISS-PARITY-ACTION', 'MC-ADD-MISS-PARITY-TREE'];
  Result:= Result + ['MC-ADD-EMPTY', 'MC-ADD-EMPTY-TREE', 'MC-ADD-EMPTY-BAK', 'MC-ADD-EMPTY-PARITY-ACTION', 'MC-ADD-EMPTY-PARITY-TREE'];
  Result:= Result + ['MC-ADD-BLANK', 'MC-ADD-BLANK-PARITY-ACTION', 'MC-ADD-BLANK-PARITY-TREE'];
  Result:= Result + ['MC-DRYRUN', 'MC-DRYRUN-AFTER', 'MC-DRYRUN-MISSING', 'MC-DRYRUN-PARITY-ACTION', 'MC-DRYRUN-PARITY-TREE'];
  Result:= Result + ['MC-BESIDE', 'MC-BESIDE-OTHER', 'MC-BESIDE-KEEP-numStartups', 'MC-BESIDE-KEEP-big', 'MC-BESIDE-KEEP-name', 'MC-BESIDE-KEEP-projects',
    'MC-BESIDE-NUMTEXT', 'MC-EOL-LF', 'MC-BESIDE-TREE', 'MC-BESIDE-BAK', 'MC-BESIDE-NOTMP', 'MC-BESIDE-PARITY-ACTION', 'MC-BESIDE-PARITY-TREE'];
  Result:= Result + ['MC-UNCHANGED', 'MC-UNCHANGED-NOWRITE', 'MC-UNCHANGED-PARITY-ACTION', 'MC-UNCHANGED-PARITY-TREE'];
  Result:= Result + ['MC-REMOVE', 'MC-REMOVE-TREE', 'MC-REMOVE-PARITY-ACTION', 'MC-REMOVE-PARITY-TREE', 'MC-ABSENT', 'MC-ABSENT-PARITY-ACTION', 'MC-ABSENT-PARITY-TREE'];
  Result:= Result + ['MC-UPDATE', 'MC-UPDATE-MASK', 'MC-UPDATE-TREE', 'MC-UPDATE-NOLEAK', 'MC-UPDATE-PARITY-ACTION', 'MC-UPDATE-PARITY-TREE'];
  for var C: string in ['MC-NOTOURS', 'MC-NOTOURS-RM', 'MC-COMMENTS', 'MC-TRAILING', 'MC-INVALID', 'MC-CONTAINER', 'MC-TOPARRAY'] do
    Result:= Result + [C, C + '-NOWRITE', C + '-PARITY-ACTION', C + '-PARITY-TREE'];
  for var X: string in ['', '--json', '--remove', '--remove --json'] do
    Result:= Result + ['MC-NOTOURS-HTTP ' + X];
  Result:= Result + ['MC-NOTOURS-NOLEAK', 'MC-NOTOURS-BEFORE', 'MC-NOTOURS-HTTP-NOWRITE', 'MC-NOTOURS-HTTP-PARITY-ACTION', 'MC-NOTOURS-HTTP-PARITY-TREE'];
  Result:= Result + ['MC-HEADERS', 'MC-HEADERS-MASK', 'MC-HEADERS-NOLEAK', 'MC-HEADERS-TREE', 'MC-HEADERS-PARITY-ACTION', 'MC-HEADERS-PARITY-TREE', 'MC-COMMENTS-RM'];
  Result:= Result + ['MC-EOL-CRLF', 'MC-EOL-CRLF-PARITY-ACTION', 'MC-EOL-CRLF-PARITY-TREE', 'MC-BOM', 'MC-BOM-PARITY-ACTION', 'MC-BOM-PARITY-TREE'];
  Result:= Result + ['MC-ALL-SKIP', 'MC-ALL-SKIP-NOFILE', 'MC-ALL-SKIP-PARITY-ACTION', 'MC-NAMED-NOTINSTALLED', 'MC-NAMED-NOTINSTALLED-PARITY-ACTION',
    'MC-DOTCLAUDE', 'MC-DOTCLAUDE-PARITY-ACTION', 'MC-DOTCLAUDE-PARITY-TREE', 'MC-CCD', 'MC-CCD-PARITY-ACTION', 'MC-CCD-PARITY-TREE'];
  Result:= Result + ['MC-CURSOR-CONTROL-ABSENT', 'MC-CURSOR-ADDED', 'MC-CURSOR-TREE', 'MC-CURSOR-UNCHANGED', 'MC-CURSOR-DRYRUN-REMOVE', 'MC-CURSOR-JSON-REMOVE',
    'MC-CURSOR-CONFIGPATH-ONE', 'MC-ENGINE', 'MC-JSON'];
  Result:= Result + ['MC-REAL-CURSOR', 'MC-REAL-VSCODE', 'MC-REAL-CLAUDE', 'MC-REAL-NOSIBLINGS', 'MC-REAL-CCD'];
end;

initialization
  TC4Registry.Add('T1S18McpConfigCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs18McpConfigVerbTest);

end.
