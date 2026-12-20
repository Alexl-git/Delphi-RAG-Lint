unit LockEmpty;

{ lock-empty-region: the line after every "// FIRE-NEXT" reports, nothing else does. }

interface

uses
  Winapi.Windows, System.SysUtils, System.SyncObjs;

type
  TQueueBox = class
  private
    FLock: TCriticalSection;
    FOther: TCriticalSection;
    FRaw: TRTLCriticalSection;
    FSpin: TSpinLock;
    FSync: TMultiReadExclusiveWriteSynchronizer;
    FLight: TLightweightMREW;
    FObj: TObject;
    FCount: Integer;
  public
    destructor Destroy; override;
    procedure A;
    procedure B;
    procedure C;
    procedure D;
    procedure E;
    procedure F;
    procedure G;
    procedure H;
    procedure Good;
    procedure Barrier;
    procedure Nested;
    procedure Conditional;
  end;

implementation

procedure TQueueBox.A;
begin // FIRE-NEXT
  FLock.Enter;
  FLock.Leave;
  Inc(FCount);
end;

procedure TQueueBox.B;
begin // FIRE-NEXT
  FLock.Acquire;
  try
  finally
    FLock.Release;
  end;
  Inc(FCount);
end;

procedure TQueueBox.C;
begin // FIRE-NEXT
  EnterCriticalSection(FRaw);
  LeaveCriticalSection(FRaw);
end;

procedure TQueueBox.D;
begin // FIRE-NEXT
  FSpin.Enter;
  FSpin.Exit;
end;

procedure TQueueBox.E;
begin // FIRE-NEXT
  TMonitor.Enter(FObj);
  TMonitor.Exit(FObj);
end;

procedure TQueueBox.F;
begin // FIRE-NEXT
  FSync.BeginWrite;
  FSync.EndWrite;
end;

procedure TQueueBox.G;
begin // FIRE-NEXT
  FLight.BeginRead;
  FLight.EndRead;
end;

procedure TQueueBox.H;
begin // FIRE-NEXT
  FRaw.Enter;
  FRaw.Leave;
end;

procedure TQueueBox.Good;
begin
  FLock.Enter;
  try
    Inc(FCount);
  finally
    FLock.Leave;
  end;
  TMonitor.Enter(FObj);
  Inc(FCount);
  TMonitor.Exit(FObj);
end;

{ a comment between the two calls says the wait itself is the purpose }
procedure TQueueBox.Barrier;
begin
  FLock.Enter;
  // wait until the worker has left its region
  FLock.Leave;
end;

procedure TQueueBox.Nested;
begin
  FLock.Enter;
  FOther.Enter;
  Inc(FCount);
  FOther.Leave;
  FLock.Leave;
  { left for the time of the call, then taken again }
  FLock.Enter;
  FOther.Leave;
end;

procedure TQueueBox.Conditional;
begin
  FLock.Enter;
  {$IFDEF TRACE_QUEUE}
  Inc(FCount);
  {$ENDIF}
  FLock.Leave;
end;

{ the usual wait for the last user before the lock is freed }
destructor TQueueBox.Destroy;
begin
  FLock.Enter;
  FLock.Leave;
  FLock.Free;
  inherited;
end;

end.
