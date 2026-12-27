unit uResize;

{ The form sets its own size and moves a button of another form. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.DBCGrids, uSizeable;

type
  TResizeForm = class(TForm)
    OkSelf: TButton;
    procedure Arrange;
  end;

var
  ResizeForm: TResizeForm;

implementation

{$R *.dfm}

procedure TResizeForm.Arrange;
begin
  ClientWidth:= 700;
  Sizeable.OkOtherUnit.Top:= 8;
end;

end.
