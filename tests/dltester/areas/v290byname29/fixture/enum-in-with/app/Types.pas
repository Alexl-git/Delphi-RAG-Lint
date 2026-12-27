unit Types;

interface

type
  TPhase = (Idle, Ready);
  TItem = record
    Phase: TPhase;
  end;

implementation

end.
