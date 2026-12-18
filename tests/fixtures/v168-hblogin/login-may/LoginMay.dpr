program LoginMay;

{ Fixture of DLTester DLT.T170f.HbLogin, L3 (twin of L1): LoadConfig only under an if -> MAY a-not-on-every-path. }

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