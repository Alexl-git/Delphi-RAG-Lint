unit uInside;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TInside = class(TForm)
    procedure Arrange;
  end;

implementation

{$R *.dfm}

procedure TInside.Arrange;
begin
  Parent:= nil;
end;

end.
