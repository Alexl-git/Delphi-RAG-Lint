unit SrcDecrypted;

interface

uses
  System.IniFiles;

function ReadDbPassword(AIni: TIniFile): string;

implementation

function Decrypt(const AText: string): string;
begin
  Result:= AText;
end;

function ReadDbPassword(AIni: TIniFile): string;
begin
  Result:= Decrypt(AIni.ReadString('Database', 'Password', ''));
end;

end.
