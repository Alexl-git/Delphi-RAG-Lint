unit uPairs;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TPairForm = class(TForm)
    HitBack: TEdit;
    HitText: TEdit;
    HitSurface: TPanel;
    InsideLabel: TLabel;
    OkBoth: TEdit;
    OkMiddle: TEdit;
    OkCode: TEdit;
    OkRed: TEdit;
    OkSystem: TEdit;
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TPairForm.FormShow(Sender: TObject);
begin
  OkCode.Font.Color:= clRed;
end;

end.
