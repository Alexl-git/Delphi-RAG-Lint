program LoginYes;

{ Fixture of retired runner run_v168_HBLOGIN, L1: LoadConfig runs before the modal login, which is shown two
  calls deep (DoLogin -> ShowLogin -> ShowModal) -> YES. }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas',
  uLogin in 'uLogin.pas';

begin
  Application.Initialize;
  LoadConfig;
  if not DoLogin then
    Exit;
  Application.Run;
end.
