unit uWork;

interface

uses
  Windows, Messages, Classes, SyncObjs;

type
  TBox = class
  public
    Lock: TCriticalSection;
  end;

  TPlainWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TGuardedWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TApiWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TDeepWork = class(TThread)
  private
    procedure ShowDone;
    procedure TellDeep;
  public
    procedure Execute; override;
  end;

  TMonitorWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TThreadWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TFieldWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TStaticWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TQueuedWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TPostedWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TReleasedWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TOtherWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TTriedWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TTimedWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TJoinedWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TMonitorTimedWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TNeverMadeWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TObjectsWork = class(TThread)
  private
    procedure ShowDone;
  public
    Box: TBox;
    procedure Execute; override;
  end;

  TAwareWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TLocalWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TSameNameWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TIdleWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TIdleTaker = class(TThread)
  public
    procedure Execute; override;
  end;

implementation

uses
  uMain, uLocks;

procedure LocalNeed(AThread: TThread);
var
  L: TCriticalSection;
begin
  L:= TCriticalSection.Create;
  L.Enter;
  TThread.Synchronize(AThread, frmMain.Update);
  L.Leave;
end;

procedure TPlainWork.ShowDone;
begin
  frmMain.Caption:= 'Plain';
end;

procedure TPlainWork.Execute;
begin
  GPlain.Enter;
  Synchronize(ShowDone); // NEED Plain
  GPlain.Leave;
end;

procedure TGuardedWork.ShowDone;
begin
  frmMain.Caption:= 'Guarded';
end;

procedure TGuardedWork.Execute;
begin
  GGuarded.Enter;
  try
    Synchronize(ShowDone); // NEED Guarded
  finally
    GGuarded.Leave;
  end;
end;

procedure TApiWork.ShowDone;
begin
  frmMain.Caption:= 'Api';
end;

procedure TApiWork.Execute;
begin
  EnterCriticalSection(GApi);
  SendMessage(frmMain.Handle, WM_USER + 1, 0, 0); // NEED Api
  LeaveCriticalSection(GApi);
end;

procedure TDeepWork.ShowDone;
begin
  frmMain.Caption:= 'Deep';
end;

procedure TDeepWork.TellDeep;
begin
  Synchronize(ShowDone); // NEED Deep
end;

procedure TDeepWork.Execute;
begin
  GDeep.Enter;
  TellDeep;
  GDeep.Leave;
end;

procedure TMonitorWork.ShowDone;
begin
  frmMain.Caption:= 'Monitor';
end;

procedure TMonitorWork.Execute;
begin
  TMonitor.Enter(GMonitor);
  Synchronize(ShowDone); // NEED Monitor
  TMonitor.Exit(GMonitor);
end;

procedure TThreadWork.ShowDone;
begin
  frmMain.Caption:= 'Thread';
end;

procedure TThreadWork.Execute;
begin
  Synchronize(ShowDone); // NEED Thread
end;

procedure TFieldWork.ShowDone;
begin
  frmMain.Caption:= 'Field';
end;

procedure TFieldWork.Execute;
begin
  frmMain.FLock.Enter;
  Synchronize(ShowDone); // NEED Field
  frmMain.FLock.Leave;
end;

procedure TStaticWork.ShowDone;
begin
  frmMain.Caption:= 'Static';
end;

procedure TStaticWork.Execute;
begin
  GStatic.Enter;
  TThread.Synchronize(nil, ShowDone); // NEED Static
  GStatic.Leave;
end;

procedure TQueuedWork.ShowDone;
begin
  frmMain.Caption:= 'Queued';
end;

procedure TQueuedWork.Execute;
begin
  GQueued.Enter;
  Queue(ShowDone);
  GQueued.Leave;
end;

procedure TPostedWork.ShowDone;
begin
  frmMain.Caption:= 'Posted';
end;

procedure TPostedWork.Execute;
begin
  GPosted.Enter;
  PostMessage(frmMain.Handle, WM_USER + 1, 0, 0);
  GPosted.Leave;
end;

procedure TReleasedWork.ShowDone;
begin
  frmMain.Caption:= 'Released';
end;

procedure TReleasedWork.Execute;
begin
  GReleased.Enter;
  GReleased.Leave;
  Synchronize(ShowDone);
end;

procedure TOtherWork.ShowDone;
begin
  frmMain.Caption:= 'Other';
end;

procedure TOtherWork.Execute;
begin
  GOther2.Enter;
  Synchronize(ShowDone);
  GOther2.Leave;
end;

procedure TTriedWork.ShowDone;
begin
  frmMain.Caption:= 'Tried';
end;

procedure TTriedWork.Execute;
begin
  GTried.Enter;
  Synchronize(ShowDone);
  GTried.Leave;
end;

procedure TTimedWork.ShowDone;
begin
  frmMain.Caption:= 'Timed';
end;

procedure TTimedWork.Execute;
begin
  Synchronize(ShowDone);
end;

procedure TJoinedWork.ShowDone;
begin
  frmMain.Caption:= 'Joined';
end;

procedure TJoinedWork.Execute;
begin
  Synchronize(ShowDone);
end;

procedure TMonitorTimedWork.ShowDone;
begin
  frmMain.Caption:= 'MonitorTimed';
end;

procedure TMonitorTimedWork.Execute;
begin
  TMonitor.Enter(GMonitorTimed);
  Synchronize(ShowDone);
  TMonitor.Exit(GMonitorTimed);
end;

procedure TNeverMadeWork.ShowDone;
begin
  frmMain.Caption:= 'NeverMade';
end;

procedure TNeverMadeWork.Execute;
begin
  GNeverMade.Enter;
  Synchronize(ShowDone);
  GNeverMade.Leave;
end;

procedure TObjectsWork.ShowDone;
begin
  frmMain.Caption:= 'Objects';
end;

procedure TObjectsWork.Execute;
begin
  Box.Lock.Enter;
  Synchronize(ShowDone);
  Box.Lock.Leave;
end;

procedure TAwareWork.ShowDone;
begin
  frmMain.Caption:= 'Aware';
end;

procedure TAwareWork.Execute;
begin
  GAware.Enter;
  Synchronize(ShowDone);
  GAware.Leave;
end;

procedure TLocalWork.ShowDone;
begin
  frmMain.Caption:= 'Local';
end;

procedure TLocalWork.Execute;
begin
  LocalNeed(Self);
end;

procedure TSameNameWork.ShowDone;
begin
  frmMain.Caption:= 'SameName';
end;

procedure TSameNameWork.Execute;
begin
  uLocks.GSame.Enter;
  Synchronize(ShowDone);
  uLocks.GSame.Leave;
end;

procedure TIdleWork.ShowDone;
begin
  frmMain.Caption:= 'Idle';
end;

procedure TIdleWork.Execute;
begin
  GIdle.Enter;
  Synchronize(ShowDone);
  GIdle.Leave;
end;

procedure TIdleTaker.Execute;
begin
  GIdle.Enter;
  GIdle.Leave;
end;

end.
