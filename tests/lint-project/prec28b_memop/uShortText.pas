unit uShortText;

{ wrong-size-memory-op: a ShortString holds its characters itself, no reference is wiped (PREC28-B). }

interface

procedure ClearShort;
procedure ClearLong;

implementation

procedure ClearShort;
var
  Text: ShortString;
begin
  FillChar(Text, SizeOf(Text), 0);
end;

procedure ClearLong;
var
  Text: string;
begin
  Text := 'a';
  FillChar(Text, SizeOf(Text), 0); // HIT
end;

end.
