unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
var
  W: Integer;
begin
  W:= X;
  {$IFDEF ALT}
  Writeln(W);
  {$ENDIF}
  Writeln('a');
end;

procedure B(X: Integer);
begin
  {$IFNDEF ALT}
  {$ENDIF}
  Writeln('b');
end;

procedure Run;
begin
  A(1);
  B(1);
end;

end.
