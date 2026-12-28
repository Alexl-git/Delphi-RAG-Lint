unit uStay;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.ActnList;

type
  TStay = class(TForm)
    OkStays: TButton;
    procedure Init;
  end;

var
  Stay: TStay;

implementation

{$R *.dfm}

procedure TStay.Init;
begin
  Application.HintHidePause:= 20000;
end;

end.
