unit HardcodedStringV163Pos;

{ v163 FP-TAIL163 positive control: user text keeps firing next to the new exemptions. }

interface

procedure Work(AName: string; AID: Integer);

implementation

uses
  System.SysUtils, Vcl.Forms;

procedure Work(AName: string; AID: Integer);
begin
  raise Exception.Create('A part number is required before defining serial numbers.');
  raise EMicroniteMessage.Create('Cannot delete: this characteristic already contains data.');
  CheckInput('Please enter a customer name');
  AName:= 'Import OGP: select a target operation first.';
  AName:= 'Error: the gage is not connected';
  raise EArgumentNilException.Show('the host argument is nil here');
  ShowMessage('OpenDrawing: no folder row selected.');
end;

end.