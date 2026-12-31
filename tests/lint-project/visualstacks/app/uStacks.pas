unit uStacks;

{ A control whose name starts with Hit is the first of its stack that has no room; one that starts with Ok must not be reported. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TStacks = class(TForm)
    CodeSize: TPanel;
    Sho2: TPanel;
    procedure Arrange;
  end;

implementation

{$R *.dfm}

procedure TStacks.Arrange;
begin
  CodeSize.Height:= 200;
  Sho2.Visible:= False;
end;

end.
