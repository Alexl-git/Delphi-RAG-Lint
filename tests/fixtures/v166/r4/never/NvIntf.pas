unit NvIntf;

{ Fixture v166 R4. }

interface

type
  IResolved = interface
    procedure A;
  end;

  IInjected = interface
    procedure B;
  end;

  ILazyInjected = interface
    procedure C;
  end;

  IUnused = interface
    procedure D;
  end;

  IInstanceReg = interface
    procedure E;
  end;

implementation

end.