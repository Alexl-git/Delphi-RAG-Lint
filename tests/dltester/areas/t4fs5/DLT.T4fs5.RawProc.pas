unit DLT.T4fs5.RawProc;

/// <summary>Raw-byte process capture for the t4fs5 twins (1.68 parity lane TB): spawns one child with a Unicode command line and returns its stdout / stderr as BYTES, with no text decoding in between.</summary>
/// <remarks>TDLProcess decodes the captured streams as UTF-8, which loses the UTF-16LE and cp1252 bytes the output-encoding runner has to inspect. This is the Delphi twin of that runner's Invoke-Raw (CreateProcessW + CopyToAsync into a MemoryStream). The streams go to scratch files that are read as bytes and deleted. Category t4fs5.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>What one raw-capture child produced.</summary>
  TT4RawResult = record
    /// <summary>The exit code; -1 when the timeout fired and the child was terminated.</summary>
    ExitCode: Integer;
    /// <summary>The raw stdout bytes.</summary>
    StdOut: TBytes;
    /// <summary>The raw stderr bytes.</summary>
    StdErr: TBytes;
  end;

  /// <summary>Spawns a child and captures its output as bytes.</summary>
  TT4Raw = class
  public
    /// <summary>Runs pExe with pArgs (MSVC quoting, UTF-16 command line) and waits.</summary>
    /// <param name="pExe">Full path of the executable.</param>
    /// <param name="pArgs">Arguments; may carry any Unicode text.</param>
    /// <param name="pWorkDir">The child's current directory ('' = this process's).</param>
    /// <param name="pTimeoutMs">Hard limit; at expiry the child is terminated.</param>
    /// <returns>Exit code and the two raw byte streams.</returns>
    /// <exception cref="EOSError">CreateProcess or a redirect file failed.</exception>
    class function Run(const pExe: string; const pArgs: array of string; const pWorkDir: string;
      pTimeoutMs: Cardinal = 180000): TT4RawResult;  // dl:ok default-parameter@0252 -- REVIEWED 2026-12-08 TB: mirrors TDLProcess.Run, the helper it sits beside
    /// <summary>Whether pNeedle occurs in pHay.</summary>
    /// <param name="pHay">The bytes searched.</param>
    /// <param name="pNeedle">The byte sequence sought (empty = True).</param>
    /// <returns>True when found.</returns>
    class function HasBytes(const pHay, pNeedle: TBytes): Boolean;
    /// <summary>The number of bytes above 127.</summary>
    /// <param name="pB">The bytes.</param>
    /// <returns>The count.</returns>
    class function HiCount(const pB: TBytes): Integer;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  DLT.Process,
  DLT.WorkDir;

function OpenInh(const pPath: string; pAccess, pDisp: DWORD): THandle;
var
  Sa: TSecurityAttributes;
begin
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  Result:= CreateFile(PChar(pPath), pAccess, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, pDisp, 0, 0);
  if Result = INVALID_HANDLE_VALUE then RaiseLastOSError;
end;

class function TT4Raw.Run(const pExe: string; const pArgs: array of string; const pWorkDir: string;
  pTimeoutMs: Cardinal): TT4RawResult;
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
  HOut, HErr, HIn: THandle;
  Code: DWORD;
begin
  Result:= Default(TT4RawResult);
  var CmdLine: string:= TDLProcess.QuoteArg(pExe);
  for var A: string in pArgs do CmdLine:= CmdLine + ' ' + TDLProcess.QuoteArg(A);
  var Tag: string:= Format('dltester-raw%d-%s', [GetCurrentProcessId, TDLWorkDir.UniqueTag]);
  var OutPath: string:= TPath.Combine(TDLWorkDir.Root, Tag + '.out');
  var ErrPath: string:= TPath.Combine(TDLWorkDir.Root, Tag + '.err');
  HOut:= OpenInh(OutPath, GENERIC_WRITE, CREATE_ALWAYS);
  HErr:= INVALID_HANDLE_VALUE;
  HIn:= INVALID_HANDLE_VALUE;
  try
    HErr:= OpenInh(ErrPath, GENERIC_WRITE, CREATE_ALWAYS);
    HIn:= OpenInh('NUL', GENERIC_READ, OPEN_EXISTING);
    Si:= Default(TStartupInfo);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= HIn;
    Si.hStdOutput:= HOut;
    Si.hStdError:= HErr;
    UniqueString(CmdLine);
    if not CreateProcess(PChar(pExe), PChar(CmdLine), nil, nil, True, CREATE_NO_WINDOW, nil,
      if pWorkDir = '' then nil else PChar(pWorkDir), Si, Pi) then RaiseLastOSError;
    TDLProcess.NoteSpawn;  { book the child for the P4 evidence (results.tsv engine_spawns) }
    try
      if WaitForSingleObject(Pi.hProcess, pTimeoutMs) = WAIT_TIMEOUT then
      begin
        TerminateProcess(Pi.hProcess, Cardinal(-1));
        WaitForSingleObject(Pi.hProcess, 10000);  // dl:ok magic-literal@0252 -- REVIEWED 2026-12-08 TB: how long a terminated child gets to die
        Result.ExitCode:= -1;
      end
      else if GetExitCodeProcess(Pi.hProcess, Code) then Result.ExitCode:= Integer(Code);
    finally
      CloseHandle(Pi.hThread);
      CloseHandle(Pi.hProcess);
    end;
  finally
    CloseHandle(HOut);
    if HErr <> INVALID_HANDLE_VALUE then CloseHandle(HErr);
    if HIn <> INVALID_HANDLE_VALUE then CloseHandle(HIn);
  end;
  try
    Result.StdOut:= TFile.ReadAllBytes(OutPath);
    Result.StdErr:= TFile.ReadAllBytes(ErrPath);
  finally
    Winapi.Windows.DeleteFile(PChar(OutPath));
    Winapi.Windows.DeleteFile(PChar(ErrPath));
  end;
end;

class function TT4Raw.HasBytes(const pHay, pNeedle: TBytes): Boolean;
begin
  Result:= Length(pNeedle) = 0;
  if Result then Exit;
  for var I: Integer:= 0 to Length(pHay) - Length(pNeedle) do
    if CompareMem(@pHay[I], @pNeedle[0], Length(pNeedle)) then Exit(True);
end;

class function TT4Raw.HiCount(const pB: TBytes): Integer;
begin
  Result:= 0;
  for var B: Byte in pB do
    if B > 127 then Inc(Result);  // dl:ok magic-literal@0252 -- REVIEWED 2026-12-08 TB: the 7-bit ASCII boundary
end;

end.
