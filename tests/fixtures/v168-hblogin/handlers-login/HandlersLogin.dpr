program HandlersLogin;

{ check-init fixture of retired runner run_v168_HBLOGIN, H1: the main form exists when DoLogin shows a modal login two calls deep (a message pump) BEFORE GCfg is written, so btnGoClick can run before the write -> MAY-BE-UNSET (unordered-root). }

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