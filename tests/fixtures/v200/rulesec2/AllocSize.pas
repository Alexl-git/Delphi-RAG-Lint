unit AllocSize;

{ Fixture of alloc-size-from-data and decompress-without-limit: every FIRE line reports, nothing else does. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.ZLib;

type
  TPacketHeader = record
    Tag: Word;
    Small: Word;
    BodySize: Cardinal;
  end;

  TPacket = class
  private
    FBody: TBytes;
    FCount: Integer;
  public
    procedure LoadDirect(AReader: TBinaryReader);
    procedure LoadLocal(AReader: TBinaryReader);
    procedure LoadBuffer(AStream: TStream);
    procedure LoadHeader(AStream: TStream);
    procedure LoadField(AReader: TReader);
    procedure LoadHandle(AHandle: THandle);
    procedure LowerBoundOnly(AReader: TBinaryReader);
    procedure StreamSize(AReader: TBinaryReader; ATarget: TMemoryStream);
    procedure LateCheck(AReader: TBinaryReader);
    procedure Capped(AReader: TBinaryReader);
    procedure CappedByMin(AReader: TBinaryReader);
    procedure CappedByRest(AStream: TStream);
    procedure CappedByCheck(AReader: TBinaryReader);
    procedure CappedHeader(AStream: TStream);
    procedure NarrowType(AStream: TStream);
    procedure NarrowField(AStream: TStream);
    procedure OwnSize(AStream: TStream);
    procedure Reassigned(AReader: TBinaryReader);
    procedure IniValue(AIni: TObject);
    procedure Masked(AReader: TBinaryReader);
    procedure ExactSize(AReader: TBinaryReader);
  end;

procedure UnpackAll(const APacked: TBytes);
procedure UnpackStream(AIn, AOut: TStream);
procedure UnpackCopy(AIn: TStream; AOut: TMemoryStream);
procedure UnpackLoad(AIn: TStream; AOut: TMemoryStream);
procedure UnpackCapped(AIn: TStream; AOut: TMemoryStream);

implementation

const
  MAX_BODY = 1024 * 1024;

procedure CheckSize(AValue: Integer);
begin
  if AValue > MAX_BODY then raise Exception.Create('too big');
end;

procedure TPacket.LoadDirect(AReader: TBinaryReader);
begin
  SetLength(FBody, AReader.ReadInt32); // FIRE alloc-size-from-data
end;

procedure TPacket.LoadLocal(AReader: TBinaryReader);
var
  N: Integer;
begin
  N := AReader.ReadInt32;
  SetLength(FBody, N * SizeOf(Integer)); // FIRE alloc-size-from-data
end;

procedure TPacket.LoadBuffer(AStream: TStream);
var
  N: Integer;
  P: Pointer;
begin
  AStream.ReadBuffer(N, SizeOf(N));
  GetMem(P, N); // FIRE alloc-size-from-data
  FreeMem(P);
end;

procedure TPacket.LoadHeader(AStream: TStream);
var
  H: TPacketHeader;
begin
  AStream.ReadBuffer(H, SizeOf(H));
  SetLength(FBody, H.BodySize); // FIRE alloc-size-from-data
end;

procedure TPacket.LoadField(AReader: TReader);
begin
  FCount := AReader.ReadInteger;
  SetLength(FBody, FCount); // FIRE alloc-size-from-data
end;

procedure TPacket.LoadHandle(AHandle: THandle);
var
  N, Got: DWORD;
  P: Pointer;
begin
  if not ReadFile(AHandle, N, SizeOf(N), Got, nil) then Exit;
  P := AllocMem(N); // FIRE alloc-size-from-data
  FreeMem(P);
end;

procedure TPacket.LowerBoundOnly(AReader: TBinaryReader);
var
  N: Integer;
begin
  N := AReader.ReadInt32;
  if N <= 0 then Exit;
  SetLength(FBody, N); // FIRE alloc-size-from-data
end;

procedure TPacket.StreamSize(AReader: TBinaryReader; ATarget: TMemoryStream);
begin
  var N: Int64 := AReader.ReadInt64;
  ATarget.Size := N; // FIRE alloc-size-from-data
  ATarget.SetSize(N); // FIRE alloc-size-from-data
end;

procedure TPacket.LateCheck(AReader: TBinaryReader);
var
  N: Integer;
begin
  N := AReader.ReadInt32;
  SetLength(FBody, N); // FIRE alloc-size-from-data
  if N > MAX_BODY then Exit;
end;

procedure TPacket.Capped(AReader: TBinaryReader);
var
  N: Integer;
begin
  N := AReader.ReadInt32;
  if (N < 0) or (N > MAX_BODY) then Exit;
  SetLength(FBody, N); // NEAR-MISS compared with a limit
end;

procedure TPacket.CappedByMin(AReader: TBinaryReader);
begin
  SetLength(FBody, Min(AReader.ReadInt32, MAX_BODY)); // NEAR-MISS Min
end;

procedure TPacket.CappedByRest(AStream: TStream);
var
  N: Integer;
begin
  AStream.ReadBuffer(N, SizeOf(N));
  if N > AStream.Size - AStream.Position then raise Exception.Create('truncated');
  SetLength(FBody, N); // NEAR-MISS compared with the bytes that are left
end;

procedure TPacket.CappedByCheck(AReader: TBinaryReader);
var
  N: Integer;
begin
  N := AReader.ReadInt32;
  CheckSize(N);
  SetLength(FBody, N); // NEAR-MISS handed to a check routine
end;

procedure TPacket.CappedHeader(AStream: TStream);
var
  H: TPacketHeader;
begin
  AStream.ReadBuffer(H, SizeOf(H));
  if H.BodySize > MAX_BODY then Exit;
  SetLength(FBody, H.BodySize); // NEAR-MISS the field is compared
end;

procedure TPacket.NarrowType(AStream: TStream);
var
  N: Word;
begin
  AStream.ReadBuffer(N, SizeOf(N));
  SetLength(FBody, N); // NEAR-MISS a Word is at most 65535
end;

procedure TPacket.NarrowField(AStream: TStream);
var
  H: TPacketHeader;
begin
  AStream.ReadBuffer(H, SizeOf(H));
  SetLength(FBody, H.Small); // NEAR-MISS a Word field
end;

procedure TPacket.OwnSize(AStream: TStream);
var
  N: Int64;
begin
  N := AStream.Size;
  SetLength(FBody, N); // NEAR-MISS the size of the stream itself
  AStream.ReadBuffer(FBody[0], N);
end;

procedure TPacket.Reassigned(AReader: TBinaryReader);
var
  N: Integer;
begin
  N := AReader.ReadInt32;
  N := N mod 100;
  SetLength(FBody, N); // NEAR-MISS the value was changed since
end;

procedure TPacket.IniValue(AIni: TObject);
var
  N: Integer;
begin
  N := TReader(AIni).Position;
  SetLength(FBody, N); // NEAR-MISS not a read call
end;

procedure TPacket.Masked(AReader: TBinaryReader);
var
  N: Integer;
begin
  N := AReader.ReadInt32;
  SetLength(FBody, N and $FF); // NEAR-MISS masked
end;

procedure TPacket.ExactSize(AReader: TBinaryReader);
var
  N: Integer;
begin
  N := AReader.ReadInt32;
  if N <> MAX_BODY then Exit;
  SetLength(FBody, N); // NEAR-MISS an exact size is expected
end;

procedure UnpackAll(const APacked: TBytes);
var
  LOut: TBytes;
begin
  ZDecompress(APacked, LOut); // FIRE decompress-without-limit
end;

procedure UnpackStream(AIn, AOut: TStream);
begin
  ZDecompressStream(AIn, AOut); // FIRE decompress-without-limit
end;

procedure UnpackCopy(AIn: TStream; AOut: TMemoryStream);
var
  Z: TZDecompressionStream;
begin
  Z := TZDecompressionStream.Create(AIn);
  try
    AOut.CopyFrom(Z, 0); // FIRE decompress-without-limit
  finally
    Z.Free;
  end;
end;

procedure UnpackLoad(AIn: TStream; AOut: TMemoryStream);
begin
  var Z := TDecompressionStream.Create(AIn);
  try
    AOut.LoadFromStream(Z); // FIRE decompress-without-limit
  finally
    Z.Free;
  end;
end;

procedure UnpackCapped(AIn: TStream; AOut: TMemoryStream);
var
  Z: TZDecompressionStream;
  Buf: array[0..4095] of Byte;
  Got: Integer;
begin
  Z := TZDecompressionStream.Create(AIn);
  try
    repeat
      Got := Z.Read(Buf, SizeOf(Buf));
      if AOut.Size + Got > MAX_BODY then raise Exception.Create('too big');
      AOut.WriteBuffer(Buf, Got); // NEAR-MISS a loop with a limit
    until Got = 0;
    AOut.CopyFrom(AIn, 0); // NEAR-MISS not a decompression stream
  finally
    Z.Free;
  end;
end;

end.