unit Types;

interface

type
  TSpot = record
    Left: Integer;
    constructor Create(ALeft: Integer);
  end;

implementation

constructor TSpot.Create(ALeft: Integer);
begin
  Left:= ALeft;
end;

end.
