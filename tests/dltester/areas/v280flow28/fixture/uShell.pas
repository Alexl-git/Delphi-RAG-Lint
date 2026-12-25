unit uShell;

interface

uses
  Windows, Messages, SysUtils, Classes, Controls, Forms, StdCtrls, ActnList;

type
  TfrmShell = class(TForm)
    btnRun: TButton;
    actList: TActionList;
    actPrint: TAction;
    procedure btnRunClick(Sender: TObject);
    procedure actPrintExecute(Sender: TObject);
  public
    procedure WorkerDone(Sender: TObject);
    procedure Refreshed;
    procedure ShowAny(AForm: TForm);
    procedure StartWhen(ASuspended: Boolean);
    procedure CreateDialog;
    procedure CreateByApp;
    procedure CreateEx;
    procedure CreatePlain;
    procedure ShowModally;
    procedure ShowIt;
    procedure MakeVisible;
    procedure HideIt;
    procedure ShowButton;
    procedure FreeIt;
    procedure NilIt;
    procedure ReleaseIt;
    procedure BaseLocal;
    procedure WithDialog;
    procedure StartWorker;
    procedure StartSuspended;
    procedure StartResumed;
    procedure FreeWorker;
    procedure PlayerResume;
    procedure QueueLambda;
    procedure SyncOther;
    procedure OpenRemote;
    procedure ClickRun;
    procedure RunAction;
  end;

var
  frmShell: TfrmShell;

implementation

uses
  uDialog, uDialogEx, uPlain, uData, uWorker, uLog;

{$R *.DFM}

procedure TfrmShell.btnRunClick(Sender: TObject);
begin
  LogLine('run');
end;

procedure TfrmShell.actPrintExecute(Sender: TObject);
begin
  LogLine('print');
end;

procedure TfrmShell.WorkerDone(Sender: TObject);
begin
  LogLine('done');
end;

procedure TfrmShell.Refreshed;
begin
  LogLine('refreshed');
end;

procedure TfrmShell.ShowAny(AForm: TForm);
begin
  AForm.ShowModal;
end;

procedure TfrmShell.StartWhen(ASuspended: Boolean);
begin
  TWorker.Create(ASuspended);
end;

procedure TfrmShell.CreateDialog;
var
  F: TfrmDialog;
begin
  F:= TfrmDialog.Create(Application);
end;

procedure TfrmShell.CreateByApp;
begin
  Application.CreateForm(TfrmDialog, frmDialog);
end;

procedure TfrmShell.CreateEx;
begin
  frmDialogEx:= TfrmDialogEx.Create(Self);
  frmDialogEx.Show;
end;

procedure TfrmShell.CreatePlain;
begin
  frmPlain:= TfrmPlain.Create(Self);
  frmPlain.Show;
  frmPlain.Close;
end;

procedure TfrmShell.ShowModally;
begin
  frmDialog.ShowModal;
end;

procedure TfrmShell.ShowIt;
begin
  frmDialog.Show;
end;

procedure TfrmShell.MakeVisible;
begin
  frmDialog.Visible:= True;
end;

procedure TfrmShell.HideIt;
begin
  frmDialog.Visible:= False;
  btnRun.Visible:= True;
end;

procedure TfrmShell.ShowButton;
begin
  btnRun.Visible:= True;
  btnRun.Show;
end;

procedure TfrmShell.FreeIt;
begin
  frmDialog.Free;
end;

procedure TfrmShell.NilIt;
begin
  FreeAndNil(frmDialog);
end;

procedure TfrmShell.ReleaseIt;
begin
  frmDialog.Release;
end;

procedure TfrmShell.BaseLocal;
var
  F: TForm;
begin
  F:= TfrmDialog.Create(nil);
  F.ShowModal;
end;

procedure TfrmShell.WithDialog;
begin
  with frmDialog do ShowModal;
end;

procedure TfrmShell.StartWorker;
begin
  TWorker.Create(False);
end;

procedure TfrmShell.StartSuspended;
var
  W: TWorker;
begin
  W:= TWorker.Create(True);
end;

procedure TfrmShell.StartResumed;
var
  W: TWorker;
begin
  W:= TWorker.Create(True);
  W.OnTerminate:= WorkerDone;
  W.Resume;
end;

procedure TfrmShell.FreeWorker;
var
  W: TWorker;
begin
  W:= TWorker.Create(True);
  W.Free;
end;

procedure TfrmShell.PlayerResume;
var
  P: TPlayer;
begin
  P:= TPlayer.Create;
  P.Resume;
  P.Show;
end;

procedure TfrmShell.QueueLambda;
begin
  TThread.Queue(nil, procedure begin LogLine('x'); end);
end;

procedure TfrmShell.SyncOther;
begin
  TThread.Synchronize(nil, Refreshed);
end;

procedure TfrmShell.OpenRemote;
begin
  dmData.qryOrders.Open;
end;

procedure TfrmShell.ClickRun;
begin
  btnRun.Click;
end;

procedure TfrmShell.RunAction;
begin
  actPrint.Execute;
end;

end.
