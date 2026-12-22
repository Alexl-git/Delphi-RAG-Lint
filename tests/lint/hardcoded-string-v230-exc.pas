unit HardcodedStringV230Exc;

{ v230 HARDSTR23 + owner ruling 2026-12-22: a raise of a programmer-error class (EArgumentException ... and
  their descendants declared here) is silent; any other exception class -- a message class shown to users --
  still fires, and so does a class named in hardcoded-string.message-exceptions, whatever it descends from. }

interface

type
  EMyArgError = class(EArgumentException);
  EMyShownArgError = class(EArgumentException);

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
  raise EArgumentException.Create('The index is out of the list range');
  raise EMyArgError.Create('The argument names no known column');
  raise EMyShownArgError.Create('Please choose another column name');
end;

end.