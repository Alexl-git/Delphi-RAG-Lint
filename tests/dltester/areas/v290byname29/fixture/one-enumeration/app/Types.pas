unit Types;

interface

type
  TState = (stNew, stRead, stOpen, stBusy, stDone, stLost);
  TJob = class
    State: TState;
  end;

implementation

end.
