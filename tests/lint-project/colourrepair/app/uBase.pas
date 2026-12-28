unit uBase;

interface

uses
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TBaseForm = class(TForm)
    StayPanel: TPanel;
    FixBase: TEdit;
    StayBase: TEdit;
    procedure Paint(pColour: TColor); reintroduce;
  end;

var
  BaseForm: TBaseForm;

implementation

{$R *.dfm}

procedure TBaseForm.Paint(pColour: TColor);
begin
  StayBase.Color:= pColour;
end;


end.
