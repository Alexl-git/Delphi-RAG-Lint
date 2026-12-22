unit HardcodedStringV230Exc;

{ v230 HARDSTR23: in a UI unit a literal passed to an exception constructor still fires (INT23F: the raise E*.Create exemption is held for the owner; message classes carry UI text), like UI text. }

interface

procedure Work(AName: string);

implementation

uses
  System.SysUtils, Vcl.Forms;

procedure Work(AName: string);
begin
  raise EMyDomainError.Create('Cannot open the requested file');
  raise EMyDomainError.CreateFmt('Cannot open the requested file %s', [AName]);
  Dialog.Caption:= 'Settings for this project';
  ShowMessage('Please choose a folder first');
end;

end.