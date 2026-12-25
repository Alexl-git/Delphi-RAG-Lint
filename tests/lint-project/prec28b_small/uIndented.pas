unit uIndented;

{ misleading-indentation: one space more, a block below a directive (PREC28-B). }

interface

procedure Draw(AWidth: Integer);

implementation

procedure Draw(AWidth: Integer);
begin
  if AWidth > 0 then
     Writeln(AWidth);
   Writeln('one space');
  if AWidth > 1 then
    Exit;
  {$IFOPT D+}
    Writeln('below a directive');
  {$ENDIF}
  if AWidth > 2 then
    Writeln(AWidth);
    Writeln('looks controlled'); // HIT
end;

end.
