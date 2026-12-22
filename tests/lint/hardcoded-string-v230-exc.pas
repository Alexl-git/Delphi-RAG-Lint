unit HardcodedStringV230Exc;

{ v230 HARDSTR23: in a UI unit a literal passed straight to an exception constructor is silent; UI text still fires. }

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