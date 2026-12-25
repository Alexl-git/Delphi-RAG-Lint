unit Fixture;

interface

procedure Run;

implementation

procedure Work(X: Integer);
begin
  Writeln('a');;
  Writeln('b');
  ;
  Writeln('c'); ; Writeln('d');
  ; // a note
  if X > 1 then
    ;
  Writeln('after an empty if');
  if X > 1 then ;
  Writeln('after an empty single-line if');
  case X of
    1: ;
    2: Writeln('two');
  end;
end;

procedure Run;
begin
  Work(1);
end;

end.
