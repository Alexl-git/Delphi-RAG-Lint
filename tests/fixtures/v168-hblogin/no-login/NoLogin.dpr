program NoLogin;

{ Fixture of run_v168_HBLOGIN.ps1, L6: no modal login before Application.Run -> MAY no-b-site. }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas',
  uLogin in 'uLogin.pas';

begin
  Application.Initialize;
  LoadConfig;
  Application.Run;
end.