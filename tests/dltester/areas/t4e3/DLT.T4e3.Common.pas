unit DLT.T4e3.Common;

/// <summary>Shared helpers of the area t4e3 twins (DTEST4E slice 3): build a repo test exe through the dcc gate, run it with the
/// runners' log-file capture, run the engine, record the runner's checks in order.</summary>
/// <remarks>Every compiler call goes through DLT.T4e.Dcc (TT4eDcc.RunRepoBat); nothing here starts a compiler itself. Engine calls use
/// TDLPaths.EngineExe (the private engine of the lane), always with --db / --repo on scratch files.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T4e.Dcc;  // dl:ok uses-global-census@7525 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair

type
  /// <summary>Records the checks of one runner in order; a fatal red step records every later check as "not reached".</summary>
  TT4e3Seq = class
  strict private
    FRec: TC4Rec;
    FIds: TArray<string>;
    FIdx: Integer;
    FStopped: Boolean;
  public
    /// <summary>Starts a sequence.</summary>
    /// <param name="pRec">Recorder; not owned.</param>
    /// <param name="pIds">The check ids in runner order.</param>
    constructor Create(pRec: TC4Rec; const pIds: array of string);
    /// <summary>Records every check that was never reached.</summary>
    destructor Destroy; override;
    /// <summary>Records the next check.</summary>
    /// <param name="pOk">Verdict.</param>
    /// <param name="pDetail">Text shown when red.</param>
    /// <param name="pFatal">True when a red verdict stops the runner (its "exit 1").</param>
    /// <returns>pOk (False when the sequence was already stopped).</returns>
    function Add(pOk: Boolean; const pDetail: string = ''; pFatal: Boolean = False): Boolean;  // dl:ok default-parameter@71f5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the default is the runner common case
    /// <summary>True after a fatal red step.</summary>
    property Stopped: Boolean read FStopped;
  end;

  /// <summary>Helpers shared by the t4e3 twins.</summary>
  TT4e3 = class  // dl:ok high-response@3bc5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: static helper/fixture classes call many engine entry points by design
  public
    /// <summary>Case-insensitive regex match (PowerShell -match).</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Regex.</param>
    /// <returns>True on a match.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>The text split into lines.</summary>
    /// <param name="pText">Text.</param>
    /// <returns>Lines.</returns>
    class function Lines(const pText: string): TArray<string>;
    /// <summary>The last line that matches a regex.</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Regex.</param>
    /// <returns>The line or ''.</returns>
    class function LastLine(const pText, pPattern: string): string;
    /// <summary>Number of lines that match a regex.</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Regex.</param>
    /// <returns>The count.</returns>
    class function CountLines(const pText, pPattern: string): Integer;
    /// <summary>Records the build step of a repo bat (gated); an exe newer than bat and sources is reused.</summary>
    /// <param name="pSeq">Sequence (records one check).</param>
    /// <param name="pBatRel">Repo-relative bat.</param>
    /// <param name="pArgs">Bat arguments (e.g. the out folder).</param>
    /// <param name="pErrRx">The runner's build-error regex.</param>
    /// <param name="pFreshExe">Absolute repo exe to reuse when fresh, or ''.</param>
    /// <returns>True when the build is good.</returns>
    class function Build(pSeq: TT4e3Seq; const pBatRel: string; const pArgs: array of string; const pErrRx, pFreshExe: string): Boolean;
    /// <summary>Records the build step of a repo bat (gated) without stopping the sequence on a red build (a runner that goes on).</summary>
    /// <param name="pSeq">Sequence (records one check).</param>
    /// <param name="pBatRel">Repo-relative bat.</param>
    /// <param name="pArgs">Bat arguments.</param>
    /// <param name="pErrRx">The runner's build-error regex.</param>
    /// <returns>True when the build is good.</returns>
    class function BuildSoft(pSeq: TT4e3Seq; const pBatRel: string; const pArgs: array of string; const pErrRx: string): Boolean;
    /// <summary>Compiles one program with dcc32 or dcc64 in a scratch folder under the gate (the runners' wrapper bat: -B, dcu\ and the exe in the folder).</summary>
    /// <param name="pBits">32 or 64.</param>
    /// <param name="pDir">Folder holding the program; bat, dcu\ and the exe go here.</param>
    /// <param name="pDpr">Program file name relative to pDir.</param>
    /// <param name="pSwitches">Extra switches, written as is.</param>
    /// <returns>Exit code and output; the output ends with BUILD_EXITCODE=n.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    class function Dcc(pBits: Integer; const pDir, pDpr, pSwitches: string): TDLProcResult;    /// <summary>Writes a text file as UTF-8 without a BOM (the runners' [IO.File]::WriteAllText default).</summary>
    /// <param name="pFile">File.</param>
    /// <param name="pText">Text.</param>
    class procedure WriteUtf8(const pFile, pText: string);
    /// <summary>Copies a folder tree (the runners' CopyTree), creating the destination and its parents.</summary>
    /// <param name="pFrom">Source folder.</param>
    /// <param name="pTo">Destination folder.</param>
    class procedure CopyTree(const pFrom, pTo: string);
    /// <summary>Case-sensitive regex match (the .NET [regex]::IsMatch of the runners).</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Regex.</param>
    /// <returns>True on a match.</returns>
    class function Cs(const pText, pPattern: string): Boolean;
    /// <summary>Records "the exe exists" without stopping the sequence.</summary>
    /// <param name="pSeq">Sequence.</param>
    /// <param name="pExe">Absolute exe.</param>
    /// <param name="pLabel">Failure text.</param>
    /// <returns>True when it exists.</returns>
    class function ExeSoft(pSeq: TT4e3Seq; const pExe, pLabel: string): Boolean;
    /// <summary>Records "the exe exists".</summary>
    /// <param name="pSeq">Sequence.</param>
    /// <param name="pExe">Absolute exe.</param>
    /// <returns>True when it exists.</returns>
    class function ExeThere(pSeq: TT4e3Seq; const pExe: string): Boolean;
    /// <summary>Runs an exe the way the runners do (&amp; $bin *&gt; $log): one merged log file, UTF-8 else ANSI.</summary>
    /// <param name="pExe">Exe.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pWork">Scratch folder for the log.</param>
    /// <returns>Exit code and merged text in StdOut.</returns>
    class function RunExe(const pExe: string; const pArgs: array of string; const pWork: string): TDLProcResult;
    /// <summary>Runs the engine of the lane (TDLPaths.EngineExe) with merged output.</summary>
    /// <param name="pArgs">Arguments (always with --db / --repo on scratch files).</param>
    /// <param name="pWork">Working folder.</param>
    /// <returns>Exit code and merged text in StdOut.</returns>
    class function Eng(const pArgs: array of string; const pWork: string): TDLProcResult;
    /// <summary>Records SKIP policy, summary line and exit 0 + fail=0 of a test exe run (three checks).</summary>
    /// <param name="pSeq">Sequence.</param>
    /// <param name="pRun">The run.</param>
    /// <param name="pSkip">SKIP policy.</param>
    /// <param name="pAllowRx">Allowed SKIP regex for skAllowRx.</param>
    /// <param name="pEmbed">True when an embedded Firebird exists (skFbLive).</param>
    /// <param name="pSumRx">Summary line regex.</param>
    /// <returns>The summary line ('' when none).</returns>
    class function Verdict(pSeq: TT4e3Seq; const pRun: TDLProcResult; pSkip: TT4eSkip; const pAllowRx: string; pEmbed: Boolean;
      const pSumRx: string): string;
    /// <summary>Copies DLLs the test exe loads next to it (the runners copy sqlite3 + tree-sitter from third_party\dll-win64).</summary>
    /// <param name="pExe">Absolute exe.</param>
    class procedure CopyEngineDlls(const pExe: string);
    /// <summary>Sets (or, with an empty value, removes) an environment variable of this process; children inherit it.</summary>
    /// <param name="pName">Variable name.</param>
    /// <param name="pValue">New value,  removes it.</param>
    class procedure Env(const pName, pValue: string);
    /// <summary>MD5 of a file (the runners Get-FileHash).</summary>
    /// <param name="pFile">File.</param>
    /// <returns>The hash text.</returns>
    class function HashOf(const pFile: string): string;
    /// <summary>Parses the JSON object of an engine output (the first object, or the first element of a top-level array).</summary>
    /// <param name="pText">Engine output.</param>
    /// <returns>The object, owned by the caller; nil when there is none.</returns>
    class function JsonObj(const pText: string): TJSONObject;
    /// <summary>The value at a path of a JSON object (e.g. lookups[0].resolution.status).</summary>
    /// <param name="pObj">Object (may be nil).</param>
    /// <param name="pPath">Path.</param>
    /// <returns>The value text,  when absent.</returns>
    class function JsonStr(pObj: TJSONObject; const pPath: string): string;
    /// <summary>Makes a scratch Firebird 4 database with the embedded engine (port of FirebirdScratch.ps1).</summary>
    /// <param name="pWork">Scratch folder.</param>
    /// <param name="pEmbed">Receives the embedded folder, '' when no Firebird 4.</param>
    /// <returns>The connection string, or '' when no Firebird 4 is installed.</returns>
    /// <exception cref="Exception">The database was not created.</exception>
    class function FbScratch(const pWork: string; out pEmbed: string): string;
  end;

implementation

uses
  Winapi.Windows,
  System.Hash,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  LOG_TAIL = 1500;

{ TT4e3Seq }

constructor TT4e3Seq.Create(pRec: TC4Rec; const pIds: array of string);
begin
  inherited Create;
  FRec:= pRec;
  SetLength(FIds, Length(pIds));
  for var I: Integer:= 0 to High(pIds) do
    FIds[I]:= pIds[I];
end;

destructor TT4e3Seq.Destroy;
begin
  while FIdx <= High(FIds) do
  begin
    FRec.Add(FIds[FIdx], False, 'not reached: an earlier check failed');
    Inc(FIdx);
  end;
  inherited;
end;

function TT4e3Seq.Add(pOk: Boolean; const pDetail: string; pFatal: Boolean): Boolean;  // dl:ok boolean-flag-parameter@c9f7 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  Result:= False;
  if FStopped or (FIdx > High(FIds)) then
    Exit;
  FRec.Add(FIds[FIdx], pOk, pDetail);
  Inc(FIdx);
  Result:= pOk;
  if (not pOk) and pFatal then
    FStopped:= True;
end;

{ TT4e3 }

class function TT4e3.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4e3.Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

class function TT4e3.LastLine(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in Lines(pText) do
    if TRegEx.IsMatch(L, pPattern) then
      Result:= L;
end;

class function TT4e3.CountLines(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in Lines(pText) do
    if TRegEx.IsMatch(L, pPattern) then
      Inc(Result);
end;

class function TT4e3.Build(pSeq: TT4e3Seq; const pBatRel: string; const pArgs: array of string; const pErrRx, pFreshExe: string): Boolean;  // dl:ok data-clump@daaa, duplicate-code@daaa -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the same argument group is the runner command line, repeated per scenario; REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Bat: string:= TDLPaths.Repo(pBatRel);
  if not TFile.Exists(Bat) then
    Exit(pSeq.Add(False, 'build script missing: ' + Bat, True));
  if (pFreshExe <> '') and TT4eDcc.Fresh(pFreshExe, Bat, [TDLPaths.Repo('src'), TPath.GetDirectoryName(pFreshExe)]) then
    Exit(pSeq.Add(True, 'reused: the exe is newer than its bat and every source'));
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(Bat, pArgs);
  var Ok: Boolean:= TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], pErrRx);
  Result:= pSeq.Add(Ok, 'the build did not succeed: ' + Copy(B.Both, Length(B.Both) - LOG_TAIL, LOG_TAIL), True);
end;

class function TT4e3.BuildSoft(pSeq: TT4e3Seq; const pBatRel: string; const pArgs: array of string; const pErrRx: string): Boolean;
begin
  var Bat: string:= TDLPaths.Repo(pBatRel);
  if not TFile.Exists(Bat) then
    Exit(pSeq.Add(False, 'build script missing: ' + Bat));
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(Bat, pArgs);
  var Ok: Boolean:= TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], pErrRx);
  Result:= pSeq.Add(Ok, 'the build did not succeed: ' + Copy(B.Both, Length(B.Both) - LOG_TAIL, LOG_TAIL));
end;

class function TT4e3.Dcc(pBits: Integer; const pDir, pDpr, pSwitches: string): TDLProcResult;
begin
  var Bat: string:= TPath.Combine(pDir, 't4e3_dcc.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + T4E_RSVARS + '"'#13#10'cd /D "' + pDir + '"'#13#10'if not exist dcu mkdir dcu'#13#10 +
    'dcc' + IntToStr(pBits) + ' -B -NUdcu -E. ' + pSwitches + ' ' + pDpr + #13#10'echo BUILD_EXITCODE=%errorlevel%'#13#10, TEncoding.ASCII);
  Result:= TT4eDcc.GatedRun('cmd.exe', ['/c', Bat], pDir);
end;
class procedure TT4e3.WriteUtf8(const pFile, pText: string);
begin
  var Enc: TUTF8Encoding:= TUTF8Encoding.Create(False);
  try
    TFile.WriteAllText(pFile, pText, Enc);
  finally
    Enc.Free;
  end;
end;
class procedure TT4e3.CopyTree(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
    TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  for var D: string in TDirectory.GetDirectories(pFrom) do
    CopyTree(D, TPath.Combine(pTo, TPath.GetFileName(D)));
end;

class function TT4e3.Cs(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TT4e3.ExeSoft(pSeq: TT4e3Seq; const pExe, pLabel: string): Boolean;
begin
  Result:= pSeq.Add(TFile.Exists(pExe), pLabel);
end;
class function TT4e3.ExeThere(pSeq: TT4e3Seq; const pExe: string): Boolean;
begin
  Result:= pSeq.Add(TFile.Exists(pExe), 'test exe not found: ' + pExe, True);
end;

class function TT4e3.RunExe(const pExe: string; const pArgs: array of string; const pWork: string): TDLProcResult;  // dl:ok duplicate-code@bfec -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Log: string:= TPath.Combine(pWork, 't4e3_run.log');
  var Bat: string:= TPath.Combine(pWork, 't4e3_run.bat');
  var Cmd: string:= TDLProcess.QuoteArg(pExe);
  for var A: string in pArgs do
    Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
  TFile.WriteAllText(Bat, '@echo off'#13#10 + Cmd + ' > "' + Log + '" 2>&1'#13#10'exit /b %ERRORLEVEL%'#13#10, TEncoding.ASCII);
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], pWork);
  var Bytes: TBytes:= [];
  if TFile.Exists(Log) then
    Bytes:= TFile.ReadAllBytes(Log);
  try
    Result.StdOut:= TEncoding.UTF8.GetString(Bytes);
  except // dl:ok try-except-swallowed@033d -- REVIEWED 2026-12-06 DTEST4E: not swallowed, the handler decodes the same bytes as ANSI (non-UTF-8 test output)
    on EEncodingError do
      Result.StdOut:= TEncoding.ANSI.GetString(Bytes);
  end;
  Result.StdErr:= '';
  TFile.Delete(Log);
  TFile.Delete(Bat);
end;

class function TT4e3.Eng(const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise Exception.Create('no engine: set DLTESTER_ENGINE_EXE or build src\cli\Win64\Debug\drag-lint.exe');  // dl:ok raise-bare-exception@25aa -- REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass
  Result:= TDLProcess.Run(Exe, pArgs, pWork);
  Result.StdOut:= Result.Both;
  Result.StdErr:= '';
end;

class function TT4e3.Verdict(pSeq: TT4e3Seq; const pRun: TDLProcResult; pSkip: TT4eSkip; const pAllowRx: string; pEmbed: Boolean;  // dl:ok duplicate-code@95bb -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  const pSumRx: string): string;
begin
  var Skips: TArray<string>:= [];
  for var L: string in Lines(pRun.StdOut) do
    if L.StartsWith('SKIP') then
      Skips:= Skips + [L];
  var SkipOk: Boolean:= True;
  case pSkip of
    skNone:
      SkipOk:= Length(Skips) = 0;
    skFbLive:
      SkipOk:= not (((Length(Skips) > 0) and pEmbed) or (Length(Skips) > 1));
    skAllowRx:
      for var S: string in Skips do
        if not TRegEx.IsMatch(S, pAllowRx) then
          SkipOk:= False;
    skIgnore:
      SkipOk:= True;
  end;
  pSeq.Add(SkipOk, Format('%d SKIP line(s): %s', [Length(Skips), string.Join(' | ', Skips)]), True);
  Result:= LastLine(pRun.StdOut, pSumRx);
  pSeq.Add(Result <> '', 'no summary line (the runner crashed); exit=' + IntToStr(pRun.ExitCode), True);
  pSeq.Add((pRun.ExitCode = 0) and TRegEx.IsMatch(Result, 'fail=0\b'), Format('exit=%d summary=[%s]', [pRun.ExitCode, Result]), True);
end;

class procedure TT4e3.CopyEngineDlls(const pExe: string);  // dl:ok duplicate-code@ffa2 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Dirs: TArray<string>:= [TDLPaths.Repo('third_party\dll-win64'), 'C:\Projects\Delphi-RAG-lint\third_party\dll-win64']; // dl:ok hardcoded-absolute-path@19dd -- REVIEWED 2026-12-06 DTEST4E: the runners' own fallback for a lane tree without staged DLLs (read-only source)
  for var D: string in Dirs do
    if TFile.Exists(TPath.Combine(D, 'sqlite3.dll')) then
    begin
      for var N: string in ['sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll'] do
        TFile.Copy(TPath.Combine(D, N), TPath.Combine(TPath.GetDirectoryName(pExe), N), True);
      Exit;
    end;
end;

class procedure TT4e3.Env(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

class function TT4e3.HashOf(const pFile: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pFile);
end;

class function TT4e3.JsonObj(const pText: string): TJSONObject;  // dl:ok duplicate-code@4351 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= nil;
  var P: Integer:= 0;
  for var I: Integer:= 1 to Length(pText) do
    if (pText[I] = '{') or (pText[I] = '[') then
    begin
      P:= I;
      Break;
    end;
  if P = 0 then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Copy(pText, P, MaxInt));
  if V is TJSONObject then
    Exit(TJSONObject(V));
  try
    if (V is TJSONArray) and (TJSONArray(V).Count > 0) and (TJSONArray(V).Items[0] is TJSONObject) then
      Result:= TJSONObject(TJSONArray(V).Items[0].Clone);
  finally
    V.Free;
  end;
end;

class function TT4e3.JsonStr(pObj: TJSONObject; const pPath: string): string;
begin
  Result:= '';
  if pObj = nil then
    Exit;
  var V: TJSONValue:= pObj.FindValue(pPath);
  if V <> nil then
    Result:= V.Value;
end;

class function TT4e3.FbScratch(const pWork: string; out pEmbed: string): string;  // dl:ok duplicate-code@f6a0 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= '';
  pEmbed:= TT4eDcc.FirebirdEmbed(TPath.Combine(pWork, 'fbembed'));
  if pEmbed = '' then
    Exit;
  var Db: string:= TPath.Combine(pWork, 'scratch.fdb');
  var Sql: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\fieldrepo\fbscratch\schema.sql')).Replace('@DB@', Db);
  var SqlFile: string:= TPath.Combine(pWork, 'scratch-schema.sql');
  TFile.WriteAllText(SqlFile, Sql, TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(pEmbed, 'isql.exe'), ['-q', '-i', SqlFile], pWork);
  if not TFile.Exists(Db) then
    raise Exception.Create('scratch Firebird database was not created: ' + R.Both);  // dl:ok raise-bare-exception@d1ee -- REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass
  Result:= Format('Database=%s;User_Name=SYSDBA;Password=masterkey;DriverID=FB;VendorLib=%s\fbclient.dll', [Db, pEmbed]);  // dl:ok hardcoded-connection-string@cf7c -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text for the engine under test, never opened as a connection
end;

end.
