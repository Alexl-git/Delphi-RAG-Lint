program LoginNo;

{ Fixture of retired runner run_v168_HBLOGIN, L2 (twin of L1, statements swapped): the login is shown before LoadConfig -> NO b-first. }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas',
  uLogin in 'uLogin.pas';

begin
  Application.Initialize;
  if not DoLogin then
    Exit;
  LoadConfig;
  Application.Run;
end.