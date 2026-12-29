unit uAbsent;

{ Fonts that are on no PC, and names that Windows or the VCL replaces. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TAbsentForm = class(TForm)
    HitAbsent: TLabel;
    procedure FormCreate(Sender: TObject);
  end;

implementation

uses
  Winapi.Windows;

{$R *.dfm}

procedure TAbsentForm.FormCreate(Sender: TObject);
begin
  AddFontResource('OwnFont.ttf');
  HitAbsent.Font.Name := 'No Such Font 312';
  if Screen.Fonts.IndexOf('Asked Font 312') >= 0 then
    HitAbsent.Font.Name := 'Asked Font 312';
end;

end.