unit UShared;

interface

procedure AskUser;
procedure AskLater;
procedure GuiOnly;
procedure Quiet;

implementation

uses
  Vcl.Dialogs;

procedure AskUser;
begin
  ShowMessage('ask');
end;

procedure AskLater;
begin
  ShowMessage('later');
end;

procedure GuiOnly;
begin
  MessageDlg('gui only', mtInformation, [mbOK], 0);
end;

procedure Quiet;
begin
  Sleep(0);
end;

end.