program LoginInside;

{ Fixture of retired runner run_v168_HBLOGIN, L4: DoLogin itself calls LoadConfig before it shows the login -> YES (never NO: the login site is the ShowModal, not the program-block statement). }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas',
  uLogin in 'uLogin.pas';

begin
  Application.Initialize;
  if not DoLogin then
    Exit;
  Application.Run;
end.