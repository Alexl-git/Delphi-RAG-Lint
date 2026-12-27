unit uThreads;

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, System.SyncObjs, System.SysUtils, uLink;

type
  TEmptyThread = class(TThread)
  protected
    procedure Execute; override;
  end;

  TLinkThread = class(TThread)
  protected
    FLink: TLink;
    FWindow: HWND;
    FStop: TEvent;
    FCount: Integer;
    FOnTick: TThreadMethod;
  end;

  TApiThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TEventThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TRunThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TSomeThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TAgainThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TLateThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  THalfThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TOpenThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TTickThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  THookThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TNextThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TDivThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TSleepThread = class(TLinkThread)
  protected
    procedure Sleep(AMs: Integer);
    procedure Execute; override;
  end;

  TWatchedThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TBlindThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TOtherThread = class(TLinkThread)
  protected
    procedure Execute; override;
  end;

  TSelfWatchedThread = class(TLinkThread)
  protected
    procedure DoTerminate; override;
    procedure Execute; override;
  end;

  TReadThread = class(TLinkThread)
  protected
    FBytes: TBytes;
    FBuffer: array[0..1023] of Byte;
    procedure Execute; override;
  end;

  TLockedThread = class(TLinkThread)
  protected
    FLock: TCriticalSection;
    FFlag: Integer;
    function Running: Boolean;
    procedure Execute; override;
  end;

  TListThread = class(TLinkThread)
  protected
    FNames: TStringList;
    FName: string;
    procedure Execute; override;
  end;

  TOwner = class
    procedure Start;
    procedure WatchedDone(Sender: TObject);
    procedure BlindDone(Sender: TObject);
  end;

procedure StopLater;
procedure FailLater;

implementation

procedure TEmptyThread.Execute; // OK exception-escapes-thread
begin
end;

procedure TApiThread.Execute; // OK exception-escapes-thread
var
  Handles: array[0..1] of THandle;
begin
  Handles[0]:= FWindow;
  Handles[1]:= FWindow;
  while not Terminated do
    if WaitForMultipleObjects(2, @Handles, False, INFINITE) = WAIT_OBJECT_0 then
    begin
      PostMessage(FWindow, WM_USER + 1, 0, 0);
      Winapi.Windows.Sleep(100);
    end
    else
      Terminate;
end;

procedure TEventThread.Execute; // OK exception-escapes-thread
begin
  repeat
    if FStop.WaitFor(1000) = wrTimeout then PostMessage(FWindow, WM_USER + 2, 0, 0);
  until Terminated;
  FStop.SetEvent;
end;

procedure TRunThread.Execute; // OK exception-escapes-thread
begin
  FLink.Run;
end;

procedure TSomeThread.Execute; // HIT exception-escapes-thread
begin
  FLink.RunSome;
end;

procedure TAgainThread.Execute; // HIT exception-escapes-thread
begin
  FLink.RunAgain;
end;

procedure TLateThread.Execute; // HIT exception-escapes-thread
begin
  FLink.RunLate;
end;

procedure THalfThread.Execute; // HIT exception-escapes-thread
begin
  FLink.RunHalf;
end;

procedure TOpenThread.Execute; // HIT exception-escapes-thread
begin
  FLink.RunOpen;
end;

procedure TTickThread.Execute; // OK exception-escapes-thread
begin
  while not Terminated do FLink.Tick;
end;

procedure THookThread.Execute; // HIT exception-escapes-thread
begin
  FOnTick;
end;

procedure TNextThread.Execute; // HIT exception-escapes-thread
begin
  FCount:= FLink.Next;
end;

procedure TDivThread.Execute; // HIT exception-escapes-thread
begin
  FCount:= 100 div FCount;
end;

procedure TSleepThread.Sleep(AMs: Integer);
begin
  if AMs < 0 then raise Exception.Create('time');
end;

procedure TSleepThread.Execute; // HIT exception-escapes-thread
begin
  Sleep(FCount);
end;

procedure TWatchedThread.Execute; // OK exception-escapes-thread
begin
  FLink.RunLate;
end;

procedure TBlindThread.Execute; // HIT exception-escapes-thread
begin
  FLink.RunLate;
end;

procedure TOtherThread.Execute; // HIT exception-escapes-thread
begin
  FLink.RunLate;
end;

procedure TSelfWatchedThread.DoTerminate;
begin
  if FatalException <> nil then Writeln('broken');
  inherited DoTerminate;
end;

procedure TSelfWatchedThread.Execute; // OK exception-escapes-thread
begin
  FLink.RunLate;
end;

procedure TOwner.Start;
var
  W: TWatchedThread;
  B: TBlindThread;
  O: TOtherThread;
begin
  W:= TWatchedThread.Create(True);
  W.OnTerminate:= WatchedDone;
  W.Start;
  B:= TBlindThread.Create(True);
  B.OnTerminate:= BlindDone;
  B.Start;
  O:= TOtherThread.Create(False);
  O.WaitFor;
end;

procedure TOwner.WatchedDone(Sender: TObject);
begin
  if TThread(Sender).FatalException <> nil then Writeln('broken');
end;

procedure TOwner.BlindDone(Sender: TObject);
begin
  Writeln('done');
end;

procedure TReadThread.Execute; // OK exception-escapes-thread
var
  Count: DWORD;
  Size: Integer;
begin
  while ReadFile(FLink.Handle, FBuffer[0], SizeOf(FBuffer), Count, nil) and (Count > 0) do
  begin
    Size:= Length(FBytes);
    SetLength(FBytes, Size + Integer(Count));
    Move(FBuffer[0], FBytes[Size], Count);
    if FBytes[High(FBytes)] = 10 then Break;
  end;
end;

function TLockedThread.Running: Boolean;
begin
  Result:= TInterlocked.CompareExchange(FFlag, 0, 0) <> 0;
end;

procedure TLockedThread.Execute; // OK exception-escapes-thread
begin
  while Running do
  begin
    FLock.Enter;
    try
      Inc(FCount);
    finally
      FLock.Leave;
    end;
  end;
end;

procedure TListThread.Execute; // HIT exception-escapes-thread
begin
  while not Terminated do
  begin
    FName:= FNames[FCount];
    Inc(FCount);
  end;
end;

procedure StopLater;
begin
  TThread.CreateAnonymousThread(
    procedure // OK exception-escapes-thread
    begin
      Winapi.Windows.Sleep(1000);
      TerminateProcess(GetCurrentProcess, 1);
    end).Start;
end;

procedure FailLater;
begin
  TThread.CreateAnonymousThread(
    procedure // HIT exception-escapes-thread
    begin
      Winapi.Windows.Sleep(1000);
      raise Exception.Create('late');
    end).Start;
end;

end.