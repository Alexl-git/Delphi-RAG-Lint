unit DiOwn;

{ Control: the unit declares its own Resolve -- the call is this unit's method, not the container's. }

interface

type
  TLocator = class
    function Resolve<T>: T;
    procedure Fill(const AList: TStrings);
  end;

implementation

function TLocator.Resolve<T>: T;
begin
  Result := Default(T);
end;

procedure TLocator.Fill(const AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
    Resolve<IFoo>.Run(I);
end;

end.
