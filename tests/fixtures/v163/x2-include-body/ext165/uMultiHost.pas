unit uMultiHost;

interface

procedure Foo(A, B: Integer);
function AfterMulti: Integer;

implementation

procedure Foo(A, B: Integer);
begin
  Foo({$I two.inc});
end;

function AfterMulti: Integer;
begin
  Result := 1;
end;

end.
