unit uWork;

interface

uses
  Windows, Classes, SyncObjs, uLocks;

type
  TPlainWork = class(TThread)
  private
    procedure ShowDone;
    procedure Tell;
  public
    procedure Execute; override;
  end;

  TEndedWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TOrderWork = class(TThread)
  private
    procedure TakeA;
  public
    procedure Execute; override;
  end;

  TNestedWork = class(TThread)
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

  TServedWork = class(TThread)
  private
    procedure ShowDone;
  public
    IsDone: Boolean;
    procedure Execute; override;
  end;

  TGatedWork = class(TThread)
  public
    procedure Execute; override;
  end;

  TTlsWork = class(TThread)
  private
    procedure ShowDone;
  public
    procedure Execute; override;
  end;

  TBoxesWork = class(TThread)
  public
    Store: TStore;
    procedure Execute; override;
  end;

implementation

uses
  uMain;

procedure TPlainWork.ShowDone;
begin
  frmMain.Caption:= 'Plain';
end;

procedure TPlainWork.Tell;
begin
  Synchronize(ShowDone); // NEED Plain
end;

procedure TPlainWork.Execute;
begin
  GPlain.Enter; // HOLD Plain
  Tell;
  GPlain.Leave;
end;

procedure TEndedWork.ShowDone;
begin
  frmMain.Caption:= 'Ended';
end;

procedure TEndedWork.Execute;
begin
  Synchronize(ShowDone); // NEED Ended
end;

procedure TOrderWork.TakeA;
begin
  GOrderA.Enter; // NEED Order
  GOrderA.Leave;
end;

procedure TOrderWork.Execute;
begin
  GOrderB.Enter; // HOLD Order
  TakeA;
  GOrderB.Leave;
end;

{ Takes the lock twice, gives it back twice, then asks for the main thread. }
procedure TNestedWork.Execute;
begin
  GNested.Enter;
  GNested.Enter;
  GNested.Leave;
  GNested.Leave;
  Synchronize(ShowDone);
end;

procedure TNestedWork.ShowDone;
begin
  frmMain.Caption:= 'Nested';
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

procedure TServedWork.ShowDone;
begin
  frmMain.Caption:= 'Served';
end;

procedure TServedWork.Execute;
begin
  GServed.Enter;
  Synchronize(ShowDone);
  GServed.Leave;
  IsDone:= True;
end;

procedure TGatedWork.Execute;
begin
  GGate.Enter;
  GGatedB.Enter;
  GGatedA.Enter;
  GGatedA.Leave;
  GGatedB.Leave;
  GGate.Leave;
end;

procedure TTlsWork.ShowDone;
begin
  frmMain.Caption:= 'Tls';
end;

procedure TTlsWork.Execute;
begin
  GTlsB.Enter;
  Synchronize(ShowDone);
  GTlsA.Enter;
  GTlsA.Leave;
  GTlsB.Leave;
end;

procedure TBoxesWork.Execute;
begin
  Store.Back;
end;

end.