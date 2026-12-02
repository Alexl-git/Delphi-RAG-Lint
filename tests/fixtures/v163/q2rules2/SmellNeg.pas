unit SmellNeg;

{ v163 Q2RULES2 negative fixture: near misses of the three G-60 smell rules. Nothing in this unit
  may report replace-temp-with-query, primitive-obsession or derived-variable, except the
  one line marked FIRE: the virtual ancestor is where the override's shape is decided. }

interface

type
  TBase = class
  public
    procedure Configure(const AHost, AUser, APass: string; APort: Integer); virtual;  // FIRE primitive-obsession
  end;

  TCart = class(TBase)
  private
    FCount: Integer;
    FPrice: Double;
    FSum: Double;
    FLast: Double;
    FMixed: Double;
    FAcc: Double;
  public
    procedure Configure(const AHost, AUser, APass: string; APort: Integer); override;
    procedure Three(const A, B, C: string);
    procedure MixedTypes(const AName: string; ACount: Integer; APrice: Double; AFlag: Boolean);
    procedure WithObject(const AName, AStreet, ACity: string; AOwner: TObject);
    procedure SetCount(AValue: Integer);
    procedure SetPrice(AValue: Double);
    procedure Accumulate(AValue: Double);
    function TwoWrites: Double;
    function ParamTemp(AFactor: Double): Double;
    function CopyTemp: Double;
    function CallTemp: Double;
    function LoopTemp: Double;
    function ChangedField: Double;
    function PassedTemp: Double;
    function UnusedTemp: Double;
    function BranchTemp(AFlag: Boolean): Double;
  end;

implementation

procedure Report(var AValue: Double);
begin
  AValue:= AValue + 1;
end;

procedure TBase.Configure(const AHost, AUser, APass: string; APort: Integer);
begin
end;

procedure TCart.Configure(const AHost, AUser, APass: string; APort: Integer);
begin
end;

procedure TCart.Three(const A, B, C: string);
begin
end;

procedure TCart.MixedTypes(const AName: string; ACount: Integer; APrice: Double; AFlag: Boolean);
begin
end;

procedure TCart.WithObject(const AName, AStreet, ACity: string; AOwner: TObject);
begin
end;

{ FSum: two sites, two different expressions -- not one derived formula }
procedure TCart.SetCount(AValue: Integer);
begin
  FCount:= AValue;
  FSum:= FCount * FPrice;
  FLast:= AValue;
  FMixed:= FCount + FPrice;
end;

procedure TCart.SetPrice(AValue: Double);
begin
  FPrice:= AValue;
  FSum:= FPrice * FCount + 1;
  FLast:= AValue;
  FMixed:= FCount + FPrice;
  Report(FMixed);
end;

{ FAcc reads itself: an accumulator, not a derived value }
procedure TCart.Accumulate(AValue: Double);
begin
  FAcc:= FAcc + FPrice;
  FAcc:= FAcc + FPrice;
end;

function TCart.TwoWrites: Double;
var
  T: Double;
begin
  T:= FCount * FPrice;
  T:= T + 1;
  Result:= T;
end;

function TCart.ParamTemp(AFactor: Double): Double;
var
  T: Double;
begin
  T:= FPrice * AFactor;
  Result:= T;
end;

function TCart.CopyTemp: Double;
var
  T: Double;
begin
  T:= FPrice;
  Result:= T * 2;
end;

function TCart.CallTemp: Double;
var
  T: Double;
begin
  T:= FPrice * Random(10);
  Result:= T;
end;

function TCart.LoopTemp: Double;
var
  I: Integer;
  T: Double;
begin
  Result:= 0;
  for I:= 1 to FCount do
  begin
    T:= FPrice * FCount;
    Result:= Result + T;
  end;
end;

function TCart.ChangedField: Double;
var
  T: Double;
begin
  T:= FPrice * FCount;
  FPrice:= 0;
  Result:= T;
end;

function TCart.PassedTemp: Double;
var
  T: Double;
begin
  T:= FPrice * FCount;
  Report(T);
  Result:= T;
end;

function TCart.UnusedTemp: Double;
var
  T: Double;
begin
  T:= FPrice * FCount;
  Result:= 0;
end;

function TCart.BranchTemp(AFlag: Boolean): Double;
var
  T: Double;
begin
  Result:= 0;
  if AFlag then
    T:= FPrice * FCount
  else
    T:= 0;
  Result:= T;
end;

end.
