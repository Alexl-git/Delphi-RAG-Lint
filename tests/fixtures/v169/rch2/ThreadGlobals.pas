unit ThreadGlobals;

{ v169 RC-H-2 fixture for thread-writes-global-unlocked (#33). A line marked FIRE must report; a line marked NEAR-MISS must
  not. }

interface

uses
  System.Classes
  , System.SyncObjs
  ;

type
  TWorker = class(TThread)
  private
    FLast: Integer;
    procedure Store(AValue: Integer);
    procedure Publish;
  protected
    procedure Execute; override;
  end;

  TLockedWorker = class(TThread)
  protected
    procedure Execute; override;
  end;

  { takes a lock, but not around everything }
  TPartWorker = class(TThread)
  private
    procedure Before;
    procedure Inside;
  protected
    procedure Execute; override;
  end;

  TMonitorWorker = class(TThread)
  protected
    procedure Execute; override;
  end;

  TNotAThread = class(TObject)
  public
    procedure Execute;
  end;

var
  GStatus: string;
  GCount: Integer;
  GLast: Integer;
  GLock: TCriticalSection;
  GDone: Boolean;

implementation

threadvar
  TLocal: Integer;

procedure Helper;
begin
  GDone:= True;  // FIRE thread-writes-global-unlocked
end;

procedure TWorker.Store(AValue: Integer);
begin
  GLast:= AValue;  // FIRE thread-writes-global-unlocked
end;

procedure TWorker.Publish;
begin
  GStatus:= 'shown';  // NEAR-MISS: only passed to Synchronize, runs on the main thread
end;

procedure TWorker.Execute;
var
  GCount2: Integer;
begin
  GStatus:= 'running';  // FIRE thread-writes-global-unlocked
  Inc(GCount);  // NEAR-MISS: thread-unsafe-increment reports increments
  GCount:= GCount + 1;  // NEAR-MISS: thread-unsafe-increment reports increments
  TLocal:= 1;  // NEAR-MISS: threadvar
  GCount2:= 2;  // NEAR-MISS: a local
  FLast:= 3;  // NEAR-MISS: a field
  Store(4);
  Self.Store(5);
  Helper;
  Synchronize(Publish);
  Synchronize(procedure begin GStatus:= 'sync' end);  // NEAR-MISS: anonymous method passed to Synchronize
end;

procedure TLockedWorker.Execute;
begin
  GLock.Enter;
  try
    GStatus:= 'locked';  // NEAR-MISS: under a lock
  finally
    GLock.Leave;
  end;
end;

procedure TPartWorker.Before;
begin
  GLast:= 1;  // FIRE thread-writes-global-unlocked
end;

procedure TPartWorker.Inside;
begin
  GDone:= False;  // NEAR-MISS: called with the lock held
end;

procedure TPartWorker.Execute;
begin
  Before;
  GStatus:= 'before';  // FIRE thread-writes-global-unlocked
  GLock.Enter;
  try
    if Terminated then
    begin
      GLock.Leave;
      Exit;
    end;
    GStatus:= 'inside';  // NEAR-MISS: the release above leaves the routine; the lock is still held here
    Inside;
  finally
    GLock.Leave;
  end;
  GStatus:= 'after';  // FIRE thread-writes-global-unlocked
end;

procedure TMonitorWorker.Execute;
begin
  TMonitor.Enter(GLock);
  try
    GStatus:= 'monitor';  // NEAR-MISS: under TMonitor
  finally
    TMonitor.Exit(GLock);
  end;
  GStatus:= 'free';  // FIRE thread-writes-global-unlocked
end;

procedure TNotAThread.Execute;
begin
  GStatus:= 'plain';  // NEAR-MISS: not a thread class
end;

end.
