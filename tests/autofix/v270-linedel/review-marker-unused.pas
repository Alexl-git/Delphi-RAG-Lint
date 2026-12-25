unit Fixture;

interface

procedure Run;

implementation

procedure Work(X: Integer);
begin
  // dl:ok self-assignment -- reviewed
  Writeln('a');
  Writeln('b'); // dl:ok self-assignment -- reviewed
  Writeln('c'); Writeln('d'); // dl:ok self-assignment -- reviewed
  Writeln('e'); // a note // dl:ok self-assignment -- reviewed
  Writeln('f'); { a note } // dl:ok self-assignment -- reviewed
  if X > 1 then // dl:ok self-assignment -- reviewed
    Writeln('g');
  Writeln('// not a comment'); // dl:ok self-assignment -- reviewed
  {$IFDEF ALT}
  Writeln('h'); // dl:ok self-assignment -- reviewed
  {$ELSE}
  Writeln('i'); // dl:ok self-assignment -- reviewed
  {$ENDIF}
  {$IFDEF ALT} Writeln('j'); {$ENDIF} // dl:ok self-assignment -- reviewed
  { dl:ok self-assignment -- reviewed } Writeln('k');
  Writeln('l'); // dl:ok self-assignment, nested-with -- reviewed
end;

procedure Run;
begin
  Work(1);
end;

end.
