program Resolving;

uses
  Spring.Container,
  uPlans in 'uPlans.pas';

type
  IOther = interface
    ['{7E0C2B53-6C0E-4E0D-9C1B-0C7C7F4B0A12}']
  end;

  TOther = class(TInterfacedObject, IOther)
  end;

var
  Other: TUnknownThing; // of a unit that no index knows; its method has the name of TPlans.CreateNew

begin
  Other.CreateNew(nil);
  GlobalContainer.RegisterType<TOther>.Implements<IOther>;
  GlobalContainer.Build;
  TPlans.Open(nil);
end.
