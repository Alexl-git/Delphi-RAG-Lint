unit uEmptyElse;

interface

procedure Pick(pValue: Integer);

implementation

procedure Pick(pValue: Integer);
begin
  if pValue > 0 then
    Writeln(pValue)
  else
    {$IFDEF TRACE} Writeln('none') {$ENDIF};
  if pValue > 1 then; // HIT
  if pValue > 2 then // nothing to do for two
    ;
end;

end.
