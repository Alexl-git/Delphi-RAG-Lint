unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  if X > 1 then ;
  Writeln('a');
  if X > 1 then
  begin
  end;
  Writeln('b');
  if X > 1 then begin end; Writeln('two on a line');
  if X > 1 then
  begin
    // nothing to do
  end;
  Writeln('c');
  if X > 1 then
  begin
    {$IFDEF ALT}
    Writeln('alt');
    {$ENDIF}
  end;
  Writeln('d');
  if X > 1 then
  begin
  end
  else
    Writeln('e');
  if X > 1 then
    Writeln('f')
  else
  begin
  end;
  if X > 1 then
    if X > 2 then
    begin
    end;
  Writeln('g');
end;

procedure Run;
begin
  A(1);
  A(3);
end;

end.
