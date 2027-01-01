unit uMain;

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, System.Threading, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  uMsgs, uPump;

type
  TfrmMain = class(TForm)
    tmrAuto: TTimer;
    tmrOff: TTimer;
    tmrHeld: TTimer;
    btnGo: TButton;
    pbView: TPaintBox;
    procedure tmrAutoTimer(Sender: TObject);
    procedure tmrOffTimer(Sender: TObject);
    procedure tmrHeldTimer(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure btnGoClick(Sender: TObject);
    procedure pbViewPaint(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    FPeer: HWND;
    procedure WMTick(var Msg: TMessage); message WM_TICK;
    procedure WMStop(var Msg: TMessage); message WM_STOP;
    procedure LastStep;
  public
    procedure RememberPeer;
    procedure TellPeer;
    procedure TabRect(var Message: TMessage); message TCM_ADJUSTRECT;
    procedure SendTab;
    procedure PostLocal;
    procedure PostParam(AMsg: UINT);
    procedure PostEither(AFlag: Boolean);
    procedure PostChanged;
    procedure RunTask;
    procedure PostActive;
    procedure PostFound;
    procedure PaintRect;
    procedure Unused;
  end;

var
  frmMain: TfrmMain;

procedure OpenMain;

implementation

procedure Pick(var AMsg: UINT);
begin
  AMsg:= AMsg + 1;
end;

{$R *.dfm}

procedure OpenMain;
begin
  frmMain:= TfrmMain.Create(nil);
end;

procedure TfrmMain.tmrAutoTimer(Sender: TObject);
begin
  PostMessage(Handle, WM_TICK, 0, 0);
end;

procedure TfrmMain.tmrOffTimer(Sender: TObject);
begin
  LastStep;
end;

procedure TfrmMain.tmrHeldTimer(Sender: TObject);
begin
  Beep;
end;

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  tmrHeld.Enabled:= False;
end;

procedure TfrmMain.WMTick(var Msg: TMessage);
begin
  tmrOff.Enabled:= True;
end;

procedure TfrmMain.WMStop(var Msg: TMessage);
begin
  tmrOff.Enabled:= False;
end;

procedure TfrmMain.LastStep;
begin
  Beep;
end;

procedure TfrmMain.btnGoClick(Sender: TObject);
begin
  LastStep;
end;

procedure TfrmMain.pbViewPaint(Sender: TObject);
begin
  Beep;
end;

procedure TfrmMain.FormShow(Sender: TObject);
begin
  RememberPeer;
end;

procedure TfrmMain.RememberPeer;
begin
  FPeer:= frmMain.Handle;
end;

procedure TfrmMain.TellPeer;
begin
  PostMessage(FPeer, WM_TICK, 0, 0);
end;

procedure TfrmMain.TabRect(var Message: TMessage);
begin
  Beep;
end;

procedure TfrmMain.SendTab;
begin
  SendMessage(Handle, TCM_ADJUSTRECT, 0, 0);
end;

procedure TfrmMain.PostLocal;
var
  LMsg: UINT;
begin
  LMsg:= WM_TICK;
  PostMessage(Handle, LMsg, 0, 0);
end;

procedure TfrmMain.PostParam(AMsg: UINT);
begin
  PostMessage(Handle, AMsg, 0, 0);
end;

procedure TfrmMain.PostEither(AFlag: Boolean);
var
  LMsg: UINT;
begin
  if AFlag then LMsg:= WM_TICK
  else LMsg:= WM_STOP;
  PostMessage(Handle, LMsg, 0, 0);
end;

procedure TfrmMain.PostChanged;
var
  LMsg: UINT;
begin
  LMsg:= WM_TICK;
  Pick(LMsg);
  PostMessage(Handle, LMsg, 0, 0);
end;

procedure TfrmMain.RunTask;
begin
  TTask.Run(LastStep);
end;

procedure TfrmMain.PostActive;
begin
  PostMessage(Screen.ActiveForm.Handle, WM_TICK, 0, 0);
end;

procedure TfrmMain.PostFound;
begin
  PostMessage(FindWindow('TfrmMain', nil), WM_TICK, 0, 0);
end;

procedure TfrmMain.PaintRect;
begin
  InvalidateRect(Handle, nil, False);
end;

procedure TfrmMain.Unused;
begin
end;

end.
