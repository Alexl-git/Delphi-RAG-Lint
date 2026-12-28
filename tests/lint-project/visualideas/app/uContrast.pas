unit uContrast;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls;

type
  TContrastForm = class(TForm)
    HitYellow: TLabel;
    HitDark: TPanel;
    HitOnDark: TLabel;
    HitBox: TEdit;
    OkRed: TLabel;
    OkCode: TLabel;
    OkPicture: TImage;
    OkOnPicture: TLabel;
    OkSign: TLabel;
    OkThemed: TPanel;
    OkOnThemed: TLabel;
    OkNone: TLabel;
    OkWhiteBox: TEdit;
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TContrastForm.FormShow(Sender: TObject);
begin
  OkCode.Font.Color:= 0;
end;

end.
