unit uOwnDictionary;

interface

type
  TDictionary = array[0..99] of Integer;

function Walk(pCode: Integer): Integer;

implementation

function Walk(pCode: Integer): Integer;
var
  Prefix: TDictionary;
begin
  FillChar(Prefix, SizeOf(Prefix), 0);
  Result := Prefix[pCode] + 1;
end;

end.
