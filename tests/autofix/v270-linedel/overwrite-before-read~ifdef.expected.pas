unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
var
  V: Integer;
begin
  V:= 1;
  {$IFDEF ALT}
  Writeln(V);
  {$ENDIF}
  V:= X;
  Writeln(V);
  V:= 2;
  {$IFNDEF ALT}
  V:= X + 1;
  {$ENDIF}
  Writeln(V);
end;

procedure Run;
begin
  A(1);
end;

end.
