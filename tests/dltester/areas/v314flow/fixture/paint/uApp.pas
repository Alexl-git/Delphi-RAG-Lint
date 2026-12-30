unit uApp;

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, Vcl.Forms, Vcl.AppEvnts, uQuiet;

const
  WM_WORK = WM_USER + 7;

type
  TfrmApp = class(TForm)
    aevMain: TApplicationEvents;
    procedure FormCreate(Sender: TObject);
    procedure aevMainMessage(var Msg: tagMSG; var Handled: Boolean);
  private
    procedure SeeMessage(var Msg: TMsg; var Handled: Boolean);
    procedure WMWork(var Msg: TMessage); message WM_WORK;
  protected
    procedure Paint; override;
  public
    procedure PostWork;
    procedure SendWork;
    procedure PostToThread;
    procedure Pump;
    procedure PumpOne;
    procedure ShowQuiet;
    procedure Redraw;
  end;

var
  frmApp: TfrmApp;

implementation

{$R *.dfm}

procedure TfrmApp.FormCreate(Sender: TObject);
begin
  Application.OnMessage:= SeeMessage;
end;

procedure TfrmApp.aevMainMessage(var Msg: tagMSG; var Handled: Boolean);
begin
end;

procedure TfrmApp.SeeMessage(var Msg: TMsg; var Handled: Boolean);
begin
end;

procedure TfrmApp.WMWork(var Msg: TMessage);
begin
end;

procedure TfrmApp.Paint;
begin
  Canvas.TextOut(0, 0, 'own');
end;

procedure TfrmApp.PostWork;
begin
  PostMessage(Handle, WM_WORK, 0, 0);
end;

procedure TfrmApp.SendWork;
begin
  SendMessage(Handle, WM_WORK, 0, 0);
end;

procedure TfrmApp.PostToThread;
begin
  PostThreadMessage(12, WM_WORK, 0, 0);
end;

procedure TfrmApp.Pump;
begin
  Application.ProcessMessages;
end;

procedure TfrmApp.PumpOne;
begin
  Application.HandleMessage;
end;

procedure TfrmApp.ShowQuiet;
begin
  frmQuiet.ShowModal;
end;

procedure TfrmApp.Redraw;
begin
  Invalidate;
end;

end.
