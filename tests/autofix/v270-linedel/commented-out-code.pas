unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  // Writeln('old');
  Writeln('a'); // Writeln('old');
  { Writeln('old'); } Writeln('b');
  Writeln('c'); { Writeln('old'); }
  if X = 1 then
    // Writeln('old');
    Writeln('d');
  { Writeln('old');
    Writeln('older'); }
  Writeln('e');
  { Writeln('old');
    Writeln('older'); } Writeln('f');
  case X of
    1: { Writeln('old'); } Writeln('g');
    2: Writeln('h'); // Writeln('old');
  end;
end;

procedure Run;
begin
  A(1);
end;

end.
