unit uMicObjectBase;

{ Written once by drag-lint (repo gen-orm / gen-dataservice --base-units on) and kept when it exists: change it freely.
  The class every generated Tmc<TABLE> derives from: reference counting, the Modified flag and the stream frame. }

interface

uses
  System.Classes,
  IuMicObject,
  uMicBinaryStream,
  uMicStreamTypes;

type
  /// <summary>Base of the generated row classes.</summary>
  /// <remarks>An object without an owner lives as long as an interface refers to it; one with an owner is freed by its
  /// owner. Not thread-safe.</remarks>
  TMicObjectBase<I: IMicObject> = class(TComponent, IMicObject)
  strict private
    FRefCount: Integer;
    procedure WriteBody(pStream: TStream);
    procedure ReadBody(pStream: TStream);
  protected
    /// <summary>The state of Modified; the generated setters set it.</summary>
    FModified: Boolean;
    /// <summary>IInterface: one more reference.</summary>
    /// <returns>The number of references; -1 when the object has an owner.</returns>
    function _AddRef: Integer; stdcall;
    /// <summary>IInterface: one reference less; the last one frees an object without an owner.</summary>
    /// <returns>The number of references; -1 when the object has an owner.</returns>
    function _Release: Integer; stdcall;
    /// <summary>Reads Modified.</summary>
    /// <returns>True when a column was set.</returns>
    function GetModified: Boolean;
    /// <summary>Sets Modified.</summary>
    /// <param name="pValue">The new state.</param>
    procedure SetModified(const pValue: Boolean);
    /// <summary>Puts every column back to its default value (generated).</summary>
    procedure Initialize; virtual; abstract;
    /// <summary>Writes every column (generated, DB-RAD region 19).</summary>
    /// <param name="pWriter">The writer.</param>
    procedure BinWrite(pWriter: TMicBinaryWriter); virtual; abstract;
    /// <summary>Reads every column, in the order BinWrite wrote them (generated, DB-RAD region 19).</summary>
    /// <param name="pReader">The reader.</param>
    procedure BinRead(pReader: TMicBinaryReader); virtual; abstract;
  public
    /// <summary>Keeps the new object alive while its constructor runs.</summary>
    /// <returns>The instance.</returns>
    class function NewInstance: TObject; override;
    /// <summary>Sets the default values.</summary>
    procedure AfterConstruction; override;
    /// <summary>Writes the object with its length in front.</summary>
    /// <param name="pStream">The stream; it is not closed.</param>
    /// <returns>Ok, or why the object was not written; the stream then has its old length.</returns>
    function WriteTo(pStream: TStream): TMicStreamResult;
    /// <summary>Reads an object WriteTo wrote.</summary>
    /// <param name="pStream">The stream, at the start of the object.</param>
    /// <returns>Ok, or why the object was not read; the columns then have their default values.</returns>
    /// <remarks>Initialize runs before the first byte is read, so nothing of an earlier row is left whatever the stream
    /// holds. A value that was written arrives as it was, also an empty text in a column with another default.</remarks>
    function ReadFrom(pStream: TStream): TMicStreamResult;
    /// <summary>True when a column was set since the last load, save or Initialize.</summary>
    property Modified: Boolean read GetModified write SetModified;
  end;

implementation

uses
  System.SysUtils;

procedure TMicObjectBase<I>.WriteBody(pStream: TStream);
var
  Writer: TMicBinaryWriter;
begin
  Writer:= TMicBinaryWriter.Create(pStream);
  try
    BinWrite(Writer);
  finally
    Writer.Free;
  end;
end;

procedure TMicObjectBase<I>.ReadBody(pStream: TStream);
var
  Reader: TMicBinaryReader;
begin
  Reader:= TMicBinaryReader.Create(pStream);
  try
    BinRead(Reader);
  finally
    Reader.Free;
  end;
end;

function TMicObjectBase<I>._AddRef: Integer;
begin
  Result:= if Assigned(Owner) then -1 else AtomicIncrement(FRefCount);
end;

function TMicObjectBase<I>._Release: Integer;
begin
  Result:= if Assigned(Owner) then -1 else AtomicDecrement(FRefCount);
  if Result = 0 then
    Destroy;
end;

function TMicObjectBase<I>.GetModified: Boolean;
begin
  Result:= FModified;
end;

procedure TMicObjectBase<I>.SetModified(const pValue: Boolean);
begin
  FModified:= pValue;
end;

class function TMicObjectBase<I>.NewInstance: TObject;
begin
  Result:= inherited NewInstance;
  TMicObjectBase<I>(Result).FRefCount:= 1;
end;

procedure TMicObjectBase<I>.AfterConstruction;
begin
  inherited AfterConstruction;
  Initialize;
  { no reference yet: the first interface variable takes it }
  AtomicDecrement(FRefCount);
end;

function TMicObjectBase<I>.WriteTo(pStream: TStream): TMicStreamResult;
var
  Body: TMemoryStream;
  Size: Integer;
begin
  { the body first: a failure leaves the caller's stream as it was }
  Body:= TMemoryStream.Create;
  try
    try
      WriteBody(Body);
      Size:= Integer(Body.Size);
      pStream.WriteBuffer(Size, SizeOf(Size));
      pStream.WriteBuffer(Body.Memory^, Size);
      Result:= TMicStreamResult.Success;
    except
      on E: Exception do
        Result:= TMicStreamResult.Failure(E.Message);
    end;
  finally
    Body.Free;
  end;
end;

function TMicObjectBase<I>.ReadFrom(pStream: TStream): TMicStreamResult;
var
  Body: TMemoryStream;
  Size: Integer;
begin
  { first: whatever fails below, no value of an earlier row is left }
  Initialize;
  Body:= TMemoryStream.Create;
  try
    try
      pStream.ReadBuffer(Size, SizeOf(Size));
      if (Size < 0) or (Size > pStream.Size - pStream.Position) then
        raise EMicStreamError.CreateFmt('%s: the stream names %d byte(s) and has %d left', [ClassName, Size, pStream.Size - pStream.Position]);
      { a body of its own: a damaged one cannot read into the object behind it }
      if Size > 0 then
        Body.CopyFrom(pStream, Size);
      Body.Position:= 0;
      ReadBody(Body);
      if Body.Position <> Body.Size then
        raise EMicStreamError.CreateFmt('%s: %d byte(s) of the object were not read', [ClassName, Body.Size - Body.Position]);
      Result:= TMicStreamResult.Success;
    except
      on E: Exception do
      begin
        { and none of the half that was read }
        Initialize;
        Result:= TMicStreamResult.Failure(E.Message);
      end;
    end;
  finally
    Body.Free;
  end;
end;

end.
