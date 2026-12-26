unit uShortText;

interface

procedure Dial(const pStation: ShortString; const pText: AnsiString);

implementation

procedure Dial(const pStation: ShortString; const pText: AnsiString);
var
  I: Word;
begin
  for I := 1 to Length(pStation) do
    Writeln(pStation[I]);
  for I := Length(pStation) downto 1 do
    Writeln(pStation[I]);
  for I := 1 to Length(pText) do // HIT
    Writeln(pText[I]);
end;

end.
