unit uText;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, cxLabel;

type
  { draws its text in its own way }
  TPaintedLabel = class(TLabel)
  end;
  TTextForm = class(TForm)
    OkHeir: TPaintedLabel;
    OkBinding: TLabel;
    OkCxCentre: TcxLabel;
    HitCxCentre: TcxLabel;
    OkCxMiddle: TcxLabel;
    HitCxLow: TcxLabel;
    OkCxWord: TcxLabel;
    HitCxWord: TcxLabel;
    HitWord: TLabel;
    OkClock: TLabel;
    HitWidth: TLabel;
    HitLines: TLabel;
    HitRows: TLabel;
    HitFont: TLabel;
    HitNamesake: TLabel;
    HitAligned: TLabel;
    OkInHidden: TLabel;
    OkFits: TLabel;
    OkAuto: TLabel;
    OkBlanks: TLabel;
    OkPlaceholder: TLabel;
    OkHidden: TLabel;
    OkNoFont: TLabel;
    OkInCode: TLabel;
    HitFontInCode: TLabel;
    OkWith: TLabel;
    OkHanded: TLabel;
    OkFromOther: TLabel;
    OkDots: TLabel;
    OkNoLetter: TLabel;
    OkNoSize: TLabel;
    HitStatic: TStaticText;
    HitCx, OkTurned: TcxLabel;
    Narrow, HiddenBox: TGroupBox;
  public
    procedure Fill(const AText: string);
  end;

var
  TextForm: TTextForm;

procedure Translate(ALabel: TLabel);

implementation

{$R *.dfm}

procedure Translate(ALabel: TLabel);
begin
  ALabel.Caption := '';
end;

procedure TTextForm.Fill(const AText: string);
begin
  { HitWidth.Caption := a comment is no code }
  OkInCode.Caption := AText;
  (FindComponent(Name) as TLabel).Caption:= Name; { so any label can have any text }
  Self.HitFontInCode.Font.Height := -8;
  with OkWith do
    Caption := AText;
  Translate(OkHanded);
  if HitWidth.Caption = AText then
    HitWidth.Visible := True;
end;

end.
