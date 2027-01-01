unit uReads;

{ 2.18, boolean-flag-parameter: a var parameter that is handed to a call which only reads it is no result. }

interface

procedure OnlyRead(var AFull: Boolean);
procedure Written(var AFull: Boolean);

implementation

var
  GCount: Integer;

procedure Count(AIsFull: Boolean);
begin
  GCount:= GCount + Ord(AIsFull);
end;

procedure Ask(var AIsFull: Boolean);
begin
  AIsFull:= GCount > 1;
end;

procedure OnlyRead(var AFull: Boolean); // HIT boolean-flag-parameter
begin
  Count(AFull);
  if AFull then GCount:= 1 else GCount:= 2;
end;

procedure Written(var AFull: Boolean);
begin
  Ask(AFull);
  if AFull then GCount:= 1 else GCount:= 2;
end;

end.