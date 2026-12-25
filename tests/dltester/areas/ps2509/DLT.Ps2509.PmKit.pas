unit DLT.Ps2509.PmKit;

/// <summary>Shared helpers of the PIPEMOD host / cancel twins (area ps2509): a private engine folder with the fake source and the csv sink module, process runs against it, job journal readers, module-pid tracking and small JSON accessors.</summary>
/// <remarks>The runners (run_v167_PIPEMOD_host.ps1 / run_v167_PIPEMOD_cancel.ps1) copied the engine exe + its DLLs into scratch\eng and the two module exes into scratch\eng\modules; so does TPmKit. Inputs: the engine = TDLPaths.EngineExe (DLTESTER_ENGINE_EXE), the modules = env DL_PS2509_FAKE_EXE / DL_PS2509_CSV_EXE or the repo's Win64\Debug builds; a module that is not built yet is built with its build_*.bat (the runners' "build it first"). Missing inputs make the twin SKIP (the runners' exit 77). The environment variables DRAGLINT_MANIFEST and DL_DATA_FAKE_FAULTS are set by the twin and restored in Destroy. Not thread-safe; one kit per fixture.</remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T2c4.Common;

const
  /// <summary>The runners' Invoke-DL default limit for one engine run, in milliseconds.</summary>
  PM_RUN_MS = 120_000;

type
  /// <summary>A private engine folder, its runs and its job readers.</summary>
  TPmKit = class
  strict private
    FScratch: string;
    FEng: string;
    FDl: string;
    FMissing: string;
    FMismatch: string;
    FSavedManifest: string;
    FSavedFaults: string;
    FJson: TObjectList<TJSONValue>;
    procedure Build(const pBat, pArgs: string);
    function ModuleExe(const pEnv, pKind: string): string;
  public
    /// <summary>Builds the private engine folder (or records what is missing).</summary>
    /// <param name="pTag">Scratch folder tag.</param>
    constructor Create(const pTag: string);
    /// <summary>Restores the environment, frees the parsed JSON and drops the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>What the twin needs and does not have, ' engine', ' fake module', ' csv module'; '' when ready.</summary>
    /// <returns>The missing list.</returns>
    function Missing: string;
    /// <summary>The modules an engine refuses because they were built for another version.</summary>
    /// <param name="pModules">Output of `data modules`.</param>
    /// <returns>One 'kind: module version X, engine Y' per refused module, joined by '; '; '' when none is refused for its version.</returns>
    class function VersionMismatch(const pModules: string): string; static;
    /// <summary>Takes the answer of `data modules` as that of this kit; the constructor asks the engine, a test hands in a text.</summary>
    /// <param name="pModules">Output of `data modules`.</param>
    procedure TakeModules(const pModules: string);
    /// <summary>Books every check of a fixture when the kit cannot be used: skips for a missing part; for modules of another version than the engine
    /// ONE failure that names both versions, and skips for the rest.</summary>
    /// <param name="pRec">Check recorder.</param>
    /// <param name="pIds">All check ids of the fixture.</param>
    /// <returns>True when the checks are booked and the caller must not run them.</returns>
    function Unusable(pRec: TC4Rec; const pIds: array of string): Boolean;
    /// <summary>The scratch folder (private to this kit).</summary>
    /// <returns>The path.</returns>
    function Scratch: string;
    /// <summary>The engine copy in the scratch folder.</summary>
    /// <returns>The path of drag-lint.exe.</returns>
    function Dl: string;
    /// <summary>Sets or clears (pValue = '') DRAGLINT_MANIFEST for the next runs.</summary>
    /// <param name="pValue">The manifest path or ''.</param>
    class procedure SetManifest(const pValue: string);
    /// <summary>Sets or clears (pValue = '') DL_DATA_FAKE_FAULTS for the next runs.</summary>
    /// <param name="pValue">The fault JSON or ''.</param>
    class procedure SetFaults(const pValue: string);
    /// <summary>The runner's Invoke-DL: one engine run with captured output.</summary>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <returns>Exit code and output; TimedOut when the limit fired (Code -1 in the runner).</returns>
    function Run(const pArgs: array of string; pTimeoutMs: Cardinal = PM_RUN_MS): TDLProcResult;  // dl:ok default-parameter@52fa -- REVIEWED 2026-12-23 PS25-09: the runner's Invoke-DL default (120 s); a test harness
    /// <summary>The runner's Start-DL: one engine run in the background (own process group when pNewGroup).</summary>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pNewGroup">True for a run that gets a Ctrl+Break.</param>
    /// <returns>The running process; the caller frees it.</returns>
    function Start(const pArgs: array of string; pNewGroup: Boolean): TDLAsyncProcess;
    /// <summary>Writes a connection file (UTF-8, no BOM) into the scratch folder.</summary>
    /// <param name="pName">File name.</param>
    /// <param name="pJson">Content.</param>
    /// <returns>The path.</returns>
    function WriteConn(const pName, pJson: string): string;
    /// <summary>The job journal of an export folder, read with sharing.</summary>
    /// <param name="pOut">The export folder.</param>
    /// <returns>The text, '' when absent.</returns>
    class function Journal(const pOut: string): string;
    /// <summary>The first word after the 20-character timestamp of every journal line longer than 20.</summary>
    /// <param name="pOut">The export folder.</param>
    /// <returns>The words in order.</returns>
    function JournalWords(const pOut: string): TArray<string>;
    /// <summary>Number of BATCH lines in the journal.</summary>
    /// <param name="pOut">The export folder.</param>
    /// <returns>The count.</returns>
    function BatchCount(const pOut: string): Integer;
    /// <summary>The pids named by the MODULE lines of the journal.</summary>
    /// <param name="pOut">The export folder.</param>
    /// <returns>The pids.</returns>
    function ModulePids(const pOut: string): TArray<Cardinal>;
    /// <summary>Waits (60 s at most) until the journal holds pN BATCH lines or the process ended.</summary>
    /// <param name="pOut">The export folder.</param>
    /// <param name="pProc">The running export.</param>
    /// <param name="pN">BATCH lines wanted.</param>
    procedure WaitBatches(const pOut: string; pProc: TDLAsyncProcess; pN: Integer);
    /// <summary>Parses JSON text; an array yields its first element (the runner's ConvertFrom-Json | ForEach-Object { $_ }).</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The object (owned by the kit), nil when the text is not a JSON object / array of objects.</returns>
    function Obj(const pText: string): TJSONObject;
  end;

/// <summary>A property of a JSON object as text ('' when absent).</summary>
/// <param name="pObj">The object, may be nil.</param>
/// <param name="pKey">The key.</param>
/// <returns>The text.</returns>
function JStr(pObj: TJSONObject; const pKey: string): string;

/// <summary>A property of a JSON object as an integer (-1 when absent).</summary>
/// <param name="pObj">The object, may be nil.</param>
/// <param name="pKey">The key.</param>
/// <returns>The number.</returns>
function JInt(pObj: TJSONObject; const pKey: string): Int64;

/// <summary>A property of a JSON object as a boolean (False when absent).</summary>
/// <param name="pObj">The object, may be nil.</param>
/// <param name="pKey">The key.</param>
/// <returns>The flag.</returns>
function JBool(pObj: TJSONObject; const pKey: string): Boolean;

/// <summary>The object elements of an array property.</summary>
/// <param name="pObj">The object, may be nil.</param>
/// <param name="pKey">The key.</param>
/// <returns>The elements that are objects; empty when absent.</returns>
function JItems(pObj: TJSONObject; const pKey: string): TArray<TJSONObject>;

/// <summary>The element count of an array property.</summary>
/// <param name="pObj">The object, may be nil.</param>
/// <param name="pKey">The key.</param>
/// <returns>The count; 0 when absent.</returns>
function JCount(pObj: TJSONObject; const pKey: string): Integer;

/// <summary>PowerShell's -match: a case-insensitive regular expression search.</summary>
/// <param name="pText">The text.</param>
/// <param name="pPattern">The pattern.</param>
/// <returns>True when it matches anywhere.</returns>
function Rx(const pText, pPattern: string): Boolean;

/// <summary>The bytes of a file as Base64, or 'missing:' + path (the runner's Read-B64 / Csv-Bytes value).</summary>
/// <param name="pPath">The file.</param>
/// <returns>The text.</returns>
function B64Of(const pPath: string): string;

/// <summary>True when any of the processes is still alive.</summary>
/// <param name="pPids">Process ids.</param>
/// <returns>The ids still alive.</returns>
function Alive(const pPids: TArray<Cardinal>): TArray<Cardinal>;

/// <summary>Joins process ids with commas.</summary>
/// <param name="pPids">The ids.</param>
/// <returns>The text.</returns>
function PidList(const pPids: TArray<Cardinal>): string;

/// <summary>Records every id as a SKIP (the runners' exit 77), so the run is visible as skipped and never as passed.</summary>
/// <param name="pRec">Recorder.</param>
/// <param name="pIds">The check ids.</param>
/// <param name="pWhy">The reason.</param>
procedure SkipAll(pRec: TC4Rec; const pIds: array of string; const pWhy: string);

implementation

uses
  System.IOUtils,
  System.NetEncoding,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.WorkDir;

const
  FAKE_REL = 'src\tools\data-modules\fake\Win64\Debug\dl-data-fake.exe';
  CSV_REL = 'src\tools\data-modules\csv\Win64\Debug\dl-data-csv.exe';
  JOURNAL_REL = '.dl-data-job\journal.txt';
  TIMESTAMP_LEN = 20;
  BATCH_WAIT_MS = 60_000;
  BUILD_MS = 600_000;
  POLL_MS = 200;
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-23 PS25-09: the RAD Studio 37.0 environment script every build wrapper calls (test harness only)
  ENV_MANIFEST = 'DRAGLINT_MANIFEST';
  ENV_FAULTS = 'DL_DATA_FAKE_FAULTS';
  QUERY_LIMITED = $1000;  { PROCESS_QUERY_LIMITED_INFORMATION, not in this RTL }

procedure SetEnv(const pName, pValue: string);
begin
  if pValue = '' then
  begin
    SetEnvironmentVariable(PChar(pName), nil);
  end
  else
  begin
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
  end;
end;

procedure TPmKit.Build(const pBat, pArgs: string);
begin
  var Wrapper: string:= TPath.Combine(FScratch, 'build-' + TDLWorkDir.UniqueTag + '.bat');
  TFile.WriteAllText(Wrapper, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'call "' + pBat + '" ' + pArgs + #13#10, TEncoding.ASCII);
  TDLProcess.Run('cmd.exe', ['/c', Wrapper], '', BUILD_MS);
end;

function TPmKit.ModuleExe(const pEnv, pKind: string): string;
begin
  Result:= GetEnvironmentVariable(pEnv);
  if Result <> '' then Exit;
  Result:= TDLPaths.Repo(if pKind = 'fake' then FAKE_REL else CSV_REL);  // dl:ok string-equality-comparison@0e97 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  if not TFile.Exists(Result) then
  begin
    Build(TDLPaths.Repo('src\tools\data-modules\' + pKind + '\build_' + pKind + '.bat'), if pKind = 'fake' then 'Win64' else '');  // dl:ok string-equality-comparison@16ee -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  end;
end;

constructor TPmKit.Create(const pTag: string);
begin
  inherited Create;
  FJson:= TObjectList<TJSONValue>.Create(True);
  FSavedManifest:= GetEnvironmentVariable(ENV_MANIFEST);
  FSavedFaults:= GetEnvironmentVariable(ENV_FAULTS);
  FScratch:= TDLWorkDir.New(pTag);
  var Engine: string:= TDLPaths.EngineExe;
  var Fake: string:= ModuleExe('DL_PS2509_FAKE_EXE', 'fake');
  var Csv: string:= ModuleExe('DL_PS2509_CSV_EXE', 'csv');
  if (Engine = '') or not TFile.Exists(Engine) then
  begin
    FMissing:= FMissing + ' engine';
  end;
  if not TFile.Exists(Fake) then
  begin
    FMissing:= FMissing + ' fake module (' + Fake + ')';
  end;
  if not TFile.Exists(Csv) then
  begin
    FMissing:= FMissing + ' csv module (' + Csv + ')';
  end;
  if FMissing <> '' then Exit;
  FEng:= TPath.Combine(FScratch, 'eng');
  TDirectory.CreateDirectory(TPath.Combine(FEng, 'modules'));
  TFile.Copy(Engine, TPath.Combine(FEng, 'drag-lint.exe'), True);
  for var F: string in TDirectory.GetFiles(ExtractFileDir(Engine), '*.dll') do
  begin
    TFile.Copy(F, TPath.Combine(FEng, ExtractFileName(F)), True);
  end;
  TFile.Copy(Fake, TPath.Combine(FEng, 'modules\dl-data-fake.exe'), True);
  TFile.Copy(Csv, TPath.Combine(FEng, 'modules\dl-data-csv.exe'), True);
  FDl:= TPath.Combine(FEng, 'drag-lint.exe');
  SetManifest('');
  SetFaults('');
  TakeModules(Run(['data', 'modules']).StdOut);
end;

destructor TPmKit.Destroy;
begin
  SetEnv(ENV_MANIFEST, FSavedManifest);
  SetEnv(ENV_FAULTS, FSavedFaults);
  FJson.Free;
  TDLWorkDir.Drop(FScratch);
  inherited;
end;

function TPmKit.Missing: string;
begin
  Result:= FMissing;
end;

class function TPmKit.VersionMismatch(const pModules: string): string;
begin
  var Rows: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(pModules, '^\s*(\w+)\s.*UNUSABLE E_MODULE_VERSION: (module version \S+, engine [\d.]+)', [roMultiLine]) do
    Rows:= Rows + [M.Groups[1].Value + ': ' + M.Groups[2].Value];
  Result:= string.Join('; ', Rows);
end;

procedure TPmKit.TakeModules(const pModules: string);
begin
  FMismatch:= VersionMismatch(pModules);
end;

function TPmKit.Unusable(pRec: TC4Rec; const pIds: array of string): Boolean;
begin
  Result:= (FMissing <> '') or (FMismatch <> '');
  var Rest: TArray<string>:= nil;
  for var I: Integer:= 1 to High(pIds) do Rest:= Rest + [pIds[I]];
  if FMissing <> '' then SkipAll(pRec, pIds, 'needs an engine and the fake + csv modules; missing:' + FMissing)
  else if FMismatch <> '' then
  begin
    pRec.Add(pIds[0], False, 'SETUP: the engine under test and its data modules are of different versions, no check ran (' + FMismatch +
      ') -- rebuild the modules (DLBattery.exe prepare) or name the engine they were built with');
    SkipAll(pRec, Rest, 'data modules of another version than the engine, see ' + pIds[0]);
  end;
end;

function TPmKit.Scratch: string;
begin
  Result:= FScratch;
end;

function TPmKit.Dl: string;
begin
  Result:= FDl;
end;

class procedure TPmKit.SetManifest(const pValue: string);
begin
  SetEnv(ENV_MANIFEST, pValue);
end;

class procedure TPmKit.SetFaults(const pValue: string);
begin
  SetEnv(ENV_FAULTS, pValue);
end;

function TPmKit.Run(const pArgs: array of string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  Result:= TDLProcess.Run(FDl, pArgs, '', pTimeoutMs);
end;

function TPmKit.Start(const pArgs: array of string; pNewGroup: Boolean): TDLAsyncProcess;
begin
  Result:= TDLAsyncProcess.Start(FDl, pArgs, '', pNewGroup);
end;

function TPmKit.WriteConn(const pName, pJson: string): string;
begin
  Result:= TPath.Combine(FScratch, pName);
  TFile.WriteAllText(Result, pJson, TUTF8Encoding.Create(False));
end;

class function TPmKit.Journal(const pOut: string): string;
begin
  Result:= TDLWorkDir.ReadShared(TPath.Combine(pOut, JOURNAL_REL));
end;

function TPmKit.JournalWords(const pOut: string): TArray<string>;
begin
  Result:= nil;
  for var Line: string in Journal(pOut).Split([#10]) do
  begin
    var L: string:= Line.TrimRight([#13]);
    if Length(L) > TIMESTAMP_LEN then
    begin
      Result:= Result + [L.Substring(TIMESTAMP_LEN).Split([' '])[0]];
    end;
  end;
end;

function TPmKit.BatchCount(const pOut: string): Integer;
begin
  Result:= 0;
  for var Line: string in Journal(pOut).Split([#10]) do
  begin
    if Line.Contains(' BATCH ') then
    begin
      Inc(Result);
    end;
  end;
end;

function TPmKit.ModulePids(const pOut: string): TArray<Cardinal>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(Journal(pOut), 'MODULE role=\w+ .*? pid=(\d+)') do
  begin
    Result:= Result + [Cardinal(StrToInt(M.Groups[1].Value))];
  end;
end;

procedure TPmKit.WaitBatches(const pOut: string; pProc: TDLAsyncProcess; pN: Integer);
begin
  var Deadline: UInt64:= GetTickCount64 + BATCH_WAIT_MS;  // dl:ok replace-temp-with-query@03db -- REVIEWED 2026-12-23 PS25-09: the deadline is one fixed point in time computed before the loop; inlining would move it on every iteration
  while (GetTickCount64 < Deadline) and pProc.Running and (BatchCount(pOut) < pN) do
  begin
    Sleep(POLL_MS);
  end;
end;

function TPmKit.Obj(const pText: string): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  if not Assigned(V) then Exit;
  FJson.Add(V);
  if V is TJSONArray then
  begin
    if (TJSONArray(V).Count > 0) and (TJSONArray(V).Items[0] is TJSONObject) then
    begin
      Result:= TJSONObject(TJSONArray(V).Items[0]);
    end;
  end
  else if V is TJSONObject then
  begin
    Result:= TJSONObject(V);
  end;
end;

function JStr(pObj: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if not Assigned(pObj) then Exit;
  var V: TJSONValue:= pObj.GetValue(pKey);
  if Assigned(V) and (V is not TJSONNull) then
  begin
    Result:= V.Value;
  end;
end;

function JInt(pObj: TJSONObject; const pKey: string): Int64;
begin
  Result:= -1;
  if Assigned(pObj) and (pObj.GetValue(pKey) is TJSONNumber) then
  begin
    Result:= TJSONNumber(pObj.GetValue(pKey)).AsInt64;
  end;
end;

function JBool(pObj: TJSONObject; const pKey: string): Boolean;
begin
  Result:= Assigned(pObj) and (pObj.GetValue(pKey) is TJSONTrue);
end;

function JItems(pObj: TJSONObject; const pKey: string): TArray<TJSONObject>;
begin
  Result:= nil;
  if not Assigned(pObj) then Exit;
  var A: TJSONValue:= pObj.GetValue(pKey);
  if A is TJSONArray then
  begin
    for var E: TJSONValue in TJSONArray(A) do
    begin
      if E is TJSONObject then
      begin
        Result:= Result + [TJSONObject(E)];
      end;
    end;
  end;
end;

function JCount(pObj: TJSONObject; const pKey: string): Integer;
begin
  Result:= 0;
  if Assigned(pObj) and (pObj.GetValue(pKey) is TJSONArray) then
  begin
    Result:= TJSONArray(pObj.GetValue(pKey)).Count;
  end;
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function B64Of(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then Exit('missing:' + pPath);
  Result:= TNetEncoding.Base64.EncodeBytesToString(TFile.ReadAllBytes(pPath));
end;

function Alive(const pPids: TArray<Cardinal>): TArray<Cardinal>;
begin
  Result:= nil;
  for var P: Cardinal in pPids do
  begin
    var H: THandle:= OpenProcess(SYNCHRONIZE or QUERY_LIMITED, False, P);
    if H = 0 then Continue;
    try
      if WaitForSingleObject(H, 0) = WAIT_TIMEOUT then  // dl:ok string-equality-comparison@ed55 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
      begin
        Result:= Result + [P];
      end;
    finally
      CloseHandle(H);
    end;
  end;
end;

function PidList(const pPids: TArray<Cardinal>): string;
begin
  var Texts: TArray<string>:= nil;
  for var P: Cardinal in pPids do
  begin
    Texts:= Texts + [IntToStr(P)];
  end;
  Result:= string.Join(',', Texts);
end;

procedure SkipAll(pRec: TC4Rec; const pIds: array of string; const pWhy: string);
begin
  for var Id: string in pIds do
  begin
    pRec.Add(Id, True, 'SKIP: ' + pWhy);
  end;
end;

end.
