unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  if X = 1 then
    Exit
  else
    Writeln('a');
  if X = 2 then
    Exit
  else
  begin
    Writeln('b');
    Writeln('bb');
  end;
  if X = 3 then Exit else Writeln('c'); Writeln('two on a line');
  if X = 4 then
    Exit // a note
  else // another
    Writeln('d'); // a third
  if X = 5 then
    Exit
  else
    {$IFDEF ALT}
    Writeln('alt');
    {$ELSE}
    Writeln('e');
    {$ENDIF}
  if X > 5 then
    if X = 6 then
      Exit
    else
      Writeln('f');
  Writeln('end');
end;

procedure Run;
begin
  A(1);
  A(2);
  A(3);
  A(4);
  A(5);
  A(6);
  A(7);
end;

end.
