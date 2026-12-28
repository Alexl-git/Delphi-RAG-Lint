unit DLT.T4as3.Common;

/// <summary>Shared helpers of the t4as3 twins (DTEST4A slice 3, 1.68): environment-seam runs, text-output lint parsing and a live engine run that can be watched and killed. The spawned-engine helpers themselves (TT4) come from DLT.T4as1.Common.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLTESTER_ENGINE_EXE), as in the runners. Scratch folders come from TC4Fx and are deleted at the end of the fixture.</remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers shared by the t4as3 twins.</summary>
  TT43 = class
  public
    /// <summary>The repo rules folder (the runners' -RulesDir default).</summary>
    /// <returns>The full path.</returns>
    class function Rules: string;
    /// <summary>Spawns the engine with environment variables set for this call only (the runners' $psi.EnvironmentVariables seams).</summary>
    /// <param name="pFx">The scratch folder (cwd of the child).</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pEnv">NAME=VALUE pairs, set before and cleared after the run.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    class function GoEnv(pFx: TC4Fx; const pArgs: array of string; const pEnv: array of string): TDLProcResult;
    /// <summary>Spawns `lint` in text mode and returns stdout followed by stderr (the runners' 2&gt;&amp;1 merge).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The lint arguments including the file.</param>
    /// <returns>The merged output.</returns>
    class function LintText(pFx: TC4Fx; const pArgs: array of string): string;
    /// <summary>Start lines of the text-mode findings of one rule (`file:line:col [sev] rule: ...`).</summary>
    /// <param name="pText">The lint output.</param>
    /// <param name="pRule">The rule id.</param>
    /// <returns>The lines in output order.</returns>
    class function LinesOfRule(const pText, pRule: string): TArray<Integer>;
    /// <summary>The full text-mode finding line of a rule on a line number.</summary>
    /// <param name="pText">The lint output.</param>
    /// <param name="pRule">The rule id.</param>
    /// <param name="pLine">The 1-based line.</param>
    /// <returns>The finding line; empty when absent.</returns>
    class function FindingLine(const pText, pRule: string; pLine: Integer): string;
    /// <summary>Number of regular-expression matches in a text.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern (.NET-style, as the runners use).</param>
    /// <returns>The match count.</returns>
    class function Cnt(const pText, pPattern: string): Integer;
    /// <summary>Whether a regular expression matches anywhere in a text.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True on a match.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Whether an integer list holds a value.</summary>
    /// <param name="pList">The list.</param>
    /// <param name="pValue">The value.</param>
    /// <returns>True when present.</returns>
    class function InList(const pList: TArray<Integer>; pValue: Integer): Boolean;
    /// <summary>Text of a 'a,b,c' line list for a check detail.</summary>
    /// <param name="pList">The list.</param>
    /// <returns>The joined text.</returns>
    class function Show(const pList: TArray<Integer>): string;
    /// <summary>Spawns `sql --json --limit 1000000` and returns the positional rows as text cells (JSON null becomes an empty cell).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The rows; empty when the output is not JSON.</returns>
    class function SqlAll(pFx: TC4Fx; const pDb, pQuery: string): TArray<TArray<string>>;
    /// <summary>1-based line of the first line of a text holding a needle; -1 when absent.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pNeedle">The needle.</param>
    /// <returns>The line or -1.</returns>
    class function LineOf(const pText, pNeedle: string): Integer;
  end;

  /// <summary>An engine process started with stdout+stderr redirected into a log file, watched for a pattern and killed on demand (the runners' Index-AndKill).</summary>
  /// <remarks>The child runs in a Job Object (kill on close): a kill ends the whole process tree. Destroy kills a process still running, so a failed test never leaves a child behind.</remarks>
  TT43Live = class
  strict private
    FProc: THandle;
    FJob: THandle;
    FLog: string;
  public
    /// <summary>Starts the child; environment pairs are set for the CreateProcess call only.</summary>
    /// <param name="pExe">The executable.</param>
    /// <param name="pArgs">The arguments.</param>
    /// <param name="pCwd">The working folder.</param>
    /// <param name="pLog">The log file receiving stdout and stderr.</param>
    /// <param name="pEnv">NAME=VALUE pairs.</param>
    /// <exception cref="EOSError">CreateProcess failed.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pCwd, pLog: string; const pEnv: array of string);
    /// <summary>Kills a child still running.</summary>
    destructor Destroy; override;
    /// <summary>Whether the child is still running.</summary>
    /// <returns>True while alive.</returns>
    function Alive: Boolean;
    /// <summary>The log text so far (read with sharing, the child keeps writing).</summary>
    /// <returns>The text.</returns>
    function LogText: string;
    /// <summary>Waits until the log holds a pattern N times, the child ends, or the timeout passes.</summary>
    /// <param name="pPattern">The regular expression.</param>
    /// <param name="pTimes">The wanted match count.</param>
    /// <param name="pTimeoutMs">The wait limit.</param>
    /// <returns>True when the pattern count was reached.</returns>
    function WaitFor(const pPattern: string; pTimes: Integer; pTimeoutMs: Cardinal): Boolean;
    /// <summary>Kills the child and waits for it.</summary>
    /// <returns>True when the child was still alive at the kill.</returns>
    function KillIfAlive: Boolean;
    /// <summary>The process id of the child (for engine listings such as `shutdown --dry-run`).</summary>
    /// <returns>The pid.</returns>
    function Pid: Cardinal;
    /// <summary>Whether the child has ended; it is left alone when not.</summary>
    /// <param name="pWaitMs">How long to wait for it.</param>
    /// <returns>True when it has ended.</returns>
    function Ended(pWaitMs: Cardinal): Boolean;
    /// <summary>Waits for the child to end on its own.</summary>
    /// <param name="pTimeoutMs">The wait limit.</param>
    /// <returns>The exit code, or -1 when the child is still running at the limit (it is then killed).</returns>
    function WaitExit(pTimeoutMs: Cardinal): Integer;
  end;

implementation

uses
  System.RegularExpressions,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4as1.Common;

const
  POLL_MS = 20;
  KILL_WAIT_MS = 15000;

class function TT43.Rules: string;
begin
  Result:= TDLPaths.Repo('rules');
end;

class function TT43.GoEnv(pFx: TC4Fx; const pArgs: array of string; const pEnv: array of string): TDLProcResult;
begin
  for var E: string in pEnv do
    SetEnvironmentVariable(PChar(Copy(E, 1, Pos('=', E) - 1)), PChar(Copy(E, Pos('=', E) + 1, MaxInt)));
  try
    Result:= TT4.Go(pFx, pArgs);
  finally
    for var E: string in pEnv do
      SetEnvironmentVariable(PChar(Copy(E, 1, Pos('=', E) - 1)), nil);
  end;
end;

class function TT43.LintText(pFx: TC4Fx; const pArgs: array of string): string;
begin
  var A: TArray<string>:= ['lint'];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TT4.Go(pFx, A).Both;
end;

class function TT43.LinesOfRule(const pText, pRule: string): TArray<Integer>;
begin
  Result:= nil;
  var Re: TRegEx:= TRegEx.Create(':(\d+):\d+\s+\[\w+\]\s+' + TRegEx.Escape(pRule) + ':');
  for var L: string in pText.Split([#10]) do
  begin
    var M: TMatch:= Re.Match(L);
    if M.Success then
      Result:= Result + [StrToInt(M.Groups[1].Value)];
  end;
end;

class function TT43.FindingLine(const pText, pRule: string; pLine: Integer): string;
begin
  Result:= '';
  var Re: TRegEx:= TRegEx.Create(':' + IntToStr(pLine) + ':\d+\s+\[\w+\]\s+' + TRegEx.Escape(pRule) + ':');
  for var L: string in pText.Split([#10]) do
    if Re.IsMatch(L) then
      Exit(L.Trim);
end;

class function TT43.Cnt(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class function TT43.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT43.InList(const pList: TArray<Integer>; pValue: Integer): Boolean;
begin
  Result:= False;
  for var V: Integer in pList do
    if V = pValue then
      Exit(True);
end;

class function TT43.Show(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var V: Integer in pList do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(V);
end;

class function TT43.SqlAll(pFx: TC4Fx; const pDb, pQuery: string): TArray<TArray<string>>;
begin
  Result:= nil;
  var Txt: string:= TT4.Go(pFx, ['sql', '--db', pDb, '--json', '--limit', '1000000', '--query', pQuery]).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    var Rs: TJSONValue:= nil;
    if J <> nil then
      Rs:= J.FindValue('rows');
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if R is TJSONArray then
          for var V: TJSONValue in TJSONArray(R) do
            Row:= Row + [(if V is TJSONNull then '' else V.Value)];
        Result:= Result + [Row];
      end;
  finally
    J.Free;
  end;
end;

class function TT43.LineOf(const pText, pNeedle: string): Integer;
begin
  Result:= -1;
  var Ls: TArray<string>:= pText.Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pNeedle) then
      Exit(I + 1);
end;

constructor TT43Live.Create(const pExe: string; const pArgs: array of string; const pCwd, pLog: string; const pEnv: array of string);
begin
  inherited Create;
  FLog:= pLog;
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  var H: THandle:= CreateFile(PChar(pLog), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    var Cmd: string:= TDLProcess.QuoteArg(pExe);
    for var A: string in pArgs do
      Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
    UniqueString(Cmd);
    var Si: TStartupInfo;
    FillChar(Si, SizeOf(Si), 0);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdOutput:= H;
    Si.hStdError:= H;
    Si.hStdInput:= GetStdHandle(STD_INPUT_HANDLE);
    var Pi: TProcessInformation;
    for var E: string in pEnv do
      SetEnvironmentVariable(PChar(Copy(E, 1, Pos('=', E) - 1)), PChar(Copy(E, Pos('=', E) + 1, MaxInt)));
    try
      if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(pCwd), Si, Pi) then
        RaiseLastOSError;
    finally
      for var E: string in pEnv do
        SetEnvironmentVariable(PChar(Copy(E, 1, Pos('=', E) - 1)), nil);
    end;
    CloseHandle(Pi.hThread);
    FProc:= Pi.hProcess;
    FJob:= CreateJobObject(nil, nil);
    if FJob <> 0 then
    begin
      var Lim: TJobObjectExtendedLimitInformation;
      FillChar(Lim, SizeOf(Lim), 0);
      Lim.BasicLimitInformation.LimitFlags:= JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
      SetInformationJobObject(FJob, JobObjectExtendedLimitInformation, @Lim, SizeOf(Lim));
      AssignProcessToJobObject(FJob, FProc);
    end;
  finally
    CloseHandle(H);
  end;
end;

destructor TT43Live.Destroy;
begin
  KillIfAlive;
  if FJob <> 0 then
  begin
    TerminateJobObject(FJob, 1);
    CloseHandle(FJob);
  end;
  if FProc <> 0 then
    CloseHandle(FProc);
  inherited;
end;

function TT43Live.Alive: Boolean;
begin
  Result:= (FProc <> 0) and (WaitForSingleObject(FProc, 0) = WAIT_TIMEOUT);
end;

function TT43Live.LogText: string;
begin
  Result:= '';
  try
    var Fs: TFileStream:= TFileStream.Create(FLog, fmOpenRead or fmShareDenyNone);
    try
      var B: TBytes;
      SetLength(B, Fs.Size);
      if Length(B) > 0 then
        Fs.ReadBuffer(B[0], Length(B));
      Result:= TEncoding.ANSI.GetString(B);
    finally
      Fs.Free;
    end;
  except
    on EFOpenError do
      Result:= '';
  end;
end;

function TT43Live.WaitFor(const pPattern: string; pTimes: Integer; pTimeoutMs: Cardinal): Boolean;
begin
  Result:= False;
  var T0: UInt64:= GetTickCount64;
  while Alive and (GetTickCount64 - T0 < pTimeoutMs) do
  begin
    if TT43.Cnt(LogText, pPattern) >= pTimes then
      Exit(True);
    Sleep(POLL_MS);
  end;
end;

function TT43Live.KillIfAlive: Boolean;
begin
  Result:= Alive;
  if Result then
  begin
    if FJob <> 0 then
      TerminateJobObject(FJob, 1)
    else
      TerminateProcess(FProc, 1);
    WaitForSingleObject(FProc, KILL_WAIT_MS);
  end;
end;

function TT43Live.Pid: Cardinal;
begin
  Result:= GetProcessId(FProc);
end;

function TT43Live.Ended(pWaitMs: Cardinal): Boolean;
begin
  Result:= WaitForSingleObject(FProc, pWaitMs) = WAIT_OBJECT_0;
end;

function TT43Live.WaitExit(pTimeoutMs: Cardinal): Integer;
begin
  Result:= -1;
  if WaitForSingleObject(FProc, pTimeoutMs) = WAIT_OBJECT_0 then
  begin
    var Code: Cardinal;
    if GetExitCodeProcess(FProc, Code) then
      Result:= Integer(Code);
  end
  else
    KillIfAlive;
end;



end.
