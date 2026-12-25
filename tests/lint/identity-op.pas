unit IdentityOp;

interface

implementation

procedure P(X: Integer);
var
  R: Integer;
begin
  WriteLn(X + 0);
  WriteLn(X - 0);
  WriteLn(X * 1);
  WriteLn(X div 1);
  WriteLn(X mod 1);
  WriteLn(X shl 0);
  WriteLn(X shr 0);
  WriteLn(X or 0);
  WriteLn(X and 0);
  R := X + 1;
  R := R * 2;
  R := R * 10;
  R := R + 10;
  R := R - 100;
  WriteLn(X div 10);
end;

end.
