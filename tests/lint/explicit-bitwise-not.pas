unit explicit_bitwise_not;

{ explicit-bitwise-not (1.67 RC-P, PRO-GAPS P3.3): `not <number literal>` is evaluated in the literal's
  own integer type, not in the type of the context. Lines marked FIRE must report; every other `not`
  stays silent. }

interface

const
  MASK = not $0F;                             // FIRE
  ZERO_INV = not 0;                           // FIRE
  BYTE_MASK = not Byte($0F);
  NEG = -1;

procedure P(var W: Word; Ready: Boolean; X: Integer);

implementation

procedure P(var W: Word; Ready: Boolean; X: Integer);
var
  B: Boolean;
begin
  W := W and not 3;                           // FIRE
  W := W and not Word(3);
  W := W and not BYTE_MASK;
  if not Ready then
    W := 0;
  B := not (X > 0);
  B := B or not True;
  X := not X;
  X := X and not NEG;
  if B then
    W := W + 1;
end;

end.