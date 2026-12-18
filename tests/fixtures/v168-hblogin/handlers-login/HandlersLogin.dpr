program HandlersLogin;

{ check-init fixture of DLTester DLT.T170f.HbLogin, H1: the main form exists when DoLogin shows a modal login two calls deep (a message pump) BEFORE GCfg is written, so btnGoClick can run before the write -> MAY-BE-UNSET (unordered-root). }

uses
  Vcl.Forms,
  hlData in 'hlData.pas',
  hlLogin in 'hlLogin.pas',
  hlMain in 'hlMain.pas' {MainForm};

begin
  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  if not DoLogin then
    Exit;
  GCfg:= 1;
  Application.Run;
end.