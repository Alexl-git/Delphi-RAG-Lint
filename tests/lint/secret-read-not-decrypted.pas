unit SecretReadFile;

interface

uses
  System.IniFiles;

implementation

const
  SEC = 'db';

function ReadPass(pIni: TIniFile): string;
begin
  Result:= pIni.ReadString(SEC, 'Password', '');
end;

function ReadHost(pIni: TIniFile): string;
begin
  Result:= pIni.ReadString(SEC, 'Host', '');
end;

end.
