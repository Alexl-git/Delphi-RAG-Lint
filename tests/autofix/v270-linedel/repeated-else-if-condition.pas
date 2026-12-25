unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  if X = 1 then
    Writeln('one')
  else if X = 2 then
    Writeln('two')
  else if X = 1 then
    Writeln('dead')
  else
    Writeln('other');
  if X = 1 then
    Writeln('one')
  else if X = 1 then
    Writeln('dead'); Writeln('two on a line');
  if X = 1 then
    Writeln('one')
  else if X = 1 then // a note
    Writeln('dead')
  else
    Writeln('other');
  if X = 1 then
    Writeln('one')
  else if X = 1 then
    {$IFDEF ALT}
    Writeln('alt')
    {$ELSE}
    Writeln('dead')
    {$ENDIF}
  else
    Writeln('other');
  if X = 1 then
  begin
    Writeln('one');
  end
  else if X = 1 then
  begin
    Writeln('dead');
  end;
  Writeln('end');
end;

procedure Run;
begin
  A(1);
  A(2);
  A(3);
end;

end.
