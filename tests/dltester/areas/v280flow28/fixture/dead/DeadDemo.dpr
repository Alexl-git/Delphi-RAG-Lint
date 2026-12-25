program DeadDemo;

uses
  Forms,
  uLocks in 'uLocks.pas',
  uOther in 'uOther.pas',
  uWork in 'uWork.pas',
  uMain in 'uMain.pas' {frmMain},
  uMore in 'uMore.pas' {frmMore};

begin
  Application.Initialize;
  Application.CreateForm(TfrmMain, frmMain);
  Application.CreateForm(TfrmMore, frmMore);
  Application.Run;
end.
