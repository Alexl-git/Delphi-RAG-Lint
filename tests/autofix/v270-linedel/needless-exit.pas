unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  Writeln('a ', X);
  Exit;
end;

procedure B(X: Integer);
begin
  Writeln('b ', X); Exit;
end;

procedure C(X: Integer);
begin
  Writeln('c ', X);
  Exit; // a note
end;

procedure D(X: Integer);
begin
  if X > 1 then
    Writeln('d')
  else
    Exit;
end;

procedure E(X: Integer);
begin
  if X > 1 then Exit;
end;

procedure F(X: Integer);
begin
  case X of
    1: Writeln('f');
    2: Exit;
  end;
end;

procedure Run;
begin
  A(1);
  B(1);
  C(1);
  D(2);
  E(1);
  F(1);
end;

end.
