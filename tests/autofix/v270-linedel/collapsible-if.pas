unit Fixture;

interface

procedure Run;

implementation

procedure A(X, Y: Integer);
begin
  if X > 1 then
    if Y > 1 then
      Writeln('a');
  if X > 1 then
  begin
    if Y > 1 then
      Writeln('b');
  end;
  if X > 1 then begin if Y > 1 then Writeln('c'); end; Writeln('two on a line');
  if X > 1 then // a note
  begin
    // the inner one
    if Y > 1 then
      Writeln('d');
  end;
  if (X > 1) or (Y > 5) then
    if (Y > 1) or (X > 5) then
      Writeln('e');
  if X > 1 then
  begin
    if Y > 1 then
      Writeln('f');
    {$IFDEF ALT}
    Writeln('alt');
    {$ENDIF}
  end;
  if X > 1 then
  begin
    if Y > 1 then
      Writeln('g')
    else
      Writeln('not g');
  end
  else
    Writeln('else g');
  if X > 1 then
  begin
    if Y > 1 then
      Writeln('h');
  end
  else
    Writeln('else h');
end;

procedure Run;
begin
  A(1, 1);
  A(1, 2);
  A(2, 1);
  A(2, 2);
  A(1, 6);
end;

end.
