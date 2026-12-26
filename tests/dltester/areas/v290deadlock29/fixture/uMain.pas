unit uMain;

interface

uses
  Windows, Classes, Forms, StdCtrls, SyncObjs, uLocks, uWork;

type
  TfrmMain = class(TForm)
    btnPlain: TButton;
    btnEnded: TButton;
    btnOrder: TButton;
    btnNested: TButton;
    btnQueued: TButton;
    btnServed: TButton;
    btnGated: TButton;
    btnAlone: TButton;
    btnBoxes: TButton;
    btnTls: TButton;
    btnTell: TButton;
    procedure FormCreate(Sender: TObject);
    procedure btnPlainClick(Sender: TObject);
    procedure btnEndedClick(Sender: TObject);
    procedure btnOrderClick(Sender: TObject);
    procedure btnNestedClick(Sender: TObject);
    procedure btnQueuedClick(Sender: TObject);
    procedure btnServedClick(Sender: TObject);
    procedure btnGatedClick(Sender: TObject);
    procedure btnAloneClick(Sender: TObject);
    procedure btnBoxesClick(Sender: TObject);
    procedure btnTlsClick(Sender: TObject);
    procedure btnTellClick(Sender: TObject);
  private
    FEnded: TEndedWork;
    FServed: TServedWork;
    FStoreA: TStore;
    FStoreB: TStore;
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.DFM}

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  SetHandlers;
  FStoreA:= TStore.Create;
  FStoreB:= TStore.Create;
  TPlainWork.Create(False);
  FEnded:= TEndedWork.Create(False);
  TOrderWork.Create(False);
  TNestedWork.Create(False);
  TQueuedWork.Create(False);
  FServed:= TServedWork.Create(False);
  TGatedWork.Create(False);
  TBoxesWork.Create(False);
  TTlsWork.Create(False);
end;

procedure TfrmMain.btnPlainClick(Sender: TObject);
begin
  GPlain.Enter; // WAIT Plain
  GPlain.Leave;
end;

procedure TfrmMain.btnEndedClick(Sender: TObject);
begin
  WaitForSingleObject(FEnded.Handle, INFINITE); // WAIT Ended
end;

procedure TfrmMain.btnOrderClick(Sender: TObject);
begin
  GOrderA.Enter;
  GOrderB.Enter; // WAIT Order
  GOrderB.Leave;
  GOrderA.Leave;
end;

procedure TfrmMain.btnNestedClick(Sender: TObject);
begin
  GNested.Enter;
  GNested.Enter;
  GNested.Leave;
  GNested.Leave;
end;

procedure TfrmMain.btnQueuedClick(Sender: TObject);
begin
  GQueued.Enter;
  GQueued.Leave;
end;

{ Serves Synchronize until the worker is done. }
procedure TfrmMain.btnServedClick(Sender: TObject);
begin
  while not FServed.IsDone do CheckSynchronize(10);
end;

procedure TfrmMain.btnGatedClick(Sender: TObject);
begin
  GGate.Enter;
  GGatedA.Enter;
  GGatedB.Enter;
  GGatedB.Leave;
  GGatedA.Leave;
  GGate.Leave;
end;

{ Both orders, one thread. }
procedure TfrmMain.btnAloneClick(Sender: TObject);
begin
  GAloneA.Enter;
  GAloneB.Enter; // WAIT Alone
  GAloneB.Leave;
  GAloneA.Leave;
  GAloneB.Enter;
  GAloneA.Enter;
  GAloneA.Leave;
  GAloneB.Leave;
end;

procedure TfrmMain.btnBoxesClick(Sender: TObject);
begin
  FStoreA.Copy;
end;

{ Every thread has its own two locks. }
procedure TfrmMain.btnTlsClick(Sender: TObject);
begin
  GTlsA.Enter;
  GTlsB.Enter;
  GTlsB.Leave;
  GTlsA.Leave;
end;

procedure TfrmMain.btnTellClick(Sender: TObject);
begin
  Quiet('a');
  Loud('b');
  Nobody('c');
  Given(procedure begin Caption:= 'd'; end);
  LoudListFirst;
end;

end.