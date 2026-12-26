unit uForFrom;

{ self-assignment: 'for I := I to' goes on from where the variable stands (PREC28-B). }

interface

function SkipBlanks(const AText: string): Integer;

implementation

function SkipBlanks(const AText: string): Integer;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(AText)) and (AText[I] = ' ') do
    Inc(I);
  I := I; // HIT
  Result := 0;
  for I := I to Length(AText) do
    if AText[I] <> ' ' then
      Inc(Result);
end;

end.
