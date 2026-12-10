unit XuOther;

{ v152 UNCONN cross-unit fixture, 1.68 G-69: a second form with a control of the SAME name as
  XuBase.btnXuHomonym. Its own code uses its own control; that use must not hide the dead
  control of XuBase (the index resolves this reference to TXuOther.btnXuHomonym). }

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TXuOther = class(TForm)
    btnXuHomonym: TButton;
    procedure Poke;
  end;

implementation

{$R *.dfm}

procedure TXuOther.Poke;
begin
  btnXuHomonym.Caption:= 'used here';
end;

end.