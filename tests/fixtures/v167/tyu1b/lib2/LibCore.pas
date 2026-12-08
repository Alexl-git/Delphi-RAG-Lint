unit LibCore;

{ TYU1B fixture: a library-only unit -- indexed into the runner's private library DB, NOT on
  ProjT's search path, so the project index never holds it. Every class here is spelled by some
  declaration of the project index too (a scoped enum value, a copy, a project class). }

interface

type
  TBase = class
  end;
  TPlain = class
  end;
  TLoose = class
  end;
  TShadowed = class
  end;
  TComparer = class
  end;
  TCopyThing = class
  end;
  TStore = class
  end;

implementation

end.
