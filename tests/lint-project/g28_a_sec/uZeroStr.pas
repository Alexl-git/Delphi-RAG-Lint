unit uZeroStr;

interface

function First(const S: string): Char;
implementation
{$ZEROBASEDSTRINGS ON}
function Zero(const S: string): Char;
begin
  Result := S[0];
end;
{$ZEROBASEDSTRINGS OFF}
function First(const S: string): Char;
begin
  Result := S[0]; // HIT constant-index-out-of-range
end;

end.
