unit uDlWorker;

{ v165 RC-B fixture: worker threads for waitfor-synchronize-deadlock. }

interface

uses
  System.Classes, System.SyncObjs;

type
  TDlWorker = class(TThread)
  private
    FStep: Integer;
    procedure UpdateUI;
    procedure DoStep;
  protected
    procedure Execute; override;
  end;

  TDlQueueWorker = class(TThread)
  private
    FStep: Integer;
    procedure UpdateUI;
  protected
    procedure Execute; override;
  end;

  TDlSelfFree = class(TThread)
  private
    FStep: Integer;
    procedure UpdateUI;
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

  { Waits for another thread, with and without the lock of the main thread. }
  TDlWaiter = class(TThread)
  private
    FInner: TDlWorker;
  protected
    procedure Execute; override;
  end;

var
  GDlLock: TCriticalSection;

implementation

procedure TDlWorker.UpdateUI;
begin
  FStep:= 0;
end;

procedure TDlWorker.DoStep;
begin
  Inc(FStep);
  Synchronize(UpdateUI);
end;

procedure TDlWorker.Execute;
begin
  while not Terminated do
    DoStep;
end;

procedure TDlQueueWorker.UpdateUI;
begin
  FStep:= 0;
end;

procedure TDlQueueWorker.Execute;
begin
  while not Terminated do
    Queue(UpdateUI);
end;

constructor TDlSelfFree.Create;
begin
  inherited Create(True);
  FreeOnTerminate:= True;
end;

procedure TDlSelfFree.UpdateUI;
begin
  FStep:= 0;
end;

procedure TDlSelfFree.Execute;
begin
  Synchronize(UpdateUI);
end;

procedure TDlWaiter.Execute;
begin
  FInner:= TDlWorker.Create(False);
  FInner.WaitFor;
  GDlLock.Enter;
  try
    FInner.WaitFor; // FIRE waitfor-synchronize-deadlock
  finally
    GDlLock.Leave;
  end;
end;

end.