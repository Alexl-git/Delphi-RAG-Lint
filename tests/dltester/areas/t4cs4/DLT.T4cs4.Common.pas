unit DLT.T4cs4.Common;

/// <summary>Shared helpers of the t4cs4 twins (DTEST4C slice 4, 1.69): PowerShell 7 children for the twins of the pack / release-script guards, which test a build script rather than the engine.</summary>
/// <remarks>The pack guards run build\pack-lint-release.ps1 and friends from a fake repo; the twin does the same with the pwsh found on PATH. A missing pwsh is a failure, not a skip.</remarks>

interface

uses
  DLT.Process;

/// <summary>Runs a PowerShell 7 script file with -NoProfile -ExecutionPolicy Bypass.</summary>
/// <param name="pScript">Full path of the .ps1.</param>
/// <param name="pArgs">The script's own arguments.</param>
/// <param name="pWork">Working folder.</param>
/// <returns>The child's exit code and output.</returns>
/// <exception cref="EFileNotFoundException">pwsh is not on PATH.</exception>
function S4PwshFile(const pScript: string; const pArgs: array of string; const pWork: string): TDLProcResult;

/// <summary>Runs a child with stdout AND stderr on ONE OS handle (a log file), the runners' `cmd /c "exe args &gt; log 2&gt;&amp;1"`: the byte order the child writes is kept, which a two-pipe capture loses.</summary>
/// <param name="pExe">Full path of the executable.</param>
/// <param name="pArgs">The arguments (quoted by TDLProcess.QuoteArg).</param>
/// <param name="pWork">Working folder.</param>
/// <param name="pLog">The log file; created or truncated.</param>
/// <returns>The child's exit code; -1 when it did not end inside the time limit (it is then terminated).</returns>
/// <exception cref="EOSError">The log could not be opened or the child could not start.</exception>
function S4RunMerged(const pExe: string; const pArgs: array of string; const pWork, pLog: string): Integer;

implementation

uses
  Winapi.Windows,
  System.SysUtils;

const
  MERGED_LIMIT_MS = 180000;

function PwshExe: string;
begin
  Result:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
  if Result = '' then
    raise EFileNotFoundException.Create('pwsh.exe is not on PATH (a missing tool is a failure, not a skip)');
end;

function S4PwshFile(const pScript: string; const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  var A: TArray<string>:= ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', pScript];
  for var X: string in pArgs do
    A:= A + [X];
  Result:= TDLProcess.Run(PwshExe, A, pWork);
end;

function S4RunMerged(const pExe: string; const pArgs: array of string; const pWork, pLog: string): Integer;
begin
  var Cmd: string:= TDLProcess.QuoteArg(pExe);
  for var X: string in pArgs do
    Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(X);
  UniqueString(Cmd);
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  var Log: THandle:= CreateFile(PChar(pLog), GENERIC_WRITE, FILE_SHARE_READ, @Sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if Log = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    var Si: TStartupInfo;
    FillChar(Si, SizeOf(Si), 0);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdOutput:= Log;
    Si.hStdError:= Log;
    var Pi: TProcessInformation;
    if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(pWork), Si, Pi) then
      RaiseLastOSError;
    try
      if WaitForSingleObject(Pi.hProcess, MERGED_LIMIT_MS) = WAIT_OBJECT_0 then
      begin
        var Code: DWORD;
        GetExitCodeProcess(Pi.hProcess, Code);
        Result:= Integer(Code);
      end
      else
      begin
        TerminateProcess(Pi.hProcess, 1);
        Result:= -1;
      end;
    finally
      CloseHandle(Pi.hThread);
      CloseHandle(Pi.hProcess);
    end;
  finally
    CloseHandle(Log);
  end;
end;

end.
