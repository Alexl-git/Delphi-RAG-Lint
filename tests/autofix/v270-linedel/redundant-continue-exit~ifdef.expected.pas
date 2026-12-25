unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
var
  I: Integer;
begin
  for I:= 1 to X do
  begin
    Writeln(I);
    Continue;
    {$IFDEF ALT}
    Writeln('dead');
    {$ENDIF}
  end;
  Writeln('a');
  Exit;
  {$IFDEF ALT}
  Writeln('dead');
  {$ENDIF}
end;

procedure Run;
begin
  A(2);
end;

end.
