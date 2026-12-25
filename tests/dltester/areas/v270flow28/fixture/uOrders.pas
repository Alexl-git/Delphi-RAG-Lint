unit uOrders;

interface

uses
  Windows, Messages, Classes, Controls, Forms, ExtCtrls;

type
  { Same message number and same timer name as the other forms. }
  TfrmOrders = class(TForm)
    Timer1: TTimer;
    procedure Timer1Timer(Sender: TObject);
  private
    procedure WMUser6(var Msg: TMessage); message WM_USER+6;
  protected
    procedure BaseRefresh(var Msg: TMessage); message WM_USER+20;
  end;

  TfrmOrdersEx = class(TfrmOrders)
  end;

var
  frmOrders: TfrmOrders;

implementation

uses
  uWork;

{$R *.DFM}

procedure TfrmOrders.Timer1Timer(Sender: TObject);
begin
  LogLine('orders timer');
end;

procedure TfrmOrders.WMUser6(var Msg: TMessage);
begin
  LogLine('orders message');
end;

procedure TfrmOrders.BaseRefresh(var Msg: TMessage);
begin
  LogLine('orders refresh');
end;

end.
