unit uOpen;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TOpen = class(TForm)
    OkMovedHere: TEdit;
    procedure Arrange;
  end;

implementation

{$R *.dfm}

procedure TOpen.Arrange;
begin
  OkMovedHere.Left:= 8;
end;

end.
