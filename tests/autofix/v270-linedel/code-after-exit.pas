unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  if X = 1 then
  begin
    Writeln('a');
    Exit;
    Writeln('dead');
  end;
  Writeln('not one');
end;

procedure B(X: Integer);
begin
  if X = 1 then begin Exit; Writeln('dead'); end;
  Writeln('b');
end;

procedure C(X: Integer);
begin
  if X = 1 then
  begin
    Exit;
    Writeln('dead'); end;
  Writeln('c');
end;

procedure D(X: Integer);
begin
  case X of
    1: begin
      Exit;
      Writeln('dead'); // a note
    end;
  end;
  Writeln('d');
end;

procedure Run;
begin
  A(1);
  B(2);
  C(2);
  D(2);
end;

end.
