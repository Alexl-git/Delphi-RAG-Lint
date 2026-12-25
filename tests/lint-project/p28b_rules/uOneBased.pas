unit uOneBased;

interface

function FirstChar(const pText: string): Char;

implementation

function FirstChar(const pText: string): Char;
var
  Text: string;
begin
  Text := pText;
  Result := Text[0]; // HIT
end;

end.
