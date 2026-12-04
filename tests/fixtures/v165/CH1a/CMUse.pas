unit CMUse;

{ Fixture v165 CH1a: the resolve sites. ISvcC is resolved and registered
  nowhere; TMaker resolves its own type parameter (not a service). }

interface

uses
  CMIntf;

procedure UseAll;
procedure UseA;

type
  TMaker<I: IInterface> = class
    class function Make: I;
  end;

implementation

procedure UseAll;
var
  X: IInterface;
begin
  X := GlobalContainer.Resolve<ISvcA>;
  X := GlobalContainer.Resolve<ISvcB>;
  X := GlobalContainer.Resolve<ISvcC>;
  X := GlobalContainer.Resolve<ISvcE>;
end;

procedure UseA;
var
  X: IInterface;
begin
  X := GlobalContainer.Resolve<CMIntf.ISvcA>;
end;

class function TMaker<I>.Make: I;
begin
  Result := GlobalContainer.Resolve<I>;
end;

end.