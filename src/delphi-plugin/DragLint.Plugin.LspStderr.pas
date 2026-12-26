unit DragLint.Plugin.LspStderr;

(* The language-server engine's stderr, drained on its own thread (LSPSTDERR25).

   WHY. The LSP client used to hand the engine ONE pipe for stdout and stderr. Any stderr note
   ("N of M indexed file(s) changed ...", a manifest note) then landed inside the Content-Length
   framed JSON-RPC stream and desynchronised the reader. The engine's stderr now has a pipe of
   its own; because a pipe nobody reads blocks the writer once its buffer is full, this thread
   reads it for as long as the engine lives and hands each line to a callback (the plugin log).

   SHUTDOWN. The owner closes the pipe's read end after CancelSynchronousIo(Handle), which wakes a
   ReadFile blocked on an engine that is alive but silent; the thread then ends on its own. *)

interface

uses
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  ;

type
  /// <summary>Reads a pipe's read end line by line on a private thread.</summary>
  /// <remarks>The thread does not own the handle: whoever created the pipe closes it (after
  /// CancelSynchronousIo on Handle) and joins the thread. FreeOnTerminate is False.</remarks>
  TLspStderrDrainer = class(TThread)
    strict private
      FPipe  : THandle;
      FOnLine: TProc<string>;
    protected
      procedure Deliver(ALine: TList<Byte>);
      procedure Execute; override;
    public
      /// <summary>Starts draining at once.</summary>
      /// <param name="APipe">Read end of the engine's stderr pipe.</param>
      /// <param name="AOnLine">Called on THIS thread for each non-empty line, UTF-8 decoded and
      /// right-trimmed. A handler that raises is dropped and the line is lost, never the thread.</param>
      constructor Create(APipe: THandle; const AOnLine: TProc<string>);
  end;

implementation

uses
  Winapi.Windows
  , DRagLint.Core.Encoding
  ;

procedure TLspStderrDrainer.Deliver(ALine: TList<Byte>);
var
  Text: string;
begin
  { a message of Windows or of a compiler may be ANSI text: a strict decoder would raise and end the drain }
  Text:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(ALine.ToArray)).TrimRight;
  ALine.Clear;
  if (Text = '') or Terminated then Exit;
  try
    FOnLine(Text);
  except  // dl:ok try-except-swallowed@a25a -- REVIEWED 2026-12-23 LSPSTDERR25: same: the line is lost, the drain continues
    on Exception do Exit;  // dl:ok catch-all-not-handled@85fa -- REVIEWED 2026-12-23 LSPSTDERR25: the callback is the plugin log; a handler that raises loses that one line, the drain must go on or the engine blocks on a full pipe
  end;
end;

procedure TLspStderrDrainer.Execute;
const
  CHUNK = 4096;
  LF    = 10;
var
  Buf : array[0..CHUNK - 1] of Byte;
  Got : DWORD;
  Line: TList<Byte>;
begin
  try
    Line:= TList<Byte>.Create;
    try
      while not Terminated do
      begin
        if (not ReadFile(FPipe, Buf, CHUNK, Got, nil)) or (Got = 0) then Exit;
        for var I: Integer:= 0 to Integer(Got) - 1 do
        begin
          if Buf[I] <> LF then Line.Add(Buf[I])
          else Deliver(Line);
        end;
      end;
    finally
      Line.Free;
    end;
  except  // dl:ok try-except-swallowed@a25a -- REVIEWED 2026-12-23 LSPSTDERR25: same: nothing to report to
    on Exception do Exit;  // dl:ok catch-all-not-handled@85fa -- REVIEWED 2026-12-23 LSPSTDERR25: a thread has no caller to report to and the log itself is the callback; the owner sees the thread end at Stop
  end;
end;
constructor TLspStderrDrainer.Create(APipe: THandle; const AOnLine: TProc<string>);
begin
  inherited Create(False);
  FPipe          := APipe;
  FOnLine        := AOnLine;
  FreeOnTerminate:= False;
end;

end.
