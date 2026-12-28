unit Flows;

interface

type
  TFlow = class
    procedure Flush;
  end;

  TFileFlow = class(TFlow)
    procedure Lock;
  end;

  TDeepFlow = class(TFileFlow)
    procedure Mark;
  end;

implementation

end.