unit uWords;

interface

procedure Tell(const pName: string);

implementation

uses
  Winapi.Windows, System.SysUtils, Vcl.Dialogs, Vcl.Forms;

resourcestring
  SNoFile = 'Cannot open the file %s';

procedure Tell(const pName: string);
begin
  ShowMessage('Illegal value in the field'); // HitIllegal
  ShowMessage('WARNING: the disk is full'); // HitCapitals
  ShowMessage('The order is sent!!'); // HitMarks
  ShowMessage('The value must be a number'); // OkPlain
  ShowMessage('The XML file has no SQL part!'); // OkShortNames
  ShowMessage(pName); // OkUnknownText
  MessageDlg(Format(SNoFile, [pName]), mtInformation, [mbOK], 0); // HitFailure
  MessageDlg('The import is finished.', mtError, [mbOK], 0); // HitSuccess
  MessageDlg('The order is on its way.', mtConfirmation, [mbOK], 0); // HitNoQuestion
  Application.MessageBox('Could not save the order.', 'Orders', MB_OK or MB_ICONINFORMATION); // HitWindows
  MessageDlg(Format(SNoFile, [pName]), mtError, [mbOK], 0); // OkFailure
  MessageDlg('The import is finished.', mtInformation, [mbOK], 0); // OkSuccess
  MessageDlg('The import is not finished.', mtWarning, [mbOK], 0); // OkNotDone
  MessageDlg('Could not save the order. Try again?', mtConfirmation, [mbYes, mbNo], 0); // OkQuestion
end;

end.
