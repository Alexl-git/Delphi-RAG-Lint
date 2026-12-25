unit Fixture;

interface

procedure Run;

implementation

procedure Work(X: Integer);
begin
  Writeln('a');
  Writeln('b');
  Writeln('c'); Writeln('d');
  Writeln('e'); // a note // dl:ok self-assignment -- reviewed
  Writeln('f'); { a note }
  if X > 1 then
    Writeln('g');
  Writeln('// not a comment');
  {$IFDEF ALT}
  Writeln('h'); // dl:ok self-assignment -- reviewed
  {$ELSE}
  Writeln('i');
  {$ENDIF}
  {$IFDEF ALT} Writeln('j'); {$ENDIF}
  { dl:ok self-assignment -- reviewed } Writeln('k');
  Writeln('l'); // dl:ok self-assignment, nested-with -- reviewed
end;

procedure Run;
begin
  Work(1);
end;

end.
