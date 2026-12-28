unit DRagLint.PipeMod.CsvText;

{ drag-lint 1.67 lane PIPEMOD-CORE (SPEC-PIPEMOD section 8.3): the regeneration seed CSV dialect as a STREAMING reader
  and writer, plus the text form of every wire type. Used by the CSV module and by every module's standalone export /
  import. Pure; Win32 and Win64.

  Dialect (DRagLint.FieldRepo.RegenBuild.ParseSeedCsv / CsvField are the reference): UTF-8 (a BOM is skipped), ','
  separated, first row = header; a quoted field may hold the separator, "" and line breaks; an EMPTY UNQUOTED field is
  NULL, "" is the empty string; a CR outside quotes is ignored; a line holding one empty unquoted field is a blank line
  (skipped) unless the header has exactly one column. The writer quotes every non-NULL field and ends records with CRLF.

  Text forms: bool True / False; integers decimal; floats invariant, the shortest decimal that reads back to the same
  bits, else (the RTL parser is not correctly rounded) the lossless C99 hex form 0x1.<hex>p<exp>; NaN, Infinity, -Infinity; dec as its digits; date yyyy-mm-dd; time hh:nn:ss.zzz (a fourth fraction digit only when
  the value has 100-microsecond precision); ts = date + ' ' + time; tstz / timetz add ' ' + zone; bytes and blob
  'base64:' + base64; memo and text as text. }

interface

uses
  System.SysUtils,
  System.Classes,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire;

const
  /// <summary>Prefix of a bytes / blob field (8.3).</summary>
  PM_CSV_BASE64 = 'base64:';
  /// <summary>The default separator.</summary>
  PM_CSV_SEPARATOR = ',';

type
  /// <summary>One CSV field.</summary>
  TPipeModCsvField = record
    /// <summary>True for an empty unquoted field (SQL NULL).</summary>
    IsNull: Boolean;
    /// <summary>The text (quotes removed, "" undoubled).</summary>
    Text: string;
    /// <summary>A long base64 field of a field position the reader streams (TPipeModCsvReader.StreamBase64Fields): its
    /// decoded bytes, read back from the file when read; Text is then empty. nil for every other field.</summary>
    Blob: IPipeModBlob;
  end;

  /// <summary>Streaming CSV reader: one record in memory.</summary>
  /// <remarks>
  /// Not thread-safe. The header (when pHeader) is read by the constructor.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.PipeMod.ModuleMain.CliImport (DRagLint.PipeMod.ModuleMain.pas)</para>
  /// <para>Used in units: DRagLint.PipeMod.ModuleMain</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPipeModCsvReader = class
  private
    FStream: TStream;
    FOwns: Boolean;
    FSeparator: Char;
    FHeader: TArray<string>;
    FHasHeader: Boolean;
    FBytes: TBytes;
    FChars: string;
    FCharPos: Integer;
    FEof: Boolean;
    FRecords: Int64;
    FLine: Int64;
    FFirstChunk: Boolean;
    FBytePos: Int64;
    FFileName: string;
    FStreamFields: TArray<Boolean>;
    FStreamMin: Integer;
    function NextChar(out pChar: Char): Boolean;
    function PeekChar(out pChar: Char): Boolean;
    function FillChars: Boolean;
    function ReadRaw(out pFields: TArray<TPipeModCsvField>): Boolean;
  public
    /// <summary>Opens a reader and reads the header.</summary>
    /// <param name="pStream">The stream, at its start.</param>
    /// <param name="pOwns">True: the reader frees the stream.</param>
    /// <param name="pHeader">True: the first record is the header.</param>
    /// <param name="pSeparator">Field separator.</param>
    /// <exception cref="EPipeModError">E_TEXT_ENCODING when the header is not UTF-8.</exception>
    constructor Create(const pStream: TStream; pOwns: Boolean; pHeader: Boolean = True;
      pSeparator: Char = PM_CSV_SEPARATOR);
    /// <summary>Frees the stream when owned.</summary>
    destructor Destroy; override;
    /// <summary>Reads the next data record.</summary>
    /// <param name="pFields">The fields.</param>
    /// <returns>False at the end of the stream.</returns>
    /// <exception cref="EPipeModError">E_ROW when a record has another number of fields than the header or a quote is
    /// not closed; E_TEXT_ENCODING for bytes that are not UTF-8.</exception>
    function ReadRecord(out pFields: TArray<TPipeModCsvField>): Boolean;
    /// <summary>Streams the long base64 fields of the given field positions instead of holding their text: such a
    /// field comes back with Text empty and Blob set; the Blob re-reads and decodes the field's bytes from the file
    /// when it is read, so a blob of any size costs a few small buffers (SPEC-PIPEMOD C-MEM; v167 TAILS167B B2).
    /// </summary>
    /// <param name="pFields">0-based field positions (blob columns). Positions past the record are ignored.</param>
    /// <param name="pMinChars">A field streams once its base64 payload is longer than this many characters; a shorter
    /// one keeps its text, as does a field that does not start with 'base64:'.</param>
    /// <remarks>
    /// Only for a reader over a TFileStream (a second read handle reads the bytes back); for any other stream
    /// this is a no-op. The Blob decodes exactly what TBase64Encoding decodes from the field text (characters outside
    /// the base64 alphabet are skipped by both) and stays valid while the file is unchanged; when the file no longer
    /// holds what this reader saw, reading the Blob raises EPipeModError E_ROW.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: System.Math.Max/2, TFileStream</para>
    /// <para>Reads: FStream, FStreamFields   Writes: FStreamFields, FFileName, FStreamMin</para>
    /// <seealso cref="System.Math.Max"/>
    /// <seealso cref="DRagLint.PipeMod.CsvText.TPipeModCsvReader.Create"/>
    /// <seealso cref="DRagLint.PipeMod.CsvText.TPipeModCsvReader.Destroy"/>
    /// <seealso cref="DRagLint.PipeMod.CsvText.TPipeModCsvReader.FillChars"/>
    /// <seealso cref="DRagLint.PipeMod.CsvText.TPipeModCsvReader.NextChar"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure StreamBase64Fields(const pFields: TArray<Integer>; pMinChars: Integer);
    /// <summary>The header names (empty without a header).</summary>
    property Header: TArray<string> read FHeader;
    /// <summary>Data records read so far.</summary>
    property Records: Int64 read FRecords;
    /// <summary>Line number (1-based) where the next record starts.</summary>
    property Line: Int64 read FLine;
  end;

  /// <summary>Streaming CSV writer.</summary>
  /// <remarks>
  /// Not thread-safe. Buffers at most one record plus a small block; Flush writes it through.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.PipeMod.ModuleMain.ExportTable (DRagLint.PipeMod.ModuleMain.pas)</para>
  /// <para>Used in units: DRagLint.PipeMod.ModuleMain</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPipeModCsvWriter = class
  private
    FStream: TStream;
    FOwns: Boolean;
    FSeparator: Char;
    FBuffer: TStringBuilder;
  public
    /// <summary>Opens a writer.</summary>
    /// <param name="pStream">The stream.</param>
    /// <param name="pOwns">True: the writer frees the stream.</param>
    /// <param name="pSeparator">Field separator.</param>
    constructor Create(const pStream: TStream; pOwns: Boolean; pSeparator: Char = PM_CSV_SEPARATOR);
    /// <summary>Flushes and frees the stream when owned.</summary>
    destructor Destroy; override;
    /// <summary>Writes the header record.</summary>
    /// <param name="pNames">Column names.</param>
    procedure WriteHeader(const pNames: TArray<string>);
    /// <summary>Writes one record.</summary>
    /// <param name="pFields">The fields.</param>
    procedure WriteRecord(const pFields: TArray<TPipeModCsvField>);
    /// <summary>Writes the buffered text to the stream.</summary>
    procedure Flush;
  end;

/// <summary>The CSV field of a typed value (text forms in the unit header).</summary>
/// <param name="pColumn">The column (its wire type picks the form).</param>
/// <param name="pValue">The value; a blob stream is read to its end.</param>
/// <returns>The field.</returns>
/// <exception cref="EPipeModError">E_TYPE_UNSUPPORTED for an unsupported column; E_TEXT_ENCODING for a memo that is
/// not UTF-8.</exception>
function PmCsvFieldOf(const pColumn: TPipeModColumn; const pValue: TPipeModValue): TPipeModCsvField;

/// <summary>The typed value of a CSV field (the inverse of PmCsvFieldOf).</summary>
/// <param name="pColumn">The column.</param>
/// <param name="pField">The field.</param>
/// <returns>The value.</returns>
/// <exception cref="EPipeModError">E_ROW (with the column) when the text is not a value of the wire type.</exception>
function PmValueOfCsv(const pColumn: TPipeModColumn; const pField: TPipeModCsvField): TPipeModValue;

/// <summary>The text of one field as the writer puts it on the line (NULL = empty, else quoted, " doubled).</summary>
/// <param name="pField">The field.</param>
/// <returns>The field text.</returns>
function PmCsvQuote(const pField: TPipeModCsvField): string;

implementation

uses
  System.Math,
  System.NetEncoding;

const
  QUOTE = '"';
  CHUNK = 65536;
  { UTF-8 width of one UTF-16 code unit: < $80 one byte, < $800 two, a surrogate half two (a pair is four), else three }
  UTF8_ONE_BELOW = $80;
  UTF8_TWO_BELOW = $800;
  SURROGATE_FIRST = $D800;
  SURROGATE_LAST = $DFFF;
  UTF8_WIDTH_ONE = 1;
  UTF8_WIDTH_TWO = 2;
  UTF8_WIDTH_THREE = 3;
  { base64: 4 digits carry 3 bytes, 6 bits per digit }
  B64_DIGITS = 4;
  B64_BYTES = 3;
  B64_BITS = 6;
  B64_LETTERS = 26;
  B64_DIGIT_BASE = 52;
  B64_PLUS = 62;
  B64_SLASH = 63;
  BYTE_BITS = 8;
  { base64 digits a streamed field remembers to prove that the file still holds the field it read }
  B64_CHECK_DIGITS = 32;
  { bytes a streamed blob reads from the file at a time }
  B64_RAW_CHUNK = 65536;
  UTF8_BOM: array[0..2] of Byte = ($EF, $BB, $BF);
  CRLF = #13#10;
  FLUSH_AT = 65536;
  TRUE_TEXT = 'True';
  FALSE_TEXT = 'False';
  NAN_TEXT = 'NaN';
  INF_TEXT = 'Infinity';
  NEG_INF_TEXT = '-Infinity';
  DIGITS_DOUBLE = 15;
  DIGITS_DOUBLE_EXACT = 17;
  DIGITS_SINGLE = 7;
  DIGITS_SINGLE_EXACT = 9;
  UNITS_PER_MS = 10;
  MS_PER_SECOND = 1000;
  SECONDS_PER_MINUTE = 60;
  MINUTES_PER_HOUR = 60;
  DATE_LEN = 10; { yyyy-mm-dd }
  TIME_MIN_LEN = 8; { hh:nn:ss }
  DECIMAL_BASE = 10;
  YEAR_DIGITS = 4;
  PAIR_DIGITS = 2;
  DATE_SEP_1 = 5;
  DATE_SEP_2 = 8;
  TIME_SEP_1 = 3;
  TIME_SEP_2 = 6;
  FRACTION_DIGITS = 4;
  HOURS_PER_DAY = 24;
  HEX_LEAD_POS = 3; { '0x' then the lead digit }
  FRACTION_HEX_DIGITS = 13;
  EXP_BIAS = 1023;
  EXP_SHIFT = 52;
  EXP_MASK = $7FF;
  EXP_MAX_BIASED = 2046;
  SUBNORMAL_EXP = -1022;
  FRACTION_MASK = UInt64($FFFFFFFFFFFFF);
  SIGN_BIT = UInt64($8000000000000000);

function RowError(const pColumn, pMsg: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(E_ROW, pMsg).At('', pColumn, -1, -1);
end;

{ ---- streamed base64 fields (v167 TAILS167B B2) ---- }

{ The 6-bit value of a base64 digit of the standard alphabet (TBase64Encoding's table); -1 for any other code. }
function B64Value(pCode: Integer): Integer; inline;
begin
  case pCode of
    Ord('A')..Ord('Z'):
      Result := pCode - Ord('A');
    Ord('a')..Ord('z'):
      Result := B64_LETTERS + pCode - Ord('a');
    Ord('0')..Ord('9'):
      Result := B64_DIGIT_BASE + pCode - Ord('0');
    Ord('+'):
      Result := B64_PLUS;
    Ord('/'):
      Result := B64_SLASH;
  else
    Result := -1;
  end;
end;

function Utf8Width(pChar: Char): Integer; inline;
begin
  if Ord(pChar) < UTF8_ONE_BELOW then
    Result := UTF8_WIDTH_ONE
  else if (Ord(pChar) < UTF8_TWO_BELOW) or InRange(Ord(pChar), SURROGATE_FIRST, SURROGATE_LAST) then
    Result := UTF8_WIDTH_TWO
  else
    Result := UTF8_WIDTH_THREE;
end;

{ The first pCount base64 digits of pText. }
function B64Digits(const pText: string; pCount: Integer): string;
var
  VLen: Integer;
begin
  SetLength(Result, Max(pCount, 0));
  VLen := 0;
  for var VChar in pText do
  begin
    if VLen >= pCount then
      Break;
    if B64Value(Ord(VChar)) >= 0 then
    begin
      Inc(VLen);
      Result[VLen] := VChar;
    end;
  end;
  SetLength(Result, VLen);
end;

type
  { The decoded bytes of one base64 field, read back from its byte range of the CSV file through a handle of its own:
    the digits are decoded as TBase64Encoding does (anything outside the alphabet skipped, a trailing partial group
    dropped). Size is the reader's digit count * 3 div 4; FCheck holds the first digits the reader saw. }
  TPmCsvBase64Blob = class(TInterfacedObject, IPipeModBlob)
  private
    FFileName: string;
    FStart: Int64;
    FEnd: Int64;
    FPos: Int64;
    FSize: Int64;
    FDone: Int64;
    FCheck: string;
    FChecked: Integer;
    FFile: TFileStream;
    FRaw: TBytes;
    FRawLen: Integer;
    FRawPos: Integer;
    FAcc: Cardinal;
    FBits: Integer;
    function Changed(const pWhy: string): EPipeModError;
  public
    constructor Create(const pFileName: string; pStart, pEnd, pSize: Int64; const pCheck: string);
    destructor Destroy; override;
    function Size: Int64;
    function Read(var pBuffer; pCount: Integer): Integer;
  end;

constructor TPmCsvBase64Blob.Create(const pFileName: string; pStart, pEnd, pSize: Int64; const pCheck: string);
begin
  inherited Create;
  FFileName := pFileName;
  FStart := pStart;
  FEnd := pEnd;
  FPos := pStart;
  FSize := pSize;
  FCheck := pCheck;
end;

destructor TPmCsvBase64Blob.Destroy;
begin
  FFile.Free;
  inherited;
end;

function TPmCsvBase64Blob.Changed(const pWhy: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(E_ROW, Format('CSV: %s changed while it was read (blob field at byte %d: %s)',
    [PmAscii(FFileName), FStart, pWhy]));
end;

function TPmCsvBase64Blob.Size: Int64;
begin
  Result := FSize;
end;

function TPmCsvBase64Blob.Read(var pBuffer; pCount: Integer): Integer;
var
  VOut: PByte;
  VValue: Integer;
  VByte: Byte;
begin
  Result := 0;
  if pCount <= 0 then
    Exit;
  if FFile = nil then
  begin
    try
      FFile := TFileStream.Create(FFileName, fmOpenRead or fmShareDenyNone);
    except
      on E: EFOpenError do
        Exception.RaiseOuterException(EPipeModError.CreateCode(E_OPEN, Format('CSV: %s', [PmAscii(E.Message)])));
    end;
    FFile.Position := FStart;
    SetLength(FRaw, B64_RAW_CHUNK);
  end;
  VOut := @pBuffer;
  while Result < pCount do
  begin
    if FRawPos >= FRawLen then
    begin
      if FPos >= FEnd then
        Break;
      FRawLen := FFile.Read(FRaw[0], Integer(Min(Int64(Length(FRaw)), FEnd - FPos)));
      FRawPos := 0;
      if FRawLen <= 0 then
        raise Changed('the file ended early');
      Inc(FPos, FRawLen);
    end;
    VByte := FRaw[FRawPos];
    Inc(FRawPos);
    VValue := B64Value(VByte);
    if VValue < 0 then
      Continue;
    if FChecked < Length(FCheck) then
    begin
      Inc(FChecked);
      if Ord(FCheck[FChecked]) <> VByte then
        raise Changed('other base64 digits');
    end;
    FAcc := ((FAcc shl B64_BITS) or Cardinal(VValue)) and ((Cardinal(1) shl (B64_BITS + BYTE_BITS)) - 1);
    Inc(FBits, B64_BITS);
    if FBits >= BYTE_BITS then
    begin
      Dec(FBits, BYTE_BITS);
      VOut[Result] := Byte(FAcc shr FBits);
      Inc(Result);
      Inc(FDone);
      if FDone > FSize then
        raise Changed('more digits than were counted');
    end;
  end;
  if (Result = 0) and (FDone <> FSize) then
    raise Changed(Format('%d of %d byte(s) decoded', [FDone, FSize]));
end;

{ ---- reader ---- }

constructor TPipeModCsvReader.Create(const pStream: TStream; pOwns, pHeader: Boolean; pSeparator: Char);
var
  VFields: TArray<TPipeModCsvField>;
begin
  inherited Create;
  FStream := pStream;
  FOwns := pOwns;
  FSeparator := pSeparator;
  FHasHeader := pHeader;
  FCharPos := 1;
  FLine := 1;
  FFirstChunk := True;
  if pHeader then
    while ReadRaw(VFields) do
      if not ((Length(VFields) = 1) and VFields[0].IsNull) then { blank lines before the header are skipped }
      begin
        for var VField in VFields do
          FHeader := FHeader + [VField.Text];
        Break;
      end;
end;

destructor TPipeModCsvReader.Destroy;
begin
  if FOwns then
    FStream.Free;
  inherited;
end;

{ Decodes the next block of bytes, keeping an incomplete UTF-8 sequence at the end for the next block. }
function TPipeModCsvReader.FillChars: Boolean;
var
  VChunk: TBytes;
  VRead, VStart, VCut: Integer;
  VText: string;
begin
  Result := False;
  while not Result do
  begin
    if FEof and (Length(FBytes) = 0) then
      Exit;
    if not FEof then
    begin
      SetLength(VChunk, CHUNK);
      VRead := FStream.Read(VChunk[0], CHUNK);
      if VRead <= 0 then
        FEof := True
      else
        FBytes := FBytes + Copy(VChunk, 0, VRead);
    end;
    if FFirstChunk and (Length(FBytes) < Length(UTF8_BOM)) and not FEof then
      Continue; { fewer bytes than a BOM so far: decide once more arrived }
    VStart := 0;
    if FFirstChunk then
    begin
      FFirstChunk := False;
      if (Length(FBytes) >= Length(UTF8_BOM)) and CompareMem(@FBytes[0], @UTF8_BOM[0], Length(UTF8_BOM)) then
        VStart := Length(UTF8_BOM);
      Inc(FBytePos, VStart); { FBytePos is the file offset of the next character: the BOM comes before the first }
    end;
    VCut := if FEof then Length(FBytes) else PmUtf8CompleteEnd(FBytes, VStart, Length(FBytes));
    if not PmTryUtf8Decode(FBytes, VStart, VCut - VStart, VText) then
      raise EPipeModError.CreateCode(E_TEXT_ENCODING, Format('CSV: bytes that are not UTF-8 near line %d',
        [FLine])).At('', '', -1, FRecords);
    FBytes := Copy(FBytes, VCut, MaxInt);
    FChars := Copy(FChars, FCharPos, MaxInt) + VText;
    FCharPos := 1;
    Result := FChars <> '';
  end;
end;

function TPipeModCsvReader.PeekChar(out pChar: Char): Boolean;
begin
  pChar := #0;
  Result := (FCharPos <= Length(FChars)) or FillChars;
  if Result then
    pChar := FChars[FCharPos];
end;
function TPipeModCsvReader.NextChar(out pChar: Char): Boolean;
begin
  Result := PeekChar(pChar);
  if Result then
  begin
    Inc(FCharPos);
    Inc(FBytePos, Utf8Width(pChar));
  end;
end;

{ One record as ParseSeedCsv's state machine reads it; False at the end. Blank lines are skipped by ReadRecord. }
function TPipeModCsvReader.ReadRaw(out pFields: TArray<TPipeModCsvField>): Boolean;
var
  VField: TStringBuilder;
  VQuoted, VInQuote, VAny: Boolean;
  VChar, VNext: Char;
  VStreams, VCandidate, VSpilled: Boolean;
  VStart, VDigits: Int64;
  VCheck: string;

  procedure StartField;
  begin
    VStreams := (Length(pFields) < Length(FStreamFields)) and FStreamFields[Length(pFields)];
    VCandidate := False;
    VSpilled := False;
    VDigits := 0;
  end;

  { one character of the field text; a streamed field stops keeping text once its payload passes FStreamMin and only
    counts its base64 digits from there on }
  procedure Add(pChar: Char);
  begin
    if VSpilled then
    begin
      if B64Value(Ord(pChar)) >= 0 then
        Inc(VDigits);
      Exit;
    end;
    VField.Append(pChar);
    if VCandidate then
    begin
      if B64Value(Ord(pChar)) >= 0 then
        Inc(VDigits);
      if VField.Length - Length(PM_CSV_BASE64) > FStreamMin then
      begin
        VCheck := B64Digits(VField.ToString(Length(PM_CSV_BASE64), VField.Length - Length(PM_CSV_BASE64)),
          B64_CHECK_DIGITS);
        VSpilled := True;
      end;
    end
    else if VStreams and (VField.Length = Length(PM_CSV_BASE64)) and (VField.ToString = PM_CSV_BASE64) then
    begin
      VCandidate := True;
      VStart := FBytePos; { the file offset of the first payload character }
    end;
  end;

  { pTerminator: bytes of the separator / line feed already consumed after the field (0 at the end of the file) }
  procedure EndField(pTerminator: Integer);
  var
    VItem: TPipeModCsvField;
  begin
    VItem.IsNull := not VQuoted and (VField.Length = 0);
    if VSpilled then
    begin
      VItem.Text := '';
      VItem.Blob := TPmCsvBase64Blob.Create(FFileName, VStart, FBytePos - pTerminator, VDigits * B64_BYTES div
        B64_DIGITS, VCheck);
    end
    else
    begin
      VItem.Text := VField.ToString;
      VItem.Blob := nil;
    end;
    pFields := pFields + [VItem];
    VField.Clear;
    VQuoted := False;
    StartField;
  end;

begin
  pFields := nil;
  VField := TStringBuilder.Create;
  try
    VQuoted := False;
    VInQuote := False;
    VAny := False;
    StartField;
    while NextChar(VChar) do
    begin
      VAny := True;
      if VInQuote then
      begin
        if (VChar = QUOTE) and PeekChar(VNext) and (VNext = QUOTE) then
        begin
          if NextChar(VNext) then { the second quote of "" }
            Add(QUOTE);
        end
        else if VChar = QUOTE then
          VInQuote := False
        else
        begin
          if VChar = #10 then
            Inc(FLine);
          Add(VChar);
        end;
      end
      else if VChar = QUOTE then
      begin
        VInQuote := True;
        VQuoted := True;
      end
      else if VChar = FSeparator then
        EndField(Utf8Width(VChar))
      else if VChar = #10 then
      begin
        Inc(FLine);
        EndField(UTF8_WIDTH_ONE);
        Exit(True);
      end
      else if VChar <> #13 then
        Add(VChar);
    end;
    if VInQuote then
      raise EPipeModError.CreateCode(E_ROW, Format('CSV: a quoted field is not closed (record %d)', [FRecords + 1]));
    if VAny then
      EndField(0);
    Result := VAny;
  finally
    VField.Free;
  end;
end;

procedure TPipeModCsvReader.StreamBase64Fields(const pFields: TArray<Integer>; pMinChars: Integer);
begin
  FStreamFields := nil;
  if FStream is not TFileStream then
    Exit;
  FFileName := TFileStream(FStream).FileName;
  FStreamMin := Max(pMinChars, 0);
  for var VField in pFields do
    if VField >= 0 then
    begin
      if VField >= Length(FStreamFields) then
        SetLength(FStreamFields, VField + 1);
      FStreamFields[VField] := True;
    end;
end;

function TPipeModCsvReader.ReadRecord(out pFields: TArray<TPipeModCsvField>): Boolean;
begin
  repeat
    if not ReadRaw(pFields) then
      Exit(False);
    { a one-column file writes a NULL as an empty line: after the header that is a row, not a blank line }
  until not ((Length(pFields) = 1) and pFields[0].IsNull and (Length(FHeader) <> 1));
  if FHasHeader and (Length(pFields) <> Length(FHeader)) then
    raise EPipeModError.CreateCode(E_ROW, Format('CSV row %d has %d field(s), the header %d', [FRecords + 1,
      Length(pFields), Length(FHeader)])).At('', '', -1, FRecords);
  Inc(FRecords);
  Result := True;
end;

{ ---- writer ---- }

constructor TPipeModCsvWriter.Create(const pStream: TStream; pOwns: Boolean; pSeparator: Char);
begin
  inherited Create;
  FStream := pStream;
  FOwns := pOwns;
  FSeparator := pSeparator;
  FBuffer := TStringBuilder.Create;
end;

destructor TPipeModCsvWriter.Destroy;
begin
  try
    Flush;
  finally
    FBuffer.Free;
    if FOwns then
      FStream.Free;
  end;
  inherited;
end;

function PmCsvQuote(const pField: TPipeModCsvField): string;
begin
  if pField.IsNull then
    Exit('');
  Result := QUOTE + StringReplace(pField.Text, QUOTE, QUOTE + QUOTE, [rfReplaceAll]) + QUOTE;
end;

procedure TPipeModCsvWriter.WriteHeader(const pNames: TArray<string>);
var
  VFields: TArray<TPipeModCsvField>;
begin
  SetLength(VFields, Length(pNames));
  for var i := 0 to High(pNames) do
  begin
    VFields[i].IsNull := False;
    VFields[i].Text := pNames[i];
  end;
  WriteRecord(VFields);
end;

procedure TPipeModCsvWriter.WriteRecord(const pFields: TArray<TPipeModCsvField>);
begin
  for var i := 0 to High(pFields) do
  begin
    if i > 0 then
      FBuffer.Append(FSeparator);
    FBuffer.Append(PmCsvQuote(pFields[i]));
  end;
  FBuffer.Append(CRLF);
  if FBuffer.Length >= FLUSH_AT then
    Flush;
end;

procedure TPipeModCsvWriter.Flush;
var
  VBytes: TBytes;
begin
  if FBuffer.Length = 0 then
    Exit;
  VBytes := TEncoding.UTF8.GetBytes(FBuffer.ToString);
  FBuffer.Clear;
  FStream.WriteBuffer(VBytes[0], Length(VBytes));
end;

{ ---- text forms ---- }

{ C99 hex float of a double (lossless): 0x1.<13 hex digits, trailing zeros dropped>p<exp>; 0x0.<..>p-1022 subnormal. }
function HexFloat(pValue: Double): string;
var
  VBits: UInt64;
  VExp: Integer;
  VFraction: string;
begin
  Move(pValue, VBits, SizeOf(VBits));
  VExp := (VBits shr EXP_SHIFT) and EXP_MASK;
  VFraction := LowerCase(IntToHex(VBits and FRACTION_MASK, FRACTION_HEX_DIGITS));
  while (VFraction <> '') and (VFraction[Length(VFraction)] = '0') do
    Delete(VFraction, Length(VFraction), 1);
  if VFraction <> '' then
    VFraction := '.' + VFraction;
  Result := (if (VBits and SIGN_BIT) <> 0 then '-0x' else '0x') + (if VExp = 0 then '0' + VFraction +
    (if VFraction <> '' then 'p' + IntToStr(SUBNORMAL_EXP) else 'p+0') else '1' + VFraction + 'p' +
    (if VExp >= EXP_BIAS then '+' else '') + IntToStr(VExp - EXP_BIAS));
end;

{ The inverse of HexFloat (its canonical forms only). }
function TryParseHexFloat(const pText: string; out pValue: Double): Boolean;
var
  VText, VFraction: string;
  VNegative, VNormal: Boolean;
  VAt, VExp: Integer;
  VFractionBits, VBits: UInt64;
begin
  pValue := 0;
  VText := pText;
  VNegative := VText.StartsWith('-');
  if VNegative then
    Delete(VText, 1, 1);
  VAt := Pos('p', VText);
  Result := VText.StartsWith('0x') and (VAt > HEX_LEAD_POS) and CharInSet(VText[HEX_LEAD_POS], ['0', '1']);
  Result := Result and ((VAt = HEX_LEAD_POS + 1) or (VText[HEX_LEAD_POS + 1] = '.'));
  Result := Result and TryStrToInt(Copy(VText, VAt + 1, MaxInt), VExp);
  VFraction := if Result and (VAt > HEX_LEAD_POS + 1) then Copy(VText, HEX_LEAD_POS + 2, VAt - HEX_LEAD_POS - 2) else '';
  Result := Result and (Length(VFraction) <= FRACTION_HEX_DIGITS) and TryStrToUInt64('$' + VFraction +
    StringOfChar('0', FRACTION_HEX_DIGITS - Length(VFraction)), VFractionBits);
  if not Result then
    Exit;
  VNormal := VText[HEX_LEAD_POS] = '1';
  if VNormal then
  begin
    Result := InRange(VExp + EXP_BIAS, 1, EXP_MAX_BIASED);
    VBits := (UInt64(EnsureRange(VExp + EXP_BIAS, 0, EXP_MAX_BIASED)) shl EXP_SHIFT) or VFractionBits;
  end
  else
  begin
    Result := (VFractionBits = 0) or (VExp = SUBNORMAL_EXP);
    VBits := VFractionBits;
  end;
  if VNegative then
    VBits := VBits or SIGN_BIT;
  Move(VBits, pValue, SizeOf(pValue));
end;
{ True when the text reads back, through the reader's own parser, to exactly the bits of pValue (compared as bytes:
  "close" is not enough, and -0 differs from 0). }
function ReadsBack(const pText: string; pValue: Double; pSingle: Boolean): Boolean;
var
  VBack: Double;
  VWant, VGot: Single;
begin
  if not TryStrToFloat(pText, VBack, TFormatSettings.Invariant) then
    Exit(False);
  if not pSingle then
    Exit(CompareMem(@VBack, @pValue, SizeOf(Double)));
  VWant := pValue;
  VGot := VBack;
  Result := CompareMem(@VGot, @VWant, SizeOf(Single));
end;

{ The shortest decimal (15 / 17 digits, 7 / 9 for f32) that reads back to the same bits; the RTL parser is not
  correctly rounded, so when no decimal does, the lossless C99 hex form. }
function FloatText(pValue: Double; pSingle: Boolean): string;
begin
  if IsNan(pValue) then
    Exit(NAN_TEXT);
  if IsInfinite(pValue) then
    Exit(if pValue > 0 then INF_TEXT else NEG_INF_TEXT);
  for var VDigits in (if pSingle then [DIGITS_SINGLE, DIGITS_SINGLE_EXACT] else [DIGITS_DOUBLE, DIGITS_DOUBLE_EXACT]) do
  begin
    Result := FloatToStrF(pValue, ffGeneral, VDigits, 0, TFormatSettings.Invariant);
    if ReadsBack(Result, pValue, pSingle) then
      Exit;
  end;
  Result := HexFloat(if pSingle then Double(Single(pValue)) else pValue);
end;

function DateText(pDays: Int32): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd', PmDateTimeOf(pDays, 0));
end;

function TimeText(pUnits: Cardinal): string;
var
  VMs, VSeconds: Cardinal;
begin
  VMs := pUnits div UNITS_PER_MS;
  VSeconds := VMs div MS_PER_SECOND;
  Result := Format('%.2d:%.2d:%.2d.%.3d', [VSeconds div (SECONDS_PER_MINUTE * MINUTES_PER_HOUR),
    (VSeconds div SECONDS_PER_MINUTE) mod MINUTES_PER_HOUR, VSeconds mod SECONDS_PER_MINUTE, VMs mod MS_PER_SECOND]);
  if pUnits mod UNITS_PER_MS <> 0 then
    Result := Result + IntToStr(pUnits mod UNITS_PER_MS);
end;

function Base64Text(const pBytes: TBytes): string;
var
  VEncoding: TBase64Encoding;
begin
  VEncoding := TBase64Encoding.Create(0);
  try
    Result := PM_CSV_BASE64 + VEncoding.EncodeBytesToString(pBytes);
  finally
    VEncoding.Free;
  end;
end;

function ValueBytes(const pValue: TPipeModValue): TBytes;
begin
  Result := if pValue.Blob <> nil then PmBlobBytes(pValue.Blob) else pValue.AsBytes;
end;

function PmCsvFieldOf(const pColumn: TPipeModColumn; const pValue: TPipeModValue): TPipeModCsvField;
var
  VBytes: TBytes;
  VText: string;
begin
  Result := Default(TPipeModCsvField);
  if pValue.IsNull then
  begin
    Result.IsNull := True;
    Exit;
  end;
  case pColumn.Wire of
    pwUnsupported:
      raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('column %s has no wire type',
        [PmAscii(pColumn.Name)])).At('', pColumn.Name, -1, -1);
    pwBool:
      Result.Text := if pValue.AsInt <> 0 then TRUE_TEXT else FALSE_TEXT;
    pwI16, pwI32, pwI64:
      Result.Text := IntToStr(pValue.AsInt);
    pwF32:
      Result.Text := FloatText(pValue.AsFloat, True);
    pwF64:
      Result.Text := FloatText(pValue.AsFloat, False);
    pwDec, pwText:
      Result.Text := pValue.AsText;
    pwDate:
      Result.Text := DateText(pValue.Days);
    pwTime:
      Result.Text := TimeText(pValue.TimeUnits);
    pwTs:
      Result.Text := DateText(pValue.Days) + ' ' + TimeText(pValue.TimeUnits);
    pwTsTz:
      Result.Text := DateText(pValue.Days) + ' ' + TimeText(pValue.TimeUnits) + ' ' + pValue.Zone;
    pwTimeTz:
      Result.Text := TimeText(pValue.TimeUnits) + ' ' + pValue.Zone;
    pwBytes, pwBlob:
      Result.Text := Base64Text(ValueBytes(pValue));
    pwMemo:
      if (pValue.Blob = nil) and (pValue.AsBytes = nil) then
        Result.Text := pValue.AsText
      else
      begin
        VBytes := ValueBytes(pValue);
        if not PmTryUtf8Decode(VBytes, 0, Length(VBytes), VText) then
          raise EPipeModError.CreateCode(E_TEXT_ENCODING, Format('memo column %s is not UTF-8',
            [PmAscii(pColumn.Name)])).At('', pColumn.Name, -1, -1);
        Result.Text := VText;
      end;
  end;
end;

{ The integer of pLen digits at pPos (1-based); -1 when they are not all digits or run past the text. }
function DigitsAt(const pText: string; pPos, pLen: Integer): Integer;
begin
  if (pLen < 1) or (pPos < 1) or (pPos + pLen - 1 > Length(pText)) then
    Exit(-1);
  Result := 0;
  for var i := pPos to pPos + pLen - 1 do
  begin
    if not CharInSet(pText[i], ['0'..'9']) then
      Exit(-1);
    Result := Result * DECIMAL_BASE + Ord(pText[i]) - Ord('0');
  end;
end;

function ParseDate(const pColumn, pText: string): Int32;
var
  VYear, VMonth, VDay: Integer;
  VDate: TDateTime;
  VOk: Boolean;
begin
  VOk := (Length(pText) = DATE_LEN) and (pText[DATE_SEP_1] = '-') and (pText[DATE_SEP_2] = '-');
  VYear := DigitsAt(pText, 1, YEAR_DIGITS);
  VMonth := DigitsAt(pText, DATE_SEP_1 + 1, PAIR_DIGITS);
  VDay := DigitsAt(pText, DATE_SEP_2 + 1, PAIR_DIGITS);
  VOk := VOk and (VYear > 0) and (VMonth > 0) and (VDay > 0);
  if not VOk or not TryEncodeDate(Word(VYear), Word(VMonth), Word(VDay), VDate) then
    raise RowError(pColumn, Format('column %s: "%s" is not a date yyyy-mm-dd', [PmAscii(pColumn), PmAscii(pText)]));
  Result := PmDaysOf(VDate);
end;

function ParseTime(const pColumn, pText: string): Cardinal;
var
  VHour, VMinute, VSecond, VFraction, VDigits: Integer;
  VOk, VInRange: Boolean;
begin
  VOk := (Length(pText) >= TIME_MIN_LEN) and (pText[TIME_SEP_1] = ':') and (pText[TIME_SEP_2] = ':');
  VHour := DigitsAt(pText, 1, PAIR_DIGITS);
  VMinute := DigitsAt(pText, TIME_SEP_1 + 1, PAIR_DIGITS);
  VSecond := DigitsAt(pText, TIME_SEP_2 + 1, PAIR_DIGITS);
  VInRange := InRange(VHour, 0, HOURS_PER_DAY - 1) and InRange(VMinute, 0, MINUTES_PER_HOUR - 1) and
    InRange(VSecond, 0, SECONDS_PER_MINUTE - 1);
  VOk := VOk and VInRange;
  VFraction := 0;
  if VOk and (Length(pText) > TIME_MIN_LEN) then
  begin
    VDigits := Length(pText) - TIME_MIN_LEN - 1;
    VFraction := DigitsAt(pText, TIME_MIN_LEN + 2, VDigits);
    VOk := (pText[TIME_MIN_LEN + 1] = '.') and InRange(VDigits, 1, FRACTION_DIGITS) and (VFraction >= 0);
    if VOk then
      VFraction := VFraction * Round(IntPower(DECIMAL_BASE, FRACTION_DIGITS - VDigits));
  end;
  if not VOk then
    raise RowError(pColumn, Format('column %s: "%s" is not a time hh:nn:ss[.ffff]', [PmAscii(pColumn),
      PmAscii(pText)]));
  Result := ((Cardinal(VHour) * MINUTES_PER_HOUR + Cardinal(VMinute)) * SECONDS_PER_MINUTE + Cardinal(VSecond)) *
    MS_PER_SECOND * UNITS_PER_MS + Cardinal(VFraction);
end;

{ yyyy-mm-dd hh:nn:ss[.ffff], with ' <zone>' after it when pZoned. }
procedure ParseStamp(const pColumn, pText: string; pZoned: Boolean; var pValue: TPipeModValue);
var
  VStamp: string;
  VAt: Integer;
begin
  VStamp := pText;
  if pZoned then
  begin
    VAt := LastDelimiter(' ', pText);
    if VAt <= 1 then
      raise RowError(pColumn, Format('column %s: "%s" has no zone', [PmAscii(pColumn), PmAscii(pText)]));
    VStamp := Copy(pText, 1, VAt - 1);
    pValue.Zone := Copy(pText, VAt + 1, MaxInt);
  end;
  if pValue.Zone.Contains(' ') or (Length(VStamp) <= DATE_LEN + 1) or (VStamp[DATE_LEN + 1] <> ' ') then
    raise RowError(pColumn, Format('column %s: "%s" is not a timestamp', [PmAscii(pColumn), PmAscii(pText)]));
  pValue.Days := ParseDate(pColumn, Copy(VStamp, 1, DATE_LEN));
  pValue.TimeUnits := ParseTime(pColumn, Copy(VStamp, DATE_LEN + 2, MaxInt));
end;

procedure ParseZonedTime(const pColumn, pText: string; var pValue: TPipeModValue);
var
  VAt: Integer;
begin
  VAt := LastDelimiter(' ', pText);
  if VAt <= 1 then
    raise RowError(pColumn, Format('column %s: "%s" has no zone', [PmAscii(pColumn), PmAscii(pText)]));
  pValue.TimeUnits := ParseTime(pColumn, Copy(pText, 1, VAt - 1));
  pValue.Zone := Copy(pText, VAt + 1, MaxInt);
end;

function ParseFloat(const pColumn, pText: string): Double;
begin
  if pText = NAN_TEXT then
    Exit(NaN);
  if pText = INF_TEXT then
    Exit(Infinity);
  if pText = NEG_INF_TEXT then
    Exit(NegInfinity);
  if pText.Contains('0x') then
  begin
    if not TryParseHexFloat(pText, Result) then
      raise RowError(pColumn, Format('column %s: "%s" is not a hex float', [PmAscii(pColumn), PmAscii(pText)]));
    Exit;
  end;
  if not TryStrToFloat(pText, Result, TFormatSettings.Invariant) then
    raise RowError(pColumn, Format('column %s: "%s" is not a number', [PmAscii(pColumn), PmAscii(pText)]));
end;

function ParseInteger(const pColumn: TPipeModColumn; const pText: string): Int64;
var
  VFits: Boolean;
begin
  VFits := TryStrToInt64(pText, Result);
  if VFits and (pColumn.Wire = pwI16) then
    VFits := InRange(Result, Low(Smallint), High(Smallint))
  else if VFits and (pColumn.Wire = pwI32) then
    VFits := InRange(Result, Low(Integer), High(Integer));
  if not VFits then
    raise RowError(pColumn.Name, Format('column %s: "%s" is not an %s', [PmAscii(pColumn.Name), PmAscii(pText),
      PmWireName(pColumn.Wire)]));
end;

function ParseBool(const pColumn, pText: string): Int64;
begin
  if SameText(pText, TRUE_TEXT) or (pText = '1') then
    Exit(1);
  if not (SameText(pText, FALSE_TEXT) or (pText = '0')) then
    raise RowError(pColumn, Format('column %s: "%s" is not True / False', [PmAscii(pColumn), PmAscii(pText)]));
  Result := 0;
end;

function ParseDec(const pColumn, pText: string): string;
var
  VOk: Boolean;
begin
  VOk := (pText <> '') and (Length(pText) <= High(Word));
  for var VChar in pText do
    VOk := VOk and CharInSet(VChar, ['0'..'9', '-', '+', '.', 'E', 'e']);
  if not VOk then
    raise RowError(pColumn, Format('column %s: "%s" is not a decimal', [PmAscii(pColumn), PmAscii(pText)]));
  Result := pText;
end;

function ParseBinary(const pColumn, pText: string): TBytes;
var
  VEncoding: TBase64Encoding;
begin
  if not pText.StartsWith(PM_CSV_BASE64) then
    raise RowError(pColumn, Format('column %s: a binary field must start with "%s"', [PmAscii(pColumn),
      PM_CSV_BASE64]));
  VEncoding := TBase64Encoding.Create(0);
  try
    try
      Result := VEncoding.DecodeStringToBytes(Copy(pText, Length(PM_CSV_BASE64) + 1, MaxInt));
    except
      on E: Exception do
        Exception.RaiseOuterException(RowError(pColumn, Format('column %s: bad base64 (%s)', [PmAscii(pColumn), PmAscii(E.Message)])));
    end;
  finally
    VEncoding.Free;
  end;
end;

function PmValueOfCsv(const pColumn: TPipeModColumn; const pField: TPipeModCsvField): TPipeModValue;
begin
  if pField.IsNull then
    Exit(TPipeModValue.Null);
  Result := Default(TPipeModValue);
  case pColumn.Wire of
    pwBool:
      Result.AsInt := ParseBool(pColumn.Name, pField.Text);
    pwI16, pwI32, pwI64:
      Result.AsInt := ParseInteger(pColumn, pField.Text);
    pwF32:
      Result.AsFloat := Single(ParseFloat(pColumn.Name, pField.Text)); { the f32 value, as the wire carries it }
    pwF64:
      Result.AsFloat := ParseFloat(pColumn.Name, pField.Text);
    pwDec:
      Result.AsText := ParseDec(pColumn.Name, pField.Text);
    pwText, pwMemo:
      Result.AsText := pField.Text;
    pwDate:
      Result.Days := ParseDate(pColumn.Name, pField.Text);
    pwTime:
      Result.TimeUnits := ParseTime(pColumn.Name, pField.Text);
    pwTs, pwTsTz:
      ParseStamp(pColumn.Name, pField.Text, pColumn.Wire = pwTsTz, Result);
    pwTimeTz:
      ParseZonedTime(pColumn.Name, pField.Text, Result);
    pwBytes, pwBlob:
      if pField.Blob = nil then
        Result.AsBytes := ParseBinary(pColumn.Name, pField.Text)
      else if pColumn.Wire = pwBlob then
        Result := TPipeModValue.OfBlob(pField.Blob) { streamed: bytes are read when the value is sent }
      else
        Result.AsBytes := PmBlobBytes(pField.Blob);
  else
    raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('column %s has no wire type',
      [PmAscii(pColumn.Name)])).At('', pColumn.Name, -1, -1);
  end;
end;
end.
