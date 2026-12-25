unit uMain;

interface

uses
  Windows, Messages, Classes, Forms, StdCtrls, SyncObjs, uWork;

type
  TfrmMain = class(TForm)
    btnPlain: TButton;
    btnGuarded: TButton;
    btnApi: TButton;
    btnDeep: TButton;
    btnMonitor: TButton;
    btnThread: TButton;
    btnField: TButton;
    btnStatic: TButton;
    btnQueued: TButton;
    btnPosted: TButton;
    btnReleased: TButton;
    btnOther: TButton;
    btnTried: TButton;
    btnTimed: TButton;
    btnJoined: TButton;
    btnMonitorTimed: TButton;
    btnNeverMade: TButton;
    btnObjects: TButton;
    btnAware: TButton;
    btnLocal: TButton;
    btnSameName: TButton;
    btnIdle: TButton;
    procedure FormCreate(Sender: TObject);
    procedure btnPlainClick(Sender: TObject);
    procedure btnGuardedClick(Sender: TObject);
    procedure btnApiClick(Sender: TObject);
    procedure btnDeepClick(Sender: TObject);
    procedure btnMonitorClick(Sender: TObject);
    procedure btnThreadClick(Sender: TObject);
    procedure btnFieldClick(Sender: TObject);
    procedure btnStaticClick(Sender: TObject);
    procedure btnQueuedClick(Sender: TObject);
    procedure btnPostedClick(Sender: TObject);
    procedure btnReleasedClick(Sender: TObject);
    procedure btnOtherClick(Sender: TObject);
    procedure btnTriedClick(Sender: TObject);
    procedure btnTimedClick(Sender: TObject);
    procedure btnJoinedClick(Sender: TObject);
    procedure btnMonitorTimedClick(Sender: TObject);
    procedure btnNeverMadeClick(Sender: TObject);
    procedure btnObjectsClick(Sender: TObject);
    procedure btnAwareClick(Sender: TObject);
    procedure btnLocalClick(Sender: TObject);
    procedure btnSameNameClick(Sender: TObject);
    procedure btnIdleClick(Sender: TObject);
  private
    FThread: TThreadWork;
    FTimed: TTimedWork;
    FJoined: TJoinedWork;
    FBoxA: TBox;
    FBoxB: TBox;
    procedure LockDeep;
    procedure LocalLock;
  public
    FLock: TCriticalSection;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  uLocks, uOther;

{$R *.DFM}

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  FLock:= TCriticalSection.Create;
  FBoxA:= TBox.Create;
  FBoxB:= TBox.Create;
  TPlainWork.Create(False);
  TGuardedWork.Create(False);
  TApiWork.Create(False);
  TDeepWork.Create(False);
  TMonitorWork.Create(False);
  FThread:= TThreadWork.Create(False);
  TFieldWork.Create(False);
  TStaticWork.Create(False);
  TQueuedWork.Create(False);
  TPostedWork.Create(False);
  TReleasedWork.Create(False);
  TOtherWork.Create(False);
  TTriedWork.Create(False);
  FTimed:= TTimedWork.Create(False);
  FJoined:= TJoinedWork.Create(False);
  TMonitorTimedWork.Create(False);
  TObjectsWork.Create(False);
  TAwareWork.Create(False);
  TLocalWork.Create(False);
  TSameNameWork.Create(False);
  TIdleWork.Create(False);
  TIdleTaker.Create(False);
end;

procedure TfrmMain.LockDeep;
begin
  GDeep.Enter; // WAIT Deep
  GDeep.Leave;
end;

procedure TfrmMain.LocalLock;
var
  L: TCriticalSection;
begin
  L:= TCriticalSection.Create;
  L.Enter;
  L.Leave;
end;

procedure TfrmMain.btnPlainClick(Sender: TObject);
begin
  GPlain.Enter; // WAIT Plain
  GPlain.Leave;
end;

procedure TfrmMain.btnGuardedClick(Sender: TObject);
begin
  GGuarded.Acquire; // WAIT Guarded
  try
    Caption:= 'a';
  finally
    GGuarded.Release;
  end;
end;

procedure TfrmMain.btnApiClick(Sender: TObject);
begin
  EnterCriticalSection(GApi); // WAIT Api
  LeaveCriticalSection(GApi);
end;

procedure TfrmMain.btnDeepClick(Sender: TObject);
begin
  LockDeep;
end;

procedure TfrmMain.btnMonitorClick(Sender: TObject);
begin
  TMonitor.Enter(GMonitor); // WAIT Monitor
  TMonitor.Exit(GMonitor);
end;

procedure TfrmMain.btnThreadClick(Sender: TObject);
begin
  WaitForSingleObject(FThread.Handle, INFINITE); // WAIT Thread
end;

procedure TfrmMain.btnFieldClick(Sender: TObject);
begin
  FLock.Enter; // WAIT Field
  FLock.Leave;
end;

procedure TfrmMain.btnStaticClick(Sender: TObject);
begin
  GStatic.Enter; // WAIT Static
  GStatic.Leave;
end;

procedure TfrmMain.btnQueuedClick(Sender: TObject);
begin
  GQueued.Enter;
  GQueued.Leave;
end;

procedure TfrmMain.btnPostedClick(Sender: TObject);
begin
  GPosted.Enter;
  GPosted.Leave;
end;

procedure TfrmMain.btnReleasedClick(Sender: TObject);
begin
  GReleased.Enter;
  GReleased.Leave;
end;

procedure TfrmMain.btnOtherClick(Sender: TObject);
begin
  GOther.Enter;
  GOther.Leave;
end;

procedure TfrmMain.btnTriedClick(Sender: TObject);
begin
  if GTried.TryEnter then GTried.Leave;
end;

procedure TfrmMain.btnTimedClick(Sender: TObject);
begin
  WaitForSingleObject(FTimed.Handle, 1000);
end;

procedure TfrmMain.btnJoinedClick(Sender: TObject);
begin
  FJoined.WaitFor;
end;

procedure TfrmMain.btnMonitorTimedClick(Sender: TObject);
begin
  if TMonitor.Enter(GMonitorTimed, 100) then TMonitor.Exit(GMonitorTimed);
end;

procedure TfrmMain.btnNeverMadeClick(Sender: TObject);
begin
  GNeverMade.Enter;
  GNeverMade.Leave;
end;

procedure TfrmMain.btnObjectsClick(Sender: TObject);
begin
  FBoxA.Lock.Enter;
  FBoxA.Lock.Leave;
end;

procedure TfrmMain.btnAwareClick(Sender: TObject);
begin
  if GetCurrentThreadId = MainThreadID then Exit;
  GAware.Enter;
  GAware.Leave;
end;

procedure TfrmMain.btnLocalClick(Sender: TObject);
begin
  LocalLock;
end;

procedure TfrmMain.btnSameNameClick(Sender: TObject);
begin
  uOther.GSame.Enter;
  uOther.GSame.Leave;
end;

procedure TfrmMain.btnIdleClick(Sender: TObject);
begin
  Caption:= 'b';
end;

end.
