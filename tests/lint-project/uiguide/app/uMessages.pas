unit uMessages;

interface

procedure Ask(const pName: string);

implementation

uses
  Winapi.Windows, System.SysUtils, Vcl.Dialogs, Vcl.Forms, uTexts;

procedure Ask(const pName: string);
begin
  MessageDlg('Send the letter?', mtConfirmation, [mbYes, mbCancel], 0); // HitNoNo
  MessageDlg(SSaved, mtInformation, [mbYes, mbNo], 0); // HitStatement
  MessageDlg('Send the letter?', mtConfirmation, [mbYes, mbNo], 0); // OkQuestion
  MessageDlg('Yes sends the letter now', mtConfirmation, [mbYes, mbNo], 0); // OkNamesYes
  MessageDlg('The letter to ' + pName, mtConfirmation, [mbYes, mbNo], 0); // OkUnknownEnd
  MessageDlg('Send the letter?', mtConfirmation, [mbOK, mbCancel], 0); // HitOkCancel
  MessageDlg('The letter is sent now.', mtConfirmation, mbOKCancel, 0); // OkOkCancel
  MessageDlg(Format(SDeleteOrder, [pName]), mtConfirmation, [mbYes, mbNo], 0); // HitDelete
  MessageDlg(Format(SDeleteOrder, [pName]), mtConfirmation, [mbYes, mbNo], 0, mbNo); // OkDeleteNo
  MessageDlg('Could not delete the file. Try again?', mtError, [mbYes, mbNo], 0); // OkReport
  Application.MessageBox('Delete the order?', 'Orders', MB_YESNO or MB_ICONQUESTION); // HitWindows
  Application.MessageBox('Delete the order?', 'Orders', MB_YESNO or MB_DEFBUTTON2); // OkWindows
end;

end.
