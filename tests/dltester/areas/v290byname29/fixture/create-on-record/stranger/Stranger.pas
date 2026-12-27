unit Stranger;

interface

type
  TSpot = class
    constructor Create(ALeft: Integer);
  end;

implementation

constructor TSpot.Create(ALeft: Integer);
begin
  inherited Create;
end;

end.
