unit uDl;

interface

type
  TColorZ = (clA, {$I nm.inc});

procedure Foo(A, B: Integer);
procedure Bar(A: Integer);

implementation

procedure Bar(A: Integer);
begin
end;

procedure Foo(A, B: Integer);
var
  X: Integer;
begin
  Foo(7, {$I one.inc});
  Foo({$I two.inc});
  X := {$I one.inc};
  Bar(X);
  Bar(0);
end;

end.