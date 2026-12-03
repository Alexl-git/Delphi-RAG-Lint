unit NwFactory;

{ Fixture v166 R4: the generic factory (wildcard). }

interface

function Make<I: IInterface>: I;

implementation

function Make<I>: I;
begin
  Result := GlobalContainer.Resolve<I>;
end;

end.