unit uOpen;

interface

procedure AskKept;
procedure AskFreed;
procedure AskIgnored;
procedure ShowAll(const pNames: array of string);

implementation

uses
  System.SysUtils, System.UITypes, Vcl.Controls, Vcl.Dialogs, Vcl.Forms, uAsk;

procedure AskKept;
var
  Form: TAskForm;
begin
  Form := TAskForm.Create(Application); // hit modal-form-not-freed
  if Form.ShowModal = mrOk then
    Beep;
end;

procedure AskFreed;
var
  Form: TAskForm;
begin
  Form := TAskForm.Create(Application);
  try
    if Form.ShowModal = mrOk then
      Beep;
  finally
    Form.Free;
  end;
end;

procedure AskIgnored;
var
  Form: TAskForm;
  Text: string;
begin
  Form := TAskForm.Create(nil);
  try
    Form.ShowModal; // hit modal-result-ignored
    Text := Form.NameEdit.Text;
    Beep;
  finally
    Form.Free;
  end;
end;

procedure ShowAll(const pNames: array of string);
var
  I: Integer;
  Text: string;
begin
  for I := 0 to High(pNames) do
    if pNames[I] = '' then
      ShowMessage('Name ' + IntToStr(I) + ' is empty'); // hit message-box-in-loop
  for I := 0 to High(pNames) do
    if pNames[I] = '' then
    begin
      ShowMessage('A name is empty');
      Break;
    end;
  for I := 0 to High(pNames) do
    if MessageDlg('Delete ' + pNames[I] + '?', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
      Beep;
  for I := 0 to High(pNames) do
  begin
    { the loop asks for each name }
    if not InputQuery('Name', pNames[I], Text) then
      ShowMessage('No name');
  end;
  for I := 0 to High(pNames) do
    Beep;
  ShowMessage('Done');
end;

end.
