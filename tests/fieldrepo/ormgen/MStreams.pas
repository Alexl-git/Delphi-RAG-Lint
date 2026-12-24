unit MStreams;

{ Stub of the ORM3 unit of the same name: the signatures the generated units call, no transport. }

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Graphics,
  Data.DB,
  Data.SqlTimSt,
  Data.FmtBcd,
  FireDAC.Comp.Client,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Param;

type
  TABZMemoryStream = class(TMemoryStream)
  public
    function WriteB(const S: string): Boolean; overload;
    function WriteB(const S: TStringList): Boolean; overload;
    function WriteB(const ABytes: TBytes; ACount: Longint = -1): Boolean; overload;
    function WriteB(const ABool: Boolean): Boolean; overload;
    function WriteB(const A8Bit: Byte): Boolean; overload;
    function WriteB(const Stamp: TSQLTimeStamp): Boolean; overload;
    function WriteB(const ABcd: TBcd): Boolean; overload;
    { v166 ORMGEN6: the further value overloads ORM3's MStreams declares (uMicStreamFields mirrors them all) }
    function WriteB(const Stamp: TSQLTimeStampOffset): Boolean; overload;
    function WriteB(const A16Bit: Word): Boolean; overload;
    function WriteB(const A32Bit: Cardinal): Boolean; overload;
    function WriteB(const AFloat: Single): Boolean; overload;
    function Read(var Stamp: TSQLTimeStampOffset): Boolean; overload;
    function Read(var A16Bit: Word): Boolean; overload;
    function Read(var A32Bit: Cardinal): Boolean; overload;
    function Read(var AFloat: Single): Boolean; overload;
    function WriteB(const A16Bit: SmallInt): Boolean; overload;
    function WriteB(const A32Bit: Integer): Boolean; overload;
    function WriteB(const A64Bit: Int64): Boolean; overload;
    function WriteB(const ADouble: Double): Boolean; overload;
    function WriteB(const ADT: TDateTime): Boolean; overload;
    function WriteB(const APic: TPicture): Boolean; overload;
    function Read(var ABytes: TBytes; const ACount: Longint): Boolean; reintroduce; overload;
    function Read(var S: string): Boolean; overload;
    function Read(var S: TStringList): Boolean; overload;
    function Read(var ABool: Boolean): Boolean; overload;
    function Read(var A8Bit: Byte): Boolean; overload;
    function Read(var Stamp: TSQLTimeStamp): Boolean; overload;
    function Read(var ABcd: TBcd): Boolean; overload;
    function Read(var A16Bit: SmallInt): Boolean; overload;
    function Read(var A32Bit: Integer): Boolean; overload;
    function Read(var A64Bit: Int64): Boolean; overload;
    function Read(var ADouble: Double): Boolean; overload;
    function Read(var ADT: TDateTime): Boolean; overload;
    function Read(var APic: TPicture): Boolean; overload;
    function WriteStream(const AName: string; AStream: TStream; ASize: Int64): Boolean;
    function ReadStream(const AName: string; AStream: TStream; var ALen: Integer): Boolean;
  end;

function Get1Byte(AField: TField): Byte;
procedure Set1Byte(AParam: TFDParam; const B: Byte);
function GetBytes(AField: TField): TBytes;
procedure SetBytes(AParam: TFDParam; const B: TBytes);
procedure LoadImageField(const qry: TFDQuery; const F: TField; const IMG: TPicture);
procedure SaveImageField(qry: TFDCommand; F: TFDParam; const IMG: TPicture);
function NewName(AOwner: TComponent; const SName: string): string;

implementation

{ 1.65 ORMT-A2: the bodies carry data the way the ORM3 unit does (COMMON\MStreams.pas), so a generated Writer /
  Reader pair can be run as a round trip. Kept from the real unit on purpose: WriteB(TBytes) writes the bytes
  only (no length) and is False for an empty array; Read(var TBytes, n) reads exactly n bytes; Read(var
  TStringList) CREATES a new list into the parameter (the caller's list leaks); Read(var TPicture) loads into
  the picture it is given (nil = access violation). }

function TABZMemoryStream.WriteB(const S: string): Boolean;
var
  vLen: Integer;
begin
  vLen := Length(S);
  Result := Write(vLen, SizeOf(vLen)) = SizeOf(vLen);
  if Result and (vLen > 0) then
    Result := Write(S[1], vLen * SizeOf(Char)) = vLen * SizeOf(Char);
end;

function TABZMemoryStream.WriteB(const S: TStringList): Boolean;
var
  vLine: string;
begin
  Result := WriteB(Integer(S.Count));
  for vLine in S do
    Result := Result and WriteB(vLine);
end;

function TABZMemoryStream.WriteB(const ABytes: TBytes; ACount: Longint): Boolean;
begin
  if ACount < 0 then
    ACount := Length(ABytes);
  Result := (ACount > 0) and (Write(ABytes[0], ACount) = ACount);
end;

function TABZMemoryStream.WriteB(const ABool: Boolean): Boolean; begin Result := Write(ABool, SizeOf(ABool)) = SizeOf(ABool); end;
function TABZMemoryStream.WriteB(const A8Bit: Byte): Boolean; begin Result := Write(A8Bit, 1) = 1; end;
function TABZMemoryStream.WriteB(const Stamp: TSQLTimeStamp): Boolean; begin Result := Write(Stamp, SizeOf(Stamp)) = SizeOf(Stamp); end;
function TABZMemoryStream.WriteB(const Stamp: TSQLTimeStampOffset): Boolean; begin Result := Write(Stamp, SizeOf(Stamp)) = SizeOf(Stamp); end;
function TABZMemoryStream.Read(var Stamp: TSQLTimeStampOffset): Boolean; begin Result := (inherited Read(Stamp, SizeOf(Stamp))) = SizeOf(Stamp); end;
function TABZMemoryStream.WriteB(const A16Bit: Word): Boolean; begin Result := Write(A16Bit, SizeOf(A16Bit)) = SizeOf(A16Bit); end;
function TABZMemoryStream.Read(var A16Bit: Word): Boolean; begin Result := (inherited Read(A16Bit, SizeOf(A16Bit))) = SizeOf(A16Bit); end;
function TABZMemoryStream.WriteB(const A32Bit: Cardinal): Boolean; begin Result := Write(A32Bit, SizeOf(A32Bit)) = SizeOf(A32Bit); end;
function TABZMemoryStream.Read(var A32Bit: Cardinal): Boolean; begin Result := (inherited Read(A32Bit, SizeOf(A32Bit))) = SizeOf(A32Bit); end;
function TABZMemoryStream.WriteB(const AFloat: Single): Boolean; begin Result := Write(AFloat, SizeOf(AFloat)) = SizeOf(AFloat); end;
function TABZMemoryStream.Read(var AFloat: Single): Boolean; begin Result := (inherited Read(AFloat, SizeOf(AFloat))) = SizeOf(AFloat); end;
function TABZMemoryStream.WriteB(const ABcd: TBcd): Boolean; begin Result := Write(ABcd, SizeOf(ABcd)) = SizeOf(ABcd); end;
function TABZMemoryStream.WriteB(const A16Bit: SmallInt): Boolean; begin Result := Write(A16Bit, SizeOf(A16Bit)) = SizeOf(A16Bit); end;
function TABZMemoryStream.WriteB(const A32Bit: Integer): Boolean; begin Result := Write(A32Bit, SizeOf(A32Bit)) = SizeOf(A32Bit); end;
function TABZMemoryStream.WriteB(const A64Bit: Int64): Boolean; begin Result := Write(A64Bit, SizeOf(A64Bit)) = SizeOf(A64Bit); end;
function TABZMemoryStream.WriteB(const ADouble: Double): Boolean; begin Result := Write(ADouble, SizeOf(ADouble)) = SizeOf(ADouble); end;
function TABZMemoryStream.WriteB(const ADT: TDateTime): Boolean; begin Result := Write(ADT, SizeOf(ADT)) = SizeOf(ADT); end;

function TABZMemoryStream.WriteB(const APic: TPicture): Boolean;
var
  vTmp: TMemoryStream;
begin
  vTmp := TMemoryStream.Create;
  try
    if APic.Graphic <> nil then
      APic.SaveToStream(vTmp);
    Result := WriteStream('', vTmp, vTmp.Size);
  finally
    vTmp.Free;
  end;
end;

function TABZMemoryStream.Read(var ABytes: TBytes; const ACount: Longint): Boolean;
begin
  SetLength(ABytes, ACount);
  Result := (ACount > 0) and ((inherited Read(ABytes[0], ACount)) = ACount);
end;

function TABZMemoryStream.WriteStream(const AName: string; AStream: TStream; ASize: Int64): Boolean;
begin
  Result := WriteB(ASize);
  if Result and (ASize > 0) then
  begin
    AStream.Position := 0;
    Result := CopyFrom(AStream, ASize) = ASize;
  end;
end;

function TABZMemoryStream.ReadStream(const AName: string; AStream: TStream; var ALen: Integer): Boolean;
var
  vSize: Int64;
begin
  Result := Read(vSize);
  ALen := Integer(vSize);
  if Result then
  begin
    AStream.Size := 0;
    if vSize > 0 then
      Result := AStream.CopyFrom(Self, vSize) = vSize;
    AStream.Position := 0;
  end;
end;

function TABZMemoryStream.Read(var S: string): Boolean;
var
  vLen: Integer;
begin
  Result := Read(vLen) and (vLen >= 0);
  if not Result then
    Exit;
  SetLength(S, vLen);
  if vLen > 0 then
    Result := (inherited Read(S[1], vLen * SizeOf(Char))) = vLen * SizeOf(Char);
end;

function TABZMemoryStream.Read(var S: TStringList): Boolean;
var
  vCount, I: Integer;
  vLine: string;
begin
  S := TStringList.Create;
  Result := Read(vCount);
  for I := 1 to vCount do
    if Result then
    begin
      Result := Read(vLine);
      S.Add(vLine);
    end;
end;

function TABZMemoryStream.Read(var ABool: Boolean): Boolean; begin Result := (inherited Read(ABool, SizeOf(ABool))) = SizeOf(ABool); end;
function TABZMemoryStream.Read(var A8Bit: Byte): Boolean; begin Result := (inherited Read(A8Bit, 1)) = 1; end;
function TABZMemoryStream.Read(var Stamp: TSQLTimeStamp): Boolean; begin Result := (inherited Read(Stamp, SizeOf(Stamp))) = SizeOf(Stamp); end;
function TABZMemoryStream.Read(var ABcd: TBcd): Boolean; begin Result := (inherited Read(ABcd, SizeOf(ABcd))) = SizeOf(ABcd); end;
function TABZMemoryStream.Read(var A16Bit: SmallInt): Boolean; begin Result := (inherited Read(A16Bit, SizeOf(A16Bit))) = SizeOf(A16Bit); end;
function TABZMemoryStream.Read(var A32Bit: Integer): Boolean; begin Result := (inherited Read(A32Bit, SizeOf(A32Bit))) = SizeOf(A32Bit); end;
function TABZMemoryStream.Read(var A64Bit: Int64): Boolean; begin Result := (inherited Read(A64Bit, SizeOf(A64Bit))) = SizeOf(A64Bit); end;
function TABZMemoryStream.Read(var ADouble: Double): Boolean; begin Result := (inherited Read(ADouble, SizeOf(ADouble))) = SizeOf(ADouble); end;
function TABZMemoryStream.Read(var ADT: TDateTime): Boolean; begin Result := (inherited Read(ADT, SizeOf(ADT))) = SizeOf(ADT); end;

function TABZMemoryStream.Read(var APic: TPicture): Boolean;
var
  vTmp: TMemoryStream;
  vLen: Integer;
begin
  vTmp := TMemoryStream.Create;
  try
    Result := ReadStream('', vTmp, vLen);
    if vTmp.Size = 0 then
      APic.Graphic := nil
    else
      APic.LoadFromStream(vTmp);
  finally
    vTmp.Free;
  end;
end;

function Get1Byte(AField: TField): Byte;
begin
  if AField.DataType = ftBytes then
  begin
    var B: TBytes := AField.AsBytes; { a BINARY(1) column }
    Result := if Length(B) > 0 then B[0] else 0;
  end
  else
    Result := Byte(AField.AsInteger);
end;

procedure Set1Byte(AParam: TFDParam; const B: Byte);
begin
  { 1.67 ORM167: through Value, so a parameter Firebird prepared as SMALLINT keeps its type (AsByte would re-type it:
    FireDAC -338 in the SERVER tests of run_v167_ORM167_T11.ps1) }
  if AParam.DataType = ftBytes then
    AParam.AsByteStr := TFDByteString(AnsiChar(B)) { a BINARY(1) column, as the ORM3 unit }
  else
    AParam.Value := B;
end;

function GetBytes(AField: TField): TBytes;
begin
  Result := AField.AsBytes;
end;

{ 2.6 ORMINST26: as the ORM3 unit: the size Prepare gave the parameter decides how many bytes are sent }
procedure SetBytes(AParam: TFDParam; const B: TBytes);
var
  S: TFDByteString;
begin
  SetLength(S, AParam.Size);
  if (Length(B) > 0) and (Length(S) > 0) then
    Move(B[0], S[1], if Length(B) < Length(S) then Length(B) else Length(S));
  AParam.AsByteStr := S;
end;

procedure LoadImageField(const qry: TFDQuery; const F: TField; const IMG: TPicture);
begin
end;

procedure SaveImageField(qry: TFDCommand; F: TFDParam; const IMG: TPicture);
begin
end;

function NewName(AOwner: TComponent; const SName: string): string;
begin
  Result := SName;
end;

end.
