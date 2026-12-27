program LockDemo;

uses
  Forms,
  uMain in 'uMain.pas' {frmMain},
  uWork in 'uWork.pas',
  uLocks in 'uLocks.pas',
  uSmall in 'uSmall.pas';

begin
  Application.Initialize;
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.