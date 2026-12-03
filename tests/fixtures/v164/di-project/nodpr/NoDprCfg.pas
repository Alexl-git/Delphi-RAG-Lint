unit NoDprCfg;

{ Fixture v164 D1: a unit indexed without any program. Nothing calls
  RegisterAll and IMissing is registered nowhere, but without a program the
  closure is not whole (the caller and the registration may live in the
  application that uses this unit): di-registration-unreachable and
  di-resolve-unregistered stay silent. A duplicate inside one routine needs no
  reachability and still reports. }

interface

type
  IHere = interface
  end;

  IMissing = interface
  end;

  THereImpl = class(TInterfacedObject, IHere)
  end;

procedure RegisterAll;
procedure UseAll;

implementation

procedure RegisterAll;
begin
  GlobalContainer.RegisterType<THereImpl>.Implements<IHere>;
  GlobalContainer.RegisterType<THereImpl>.Implements<IHere>; // FIRE di-duplicate-registration
end;

procedure UseAll;
var
  X: IInterface;
begin
  X := GlobalContainer.Resolve<IMissing>;
end;

end.
