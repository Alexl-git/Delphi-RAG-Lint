unit uNumOver;

interface

implementation

uses
  System.SysUtils;

type
  THolder = class
  private
    FTotal: Integer;
    FSmall: Word;
  public
    procedure Grow(AStep: Integer; ASmall: Word);
  end;

procedure Fail;
begin
  raise EAbort.Create('overflow');
end;

procedure Vacuous(A, B: Word; C: Cardinal; I: Integer; L: Int64);
begin
  if A + B < A then Fail;       { narrow-bad }
  if B > A + B then Fail;       { mirrored-bad }
  if C + I < C then Fail;       { mixed-sign-bad }
  if L + I < I then Fail;       { widened-bad }
  if C - 1 > C then Fail;       { minus-bad }
  if Word(A + B) < A then Fail; { wrapped by the cast: a working test }
  if A + B < C then Fail;       { other operand }
end;

procedure Plain(A, B: Integer; P, Q: PByte; X, Y: Double);
begin
  if A + B < A then Fail;       { unknown-state-bad }
  if (A + B) <= B then Fail;    { parens-bad }
  if P + A < P then Fail;       { pointers }
  if X + Y < X then Fail;       { floats }
  if A > MaxInt - B then Fail;  { tested before the arithmetic }
  if A + B > A then Fail;       { not the wrap side }
  if A - B < A then Fail;       { not the wrap side }
end;

{$Q+}
procedure Checked(A, B: Integer);
begin
  if A + B < A then Fail;       { checked-bad }
end;
{$Q-}

procedure Unchecked(A, B: Integer; C, D: Cardinal; V, W: Word);
begin
  if A + B < A then Fail;       { wraps as intended }
  if C + D < C then Fail;       { wraps as intended }
  if V + W < V then Fail;       { narrow-unchecked-bad }
end;

{$OVERFLOWCHECKS ON}
procedure THolder.Grow(AStep: Integer; ASmall: Word);
begin
  if FTotal + AStep < FTotal then Fail; { field-bad }
  if FSmall + ASmall < FSmall then Fail; { small-field-bad }
end;

end.