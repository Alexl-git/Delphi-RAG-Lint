unit MagicLiteralFp24;

interface

implementation

procedure Shifts(X: Integer; var R: Integer);
begin
  R := (X shl 8) or (X shr 16);
end;

procedure TimeUnits(S: Integer; var R: Double);
begin
  R := S / 86400;
  R := R + S / 3600 + S * 1000 + S * 60.00;
end;

procedure Bom(const B: array of Byte; var R: Boolean);
begin
  if B[0] = $EF then R := True;
  if B[1] = $BB then R := True;
  if B[2] = $BF then R := True;
end;

const
  Coeffs: array[0..3] of Double = (0.125, 3.75, 9.5, 12.25);

procedure Control(Count: Integer; var R: Boolean);
begin
  if Count > 37 then R := True;
  R := R and (Count shl Count > 0);
end;

end.
