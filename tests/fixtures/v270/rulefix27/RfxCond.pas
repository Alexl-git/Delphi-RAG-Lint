unit RfxCond;

{ contradictory-condition fixture (2.7 RULEFIX27). a HIT comment = reported, every other line is not. }

interface

type
  TKind = (kOne, kTwo, kThree);
  TAlias = (aFirst, aSecond, aLast = aSecond);

  TPt = record
    A, B: Integer;
  end;

  TOwner = class
  private
    FCount: Integer;
    FOpen: Boolean;
    procedure Change;
    function GetNext: Integer;
  public
    procedure FieldTests;
    procedure FieldChanged;
    procedure PropertyTests;
    property Next: Integer read GetNext;
  end;

procedure Main(X: Integer; K: TKind; B: Boolean; const S: string; D: Double);

implementation

var
  GOut: Integer;

procedure Bump(var pX: Integer);
begin
  Inc(pX);
end;

procedure TakeValue(pX: Integer);
begin
  GOut := pX;
end;

function ReadNext: Integer;
begin
  Inc(GOut);
  Result := GOut;
end;

procedure TOwner.Change;
begin
  Inc(FCount);
end;

function TOwner.GetNext: Integer;
begin
  Inc(FCount);
  Result := FCount;
end;

procedure OrAlways(X: Integer; K: TKind; const S: string; C: Char);
begin
  if (X <> 1) or (X <> 2) then GOut := 1; // HIT
  if (X >= 1) or (X <= 5) then GOut := 1; // HIT
  if (X < 10) or (X = 3) or (X > 4) then GOut := 1; // HIT
  if (K <> kOne) or (K <> kTwo) then GOut := 1; // HIT
  if (S <> 'a') or (S <> 'b') then GOut := 1; // HIT
  while (C <> 'x') or (C <> 'y') do GOut := 1; // HIT
end;

procedure AndNever(X: Integer; K: TKind; B: Boolean; const S: string);
begin
  if (X = 1) and (X = 2) then GOut := 1; // HIT
  if (K = kOne) and (K = kTwo) then GOut := 1; // HIT
  if (S = 'a') and (S = 'b') then GOut := 1; // HIT
  if B and not B then GOut := 1; // HIT
end;

procedure ElseIfs(X: Integer; K: TKind; B: Boolean);
begin
  if X > 5 then GOut := 1
  else if X > 10 then GOut := 2; // HIT

  if K = kOne then GOut := 1
  else if K = kTwo then GOut := 2
  else if (K = kOne) and B then GOut := 3; // HIT

  if B then GOut := 1
  else if not B then GOut := 2 // HIT
  else GOut := 3;

  if (X = 1) or (X = 2) then GOut := 1
  else if X = 3 then GOut := 2
  else if X = 2 then GOut := 3; // HIT
end;

procedure Inner(X: Integer; K: TKind; B: Boolean);
begin
  if X = 1 then
  begin
    GOut := 1;
    if X = 2 then GOut := 2; // HIT
  end;
  if X > 5 then
    if X > 3 then GOut := 3; // HIT
  if K = kOne then
    if K <> kTwo then GOut := 4; // HIT
  if B then
  begin
    TakeValue(X);
    if not B then GOut := 5; // HIT
  end;
  if (X >= 0) and (X < 10) then
    if X >= 20 then GOut := 6; // HIT
end;

procedure Later(X: Integer; B: Boolean);
begin
  if X <= 0 then Exit;
  if X < 0 then GOut := 1; // HIT
  if B then
    raise TObject.Create;
  GOut := 2;
  if B then GOut := 3; // HIT
end;

procedure InCase(X: Integer; K: TKind);
begin
  case K of
    kOne: if K = kTwo then GOut := 1; // HIT
    kTwo, kThree: if K = kTwo then GOut := 2;
  end;
  case X of
    1: if X > 3 then GOut := 1; // HIT
    2..4: if X > 3 then GOut := 2;
  end;
end;

procedure TOwner.FieldTests;
begin
  if FCount > 5 then
    if FCount < 3 then GOut := 1; // HIT
  if FOpen then
    GOut := 2
  else if FOpen and (GOut > 1) then // HIT
    GOut := 3;
end;

{ ---- nothing below may be reported ---- }

procedure TOwner.FieldChanged;
begin
  if FCount > 5 then
  begin
    Change;
    if FCount < 3 then GOut := 1;
  end;
  if not FOpen then
  begin
    FOpen := True;
    if FOpen then GOut := 2;
  end;
end;

procedure TOwner.PropertyTests;
begin
  if Next = 1 then
    if Next = 2 then GOut := 1;
  if (Next <> 1) or (Next <> 2) then GOut := 1;
end;

procedure Changed(X: Integer; B: Boolean);
var
  P: PInteger;
begin
  if X > 5 then
  begin
    X := X - 5;
    if X > 5 then GOut := 1;
    Dec(X);
    if X > 5 then GOut := 1;
  end
  else
  begin
    Bump(X);
    if X > 5 then GOut := 2;
  end;
  if X = 1 then
  begin
    P := @X;
    P^ := 2;
    if X = 2 then GOut := 3;
  end;
  if B then GOut := 1;
  if B then GOut := 2;
end;

procedure Loops(X, N: Integer);
var
  I: Integer;
  First: Boolean;
begin
  First := True;
  if X > 5 then
    while X > 3 do Dec(X);
  for I := 1 to N do
  begin
    if First then GOut := 1
    else GOut := 2;
    if I = 1 then GOut := 3;
    First := False;
  end;
  if X = 0 then
    repeat
      if X = 3 then GOut := 4;
      Inc(X);
    until X = 9;
end;

procedure Undecided(X: Integer; K: TKind; const S: string);
begin
  if X > 5 then GOut := 1
  else if X > 3 then GOut := 2
  else if X = 3 then GOut := 3;
  if (X < 1) or (X > 5) then GOut := 1;
  if (X <> 1) or (K <> kTwo) then GOut := 1;
  if (K = kOne) or (K = kTwo) then GOut := 1;
  if (S = 'a') or (S = 'A') then GOut := 1;
  if (X <> 1) and (X <> 2) then GOut := 1;
end;

{ the last test only names the rest: documentation, no dead branch }
procedure SpelledOut(X: Integer);
begin
  if X > 0 then GOut := 1
  else if X <= 0 then GOut := 2;
end;

procedure Aliases(A: TAlias);
begin
  if (A = aSecond) and (A = aLast) then GOut := 1;
end;

procedure Calls;
begin
  if (ReadNext <> 1) or (ReadNext <> 2) then GOut := 1;
  if ReadNext = 1 then GOut := 1
  else if ReadNext = 1 then GOut := 2
  else if ReadNext > 0 then GOut := 3;
end;

procedure InsideWith(X: Integer; const R: TPt);
var
  A: Integer;
begin
  A := X;
  if A = 1 then
    with R do
      if A = 2 then GOut := 1;
end;

procedure NestedWrites(X: Integer);

  procedure SetIt;
  begin
    X := 2;
  end;

begin
  if X = 1 then
  begin
    SetIt;
    if X = 2 then GOut := 1;
  end;
end;

procedure AfterTry(X: Integer);
begin
  try
    if X > 5 then Exit;
    GOut := 10 div X;
  finally
    if X > 5 then GOut := 0;
  end;
end;

function Fetch(var pX: Integer): Boolean;
begin
  Inc(pX);
  Result := pX < 9;
end;

function FetchKind(var pK: TKind): Boolean;
begin
  pK := kBlue;
  Result := True;
end;

procedure WrittenInTheCondition(X: Integer; K: TKind);
begin
  if X = 1 then
    if Fetch(X) and (X = 2) then
      GOut := 1;
  if (K = kRed) and FetchKind(K) and (K = kBlue) then
    GOut := 2;
end;

procedure Impossible(X: Integer);
begin
  if X >= 5 then
    GOut := 1
  else if X < 5 then
    GOut := 2
  else
    raise Exception.Create('X');
  if X >= 5 then
    GOut := 1
  else if X < 5 then
    GOut := 2
  else
  begin
    Assert(False);
  end;
end;

procedure Main(X: Integer; K: TKind; B: Boolean; const S: string; D: Double);
begin
  WrittenInTheCondition(X, K); Impossible(X);
  OrAlways(X, K, S, 'c'); AndNever(X, K, B, S); ElseIfs(X, K, B); Inner(X, K, B); Later(X, B); InCase(X, K);
  Changed(X, B); Loops(X, 3); Undecided(X, K, S); SpelledOut(X); Aliases(aFirst); Calls; InsideWith(X, Default(TPt));
  NestedWrites(X); AfterTry(X);
end;

end.
