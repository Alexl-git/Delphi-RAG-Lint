program RemoveContainer;

uses
  Vcl.Forms,
  uMain in 'uMain.pas' {MainForm},
  uOther in 'uOther.pas';

begin
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
