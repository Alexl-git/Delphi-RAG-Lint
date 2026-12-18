program NoLogin;

{ Fixture of DLTester DLT.T170f.HbLogin, L6: no modal login before Application.Run -> MAY no-b-site. }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas',
  uLogin in 'uLogin.pas';

begin
  Application.Initialize;
  LoadConfig;
  Application.Run;
end.