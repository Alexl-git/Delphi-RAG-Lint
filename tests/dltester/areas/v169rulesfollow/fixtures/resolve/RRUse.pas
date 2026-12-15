unit RRUse;

{ Fixture lane v169 RULES-FOLLOW R3. IRrReg is registered, IRrMissing is not.
    assigned Resolve of IRrMissing      -> fires (positive control: fired before R3 too)
    Resolve in an if-condition           -> fires (missed before R3)
    Resolve passed as an argument        -> fires (missed before R3)
    registered IRrReg in an expression   -> silent (negative)
    TryResolve in an expression          -> silent }

interface

type
  IRrReg = interface
  end;

  IRrMissing = interface
  end;

  TRrRegImpl = class(TInterfacedObject, IRrReg)
  end;

procedure RegisterAll;
procedure UseAll;
procedure Take(const A: IRrMissing);

implementation

procedure RegisterAll;
begin
  GlobalContainer.RegisterType<TRrRegImpl>.Implements<IRrReg>;
end;

procedure Take(const A: IRrMissing);
begin
end;

procedure UseAll;
var
  X: IRrMissing;
begin
  X := GlobalContainer.Resolve<IRrMissing>; // FIRE di-resolve-unregistered
  if GlobalContainer.Resolve<IRrMissing> <> nil then // FIRE di-resolve-unregistered
    Take(X);
  Take(GlobalContainer.Resolve<IRrMissing>); // FIRE di-resolve-unregistered
  if GlobalContainer.Resolve<IRrReg> <> nil then
    Take(X);
  if GlobalContainer.TryResolve<IRrMissing>(X) then
    Take(X);
end;

end.
