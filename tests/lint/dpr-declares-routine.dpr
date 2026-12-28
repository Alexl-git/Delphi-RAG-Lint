program DprDeclaresRoutine;

{ a program with a window: no APPTYPE directive }

var
  X: Integer;

procedure Helper;  // HIT
  procedure Inner;  // MISS
  begin
    X := 2;
  end;
begin
  X := 1;
  Inner;
end;

begin
  Helper;
end.