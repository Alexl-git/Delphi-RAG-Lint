unit RFTypes;

{ Fixture lane v169 RULES-FOLLOW: service interfaces and their implementations. }

interface

type
  IRfA = interface
  end;

  IRfB = interface
  end;

  IRfC = interface
  end;

  IRfD = interface
  end;

  TRfA = class(TInterfacedObject, IRfA)
  end;

  TRfB = class(TInterfacedObject, IRfB)
  end;

  TRfC = class(TInterfacedObject, IRfC)
  end;

  TRfD = class(TInterfacedObject, IRfD)
  end;

implementation

end.
