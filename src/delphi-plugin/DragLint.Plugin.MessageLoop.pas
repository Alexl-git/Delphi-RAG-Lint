unit DragLint.Plugin.MessageLoop;

/// <summary>Runs work of the plugin from the message loop of RAD Studio, not from inside a queued closure.</summary>
/// <remarks>RAD Studio must not open or switch an editor inside TThread.Queue: the minimap waits there for its own thread, and that
/// thread waits for a Synchronize which stands behind the closure in the same batch of CheckSynchronize. Neither ever ends.</remarks>

interface

uses
  System.SysUtils;

/// <summary>Runs a routine as soon as the main thread is back in its message loop.</summary>
/// <param name="pWork">The routine; one that raises is noted in the log.</param>
/// <remarks>Main thread only. The order of the calls is kept. Work that still waits when the host closes or the package unloads is
/// dropped.</remarks>
procedure RunInMessageLoop(const pWork: TProc);

/// <summary>Hands the end of a worker thread to the message loop of the main thread: the way to show a box or a dialog with a
/// result.</summary>
/// <param name="pWork">The routine that shows it.</param>
/// <remarks>Any thread; does not wait. A box opened inside TThread.Synchronize or TThread.Queue stops RAD Studio for 10 seconds and
/// ends in "Unexpected wait result 4" when its minimap waits for its own thread at that moment. Dropped when the package
/// unloads.</remarks>
procedure RunInMessageLoopFromThread(const pWork: TProc);

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Classes,
  System.Generics.Collections,
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.Telemetry;

const
  WM_RUN_WORK = WM_APP + 1;

type
  TWorkWindow = class
  strict private
    FWnd: HWND;
    FWork: TQueue<TProc>;
    procedure WndProc(var pMessage: TMessage);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const pWork: TProc);
  end;

var
  GWindow: TWorkWindow = nil;

constructor TWorkWindow.Create;
begin
  inherited;
  FWork:= TQueue<TProc>.Create;
  FWnd:= AllocateHWnd(WndProc);
end;

destructor TWorkWindow.Destroy;
begin
  DeallocateHWnd(FWnd);
  FWork.Free;
  inherited;
end;

procedure TWorkWindow.Add(const pWork: TProc);
begin
  FWork.Enqueue(pWork);
  PostMessage(FWnd, WM_RUN_WORK, 0, 0);
end;

procedure TWorkWindow.WndProc(var pMessage: TMessage);
begin
  if pMessage.Msg <> WM_RUN_WORK then
  begin
    pMessage.Result:= DefWindowProc(FWnd, pMessage.Msg, pMessage.WParam, pMessage.LParam);
    Exit;
  end;
  if FWork.Count = 0 then Exit;
  var Work: TProc:= FWork.Dequeue();
  if HostIsClosing then Exit;
  try
    Work();
  except
    on E: Exception do DLT('messageloop', 'the work raised ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure RunInMessageLoop(const pWork: TProc);
begin
  if GWindow = nil then GWindow:= TWorkWindow.Create;
  GWindow.Add(pWork);
end;

procedure RunInMessageLoopFromThread(const pWork: TProc);
begin
  var Work: TProc:= pWork;
  QueueOwned(procedure begin RunInMessageLoop(Work); end);
end;

initialization

finalization
  FreeAndNil(GWindow);

end.
