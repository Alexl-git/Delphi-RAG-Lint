unit uUbaOk;

interface

type
  THead = record
    A: Integer;
    Sub: record
      First: Integer;
      Last: Integer;
    end;
  end;

procedure LoopRuns;
procedure WithWrites;
procedure AddressHandedOn;
procedure PointerWritten;
procedure SameBound(N: Integer);

implementation

procedure Fill(ABuffer: PByte; ASize: Integer);
begin
  if ASize > 0 then ABuffer^ := 0;
end;

procedure Load(var AValue: Integer);
begin
  AValue := 1;
end;

procedure LoopRuns;
var
  R: THead;
  I: Integer;
begin
  for I := 0 to 3 do
    Load(R.A);
  Writeln(R.A); // OK maybe-used-before-assignment
end;

procedure WithWrites;
var
  R: THead;
begin
  with R.Sub do
    First := 1;
  Writeln(R.Sub.First); // OK maybe-used-before-assignment
end;

procedure AddressHandedOn;
var
  Buf: array[0..15] of Byte;
  P: PByte;
begin
  P := @Buf[0];
  Fill(P, 16);
  Writeln(Buf[1]); // OK maybe-used-before-assignment // OK used-before-assignment
end;

procedure PointerWritten;
var
  Buf: array[0..15] of Byte;
  P: PByte;
begin
  P := @Buf[0];
  P^ := 1;
  Writeln(Buf[0]); // OK maybe-used-before-assignment // OK used-before-assignment
end;

procedure SameBound(N: Integer);
var
  A: array[0..99] of Integer;
  I: Integer;
  S: Integer;
begin
  for I := 0 to N do
    A[I] := I;
  S := 0;
  for I := 0 to N do
    S := S + A[I]; // OK maybe-used-before-assignment
  Writeln(S);
end;

end.
