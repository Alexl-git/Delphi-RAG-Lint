unit DragLint.Plugin.OpenSourceServer;

{ Open-in-IDE server (finding F7, plugin half).

  The drag-lint graph viewer runs as its own process.  When the user clicks a
  method/field in the graph it hands the file+line(+col) to THIS plugin over a
  named pipe; we open it in the already-running IDE via OTAPI rather than
  spawning a second bds.exe.

  Wire contract (must match DragLint.Graph.OpenSourceClient on the viewer side,
  docs/ipc-open-source-contract*.md):
    * Pipe   : \\.\pipe\drag-lint-open-source
    * Message: one line  <file><TAB><line>[<TAB><col>]<LF>   UTF-8, no BOM
    * <file> absolute path (may contain spaces, never TAB/LF)
    * <line> 1-based; <col> optional 1-based caret column
    * one message per connection; no reply.
    * <file> must pass DragLint.Plugin.OpenSourcePath.IsOpenableSourcePath (a
      local X:\ path to .pas/.dfm/.dpr/.inc/.sql/.fmx) or it is dropped unread
      -- since 2026-09-29; anything local can write to this pipe.

  Robust teardown (the part that matters given the v0.40 unload AVs):
    The listener thread blocks in ConnectNamedPipe.  To stop it cleanly we set
    Terminated and connect a throwaway client to the pipe, which releases
    ConnectNamedPipe; the thread sees Terminated and exits.  No overlapped I/O,
    no thread-kill.  StopOpenSourceServer is idempotent and is called from both
    the wizard's Destroyed and this unit's finalization. }

interface

/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Wizard.Register (DragLint.Plugin.Wizard.pas)</para>
/// <para>Calls: DragLint.Plugin.OpenSourceServer.TOpenSourceListener.Create</para>
/// <seealso cref="DragLint.Plugin.OpenSourceServer.TOpenSourceListener.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure StartOpenSourceServer;
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.OpenSourceServer.finalization (DragLint.Plugin.OpenSourceServer.pas), DragLint.Plugin.Wizard.TDragLintWizard.Destroyed (DragLint.Plugin.Wizard.pas)</para>
/// <para>Calls: CloseHandle, CreateFile, DRagLint.Core.ThreadJoin.JoinOrPin, FreeAndNil, WaitForSingleObject, WaitNamedPipe</para>
/// <seealso cref="DRagLint.Core.ThreadJoin.JoinOrPin"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure StopOpenSourceServer; { idempotent }

implementation

uses
  Winapi.Windows
  , System.SysUtils
  , System.Classes
  , ToolsAPI
  , DragLint.Plugin.OpenSourcePath
  , DragLint.Plugin.MessageLoop
  , DragLint.Plugin.Telemetry
  , DRagLint.Core.Encoding
  , DRagLint.Core.ThreadJoin { v1.62 SHUTDOWN-AV: JoinOrPin }
  ;

const
  PIPE_RETRY_MS  = 200; { pause after a pipe that could not be created }
  WAKE_TRIES     = 10;  { unload: attempts to wake the listener }
  WAKE_PIPE_MS   = 100;
  WAKE_THREAD_MS = 150;

  OPEN_SOURCE_PIPE_NAME = '\\.\pipe\drag-lint-open-source';
  { v1.62 SHUTDOWN-AV: the final bounded join of the listener in StopOpenSourceServer. }
  OPEN_SOURCE_STOP_JOIN_MS = 2000;
  { Not declared by Winapi.Windows. Refuses a client connecting over the
    network (SMB), so only processes on this machine can reach the pipe. Other
    local USERS are already kept out by the default DACL a nil
    SECURITY_ATTRIBUTES gives: read to Everyone, write only to the creator,
    SYSTEM and Administrators -- and this pipe is inbound, clients WRITE. }
  PIPE_REJECT_REMOTE_CLIENTS = $00000008;
  SEP                   = #9;
  TERM                  = #10;
  MAX_MSG               = 8 * 1024; { a path + 2 ints; anything larger is bogus }

type
  TOpenSourceListener = class(TThread)
    protected
      procedure Execute; override;
    public
      constructor Create;
  end;

var
  GServer: TOpenSourceListener = nil;

  { ---- main-thread open (OTAPI) ------------------------------------------- }

procedure DoOpenInIDE(const AFile: string; ALine, ACol: Integer);
var
  AS_   : IOTAActionServices;
  MS_   : IOTAModuleServices;
  Mod_  : IOTAModule        ;
  SrcEd : IOTASourceEditor  ;
  ESS   : IOTAEditorServices;
  EV    : IOTAEditView      ;
  Pos   : IOTAEditPosition  ;
  OpenOk: Boolean           ;
  I     : Integer           ;
  Why   : string            ;
begin
  { The gate runs BEFORE FileExists: FileExists on a UNC path is itself the
    network access (an NTLM authentication to the named server) that a
    hostile message would want. See DragLint.Plugin.OpenSourcePath. }
  if not IsOpenableSourcePath(AFile, Why) then
  begin
    {$IFDEF DEBUG}
    OutputDebugString(PChar('drag-lint open-source: refused -- ' + Why));
    {$ENDIF}
    Exit;
  end;
  if not FileExists(AFile) then Exit;

  { Open the target. For a CODE file force the SOURCE editor to the front via
    OpenModule + IOTASourceEditor.Show, so a form unit's .pas lands on the CODE
    view -- not the form designer (mirrors DLNavigateToSource). Only an explicit
    .dfm target opens the designer (a genuine component-node click). Falls back to
    OpenFile if module services are unavailable. Guard the result: if the open
    failed we must NOT fall through to GotoLine (that would scroll whatever file
    was already focused, looking like "the IDE did the wrong thing"). }
  OpenOk:= False;
  if SameText(ExtractFileExt(AFile), '.dfm') then OpenOk:= Supports(BorlandIDEServices, IOTAActionServices, AS_) and AS_.OpenFile(AFile)
  else
  begin
    if Supports(BorlandIDEServices, IOTAModuleServices, MS_) then
    begin
      Mod_:= MS_.OpenModule(AFile);
      if Mod_ <> nil then
      begin
        for I:= 0 to Mod_.GetModuleFileCount - 1 do
          if Supports(Mod_.GetModuleFileEditor(I), IOTASourceEditor, SrcEd) then
          begin
            SrcEd.Show; { selects the code tab, not the designer }
            Break;
          end;
        OpenOk:= True;
      end;
    end;
    if not OpenOk then OpenOk:= Supports(BorlandIDEServices, IOTAActionServices, AS_) and AS_.OpenFile(AFile);
  end; // else
  if not OpenOk then Exit;

  if (ALine > 0) and Supports(BorlandIDEServices, IOTAEditorServices, ESS) then
  begin
    EV:= ESS.TopView;
    if EV <> nil then
    begin
      Pos:= EV.Position;
      if Pos <> nil then
      begin
        if ACol > 1 then Pos.Move(ALine, ACol)
        else Pos.GotoLine(ALine);
        EV.MoveViewToCursor;
        EV.Paint;
      end;
    end;
  end; // if
end; // procedure

{ Build a fresh closure per call so each queued open captures its OWN copies of
  the arguments (anonymous methods capture variables by reference, so we must
  not let the listener loop reuse the same locals underneath a pending queue). }
function MakeOpenProc(const AFile: string; ALine, ACol: Integer): TThreadProcedure;
begin
  Result:=
  procedure
    begin
      RunInMessageLoop(procedure begin DoOpenInIDE(AFile, ALine, ACol); end);
    end;
  end;

{ Parse "<file>[TAB<line>[TAB<col>]]" -- positional, extra fields ignored, a
  missing/garbled number defaults to safe values (line 0 = file only). }
  procedure DispatchMessage(const ARaw: string);
  var
    S    : string        ;
    Parts: TArray<string>;
    AFile: string        ;
    ALine: Integer       ;
    ACol : Integer       ;
  begin
    S:= ARaw;
    { strip a trailing CR if a client ever sends CRLF, and the LF terminator }
    while (S <> '') and ((S[Length(S)] = #10) or (S[Length(S)] = #13)) do SetLength(S, Length(S) - 1);
    if S = '' then Exit;

    Parts:= S.Split([SEP]);
    if Length(Parts) = 0 then Exit;
    AFile:= Parts[0];
    ALine:= 0;
    ACol := 0;
    if Length(Parts) >= 2 then ALine:= StrToIntDef(Parts[1], 0);
    if Length(Parts) >= 3 then ACol := StrToIntDef(Parts[2], 0);
    if AFile = '' then Exit;

    { OTAPI must run on the IDE main thread. }
    QueueOwned(MakeOpenProc(AFile, ALine, ACol));
  end; // procedure

{ ---- listener thread ----------------------------------------------------- }

  constructor TOpenSourceListener.Create;
  begin
    inherited Create(False); { start immediately }
    FreeOnTerminate:= False; { owner frees us after WaitFor }
  end;

  procedure TOpenSourceListener.Execute;
  var
    Pipe     : THandle                  ;
    Connected: Boolean                  ;
    Buf      : array[0..511] of AnsiChar;
    Read     : DWORD                    ;
    Acc      : TBytes                   ;
    I        : Integer                  ;
    GotTerm  : Boolean                  ;
    Raw      : string                   ;
  begin
    NameThreadForDebugging('drag-lint open-source pipe');
    while not Terminated do
    begin
      Pipe:= CreateNamedPipe( OPEN_SOURCE_PIPE_NAME, PIPE_ACCESS_INBOUND, PIPE_TYPE_BYTE or PIPE_READMODE_BYTE or PIPE_WAIT or PIPE_REJECT_REMOTE_CLIENTS, PIPE_UNLIMITED_INSTANCES, 0, MAX_MSG, 0, nil);  // dl:ok named-pipe-default-security@cba5 -- other users must not write to this pipe: the default descriptor is wanted, remote clients are refused
      if Pipe = INVALID_HANDLE_VALUE then
      begin
        { transient failure -- back off briefly, re-check Terminated }
        Sleep(PIPE_RETRY_MS);
        Continue;
      end;

      try
        { Blocks until a client connects (the viewer, or the throwaway client
        that StopOpenSourceServer uses to release us). }
        Connected:= ConnectNamedPipe(Pipe, nil) or (GetLastError = ERROR_PIPE_CONNECTED);
        if Terminated then Break;
        if not Connected then Continue;

        { Read the single framed message (until LF, EOF, or the size cap). }
        SetLength(Acc, 0);
        GotTerm:= False;
        while (not GotTerm) and (Length(Acc) < MAX_MSG) do
        begin
          Read:= 0;
          if not ReadFile(Pipe, Buf[0], Length(Buf), Read, nil) then Break;
          if Read = 0 then Break;
          I:= Length(Acc);
          SetLength(Acc, I + Integer(Read));
          Move(Buf[0], Acc[I], Read);
          { stop as soon as we have the LF terminator }
          for I:= 0 to Integer(Read) - 1 do
            if Buf[I] = TERM then
            begin
              GotTerm:= True;
              Break;
            end;
        end;

        if Length(Acc) > 0 then
        begin
          { bytes that are no UTF-8 raise; an exception here would end the listener until the next start of the IDE }
          try
            Raw:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(Acc));
            if not Terminated then DispatchMessage(Raw);
          except
            on E: Exception do DLT('open-source', 'message dropped: ' + E.ClassName + ' ' + E.Message);
          end;
        end;
      finally
        DisconnectNamedPipe(Pipe);
        CloseHandle        (Pipe);
      end; // try
    end; // while
  end; // procedure

{ ---- public start/stop --------------------------------------------------- }

  procedure StartOpenSourceServer;
  begin
    if GServer <> nil then Exit;
    GServer:= TOpenSourceListener.Create;
  end;

  procedure StopOpenSourceServer;
  var
    H: THandle;
    I: Integer;
  begin
    if GServer = nil then Exit;

    GServer.Terminate;

    { Wake the listener out of its blocking ConnectNamedPipe by connecting a
    throwaway client, then close it.

    BUG FIX (IDE freeze on uninstall): the pipe is PIPE_ACCESS_INBOUND, so the
    client MUST open it for WRITE.  The old code opened GENERIC_READ, which a
    inbound pipe denies (ERROR_ACCESS_DENIED) -- the wake-up never connected, the
    listener stayed blocked in ConnectNamedPipe, and the unbounded WaitFor below
    hung the IDE thread forever.  Open GENERIC_WRITE, and retry a few times to
    cover the race where the listener is between pipe instances. }
    for I:= 1 to WAKE_TRIES do
    begin
      if WaitForSingleObject(GServer.Handle, 0) = WAIT_OBJECT_0 then Break;
      if WaitNamedPipe(OPEN_SOURCE_PIPE_NAME, WAKE_PIPE_MS) then
      begin
        H:= CreateFile(OPEN_SOURCE_PIPE_NAME, GENERIC_WRITE, 0, nil, OPEN_EXISTING, 0, 0);
        if H <> INVALID_HANDLE_VALUE then CloseHandle(H);
      end;
      if WaitForSingleObject(GServer.Handle, WAKE_THREAD_MS) = WAIT_OBJECT_0 then Break;
    end;

    { Bounded final wait so a stuck listener can NEVER freeze the IDE (the old
    unbounded TThread.WaitFor was the freeze).  If it really did not stop, detach
    and let it self-free on terminate rather than free a live thread (which would
    AV) -- a one-thread leak at unload beats a hung IDE. v1.62 SHUTDOWN-AV: the
    leaked thread's code is in this BPL, so JoinOrPin pins it on timeout. }
    if JoinOrPin(GServer, OPEN_SOURCE_STOP_JOIN_MS, 'open-source pipe server') then FreeAndNil(GServer)
    else
    begin
      GServer.FreeOnTerminate:= True;
      GServer:= nil;
    end;
  end; // procedure

initialization

finalization
  { v1.63 SHUT2: bracketed in the telemetry log -- a BEGIN with no END names where a shutdown died }
  TeardownTrace('OpenSourceServer: finalization BEGIN');
try StopOpenSourceServer; except end;

  TeardownTrace('OpenSourceServer: finalization END');
end.
