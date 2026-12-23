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
  , DragLint.Plugin.ThemeHook
  ;

const
  POLL_MS = 25;
  KILL_EXIT = 1;
  KILL_WAIT_POLLS = 40;
  TIMEOUT_EXIT = -2;
  FORM_WIDTH = 640;
  FORM_HEIGHT = 420;
  PROMPT_WIDTH = 380;
  PROMPT_HEIGHT = 130;
  GAP = 8;
  PROMPT_LABEL_H = 16;
  PROMPT_EDIT_Y = 32;
  PROMPT_EDIT_H = 24;
  BAR_HEIGHT = 38;
  CLOSE_WIDTH = 90;
  BUTTON_W = 80;
  BUTTON_Y = 80;
  BUTTON_H = 26;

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
    if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, SI, PI) then Exit;  // dl:ok taint-command-injection@6f6d -- REVIEWED 2026-12-21 AIDESC4: exe is ResolveEngine path via lpApplicationName; the only typed argument passes IsSafeEndpoint (http(s), no quote/space/shell char) before BuildCredentialCmdLine quotes it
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
          pOutput:= TEncoding.UTF8.GetString(Bytes);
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
    pOutput:= TEncoding.UTF8.GetString(Bytes);
  finally
    if InRead <> 0 then CloseHandle(InRead);
    if InWrite <> 0 then CloseHandle(InWrite);
    if OutRead <> 0 then CloseHandle(OutRead);
    if OutWrite <> 0 then CloseHandle(OutWrite);
  end;
end;

/// <summary>The one place the code-built dialogs of this unit get a pixel box (fixed-size modal prompt).</summary>
procedure Place(pCtrl: TControl; pX, pY, pW, pH: Integer);
begin
  pCtrl.SetBounds(pX, pY, pW, pH);
end;

function PromptSecret(const pTitle, pPrompt: string; out pSecret: string): Boolean;
begin
  pSecret:= '';
  var F:= TForm.CreateNew(nil);
  try
    F.Caption:= pTitle;
    F.BorderStyle:= bsDialog;
    F.Position:= poScreenCenter;
    F.ClientWidth:= PROMPT_WIDTH;
    F.ClientHeight:= PROMPT_HEIGHT;
    var Holder:= TPanel.Create(F);
    Holder.Parent:= F;
    Holder.Align:= alClient;
    Holder.BevelOuter:= bvNone;
    var L:= TLabel.Create(F);
    L.Parent:= Holder;
    Place(L, GAP, GAP, PROMPT_WIDTH - 2 * GAP, PROMPT_LABEL_H);
    L.Caption:= pPrompt;
    var E:= TEdit.Create(F);
    E.Parent:= Holder;
    Place(E, GAP, PROMPT_EDIT_Y, PROMPT_WIDTH - 2 * GAP, PROMPT_EDIT_H);
    E.PasswordChar:= '*';
    var Ok:= TButton.Create(F);
    Ok.Parent:= Holder;
    Place(Ok, PROMPT_WIDTH - 2 * BUTTON_W - 2 * GAP, BUTTON_Y, BUTTON_W, BUTTON_H);
    Ok.Caption:= 'OK';
    Ok.ModalResult:= mrOk;
    Ok.Default:= True;
    var Cancel:= TButton.Create(F);
    Cancel.Parent:= Holder;
    Place(Cancel, PROMPT_WIDTH - BUTTON_W - GAP, BUTTON_Y, BUTTON_W, BUTTON_H);
    Cancel.Caption:= 'Cancel';
    Cancel.ModalResult:= mrCancel;
    Cancel.Cancel:= True;
    F.ActiveControl:= E;
    ThemeForm(F, TForm);
    Result:= (F.ShowModal = mrOk) and (E.Text <> '');
    if Result then
      pSecret:= E.Text;
    E.Text:= '';
  finally
    F.Free;
  end;
end;

procedure ShowTextDialog(const pCaption, pText: string);
begin
  var F:= TForm.CreateNew(nil);
  try
    F.Caption:= pCaption;
    F.BorderStyle:= bsSizeToolWin;
    F.Position:= poScreenCenter;
    F.ClientWidth:= FORM_WIDTH;
    F.ClientHeight:= FORM_HEIGHT;
    var Holder:= TPanel.Create(F);
    Holder.Parent:= F;
    Holder.Align:= alClient;
    Holder.BevelOuter:= bvNone;
    var Bar:= TPanel.Create(F);
    Bar.Parent:= Holder;
    Bar.Align:= alBottom;
    Bar.Height:= BAR_HEIGHT;  // dl:ok control-fixed-bounds@a3d2 -- REVIEWED 2026-12-21 AIDESC4: button bar of a fixed-size modal text window; the window is not scaled content
    Bar.BevelOuter:= bvNone;
    var Close:= TButton.Create(F);  // dl:ok object-leak@83f5 -- REVIEWED 2026-12-21 AIDESC4: owned by the form F (Create(F)), freed with it in the finally
    Close.Parent:= Bar;
    Close.Align:= alRight;
    Close.Width:= CLOSE_WIDTH;  // dl:ok control-fixed-bounds@5a5b -- REVIEWED 2026-12-21 AIDESC4: button of a fixed-size modal text window; caption fixed (\Close\)
    Close.AlignWithMargins:= True;
    Close.Caption:= 'Close';
    Close.ModalResult:= mrOk;
    Close.Default:= True;
    Close.Cancel:= True;
    var M:= TMemo.Create(F);  // dl:ok object-leak@89d2 -- REVIEWED 2026-12-21 AIDESC4: owned by the form F (Create(F)), freed with it in the finally
    M.Parent:= Holder;
    M.Align:= alClient;
    M.ReadOnly:= True;
    M.ScrollBars:= ssBoth;
    M.WordWrap:= False;
    M.Lines.Text:= pText;
    ThemeForm(F, TForm);
    F.ShowModal;
  finally
    F.Free;
  end;
end;

end.
