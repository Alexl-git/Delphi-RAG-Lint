unit Fixture;

interface

procedure Run;

implementation

procedure A(const V: array of Integer);
begin
  for var LItem in V do
    Writeln(LItem);
end;

procedure B(const V: array of Integer);
var
  K: Integer;
begin
  K:= 0;
  for var LItem in V do Inc(K, LItem); Writeln('two on a line ', K);
end;

procedure C(const V: array of Integer);
begin
  Writeln('before'); for var LItem in V do Writeln(LItem);
end;

procedure D(const V: array of Integer);
begin
  for var LItem in V do // a note
    { each } Writeln(LItem); // another note
end;

procedure E(const V: array of Integer);
begin
  for var LItem in V do
    Writeln(LItem);
end;

procedure F(const V: array of Integer);
begin
  var I: Integer; Writeln('f');
  for var LItem in V do
    Writeln(LItem);
end;

procedure G(const V: array of Integer);
var
  I: Integer;
begin
  for I:= 0 to High(V) do
    {$IFDEF ALT}
    Writeln(V[I] + I);
    {$ELSE}
    Writeln(V[I]);
    {$ENDIF}
end;

procedure H(const V: array of Integer);
var
  I: Integer;
begin
  for I:= 0 to High(V) do
    Writeln(V[I]);
  {$IFDEF ALT}
  I:= 5;
  Writeln(I);
  {$ENDIF}
end;

procedure J(const V: array of Integer);
begin
  if Length(V) > 1 then
    for var LItem in V do
      Writeln(LItem);
  Writeln('j');
end;

procedure K(X: Integer; const V: array of Integer);
begin
  case X of
    1: for var LItem in V do Writeln(LItem);
    2: Writeln('two');
  end;
end;

procedure Run;
begin
  A([1, 2]);
  B([1, 2]);
  C([1, 2]);
  D([1, 2]);
  E([1, 2]);
  F([1, 2]);
  G([1, 2]);
  H([1, 2]);
  J([1, 2]);
  K(1, [1, 2]);
end;

end.
