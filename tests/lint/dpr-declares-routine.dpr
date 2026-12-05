program DprDeclaresRoutine;

{$APPTYPE CONSOLE}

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