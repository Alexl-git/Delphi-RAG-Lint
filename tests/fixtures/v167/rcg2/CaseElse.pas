unit CaseElse;

interface

type
  TColor = (clRed, clBlue, clGreen);

procedure Bad(K: Integer);
procedure BadString(S: string);
procedure BadRange(K: Integer);
procedure Good(K: Integer);
procedure EnumLike(Color: TColor);
procedure Nested(K: Integer);

implementation

procedure A; begin end;
procedure B; begin end;
procedure C; begin end;
procedure D; begin end;
procedure E; begin end;

procedure Bad(K: Integer);
begin
  case K of  // FIRE case-without-else
    1: A;
    2: B;
    3: C;
    4: D;
  end;
end;

procedure BadString(S: string);
begin
  case S[1] of  // FIRE case-without-else
    'a': A;
    'b': B;
  end;
end;

procedure BadRange(K: Integer);
begin
  case K of  // FIRE case-without-else
    0..9: A;
    10..99: B;
  end;
end;

procedure Good(K: Integer);
begin
  case K of  // GOOD: has an else
    1: A;
    2: B;
    3: C;
    4: D;
  else
    E;
  end;
end;

procedure EnumLike(Color: TColor);
begin
  case Color of  // NEAR-MISS: identifier labels are exhaustive-enum-case's domain
    clRed: A;
    clBlue: B;
  end;
end;

procedure Nested(K: Integer);
begin
  case K of  // GOOD: has an else
    1:
      case K of  // FIRE case-without-else
        1: A;
        2: B;
        3: C;
        4: D;
      end;
  else
    E;
  end;
end;

end.
