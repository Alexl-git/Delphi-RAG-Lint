program LinksDemo;

uses
  Vcl.Forms,
  uMsgs in 'uMsgs.pas',
  uPump in 'uPump.pas',
  uMain in 'uMain.pas' {frmMain};

begin
  Application.Initialize;
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
