unit uSameTest;

{ used-before-assignment: the value is set and read under the same test, and nothing in between changes what the test
  looks at (PREC28-B). }

interface

type
  TKind = (kOne, kTwo);
  TPoint2 = record
    X, Y: Double;
  end;

function SameKind(AKind: TKind; AExtra: Boolean): Integer;
function BothSame(ACount: Integer; AOn: Boolean): Integer;
function Opposite(AOn: Boolean): Integer;
function SameArm(AKind: Integer): Integer;
function WhileSame(AItem: TObject): Integer;
function Changed(ACount: Integer): Integer;
function OtherTest(ACount: Integer): Integer;
function InnerTest(ACount: Integer; AMore: Boolean): Integer;
function ThroughUnitName(AAngle: Double): Double;
procedure Turn(const AAngle: Double; out ASin, ACos: Double); overload;
procedure Turn(const AAngle, ARadius: Double; out ASin, ACos: Double); overload;
function ByCount(AAngle: Double): Double;

implementation

function SameKind(AKind: TKind; AExtra: Boolean): Integer;
var
  Handle: Integer;
begin
  Result := 0;
  if (AKind = kTwo) then
    Handle := 5;
  if AExtra then
    Inc(Result);
  if (AKind = kTwo) then
    Result := Result + Handle;
end;

function BothSame(ACount: Integer; AOn: Boolean): Integer;
var
  Handle: Integer;
begin
  Result := 0;
  if AOn and (ACount > 3) then
    Handle := 5;
  if AOn and (ACount > 3) then
    Result := Handle + 1;
end;

function Opposite(AOn: Boolean): Integer;
var
  Handle: Integer;
begin
  Result := 0;
  if AOn then
    Inc(Result)
  else
    Handle := 5;
  if not AOn then
    Result := Handle + 1;
end;

function SameArm(AKind: Integer): Integer;
var
  Handle, Weight: Integer;
begin
  Result := 0;
  case AKind of
    1: Handle := 5;
    2: Weight := 6;
  end;
  case AKind of
    1: Result := Handle + 1;
    3: Result := Weight + 1; // HIT
  end;
end;

function WhileSame(AItem: TObject): Integer;
var
  Handle: Integer;
begin
  Result := 0;
  if Assigned(AItem) then
    Handle := 5;
  while Assigned(AItem) do
  begin
    Result := Result + Handle;
    AItem := nil;
  end;
end;

function Changed(ACount: Integer): Integer;
var
  Handle: Integer;
begin
  Result := 0;
  if ACount > 3 then
    Handle := 5;
  ACount := ACount + 2;
  if ACount > 3 then
    Result := Handle + 1; // HIT
end;

function OtherTest(ACount: Integer): Integer;
var
  Handle: Integer;
begin
  Result := 0;
  if ACount > 3 then
    Handle := 5;
  if ACount > 2 then
    Result := Handle + 1; // HIT
end;

function InnerTest(ACount: Integer; AMore: Boolean): Integer;
var
  Handle: Integer;
begin
  Result := 0;
  if ACount > 3 then
    if AMore then
      Handle := 5;
  if ACount > 3 then
    Result := Handle + 1; // HIT
end;

procedure Turn(const AAngle: Double; out ASin, ACos: Double);
begin
  ASin := AAngle;
  ACos := 1 - AAngle;
end;

procedure Turn(const AAngle, ARadius: Double; out ASin, ACos: Double);
begin
  ASin := AAngle * ARadius;
  ACos := 1 - ASin;
end;

function ByCount(AAngle: Double): Double;
var
  P: TPoint2;
begin
  Turn(AAngle, P.Y, P.X);
  Result := P.X + P.Y;
end;

function ThroughUnitName(AAngle: Double): Double;
var
  P: TPoint2;
begin
  uSameTest.Turn(AAngle, P.Y, P.X);
  Result := P.X + P.Y;
end;

end.