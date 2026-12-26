unit SwapNoTemp;

interface

implementation

procedure Bad(var A, B: Integer);
begin
  A := B;
  B := A;                                   // HIT_A: A is already overwritten, B := B
end;

procedure Good(var A, B, C: Integer);
var T: Integer;
begin
  T := A;                                   // proper swap through a temp
  A := B;
  B := T;
  A := B;
  B := C;                                   // NOT_A: different source
  A := B;
  B := A + 1;                               // NOT_B: rhs is an expression (known FP shape: intentional copy-then-derive)
  A := B;
  C := 0;
  B := A;                                   // NOT_C: not adjacent statements
end;

procedure Store(AField: TField; AEdit: TEdit; var P, Q: TPoint);
begin
  AField.AsString := AEdit.Text;
  AEdit.Text := AField.AsString;            // NOT_D: shows what was stored
  P.X := Q.X;
  Q.X := P.X;                               // HIT_E
  P.X := P.Y;
  P.Y := P.X;                               // HIT_F
end;

end.
