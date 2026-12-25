unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
var
  W, K: Integer;
begin
  W:= 1;
  K:= X;
  Writeln(K);
end;

procedure B(X: Integer);
var
  W: Integer;
begin
  W:= X; Writeln('b');
end;

procedure C(X: Integer);
var
  W: Integer;
begin
  if X = 1 then
    W:= X;
  Writeln('c');
end;

procedure D(X: Integer);
var
  W: Integer;
begin
  W:= X; // a note
  Writeln('d');
end;

procedure Run;
begin
  A(1);
  B(1);
  C(2);
  D(1);
end;

end.
