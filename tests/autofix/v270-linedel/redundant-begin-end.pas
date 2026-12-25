unit Fixture;

interface

procedure Run;

implementation

procedure Work(X: Integer);
begin
  if X > 1 then
  begin
    Writeln('a');
  end;
  if X > 1 then begin Writeln('b'); end; Writeln('two on a line');
  if X > 1 then
  begin // a note
    Writeln('c'); // another
  end; // a third
  if X > 1 then
  begin
    {$IFDEF ALT}
    Writeln('alt');
    {$ENDIF}
    Writeln('d');
  end;
  if X > 1 then
  begin
    if X > 2 then
      Writeln('e');
  end
  else
    Writeln('not e');
  if X > 1 then
  begin
    Writeln('f');
  end
  else
  begin
    Writeln('not f');
  end;
  case X of
    1:
    begin
      Writeln('g');
    end;
  end;
end;

procedure Run;
begin
  Work(1);
  Work(2);
  Work(3);
end;

end.
