program AllowedFonts;

uses
  Vcl.Forms,
  uNames in 'uNames.pas',
  uMain in 'uMain.pas' {MainForm},
  uChild in 'uChild.pas' {ChildForm};

begin
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
