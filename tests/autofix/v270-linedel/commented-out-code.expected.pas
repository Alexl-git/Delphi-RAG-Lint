unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  Writeln('a');
  { Writeln('old'); } Writeln('b');
  Writeln('c');
  if X = 1 then
    Writeln('d');
  { Writeln('old');
    Writeln('older'); }
  Writeln('e');
  { Writeln('old');
    Writeln('older'); } Writeln('f');
  case X of
    1: { Writeln('old'); } Writeln('g');
    2: Writeln('h');
  end;
end;

procedure Run;
begin
  A(1);
end;

end.
