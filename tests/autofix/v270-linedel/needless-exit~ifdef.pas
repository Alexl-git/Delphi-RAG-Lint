unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  Writeln('a');
  Exit;
  {$IFDEF ALT}
  Writeln('dead');
  {$ENDIF}
end;

procedure B(X: Integer);
begin
  Writeln('b');
  {$IFNDEF ALT}
  Exit;
  {$ENDIF}
end;

procedure Run;
begin
  A(1);
  B(1);
end;

end.
