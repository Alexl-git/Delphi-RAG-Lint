unit DLT.T170a.Common;

/// <summary>Shared helpers of the t170a twins (TESTCONVA, 1.70): a background engine spawn with its output in files (the runners' Start-Process -PassThru),
/// a SHA-256 of a file, a shared-read of a file and an ASCII fixture writer.</summary>
/// <remarks>Only files under the scratch folders handed in are touched; no real database is opened. Category t170a.</remarks>

interface

uses
  Winapi.Windows,
  System.SysUtils;

type
  /// <summary>A started child process whose stdout / stderr go to files.</summary>
  TL170Child = record
    /// <summary>The process handle (closed by Close).</summary>
    Handle: THandle;
    /// <summary>The process id.</summary>
    Pid: Cardinal;
    /// <summary>Stdout file.</summary>
    OutFile: string;
    /// <summary>Stderr file.</summary>
    ErrFile: string;
    /// <summary>Waits for the child to exit.</summary>
    /// <param name="pMs">The longest wait.</param>
    /// <returns>True when it exited in time.</returns>
    function WaitFor(pMs: Cardinal): Boolean;
    /// <summary>The exit code (only meaningful after WaitFor returned True).</summary>
    /// <returns>The code.</returns>
    function ExitCode: Integer;
    /// <summary>Kills the child if it still runs, then closes the handle.</summary>
    procedure Close;
    /// <summary>Stdout and stderr read together.</summary>
    /// <returns>Both files' text (shared read: the child may still write).</returns>
    function Text: string;
  end;

  /// <summary>File and process helpers of the t170a twins.</summary>
  TL170 = class
  public
    /// <summary>Starts an exe without waiting; its output goes to two files.</summary>
    /// <param name="pExe">The exe.</param>
    /// <param name="pArgs">The arguments.</param>
    /// <param name="pWorkDir">The working folder.</param>
    /// <param name="pOut">The stdout file.</param>
    /// <param name="pErr">The stderr file.</param>
    /// <returns>The child record.</returns>
    /// <exception cref="EOSError">The process did not start.</exception>
    class function Start(const pExe: string; const pArgs: array of string; const pWorkDir, pOut, pErr: string): TL170Child;
    /// <summary>Kills a process by id.</summary>
    /// <param name="pPid">The process id.</param>
    class procedure Kill(pPid: Cardinal);
    /// <summary>SHA-256 of a file as upper-case hex.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The hash, or empty when the file is absent.</returns>
    class function Hash(const pPath: string): string;
    /// <summary>Reads a file that another process may hold open for writing.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The text, empty when absent.</returns>
    class function ReadShared(const pPath: string): string;
    /// <summary>Writes an ASCII file with CRLF line ends.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pText">The text (LF or CRLF).</param>
    class procedure WriteAscii(const pPath, pText: string);
    /// <summary>Index of the first line matching a pattern (case-insensitive, as PowerShell -match).</summary>
    /// <param name="pText">The text, split at LF.</param>
    /// <param name="pPattern">A regular expression.</param>
    /// <returns>The zero-based index, -1 when none matches.</returns>
    class function LineIdx(const pText, pPattern: string): Integer;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.Process;

function TL170Child.WaitFor(pMs: Cardinal): Boolean;
begin
  Result:= WaitForSingleObject(Handle, pMs) = WAIT_OBJECT_0;
end;

function TL170Child.ExitCode: Integer;
var
  C: Cardinal;
begin
  C:= 0;
  GetExitCodeProcess(Handle, C);
  Result:= Integer(C);
end;

procedure TL170Child.Close;
begin
  if Handle = 0 then
    Exit;
  if WaitForSingleObject(Handle, 0) <> WAIT_OBJECT_0 then
    TerminateProcess(Handle, 1);
  CloseHandle(Handle);
  Handle:= 0;
end;

function TL170Child.Text: string;
begin
  Result:= TL170.ReadShared(OutFile) + TL170.ReadShared(ErrFile);
end;

class function TL170.Start(const pExe: string; const pArgs: array of string; const pWorkDir, pOut, pErr: string): TL170Child;
var
  SA: TSecurityAttributes;
  SI: TStartupInfo;
  PI: TProcessInformation;
  HOut, HErr: THandle;
begin
  FillChar(SA, SizeOf(SA), 0);
  SA.nLength:= SizeOf(SA);
  SA.bInheritHandle:= True;
  HOut:= CreateFile(PChar(pOut), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  HErr:= CreateFile(PChar(pErr), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  try
    FillChar(SI, SizeOf(SI), 0);
    SI.cb:= SizeOf(SI);
    SI.dwFlags:= STARTF_USESTDHANDLES;
    SI.hStdInput:= GetStdHandle(STD_INPUT_HANDLE);
    SI.hStdOutput:= HOut;
    SI.hStdError:= HErr;
    var Cmd: string:= TDLProcess.QuoteArg(pExe);
    for var A: string in pArgs do
      Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
    UniqueString(Cmd);
    if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(pWorkDir), SI, PI) then
      RaiseLastOSError;
    CloseHandle(PI.hThread);
    TDLProcess.NoteSpawn;
    Result.Handle:= PI.hProcess;
    Result.Pid:= PI.dwProcessId;
    Result.OutFile:= pOut;
    Result.ErrFile:= pErr;
  finally
    CloseHandle(HOut);
    CloseHandle(HErr);
  end;
end;

class procedure TL170.Kill(pPid: Cardinal);
begin
  var H: THandle:= OpenProcess(PROCESS_TERMINATE, False, pPid);
  if H <> 0 then
  try
    TerminateProcess(H, 1);
  finally
    CloseHandle(H);
  end;
end;

class function TL170.Hash(const pPath: string): string;
begin
  Result:= '';
  if TFile.Exists(pPath) then
    Result:= THashSHA2.GetHashStringFromFile(pPath, THashSHA2.TSHA2Version.SHA256).ToUpper;
end;

class function TL170.ReadShared(const pPath: string): string;
begin
  Result:= '';
  if not TFile.Exists(pPath) then
    Exit;
  var S: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    var B: TBytes;
    SetLength(B, S.Size);
    if Length(B) > 0 then
      S.ReadBuffer(B[0], Length(B));
    Result:= TEncoding.UTF8.GetString(B);
  finally
    S.Free;
  end;
end;

class procedure TL170.WriteAscii(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

class function TL170.LineIdx(const pText, pPattern: string): Integer;
begin
  var Ls: TArray<string>:= pText.Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pPattern, [roIgnoreCase]) then
      Exit(I);
  Result:= -1;
end;

end.
