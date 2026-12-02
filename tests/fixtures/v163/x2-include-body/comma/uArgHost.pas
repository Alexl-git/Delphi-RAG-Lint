unit uArgHost;

interface

procedure Foo(A, B, C: Integer);
function AfterArgs: Integer;

implementation

procedure Foo(A, B, C: Integer);
begin
  Foo({$I args.inc} 1, 3);
end;

function AfterArgs: Integer;
begin
  Result := 1;
end;

end.