unit DLT.T4ds2.LayoutKit;

/// <summary>Shared harness of the two installed-layout-v2 twins (run_installed_layout_v2_guard.ps1, run_installed_layout_v2_phase2_guard.ps1): every engine run sees a FAKE APPDATA and LOCALAPPDATA under the fixture scratch folder, an engine COPY and a scratch CWD; the environment switches (DRAGLINT_LAYOUT, DRAGLINT_MANIFEST, DLGUARD_OUT, DLGUARD_UNSET) are set for one call and cleared after it.</summary>
/// <remarks>The process environment of the DLTester is changed while a TLay lives (APPDATA, LOCALAPPDATA, the switches) and every original value is restored by Destroy, so create it in a try/finally (or free it in TearDown). The runners' Assert-Scratch refusal is re-proved by ScratchOk. Category t4ds2.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common;

const
  VAR_COUNT = 6;

type
  /// <summary>A manifest plan: the `index --all --dry-run --json` sections.</summary>
  TPlan = record
    /// <summary>Section names in plan order.</summary>
    Names: TArray<string>;
    /// <summary>Section DB paths in plan order.</summary>
    Dbs: TArray<string>;
    /// <summary>'name=db' pairs joined with '|' ('' when the output is not a plan).</summary>
    Key: string;
    /// <summary>stdout followed by stderr.</summary>
    Raw: string;
  end;

  /// <summary>The fake-profile harness.</summary>
  TLay = class  // dl:ok high-response@a1cc -- REVIEWED 2026-12-06 DTEST4D: the fake-profile harness of the two layout twins: one engine run, one plan read and the real-location stamps per scenario; splitting it would scatter the environment save/restore
  strict private
    FLocal: string;
    FCwd: string;
    FSaved: array[0..VAR_COUNT - 1] of string;
  public
    /// <summary>Saves the environment and makes the fake LOCALAPPDATA and the scratch CWD under pFx.</summary>
    /// <param name="pFx">The fixture scratch folder.</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>Restores APPDATA, LOCALAPPDATA and the switches to their values at Create.</summary>
    destructor Destroy; override;
    /// <summary>The fake LOCALAPPDATA folder.</summary>
    property Local: string read FLocal;
    /// <summary>The scratch working folder of every engine run.</summary>
    property Cwd: string read FCwd;
    /// <summary>Runs an engine copy with APPDATA = pRoam, the fake LOCALAPPDATA and the given variables ('NAME=value' items).</summary>
    /// <param name="pCopy">The engine copy's exe.</param>
    /// <param name="pRoam">The fake APPDATA folder.</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pVars">Environment variables for this call; the switches not named are cleared.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    function Run(const pCopy, pRoam: string; const pArgs: array of string; const pVars: array of string): TDLProcResult;
    /// <summary>The runners' Get-Plan / Get-PlanSections.</summary>
    /// <param name="pCopy">The engine copy's exe.</param>
    /// <param name="pRoam">The fake APPDATA folder.</param>
    /// <param name="pVars">Environment variables for this call.</param>
    /// <returns>The plan.</returns>
    function Plan(const pCopy, pRoam: string; const pVars: array of string): TPlan; overload;
    /// <summary>The same plan with extra engine arguments (e.g. --manifest).</summary>
    /// <param name="pCopy">The engine copy's exe.</param>
    /// <param name="pRoam">The fake APPDATA folder.</param>
    /// <param name="pVars">Environment variables for this call.</param>
    /// <param name="pExtra">Arguments appended after index --all --dry-run --json.</param>
    /// <returns>The plan.</returns>
    function Plan(const pCopy, pRoam: string; const pVars, pExtra: array of string): TPlan; overload;
    /// <summary>The runners' Get-Json: stdout parsed as one JSON value.</summary>
    /// <param name="pR">The run result.</param>
    /// <returns>The value (nil when not JSON); the caller frees it.</returns>
    class function JsonOf(const pR: TDLProcResult): TJSONValue;
    /// <summary>The runners' Test-Under: the path starts with the folder plus a backslash (case-insensitive).</summary>
    /// <param name="pPath">The path.</param>
    /// <param name="pDir">The folder.</param>
    /// <returns>True when below the folder.</returns>
    class function Under(const pPath, pDir: string): Boolean;
    /// <summary>The runners' Get-Tree: every item below a folder with its size, joined with '|' ('absent' when there is no folder).</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>The listing.</returns>
    class function Tree(const pDir: string): string;
    /// <summary>The runners' Get-Stamp: length/last-write ticks of a file, 'absent' when missing.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The stamp.</returns>
    class function Stamp(const pPath: string): string;
    /// <summary>The runners' Assert-Scratch: false when the path is inside the real profile folders (outside the DLTester work root) or not below that work root (TDLWorkDir.Root, the DLTester scratch root).</summary>
    /// <param name="pPath">The path to judge.</param>
    /// <returns>True when acceptable as scratch.</returns>
    class function ScratchOk(const pPath: string): Boolean;
    /// <summary>The number of lines of a log that contain pMark; 0 without the file. Other engines may write to the log meanwhile.</summary>
    /// <param name="pPath">The log.</param>
    /// <param name="pMark">The text that only the runs of one test write.</param>
    /// <returns>The count.</returns>
    class function MarkedLines(const pPath, pMark: string): Integer;
    /// <summary>The real-location fingerprint: the stamps (length/last write) of the real APPDATA manifest and the engine folder's manifest, and how many lines of the real fatal log and the engine folder's fatal log carry pMark, joined with '|'. Lines of other engines and tests do not count. Read-only.</summary>
    /// <param name="pExeDir">The folder of the lane engine.</param>
    /// <param name="pMark">The text that only the runs of this test write.</param>
    /// <returns>The joined stamps.</returns>
    function Fingerprint(const pExeDir, pMark: string): string;
    /// <summary>The runners' S1 / S2 checks: the work folder is accepted as scratch, and the real APPDATA is refused (positive control).</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pWork">The fixture work folder.</param>
    /// <param name="pId1">Id of the S1 check.</param>
    /// <param name="pId2">Id of the S2 check.</param>
    procedure ScratchChecks(pRec: TC4Rec; const pWork, pId1, pId2: string);
    /// <summary>The real APPDATA of the process at Create (before any fake was set).</summary>
    /// <returns>The folder.</returns>
    function RealAppData: string;
    /// <summary>The real LOCALAPPDATA of the process at Create.</summary>
    /// <returns>The folder.</returns>
    function RealLocal: string;
    /// <summary>Puts APPDATA and LOCALAPPDATA back to the real values now (the runners' R1 step), before the destructor.</summary>
    procedure RestoreProfile;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.Classes,
  Winapi.Windows,
  DLT.WorkDir,
  DLT.T4ds2.Common;

const
  VAR_NAMES: array[0..VAR_COUNT - 1] of string = ('APPDATA', 'LOCALAPPDATA', 'DRAGLINT_LAYOUT', 'DRAGLINT_MANIFEST', 'DLGUARD_OUT', 'DLGUARD_UNSET');

procedure SetVar(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

constructor TLay.Create(pFx: TC4Fx);
begin
  inherited Create;
  for var I: Integer:= 0 to VAR_COUNT - 1 do
    FSaved[I]:= GetEnvironmentVariable(VAR_NAMES[I]);
  FLocal:= pFx.P('fake-localappdata');
  FCwd:= pFx.P('cwd');
  TDirectory.CreateDirectory(FLocal);
  TDirectory.CreateDirectory(FCwd);
end;

destructor TLay.Destroy;
begin
  for var I: Integer:= 0 to VAR_COUNT - 1 do
    SetVar(VAR_NAMES[I], FSaved[I]);
  inherited Destroy;
end;

function TLay.Run(const pCopy, pRoam: string; const pArgs: array of string; const pVars: array of string): TDLProcResult;
begin
  SetVar('APPDATA', pRoam);
  SetVar('LOCALAPPDATA', FLocal);
  for var I: Integer:= 2 to VAR_COUNT - 1 do
    SetVar(VAR_NAMES[I], '');
  for var V: string in pVars do
    SetVar(V.Substring(0, V.IndexOf('=')), V.Substring(V.IndexOf('=') + 1));
  try
    Result:= TDLProcess.Run(pCopy, pArgs, FCwd, 180000);  // dl:ok large-magic-number@73dc, magic-literal@73dc -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  finally
    for var I: Integer:= 2 to VAR_COUNT - 1 do
      SetVar(VAR_NAMES[I], '');
  end;
end;

function TLay.Plan(const pCopy, pRoam: string; const pVars: array of string): TPlan;
begin
  Result:= Plan(pCopy, pRoam, pVars, []);
end;

function TLay.Plan(const pCopy, pRoam: string; const pVars, pExtra: array of string): TPlan;
begin
  Result:= Default(TPlan);
  var A: TArray<string>:= ['index', '--all', '--dry-run', '--json'];
  for var E: string in pExtra do
    A:= A + [E];
  var R: TDLProcResult:= Run(pCopy, pRoam, A, pVars);
  Result.Raw:= R.StdOut + R.StdErr;
  var J: TJSONValue:= JsonOf(R);
  try
    var Sec: TJSONValue:= (if J <> nil then J.FindValue('sections') else nil);
    if Sec is TJSONArray then
      for var S: TJSONValue in TJSONArray(Sec) do
      begin
        Result.Names:= Result.Names + [TT4s2.Fld(S, 'name')];
        Result.Dbs:= Result.Dbs + [TT4s2.Fld(S, 'db')];
        Result.Key:= Result.Key + (if Result.Key = '' then '' else '|') + TT4s2.Fld(S, 'name') + '=' + TT4s2.Fld(S, 'db');
      end;
  finally
    J.Free;
  end;
end;

class function TLay.JsonOf(const pR: TDLProcResult): TJSONValue;
begin
  Result:= nil;
  var B: Integer:= pR.StdOut.IndexOfAny(['[', '{']);
  if B >= 0 then
    Result:= TJSONObject.ParseJSONValue(pR.StdOut.Substring(B));
end;

class function TLay.Under(const pPath, pDir: string): Boolean;
begin
  Result:= (pPath <> '') and StartsText(ExcludeTrailingPathDelimiter(pDir) + '\', pPath);
end;

class function TLay.Tree(const pDir: string): string;
begin
  if not TDirectory.Exists(pDir) then
    Exit('absent');
  Result:= '';
  for var P: string in TDirectory.GetDirectories(pDir, '*', TSearchOption.soAllDirectories) do
    Result:= Result + (if Result = '' then '' else '|') + P + '/d';
  for var P: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    Result:= Result + (if Result = '' then '' else '|') + P + '/' + IntToStr(TFile.GetSize(P));
end;

class function TLay.Stamp(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then
    Exit('absent');
  Result:= IntToStr(TFile.GetSize(pPath)) + '/' + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(pPath));
end;

class function TLay.ScratchOk(const pPath: string): Boolean;
begin
  var Full: string:= IncludeTrailingPathDelimiter(ExpandFileName(pPath));
  var Root: string:= IncludeTrailingPathDelimiter(ExpandFileName(TDLWorkDir.Root));
  for var Real: string in [GetEnvironmentVariable('APPDATA'), GetEnvironmentVariable('LOCALAPPDATA')] do
    if (Real <> '') and StartsText(IncludeTrailingPathDelimiter(Real), Full) and not StartsText(Root, Full) then
      Exit(False);
  Result:= StartsText(Root, Full) and (Full.Length > Root.Length);
end;
class function TLay.MarkedLines(const pPath, pMark: string): Integer;
begin
  Result:= 0;
  if not TFile.Exists(pPath) then Exit;
  var Log: TStreamReader:= TStreamReader.Create(TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone));
  try
    Log.OwnStream;
    while not Log.EndOfStream do
      if ContainsText(Log.ReadLine, pMark) then Inc(Result);
  finally
    Log.Free;
  end;
end;

function TLay.Fingerprint(const pExeDir, pMark: string): string;
begin
  Result:= '';
  for var P: string in [TPath.Combine(RealAppData, 'drag-lint\drag-lint.json'), TPath.Combine(pExeDir, 'drag-lint.json')] do
    Result:= Result + Stamp(P) + '|';
  for var P: string in [TPath.Combine(RealLocal, 'drag-lint\logs\drag-lint-fatal.log'), TPath.Combine(pExeDir, 'drag-lint-fatal.log')] do
    Result:= Result + MarkedLines(P, pMark).ToString + '|';
end;

procedure TLay.ScratchChecks(pRec: TC4Rec; const pWork, pId1, pId2: string);
begin
  pRec.Add(pId1, ScratchOk(pWork), pWork);
  pRec.Add(pId2, not ScratchOk(TPath.Combine(RealAppData, 'drag-lint')), '');
end;
function TLay.RealAppData: string;
begin
  Result:= FSaved[0];
end;

function TLay.RealLocal: string;
begin
  Result:= FSaved[1];
end;

procedure TLay.RestoreProfile;
begin
  SetVar('APPDATA', FSaved[0]);
  SetVar('LOCALAPPDATA', FSaved[1]);
end;

end.
