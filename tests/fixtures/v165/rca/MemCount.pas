unit MemCount;

// Fixture for memory-op-count-exceeds-buffer. Every line that must report ends in a FIRE marker comment.

interface

type
  TRec = record
    A: Integer;
    B: Integer;
  end;

procedure Bad;
procedure Good;
procedure Near;
procedure NearVar(var V: Integer);

implementation

procedure Bad;
var
  A1: array[0..9] of Byte;
  A2: array[0..19] of Byte;
  I1: Integer;
  I2: Int64;
begin
  Move(A2, A1, SizeOf(A2)); // FIRE memory-op-count-exceeds-buffer
  FillChar(A1, 64, 0); // FIRE memory-op-count-exceeds-buffer
  CopyMemory(@I1, @I2, 8);
  MoveMemory(A1, A2, 11); // FIRE memory-op-count-exceeds-buffer
  Move(I2, I1, SizeOf(I2)); // FIRE memory-op-count-exceeds-buffer
end;

procedure Good;
var
  A1: array [0 .. 9] of Byte;
  A2: array[0..19] of Byte;
begin
  Move(A2, A1, SizeOf(A1));
  FillChar(A1, SizeOf(A1), 0);
  FillChar(A1, 10, 0);
  Move(A1, A2, 5);
end;

procedure Near(P: Pointer; var Dyn: TBytes);
var
  A1: array[0..9] of Byte;
  A2: array[0..19] of Byte;
  R1, R2: TRec;
  N: Integer;
  S: string;
begin
  Move(A1, A2, SizeOf(A1));
  Move(R2, R1, SizeOf(R2));
  FillChar(R1, 64, 0);
  FillChar(P^, 64, 0);
  FillChar(Dyn[0], 64, 0);
  FillChar(S, 64, 0);
  FillChar(A1, N, 0);
  Move(A2[2], A1, 15); // FIRE memory-op-count-exceeds-buffer
  // FillChar(A1, 64, 0);
end;

procedure NearVar(var V: Integer);
var
  A1: array[0..9] of Byte;
begin
  FillChar(V, 64, 0);
  FillChar(A1, SizeOf(A1) (* c *), 0);
end;

end.
