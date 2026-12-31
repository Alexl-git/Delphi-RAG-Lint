program Texts;

uses
  Vcl.Forms,
  uTextBase in 'uTextBase.pas' {TextBaseForm},
  uTextFrame in 'uTextFrame.pas' {AddressFrame: TFrame},
  uTextMain in 'uTextMain.pas' {TextMainForm};

begin
  Application.Initialize;
  Application.CreateForm(TTextMainForm, TextMainForm);
  Application.Run;
end.
