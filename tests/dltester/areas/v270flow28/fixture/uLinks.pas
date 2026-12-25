unit uLinks;

interface

uses
  Windows, Messages, Classes, Controls, Forms, StdCtrls, ExtCtrls, uOrders;

const
  APP_REFRESH_LOCAL = WM_USER + 50;

type
  TfrmLinks = class(TForm)
    tmrOff: TTimer;
    tmrOn: TTimer;
    tmrNoHandler: TTimer;
    btnGo: TButton;
    memLog: TMemo;
    procedure tmrOffTimer(Sender: TObject);
    procedure tmrOnTimer(Sender: TObject);
  private
    FCode: TTimer;
    FMsg: Integer;
    FOnDone: TNotifyEvent;
    procedure CodeTimer(Sender: TObject);
    procedure AppRefresh(var Msg: TMessage); message APP_REFRESH_LOCAL;
    procedure WMCloseLocal(var Msg: TMessage); message WM_CLOSE;
    procedure DoneHere(Sender: TObject);
  public
    procedure SendNamed;
    procedure SendPerform;
    procedure SendPerformOther(AOrders: TfrmOrders);
    procedure SendByValue;
    procedure SendInherited(AOrders: TfrmOrdersEx);
    procedure SendCast(Sender: TObject);
    procedure SendUnknownWindow(AWnd: HWND);
    procedure SendRunTimeNumber;
    procedure SendToMemo;
    procedure SendDead;
    procedure SendNoHandler;
    procedure SendUnknownNoHandler(AWnd: HWND);
    procedure SendToControl(AWnd: HWND);
    procedure SendInWith;
    procedure SendHandleInLocal;
    procedure TimerOff;
    procedure TimerOn;
    procedure TimerOnByExpression(AOn: Boolean);
    procedure TimerIntervalOnly;
    procedure TimerIntervalZero;
    procedure TimerIntervalRunning;
    procedure TimerWith;
    procedure TimerInCode;
    procedure TimerWithoutHandler;
    procedure TimerFound;
    procedure TimerLocal;
    procedure FireEvent;
    procedure CallHandler;
    procedure FireOwnEvent;
    procedure InLoop;
  published
    procedure FormResize(Sender: TObject);
  end;


procedure StartWith(Self: TfrmLinks);

var
  frmLinks: TfrmLinks;

implementation

uses
  uWork;

{$R *.DFM}

procedure TfrmLinks.tmrOffTimer(Sender: TObject);
begin
  LogLine('off');
end;

procedure TfrmLinks.tmrOnTimer(Sender: TObject);
begin
  LogLine('on');
end;

procedure TfrmLinks.CodeTimer(Sender: TObject);
begin
  LogLine('code');
end;

procedure TfrmLinks.AppRefresh(var Msg: TMessage);
begin
  LogLine('refresh');
end;

procedure TfrmLinks.WMCloseLocal(var Msg: TMessage);
begin
  LogLine('close');
end;

procedure TfrmLinks.DoneHere(Sender: TObject);
begin
  LogLine('done');
end;

procedure TfrmLinks.SendNamed;
begin
  PostMessage(Self.Handle, APP_REFRESH_LOCAL, 0, 0);
end;

procedure TfrmLinks.SendPerform;
begin
  Perform(APP_REFRESH_LOCAL, 0, 0);
end;

procedure TfrmLinks.SendPerformOther(AOrders: TfrmOrders);
begin
  AOrders.Perform(WM_USER + 6, 0, 0);
end;

procedure TfrmLinks.SendByValue;
begin
  SendMessage(Handle, $10, 0, 0);
end;

procedure TfrmLinks.SendInherited(AOrders: TfrmOrdersEx);
begin
  SendMessage(AOrders.Handle, WM_USER+20, 0, 0);
end;

procedure TfrmLinks.SendCast(Sender: TObject);
begin
  PostMessage((Sender as TfrmOrders).Handle, WM_USER+6, 0, 0);
  PostMessage(TfrmOrders(Sender).Handle, WM_USER+20, 0, 0);
end;

procedure TfrmLinks.SendUnknownWindow(AWnd: HWND);
begin
  PostMessage(AWnd, WM_USER+6, 0, 0);
end;

procedure TfrmLinks.SendRunTimeNumber;
begin
  PostMessage(Handle, FMsg, 0, 0);
end;

procedure TfrmLinks.SendToMemo;
begin
  SendMessage(memLog.Handle, WM_CLOSE, 0, 0);
end;

procedure TfrmLinks.SendDead;
begin
  Exit;
  PostMessage(Handle, WM_CLOSE, 0, 0);
end;

procedure TfrmLinks.SendNoHandler;
begin
  PostMessage(Handle, WM_USER+99, 0, 0);
end;

procedure TfrmLinks.SendUnknownNoHandler(AWnd: HWND);
begin
  PostMessage(AWnd, WM_USER+99, 0, 0);
end;

procedure TfrmLinks.SendToControl(AWnd: HWND);
begin
  SendMessage(AWnd, EM_SETSEL, 0, 0);
end;

procedure TfrmLinks.SendInWith;
begin
  with frmOrders do
    PostMessage(Handle, WM_USER+6, 0, 0);
end;

procedure TfrmLinks.SendHandleInLocal;
var
  H: HWND;
begin
  H:= frmOrders.Handle;
  PostMessage(H, WM_USER+6, 0, 0);
end;

procedure TfrmLinks.TimerOff;
begin
  tmrOff.Enabled:= False;
end;

procedure TfrmLinks.TimerOn;
begin
  tmrOff.Enabled:= True;
end;

procedure TfrmLinks.TimerOnByExpression(AOn: Boolean);
begin
  tmrOff.Enabled:= AOn;
end;

procedure TfrmLinks.TimerIntervalOnly;
begin
  tmrOff.Interval:= 700;
end;

procedure TfrmLinks.TimerIntervalZero;
begin
  tmrOn.Interval:= 0;
end;

procedure TfrmLinks.TimerIntervalRunning;
begin
  tmrOn.Interval:= 250;
end;

procedure TfrmLinks.TimerWith;
begin
  with tmrOff do
  begin
    Interval:= 300;
    Enabled:= True;
  end;
end;

procedure TfrmLinks.TimerInCode;
begin
  FCode:= TTimer.Create(Self);
  FCode.Interval:= 50;
  FCode.OnTimer:= CodeTimer;
  FCode.Enabled:= True;
end;

procedure TfrmLinks.TimerWithoutHandler;
begin
  tmrNoHandler.Enabled:= True;
end;

procedure TfrmLinks.TimerFound;
begin
  if FindComponent('tmrOff') <> nil then
    TTimer(FindComponent('tmrOff')).Enabled:= True;
end;

procedure TfrmLinks.TimerLocal;
var
  T: TTimer;
begin
  T:= tmrOff;
  T.Enabled:= True;
end;

procedure TfrmLinks.FireEvent;
begin
  FOnDone:= DoneHere;
  if Assigned(FOnDone) then FOnDone(Self);
  tmrOff.OnTimer(Self);
end;

procedure TfrmLinks.FormResize(Sender: TObject);
begin
  LogLine('resize');
end;

procedure TfrmLinks.FireOwnEvent;
begin
  OnResize(Self);
end;

procedure TfrmLinks.InLoop;
begin
  while FMsg > 0 do LogLine('loop');
end;

procedure StartWith(Self: TfrmLinks);
begin
  with Self do tmrOff.Enabled:= True;
end;

procedure TfrmLinks.CallHandler;
begin
  tmrOffTimer(nil);
end;

end.
