unit uGrown;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TGrown = class(TForm)
    procedure Arrange;
  end;

implementation

{$R *.dfm}

procedure TGrown.Arrange;
begin
  Width:= 900;
end;

end.
