unit SizeofManagedType;

// Fixture for rule sizeof-managed-type.
// Hits: SizeOf(<string / TBytes / interface variable>) as the byte count of a Move / FillChar / Write* / Read* whose
// buffer is NOT the variable itself.
// Silent: Length * SizeOf(Char), SizeOf of a record, a pointer copy of the variable itself.

interface

implementation

uses
  System.SysUtils, System.Classes;

type
  TRec = record
    A, B: Integer;
  end;

procedure Run(P: PChar; Stream: TStream; Dst: Pointer);
var
  S: string;
  B: TBytes;
  R1, R2: TRec;
  Buf: array[0..9] of Byte;
begin
  Move(P^, S[1], SizeOf(S));
  Stream.WriteBuffer(Pointer(B)^, SizeOf(B));
  FillChar(Buf, SizeOf(S), 0);
  Stream.ReadBuffer(Buf, SizeOf(B));
  Move(P^, S[1], Length(S) * SizeOf(Char));
  FillChar(S, SizeOf(S), 0);
  Move(R1, R2, SizeOf(R1));
  Move(@S, Dst^, SizeOf(S));
  Stream.WriteBuffer(B, SizeOf(B));
  Stream.WriteBuffer(Buf, SizeOf(Buf));
end;

procedure Run2(P: PChar; Stream: TStream);
var
  Intf: IInterface;
  Arr: array of Integer;
  N: Integer;
begin
  Stream.WriteBuffer(P^, SizeOf(Intf));
  Move(P^, Arr[0], SizeOf(Arr));
  Stream.WriteBuffer(P^, SizeOf(N));
end;
end.
