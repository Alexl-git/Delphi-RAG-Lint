program LoginDirect;

{ Fixture of run_v168_HBLOGIN.ps1, L5: the program block shows the login itself (ShowModal written in the block) -> YES. }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas';

var
  LoginForm: TForm;

begin
  Application.Initialize;
  LoadConfig;
  LoginForm:= TForm.Create(nil);
  LoginForm.ShowModal;
  Application.Run;
end.