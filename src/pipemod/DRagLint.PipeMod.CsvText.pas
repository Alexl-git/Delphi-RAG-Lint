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
  end;

  /// <summary>Streaming CSV reader: one record in memory.</summary>
  /// <remarks>Not thread-safe. The header (when pHeader) is read by the constructor.</remarks>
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
    /// <summary>The header names (empty without a header).</summary>
    property Header: TArray<string> read FHeader;
    /// <summary>Data records read so far.</summary>
    property Records: Int64 read FRecords;
    /// <summary>Line number (1-based) where the next record starts.</summary>
    property Line: Int64 read FLine;
  end;

  /// <summary>Streaming CSV writer.</summary>
  /// <remarks>Not thread-safe. Buffers at most one record plus a small block; Flush writes it through.</remarks>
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
  BOM_0 = $EF;
  BOM_1 = $BB;
  BOM_2 = $BF;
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

function RowError(const pColumn, pMsg: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(E_ROW, pMsg).At('', pColumn, -1, -1);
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
  VRead, VCut, VLead, VNeed: Integer;
  VText: string;
  VStart: Integer;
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
    VStart := 0;
    if FFirstChunk and (Length(FBytes) >= 3) then
    begin
      FFirstChunk := False;
      if (FBytes[0] = BOM_0) and (FBytes[1] = BOM_1) and (FBytes[2] = BOM_2) then
        VStart := 3;
    end
    else if FFirstChunk and FEof then
      FFirstChunk := False;
    if FFirstChunk then
      Continue; { fewer than 3 bytes so far: wait for more before deciding on the BOM }
    VCut := Length(FBytes);
    if not FEof then
    begin
      { step back over an incomplete trailing sequence }
      VLead := VCut - 1;
      while (VLead > VStart) and ((FBytes[VLead] and $C0) = $80) and (VCut - VLead < 4) do
        Dec(VLead);
      if (VLead >= VStart) and (VLead < VCut) and (FBytes[VLead] >= $C0) then
      begin
        VNeed := if FBytes[VLead] >= $F0 then 4 else if FBytes[VLead] >= $E0 then 3 else 2;
        if VCut - VLead < VNeed then
          VCut := VLead;
      end;
    end;
    if not PmTryUtf8Decode(FBytes, VStart, VCut - VStart, VText) then
      raise EPipeModError.CreateCode(E_TEXT_ENCODING, Format('CSV: bytes that are not UTF-8 near line %d',
        [FLine])).At('', '', -1, FRecords);
    FBytes := Copy(FBytes, VCut, MaxInt);
    FChars := Copy(FChars, FCharPos, MaxInt) + VText;
    FCharPos := 1;
    Result := FChars <> '';
    if not Result and FEof and (Length(FBytes) > 0) then
      raise EPipeModError.CreateCode(E_TEXT_ENCODING, 'CSV: the file ends inside a UTF-8 sequence');
  end;
end;

function TPipeModCsvReader.PeekChar(out pChar: Char): Boolean;
begin
  if (FCharPos > Length(FChars)) and not FillChars then
    Exit(False);
  pChar := FChars[FCharPos];
  Result := True;
end;

function TPipeModCsvReader.NextChar(out pChar: Char): Boolean;
begin
  Result := PeekChar(pChar);
  if Result then
    Inc(FCharPos);
end;

{ One record as ParseSeedCsv's state machine reads it; False at the end. Blank lines are skipped by ReadRecord. }
function TPipeModCsvReader.ReadRaw(out pFields: TArray<TPipeModCsvField>): Boolean;
var
  VField: TStringBuilder;
  VQuoted, VInQuote, VAny: Boolean;
  VChar, VNext: Char;

  procedure EndField;
  var
    VItem: TPipeModCsvField;
  begin
    VItem.IsNull := not VQuoted and (VField.Length = 0);
    VItem.Text := VField.ToString;
    pFields := pFields + [VItem];
    VField.Clear;
    VQuoted := False;
  end;

begin
  pFields := nil;
  VField := TStringBuilder.Create;
  try
    VQuoted := False;
    VInQuote := False;
    VAny := False;
    while NextChar(VChar) do
    begin
      VAny := True;
      if VInQuote then
      begin
        if (VChar = QUOTE) and PeekChar(VNext) and (VNext = QUOTE) then
        begin
          VField.Append(QUOTE);
          Inc(FCharPos);
        end
        else if VChar = QUOTE then
          VInQuote := False
        else
        begin
          if VChar = #10 then
            Inc(FLine);
          VField.Append(VChar);
        end;
      end
      else if VChar = QUOTE then
      begin
        VInQuote := True;
        VQuoted := True;
      end
      else if VChar = FSeparator then
        EndField
      else if VChar = #10 then
      begin
        Inc(FLine);
        EndField;
        Exit(True);
      end
      else if VChar <> #13 then
        VField.Append(VChar);
    end;
    if VInQuote then
      raise EPipeModError.CreateCode(E_ROW, Format('CSV: a quoted field is not closed (record %d)', [FRecords + 1]));
    if VAny then
      EndField;
    Result := VAny;
  finally
    VField.Free;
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

{ C99 hex float of a double (lossless): 0x1.<13 hex digits, trailing zeros dropped>p<exp>, 0x0.<..>p-1022 subnormal. }
function HexFloat(pValue: Double): string;
const
  FRACTION_DIGITS = 13;
  EXP_BIAS = 1023;
var
  VBits: UInt64;
  VExp: Integer;
  VFraction: string;
begin
  Move(pValue, VBits, SizeOf(VBits));
  Result := if (VBits shr 63) <> 0 then '-0x' else '0x';
  VExp := (VBits shr 52) and $7FF;
  VFraction := IntToHex(VBits and $FFFFFFFFFFFFF, FRACTION_DIGITS).ToLower;
  while (VFraction <> '') and (VFraction[Length(VFraction)] = '0') do
    Delete(VFraction, Length(VFraction), 1);
  if VExp = 0 then
    Result := Result + '0' + (if VFraction <> '' then '.' + VFraction else '') + (if VFraction <> '' then 'p-1022' else
      'p+0')
  else
    Result := Result + '1' + (if VFraction <> '' then '.' + VFraction else '') + 'p' +
      (if VExp - EXP_BIAS >= 0 then '+' else '') + IntToStr(VExp - EXP_BIAS);
end;

{ The inverse of HexFloat (only its canonical forms). }
function TryParseHexFloat(const pText: string; out pValue: Double): Boolean;
const
  FRACTION_DIGITS = 13;
  EXP_BIAS = 1023;
var
  VText, VFraction, VExpText: string;
  VNegative: Boolean;
  VLead: Char;
  VAt, VExp: Integer;
  VFractionBits, VBits: UInt64;
begin
  Result := False;
  VText := pText;
  VNegative := VText.StartsWith('-');
  if VNegative then
    Delete(VText, 1, 1);
  if not VText.StartsWith('0x') or (Length(VText) < 5) then
    Exit;
  VLead := VText[3];
  VAt := Pos('p', VText);
  if (VAt = 0) or not CharInSet(VLead, ['0', '1']) then
    Exit;
  VFraction := '';
  if VText[4] = '.' then
    VFraction := Copy(VText, 5, VAt - 5)
  else if VAt <> 4 then
    Exit;
  VExpText := Copy(VText, VAt + 1, MaxInt);
  if (Length(VFraction) > FRACTION_DIGITS) or not TryStrToInt(VExpText, VExp) then
    Exit;
  VFraction := VFraction + StringOfChar('0', FRACTION_DIGITS - Length(VFraction));
  if not TryStrToUInt64('$' + VFraction, VFractionBits) then
    Exit;
  if VLead = '1' then
  begin
    if (VExp + EXP_BIAS < 1) or (VExp + EXP_BIAS > 2046) then
      Exit;
    VBits := (UInt64(VExp + EXP_BIAS) shl 52) or VFractionBits;
  end
  else if (VFractionBits = 0) or (VExp = -1022) then
    VBits := VFractionBits
  else
    Exit;
  if VNegative then
    VBits := VBits or (UInt64(1) shl 63);
  Move(VBits, pValue, SizeOf(pValue));
  Result := True;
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
  if pValue.Blob <> nil then
    Result := PmBlobBytes(pValue.Blob)
  else
    Result := pValue.AsBytes;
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

function ParseDate(const pColumn, pText: string): Int32;
var
  VYear, VMonth, VDay: Integer;
  VDate: TDateTime;
begin
  if (Length(pText) <> DATE_LEN) or (pText[5] <> '-') or (pText[8] <> '-') or
    not TryStrToInt(Copy(pText, 1, 4), VYear) or not TryStrToInt(Copy(pText, 6, 2), VMonth) or
    not TryStrToInt(Copy(pText, 9, 2), VDay) or not TryEncodeDate(VYear, VMonth, VDay, VDate) then
    raise RowError(pColumn, Format('column %s: "%s" is not a date yyyy-mm-dd', [PmAscii(pColumn), PmAscii(pText)]));
  Result := PmDaysOf(VDate);
end;

function ParseTime(const pColumn, pText: string): Cardinal;
var
  VHour, VMinute, VSecond, VFraction: Integer;
  VDigits: string;
begin
  VFraction := 0;
  if (Length(pText) < TIME_MIN_LEN) or (pText[3] <> ':') or (pText[6] <> ':') or
    not TryStrToInt(Copy(pText, 1, 2), VHour) or not TryStrToInt(Copy(pText, 4, 2), VMinute) or
    not TryStrToInt(Copy(pText, 7, 2), VSecond) or (VHour > 23) or (VMinute > 59) or (VSecond > 59) or
    (VHour < 0) or (VMinute < 0) or (VSecond < 0) then
    raise RowError(pColumn, Format('column %s: "%s" is not a time hh:nn:ss', [PmAscii(pColumn), PmAscii(pText)]));
  if Length(pText) > TIME_MIN_LEN then
  begin
    VDigits := Copy(pText, TIME_MIN_LEN + 2, MaxInt);
    if (pText[TIME_MIN_LEN + 1] <> '.') or (VDigits = '') or (Length(VDigits) > 4) or
      not TryStrToInt(VDigits, VFraction) or (VFraction < 0) then
      raise RowError(pColumn, Format('column %s: "%s" has a bad fraction (1-4 digits)', [PmAscii(pColumn),
        PmAscii(pText)]));
    VFraction := VFraction * Round(IntPower(10, 4 - Length(VDigits)));
  end;
  Result := ((Cardinal(VHour) * MINUTES_PER_HOUR + Cardinal(VMinute)) * SECONDS_PER_MINUTE + Cardinal(VSecond)) *
    MS_PER_SECOND * UNITS_PER_MS + Cardinal(VFraction);
end;

procedure SplitZone(const pColumn, pText: string; out pStamp, pZone: string);
var
  VAt: Integer;
begin
  VAt := LastDelimiter(' ', pText);
  if VAt <= 1 then
    raise RowError(pColumn, Format('column %s: "%s" has no zone', [PmAscii(pColumn), PmAscii(pText)]));
  pStamp := Copy(pText, 1, VAt - 1);
  pZone := Copy(pText, VAt + 1, MaxInt);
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

function PmValueOfCsv(const pColumn: TPipeModColumn; const pField: TPipeModCsvField): TPipeModValue;
var
  VInt: Int64;
  VText, VStamp, VZone: string;
  VEncoding: TBase64Encoding;
begin
  if pField.IsNull then
    Exit(TPipeModValue.Null);
  VText := pField.Text;
  Result := Default(TPipeModValue);
  case pColumn.Wire of
    pwUnsupported:
      raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('column %s has no wire type',
        [PmAscii(pColumn.Name)])).At('', pColumn.Name, -1, -1);
    pwBool:
      if SameText(VText, TRUE_TEXT) or (VText = '1') then
        Result.AsInt := 1
      else if SameText(VText, FALSE_TEXT) or (VText = '0') then
        Result.AsInt := 0
      else
        raise RowError(pColumn.Name, Format('column %s: "%s" is not True / False', [PmAscii(pColumn.Name),
          PmAscii(VText)]));
    pwI16, pwI32, pwI64:
      begin
        if not TryStrToInt64(VText, VInt) or ((pColumn.Wire = pwI16) and ((VInt < Low(Smallint)) or
          (VInt > High(Smallint)))) or ((pColumn.Wire = pwI32) and ((VInt < Low(Integer)) or (VInt > High(Integer)))) then
          raise RowError(pColumn.Name, Format('column %s: "%s" is not an %s', [PmAscii(pColumn.Name), PmAscii(VText),
            PmWireName(pColumn.Wire)]));
        Result.AsInt := VInt;
      end;
    pwF32:
      Result.AsFloat := Single(ParseFloat(pColumn.Name, VText)); { the f32 value, as the wire carries it }
    pwF64:
      Result.AsFloat := ParseFloat(pColumn.Name, VText);
    pwDec:
      begin
        if (VText = '') or (Length(VText) > High(Word)) then
          raise RowError(pColumn.Name, Format('column %s: "%s" is not a decimal', [PmAscii(pColumn.Name),
            PmAscii(VText)]));
        for var VChar in VText do
          if not CharInSet(VChar, ['0'..'9', '-', '+', '.', 'E', 'e']) then
            raise RowError(pColumn.Name, Format('column %s: "%s" is not a decimal', [PmAscii(pColumn.Name),
              PmAscii(VText)]));
        Result.AsText := VText;
      end;
    pwText, pwMemo:
      Result.AsText := VText;
    pwDate:
      Result.Days := ParseDate(pColumn.Name, VText);
    pwTime:
      Result.TimeUnits := ParseTime(pColumn.Name, VText);
    pwTs:
      begin
        Result.Days := ParseDate(pColumn.Name, Copy(VText, 1, DATE_LEN));
        if (Length(VText) <= DATE_LEN + 1) or (VText[DATE_LEN + 1] <> ' ') then
          raise RowError(pColumn.Name, Format('column %s: "%s" is not a timestamp', [PmAscii(pColumn.Name),
            PmAscii(VText)]));
        Result.TimeUnits := ParseTime(pColumn.Name, Copy(VText, DATE_LEN + 2, MaxInt));
      end;
    pwTsTz:
      begin
        SplitZone(pColumn.Name, VText, VStamp, VZone);
        Result.Days := ParseDate(pColumn.Name, Copy(VStamp, 1, DATE_LEN));
        if (Length(VStamp) <= DATE_LEN + 1) or (VStamp[DATE_LEN + 1] <> ' ') then
          raise RowError(pColumn.Name, Format('column %s: "%s" is not a zoned timestamp', [PmAscii(pColumn.Name),
            PmAscii(VText)]));
        Result.TimeUnits := ParseTime(pColumn.Name, Copy(VStamp, DATE_LEN + 2, MaxInt));
        Result.Zone := VZone;
      end;
    pwTimeTz:
      begin
        SplitZone(pColumn.Name, VText, VStamp, VZone);
        Result.TimeUnits := ParseTime(pColumn.Name, VStamp);
        Result.Zone := VZone;
      end;
    pwBytes, pwBlob:
      begin
        if not VText.StartsWith(PM_CSV_BASE64) then
          raise RowError(pColumn.Name, Format('column %s: a binary field must start with "%s"',
            [PmAscii(pColumn.Name), PM_CSV_BASE64]));
        VEncoding := TBase64Encoding.Create(0);
        try
          try
            Result.AsBytes := VEncoding.DecodeStringToBytes(Copy(VText, Length(PM_CSV_BASE64) + 1, MaxInt));
          except
            on E: Exception do
              raise RowError(pColumn.Name, Format('column %s: bad base64 (%s)', [PmAscii(pColumn.Name),
                PmAscii(E.Message)]));
          end;
        finally
          VEncoding.Free;
        end;
      end;
  end;
end;

end.
