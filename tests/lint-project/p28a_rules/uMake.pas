unit uMake;

interface

type
  TRange = record
    Low, High: Integer;
    constructor Create(pLow, pHigh: Integer);
  end;
  TBox = class
    Size: Integer;
    constructor Create(pSize: Integer);
  end;
function Fresh(pSize: Integer): TBox;
procedure Use;

implementation

constructor TRange.Create(pLow, pHigh: Integer);
begin
  Low := pLow;
  High := pHigh;
end;

constructor TBox.Create(pSize: Integer);
begin
  inherited Create;
  Size := pSize;
end;

function Fresh(pSize: Integer): TBox;
var
  Made: TBox;
begin
  Made := TBox(TBox.NewInstance);
  Made.Create(pSize);
  Result := Made;
end;

procedure Use;
var
  Range: TRange;
  Box: TBox;
begin
  Range.Create(1, 2);
  Box.Create(Range.High); // HIT
end;

end.
