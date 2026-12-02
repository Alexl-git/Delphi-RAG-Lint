unit SmellPos;

{ v163 Q2RULES2 positive controls: every line carrying "// FIRE <rule>" must report that rule,
  every other line of this unit must stay silent for the three G-60 smell rules. }

interface

type
  TOrder = class
  private
    FQuantity: Integer;
    FItemPrice: Double;
    FDiscount: Double;
    FTotal: Double;  // FIRE derived-variable
    FName: string;
  public
    constructor Create;
    procedure SetQuantity(AValue: Integer);
    procedure SetItemPrice(AValue: Double);
    function Price: Double;
    function Label1: string;
    procedure SetAddress(const AStreet, ACity, AZip: string; ANumber: Integer);  // FIRE primitive-obsession
  end;

procedure Ship(const AName, AStreet, ACity, AZip: string);  // FIRE primitive-obsession

implementation

procedure LocalShip(AWeight, AHeight, AWidth, ADepth: Double);  // FIRE primitive-obsession
begin
end;

procedure Ship(const AName, AStreet, ACity, AZip: string);
begin
end;

constructor TOrder.Create;
begin
  FTotal:= 0;
end;

procedure TOrder.SetQuantity(AValue: Integer);
begin
  FQuantity:= AValue;
  FTotal:= FQuantity * FItemPrice;
end;

procedure TOrder.SetItemPrice(AValue: Double);
begin
  FItemPrice:= AValue;
  FTotal:= FQuantity * FItemPrice;
end;

function TOrder.Price: Double;
var
  BasePrice: Double;
begin
  BasePrice:= FQuantity * FItemPrice;  // FIRE replace-temp-with-query
  if BasePrice > 1000 then
    Result:= BasePrice * 0.95
  else
    Result:= BasePrice * 0.98;
end;

function TOrder.Label1: string;
begin
  var Shown:= FName + ' x' + IntToStrSafe;  // FIRE replace-temp-with-query
  Result:= Shown;
end;

procedure TOrder.SetAddress(const AStreet, ACity, AZip: string; ANumber: Integer);
begin
end;

end.
