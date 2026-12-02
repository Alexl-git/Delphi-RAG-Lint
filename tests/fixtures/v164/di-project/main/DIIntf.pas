unit DIIntf;

{ Fixture v164 D1: the service interfaces. Method names are unique so no
  registering routine shares a name with an interface method. }

interface

type
  IAlpha = interface
    procedure DoAlpha;
  end;

  IBeta = interface
    procedure DoBeta;
  end;

  IChildOfBeta = interface(IBeta)
    procedure DoChild;
  end;

  IGamma = interface
  end;

  IDup1 = interface
  end;

  IDup2 = interface
  end;

  INamedSvc = interface
  end;

  IByInstance = interface
  end;

  ISelfSvc = interface
  end;

  IOrphan = interface
  end;

  IOrphanDead = interface
  end;

  IOrphanDeep = interface
  end;

  IGen<T> = interface
  end;

  TAlphaThing = class
  end;

  TBetaThing = class
  end;

implementation

end.
