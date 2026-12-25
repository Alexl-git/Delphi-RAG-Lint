unit uZeroBased;

interface

{$ZEROBASEDSTRINGS ON}

function FirstChar(const pText: string): Char;

implementation

function FirstChar(const pText: string): Char;
var
  Text: string;
begin
  Text := pText;
  Result := Text[0];
end;

end.
