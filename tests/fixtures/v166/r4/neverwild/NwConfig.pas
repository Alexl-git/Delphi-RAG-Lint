unit NwConfig;

{ Fixture v166 R4: INwB is registered and never named, but the factory resolves a generic parameter. }

interface

procedure RegisterNw;

implementation

uses
  NwIntf;

type
  TNwAImpl = class(TInterfacedObject, INwA)
    procedure A;
  end;

  TNwBImpl = class(TInterfacedObject, INwB)
    procedure B;
  end;

procedure TNwAImpl.A;
begin
end;

procedure TNwBImpl.B;
begin
end;

procedure RegisterNw;
begin
  GlobalContainer.RegisterType<TNwAImpl>.Implements<INwA>;
  GlobalContainer.RegisterType<TNwBImpl>.Implements<INwB>;
end;

end.