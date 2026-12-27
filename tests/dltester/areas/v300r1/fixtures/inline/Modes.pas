unit Modes;
interface
type
  TRec = record
    Mode: (moOne, moTwo);
    Opts: set of (opA, opB);
  end;
  TCls = class
  private
    FKind: (ckOne, ckTwo);
  end;
implementation
end.
