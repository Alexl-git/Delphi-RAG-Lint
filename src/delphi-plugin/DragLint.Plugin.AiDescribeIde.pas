unit DragLint.Plugin.AiDescribeIde;

{ The IDE-side helpers of the AI description surface (AIDESC4): run the engine once with a text on its stdin, ask for a
  key without echo, show a text in a small modal window, and remember the bundle of the latest report.

  The plugin makes NO HTTP call and writes NO Credential Manager entry: the key typed in the dialog goes to the engine's
  `ai-credential set` on its STDIN (never argv, never a log line, never settings.json) and the engine stores it. }

interface

/// <summary>Runs one command line to completion, hidden, with a text on its stdin; stdout and stderr are returned.</summary>
/// <param name="pExe">The engine exe (lpApplicationName).</param>
/// <param name="pCmdLine">The full command line, program name first.</param>
/// <param name="pStdin">Text written to the child's stdin, then the pipe is closed ('' = nothing).</param>
/// <param name="pOutput">The child's stdout and stderr.</param>
/// <param name="pTimeoutMs">Longest wait; the child is killed after it.</param>
/// <returns>The exit code; -1 = could not start, -2 = timed out.</returns>
/// <remarks>The stdin text is never logged or returned. Blocks the caller: use only for the short credential verbs
/// and the dry run (no network).</remarks>
function RunEngineWithStdin(const pExe, pCmdLine, pStdin: string; out pOutput: string; pTimeoutMs: Integer): Integer;

/// <summary>Asks for a secret in a modal box that does not echo.</summary>
/// <param name="pTitle">Window caption.</param>
/// <param name="pPrompt">Prompt text.</param>
/// <param name="pSecret">The typed text (empty when cancelled).</param>
/// <returns>True when OK was pressed with a non-empty text.</returns>
function PromptSecret(const pTitle, pPrompt: string; out pSecret: string): Boolean;

/// <summary>Shows a read-only text in a small modal window.</summary>
/// <param name="pCaption">Window caption.</param>
/// <param name="pText">The text.</param>
procedure ShowTextDialog(const pCaption, pText: string);

/// <summary>Remembers the chart bundle of the latest report (for "Show what would be sent").</summary>
/// <param name="pBundleDir">The bundle folder.</param>
procedure RememberLastBundle(const pBundleDir: string);

/// <summary>The bundle of the latest report, '' when none was made in this IDE session.</summary>
/// <returns>The bundle folder, or '' when none.</returns>
function LastBundleDir: string;

implementation

uses
  Winapi.Windows
  , System.SysUtils
  , System.Classes
  , Vcl.Forms
  , Vcl.Controls
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , DRagLint.Core.Encoding
  , DRagLint.Core.JobObject
  , DragLint.Plugin.Dialogs
  , DragLint.Plugin.ThemeHook
  ;

const
  POLL_MS = 25;
  KILL_EXIT = 1;
  KILL_WAIT_POLLS = 40;
  TIMEOUT_EXIT = -2;

var
  GLastBundle: string = '';

procedure RememberLastBundle(const pBundleDir: string);
begin
  GLastBundle:= pBundleDir;
end;

function LastBundleDir: string;
begin
  Result:= GLastBundle;
end;

procedure DrainPipe(pRead: THandle; var pBytes: TBytes);
var
  Avail, Got: DWORD;
  Chunk: TBytes;
begin
  while PeekNamedPipe(pRead, nil, 0, nil, @Avail, nil) and (Avail > 0) do
  begin
    SetLength(Chunk, Avail);
    if not ReadFile(pRead, Chunk[0], Avail, Got, nil) or (Got = 0) then
      Break;
    pBytes:= pBytes + Copy(Chunk, 0, Got);
  end;
end;

function RunEngineWithStdin(const pExe, pCmdLine, pStdin: string; out pOutput: string; pTimeoutMs: Integer): Integer;
var
  SA: TSecurityAttributes;
  InRead, InWrite, OutRead, OutWrite: THandle;
  SI: TStartupInfo;
  PI: TProcessInformation;
  Cmd: string;
  Bytes: TBytes;
begin
  pOutput:= '';
  Result:= -1;
  SA.nLength:= SizeOf(SA);
  SA.bInheritHandle:= True;
  SA.lpSecurityDescriptor:= nil;
  if not CreatePipe(InRead, InWrite, @SA, 0) then Exit;
  if not CreatePipe(OutRead, OutWrite, @SA, 0) then
  begin
    CloseHandle(InRead);
    CloseHandle(InWrite);
    Exit;
  end;
  try
    SetHandleInformation(InWrite, HANDLE_FLAG_INHERIT, 0);
    SetHandleInformation(OutRead, HANDLE_FLAG_INHERIT, 0);
    ZeroMemory(@SI, SizeOf(SI));
    SI.cb:= SizeOf(SI);
    SI.dwFlags:= STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
    SI.wShowWindow:= SW_HIDE;
    SI.hStdInput:= InRead;
    SI.hStdOutput:= OutWrite;
    SI.hStdError:= OutWrite;
    Cmd:= pCmdLine;
    UniqueString(Cmd);
    { lpApplicationName is the resolved engine exe; the page validates the one free-text argument (IsSafeEndpoint) and quotes it }
    if not CreateProcessOwnHandles(PChar(pExe), PChar(Cmd), CREATE_NO_WINDOW, SI, PI) then Exit;
    try
      CloseHandle(InRead);
      InRead:= 0;
      CloseHandle(OutWrite);
      OutWrite:= 0;
      if pStdin <> '' then
      begin
        var Data:= TEncoding.UTF8.GetBytes(pStdin + #13#10);
        var Written: DWORD;
        if not WriteFile(InWrite, Data[0], Length(Data), Written, nil) then Written:= 0;
        FillChar(Data[0], Length(Data), 0);
      end;
      CloseHandle(InWrite);
      InWrite:= 0;
      var Deadline:= GetTickCount64 + UInt64(pTimeoutMs);
      var Done:= False;
      while not Done do
      begin
        DrainPipe(OutRead, Bytes);
        Done:= WaitForSingleObject(PI.hProcess, POLL_MS) = WAIT_OBJECT_0;
        if (not Done) and (GetTickCount64 > Deadline) then
        begin
          TerminateProcess(PI.hProcess, KILL_EXIT);
          WaitForSingleObject(PI.hProcess, POLL_MS * KILL_WAIT_POLLS);
          pOutput:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(Bytes));
          Exit(TIMEOUT_EXIT);
        end;
      end;
      DrainPipe(OutRead, Bytes);
      var Code: DWORD:= 0;
      GetExitCodeProcess(PI.hProcess, Code);
      Result:= Integer(Code);
    finally
      CloseHandle(PI.hProcess);
      CloseHandle(PI.hThread);
    end;
    pOutput:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(Bytes));
  finally
    if InRead <> 0 then CloseHandle(InRead);
    if InWrite <> 0 then CloseHandle(InWrite);
    if OutRead <> 0 then CloseHandle(OutRead);
    if OutWrite <> 0 then CloseHandle(OutWrite);
  end;
end;

function PromptSecret(const pTitle, pPrompt: string; out pSecret: string): Boolean;
const
  MASK = #31; { IdeInputQuery hides the typed text }
begin
  pSecret:= '';
  Result:= IdeInputQuery(pTitle, MASK + pPrompt, pSecret) and (pSecret <> '');
end;

procedure ShowTextDialog(const pCaption, pText: string);
begin
  var Dlg: TForm:= BuildTextDialog(pCaption, pText);
  try
    Dlg.ShowModal;
  finally
    Dlg.Free;
  end;
end;

end.
