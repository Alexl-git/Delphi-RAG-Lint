unit uStay;

interface

uses
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TStayForm = class(TForm)
    StayYellow: TEdit;
    StaySilver: TEdit;
    StayErrorEdit: TEdit;
    StayDrawn: TListBox;
    StayLine: TPanel;
    procedure StayDrawnDrawItem(Control: TWinControl; Index: Integer);
  end;

var
  StayForm: TStayForm;

implementation

{$R *.dfm}

procedure TStayForm.StayDrawnDrawItem(Control: TWinControl; Index: Integer);
begin
end;


end.
