unit uMain;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TMainForm = class(TForm)
    LblFits: TLabel;
    LblCut: TLabel;
    LblRoom: TLabel;
    LblOwn: TLabel;
    LblCode: TLabel;
    procedure Fill;
  end;

implementation

{$R *.dfm}

procedure TMainForm.Fill;
begin
  LblCode.Caption := 'Short';
end;

end.
