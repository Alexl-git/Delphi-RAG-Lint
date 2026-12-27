unit uCaption;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, cxCheckBox;

type
  TCaptionForm = class(TForm)
    OkFringe: TCheckBox;
    OkCxCheck: TcxCheckBox;
    HitCxCheck: TcxCheckBox;
    OkWordButton: TButton;
    HitWordButton: TButton;
    HitBitWord: TBitBtn;
    HitButton: TButton;
    HitButtonLines: TButton;
    HitCheck: TCheckBox;
    HitRadio: TRadioButton;
    HitNamesake: TButton;
    HitGroup: TGroupBox;
    OkButton: TButton;
    OkCheck: TCheckBox;
    OkGroup: TGroupBox;
    OkPicture: TButton;
    OkMenuButton: TButton;
    OkNotMeasured: TSpeedButton;
  end;

var
  CaptionForm: TCaptionForm;

implementation

{$R *.dfm}

end.
