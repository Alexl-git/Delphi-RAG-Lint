unit uMicBinaryStream;

{ Stub of the ORM3 unit of the same name (COMMON\uMicBinaryStream.pas, hg rev 53): the TMicBinaryWriter / TMicBinaryReader calls
  the generated BinWrite / BinRead (regions 18 / 19, 1.66 ORMT2-A) make, written to the same wire layout: every
  variable-length value has an Int32 length prefix, strings are UTF-16, little-endian as TBinaryWriter writes.
  A length that is negative or longer than the bytes left raises EMicStreamError before anything is allocated. }

interface

uses
  System.SysUtils,
  System.Classes,
  Data.SqlTimSt,
  Data.FmtBcd,
  Vcl.Graphics;

type
  EMicStreamError = class(Exception);

  TMicBinaryWriter = class(TBinaryWriter)
  public
    procedure WriteTimeStamp(const AValue: TSQLTimeStamp);
    procedure WriteTimeStampOffset(const AValue: TSQLTimeStampOffset);
    procedure WriteBcd(const AValue: TBcd);
    procedure WriteStrings(AValue: TStrings);
    procedure WriteBytes(const AValue: TBytes);
    procedure WritePicture(AValue: TPicture);
    procedure WriteStreamData(AValue: TStream);
    procedure WriteUStr(const AValue: string);
  end;

  TMicBinaryReader = class(TBinaryReader)
  private
    function ReadLength(const AField: string; AElemSize: Integer): Integer;
  public
    function ReadTimeStamp: TSQLTimeStamp;
    function ReadTimeStampOffset: TSQLTimeStampOffset;
    function ReadBcd: TBcd;
    procedure ReadStrings(ATarget: TStrings; const AField: string = '');
    function ReadBytes(const AField: string = ''): TBytes; reintroduce;
    procedure ReadPicture(ATarget: TPicture; const AField: string = '');
    procedure ReadStreamData(ATarget: TStream; const AField: string = '');
    function ReadUStr(const AField: string = ''): string;
    { 1.67 ORMT3-ENUMREAD: ORM3 COMMON rev 53 -- one byte as a member of T; above High(T) raises EMicStreamError,
      below Low(T) reads as Low(T); T without enumeration RTTI raises }
    function ReadEnumByte<T>(const AField: string = ''): T;
  end;

implementation

uses
  System.TypInfo;

const
  BCD_FRACTION_LEN = 32;

{ TMicBinaryWriter }

procedure TMicBinaryWriter.WriteTimeStamp(const AValue: TSQLTimeStamp);
begin
  Write(AValue.Year);
  Write(AValue.Month);
  Write(AValue.Day);
  Write(AValue.Hour);
  Write(AValue.Minute);
  Write(AValue.Second);
  Write(AValue.Fractions);
end;

procedure TMicBinaryWriter.WriteTimeStampOffset(const AValue: TSQLTimeStampOffset);
begin
  Write(AValue.Year);
  Write(AValue.Month);
  Write(AValue.Day);
  Write(AValue.Hour);
  Write(AValue.Minute);
  Write(AValue.Second);
  Write(AValue.Fractions);
  Write(AValue.TimeZoneHour);
  Write(AValue.TimeZoneMinute);
end;

procedure TMicBinaryWriter.WriteBcd(const AValue: TBcd);
var
  I: Integer;
begin
  Write(AValue.Precision);
  Write(AValue.SignSpecialPlaces);
  for I:= 0 to BCD_FRACTION_LEN - 1 do
    Write(AValue.Fraction[I]);
end;

procedure TMicBinaryWriter.WriteStrings(AValue: TStrings);
var
  I: Integer;
begin
  if AValue = nil then
  begin
    Write(Int32(0));
    Exit;
  end;
  Write(Int32(AValue.Count));
  for I:= 0 to AValue.Count - 1 do
    WriteUStr(AValue[I]);
end;

procedure TMicBinaryWriter.WriteBytes(const AValue: TBytes);
begin
  Write(Int32(Length(AValue)));
  if Length(AValue) > 0 then
    Write(AValue);
end;

procedure TMicBinaryWriter.WritePicture(AValue: TPicture);
var
  M: TMemoryStream;
begin
  if (AValue = nil) or (AValue.Graphic = nil) or AValue.Graphic.Empty then
  begin
    Write(Int32(0));
    Exit;
  end;
  M:= TMemoryStream.Create;
  try
    AValue.SaveToStream(M);
    WriteStreamData(M);
  finally
    M.Free;
  end;
end;

procedure TMicBinaryWriter.WriteStreamData(AValue: TStream);
var
  B: TBytes;
begin
  if AValue = nil then
  begin
    Write(Int32(0));
    Exit;
  end;
  Write(Int32(AValue.Size));
  SetLength(B, AValue.Size);
  AValue.Position:= 0;
  if Length(B) > 0 then
  begin
    AValue.ReadBuffer(B[0], Length(B));
    Write(B);
  end;
end;

procedure TMicBinaryWriter.WriteUStr(const AValue: string);
begin
  Write(Int32(Length(AValue)));
  if AValue <> '' then
    Write(TEncoding.Unicode.GetBytes(AValue));
end;

{ TMicBinaryReader }

function TMicBinaryReader.ReadLength(const AField: string; AElemSize: Integer): Integer;
var
  Left: Int64;
begin
  Result:= ReadInt32;
  Left:= BaseStream.Size - BaseStream.Position;
  if (Result < 0) or (Int64(Result) * AElemSize > Left) then
    raise EMicStreamError.CreateFmt('%s: corrupt length %d (%d bytes left)', [AField, Result, Left]);
end;

function TMicBinaryReader.ReadTimeStamp: TSQLTimeStamp;
begin
  Result.Year:= ReadInt16;
  Result.Month:= ReadUInt16;
  Result.Day:= ReadUInt16;
  Result.Hour:= ReadUInt16;
  Result.Minute:= ReadUInt16;
  Result.Second:= ReadUInt16;
  Result.Fractions:= ReadUInt32;
end;

function TMicBinaryReader.ReadTimeStampOffset: TSQLTimeStampOffset;
begin
  Result.Year:= ReadInt16;
  Result.Month:= ReadUInt16;
  Result.Day:= ReadUInt16;
  Result.Hour:= ReadUInt16;
  Result.Minute:= ReadUInt16;
  Result.Second:= ReadUInt16;
  Result.Fractions:= ReadUInt32;
  Result.TimeZoneHour:= ReadInt16;
  Result.TimeZoneMinute:= ReadInt16;
end;

function TMicBinaryReader.ReadBcd: TBcd;
var
  I: Integer;
begin
  Result.Precision:= ReadByte;
  Result.SignSpecialPlaces:= ReadByte;
  for I:= 0 to BCD_FRACTION_LEN - 1 do
    Result.Fraction[I]:= ReadByte;
end;

procedure TMicBinaryReader.ReadStrings(ATarget: TStrings; const AField: string);
var
  N, I: Integer;
  S: string;
begin
  N:= ReadLength(AField, SizeOf(Int32));
  if ATarget <> nil then
    ATarget.Clear;
  for I:= 1 to N do
  begin
    S:= ReadUStr(AField);
    if ATarget <> nil then
      ATarget.Add(S);
  end;
end;

function TMicBinaryReader.ReadBytes(const AField: string): TBytes;
var
  N: Integer;
begin
  N:= ReadLength(AField, 1);
  if N = 0 then
    Exit(nil);
  Result:= inherited ReadBytes(N);
end;

procedure TMicBinaryReader.ReadPicture(ATarget: TPicture; const AField: string);
var
  M: TMemoryStream;
begin
  M:= TMemoryStream.Create;
  try
    ReadStreamData(M, AField);
    if ATarget = nil then
      Exit;
    if M.Size = 0 then
      ATarget.Assign(nil)
    else
      ATarget.LoadFromStream(M);
  finally
    M.Free;
  end;
end;

procedure TMicBinaryReader.ReadStreamData(ATarget: TStream; const AField: string);
var
  N: Integer;
  B: TBytes;
begin
  N:= ReadLength(AField, 1);
  B:= if N = 0 then nil else inherited ReadBytes(N);
  if ATarget = nil then
    Exit;
  ATarget.Size:= 0;
  if N > 0 then
    ATarget.WriteBuffer(B[0], N);
  ATarget.Position:= 0;
end;

function TMicBinaryReader.ReadEnumByte<T>(const AField: string): T;
var
  Info: PTypeInfo;
  Data: PTypeData;
  Code: Integer;
  Ord32: Cardinal;
begin
  Info:= TypeInfo(T);
  if (Info = nil) or (Info^.Kind <> tkEnumeration) then
    raise EMicStreamError.CreateFmt('%s: ReadEnumByte needs an enumeration type with RTTI', [AField]);
  Data:= GetTypeData(Info);
  Code:= ReadByte;
  if Code > Data^.MaxValue then
    raise EMicStreamError.CreateFmt('%s: enum byte %d out of range %d..%d', [AField, Code, Data^.MinValue, Data^.MaxValue]);
  if Code < Data^.MinValue then
    Code:= Data^.MinValue;
  Ord32:= Cardinal(Code);
  Result:= Default(T);
  Move(Ord32, Result, SizeOf(T));
end;

function TMicBinaryReader.ReadUStr(const AField: string): string;
var
  N: Integer;
begin
  N:= ReadLength(AField, SizeOf(Char));
  if N = 0 then
    Exit('');
  Result:= TEncoding.Unicode.GetString(inherited ReadBytes(N * SizeOf(Char)));
end;

end.
