unit DRagLint.PipeMod.XlsxReader.Infer;

{ drag-lint 2.2 lane D02 (SPEC-PIPEMOD 8.4): the value rules of the .xlsx reader, kept apart from the package /
  XML plumbing so each rule is testable on its own: which number formats are dates, exact decimal analysis of a
  stored number (never through a Double), Excel serial dates in both date systems, the inference table and the
  per-cell conversion that validates a late cell against the inferred wire type. }

interface

uses
  System.SysUtils,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire;

type
  /// <summary>What a number format shows: not a date, a date, a time of day, or both.</summary>
  TXlsxDateClass = (xdcNone, xdcDate, xdcTime, xdcDateTime);

  /// <summary>The kind of a raw cell as the sheet stores it.</summary>
  TXlsxCellKind = (xckEmpty, xckNumber, xckText, xckBool, xckError, xckIsoDate);

  /// <summary>One raw cell: its stored text, its kind and (for numbers) what its number format shows.</summary>
  TXlsxCell = record
    /// <summary>1-based column index (A = 1).</summary>
    Col: Integer;
    /// <summary>Kind (t= attribute, empty when no value).</summary>
    Kind: TXlsxCellKind;
    /// <summary>The stored text: the v element, the resolved shared / inline string, or the error text.</summary>
    Text: string;
    /// <summary>For xckNumber: what the cell's number format shows.</summary>
    DateClass: TXlsxDateClass;
  end;

  /// <summary>One raw row: the sheet row number and its non-empty cells in column order.</summary>
  TXlsxRawRow = record
    /// <summary>1-based sheet row number.</summary>
    RowNum: Integer;
    /// <summary>Non-empty cells, ascending Col.</summary>
    Cells: TArray<TXlsxCell>;
  end;

  /// <summary>Counts of the value categories of one column over the inference rows.</summary>
  TXlsxColumnTally = record
    /// <summary>Integral numbers within Int64, no date format.</summary>
    Ints: Integer;
    /// <summary>Other numbers, no date format.</summary>
    Decs: Integer;
    /// <summary>Date-formatted whole days.</summary>
    Dates: Integer;
    /// <summary>Time-formatted values below one day.</summary>
    Times: Integer;
    /// <summary>Date-formatted values with a time part (or a date + time format).</summary>
    Stamps: Integer;
    /// <summary>Booleans.</summary>
    Bools: Integer;
    /// <summary>Text cells.</summary>
    Texts: Integer;
    /// <summary>Error cells (#N/A ...): NULL, not counted for the type.</summary>
    Errors: Integer;
    /// <summary>Adds one cell.</summary>
    /// <param name="pCell">The cell (xckEmpty is ignored).</param>
    procedure Add(const pCell: TXlsxCell);
    /// <summary>Cells that count for the type.</summary>
    /// <returns>Ints + Decs + Dates + Times + Stamps + Bools + Texts.</returns>
    function Typed: Integer;
    /// <summary>The wire type of the inference table (SPEC-PIPEMOD 8.4).</summary>
    /// <param name="pMixed">True when the categories mix (the result is then pwText).</param>
    /// <returns>pwI64, pwDec, pwDate, pwTs, pwTime, pwBool or pwText.</returns>
    function Wire(out pMixed: Boolean): TPipeModWireType;
    /// <summary>The category counts for a W_MIXED_COLUMN message, e.g. "3 numeric, 1 text".</summary>
    /// <returns>The non-zero categories, comma separated.</returns>
    function MixText: string;
  end;

/// <summary>Classifies a number format (built-in id, or a custom format code).</summary>
/// <param name="pId">numFmtId of the cell's xf.</param>
/// <param name="pCode">formatCode of a custom numFmt ('' for a built-in id).</param>
/// <returns>xdcNone for General, numbers, text and elapsed-time formats ([h]:mm); otherwise what it shows.</returns>
/// <remarks>Only the first section (before ';') counts; quoted text, backslash escapes, [colour] / [$-locale]
/// blocks and AM/PM markers are ignored. "m" is a minute next to h or s, a month otherwise.</remarks>
function XlsxClassifyNumFmt(pId: Integer; const pCode: string): TXlsxDateClass;

/// <summary>Exact analysis of a stored number (no Double): -?digits(.digits)?([eE][+-]?digits)?</summary>
/// <param name="pText">The stored text.</param>
/// <param name="pIntegral">True when the value is a whole number.</param>
/// <param name="pFitsInt64">True when it is whole and within Int64.</param>
/// <param name="pInt">The value when pFitsInt64.</param>
/// <returns>False when pText is not a number.</returns>
function XlsxAnalyzeNumber(const pText: string; out pIntegral, pFitsInt64: Boolean; out pInt: Int64): Boolean;

/// <summary>An Excel serial date-time as wire days + time units.</summary>
/// <param name="pText">The stored serial (a non-negative number).</param>
/// <param name="p1904">True for the 1904 date system.</param>
/// <param name="pDays">Days since 0001-01-01.</param>
/// <param name="pUnits">100 microsecond units since midnight.</param>
/// <returns>False for a negative / unparsable serial and for the 1900 system's phantom 1900-02-29 (serial 60).
/// </returns>
function XlsxSerialToStamp(const pText: string; p1904: Boolean; out pDays: Int32; out pUnits: Cardinal): Boolean;

/// <summary>True for a date-formatted number cell on the 1900 system's phantom day 1900-02-29 (serial 60).</summary>
/// <param name="pCell">The cell.</param>
/// <param name="p1904">The workbook's date system (always False for 1904).</param>
/// <returns>True when the cell must be delivered as NULL + W_INVALID_DATE.</returns>
function XlsxIsPhantom1900(const pCell: TXlsxCell; p1904: Boolean): Boolean;

/// <summary>An ISO 8601 cell value (t="d") as wire days + time units.</summary>
/// <param name="pText">yyyy-mm-dd, yyyy-mm-ddThh:nn[:ss[.f]] or hh:nn[:ss[.f]].</param>
/// <param name="pDays">Days since 0001-01-01 (0 for a time only).</param>
/// <param name="pUnits">100 microsecond units since midnight.</param>
/// <param name="pClass">xdcDate, xdcTime or xdcDateTime.</param>
/// <returns>False when pText is not one of the forms.</returns>
function XlsxIsoToStamp(const pText: string; out pDays: Int32; out pUnits: Cardinal;
  out pClass: TXlsxDateClass): Boolean;

/// <summary>The text a cell delivers in a text column (lossless).</summary>
/// <param name="pCell">The cell.</param>
/// <param name="p1904">The workbook's date system.</param>
/// <returns>Numbers as stored, date-formatted numbers as ISO 8601, booleans TRUE / FALSE, text as is.</returns>
function XlsxCellText(const pCell: TXlsxCell; p1904: Boolean): string;

/// <summary>Converts one non-empty, non-error cell to a value of the column's wire type.</summary>
/// <param name="pCell">The cell.</param>
/// <param name="pWire">The column's wire type (pwText, pwBool, pwI64, pwDec, pwDate, pwTs, pwTime).</param>
/// <param name="p1904">The workbook's date system.</param>
/// <param name="pLenient">True for a type the conn forced ("types"): numbers fit i64 / dec whatever their format,
/// and plain numbers fit date / ts / time as serials.</param>
/// <param name="pValue">The value when it fits.</param>
/// <returns>False when the cell does not fit pWire (the caller raises E_ROW).</returns>
function XlsxConvertCell(const pCell: TXlsxCell; pWire: TPipeModWireType; p1904, pLenient: Boolean;
  out pValue: TPipeModValue): Boolean;

/// <summary>1-based column index of a cell reference ("C12" -> 3).</summary>
/// <param name="pRef">The r attribute of a c element.</param>
/// <returns>The column, or 0 when pRef has no column letters.</returns>
function XlsxColumnOfRef(const pRef: string): Integer;

/// <summary>Column letters of a 1-based column index (3 -> "C").</summary>
/// <param name="pCol">Column index, at least 1.</param>
/// <returns>The letters.</returns>
function XlsxColumnLetters(pCol: Integer): string;

implementation

uses
  System.Math,
  System.DateUtils;

const
  INT64_DIGITS = 19;
  INT64_MAX_TEXT = '9223372036854775807';
  INT64_MIN_ABS_TEXT = '9223372036854775808';
  UNITS_PER_DAY = Int64(864_000_000);
  UNITS_PER_SECOND = 10000;
  SECONDS_PER_MINUTE = 60;
  SECONDS_PER_HOUR = 3600;
  FRACTION_DIGITS = 4;
  LETTERS = 26;
  PHANTOM_SERIAL = 60;
  ISO_DATE_LEN = 10;
  ISO_TIME_MIN_LEN = 5;
  ISO_YEAR_LEN = 4;
  ISO_PART_LEN = 2;
  ISO_MONTH_POS = 6;
  ISO_DAY_POS = 9;
  ISO_MINUTE_POS = 4;
  ISO_SECOND_SEP_POS = 6;
  ISO_SECOND_POS = 7;
  MAX_HOUR = 23;
  MAX_MINUTE = 59;
  MAX_SECOND = 59;
  DECIMAL_BASE = 10;
  EXPONENT_CAP = 100000;
  { day 0 of each date system as a TDateTime (TDateTime 0 = 1899-12-30) }
  EPOCH_1900 = 0.0;
  EPOCH_1900_EARLY = 1.0;
  EPOCH_1904 = 1462.0;
  { built-in number formats (ECMA-376 part 1, 18.8.30) }
  FMT_DATE_FIRST = 14;
  FMT_DATE_LAST = 17;
  FMT_TIME_FIRST = 18;
  FMT_TIME_LAST = 21;
  FMT_DATETIME = 22;
  FMT_LOCALE_FIRST = 27;
  FMT_LOCALE_LAST = 36;
  FMT_MMSS = 45;
  FMT_MMSS0 = 47;
  FMT_LOCALE2_FIRST = 50;
  FMT_LOCALE2_LAST = 58;

{ ---- number formats ---- }

function XlsxClassifyNumFmt(pId: Integer; const pCode: string): TXlsxDateClass;  // dl:ok cyclomatic-complexity@e786,too-many-exit-points@a682 -- REVIEWED 2026-12-21 v220 D02: one pass over the ECMA-376 number-format grammar (built-in id table, then quoted / escaped / bracketed tokens); splitting it scatters one small grammar
var
  VCode: string;
  VClean: TStringBuilder;
  I: Integer;
  VHasDate: Boolean;
  VHasTime: Boolean;
  VHasMonthOrMinute: Boolean;
  C: Char;
begin
  if pCode = '' then
  begin
    if InRange(pId, FMT_DATE_FIRST, FMT_DATE_LAST) then
      Exit(xdcDate);
    if InRange(pId, FMT_TIME_FIRST, FMT_TIME_LAST) or (pId = FMT_MMSS) or (pId = FMT_MMSS0) then
      Exit(xdcTime);
    if pId = FMT_DATETIME then
      Exit(xdcDateTime);
    if InRange(pId, FMT_LOCALE_FIRST, FMT_LOCALE_LAST) or InRange(pId, FMT_LOCALE2_FIRST, FMT_LOCALE2_LAST) then
      Exit(xdcDate);
    Exit(xdcNone);
  end;
  VCode := LowerCase(pCode);
  VClean := TStringBuilder.Create;
  try
    I := 1;
    while I <= Length(VCode) do
    begin
      C := VCode[I];
      if C = ';' then
        Break;
      if C = '"' then
      begin
        Inc(I);
        while (I <= Length(VCode)) and (VCode[I] <> '"') do
          Inc(I);
      end
      else if (C = '\') or (C = '_') or (C = '*') then
        Inc(I)
      else if C = '[' then
      begin
        { [h] [mm] [ss] = elapsed time: a duration, not a time of day }
        if (I < Length(VCode)) and CharInSet(VCode[I + 1], ['h', 'm', 's']) then
          Exit(xdcNone);
        while (I <= Length(VCode)) and (VCode[I] <> ']') do
          Inc(I);
      end
      else
        VClean.Append(C);
      Inc(I);
    end;
    VCode := StringReplace(StringReplace(VClean.ToString, 'am/pm', '', [rfReplaceAll]), 'a/p', '', [rfReplaceAll]);
  finally
    VClean.Free;
  end;
  if (VCode = 'general') or (VCode = '') then
    Exit(xdcNone);
  VHasTime := VCode.Contains('h') or VCode.Contains('s');
  VHasMonthOrMinute := VCode.Contains('m');
  VHasDate := VCode.Contains('y') or VCode.Contains('d') or VCode.Contains('e')
    or (VHasMonthOrMinute and not VHasTime);
  if VHasDate and VHasTime then
    Result := xdcDateTime
  else if VHasDate then
    Result := xdcDate
  else if VHasTime then
    Result := xdcTime
  else
    Result := xdcNone;
end;

{ ---- exact numbers ---- }

function XlsxAnalyzeNumber(const pText: string; out pIntegral, pFitsInt64: Boolean; out pInt: Int64): Boolean;  // dl:ok cyclomatic-complexity@91ab,too-many-exit-points@2e3e -- REVIEWED 2026-12-21 v220 D02: a hand-written scanner of the number grammar -?d(.d)?(e[+-]d)? with an exact (no Double) Int64 fit; each exit is one grammar rejection
var
  I: Integer;
  VNeg: Boolean;
  VDigits: string;
  VFracLen: Integer;
  VExp: Integer;
  VExpNeg: Boolean;
  VExpDigits: Integer;
  VMant: Boolean;
  VLimit: string;
  VStart: Integer;
begin
  pIntegral := False;
  pFitsInt64 := False;
  pInt := 0;
  I := 1;
  VNeg := False;
  if (I <= Length(pText)) and CharInSet(pText[I], ['-', '+']) then
  begin
    VNeg := pText[I] = '-';
    Inc(I);
  end;
  VStart := I;
  while (I <= Length(pText)) and CharInSet(pText[I], ['0'..'9']) do
    Inc(I);
  VDigits := Copy(pText, VStart, I - VStart);
  VFracLen := 0;
  if (I <= Length(pText)) and (pText[I] = '.') then
  begin
    Inc(I);
    VStart := I;
    while (I <= Length(pText)) and CharInSet(pText[I], ['0'..'9']) do
      Inc(I);
    VFracLen := I - VStart;
    VDigits := VDigits + Copy(pText, VStart, VFracLen);
  end;
  VMant := VDigits <> '';
  if not VMant then
    Exit(False);
  VExp := 0;
  if (I <= Length(pText)) and CharInSet(pText[I], ['e', 'E']) then
  begin
    Inc(I);
    VExpNeg := False;
    if (I <= Length(pText)) and CharInSet(pText[I], ['-', '+']) then
    begin
      VExpNeg := pText[I] = '-';
      Inc(I);
    end;
    VExpDigits := 0;
    while (I <= Length(pText)) and CharInSet(pText[I], ['0'..'9']) do
    begin
      if VExp < EXPONENT_CAP then
        VExp := VExp * DECIMAL_BASE + Ord(pText[I]) - Ord('0');
      Inc(VExpDigits);
      Inc(I);
    end;
    if VExpDigits = 0 then
      Exit(False);
    if VExpNeg then
      VExp := -VExp;
  end;
  if I <= Length(pText) then
    Exit(False);
  Result := True;
  { value = VDigits * 10^(VExp - VFracLen); strip leading zeros and trailing zeros (raising the exponent) }
  VExp := VExp - VFracLen;
  while (Length(VDigits) > 1) and (VDigits[1] = '0') do
    Delete(VDigits, 1, 1);
  if VDigits = '0' then
  begin
    pIntegral := True;
    pFitsInt64 := True;
    Exit;
  end;
  while (Length(VDigits) > 1) and (VDigits[Length(VDigits)] = '0') do
  begin
    Delete(VDigits, Length(VDigits), 1);
    Inc(VExp);
  end;
  if VExp < 0 then
    Exit;
  pIntegral := True;
  if Length(VDigits) + VExp > INT64_DIGITS then
    Exit;
  VDigits := VDigits + StringOfChar('0', VExp);
  if Length(VDigits) = INT64_DIGITS then
  begin
    VLimit := if VNeg then INT64_MIN_ABS_TEXT else INT64_MAX_TEXT;
    if VDigits > VLimit then
      Exit;
  end;
  pFitsInt64 := True;
  pInt := StrToInt64(if VNeg then '-' + VDigits else VDigits);
end;

{ ---- dates ---- }

function XlsxSerialToStamp(const pText: string; p1904: Boolean; out pDays: Int32; out pUnits: Cardinal): Boolean;
var
  VSerial: Double;
  VWhole: Int64;
  VUnits: Int64;
  VBase: TDateTime;
begin
  pDays := 0;
  pUnits := 0;
  if not TryStrToFloat(pText, VSerial, TFormatSettings.Invariant) or (VSerial < 0) then
    Exit(False);
  VWhole := Trunc(VSerial);
  VUnits := Round((VSerial - VWhole) * UNITS_PER_DAY);
  if VUnits >= UNITS_PER_DAY then
  begin
    Inc(VWhole);
    Dec(VUnits, UNITS_PER_DAY);
  end;
  if p1904 then
    VBase := EPOCH_1904
  else if VWhole = PHANTOM_SERIAL then
    Exit(False)
  else if VWhole < PHANTOM_SERIAL then
    VBase := EPOCH_1900_EARLY
  else
    VBase := EPOCH_1900;
  pDays := PmDaysOf(VBase) + Int32(VWhole);
  pUnits := Cardinal(VUnits);
  Result := True;
end;

function XlsxIsPhantom1900(const pCell: TXlsxCell; p1904: Boolean): Boolean;
var
  VSerial: Double;
begin
  Result := not p1904 and (pCell.Kind = xckNumber) and (pCell.DateClass <> xdcNone)
    and TryStrToFloat(pCell.Text, VSerial, TFormatSettings.Invariant) and (Trunc(VSerial) = PHANTOM_SERIAL);
end;

function ParseIsoTime(const pText: string; out pUnits: Cardinal): Boolean;
var
  VH, VN, VS: Integer;
  VFrac: string;
  VDot: Integer;
begin
  pUnits := 0;
  if (Length(pText) < ISO_TIME_MIN_LEN) or (pText[3] <> ':') then
    Exit(False);
  if not TryStrToInt(Copy(pText, 1, ISO_PART_LEN), VH) or not TryStrToInt(Copy(pText, ISO_MINUTE_POS, ISO_PART_LEN), VN) then
    Exit(False);
  VS := 0;
  VFrac := '';
  if Length(pText) > ISO_TIME_MIN_LEN then
  begin
    if (pText[ISO_SECOND_SEP_POS] <> ':') or not TryStrToInt(Copy(pText, ISO_SECOND_POS, ISO_PART_LEN), VS) then
      Exit(False);
    VDot := Pos('.', pText);
    if VDot > 0 then
      VFrac := Copy(Copy(pText, VDot + 1, MaxInt) + '0000', 1, FRACTION_DIGITS);
  end;
  if (VH > MAX_HOUR) or (VN > MAX_MINUTE) or (VS > MAX_SECOND) then
    Exit(False);
  pUnits := Cardinal((VH * SECONDS_PER_HOUR + VN * SECONDS_PER_MINUTE + VS) * UNITS_PER_SECOND
    + StrToIntDef(VFrac, 0));
  Result := True;
end;

function XlsxIsoToStamp(const pText: string; out pDays: Int32; out pUnits: Cardinal;
  out pClass: TXlsxDateClass): Boolean;
var
  VY, VM, VD: Integer;
  VDate: TDateTime;
  VTime: string;
begin
  pDays := 0;
  pUnits := 0;
  pClass := xdcNone;
  if (Length(pText) >= ISO_DATE_LEN) and (pText[5] = '-') and (pText[8] = '-') then
  begin
    if not TryStrToInt(Copy(pText, 1, ISO_YEAR_LEN), VY) or not TryStrToInt(Copy(pText, ISO_MONTH_POS, ISO_PART_LEN), VM)
      or not TryStrToInt(Copy(pText, ISO_DAY_POS, ISO_PART_LEN), VD) or not TryEncodeDate(VY, VM, VD, VDate) then
      Exit(False);
    pDays := PmDaysOf(VDate);
    VTime := Copy(pText, ISO_DATE_LEN + 2, MaxInt);
    if Length(pText) = ISO_DATE_LEN then
    begin
      pClass := xdcDate;
      Exit(True);
    end;
    if not CharInSet(pText[ISO_DATE_LEN + 1], ['T', ' ']) then
      Exit(False);
    if (VTime <> '') and CharInSet(VTime[Length(VTime)], ['Z', 'z']) then
      Delete(VTime, Length(VTime), 1);
    if not ParseIsoTime(VTime, pUnits) then
      Exit(False);
    pClass := xdcDateTime;
    Exit(True);
  end;
  Result := ParseIsoTime(pText, pUnits);
  if Result then
    pClass := xdcTime;
end;

function StampText(pDays: Int32; pUnits: Cardinal; pClass: TXlsxDateClass): string;
var
  VSecs: Cardinal;
  VFrac: Cardinal;
  VTime: string;
begin
  VSecs := pUnits div UNITS_PER_SECOND;
  VFrac := pUnits mod UNITS_PER_SECOND;
  VTime := Format('%.2d:%.2d:%.2d', [VSecs div SECONDS_PER_HOUR, (VSecs div SECONDS_PER_MINUTE) mod SECONDS_PER_MINUTE,
    VSecs mod SECONDS_PER_MINUTE]);
  if VFrac <> 0 then
  begin
    VTime := VTime + '.' + Format('%.4d', [VFrac]);
    while VTime[Length(VTime)] = '0' do
      Delete(VTime, Length(VTime), 1);
  end;
  case pClass of
    xdcDate:
      Result := FormatDateTime('yyyy-mm-dd', PmDateTimeOf(pDays, 0));
    xdcTime:
      Result := VTime;
  else
    Result := FormatDateTime('yyyy-mm-dd', PmDateTimeOf(pDays, 0)) + ' ' + VTime;
  end;
end;

{ ---- tally / inference ---- }

function BelowOneDay(const pText: string): Boolean;
var
  VSerial: Double;
begin
  Result := TryStrToFloat(pText, VSerial, TFormatSettings.Invariant) and (VSerial >= 0) and (VSerial < 1);
end;

function NumberClass(const pCell: TXlsxCell; out pIntegral, pFits: Boolean): Boolean;
var
  VInt: Int64;
begin
  Result := XlsxAnalyzeNumber(pCell.Text, pIntegral, pFits, VInt);
end;

procedure TXlsxColumnTally.Add(const pCell: TXlsxCell);
var
  VIntegral: Boolean;
  VFits: Boolean;
  VDays: Int32;
  VUnits: Cardinal;
  VClass: TXlsxDateClass;
begin
  case pCell.Kind of
    xckNumber:
      begin
        if NumberClass(pCell, VIntegral, VFits) then
          case pCell.DateClass of
            xdcNone:
              if VFits then
                Inc(Ints)
              else
                Inc(Decs);
            xdcDate:
              if VIntegral then
                Inc(Dates)
              else
                Inc(Stamps);
            xdcTime:
              if BelowOneDay(pCell.Text) then
                Inc(Times)
              else
                Inc(Stamps);
          else
            Inc(Stamps);
          end
        else
          Inc(Texts);
      end;
    xckText:
      Inc(Texts);
    xckBool:
      Inc(Bools);
    xckError:
      Inc(Errors);
    xckIsoDate:
      if not XlsxIsoToStamp(pCell.Text, VDays, VUnits, VClass) then
        Inc(Texts)
      else if VClass = xdcDate then
        Inc(Dates)
      else if VClass = xdcTime then
        Inc(Times)
      else
        Inc(Stamps);
  else
    { xckEmpty: NULL, no vote }
  end;
end;

function TXlsxColumnTally.Typed: Integer;
begin
  Result := Ints + Decs + Dates + Times + Stamps + Bools + Texts;
end;

function TXlsxColumnTally.Wire(out pMixed: Boolean): TPipeModWireType;
var
  VAll: Integer;
begin
  pMixed := False;
  VAll := Typed;
  if (VAll = 0) or (Texts = VAll) then
    Exit(pwText);
  if Bools = VAll then
    Exit(pwBool);
  if Ints + Decs = VAll then
    Exit(if Decs = 0 then pwI64 else pwDec);
  if Dates + Times + Stamps = VAll then
  begin
    if (Stamps > 0) or ((Dates > 0) and (Times > 0)) then
      Exit(pwTs);
    Exit(if Dates > 0 then pwDate else pwTime);
  end;
  pMixed := True;
  Result := pwText;
end;

function TXlsxColumnTally.MixText: string;

  procedure Part(pCount: Integer; const pWhat: string);
  begin
    if pCount = 0 then
      Exit;
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + IntToStr(pCount) + ' ' + pWhat;
  end;

begin
  Result := '';
  Part(Ints + Decs, 'numeric');
  Part(Dates + Times + Stamps, 'date');
  Part(Bools, 'boolean');
  Part(Texts, 'text');
end;

{ ---- conversion ---- }

function XlsxCellText(const pCell: TXlsxCell; p1904: Boolean): string;
var
  VDays: Int32;
  VUnits: Cardinal;
  VClass: TXlsxDateClass;
begin
  case pCell.Kind of
    xckBool:
      Result := if pCell.Text = '1' then 'TRUE' else 'FALSE';
    xckNumber:
      if (pCell.DateClass <> xdcNone) and XlsxSerialToStamp(pCell.Text, p1904, VDays, VUnits) then
      begin
        VClass := pCell.DateClass;
        if (VClass = xdcDate) and (VUnits <> 0) then
          VClass := xdcDateTime;
        if (VClass = xdcTime) and (StrToFloatDef(pCell.Text, 0, TFormatSettings.Invariant) >= 1) then
          VClass := xdcDateTime;
        Result := StampText(VDays, VUnits, VClass);
      end
      else
        Result := pCell.Text;
  else
    Result := pCell.Text;
  end;
end;

function XlsxConvertCell(const pCell: TXlsxCell; pWire: TPipeModWireType; p1904, pLenient: Boolean;  // dl:ok cyclomatic-complexity@68a7 -- REVIEWED 2026-12-21 v220 D02: the fit table of SPEC-PIPEMOD 8.4 (seven wire types x six cell kinds) in one case, so a reader sees every rule side by side
  out pValue: TPipeModValue): Boolean;
var
  VIntegral: Boolean;
  VFits: Boolean;
  VInt: Int64;
  VDays: Int32;
  VUnits: Cardinal;
  VClass: TXlsxDateClass;
  VIsNumber: Boolean;
  VDateLike: Boolean;
begin
  pValue := TPipeModValue.Null;
  if pWire = pwText then
  begin
    pValue := TPipeModValue.OfText(XlsxCellText(pCell, p1904));
    Exit(True);
  end;
  Result := False;
  VIsNumber := (pCell.Kind = xckNumber) and XlsxAnalyzeNumber(pCell.Text, VIntegral, VFits, VInt);
  case pWire of
    pwBool:
      if pCell.Kind = xckBool then
      begin
        pValue := TPipeModValue.OfBool(pCell.Text = '1');
        Result := True;
      end;
    pwI64:
      if VIsNumber and VFits and (pLenient or (pCell.DateClass = xdcNone)) then
      begin
        pValue := TPipeModValue.OfInt(VInt);
        Result := True;
      end;
    pwDec:
      if VIsNumber and (pLenient or (pCell.DateClass = xdcNone)) then
      begin
        pValue := TPipeModValue.OfText(pCell.Text);
        Result := True;
      end;
    pwDate, pwTs, pwTime:
      begin
        if pCell.Kind = xckIsoDate then
        begin
          if not XlsxIsoToStamp(pCell.Text, VDays, VUnits, VClass) then
            Exit(False);
        end
        else
        begin
          VDateLike := VIsNumber and (pLenient or (pCell.DateClass <> xdcNone));
          if not VDateLike or not XlsxSerialToStamp(pCell.Text, p1904, VDays, VUnits) then
            Exit(False);
          VClass := if pCell.DateClass = xdcNone then xdcDateTime else pCell.DateClass;
        end;
        case pWire of
          pwDate:
            Result := (VUnits = 0) and (VClass <> xdcTime);
          pwTime:
            Result := if pCell.Kind = xckIsoDate then VClass = xdcTime
              else (pLenient or (VClass = xdcTime)) and BelowOneDay(pCell.Text);
        else
          Result := True;
        end;
        if not Result then
          Exit;
        case pWire of
          pwDate:
            pValue := TPipeModValue.OfStamp(VDays, 0);
          pwTime:
            pValue := TPipeModValue.OfStamp(0, VUnits);
        else
          pValue := TPipeModValue.OfStamp(VDays, VUnits);
        end;
      end;
  else
    Result := False;
  end;
end;

{ ---- references ---- }

function XlsxColumnOfRef(const pRef: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(pRef) do
  begin
    if not CharInSet(UpCase(pRef[I]), ['A'..'Z']) then
      Break;
    Result := Result * LETTERS + Ord(UpCase(pRef[I])) - Ord('A') + 1;
  end;
end;

function XlsxColumnLetters(pCol: Integer): string;
var
  VCol: Integer;
begin
  Result := '';
  VCol := pCol;
  while VCol > 0 do
  begin
    Result := Char(Ord('A') + (VCol - 1) mod LETTERS) + Result;
    VCol := (VCol - 1) div LETTERS;
  end;
end;

end.
