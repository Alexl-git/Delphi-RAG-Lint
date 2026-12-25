unit uEmptyElse;

interface

procedure Pick(pOne, pTwo: Boolean);
procedure Clears(var pFile: TextFile);

implementation

procedure Pick(pOne, pTwo: Boolean);
begin
  if pOne then
    if pTwo then
      Writeln('both')
    else
  else
    Writeln('none');
  if pTwo then
    Writeln('two')
  else ; // HIT
end;

procedure Clears(var pFile: TextFile);
begin
  {$I-}
  CloseFile(pFile);
  if IOResult <> 0 then ;
  {$I+}
end;

end.
