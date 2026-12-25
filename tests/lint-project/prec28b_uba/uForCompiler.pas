unit uForCompiler;

{ overwrite-before-read: a store that the comment gives to the compiler (PREC28-B). }

interface

function SizeOfKind(AKind: Integer): Integer;

implementation

uses
  System.SysUtils;

procedure Refuse;
begin
  raise Exception.Create('kind');
end;

function SizeOfKind(AKind: Integer): Integer;
var
  Size: Integer;
begin
  Result := 0;
  if AKind = 1 then
  begin
    Size := 4;
    Result := Size;
  end
  else
  begin
    Size := 0; // avoid warning
    Refuse;
  end;
  Size := AKind; // HIT
  if Result = 0 then
    Result := 1;
end;

end.
