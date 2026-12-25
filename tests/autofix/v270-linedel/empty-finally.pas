unit Fixture;

interface

procedure Run;

implementation

procedure Work(X: Integer);
begin
  Writeln('start');
  try
    Writeln('a');
  finally
  end;
  Writeln('b');
  try // a note
    Writeln('c');
  finally
  end; // done
  Writeln('d');
  try Writeln('e');
  finally
  end;
  if X > 1 then
  try
    Writeln('f');
  finally
  end;
  Writeln('g');
end;

procedure Run;
begin
  Work(1);
end;

end.
