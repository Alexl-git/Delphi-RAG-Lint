unit RunAfter1;

interface

type
  TAfter1 = Integer;

implementation



initialization
  Writeln('After1 starts');

finalization
  Writeln('After1 ends');

end.
