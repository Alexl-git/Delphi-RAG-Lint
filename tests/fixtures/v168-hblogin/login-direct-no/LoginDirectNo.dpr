program LoginDirectNo;

{ Fixture of DLTester DLT.T170f.HbLogin, L5c (twin of L5, swapped): the block shows the login BEFORE LoadConfig -> NO b-first. }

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