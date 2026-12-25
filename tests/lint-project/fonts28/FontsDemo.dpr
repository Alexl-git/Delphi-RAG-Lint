program FontsDemo;

uses
  Vcl.Forms,
  uFontNames in 'uFontNames.pas',
  uFontForm in 'uFontForm.pas' {FontForm},
  uFontCode in 'uFontCode.pas',
  uFontChecked in 'uFontChecked.pas',
  uFontOwn in 'uFontOwn.pas' {FontOwn},
  uFontLoads in 'uFontLoads.pas';

begin
  Application.Initialize;
  Application.CreateForm(TFontForm, FontForm);
  Application.Run;
end.
