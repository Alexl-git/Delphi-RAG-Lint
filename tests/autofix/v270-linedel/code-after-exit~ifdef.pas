unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  if X = 1 then
  begin
    {$IFNDEF ALT}
    Exit;
    {$ENDIF}
    Writeln('alive in one branch');
  end;
  if X = 2 then
  begin
    Exit;
    {$IFDEF ALT}
    Writeln('dead');
    {$ENDIF}
    Writeln('dead too');
  end;
  Writeln('a');
end;

procedure Run;
begin
  A(1);
  A(2);
  A(3);
end;

end.
