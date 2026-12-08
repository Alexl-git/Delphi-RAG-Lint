program LoginMay;

{ Fixture of run_v168_HBLOGIN.ps1, L3 (twin of L1): LoadConfig only under an if -> MAY a-not-on-every-path. }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas',
  uLogin in 'uLogin.pas';

begin
  Application.Initialize;
  if ParamCount > 0 then
    LoadConfig;
  if not DoLogin then
    Exit;
  Application.Run;
end.