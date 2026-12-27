unit uCaption;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TCaptionForm = class(TForm)
    OkFringe: TCheckBox;
    OkWordButton: TButton;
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
