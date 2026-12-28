unit uUbA;

interface

type
  TRec = record
    A: Integer;
    B: Integer;
    Sub: record
      First: Integer;
      Last: Integer;
    end;
    procedure Init;
  end;

procedure CounterGuard(K: Integer);
procedure FunctionGuard;
procedure CaseChanged(K: Integer);
procedure PartFill;
procedure LoopFill(N: Integer);
procedure WithRead;
procedure AddressRead;
procedure PointerCopy;
procedure PartialArray;
procedure ChangedBound(N: Integer);
procedure SameGuard(K: Integer);

implementation

var
  GTick: Integer;

procedure TRec.Init;
begin
  A := 0;
  B := 0;
end;

function NextFlag: Integer;
begin
  Inc(GTick);
  Result := GTick and 1;
end;

procedure Load(var AValue: Integer);
begin
  AValue := 1;
end;

procedure CounterGuard(K: Integer);
var
  X: Integer;
begin
  if K = 1 then X := 5;
  Inc(K);
  if K = 1 then
    Writeln(X);
end;

procedure FunctionGuard;
var
  X: Integer;
begin
  if NextFlag = 1 then X := 5;
  if NextFlag = 1 then
    Writeln(X);
end;

procedure CaseChanged(K: Integer);
var
  X: Integer;
begin
  case K of
    1: X := 5;
  end;
  Inc(K);
  case K of
    1: Writeln(X);
  end;
end;

procedure PartFill;
var
  R: TRec;
begin
  Load(R.A);
  Writeln(R.B);
end;

procedure LoopFill(N: Integer);
var
  R: TRec;
  I: Integer;
begin
  for I := 1 to N do
    Load(R.A);
  Writeln(R.A); // HIT maybe-used-before-assignment
end;

procedure WithRead;
var
  R: TRec;
begin
  with R.Sub do // HIT maybe-used-before-assignment
    Writeln(First);
  Writeln(R.A); // the same local: named in the finding above
end;

procedure AddressRead;
var
  Buf: array[0..15] of Byte;
  P: PByte;
begin
  P := @Buf[0];
  Writeln(P^);
  Writeln(Buf[1]); // HIT maybe-used-before-assignment
end;

procedure PointerCopy;
var
  Buf: array[0..15] of Char;
  P: PChar;
begin
  P := Buf; // HIT maybe-used-before-assignment
  Writeln(P);
end;

procedure PartialArray;
var
  A: array[0..9] of Integer;
  I: Integer;
  S: Integer;
begin
  for I := 0 to 3 do
    A[I] := I;
  S := 0;
  for I := 0 to 9 do
    S := S + A[I];
  Writeln(S);
end;

procedure ChangedBound(N: Integer);
var
  A: array[0..99] of Integer;
  I: Integer;
  S: Integer;
begin
  for I := 0 to N do
    A[I] := I;
  N := N + 5;
  S := 0;
  for I := 0 to N do
    S := S + A[I]; // HIT maybe-used-before-assignment
  Writeln(S);
end;

procedure SameGuard(K: Integer);
var
  X: Integer;
begin
  if K = 1 then X := 5;
  if K = 1 then
    Writeln(X); // OK maybe-used-before-assignment
end;

end.
