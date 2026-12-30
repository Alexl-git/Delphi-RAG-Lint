unit uMicBinaryStream;

{ Written once by drag-lint (repo gen-orm / gen-dataservice --base-units on) and kept when it exists: change it freely.
  The writer and the reader the BinWrite / BinRead of the generated classes call.
  Layout: numbers little-endian in their own size; a text = its length in characters (4 bytes), then UTF-16; bytes, a
  stream and a picture = their length in bytes (4 bytes), then the bytes; a list = its line count, then each line as a
  text; a TBcd = precision, sign / scale and the 32 fraction bytes; a time stamp = its fields one by one. }

interface

uses
  System.SysUtils,
  System.Classes,
  Data.SqlTimSt,
  Data.FmtBcd,
  Vcl.Graphics;

type
  /// <summary>Raised when a stream does not hold what the reader expects.</summary>
  EMicStreamError = class(Exception);

  /// <summary>Writes the column values of one object.</summary>
  TMicBinaryWriter = class(TBinaryWriter)
  strict private
    procedure WriteBlock(const pBytes: TBytes; pCount: Integer);
  public
    /// <summary>Writes a time stamp, field by field.</summary>
    /// <param name="pValue">The value.</param>
    procedure WriteTimeStamp(const pValue: TSQLTimeStamp);
    /// <summary>Writes a time stamp with its time zone offset, field by field.</summary>
    /// <param name="pValue">The value.</param>
    procedure WriteTimeStampOffset(const pValue: TSQLTimeStampOffset);
    /// <summary>Writes a decimal number with all its digits.</summary>
    /// <param name="pValue">The value.</param>
    procedure WriteBcd(const pValue: TBcd);
    /// <summary>Writes the lines of a list.</summary>
    /// <param name="pValue">The list; nil is written as an empty one.</param>
    procedure WriteStrings(pValue: TStrings);
    /// <summary>Writes a byte array with its length.</summary>
    /// <param name="pValue">The bytes; may be empty.</param>
    procedure WriteBytes(const pValue: TBytes);
    /// <summary>Writes a picture in the format of its graphic.</summary>
    /// <param name="pValue">The picture; nil or an empty one is written as length 0.</param>
    procedure WritePicture(pValue: TPicture);
    /// <summary>Writes a whole stream with its length.</summary>
    /// <param name="pValue">The stream, read from its start; nil is written as length 0.</param>
    procedure WriteStreamData(pValue: TStream);
    /// <summary>Writes a text; no character is lost, whatever the code page.</summary>
    /// <param name="pValue">The text; may be empty.</param>
    procedure WriteUStr(const pValue: string);
  end;

  /// <summary>Reads what TMicBinaryWriter wrote.</summary>
  /// <remarks>Every length is checked against the bytes left in the stream before memory is taken. pField names the column in
  /// the message.</remarks>
  TMicBinaryReader = class(TBinaryReader)
  strict private
    function BytesLeft: Int64;
    function ReadCount(const pField: string; pItemSize: Integer): Integer;
    function ReadBlock(const pField: string; pItemSize: Integer): TBytes;
  public
    /// <summary>Reads a time stamp.</summary>
    /// <returns>The value.</returns>
    function ReadTimeStamp: TSQLTimeStamp;
    /// <summary>Reads a time stamp with its time zone offset.</summary>
    /// <returns>The value.</returns>
    function ReadTimeStampOffset: TSQLTimeStampOffset;
    /// <summary>Reads a decimal number.</summary>
    /// <returns>The value.</returns>
    function ReadBcd: TBcd;
    /// <summary>Reads the lines of a list.</summary>
    /// <param name="pTarget">Receives the lines in place of its own.</param>
    /// <param name="pField">The column.</param>
    /// <exception cref="EMicStreamError">A length is negative or larger than the stream.</exception>
    procedure ReadStrings(pTarget: TStrings; const pField: string);
    /// <summary>Reads a byte array.</summary>
    /// <param name="pField">The column.</param>
    /// <returns>The bytes; nil when there are none.</returns>
    /// <exception cref="EMicStreamError">The length is negative or larger than the stream.</exception>
    function ReadBytes(const pField: string): TBytes; reintroduce;
    /// <summary>Reads a picture.</summary>
    /// <param name="pTarget">Receives the picture; empty when none was written.</param>
    /// <param name="pField">The column.</param>
    /// <exception cref="EMicStreamError">The length is negative or larger than the stream.</exception>
    procedure ReadPicture(pTarget: TPicture; const pField: string);
    /// <summary>Reads a stream.</summary>
    /// <param name="pTarget">Receives the bytes in place of its own; its position is 0 afterwards.</param>
    /// <param name="pField">The column.</param>
    /// <exception cref="EMicStreamError">The length is negative or larger than the stream.</exception>
    procedure ReadStreamData(pTarget: TStream; const pField: string);
    /// <summary>Reads a text.</summary>
    /// <param name="pField">The column.</param>
    /// <returns>The text.</returns>
    /// <exception cref="EMicStreamError">The length is negative or larger than the stream.</exception>
    function ReadUStr(const pField: string): string;
    /// <summary>Reads one byte as a member of an enumeration.</summary>
    /// <param name="pField">The column.</param>
    /// <returns>The member; a byte below the first member gives the first one.</returns>
    /// <exception cref="EMicStreamError">The byte is above the last member, or T has no type information.</exception>
    function ReadEnumByte<T>(const pField: string): T;
  end;

implementation

uses
  System.TypInfo;

{ TMicBinaryWriter }

procedure TMicBinaryWriter.WriteBlock(const pBytes: TBytes; pCount: Integer);
begin
  Write(pCount);
  if Assigned(pBytes) then
    Write(pBytes);
end;

procedure TMicBinaryWriter.WriteTimeStamp(const pValue: TSQLTimeStamp);
begin
  Write(pValue.Year);
  Write(pValue.Month);
  Write(pValue.Day);
  Write(pValue.Hour);
  Write(pValue.Minute);
  Write(pValue.Second);
  Write(pValue.Fractions);
end;

procedure TMicBinaryWriter.WriteTimeStampOffset(const pValue: TSQLTimeStampOffset);
var
  Stamp: TSQLTimeStamp;
begin
  Stamp.Year:= pValue.Year;
  Stamp.Month:= pValue.Month;
  Stamp.Day:= pValue.Day;
  Stamp.Hour:= pValue.Hour;
  Stamp.Minute:= pValue.Minute;
  Stamp.Second:= pValue.Second;
  Stamp.Fractions:= pValue.Fractions;
  WriteTimeStamp(Stamp);
  Write(pValue.TimeZoneHour);
  Write(pValue.TimeZoneMinute);
end;

procedure TMicBinaryWriter.WriteBcd(const pValue: TBcd);
var
  Digits: Byte;
begin
  Write(pValue.Precision);
  Write(pValue.SignSpecialPlaces);
  for Digits in pValue.Fraction do
    Write(Digits);
end;

procedure TMicBinaryWriter.WriteStrings(pValue: TStrings);
var
  Line: string;
begin
  if not Assigned(pValue) then
  begin
    WriteBlock(nil, 0);
    Exit;
  end;
  Write(pValue.Count);
  for Line in pValue do
    WriteUStr(Line);
end;

procedure TMicBinaryWriter.WriteBytes(const pValue: TBytes);
begin
  WriteBlock(pValue, Length(pValue));
end;

procedure TMicBinaryWriter.WritePicture(pValue: TPicture);
var
  Image: TMemoryStream;
begin
  Image:= TMemoryStream.Create;
  try
    if Assigned(pValue) and Assigned(pValue.Graphic) and not pValue.Graphic.Empty then
      pValue.SaveToStream(Image);
    WriteStreamData(Image);
  finally
    Image.Free;
  end;
end;

procedure TMicBinaryWriter.WriteStreamData(pValue: TStream);
var
  Data: TBytes;
begin
  Data:= nil;
  if Assigned(pValue) then
  begin
    SetLength(Data, pValue.Size);
    pValue.Position:= 0;
    pValue.ReadBuffer(Data, Length(Data));
  end;
  WriteBlock(Data, Length(Data));
end;

procedure TMicBinaryWriter.WriteUStr(const pValue: string);
begin
  WriteBlock(TEncoding.Unicode.GetBytes(pValue), Length(pValue));
end;

{ TMicBinaryReader }

function TMicBinaryReader.BytesLeft: Int64;
begin
  Result:= BaseStream.Size - BaseStream.Position;
end;

function TMicBinaryReader.ReadCount(const pField: string; pItemSize: Integer): Integer;
begin
  Result:= ReadInt32;
  if (Result < 0) or (Int64(Result) * pItemSize > BytesLeft) then
    raise EMicStreamError.CreateFmt('%s: the stream names %d item(s) and has %d byte(s) left', [pField, Result, BytesLeft]);
end;

function TMicBinaryReader.ReadBlock(const pField: string; pItemSize: Integer): TBytes;
var
  Size: Integer;
begin
  Size:= ReadCount(pField, pItemSize) * pItemSize;
  Result:= if Size = 0 then nil else inherited ReadBytes(Size);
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
var
  Stamp: TSQLTimeStamp;
begin
  Stamp:= ReadTimeStamp;
  Result.Year:= Stamp.Year;
  Result.Month:= Stamp.Month;
  Result.Day:= Stamp.Day;
  Result.Hour:= Stamp.Hour;
  Result.Minute:= Stamp.Minute;
  Result.Second:= Stamp.Second;
  Result.Fractions:= Stamp.Fractions;
  Result.TimeZoneHour:= ReadInt16;
  Result.TimeZoneMinute:= ReadInt16;
end;

function TMicBinaryReader.ReadBcd: TBcd;
var
  I: Integer;
begin
  Result.Precision:= ReadByte;
  Result.SignSpecialPlaces:= ReadByte;
  for I:= Low(Result.Fraction) to High(Result.Fraction) do
    Result.Fraction[I]:= ReadByte;
end;

procedure TMicBinaryReader.ReadStrings(pTarget: TStrings; const pField: string);
var
  Count: Integer;
begin
  pTarget.Clear;
  { every line takes at least its own length }
  Count:= ReadCount(pField, SizeOf(Integer));
  while pTarget.Count < Count do
    pTarget.Add(ReadUStr(pField));
end;

function TMicBinaryReader.ReadBytes(const pField: string): TBytes;
begin
  Result:= ReadBlock(pField, SizeOf(Byte));
end;

procedure TMicBinaryReader.ReadPicture(pTarget: TPicture; const pField: string);
var
  Image: TMemoryStream;
begin
  Image:= TMemoryStream.Create;
  try
    ReadStreamData(Image, pField);
    if Image.Size = 0 then
      pTarget.Assign(nil)
    else
      pTarget.LoadFromStream(Image);
  finally
    Image.Free;
  end;
end;

procedure TMicBinaryReader.ReadStreamData(pTarget: TStream; const pField: string);
var
  Data: TBytes;
begin
  Data:= ReadBytes(pField);
  pTarget.Size:= 0;
  pTarget.WriteBuffer(Data, Length(Data));
  pTarget.Position:= 0;
end;

function TMicBinaryReader.ReadUStr(const pField: string): string;
begin
  Result:= TEncoding.Unicode.GetString(ReadBlock(pField, SizeOf(Char)));
end;

function TMicBinaryReader.ReadEnumByte<T>(const pField: string): T;
var
  Info: PTypeInfo;
  Code: Integer;
begin
  Info:= TypeInfo(T);
  if not Assigned(Info) or (Info^.Kind <> tkEnumeration) then
    raise EMicStreamError.CreateFmt('%s: the type of the column is no enumeration with type information', [pField]);
  Code:= ReadByte;
  if Code > Info^.TypeData^.MaxValue then
    raise EMicStreamError.CreateFmt('%s: %d is no member of %s', [pField, Code, Info^.NameFld.ToString]);
  if Code < Info^.TypeData^.MinValue then
    Code:= Info^.TypeData^.MinValue;
  Result:= Default(T);
  { an enumeration takes 1, 2 or 4 bytes; the low ones come first }
  Move(Code, Result, SizeOf(T));
end;

end.
