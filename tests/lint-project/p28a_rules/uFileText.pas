unit uFileText;

interface

uses
  System.SysUtils;

function IsPas(const pFile: string): Boolean;

implementation

function IsPas(const pFile: string): Boolean;
begin
  Result := LowerCase(ExtractFileExt(pFile)) = '.pas';
  if ExtractFileName(pFile) = pFile then
    Exit(False);
  if UpperCase(pFile) = ExtractFileName(pFile) then
    Exit(False);
  if ExtractFileExt(pFile) = '.pas' then // HIT
    Exit(True);
end;

end.
