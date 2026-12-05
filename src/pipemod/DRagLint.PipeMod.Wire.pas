unit DRagLint.PipeMod.Wire;

{ drag-lint 1.67 lane PIPEMOD-CORE (SPEC-PIPEMOD sections 3.2, 3.4, 3.5): the bytes of protocol `dl-data 1` -- frame
  read / write over a stream, the typed value of one field, row batch (R) encode / decode, blob chunks (B) and the
  table chain. Pure: no FireDAC, no VCL, no NativeInt in anything written to the wire; every integer has a stated width
  and is little-endian (the byte order of every Win32 / Win64 target). Shared by the host and every module.

  CORE rulings where the spec leaves a choice (recorded here, the conformance suite pins them):
  * Chain: chain(n+1) = SHA-256(chain(n) + SHA-256(R payload n without its first 4 bytes + every B payload of batch n,
    WHOLE, in order)). Chains are raw 32 bytes; hex is lower case.
  * A batch also closes right AFTER a row that sent a BLOB by reference, so a module never has to keep more than one
    row's blob streams open (the 32-bit memory bound of 3.4); and BEFORE a row that would push the R payload past
    max_frame. Both are deterministic functions of the encoded bytes, so source, host and checksum agree.
  * A row that alone encodes to more than max_frame is E_BLOB_TOO_LARGE. }

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Hash,
  System.JSON,
  DRagLint.PipeMod.Protocol;

const
  /// <summary>Size of a frame header (magic, type, flags, length).</summary>
  PM_FRAME_HEADER = 8;
  /// <summary>Size of the header of a B payload (batch, blob id, last).</summary>
  PM_BLOB_HEADER = 9;
  /// <summary>Size of the header of an R payload (batch, row count).</summary>
  PM_ROWS_HEADER = 8;
  /// <summary>Units of a wire time per second (100 microseconds).</summary>
  PM_TIME_UNITS_PER_SECOND = 10000;

type
  /// <summary>A BLOB / memo value delivered in pieces (3.4 "blobs as streams").</summary>
  /// <remarks>Reference counted; a reader handed out by a driver's ReadRow must stay valid until the next ReadRow /
  /// EndRead of that driver.</remarks>
  IPipeModBlob = interface
    ['{5E0F6C1A-8B2D-4E7F-9A31-2C4D6B8E0F17}']
    /// <summary>Total bytes; -1 when unknown.</summary>
    /// <returns>The size.</returns>
    function Size: Int64;
    /// <summary>Reads the next bytes.</summary>
    /// <param name="pBuffer">Destination.</param>
    /// <param name="pCount">At most this many bytes.</param>
    /// <returns>Bytes read; 0 at the end.</returns>
    function Read(var pBuffer; pCount: Integer): Integer;
  end;

  /// <summary>The value of one field, typed by its column's wire type (no Variant).</summary>
  /// <remarks>Which fields are meaningful depends on the wire type: bool / i16 / i32 / i64 use AsInt; f32 / f64 use
  /// AsFloat; dec and text use AsText; date uses Days; time uses TimeUnits; ts uses Days + TimeUnits; tstz / timetz add
  /// Zone; bytes uses AsBytes; blob / memo use AsBytes (whole value) or Blob (a stream); a memo may instead carry AsText
  /// when AsBytes and Blob are both empty. A zero-length blob is a VALUE, never NULL.</remarks>
  TPipeModValue = record
    /// <summary>True for SQL NULL (every other field is ignored).</summary>
    IsNull: Boolean;
    /// <summary>bool (0 / 1), i16, i32, i64.</summary>
    AsInt: Int64;
    /// <summary>f32, f64.</summary>
    AsFloat: Double;
    /// <summary>dec (ASCII digits), text, memo text.</summary>
    AsText: string;
    /// <summary>bytes; blob / memo held whole (memo = UTF-8).</summary>
    AsBytes: TBytes;
    /// <summary>blob / memo as a stream; nil when AsBytes / AsText hold it.</summary>
    Blob: IPipeModBlob;
    /// <summary>date, ts, tstz: days since 0001-01-01.</summary>
    Days: Int32;
    /// <summary>time, ts, tstz, timetz: 100 microsecond units since midnight.</summary>
    TimeUnits: Cardinal;
    /// <summary>tstz, timetz: the zone name (ASCII).</summary>
    Zone: string;
    /// <summary>A NULL.</summary>
    /// <returns>The value.</returns>
    class function Null: TPipeModValue; static;
    /// <summary>A bool.</summary>
    /// <param name="pValue">The value.</param>
    /// <returns>The value.</returns>
    class function OfBool(pValue: Boolean): TPipeModValue; static;
    /// <summary>An integer (i16 / i32 / i64).</summary>
    /// <param name="pValue">The value.</param>
    /// <returns>The value.</returns>
    class function OfInt(pValue: Int64): TPipeModValue; static;
    /// <summary>A float (f32 / f64).</summary>
    /// <param name="pValue">The value.</param>
    /// <returns>The value.</returns>
    class function OfFloat(pValue: Double): TPipeModValue; static;
    /// <summary>A text (text, dec digits, memo text).</summary>
    /// <param name="pValue">The value.</param>
    /// <returns>The value.</returns>
    class function OfText(const pValue: string): TPipeModValue; static;
    /// <summary>Bytes (bytes, blob, memo as UTF-8).</summary>
    /// <param name="pValue">The value.</param>
    /// <returns>The value.</returns>
    class function OfBytes(const pValue: TBytes): TPipeModValue; static;
    /// <summary>A blob / memo stream.</summary>
    /// <param name="pValue">The stream.</param>
    /// <returns>The value.</returns>
    class function OfBlob(const pValue: IPipeModBlob): TPipeModValue; static;
    /// <summary>A date / time / timestamp (zone '' = none).</summary>
    /// <param name="pDays">Days since 0001-01-01.</param>
    /// <param name="pUnits">100 microsecond units since midnight.</param>
    /// <param name="pZone">Zone name for tstz / timetz.</param>
    /// <returns>The value.</returns>
    class function OfStamp(pDays: Int32; pUnits: Cardinal; const pZone: string = ''): TPipeModValue; static;
  end;

  /// <summary>One row: one value per column, in column order.</summary>
  TPipeModRow = TArray<TPipeModValue>;

  /// <summary>One frame as read from a stream (3.2).</summary>
  TPipeModFrame = record
    /// <summary>PM_FRAME_CONTROL / PM_FRAME_ROWS / PM_FRAME_BLOB.</summary>
    Kind: Byte;
    /// <summary>Flags (0 in protocol 1).</summary>
    Flags: Byte;
    /// <summary>The payload.</summary>
    Payload: TBytes;
  end;

  /// <summary>Reads frames from a stream (a pipe: partial reads are joined).</summary>
  /// <remarks>Not thread-safe; one reader thread per stream. Does not own the stream.</remarks>
  TPipeModFrameReader = class
  private
    FStream: TStream;
    FMaxFrame: Cardinal;
    function ReadFull(var pBuffer; pCount: Integer): Integer;
  public
    /// <summary>Creates a reader.</summary>
    /// <param name="pStream">The stream (not owned).</param>
    /// <param name="pMaxFrame">Largest payload accepted.</param>
    constructor Create(const pStream: TStream; pMaxFrame: Cardinal = PM_DEFAULT_MAX_FRAME);
    /// <summary>Reads one frame.</summary>
    /// <param name="pFrame">The frame.</param>
    /// <returns>False at a clean end of stream before a header.</returns>
    /// <exception cref="EPipeModError">E_PROTOCOL: wrong magic, unknown type, unknown flag, payload over MaxFrame, or
    /// the stream ended inside a frame.</exception>
    function ReadFrame(out pFrame: TPipeModFrame): Boolean;
    /// <summary>Largest payload accepted (set after hello).</summary>
    property MaxFrame: Cardinal read FMaxFrame write FMaxFrame;
  end;

  /// <summary>Writes frames to a stream.</summary>
  /// <remarks>Thread-safe (one lock per writer). Does not own the stream.</remarks>
  TPipeModFrameWriter = class
  private
    FStream: TStream;
    FMaxFrame: Cardinal;
    FLock: TCriticalSection;
  public
    /// <summary>Creates a writer.</summary>
    /// <param name="pStream">The stream (not owned).</param>
    /// <param name="pMaxFrame">Largest payload written.</param>
    constructor Create(const pStream: TStream; pMaxFrame: Cardinal = PM_DEFAULT_MAX_FRAME);
    /// <summary>Frees the lock.</summary>
    destructor Destroy; override;
    /// <summary>Writes one frame.</summary>
    /// <param name="pKind">PM_FRAME_CONTROL / PM_FRAME_ROWS / PM_FRAME_BLOB.</param>
    /// <param name="pPayload">The payload.</param>
    /// <exception cref="EPipeModError">E_PROTOCOL when the payload is over MaxFrame.</exception>
    procedure WriteFrame(pKind: Byte; const pPayload: TBytes);
    /// <summary>Writes one control frame.</summary>
    /// <param name="pMsg">The message (not freed here).</param>
    procedure WriteControl(const pMsg: TJSONObject);
    /// <summary>Largest payload written (set after hello).</summary>
    property MaxFrame: Cardinal read FMaxFrame write FMaxFrame;
  end;

  /// <summary>The running checksum of one table (3.4).</summary>
  /// <remarks>Usage per batch: AddRows (the R payload), AddBlob for each B payload in order, EndBatch.</remarks>
  TPipeModChain = class
  private
    FValue: TBytes;
    FInner: THashSHA2;
    FInBatch: Boolean;
    FBatches: Int64;
  public
    /// <summary>chain(0) of a table: SHA-256('dl-data 1' + table name as UTF-8).</summary>
    /// <param name="pTable">The table name.</param>
    constructor Create(const pTable: string);
    /// <summary>A chain restarted from a journaled value.</summary>
    /// <param name="pHex">64 hex digits.</param>
    /// <returns>A new chain.</returns>
    /// <exception cref="EPipeModError">E_PROTOCOL when the text is not 64 hex digits.</exception>
    class function FromHex(const pHex: string): TPipeModChain; static;
    /// <summary>Starts a batch with its R payload.</summary>
    /// <param name="pPayload">The whole R payload (its first 4 bytes are skipped).</param>
    procedure AddRows(const pPayload: TBytes);
    /// <summary>Adds one B payload of the current batch.</summary>
    /// <param name="pPayload">The whole B payload.</param>
    procedure AddBlob(const pPayload: TBytes);
    /// <summary>Ends the current batch: chain := SHA-256(chain + inner).</summary>
    procedure EndBatch;
    /// <summary>The chain as 64 lower-case hex digits.</summary>
    /// <returns>The hex text.</returns>
    function Hex: string;
    /// <summary>Batches folded in since Create / FromHex.</summary>
    property Batches: Int64 read FBatches;
  end;

  /// <summary>A blob that travels in B frames after its R frame.</summary>
  TPipeModBlobOut = record
    /// <summary>Blob id inside the batch (0-based).</summary>
    Id: Cardinal;
    /// <summary>Total length; -1 when unknown.</summary>
    Length: Int64;
    /// <summary>The bytes when the value was held whole.</summary>
    Data: TBytes;
    /// <summary>The stream when the value was a stream.</summary>
    Blob: IPipeModBlob;
  end;

  /// <summary>Encodes one R payload (3.4 / 3.5).</summary>
  /// <remarks>Not thread-safe. Start, AddRow until it returns False or the caller closes the batch, Payload, Blobs.</remarks>
  TPipeModBatchWriter = class
  private
    FColumns: TArray<TPipeModColumn>;
    FInlineBlob: Integer;
    FData: TBytes;
    FSize: Integer;
    FRows: Cardinal;
    FBatch: Cardinal;
    FBlobs: TArray<TPipeModBlobOut>;
    FRowHadRef: Boolean;
  public
    /// <summary>Creates an encoder for a column list.</summary>
    /// <param name="pColumns">The columns, in row order.</param>
    /// <param name="pInlineBlob">Largest blob / memo value that travels inside its row.</param>
    constructor Create(const pColumns: TArray<TPipeModColumn>; pInlineBlob: Integer = PM_DEFAULT_INLINE_BLOB);
    /// <summary>Starts a new batch.</summary>
    /// <param name="pBatch">Batch number (0-based per table).</param>
    procedure Start(pBatch: Cardinal);
    /// <summary>Adds one row unless that would push the payload past pMaxPayload.</summary>
    /// <param name="pRow">The row; Length = column count. A blob stream of unknown size is read here to choose its
    /// form; its element in pRow is then replaced by an equivalent value, so a row refused with False can be added
    /// again unchanged.</param>
    /// <param name="pMaxPayload">Largest payload allowed (max_frame).</param>
    /// <returns>False (nothing added) when the batch already holds rows and this row would not fit.</returns>
    /// <exception cref="EPipeModError">E_BLOB_TOO_LARGE when the row alone does not fit; E_TYPE_UNSUPPORTED for an
    /// unsupported column; E_TEXT_ENCODING for text that is not valid UTF-16; E_INTERNAL for a value out of its wire
    /// range or a row of the wrong length.</exception>
    function AddRow(const pRow: TPipeModRow; pMaxPayload: Integer = PM_DEFAULT_MAX_FRAME): Boolean;
    /// <summary>The R payload of the rows added since Start.</summary>
    /// <returns>A copy.</returns>
    function Payload: TBytes;
    /// <summary>Rows added since Start.</summary>
    property RowCount: Cardinal read FRows;
    /// <summary>Encoded size of the payload so far.</summary>
    property Size: Integer read FSize;
    /// <summary>The batch number.</summary>
    property Batch: Cardinal read FBatch;
    /// <summary>Blobs sent by reference, in blob-id order.</summary>
    property Blobs: TArray<TPipeModBlobOut> read FBlobs;
    /// <summary>True when the LAST row added sent a blob by reference (the batch closes after it).</summary>
    property LastRowHadBlobRef: Boolean read FRowHadRef;
  end;

  /// <summary>A blob reference found while decoding an R payload.</summary>
  TPipeModBlobRef = record
    /// <summary>Row index inside the batch.</summary>
    Row: Integer;
    /// <summary>Column index.</summary>
    Column: Integer;
    /// <summary>Blob id.</summary>
    Id: Cardinal;
    /// <summary>Total length; -1 when unknown.</summary>
    Length: Int64;
  end;

  /// <summary>Decodes one R payload and joins its B frames (3.4).</summary>
  /// <remarks>Not thread-safe. Decode, then AddChunk for each B frame while NeedsBlobs; then Rows is complete. A
  /// referenced blob is delivered in AsBytes (held whole: limit G3 of the spec).</remarks>
  TPipeModBatchReader = class
  private
    FColumns: TArray<TPipeModColumn>;
    FRows: TArray<TPipeModRow>;
    FRefs: TArray<TPipeModBlobRef>;
    FNext: Integer;
    FBatch: Cardinal;
    FBuffer: TBytesStream;
    FMaxBlob: Int64;
  public
    /// <summary>Creates a decoder for a column list.</summary>
    /// <param name="pColumns">The columns, in row order.</param>
    /// <param name="pMaxBlob">Largest referenced blob accepted (bytes; 0 = no limit).</param>
    constructor Create(const pColumns: TArray<TPipeModColumn>; pMaxBlob: Int64 = 0);
    /// <summary>Frees the buffer.</summary>
    destructor Destroy; override;
    /// <summary>Decodes an R payload.</summary>
    /// <param name="pPayload">The payload.</param>
    /// <exception cref="EPipeModError">E_PROTOCOL when it is malformed or holds 0 rows; E_TEXT_ENCODING for text that
    /// is not UTF-8.</exception>
    procedure Decode(const pPayload: TBytes);
    /// <summary>Adds a B payload.</summary>
    /// <param name="pPayload">The payload.</param>
    /// <exception cref="EPipeModError">E_PROTOCOL for a wrong batch / blob id / order or a length that does not match;
    /// E_BLOB_TOO_LARGE over the limit.</exception>
    procedure AddChunk(const pPayload: TBytes);
    /// <summary>True while referenced blobs are still incomplete.</summary>
    /// <returns>True when more B frames are due.</returns>
    function NeedsBlobs: Boolean;
    /// <summary>The batch number of the last Decode.</summary>
    property Batch: Cardinal read FBatch;
    /// <summary>The rows of the last Decode (complete once NeedsBlobs is False).</summary>
    property Rows: TArray<TPipeModRow> read FRows;
  end;

/// <summary>Days since 0001-01-01 of a TDateTime's date part.</summary>
/// <param name="pValue">The date.</param>
/// <returns>The wire date.</returns>
function PmDaysOf(const pValue: TDateTime): Int32;

/// <summary>100 microsecond units since midnight of a TDateTime's time part (millisecond precision).</summary>
/// <param name="pValue">The time.</param>
/// <returns>The wire time.</returns>
function PmTimeUnitsOf(const pValue: TDateTime): Cardinal;

/// <summary>The TDateTime of a wire date + time.</summary>
/// <param name="pDays">Days since 0001-01-01.</param>
/// <param name="pUnits">100 microsecond units since midnight.</param>
/// <returns>The TDateTime (sub-millisecond units kept as a day fraction).</returns>
function PmDateTimeOf(pDays: Int32; pUnits: Cardinal): TDateTime;

/// <summary>A blob stream over bytes.</summary>
/// <param name="pData">The bytes.</param>
/// <returns>The stream.</returns>
function PmBlobOfBytes(const pData: TBytes): IPipeModBlob;

/// <summary>A blob stream over a TStream (read from its current position to its end).</summary>
/// <param name="pStream">The stream.</param>
/// <param name="pOwns">True: the blob frees the stream.</param>
/// <param name="pSize">Bytes left (-1 = Size - Position).</param>
/// <returns>The blob.</returns>
function PmBlobOfStream(const pStream: TStream; pOwns: Boolean; pSize: Int64 = -1): IPipeModBlob;

/// <summary>Reads a whole blob into bytes.</summary>
/// <param name="pBlob">The blob.</param>
/// <returns>Its bytes.</returns>
function PmBlobBytes(const pBlob: IPipeModBlob): TBytes;

/// <summary>Writes the R frame of a batch and the B frames of its referenced blobs, and folds them into the chain.</summary>
/// <param name="pWriter">The frame writer; nil = hash only (checksum).</param>
/// <param name="pBatch">The encoded batch (at least one row).</param>
/// <param name="pChain">The table chain (EndBatch is called here).</param>
/// <exception cref="EPipeModError">E_PROTOCOL when a blob stream delivers another length than it announced.</exception>
procedure PmSendBatch(const pWriter: TPipeModFrameWriter; const pBatch: TPipeModBatchWriter;
  const pChain: TPipeModChain);

/// <summary>A B payload.</summary>
/// <param name="pBatch">Batch number.</param>
/// <param name="pBlobId">Blob id inside the batch.</param>
/// <param name="pLast">True for the last chunk of the blob.</param>
/// <param name="pData">The bytes.</param>
/// <param name="pOffset">First byte of pData.</param>
/// <param name="pCount">Number of bytes.</param>
/// <returns>The payload.</returns>
function PmEncodeBlobChunk(pBatch, pBlobId: Cardinal; pLast: Boolean; const pData: TBytes; pOffset,
  pCount: Integer): TBytes;

/// <summary>Strict UTF-8 decode.</summary>
/// <param name="pData">The bytes.</param>
/// <param name="pOffset">First byte.</param>
/// <param name="pCount">Number of bytes.</param>
/// <param name="pText">The text.</param>
/// <returns>False when the bytes are not well-formed UTF-8 (overlong, surrogate, truncated, over U+10FFFF).</returns>
function PmTryUtf8Decode(const pData: TBytes; pOffset, pCount: Integer; out pText: string): Boolean;

/// <summary>True when a UTF-16 string has no lone surrogate (so it maps to UTF-8 without loss).</summary>
/// <param name="pText">The text.</param>
/// <returns>True when well-formed.</returns>
function PmIsWellFormedUtf16(const pText: string): Boolean;

implementation

uses
  System.Math;

const
  MAGIC_0 = $44; { 'D' }
  MAGIC_1 = $4C; { 'L' }
  SHA256_BYTES = 32;
  HEX_DIGITS = '0123456789abcdef';
  BITS_PER_BYTE = 8;
  MAX_U16 = 65535;
  FORM_INLINE = 0;
  FORM_REFERENCE = 1;
  GROW_MIN = 256;
  MS_PER_DAY = 86400000;
  UNITS_PER_MS = 10;
  UNITS_PER_DAY = Int64(MS_PER_DAY) * UNITS_PER_MS;

type
  { little growable byte buffer }
  TPmOut = record
    Data: TBytes;
    Len: Integer;
    procedure Need(pCount: Integer);
    procedure Raw(const pBuffer; pCount: Integer);
    procedure U8(pValue: Byte);
    procedure U16(pValue: Word);
    procedure U32(pValue: Cardinal);
    procedure I64(pValue: Int64);
    procedure Bytes(const pValue: TBytes);
  end;

  { bounds-checked reader over a payload }
  TPmIn = record
    Data: TBytes;
    Pos: Integer;
    procedure Take(var pBuffer; pCount: Integer);
    function U8: Byte;
    function U16: Word;
    function U32: Cardinal;
    function I64: Int64;
    function Slice(pCount: Integer): TBytes;
  end;

  TPmBytesBlob = class(TInterfacedObject, IPipeModBlob)
  private
    FData: TBytes;
    FPos: Integer;
  public
    constructor Create(const pData: TBytes);
    function Size: Int64;
    function Read(var pBuffer; pCount: Integer): Integer;
  end;

  TPmStreamBlob = class(TInterfacedObject, IPipeModBlob)
  private
    FStream: TStream;
    FOwns: Boolean;
    FSize: Int64;
  public
    constructor Create(const pStream: TStream; pOwns: Boolean; pSize: Int64);
    destructor Destroy; override;
    function Size: Int64;
    function Read(var pBuffer; pCount: Integer): Integer;
  end;

  { a blob whose first bytes were already read (to decide inline / reference on an unknown size) }
  TPmPrefixBlob = class(TInterfacedObject, IPipeModBlob)
  private
    FPrefix: TBytes;
    FPos: Integer;
    FRest: IPipeModBlob;
  public
    constructor Create(const pPrefix: TBytes; const pRest: IPipeModBlob);
    function Size: Int64;
    function Read(var pBuffer; pCount: Integer): Integer;
  end;

function ProtocolError(const pMsg: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(E_PROTOCOL, pMsg);
end;

{ ---- TPmOut ---- }

procedure TPmOut.Need(pCount: Integer);
begin
  if Len + pCount > Length(Data) then
    SetLength(Data, Max(Max(GROW_MIN, Len + pCount), Length(Data) * 2));
end;

procedure TPmOut.Raw(const pBuffer; pCount: Integer);
begin
  if pCount <= 0 then
    Exit;
  Need(pCount);
  Move(pBuffer, Data[Len], pCount);
  Inc(Len, pCount);
end;

procedure TPmOut.U8(pValue: Byte);
begin
  Raw(pValue, SizeOf(pValue));
end;

procedure TPmOut.U16(pValue: Word);
begin
  Raw(pValue, SizeOf(pValue));
end;

procedure TPmOut.U32(pValue: Cardinal);
begin
  Raw(pValue, SizeOf(pValue));
end;

procedure TPmOut.I64(pValue: Int64);
begin
  Raw(pValue, SizeOf(pValue));
end;

procedure TPmOut.Bytes(const pValue: TBytes);
begin
  if Length(pValue) > 0 then
    Raw(pValue[0], Length(pValue));
end;

{ ---- TPmIn ---- }

procedure TPmIn.Take(var pBuffer; pCount: Integer);
begin
  if (pCount < 0) or (Pos + pCount > Length(Data)) then
    raise ProtocolError('row batch truncated');
  if pCount > 0 then
    Move(Data[Pos], pBuffer, pCount);
  Inc(Pos, pCount);
end;

function TPmIn.U8: Byte;
begin
  Take(Result, SizeOf(Result));
end;

function TPmIn.U16: Word;
begin
  Take(Result, SizeOf(Result));
end;

function TPmIn.U32: Cardinal;
begin
  Take(Result, SizeOf(Result));
end;

function TPmIn.I64: Int64;
begin
  Take(Result, SizeOf(Result));
end;

function TPmIn.Slice(pCount: Integer): TBytes;
begin
  if (pCount < 0) or (Pos + pCount > Length(Data)) then
    raise ProtocolError('row batch truncated');
  Result := Copy(Data, Pos, pCount);
  Inc(Pos, pCount);
end;

{ ---- blobs ---- }

constructor TPmBytesBlob.Create(const pData: TBytes);
begin
  inherited Create;
  FData := pData;
end;

function TPmBytesBlob.Size: Int64;
begin
  Result := Length(FData);
end;

function TPmBytesBlob.Read(var pBuffer; pCount: Integer): Integer;
begin
  Result := Min(pCount, Length(FData) - FPos);
  if Result <= 0 then
    Exit(0);
  Move(FData[FPos], pBuffer, Result);
  Inc(FPos, Result);
end;

constructor TPmStreamBlob.Create(const pStream: TStream; pOwns: Boolean; pSize: Int64);
begin
  inherited Create;
  FStream := pStream;
  FOwns := pOwns;
  FSize := if pSize < 0 then pStream.Size - pStream.Position else pSize;
end;

destructor TPmStreamBlob.Destroy;
begin
  if FOwns then
    FStream.Free;
  inherited;
end;

function TPmStreamBlob.Size: Int64;
begin
  Result := FSize;
end;

function TPmStreamBlob.Read(var pBuffer; pCount: Integer): Integer;
begin
  Result := FStream.Read(pBuffer, pCount);
end;

constructor TPmPrefixBlob.Create(const pPrefix: TBytes; const pRest: IPipeModBlob);
begin
  inherited Create;
  FPrefix := pPrefix;
  FRest := pRest;
end;

function TPmPrefixBlob.Size: Int64;
begin
  Result := -1;
end;

function TPmPrefixBlob.Read(var pBuffer; pCount: Integer): Integer;
begin
  if FPos < Length(FPrefix) then
  begin
    Result := Min(pCount, Length(FPrefix) - FPos);
    Move(FPrefix[FPos], pBuffer, Result);
    Inc(FPos, Result);
  end
  else
    Result := FRest.Read(pBuffer, pCount);
end;

function PmBlobOfBytes(const pData: TBytes): IPipeModBlob;
begin
  Result := TPmBytesBlob.Create(pData);
end;

function PmBlobOfStream(const pStream: TStream; pOwns: Boolean; pSize: Int64): IPipeModBlob;
begin
  Result := TPmStreamBlob.Create(pStream, pOwns, pSize);
end;

function PmBlobBytes(const pBlob: IPipeModBlob): TBytes;
var
  VOut: TPmOut;
  VChunk: TBytes;
  VRead: Integer;
begin
  VOut := Default(TPmOut);
  SetLength(VChunk, PM_BLOB_CHUNK);
  repeat
    VRead := pBlob.Read(VChunk[0], Length(VChunk));
    if VRead > 0 then
      VOut.Raw(VChunk[0], VRead);
  until VRead <= 0;
  Result := Copy(VOut.Data, 0, VOut.Len);
end;

{ ---- TPipeModValue ---- }

class function TPipeModValue.Null: TPipeModValue;
begin
  Result := Default(TPipeModValue);
  Result.IsNull := True;
end;

class function TPipeModValue.OfBool(pValue: Boolean): TPipeModValue;
begin
  Result := Default(TPipeModValue);
  Result.AsInt := Ord(pValue);
end;

class function TPipeModValue.OfInt(pValue: Int64): TPipeModValue;
begin
  Result := Default(TPipeModValue);
  Result.AsInt := pValue;
end;

class function TPipeModValue.OfFloat(pValue: Double): TPipeModValue;
begin
  Result := Default(TPipeModValue);
  Result.AsFloat := pValue;
end;

class function TPipeModValue.OfText(const pValue: string): TPipeModValue;
begin
  Result := Default(TPipeModValue);
  Result.AsText := pValue;
end;

class function TPipeModValue.OfBytes(const pValue: TBytes): TPipeModValue;
begin
  Result := Default(TPipeModValue);
  Result.AsBytes := pValue;
end;

class function TPipeModValue.OfBlob(const pValue: IPipeModBlob): TPipeModValue;
begin
  Result := Default(TPipeModValue);
  Result.Blob := pValue;
end;

class function TPipeModValue.OfStamp(pDays: Int32; pUnits: Cardinal; const pZone: string): TPipeModValue;
begin
  Result := Default(TPipeModValue);
  Result.Days := pDays;
  Result.TimeUnits := pUnits;
  Result.Zone := pZone;
end;

{ ---- dates ---- }

function PmDaysOf(const pValue: TDateTime): Int32;
begin
  Result := DateTimeToTimeStamp(pValue).Date - 1;
end;

function PmTimeUnitsOf(const pValue: TDateTime): Cardinal;
begin
  Result := Cardinal(DateTimeToTimeStamp(pValue).Time) * UNITS_PER_MS;
end;

function PmDateTimeOf(pDays: Int32; pUnits: Cardinal): TDateTime;
var
  VStamp: TTimeStamp;
  VDate: TDateTime;
begin
  VStamp.Date := pDays + 1;
  VStamp.Time := 0;
  VDate := TimeStampToDateTime(VStamp);
  if VDate >= 0 then
    Result := VDate + pUnits / UNITS_PER_DAY
  else
    Result := VDate - pUnits / UNITS_PER_DAY; { TDateTime before 1899-12-30: the fraction counts away from zero }
end;

{ ---- UTF-8 / UTF-16 ---- }

function IsHighSurrogate(pChar: Char): Boolean;
begin
  Result := (pChar >= #$D800) and (pChar <= #$DBFF);
end;

function IsLowSurrogate(pChar: Char): Boolean;
begin
  Result := (pChar >= #$DC00) and (pChar <= #$DFFF);
end;

function PmIsWellFormedUtf16(const pText: string): Boolean;
var
  i: Integer;
begin
  i := 1;
  while i <= Length(pText) do
  begin
    if IsHighSurrogate(pText[i]) then
    begin
      if (i = Length(pText)) or not IsLowSurrogate(pText[i + 1]) then
        Exit(False);
      Inc(i);
    end
    else if IsLowSurrogate(pText[i]) then
      Exit(False);
    Inc(i);
  end;
  Result := True;
end;

function PmTryUtf8Decode(const pData: TBytes; pOffset, pCount: Integer; out pText: string): Boolean;
const
  CONT_MASK = $C0;
  CONT_MARK = $80;
var
  i, VEnd, VNeed: Integer;
  VCode: Cardinal;
  VByte: Byte;
begin
  pText := '';
  if (pOffset < 0) or (pCount < 0) or (pOffset + pCount > Length(pData)) then
    Exit(False);
  i := pOffset;
  VEnd := pOffset + pCount;
  while (i >= 0) and (i < VEnd) and (i < Length(pData)) do
  begin
    VByte := pData[i];
    if VByte < $80 then
    begin
      Inc(i);
      Continue;
    end;
    if (VByte and $E0) = $C0 then
    begin
      VNeed := 1;
      VCode := VByte and $1F;
    end
    else if (VByte and $F0) = $E0 then
    begin
      VNeed := 2;
      VCode := VByte and $0F;
    end
    else if (VByte and $F8) = $F0 then
    begin
      VNeed := 3;
      VCode := VByte and $07;
    end
    else
      Exit(False);
    if i + VNeed >= VEnd then
      Exit(False); { truncated sequence }
    for var k := 1 to VNeed do
    begin
      if (pData[i + k] and CONT_MASK) <> CONT_MARK then
        Exit(False);
      VCode := (VCode shl 6) or (pData[i + k] and $3F);
    end;
    if ((VNeed = 1) and (VCode < $80)) or ((VNeed = 2) and (VCode < $800)) or ((VNeed = 3) and (VCode < $10000)) then
      Exit(False); { overlong }
    if (VCode > $10FFFF) or ((VCode >= $D800) and (VCode <= $DFFF)) then
      Exit(False);
    Inc(i, VNeed + 1);
  end;
  pText := TEncoding.UTF8.GetString(pData, pOffset, pCount);
  Result := True;
end;

{ ---- frames ---- }

constructor TPipeModFrameReader.Create(const pStream: TStream; pMaxFrame: Cardinal);
begin
  inherited Create;
  FStream := pStream;
  FMaxFrame := pMaxFrame;
end;

function TPipeModFrameReader.ReadFull(var pBuffer; pCount: Integer): Integer;
var
  VRead: Integer;
  VPtr: PByte;
begin
  Result := 0;
  VPtr := @pBuffer;
  while Result < pCount do
  begin
    VRead := FStream.Read(VPtr[Result], pCount - Result);
    if VRead <= 0 then
      Break;
    Inc(Result, VRead);
  end;
end;

function TPipeModFrameReader.ReadFrame(out pFrame: TPipeModFrame): Boolean;
var
  VHeader: array[0..PM_FRAME_HEADER - 1] of Byte;
  VGot: Integer;
  VLength: Cardinal;
begin
  pFrame := Default(TPipeModFrame);
  VGot := ReadFull(VHeader, PM_FRAME_HEADER);
  if VGot = 0 then
    Exit(False);
  if VGot < PM_FRAME_HEADER then
    raise ProtocolError('stream ended inside a frame header');
  if (VHeader[0] <> MAGIC_0) or (VHeader[1] <> MAGIC_1) then
    raise ProtocolError(Format('bad frame magic %.2x %.2x (noise on the stream?)', [VHeader[0], VHeader[1]]));
  pFrame.Kind := VHeader[2];
  if not (pFrame.Kind in [PM_FRAME_CONTROL, PM_FRAME_ROWS, PM_FRAME_BLOB]) then
    raise ProtocolError(Format('unknown frame type %.2x', [pFrame.Kind]));
  pFrame.Flags := VHeader[3];
  if pFrame.Flags <> 0 then
    raise ProtocolError(Format('unknown frame flags %.2x', [pFrame.Flags]));
  Move(VHeader[4], VLength, SizeOf(VLength));
  if VLength > FMaxFrame then
    raise ProtocolError(Format('frame of %u bytes is over max_frame %u', [VLength, FMaxFrame]));
  SetLength(pFrame.Payload, VLength);
  if (VLength > 0) and (ReadFull(pFrame.Payload[0], VLength) < Integer(VLength)) then
    raise ProtocolError('stream ended inside a frame payload');
  Result := True;
end;

constructor TPipeModFrameWriter.Create(const pStream: TStream; pMaxFrame: Cardinal);
begin
  inherited Create;
  FStream := pStream;
  FMaxFrame := pMaxFrame;
  FLock := TCriticalSection.Create;
end;

destructor TPipeModFrameWriter.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TPipeModFrameWriter.WriteFrame(pKind: Byte; const pPayload: TBytes);
var
  VFrame: TPmOut;
begin
  if Cardinal(Length(pPayload)) > FMaxFrame then
    raise ProtocolError(Format('frame of %d bytes is over max_frame %u', [Length(pPayload), FMaxFrame]));
  VFrame := Default(TPmOut);
  VFrame.Need(PM_FRAME_HEADER + Length(pPayload));
  VFrame.U8(MAGIC_0);
  VFrame.U8(MAGIC_1);
  VFrame.U8(pKind);
  VFrame.U8(0);
  VFrame.U32(Length(pPayload));
  VFrame.Bytes(pPayload);
  FLock.Enter;
  try
    FStream.WriteBuffer(VFrame.Data[0], VFrame.Len);
  finally
    FLock.Leave;
  end;
end;

procedure TPipeModFrameWriter.WriteControl(const pMsg: TJSONObject);
begin
  WriteFrame(PM_FRAME_CONTROL, PmJsonBytes(pMsg));
end;

{ ---- chain ---- }

constructor TPipeModChain.Create(const pTable: string);
var
  VSeed: THashSHA2;
begin
  inherited Create;
  VSeed := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  VSeed.Update(TEncoding.UTF8.GetBytes(PM_PROTOCOL_NAME + pTable));
  FValue := VSeed.HashAsBytes;
end;

class function TPipeModChain.FromHex(const pHex: string): TPipeModChain;
var
  VBytes: TBytes;
  VHi, VLo: Integer;
begin
  if Length(pHex) <> SHA256_BYTES * 2 then
    raise ProtocolError('a chain is 64 hex digits');
  SetLength(VBytes, SHA256_BYTES);
  for var i := 0 to SHA256_BYTES - 1 do
  begin
    VHi := Pos(LowerCase(pHex[i * 2 + 1]), HEX_DIGITS) - 1;
    VLo := Pos(LowerCase(pHex[i * 2 + 2]), HEX_DIGITS) - 1;
    if (VHi < 0) or (VLo < 0) then
      raise ProtocolError('a chain is 64 hex digits');
    VBytes[i] := VHi * 16 + VLo;
  end;
  Result := TPipeModChain.Create('');
  Result.FValue := VBytes;
end;

procedure TPipeModChain.AddRows(const pPayload: TBytes);
begin
  FInner := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  FInBatch := True;
  if Length(pPayload) > SizeOf(Cardinal) then
    FInner.Update(pPayload[SizeOf(Cardinal)], Length(pPayload) - SizeOf(Cardinal));
end;

procedure TPipeModChain.AddBlob(const pPayload: TBytes);
begin
  if not FInBatch then
    raise ProtocolError('blob chunk before its row batch');
  if Length(pPayload) > 0 then
    FInner.Update(pPayload[0], Length(pPayload));
end;

procedure TPipeModChain.EndBatch;
var
  VOuter: THashSHA2;
begin
  if not FInBatch then
    raise ProtocolError('chain: EndBatch without AddRows');
  VOuter := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  VOuter.Update(FValue);
  VOuter.Update(FInner.HashAsBytes);
  FValue := VOuter.HashAsBytes;
  FInBatch := False;
  Inc(FBatches);
end;

function TPipeModChain.Hex: string;
begin
  Result := '';
  for var VByte in FValue do
    Result := Result + HEX_DIGITS[VByte div 16 + 1] + HEX_DIGITS[VByte mod 16 + 1];
end;

{ ---- batch writer ---- }

constructor TPipeModBatchWriter.Create(const pColumns: TArray<TPipeModColumn>; pInlineBlob: Integer);
begin
  inherited Create;
  FColumns := pColumns;
  FInlineBlob := pInlineBlob;
  Start(0);
end;

procedure TPipeModBatchWriter.Start(pBatch: Cardinal);
var
  VOut: TPmOut;
begin
  FBatch := pBatch;
  FRows := 0;
  FBlobs := nil;
  FRowHadRef := False;
  VOut := Default(TPmOut);
  VOut.U32(pBatch);
  VOut.U32(0); { row count, patched by Payload }
  FData := VOut.Data;
  FSize := VOut.Len;
end;

function InternalError(const pMsg: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(E_INTERNAL, pMsg);
end;

procedure CheckRange(const pColumn: TPipeModColumn; pValue, pLow, pHigh: Int64);
begin
  if (pValue < pLow) or (pValue > pHigh) then
    raise InternalError(Format('column %s: %d is out of the %s range', [PmAscii(pColumn.Name), pValue,
      PmWireName(pColumn.Wire)]));
end;

procedure WriteZone(var pOut: TPmOut; const pZone: string);
var
  VZone: TBytes;
begin
  VZone := TEncoding.ASCII.GetBytes(pZone);
  if Length(VZone) > MAX_U16 then
    SetLength(VZone, MAX_U16);
  pOut.U16(Length(VZone));
  pOut.Bytes(VZone);
end;

function TPipeModBatchWriter.AddRow(const pRow: TPipeModRow; pMaxPayload: Integer): Boolean;
var
  VOut: TPmOut;
  VBitmap, VCol: Integer;
  VRefs: TArray<TPipeModBlobOut>;
  VBits: TBytes;
  VBytes: TBytes;
  VValue: TPipeModValue;
  VRef: TPipeModBlobOut;
  VSmall: Smallint;
  VInt: Integer;
  VSingle: Single;
  VDouble: Double;
  VPrefix: TBytes;
  VRead: Integer;
begin
  if Length(pRow) <> Length(FColumns) then
    raise InternalError(Format('row has %d values, the batch %d columns', [Length(pRow), Length(FColumns)]));
  VOut := Default(TPmOut);
  VRefs := nil;
  VBitmap := (Length(FColumns) + BITS_PER_BYTE - 1) div BITS_PER_BYTE;
  SetLength(VBits, VBitmap);
  for VCol := 0 to High(FColumns) do
    if pRow[VCol].IsNull then
      VBits[VCol div BITS_PER_BYTE] := VBits[VCol div BITS_PER_BYTE] or (1 shl (VCol mod BITS_PER_BYTE));
  VOut.Bytes(VBits);
  for VCol := 0 to High(FColumns) do
  begin
    VValue := pRow[VCol];
    if VValue.IsNull then
      Continue;
    case FColumns[VCol].Wire of
      pwUnsupported:
        raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('column %s has no wire type',
          [PmAscii(FColumns[VCol].Name)])).At('', FColumns[VCol].Name, FBatch, -1);
      pwBool:
        VOut.U8(Ord(VValue.AsInt <> 0));
      pwI16:
        begin
          CheckRange(FColumns[VCol], VValue.AsInt, Low(Smallint), High(Smallint));
          VSmall := VValue.AsInt;
          VOut.Raw(VSmall, SizeOf(VSmall));
        end;
      pwI32:
        begin
          CheckRange(FColumns[VCol], VValue.AsInt, Low(Integer), High(Integer));
          VInt := VValue.AsInt;
          VOut.Raw(VInt, SizeOf(VInt));
        end;
      pwI64:
        VOut.I64(VValue.AsInt);
      pwF32:
        begin
          VSingle := VValue.AsFloat;
          VOut.Raw(VSingle, SizeOf(VSingle));
        end;
      pwF64:
        begin
          VDouble := VValue.AsFloat;
          VOut.Raw(VDouble, SizeOf(VDouble));
        end;
      pwDec:
        begin
          for var VChar in VValue.AsText do
            if not CharInSet(VChar, ['0'..'9', '-', '+', '.', 'E', 'e']) then
              raise InternalError(Format('column %s: "%s" is not a decimal text', [PmAscii(FColumns[VCol].Name),
                PmAscii(VValue.AsText)]));
          if (VValue.AsText = '') or (Length(VValue.AsText) > MAX_U16) then
            raise InternalError(Format('column %s: a decimal text of %d characters', [PmAscii(FColumns[VCol].Name),
              Length(VValue.AsText)]));
          VBytes := TEncoding.ASCII.GetBytes(VValue.AsText);
          VOut.U16(Length(VBytes));
          VOut.Bytes(VBytes);
        end;
      pwDate:
        VOut.Raw(VValue.Days, SizeOf(VValue.Days));
      pwTime:
        VOut.U32(VValue.TimeUnits);
      pwTs:
        begin
          VOut.Raw(VValue.Days, SizeOf(VValue.Days));
          VOut.U32(VValue.TimeUnits);
        end;
      pwTsTz:
        begin
          VOut.Raw(VValue.Days, SizeOf(VValue.Days));
          VOut.U32(VValue.TimeUnits);
          WriteZone(VOut, VValue.Zone);
        end;
      pwTimeTz:
        begin
          VOut.U32(VValue.TimeUnits);
          WriteZone(VOut, VValue.Zone);
        end;
      pwText:
        begin
          if not PmIsWellFormedUtf16(VValue.AsText) then
            raise EPipeModError.CreateCode(E_TEXT_ENCODING, Format('column %s: text with a lone surrogate',
              [PmAscii(FColumns[VCol].Name)])).At('', FColumns[VCol].Name, FBatch, -1);
          VBytes := TEncoding.UTF8.GetBytes(VValue.AsText);
          VOut.U32(Length(VBytes));
          VOut.Bytes(VBytes);
        end;
      pwBytes:
        begin
          VOut.U32(Length(VValue.AsBytes));
          VOut.Bytes(VValue.AsBytes);
        end;
      pwBlob, pwMemo:
        begin
          VRef := Default(TPipeModBlobOut);
          if VValue.Blob <> nil then
          begin
            if (VValue.Blob.Size >= 0) and (VValue.Blob.Size <= FInlineBlob) then
              VBytes := PmBlobBytes(VValue.Blob)
            else if VValue.Blob.Size > FInlineBlob then
            begin
              VBytes := nil;
              VRef.Blob := VValue.Blob;
              VRef.Length := VValue.Blob.Size;
            end
            else
            begin { unknown size: read one byte more than inline to decide }
              SetLength(VPrefix, FInlineBlob + 1);
              VRead := 0;
              while VRead < Length(VPrefix) do
              begin
                var VGot := VValue.Blob.Read(VPrefix[VRead], Length(VPrefix) - VRead);
                if VGot <= 0 then
                  Break;
                Inc(VRead, VGot);
              end;
              SetLength(VPrefix, VRead);
              if VRead <= FInlineBlob then
              begin
                VBytes := VPrefix;
                pRow[VCol] := TPipeModValue.OfBytes(VPrefix); { the stream is consumed: a retry re-adds the bytes }
              end
              else
              begin
                VBytes := nil;
                VRef.Blob := TPmPrefixBlob.Create(VPrefix, VValue.Blob);
                VRef.Length := -1;
                pRow[VCol].Blob := VRef.Blob; { a retry reads the prefix again }
              end;
            end;
          end
          else if (FColumns[VCol].Wire = pwMemo) and (VValue.AsBytes = nil) then
          begin
            if not PmIsWellFormedUtf16(VValue.AsText) then
              raise EPipeModError.CreateCode(E_TEXT_ENCODING, Format('column %s: memo with a lone surrogate',
                [PmAscii(FColumns[VCol].Name)])).At('', FColumns[VCol].Name, FBatch, -1);
            VBytes := TEncoding.UTF8.GetBytes(VValue.AsText);
          end
          else
            VBytes := VValue.AsBytes;
          if (VRef.Blob = nil) and (Length(VBytes) > FInlineBlob) then
          begin
            VRef.Data := VBytes;
            VRef.Length := Length(VBytes);
          end;
          if (VRef.Blob = nil) and (VRef.Data = nil) then
          begin
            VOut.U8(FORM_INLINE);
            VOut.U32(Length(VBytes));
            VOut.Bytes(VBytes);
          end
          else
          begin
            VRef.Id := Length(FBlobs) + Length(VRefs);
            VOut.U8(FORM_REFERENCE);
            VOut.U32(VRef.Id);
            VOut.I64(VRef.Length);
            VRefs := VRefs + [VRef];
          end;
        end;
    end;
  end;
  if FSize + VOut.Len > pMaxPayload then
  begin
    if FRows = 0 then
      raise EPipeModError.CreateCode(E_BLOB_TOO_LARGE, Format('a row encodes to %d bytes, more than max_frame %d',
        [VOut.Len, pMaxPayload])).At('', '', FBatch, -1);
    Exit(False);
  end;
  if FSize + VOut.Len > Length(FData) then
    SetLength(FData, Max(FSize + VOut.Len, Length(FData) * 2));
  if VOut.Len > 0 then
    Move(VOut.Data[0], FData[FSize], VOut.Len);
  Inc(FSize, VOut.Len);
  Inc(FRows);
  FBlobs := FBlobs + VRefs;
  FRowHadRef := Length(VRefs) > 0;
  Result := True;
end;

function TPipeModBatchWriter.Payload: TBytes;
begin
  Result := Copy(FData, 0, FSize);
  Move(FRows, Result[SizeOf(Cardinal)], SizeOf(FRows));
end;

{ ---- blob chunks and sending ---- }

function PmEncodeBlobChunk(pBatch, pBlobId: Cardinal; pLast: Boolean; const pData: TBytes; pOffset,
  pCount: Integer): TBytes;
var
  VOut: TPmOut;
begin
  VOut := Default(TPmOut);
  VOut.Need(PM_BLOB_HEADER + pCount);
  VOut.U32(pBatch);
  VOut.U32(pBlobId);
  VOut.U8(Ord(pLast));
  if pCount > 0 then
    VOut.Raw(pData[pOffset], pCount);
  Result := Copy(VOut.Data, 0, VOut.Len);
end;

procedure SendChunk(const pWriter: TPipeModFrameWriter; const pChain: TPipeModChain; const pPayload: TBytes);
begin
  pChain.AddBlob(pPayload);
  if pWriter <> nil then
    pWriter.WriteFrame(PM_FRAME_BLOB, pPayload);
end;

procedure SendBlob(const pWriter: TPipeModFrameWriter; pBatch: Cardinal; const pBlob: TPipeModBlobOut;
  const pChain: TPipeModChain);
var
  VCur, VNext: TBytes;
  VCurLen, VNextLen: Integer;
  VSent: Int64;
  VSource: IPipeModBlob;

  function Fill(var pBuffer: TBytes): Integer;
  begin
    Result := 0;
    while Result < PM_BLOB_CHUNK do
    begin
      var VGot := VSource.Read(pBuffer[Result], PM_BLOB_CHUNK - Result);
      if VGot <= 0 then
        Break;
      Inc(Result, VGot);
    end;
  end;

begin
  VSource := if pBlob.Blob <> nil then pBlob.Blob else PmBlobOfBytes(pBlob.Data);
  SetLength(VCur, PM_BLOB_CHUNK);
  SetLength(VNext, PM_BLOB_CHUNK);
  VSent := 0;
  VCurLen := Fill(VCur);
  repeat
    VNextLen := if VCurLen < PM_BLOB_CHUNK then 0 else Fill(VNext);
    SendChunk(pWriter, pChain, PmEncodeBlobChunk(pBatch, pBlob.Id, VNextLen = 0, VCur, 0, VCurLen));
    Inc(VSent, VCurLen);
    if VNextLen > 0 then
    begin
      var VSwap := VCur;
      VCur := VNext;
      VNext := VSwap;
    end;
    VCurLen := VNextLen;
  until VCurLen = 0;
  if (pBlob.Length >= 0) and (VSent <> pBlob.Length) then
    raise ProtocolError(Format('blob %u announced %d bytes and delivered %d', [pBlob.Id, pBlob.Length, VSent]));
end;

procedure PmSendBatch(const pWriter: TPipeModFrameWriter; const pBatch: TPipeModBatchWriter;
  const pChain: TPipeModChain);
var
  VPayload: TBytes;
begin
  VPayload := pBatch.Payload;
  pChain.AddRows(VPayload);
  if pWriter <> nil then
    pWriter.WriteFrame(PM_FRAME_ROWS, VPayload);
  for var VBlob in pBatch.Blobs do
    SendBlob(pWriter, pBatch.Batch, VBlob, pChain);
  pChain.EndBatch;
end;

{ ---- batch reader ---- }

constructor TPipeModBatchReader.Create(const pColumns: TArray<TPipeModColumn>; pMaxBlob: Int64);
begin
  inherited Create;
  FColumns := pColumns;
  FMaxBlob := pMaxBlob;
  FBuffer := TBytesStream.Create;
end;

destructor TPipeModBatchReader.Destroy;
begin
  FBuffer.Free;
  inherited;
end;

procedure TPipeModBatchReader.Decode(const pPayload: TBytes);
var
  VIn: TPmIn;
  VCount: Cardinal;
  VBitmap: Integer;
  VBits: TBytes;
  VRow: TPipeModRow;
  VValue: TPipeModValue;
  VLen: Cardinal;
  VSmall: Smallint;
  VInt: Integer;
  VSingle: Single;
  VDouble: Double;
  VRef: TPipeModBlobRef;
  VText: string;
begin
  FRows := nil;
  FRefs := nil;
  FNext := 0;
  FBuffer.Clear;
  VIn := Default(TPmIn);
  VIn.Data := pPayload;
  FBatch := VIn.U32;
  VCount := VIn.U32;
  if VCount = 0 then
    raise ProtocolError('row batch with 0 rows');
  VBitmap := (Length(FColumns) + BITS_PER_BYTE - 1) div BITS_PER_BYTE;
  SetLength(FRows, VCount);
  for var VRowNo := 0 to Integer(VCount) - 1 do
  begin
    VBits := VIn.Slice(VBitmap);
    SetLength(VRow, Length(FColumns));
    for var VCol := 0 to High(FColumns) do
    begin
      VValue := Default(TPipeModValue);
      if (VBits[VCol div BITS_PER_BYTE] and (1 shl (VCol mod BITS_PER_BYTE))) <> 0 then
      begin
        VRow[VCol] := TPipeModValue.Null;
        Continue;
      end;
      case FColumns[VCol].Wire of
        pwUnsupported:
          raise ProtocolError(Format('column %s has no wire type', [PmAscii(FColumns[VCol].Name)]));
        pwBool:
          VValue.AsInt := Ord(VIn.U8 <> 0);
        pwI16:
          begin
            VIn.Take(VSmall, SizeOf(VSmall));
            VValue.AsInt := VSmall;
          end;
        pwI32:
          begin
            VIn.Take(VInt, SizeOf(VInt));
            VValue.AsInt := VInt;
          end;
        pwI64:
          VValue.AsInt := VIn.I64;
        pwF32:
          begin
            VIn.Take(VSingle, SizeOf(VSingle));
            VValue.AsFloat := VSingle;
          end;
        pwF64:
          begin
            VIn.Take(VDouble, SizeOf(VDouble));
            VValue.AsFloat := VDouble;
          end;
        pwDec:
          VValue.AsText := TEncoding.ASCII.GetString(VIn.Slice(VIn.U16));
        pwDate:
          VIn.Take(VValue.Days, SizeOf(VValue.Days));
        pwTime:
          VValue.TimeUnits := VIn.U32;
        pwTs:
          begin
            VIn.Take(VValue.Days, SizeOf(VValue.Days));
            VValue.TimeUnits := VIn.U32;
          end;
        pwTsTz:
          begin
            VIn.Take(VValue.Days, SizeOf(VValue.Days));
            VValue.TimeUnits := VIn.U32;
            VValue.Zone := TEncoding.ASCII.GetString(VIn.Slice(VIn.U16));
          end;
        pwTimeTz:
          begin
            VValue.TimeUnits := VIn.U32;
            VValue.Zone := TEncoding.ASCII.GetString(VIn.Slice(VIn.U16));
          end;
        pwText:
          begin
            VLen := VIn.U32;
            if VLen > Cardinal(Length(pPayload) - VIn.Pos) then
              raise ProtocolError('row batch truncated');
            if not PmTryUtf8Decode(pPayload, VIn.Pos, VLen, VText) then
              raise EPipeModError.CreateCode(E_TEXT_ENCODING, Format('column %s: text is not UTF-8',
                [PmAscii(FColumns[VCol].Name)])).At('', FColumns[VCol].Name, FBatch, VRowNo);
            VValue.AsText := VText;
            Inc(VIn.Pos, VLen);
          end;
        pwBytes:
          VValue.AsBytes := VIn.Slice(VIn.U32);
        pwBlob, pwMemo:
          case VIn.U8 of
            FORM_INLINE:
              VValue.AsBytes := VIn.Slice(VIn.U32);
            FORM_REFERENCE:
              begin
                VRef.Row := VRowNo;
                VRef.Column := VCol;
                VRef.Id := VIn.U32;
                VRef.Length := VIn.I64;
                if VRef.Id <> Cardinal(Length(FRefs)) then
                  raise ProtocolError(Format('blob id %u out of order (expected %d)', [VRef.Id, Length(FRefs)]));
                if (FMaxBlob > 0) and (VRef.Length > FMaxBlob) then
                  raise EPipeModError.CreateCode(E_BLOB_TOO_LARGE, Format('blob of %d bytes is over the limit %d',
                    [VRef.Length, FMaxBlob])).At('', FColumns[VCol].Name, FBatch, VRowNo);
                FRefs := FRefs + [VRef];
              end;
          else
            raise ProtocolError('unknown blob form');
          end;
      end;
      VRow[VCol] := VValue;
    end;
    FRows[VRowNo] := VRow;
    VRow := nil;
  end;
  if VIn.Pos <> Length(pPayload) then
    raise ProtocolError(Format('row batch has %d trailing bytes', [Length(pPayload) - VIn.Pos]));
end;

procedure TPipeModBatchReader.AddChunk(const pPayload: TBytes);
var
  VIn: TPmIn;
  VBatch, VId: Cardinal;
  VLast: Boolean;
  VRef: TPipeModBlobRef;
begin
  if not NeedsBlobs then
    raise ProtocolError('blob chunk with no blob pending');
  VIn := Default(TPmIn);
  VIn.Data := pPayload;
  VBatch := VIn.U32;
  VId := VIn.U32;
  VLast := VIn.U8 <> 0;
  VRef := FRefs[FNext];
  if (VBatch <> FBatch) or (VId <> VRef.Id) then
    raise ProtocolError(Format('blob chunk %u/%u, expected %u/%u', [VBatch, VId, FBatch, VRef.Id]));
  if Length(pPayload) > PM_BLOB_HEADER then
    FBuffer.WriteBuffer(pPayload[PM_BLOB_HEADER], Length(pPayload) - PM_BLOB_HEADER);
  if (FMaxBlob > 0) and (FBuffer.Size > FMaxBlob) then
    raise EPipeModError.CreateCode(E_BLOB_TOO_LARGE, Format('blob over the limit %d', [FMaxBlob])).At('',
      FColumns[VRef.Column].Name, FBatch, VRef.Row);
  if not VLast then
    Exit;
  if (VRef.Length >= 0) and (FBuffer.Size <> VRef.Length) then
    raise ProtocolError(Format('blob %u announced %d bytes and delivered %d', [VId, VRef.Length, FBuffer.Size]));
  FRows[VRef.Row][VRef.Column].AsBytes := Copy(FBuffer.Bytes, 0, FBuffer.Size);
  FBuffer.Clear;
  Inc(FNext);
end;

function TPipeModBatchReader.NeedsBlobs: Boolean;
begin
  Result := FNext < Length(FRefs);
end;

end.
