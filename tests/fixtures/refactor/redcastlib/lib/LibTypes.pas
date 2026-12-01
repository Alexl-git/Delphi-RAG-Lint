unit LibTypes;

// A stand-in platform library: one class by name.

interface

type
  TLibCls = class
  public
    ReadOnly: Boolean;
  end;

  TLibTwin = class
  end;

  // v162 CASTLIB: an enum, a plain alias and a procedural alias, each declared once.
  TLibEnum = (leOne, leTwo);
  TLibAlias = Integer;
  TLibProc = procedure;

implementation

end.