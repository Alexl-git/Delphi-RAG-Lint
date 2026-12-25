unit RfxSame;

{ comparison-same-operands fixture (2.7 RULEFIX27). a HIT comment = reported, every other line is not. }

interface

type
  TPt = record
    A, B: Integer;
  end;

  TOwner = class
  private
    FWidth, FHeight: Integer;
    FOn: Boolean;
    function GetNext: Integer;
  public
    function Area(const pR, pS: TPt): Integer;
    property Next: Integer read GetNext;
  end;

procedure Main(X, Y: Integer; D: Double; P, Q: Boolean);

implementation

var
  GSeed: Integer;
  GOut: Integer;

function ReadByte: Integer;
begin
  Inc(GSeed);
  Result := GSeed;
end;

function TOwner.GetNext: Integer;
begin
  Inc(FWidth);
  Result := FWidth;
end;

function TOwner.Area(const pR, pS: TPt): Integer;
begin
  Result := FWidth - FWidth; // HIT
  Result := Result + (pR.B - pR.B); // HIT
  Result := Result + (pR.B - pS.B) + (FWidth - FHeight);
  if FOn and FOn then Inc(Result); // HIT
  if Next = Next then Inc(Result);
  Result := Result + (Next - Next);
end;

procedure Main(X, Y: Integer; D: Double; P, Q: Boolean);
var
  E: Extended;
begin
  GOut := X - X; // HIT
  GOut := X div X; // HIT
  GOut := X mod X; // HIT
  E := D / D; // HIT
  E := E + (D - D); // HIT
  if P and P then GOut := 1; // HIT
  if P or P then GOut := 1; // HIT
  if P xor P then GOut := 1; // HIT
  if X = X then GOut := 2; // HIT
  if X <> X then GOut := 2; // HIT
  if X <= X then GOut := 2; // HIT
  if X >= X then GOut := 2; // HIT

  if D <> D then GOut := 3;
  if D = D then GOut := 3;
  if E <> E then GOut := 3;
  GOut := ReadByte - ReadByte;
  if ReadByte = ReadByte then GOut := 4;
  if ReadByte <> ReadByte then GOut := 4;
  GOut := ReadByte xor ReadByte;
  GOut := X + X;
  GOut := X * X;
  GOut := X shl X;
  GOut := X - Y;
  if P and Q then GOut := 5;
end;

end.
