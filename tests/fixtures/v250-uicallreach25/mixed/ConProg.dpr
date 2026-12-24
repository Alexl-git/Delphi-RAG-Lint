program ConProg;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, Vcl.Dialogs, UShared, UForms;

var
  P: TProcedure;

procedure NeverCalled;
begin
  ShowMessage('never called');  // QUIET a dialog in a program routine that no path reaches
end;

begin
  AskUser;  // FIRE main block -> UShared.AskUser -> ShowMessage
  EditIt;  // FIRE main block -> UForms.EditIt -> Frm.ShowModal
  Quiet;
  P:= AskLater;  // QUIET a procedure value is no call edge: the path is not proven
  ShowMessage('direct');  // DIRECT the per-file part: a dialog written in the main block
  Writeln('done');
end.