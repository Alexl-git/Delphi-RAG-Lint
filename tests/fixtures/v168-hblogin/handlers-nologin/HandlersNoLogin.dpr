program HandlersNoLogin;

{ check-init fixture of retired runner run_v168_HBLOGIN, H2 (twin of H1, positive control): DoLogin shows nothing, so btnGoClick is ordered after the prefix -> SET (relied-on-handler-order). }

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