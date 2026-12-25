unit uIdentity;

interface

const
  FIRST_BIT = 1 shl 0;
  NEXT_BIT = 1 shl 1;
procedure Copy4(pBase: Integer);

implementation

procedure Copy4(pBase: Integer);
begin
  Writeln(pBase * 4 + 0);
  Writeln(pBase * 4 + 1);
  Writeln(pBase * 4 + 2);
end;

procedure Odd2(pBase: Integer);
begin
  Writeln(pBase + 0); // HIT
  Writeln(pBase * 1); // HIT
end;

end.
