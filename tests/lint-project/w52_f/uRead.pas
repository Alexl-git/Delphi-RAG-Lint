unit uRead;

interface

uses
  System.Classes;

type
  THead = record
    Size: Integer;
    Kind: Integer;
  end;
  TBoth = record
    case Byte of
      0: (Whole: Integer);
      1: (Low, High: Word);
  end;

procedure PartFill;
procedure PartFillLoop;
procedure PartFillRead(AIndex: Integer);
procedure FullFill;
procedure Counted(N: Integer);
procedure CountedSame(N: Integer);
procedure Asked;
procedure OtherField(AStream: TStream);
procedure SameField(AStream: TStream);
procedure Overlay(AStream: TStream);
procedure ReadyBuffer;
procedure FilledBuffer(AStream: TStream);

implementation

procedure Use(A: Integer);
begin
  Writeln(A);
end;

procedure PartFill;
var
  A: array[0..9] of Integer;
  I: Integer;
begin
  for I:= 0 to 3 do A[I]:= I;
  Use(A[7]);
end;

procedure PartFillLoop;
var
  A: array[0..9] of Integer;
  I: Integer;
begin
  for I:= 0 to 3 do A[I]:= I;
  for I:= 0 to 9 do
    Use(A[I]);
end;

procedure PartFillRead(AIndex: Integer);
var
  A: array[0..9] of Integer;
  I: Integer;
begin
  for I:= 0 to 3 do A[I]:= I;
  Use(A[2]); // OK used-before-assignment
  for I:= 1 to 3 do
    Use(A[I]); // OK used-before-assignment
  Use(A[AIndex]); // OK used-before-assignment
end;

procedure FullFill;
var
  A: array[0..9] of Integer;
  I: Integer;
begin
  for I:= 0 to 9 do A[I]:= I;
  Use(A[7]); // OK used-before-assignment
end;

procedure Counted(N: Integer);
var
  X: Integer;
begin
  if N > 0 then X:= 1;
  Inc(N);
  if N > 0 then Use(X); // HIT maybe-used-before-assignment
end;

procedure CountedSame(N: Integer);
var
  X: Integer;
begin
  if N > 0 then X:= 1;
  Use(N);
  if N > 0 then Use(X); // OK maybe-used-before-assignment
end;

procedure Asked;
var
  X, N: Integer;
begin
  Readln(N);
  if N > 0 then X:= 1;
  Readln(N);
  if N > 0 then Use(X); // HIT maybe-used-before-assignment
end;

procedure OtherField(AStream: TStream);
var
  H: THead;
begin
  AStream.ReadBuffer(H.Size, SizeOf(H.Size));
  Use(H.Kind);
end;

procedure SameField(AStream: TStream);
var
  H: THead;
begin
  AStream.ReadBuffer(H.Size, SizeOf(H.Size));
  Use(H.Size); // OK used-before-assignment
end;

procedure Overlay(AStream: TStream);
var
  B: TBoth;
begin
  AStream.ReadBuffer(B.Whole, 4);
  Use(B.Low); // OK used-before-assignment
end;

{ this one looks at the array it is handed }
procedure ReadyCheck(AValue: Integer; ASize: Integer);
begin
  Writeln(AValue, ASize);
end;

procedure ReadyBuffer;
var
  A: array[0..9] of Integer;
begin
  ReadyCheck(A[0], 4); // HIT used-before-assignment
end;

procedure FilledBuffer(AStream: TStream);
var
  A: array[0..9] of Integer;
begin
  AStream.ReadBuffer(A[0], SizeOf(A));
  Use(A[0]); // OK used-before-assignment
end;

end.
