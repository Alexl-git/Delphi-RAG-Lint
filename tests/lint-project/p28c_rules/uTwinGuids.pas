unit uTwinGuids;

interface

type
  IStore = interface
    ['{3C15D6E3-DF43-4966-9B9E-D971DAD029D1}']
    procedure Save;
  end;

  // the safecall twin of a COM interface has its id on purpose
  IStoreSC = interface
    ['{3C15D6E3-DF43-4966-9B9E-D971DAD029D1}']
    procedure Save; safecall;
  end;

  // the same call with pointers for its optional arguments
  IStoreP = interface
    ['{3C15D6E3-DF43-4966-9B9E-D971DAD029D1}']
    procedure Save;
  end;

  IEnumText = interface
    ['{00020404-0000-0000-C000-000000000046}']
    procedure Next;
  end;

  // the id of the system: two declarations of one interface
  IEnumWide = interface
    ['{00020404-0000-0000-C000-000000000046}']
    procedure Next;
  end;

  IPrinter = interface
    ['{3C15D6E3-DF43-4966-9B9E-D971DAD029D1}'] // HIT
    procedure Print;
  end;

implementation

end.