unit uCStrings;

{ unsafe-string-api: a routine that only reads has no target to overrun (PREC28-B). }

interface

function Used(ABuffer: PChar): Integer;
procedure Fill(ATarget, ASource: PChar);

implementation

uses
  System.SysUtils;

function Used(ABuffer: PChar): Integer;
begin
  Result:= StrLen(ABuffer);
  if StrPos(ABuffer, 'x') <> nil then Result:= 0;
end;

procedure Fill(ATarget, ASource: PChar);
begin
  StrCopy(ATarget, ASource); // HIT
  StrCat(ATarget, ASource); // HIT
  StrPCopy(ATarget, 'abc'); // HIT
end;

end.