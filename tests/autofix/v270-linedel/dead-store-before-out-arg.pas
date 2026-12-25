unit Fixture;

interface

procedure Run;

implementation

procedure Get(out V: Integer);
begin
  V:= 7;
end;

procedure A;
var
  X: Integer;
begin
  X:= 1;
  Get(X);
  Writeln(X);
end;

procedure B;
var
  X: Integer;
begin
  X:= 1; Get(X); Writeln('two on a line ', X);
end;

procedure C;
var
  X: Integer;
begin
  X:= 1; // a note
  Get(X);
  Writeln(X);
end;

procedure D;
var
  X: Integer;
begin
  X:= 1;
  {$IFDEF ALT}
  Writeln(X);
  {$ENDIF}
  Get(X);
  Writeln(X);
end;

procedure E(N: Integer);
var
  X: Integer;
begin
  X:= 5;
  if N > 1 then
    X:= 1;
  Get(X);
  Writeln(X);
end;

procedure Run;
begin
  A;
  B;
  C;
  D;
  E(2);
end;

end.
