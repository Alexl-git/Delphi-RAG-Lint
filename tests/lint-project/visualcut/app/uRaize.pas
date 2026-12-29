unit uRaize;

interface

uses
  Vcl.Controls, Vcl.Forms, RzPanel, RzRadGrp, RzDBRGrp;

type
  TRaizeForm = class(TForm)
    HitRzGroup: TRzGroupBox;
    HitRzRadio: TRzRadioGroup;
    HitRzDBRadio: TRzDBRadioGroup;
    HitRzStandard: TRzGroupBox;
    HitRzFlat: TRzGroupBox;
    HitRzBanner: TRzGroupBox;
    HitRzCentre: TRzGroupBox;
    HitRzTopLine: TRzGroupBox;
    HitRzUnderline: TRzGroupBox;
    OkRzTopLine: TRzGroupBox;
    OkRzUnderline: TRzGroupBox;
    OkRzGroup: TRzGroupBox;
    OkRzRadio: TRzRadioGroup;
    OkRzCustom: TRzGroupBox;
    OkRzCheck: TRzGroupBox;
    OkRzCaptionFont: TRzGroupBox;
    OkRzCentreBanner: TRzGroupBox;
    OkRzStyleInCode: TRzGroupBox;
    procedure FormCreate(Sender: TObject);
  end;

var
  RaizeForm: TRaizeForm;

implementation

{$R *.dfm}

procedure TRaizeForm.FormCreate(Sender: TObject);
begin
  OkRzStyleInCode.GroupStyle:= gsCustom;
end;

end.
