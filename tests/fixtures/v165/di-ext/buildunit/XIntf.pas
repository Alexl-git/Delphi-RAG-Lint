unit XIntf;

{ Fixture v165 D3b: the interfaces and implementations the registrations name. }

interface

type
  IAlpha = interface
  end;

  IBeta = interface
  end;

  TAlphaImpl = class(TInterfacedObject, IAlpha)
  end;

  TBetaImpl = class(TInterfacedObject, IBeta)
  end;

implementation

end.