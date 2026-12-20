program LoginDirectNo;

{ Fixture of retired runner run_v168_HBLOGIN, L5c (twin of L5, swapped): the block shows the login BEFORE LoadConfig -> NO b-first. }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas';

var
  LoginForm: TForm;

begin
  Application.Initialize;
  LoginForm:= TForm.Create(nil);
  LoginForm.ShowModal;
  LoadConfig;
  Application.Run;
end.