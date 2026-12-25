unit uMsg;

interface

uses
  Winapi.Messages, Vcl.Controls;

type
  TBox = class(TWinControl)
  private
    procedure CMExit(var pMessage: TMessage); message CM_EXIT;
    procedure CMEnter(var pMessage: TMessage); message CM_ENTER;
    procedure WMSize(var pMessage: TMessage); message WM_SIZE;
  end;
  TOther = class(TWinControl)
  private
    procedure CMExit(var pMessage: TMessage); message CM_EXIT;
  end;

implementation

procedure TBox.CMExit(var pMessage: TMessage);
begin
  Invalidate;
  DoExit;
end;

procedure TBox.CMEnter(var pMessage: TMessage);
begin
  DoEnter;
end;

procedure TBox.WMSize(var pMessage: TMessage); // HIT
begin
  DoExit;
end;

procedure TOther.CMExit(var pMessage: TMessage); // HIT
begin
  Invalidate;
end;

end.