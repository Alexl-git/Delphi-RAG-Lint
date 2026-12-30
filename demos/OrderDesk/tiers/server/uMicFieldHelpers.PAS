unit uMicFieldHelpers;

{ Written once by drag-lint (repo gen-orm / gen-dataservice --base-units on) and kept when it exists: change it freely.
  Small conversions between FireDAC fields / parameters and the columns of a generated object. }

interface

uses
  System.SysUtils,
  System.Classes,
  Data.DB,
  FireDAC.Stan.Param,
  FireDAC.Comp.Client,
  Vcl.Graphics;

/// <summary>A component name no component of pOwner has.</summary>
/// <param name="pOwner">The owner; nil = pName is free.</param>
/// <param name="pName">The name wanted.</param>
/// <returns>pName, or pName with the first free number behind it.</returns>
function NewName(pOwner: TComponent; const pName: string): string;

/// <summary>The one byte of a BINARY(1) column.</summary>
/// <param name="pField">The field of the open row.</param>
/// <returns>The byte; 0 when the column is NULL.</returns>
function Get1Byte(pField: TField): Byte;

/// <summary>Binds one byte to a BINARY(1) parameter.</summary>
/// <param name="pParam">The parameter of the prepared command.</param>
/// <param name="pValue">The byte.</param>
procedure Set1Byte(pParam: TFDParam; pValue: Byte);

/// <summary>The bytes of a binary column.</summary>
/// <param name="pField">The field of the open row.</param>
/// <returns>The bytes; nil when the column is NULL.</returns>
function GetBytes(pField: TField): TBytes;

/// <summary>Binds bytes to a BINARY(n) parameter; the rest of the column is filled with zero bytes.</summary>
/// <param name="pParam">The parameter of the prepared command.</param>
/// <param name="pValue">The bytes.</param>
/// <exception cref="EConvertError">pValue is longer than the column.</exception>
procedure SetBytes(pParam: TFDParam; const pValue: TBytes);

/// <summary>Loads a picture from a BLOB column.</summary>
/// <param name="pQuery">The query of the open row.</param>
/// <param name="pField">The field.</param>
/// <param name="pPicture">Receives the picture; empty when the column is NULL or has no byte.</param>
/// <remarks>Vcl.Graphics raises EInvalidGraphic for bytes that are no picture of a graphic format the program links.</remarks>
procedure LoadImageField(pQuery: TFDQuery; pField: TField; pPicture: TPicture);

/// <summary>Binds a picture to a BLOB parameter.</summary>
/// <param name="pCommand">The save command.</param>
/// <param name="pParam">The parameter.</param>
/// <param name="pPicture">The picture; an empty one is stored as NULL.</param>
procedure SaveImageField(pCommand: TFDCustomCommand; pParam: TFDParam; pPicture: TPicture);

implementation

uses
  FireDAC.Stan.Intf;

function NewName(pOwner: TComponent; const pName: string): string;
var
  Number: Integer;
begin
  Result:= pName;
  Number:= 0;
  while Assigned(pOwner) and Assigned(pOwner.FindComponent(Result)) do
  begin
    Inc(Number);
    Result:= pName + Number.ToString;
  end;
end;

function Get1Byte(pField: TField): Byte;
var
  Data: TBytes;
begin
  Data:= GetBytes(pField);
  Result:= if Assigned(Data) then Data[0] else 0;
end;

procedure Set1Byte(pParam: TFDParam; pValue: Byte);
begin
  pParam.AsByteStr:= AnsiChar(pValue);
end;

function GetBytes(pField: TField): TBytes;
begin
  Result:= if pField.IsNull then nil else pField.AsBytes;
end;

procedure SetBytes(pParam: TFDParam; const pValue: TBytes);
var
  Data: TFDByteString;
begin
  if Length(pValue) > pParam.Size then
    raise EConvertError.CreateFmt('%s: %d byte(s) do not fit into BINARY(%d)', [pParam.Name, Length(pValue), pParam.Size]);
  SetLength(Data, pParam.Size);
  if Data <> '' then
    FillChar(Data[1], Length(Data), 0);
  if Assigned(pValue) then
    Move(pValue[0], Data[1], Length(pValue));
  pParam.AsByteStr:= Data;
end;

procedure LoadImageField(pQuery: TFDQuery; pField: TField; pPicture: TPicture);
var
  Image: TStream;
begin
  pPicture.Assign(nil);
  if pField.IsNull then
    Exit;
  Image:= pQuery.CreateBlobStream(pField, bmRead);
  try
    if Image.Size > 0 then
      pPicture.LoadFromStream(Image);
  finally
    Image.Free;
  end;
end;

procedure SaveImageField(pCommand: TFDCustomCommand; pParam: TFDParam; pPicture: TPicture);
var
  Image: TMemoryStream;
begin
  { FireDAC types the parameters when it prepares; done behind this it would undo the type set here }
  if not pCommand.Prepared then
    pCommand.Prepare;
  pParam.Clear;
  pParam.DataType:= ftBlob;
  if not Assigned(pPicture.Graphic) or pPicture.Graphic.Empty then
    Exit;
  Image:= TMemoryStream.Create;
  try
    pPicture.SaveToStream(Image);
    Image.Position:= 0;
    pParam.LoadFromStream(Image, ftBlob);
  finally
    Image.Free;
  end;
end;

end.
