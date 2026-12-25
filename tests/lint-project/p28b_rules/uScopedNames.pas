unit uScopedNames;

interface

{$SCOPEDENUMS ON}
type
  TValueKind = (Integer, Text, Blank);
{$SCOPEDENUMS OFF}

function Room: NativeInt;
function Kind: TValueKind;

implementation

function Room: NativeInt;
begin
  Result := SizeOf(Integer);
end;

function Kind: TValueKind;
begin
  Result := Blank; // HIT
end;

end.
