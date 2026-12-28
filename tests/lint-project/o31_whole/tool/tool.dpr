program tool;

{$APPTYPE CONSOLE}

procedure Greet; // OK dpr-declares-routine
begin
  WriteLn('hello');
end;

begin
  Greet;
end.