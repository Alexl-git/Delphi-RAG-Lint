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
  * A row that alone encodes to more than max_frame is E_BLOB_TOO_LARGE.
  * A B payload, header included, is at most PM_BLOB_CHUNK (1 MiB): the blob bytes of one B frame are
    PM_BLOB_CHUNK_DATA, whatever max_frame was negotiated (it is at least 1 MiB), so the cut is the same everywhere
    (lane PIPEMOD-CONF, found by conformance C-FRAME.max-frame-honoured). }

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
  /// <summary>Blob bytes in one B frame: PM_BLOB_CHUNK minus the B header, so every B payload fits the smallest
  /// max_frame a hello may negotiate (1 MiB, 3.2). A constant, not the negotiated size: chunk boundaries are part of the
  /// chain (3.4), so a read, a checksum and a host encoder must cut every blob the same way.</summary>
  PM_BLOB_CHUNK_DATA = PM_BLOB_CHUNK - PM_BLOB_HEADER;

type
  /// <summary>A BLOB / memo value delivered in pieces (3.4 "blobs as streams").</summary>
  /// <remarks>
  /// Reference counted; a reader handed out by a driver's ReadRow must stay valid until the next ReadRow /
  /// EndRead of that driver.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.CsvText.pas), declaration (DRagLint.PipeMod.Wire.pas), DRagLint.PipeMod.Wire.PmBlobOfBytes (DRagLint.PipeMod.Wire.pas), DRagLint.PipeMod.Wire.PmBlobOfStream (DRagLint.PipeMod.Wire.pas), DRagLint.PipeMod.Wire.TPmPrefixBlob.Create (DRagLint.PipeMod.Wire.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.PipeMod.CsvText, DRagLint.PipeMod.Wire</para>
  /// <para>Implemented by: TPmBytesBlob, TPmCsvBase64Blob, TPmPrefixBlob, TPmStreamBlob</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
  /// <remarks>
  /// Which fields are meaningful depends on the wire type: bool / i16 / i32 / i64 use AsInt; f32 / f64 use
  /// AsFloat; dec and text use AsText; date uses Days; time uses TimeUnits; ts uses Days + TimeUnits; tstz / timetz add
  /// Zone; bytes uses AsBytes; blob / memo use AsBytes (whole value) or Blob (a stream); a memo may instead carry AsText
  /// when AsBytes and Blob are both empty. A zero-length blob is a VALUE, never NULL.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.RegenBuild.RoundTripFloat (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.PipeMod.CsvText.PmValueOfCsv (DRagLint.PipeMod.CsvText.pas), DRagLint.PipeMod.RegenAdapter.PmValueOfVariant (DRagLint.PipeMod.RegenAdapter.pas), DRagLint.PipeMod.Wire.ResolveBlobStream (DRagLint.PipeMod.Wire.pas), DRagLint.PipeMod.Wire.TPipeModBatchReader.Decode (DRagLint.PipeMod.Wire.pas) (+18 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.PipeMod.CsvText, DRagLint.PipeMod.RegenAdapter, DRagLint.PipeMod.Wire</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
  /// <remarks>
  /// Not thread-safe; one reader thread per stream. Does not own the stream.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.Client.pas) ?, declaration (DRagLint.PipeMod.ModuleMain.pas) ?, DRagLint.PipeMod.Client.TPmModuleProcess.Start (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.ModuleMain.TPmSession.Create (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.RegenAdapter.TPipeLink.StartReading (DRagLint.PipeMod.RegenAdapter.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.PipeMod.Client, DRagLint.PipeMod.ModuleMain, DRagLint.PipeMod.RegenAdapter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
  /// <remarks>
  /// Thread-safe (one lock per writer). Does not own the stream.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.ModuleMain.pas) ?, declaration (DRagLint.PipeMod.Wire.pas) ?, DRagLint.PipeMod.Client.TPmModuleProcess.Start (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.ModuleMain.TPmSession.Create (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.RegenAdapter.TPipeLink.StartReading (DRagLint.PipeMod.RegenAdapter.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.PipeMod.Client, DRagLint.PipeMod.ModuleMain, DRagLint.PipeMod.RegenAdapter, DRagLint.PipeMod.Wire</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
  /// <remarks>
  /// Usage per batch: AddRows (the R payload), AddBlob for each B payload in order, EndBatch.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.PipeMod.Job.TPmExportJob.CopyTable (DRagLint.PipeMod.Job.pas), DRagLint.PipeMod.ModuleMain.CliImport (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.ExportTable (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.TPmSession.HandleRead (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.TPmSession.HandleWriteBegin (DRagLint.PipeMod.ModuleMain.pas) (+10 more)</para>
  /// <para>Used in units: DRagLint.PipeMod.Job, DRagLint.PipeMod.ModuleMain, DRagLint.PipeMod.RegenAdapter, DRagLint.PipeMod.Wire</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
  /// <remarks>
  /// Not thread-safe. Start, AddRow until it returns False or the caller closes the batch, Payload, Blobs.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.Wire.pas) ?, DRagLint.PipeMod.ModuleMain.CliImport (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.ExportTable (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.TPmSession.HandleRead (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.RegenAdapter.TPipeModRowSink.BeginTable (DRagLint.PipeMod.RegenAdapter.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.PipeMod.ModuleMain, DRagLint.PipeMod.RegenAdapter, DRagLint.PipeMod.Wire</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPipeModBatchWriter = class
  private
    FColumns: TArray<TPipeModColumn>;
    FInlineBlob: Integer;
    FData: TBytes;
    FSize: Integer;
    FRowCount: Cardinal;
    FBatch: Cardinal;
    FBlobs: TArray<TPipeModBlobOut>;
    FLastRowHadBlobRef: Boolean;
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
    property RowCount: Cardinal read FRowCount;
    /// <summary>Encoded size of the payload so far.</summary>
    property Size: Integer read FSize;
    /// <summary>The batch number.</summary>
    property Batch: Cardinal read FBatch;
    /// <summary>Blobs sent by reference, in blob-id order.</summary>
    property Blobs: TArray<TPipeModBlobOut> read FBlobs;
    /// <summary>True when the LAST row added sent a blob by reference (the batch closes after it).</summary>
    property LastRowHadBlobRef: Boolean read FLastRowHadBlobRef;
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
  /// <remarks>
  /// Not thread-safe. Decode, then AddChunk for each B frame while NeedsBlobs; then Rows is complete. A
  /// referenced blob is delivered in AsBytes (held whole: limit G3 of the spec).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.ModuleMain.pas) ?, declaration (DRagLint.PipeMod.RegenAdapter.pas) ?, DRagLint.PipeMod.ModuleMain.TPmSession.HandleWriteBegin (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.RegenAdapter.TPipeModRowSource.StartRead (DRagLint.PipeMod.RegenAdapter.pas)</para>
  /// <para>Used in units: DRagLint.PipeMod.ModuleMain, DRagLint.PipeMod.RegenAdapter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
function PmTimeUnitsOf(const pValue: TDateTime): Cardinal;  // dl:ok unused-public-symbol@79e1 -- used by the stand-alone test program of this unit, which no index of the engine holds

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
function PmBlobOfStream(const pStream: TStream; pOwns: Boolean; pSize: Int64 = -1): IPipeModBlob;  // dl:ok unused-public-symbol@28cb -- used by the stand-alone test program of this unit, which no index of the engine holds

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

/// <summary>Where the complete UTF-8 sequences of a block end (a streaming decoder keeps the rest for the next block).</summary>
/// <param name="pData">The bytes.</param>
/// <param name="pStart">First byte of the block.</param>
/// <param name="pEnd">One past the last byte of the block.</param>
/// <returns>pEnd, or the start of a trailing sequence whose continuation bytes have not arrived yet.</returns>
function PmUtf8CompleteEnd(const pData: TBytes; pStart, pEnd: Integer): Integer;

implementation

uses
  System.Math;

const
  MAGIC_0 = $44; { 'D' }
  MAGIC_1 = $4C; { 'L' }
  SHA256_BYTES = 32;
  HEX_PER_BYTE = 2;
  BITS_PER_BYTE = 8;
  MAX_U16 = 65535;
  FORM_INLINE = 0;
  FORM_REFERENCE = 1;
  GROW_MIN = 256;
  MS_PER_DAY = 86_400_000;
  UNITS_PER_MS = 10;
  UNITS_PER_DAY = Int64(MS_PER_DAY) * UNITS_PER_MS;
  UTF8_CONT_MASK = $C0;
  UTF8_CONT_MARK = $80;
  UTF8_PAYLOAD_MASK = $3F;
  UTF8_BITS_PER_CONT = 6;
  UTF8_MAX_CONT = 3;
  UTF8_MAX_CODE = $10FFFF;
  SURROGATE_FIRST = $D800;
  HIGH_SURROGATE_LAST = $DBFF;
  LOW_SURROGATE_FIRST = $DC00;
  SURROGATE_LAST = $DFFF;

type
  TUtf8Lead = record
    Mask: Byte;
    Mark: Byte;
    Payload: Byte;
    MinCode: Cardinal;
  end;

const
  { lead byte of a sequence with 1 / 2 / 3 continuation bytes; MinCode rules out overlong forms }
  UTF8_LEADS: array[1..UTF8_MAX_CONT] of TUtf8Lead = (
    (Mask: $E0; Mark: $C0; Payload: $1F; MinCode: $80),
    (Mask: $F0; Mark: $E0; Payload: $0F; MinCode: $800),
    (Mask: $F8; Mark: $F0; Payload: $07; MinCode: $10000));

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
    procedure Bytes32(const pValue: TBytes);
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

procedure TPmOut.Bytes32(const pValue: TBytes);
begin
  U32(Length(pValue));
  Bytes(pValue);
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
  { TDateTime before 1899-12-30: the fraction counts away from zero }
  Result := if VDate >= 0 then VDate + pUnits / UNITS_PER_DAY else VDate - pUnits / UNITS_PER_DAY;
end;

{ ---- UTF-8 / UTF-16 ---- }

function IsHighSurrogate(pChar: Char): Boolean;
begin
  Result := InRange(Ord(pChar), SURROGATE_FIRST, HIGH_SURROGATE_LAST);
end;

function IsLowSurrogate(pChar: Char): Boolean;
begin
  Result := InRange(Ord(pChar), LOW_SURROGATE_FIRST, SURROGATE_LAST);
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

{ Continuation bytes that follow a lead byte: 0 for ASCII, -1 for a byte that cannot start a sequence. }
function Utf8Continuations(pLead: Byte): Integer;
begin
  if pLead < UTF8_CONT_MARK then
    Exit(0);
  for var VNeed := Low(UTF8_LEADS) to High(UTF8_LEADS) do
    if (pLead and UTF8_LEADS[VNeed].Mask) = UTF8_LEADS[VNeed].Mark then
      Exit(VNeed);
  Result := -1;
end;

{ One multi-byte sequence at pAt (its lead byte has pNeed continuations, all inside pData): well-formed, not overlong,
  not a surrogate, at most U+10FFFF. }
function ValidSequence(const pData: TBytes; pAt, pNeed: Integer): Boolean;
var
  VCode: Cardinal;
  VByte: Byte;
begin
  if (pAt < 0) or (pAt + pNeed >= Length(pData)) then
    Exit(False);
  VCode := pData[pAt] and UTF8_LEADS[pNeed].Payload;
  for var k := 1 to pNeed do
  begin
    VByte := pData[pAt + k];
    if (VByte and UTF8_CONT_MASK) <> UTF8_CONT_MARK then
      Exit(False);
    VCode := (VCode shl UTF8_BITS_PER_CONT) or (VByte and UTF8_PAYLOAD_MASK);
  end;
  Result := InRange(VCode, UTF8_LEADS[pNeed].MinCode, UTF8_MAX_CODE) and not InRange(VCode, SURROGATE_FIRST, SURROGATE_LAST);
end;

function PmTryUtf8Decode(const pData: TBytes; pOffset, pCount: Integer; out pText: string): Boolean;
var
  i, VEnd, VNeed: Integer;
begin
  pText := '';
  Result := (pOffset >= 0) and (pCount >= 0) and (pOffset + pCount <= Length(pData));
  i := pOffset;
  VEnd := pOffset + pCount;
  while Result and (i >= 0) and (i < VEnd) and (i < Length(pData)) do
  begin
    VNeed := Utf8Continuations(pData[i]);
    Result := (VNeed >= 0) and (i + VNeed < VEnd) and ((VNeed = 0) or ValidSequence(pData, i, VNeed));
    Inc(i, VNeed + 1);
  end;
  if Result then
    pText := TEncoding.UTF8.GetString(pData, pOffset, pCount);
end;

function PmUtf8CompleteEnd(const pData: TBytes; pStart, pEnd: Integer): Integer;
var
  VLead, VNeed: Integer;
begin
  Result := pEnd;
  if (pStart < 0) or (pEnd > Length(pData)) or (pEnd <= pStart) then
    Exit;
  VLead := pEnd - 1;
  while (VLead > pStart) and ((pData[VLead] and UTF8_CONT_MASK) = UTF8_CONT_MARK) and (pEnd - VLead <= UTF8_MAX_CONT) do
    Dec(VLead);
  VNeed := Utf8Continuations(pData[VLead]);
  if (VNeed > 0) and (pEnd - VLead <= VNeed) then
    Result := VLead;
end;

{ ---- frames ---- }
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
  if pFrame.Kind not in [PM_FRAME_CONTROL, PM_FRAME_ROWS, PM_FRAME_BLOB] then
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
  VByte: Integer;
begin
  if Length(pHex) <> SHA256_BYTES * HEX_PER_BYTE then
    raise ProtocolError('a chain is 64 hex digits');
  SetLength(VBytes, SHA256_BYTES);
  for var i := 0 to SHA256_BYTES - 1 do
  begin
    VByte := StrToIntDef('$' + Copy(pHex, i * HEX_PER_BYTE + 1, HEX_PER_BYTE), -1);
    if (VByte < 0) or Copy(pHex, i * HEX_PER_BYTE + 1, HEX_PER_BYTE).Contains('-') then
      raise ProtocolError('a chain is 64 hex digits');
    VBytes[i] := VByte;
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
var
  VDigits: TArray<string>;
begin
  SetLength(VDigits, Length(FValue));
  for var i := 0 to High(FValue) do
    VDigits[i] := IntToHex(FValue[i], HEX_PER_BYTE);
  Result := LowerCase(string.Join('', VDigits));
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
  FRowCount := 0;
  FBlobs := nil;
  FLastRowHadBlobRef := False;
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
  if not InRange(pValue, pLow, pHigh) then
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

procedure WriteNullBitmap(var pOut: TPmOut; const pRow: TPipeModRow);
var
  VBits: TBytes;
begin
  SetLength(VBits, (Length(pRow) + BITS_PER_BYTE - 1) div BITS_PER_BYTE);
  for var VCol := 0 to High(pRow) do
    if pRow[VCol].IsNull then
      VBits[VCol div BITS_PER_BYTE] := VBits[VCol div BITS_PER_BYTE] or (1 shl (VCol mod BITS_PER_BYTE));
  pOut.Bytes(VBits);
end;

function TextBytes(const pColumn: TPipeModColumn; const pText: string; pBatch: Cardinal): TBytes;
begin
  if not PmIsWellFormedUtf16(pText) then
    raise EPipeModError.CreateCode(E_TEXT_ENCODING, Format('column %s: text with a lone surrogate',
      [PmAscii(pColumn.Name)])).At('', pColumn.Name, pBatch, -1);
  Result := TEncoding.UTF8.GetBytes(pText);
end;

procedure WriteDec(var pOut: TPmOut; const pColumn: TPipeModColumn; const pText: string);
var
  VBytes: TBytes;
begin
  for var VChar in pText do
    if not CharInSet(VChar, ['0'..'9', '-', '+', '.', 'E', 'e']) then
      raise InternalError(Format('column %s: "%s" is not a decimal text', [PmAscii(pColumn.Name), PmAscii(pText)]));
  if (pText = '') or (Length(pText) > MAX_U16) then
    raise InternalError(Format('column %s: a decimal text of %d characters', [PmAscii(pColumn.Name), Length(pText)]));
  VBytes := TEncoding.ASCII.GetBytes(pText);
  pOut.U16(Length(VBytes));
  pOut.Bytes(VBytes);
end;

{ Every wire type but blob / memo. }
procedure WriteScalar(var pOut: TPmOut; const pColumn: TPipeModColumn; const pValue: TPipeModValue; pBatch: Cardinal);
var
  VSmall: Smallint;
  VInt: Integer;
  VSingle: Single;
  VDouble: Double;
begin
  case pColumn.Wire of
    pwBool:
      pOut.U8(Ord(pValue.AsInt <> 0));
    pwI16:
      begin
        CheckRange(pColumn, pValue.AsInt, Low(Smallint), High(Smallint));
        VSmall := Smallint(pValue.AsInt);
        pOut.Raw(VSmall, SizeOf(VSmall));
      end;
    pwI32:
      begin
        CheckRange(pColumn, pValue.AsInt, Low(Integer), High(Integer));
        VInt := Integer(pValue.AsInt);
        pOut.Raw(VInt, SizeOf(VInt));
      end;
    pwI64:
      pOut.I64(pValue.AsInt);
    pwF32:
      begin
        VSingle := Single(pValue.AsFloat);
        pOut.Raw(VSingle, SizeOf(VSingle));
      end;
    pwF64:
      begin
        VDouble := pValue.AsFloat;
        pOut.Raw(VDouble, SizeOf(VDouble));
      end;
    pwDec:
      WriteDec(pOut, pColumn, pValue.AsText);
    pwDate:
      pOut.Raw(pValue.Days, SizeOf(pValue.Days));
    pwTime, pwTimeTz:
      pOut.U32(pValue.TimeUnits);
    pwTs, pwTsTz:
      begin
        pOut.Raw(pValue.Days, SizeOf(pValue.Days));
        pOut.U32(pValue.TimeUnits);
      end;
    pwText:
      pOut.Bytes32(TextBytes(pColumn, pValue.AsText, pBatch));
    pwBytes:
      pOut.Bytes32(pValue.AsBytes);
  else
    raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('column %s has no wire type',
      [PmAscii(pColumn.Name)])).At('', pColumn.Name, pBatch, -1);
  end;
  if pColumn.Wire in [pwTsTz, pwTimeTz] then
    WriteZone(pOut, pValue.Zone);
end;

{ A blob stream: known size -> inline or reference; unknown size -> read one byte more than inline to decide, and
  replace pValue by an equivalent value (the stream is consumed) so a refused row can be added again. }
procedure ResolveBlobStream(var pValue: TPipeModValue; pInlineBlob: Integer; out pBytes: TBytes;
  var pRef: TPipeModBlobOut);
var
  VPrefix: TBytes;
  VRead, VGot: Integer;
begin
  pBytes := nil;
  if InRange(pValue.Blob.Size, 0, pInlineBlob) then
    pBytes := PmBlobBytes(pValue.Blob)
  else if pValue.Blob.Size > pInlineBlob then
  begin
    pRef.Blob := pValue.Blob;
    pRef.Length := pValue.Blob.Size;
  end
  else
  begin
    SetLength(VPrefix, pInlineBlob + 1);
    VRead := 0;
    repeat
      VGot := pValue.Blob.Read(VPrefix[VRead], Length(VPrefix) - VRead);
      if VGot > 0 then
        Inc(VRead, VGot);
    until (VGot <= 0) or (VRead >= Length(VPrefix));
    SetLength(VPrefix, VRead);
    if VRead <= pInlineBlob then
    begin
      pBytes := VPrefix;
      pValue := TPipeModValue.OfBytes(VPrefix);
    end
    else
    begin
      pRef.Blob := TPmPrefixBlob.Create(VPrefix, pValue.Blob);
      pRef.Length := -1;
      pValue.Blob := pRef.Blob;
    end;
  end;
end;

{ A blob / memo value: inline when it fits, else a reference whose bytes follow in B frames (added to pRefs). }
procedure WriteBlob(var pOut: TPmOut; const pColumn: TPipeModColumn; var pValue: TPipeModValue; pInlineBlob: Integer;
  pFirstId, pBatch: Cardinal; var pRefs: TArray<TPipeModBlobOut>);
var
  VBytes: TBytes;
  VRef: TPipeModBlobOut;
begin
  VRef := Default(TPipeModBlobOut);
  if pValue.Blob <> nil then
    ResolveBlobStream(pValue, pInlineBlob, VBytes, VRef)
  else if (pColumn.Wire = pwMemo) and (pValue.AsBytes = nil) then
    VBytes := TextBytes(pColumn, pValue.AsText, pBatch)
  else
    VBytes := pValue.AsBytes;
  if (VRef.Blob = nil) and (Length(VBytes) > pInlineBlob) then
  begin
    VRef.Data := VBytes;
    VRef.Length := Length(VBytes);
  end;
  if (VRef.Blob = nil) and (VRef.Data = nil) then
  begin
    pOut.U8(FORM_INLINE);
    pOut.Bytes32(VBytes);
    Exit;
  end;
  VRef.Id := pFirstId + Cardinal(Length(pRefs));
  pOut.U8(FORM_REFERENCE);
  pOut.U32(VRef.Id);
  pOut.I64(VRef.Length);
  pRefs := pRefs + [VRef];
end;

function TPipeModBatchWriter.AddRow(const pRow: TPipeModRow; pMaxPayload: Integer): Boolean;
var
  VOut: TPmOut;
  VRefs: TArray<TPipeModBlobOut>;
  VValue: TPipeModValue;
begin
  if Length(pRow) <> Length(FColumns) then
    raise InternalError(Format('row has %d values, the batch %d columns', [Length(pRow), Length(FColumns)]));
  VOut := Default(TPmOut);
  VRefs := nil;
  WriteNullBitmap(VOut, pRow);
  for var VCol := 0 to High(FColumns) do
  begin
    if pRow[VCol].IsNull then
      Continue;
    if FColumns[VCol].Wire in [pwBlob, pwMemo] then
    begin
      VValue := pRow[VCol];
      WriteBlob(VOut, FColumns[VCol], VValue, FInlineBlob, Length(FBlobs), FBatch, VRefs);
      pRow[VCol] := VValue; { an unknown-size stream was consumed: keep its equivalent for a retry }
    end
    else
      WriteScalar(VOut, FColumns[VCol], pRow[VCol], FBatch);
  end;
  if FSize + VOut.Len > pMaxPayload then
  begin
    if FRowCount = 0 then
      raise EPipeModError.CreateCode(E_BLOB_TOO_LARGE, Format('a row encodes to %d bytes, more than max_frame %d',
        [VOut.Len, pMaxPayload])).At('', '', FBatch, -1);
    Exit(False);
  end;
  if FSize + VOut.Len > Length(FData) then
    SetLength(FData, Max(FSize + VOut.Len, Length(FData) * 2));
  if VOut.Len > 0 then
    Move(VOut.Data[0], FData[FSize], VOut.Len);
  Inc(FSize, VOut.Len);
  Inc(FRowCount);
  FBlobs := FBlobs + VRefs;
  FLastRowHadBlobRef := Length(VRefs) > 0;
  Result := True;
end;
function TPipeModBatchWriter.Payload: TBytes;
begin
  Result := Copy(FData, 0, FSize);
  Move(FRowCount, Result[SizeOf(Cardinal)], SizeOf(FRowCount));
end;

{ ---- blob chunks and sending ---- }

function PmEncodeBlobChunk(pBatch, pBlobId: Cardinal; pLast: Boolean; const pData: TBytes; pOffset,
  pCount: Integer): TBytes;
var
  VOut: TPmOut;
begin
  if (pOffset < 0) or (pCount < 0) or (pOffset + pCount > Length(pData)) then
    raise InternalError(Format('blob chunk %d..%d outside %d bytes', [pOffset, pOffset + pCount, Length(pData)]));
  VOut := Default(TPmOut);
  VOut.Need(PM_BLOB_HEADER + pCount);
  VOut.U32(pBatch);
  VOut.U32(pBlobId);
  VOut.U8(Ord(pLast));
  VOut.Bytes(Copy(pData, pOffset, pCount));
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
    while Result < PM_BLOB_CHUNK_DATA do
    begin
      var VGot := VSource.Read(pBuffer[Result], PM_BLOB_CHUNK_DATA - Result);
      if VGot <= 0 then
        Break;
      Inc(Result, VGot);
    end;
  end;

begin
  VSource := if pBlob.Blob <> nil then pBlob.Blob else PmBlobOfBytes(pBlob.Data);
  SetLength(VCur, PM_BLOB_CHUNK_DATA);
  SetLength(VNext, PM_BLOB_CHUNK_DATA);
  VSent := 0;
  VCurLen := Fill(VCur);
  repeat
    VNextLen := if VCurLen < PM_BLOB_CHUNK_DATA then 0 else Fill(VNext);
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
