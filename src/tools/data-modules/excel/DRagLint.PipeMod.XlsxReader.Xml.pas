unit DRagLint.PipeMod.XlsxReader.Xml;

{ drag-lint 2.2 lane D02 (SPEC-PIPEMOD 8.4): the forward-only XML pull reader the .xlsx reader runs over each
  part of the package. Pure Object Pascal (no MSXML, no COM): one buffered pass over a TStream, one token at a
  time, nothing of the document kept but the current token. Enough XML for SpreadsheetML: elements, attributes,
  character data, the five named entities, numeric character references, CDATA, comments, processing
  instructions and a DOCTYPE without an internal subset. Names are reported as LOCAL names (the prefix is
  dropped), because writers differ in the prefix they bind to the SpreadsheetML namespace ("x:" or none). }

interface

uses
  System.SysUtils,
  System.Classes;

type
  /// <summary>The kind of the token the reader stands on.</summary>
  TXlsxXmlToken = (xtNone, xtStart, xtEnd, xtText, xtEof);

  /// <summary>Malformed XML in a package part.</summary>
  EXlsxXml = class(Exception);

  /// <summary>Forward-only XML pull reader over a stream (UTF-8 input, UnicodeString output).</summary>
  /// <remarks>
  /// Ownership: the reader frees the source stream only when created with pOwnsSource = True.
  /// An empty element (&lt;a/&gt;) is ONE xtStart token with IsEmptyElement = True; no xtEnd follows it.
  /// Attribute values and text are entity-decoded. Not thread-safe.
  /// </remarks>
  TXlsxXmlReader = class
  private
    FSource: TStream;
    FOwnsSource: Boolean;
    FBuf: TBytes;
    FPos: Integer;
    FLen: Integer;
    FEof: Boolean;
    FToken: TXlsxXmlToken;
    FLocalName: string;
    FIsEmptyElement: Boolean;
    FText: string;
    FDepth: Integer;
    FAttrNames: TArray<string>;
    FAttrValues: TArray<string>;
    FAttrCount: Integer;
    FAcc: TBytes;
    FAccLen: Integer;
    function Fill: Boolean;
    function PeekByte(out pByte: Byte): Boolean;
    function ReadByte: Byte;
    procedure AccByte(pByte: Byte);
    procedure AccCodePoint(pCode: Cardinal);
    function TakeAcc: string;
    procedure ReadEntity;
    function ReadName: string;
    procedure SkipSpaces;
    procedure SkipPast(const pTerminator: RawByteString);
    procedure ReadStartTag;
    procedure ReadEndTag;
    procedure ReadMarkup;
    procedure ReadText;
    procedure ReadCData;
    procedure AddAttr(const pName, pValue: string);
  public
    /// <summary>Starts a reader over pSource (read from its current position to its end).</summary>
    /// <param name="pSource">UTF-8 XML; must not be nil.</param>
    /// <param name="pOwnsSource">True: Destroy frees pSource.</param>
    constructor Create(pSource: TStream; pOwnsSource: Boolean);
    /// <summary>Frees the source when owned.</summary>
    destructor Destroy; override;
    /// <summary>Moves to the next token.</summary>
    /// <returns>The token; xtEof at the end of the stream (and on every later call).</returns>
    /// <exception cref="EXlsxXml">The bytes are not well-formed enough to tokenize.</exception>
    function Next: TXlsxXmlToken;
    /// <summary>The value of an attribute of the current start tag, by local name.</summary>
    /// <param name="pLocalName">Local name (prefix dropped), case-sensitive.</param>
    /// <param name="pDefault">Returned when the attribute is absent.</param>
    /// <returns>The decoded value, or pDefault.</returns>
    function Attr(const pLocalName: string; const pDefault: string = ''): string;
    /// <summary>True when the current start tag carries the attribute.</summary>
    /// <param name="pLocalName">Local name (prefix dropped), case-sensitive.</param>
    /// <param name="pValue">The decoded value when found.</param>
    /// <returns>True when found.</returns>
    function TryAttr(const pLocalName: string; out pValue: string): Boolean;
    /// <summary>Standing on a start tag: the concatenated character data up to its end tag (nested tags skipped,
    /// their text kept). Leaves the reader on that end tag (or on the start tag of an empty element).</summary>
    /// <returns>The text ('' for an empty element).</returns>
    function ReadElementText: string;
    /// <summary>Standing on a start tag: skips to its matching end tag (nothing to do for an empty element).</summary>
    procedure SkipElement;
    /// <summary>The current token.</summary>
    property Token: TXlsxXmlToken read FToken;
    /// <summary>Local name of the current start / end tag.</summary>
    property LocalName: string read FLocalName;
    /// <summary>True when the current start tag is an empty element.</summary>
    property IsEmptyElement: Boolean read FIsEmptyElement;
    /// <summary>The decoded character data of the current text token.</summary>
    property Text: string read FText;
    /// <summary>Open elements around the current token (a start tag counts itself unless it is empty).</summary>
    property Depth: Integer read FDepth;
  end;

/// <summary>Decodes the OOXML ST_Xstring escapes (_xHHHH_ = one UTF-16 code unit; _x005F_ escapes an underscore).
/// </summary>
/// <param name="pText">Text as stored in a t / v element.</param>
/// <returns>The text with every escape replaced.</returns>
function XlsxUnescapeXString(const pText: string): string;

implementation

uses
  System.Math,
  System.Character,
  System.StrUtils;

const
  BUF_SIZE = 65536;
  ACC_START = 256;
  ENTITY_MAX = 12;
  HEX_DIGITS_X = 4;
  XESC_LEN = 7;
  ATTR_GROW = 8;
  MAX_CODE_POINT = $10FFFF;
  SURROGATE_FIRST = $D800;
  SURROGATE_LAST = $DFFF;
  NAMED_ENTITIES: array[0..4] of string = ('lt', 'gt', 'amp', 'quot', 'apos');
  NAMED_ENTITY_CHARS: array[0..4] of AnsiChar = ('<', '>', '&', '"', '''');

constructor TXlsxXmlReader.Create(pSource: TStream; pOwnsSource: Boolean);
begin
  inherited Create;
  if pSource = nil then
    raise EArgumentNilException.Create('TXlsxXmlReader.Create: pSource is nil');
  FSource := pSource;
  FOwnsSource := pOwnsSource;
  SetLength(FBuf, BUF_SIZE);
  SetLength(FAcc, ACC_START);
end;

destructor TXlsxXmlReader.Destroy;
begin
  if FOwnsSource then
    FSource.Free;
  inherited;
end;

function TXlsxXmlReader.Fill: Boolean;
begin
  if FEof then
    Exit(False);
  FLen := FSource.Read(FBuf[0], BUF_SIZE);
  FPos := 0;
  if FLen <= 0 then
  begin
    FLen := 0;
    FEof := True;
  end;
  Result := FLen > 0;
end;

function TXlsxXmlReader.PeekByte(out pByte: Byte): Boolean;
begin
  pByte := 0;
  if (FPos >= FLen) and not Fill then
    Exit(False);
  pByte := FBuf[FPos];
  Result := True;
end;

function TXlsxXmlReader.ReadByte: Byte;
begin
  if (FPos >= FLen) and not Fill then
    raise EXlsxXml.Create('unexpected end of the XML part');
  Result := FBuf[FPos];
  Inc(FPos);
end;

procedure TXlsxXmlReader.AccByte(pByte: Byte);
begin
  if FAccLen >= Length(FAcc) then
    SetLength(FAcc, Length(FAcc) * 2);
  FAcc[FAccLen] := pByte;
  Inc(FAccLen);
end;

procedure TXlsxXmlReader.AccCodePoint(pCode: Cardinal);
var
  VByte: Byte;
  VChars: string;
begin
  if (pCode > MAX_CODE_POINT) or InRange(pCode, SURROGATE_FIRST, SURROGATE_LAST) then
    raise EXlsxXml.CreateFmt('character reference &#%u; is not a Unicode scalar value', [pCode]);
  VChars := Char.ConvertFromUtf32(UCS4Char(pCode));
  for VByte in TEncoding.UTF8.GetBytes(VChars) do
    AccByte(VByte);
end;

function TXlsxXmlReader.TakeAcc: string;
begin
  if FAccLen = 0 then
    Exit('');
  Result := TEncoding.UTF8.GetString(FAcc, 0, FAccLen);
  FAccLen := 0;
end;

procedure TXlsxXmlReader.ReadEntity;
var
  VChars: array[0..ENTITY_MAX] of Char;
  VLen: Integer;
  VName: string;
  VByte: Byte;
  VNamed: Integer;
begin
  { the '&' is consumed; read up to ';' }
  VLen := 0;
  repeat
    VByte := ReadByte;
    if VByte = Ord(';') then
      Break;
    VChars[VLen] := Char(VByte);
    Inc(VLen);
  until VLen > ENTITY_MAX - 1;
  SetString(VName, PChar(@VChars[0]), VLen);
  VNamed := IndexStr(VName, NAMED_ENTITIES);
  if VNamed >= 0 then
    AccByte(Ord(NAMED_ENTITY_CHARS[VNamed]))
  else if VName.StartsWith('#x') or VName.StartsWith('#X') then
    AccCodePoint(StrToUIntDef('$' + Copy(VName, Length('#x') + 1, MaxInt), 0))
  else if VName.StartsWith('#') then
    AccCodePoint(StrToUIntDef(Copy(VName, Length('#') + 1, MaxInt), 0))
  else
    raise EXlsxXml.CreateFmt('unknown XML entity &%s;', [VName]);
end;

function TXlsxXmlReader.ReadName: string;
var
  VByte: Byte;
begin
  { only called between values, so the accumulator is free }
  FAccLen := 0;
  while PeekByte(VByte) do
  begin
    if (VByte <= Ord(' ')) or (VByte = Ord('>')) or (VByte = Ord('/')) or (VByte = Ord('=')) then
      Break;
    AccByte(VByte);
    Inc(FPos);
  end;
  Result := TakeAcc;
end;

procedure TXlsxXmlReader.SkipSpaces;
var
  VByte: Byte;
begin
  while PeekByte(VByte) and (VByte <= Ord(' ')) do
    Inc(FPos);
end;

procedure TXlsxXmlReader.SkipPast(const pTerminator: RawByteString);
var
  VMatched: Integer;
  VByte: Byte;
begin
  VMatched := 0;
  while VMatched < Length(pTerminator) do
  begin
    VByte := ReadByte;
    if VByte = Byte(pTerminator[VMatched + 1]) then
      Inc(VMatched)
    else if VByte = Byte(pTerminator[1]) then
      VMatched := 1
    else
      VMatched := 0;
  end;
end;

procedure TXlsxXmlReader.AddAttr(const pName, pValue: string);
begin
  if FAttrCount >= Length(FAttrNames) then
  begin
    SetLength(FAttrNames, FAttrCount + ATTR_GROW);
    SetLength(FAttrValues, FAttrCount + ATTR_GROW);
  end;
  FAttrNames[FAttrCount] := pName;
  FAttrValues[FAttrCount] := pValue;
  Inc(FAttrCount);
end;

function LocalOf(const pName: string): string;
var
  VColon: Integer;
begin
  VColon := Pos(':', pName);
  Result := if VColon > 0 then Copy(pName, VColon + 1, MaxInt) else pName;
end;

procedure TXlsxXmlReader.ReadStartTag;
var
  VByte: Byte;
  VQuote: Byte;
  VAttr: string;
begin
  FToken := xtStart;
  FLocalName := LocalOf(ReadName);
  if FLocalName = '' then
    raise EXlsxXml.Create('an element without a name');
  FAttrCount := 0;
  FIsEmptyElement := False;
  repeat
    SkipSpaces;
    VByte := ReadByte;
    if VByte = Ord('>') then
      Break;
    if VByte = Ord('/') then
    begin
      if ReadByte <> Ord('>') then
        raise EXlsxXml.CreateFmt('"/" not followed by ">" in <%s>', [FLocalName]);
      FIsEmptyElement := True;
      Break;
    end;
    Dec(FPos);
    VAttr := LocalOf(ReadName);
    SkipSpaces;
    if ReadByte <> Ord('=') then
      raise EXlsxXml.CreateFmt('attribute %s of <%s> has no value', [VAttr, FLocalName]);
    SkipSpaces;
    VQuote := ReadByte;
    if (VQuote <> Ord('"')) and (VQuote <> Ord('''')) then
      raise EXlsxXml.CreateFmt('attribute %s of <%s> is not quoted', [VAttr, FLocalName]);
    FAccLen := 0;
    repeat
      VByte := ReadByte;
      if VByte = VQuote then
        Break;
      if VByte = Ord('&') then
        ReadEntity
      else
        AccByte(VByte);
    until False;
    AddAttr(VAttr, TakeAcc);
  until False;
  if not FIsEmptyElement then
    Inc(FDepth);
end;

procedure TXlsxXmlReader.ReadEndTag;
begin
  FToken := xtEnd;
  FLocalName := LocalOf(ReadName);
  SkipSpaces;
  if ReadByte <> Ord('>') then
    raise EXlsxXml.CreateFmt('end tag </%s> not closed', [FLocalName]);
  Dec(FDepth);
end;

procedure TXlsxXmlReader.ReadCData;
var
  VByte: Byte;
  VBrackets: Integer;
begin
  { '<![CDATA[' consumed; character data up to ']]>' }
  FAccLen := 0;
  VBrackets := 0;
  repeat
    VByte := ReadByte;
    if (VByte = Ord('>')) and (VBrackets >= 2) then
    begin
      Dec(FAccLen, 2);
      Break;
    end;
    VBrackets := if VByte = Ord(']') then VBrackets + 1 else 0;
    AccByte(VByte);
  until False;
  FToken := xtText;
  FText := TakeAcc;
end;

procedure TXlsxXmlReader.ReadMarkup;
const
  CDATA_HEAD = 'CDATA[';
var
  VByte: Byte;
  I: Integer;
begin
  { '<!' consumed }
  VByte := ReadByte;
  if VByte = Ord('-') then
  begin
    if ReadByte <> Ord('-') then
      raise EXlsxXml.Create('malformed comment');
    SkipPast('-->');
    FToken := xtNone;
    Exit;
  end;
  if VByte = Ord('[') then
  begin
    for I := 1 to Length(CDATA_HEAD) do
      if ReadByte <> Ord(CDATA_HEAD[I]) then
        raise EXlsxXml.Create('malformed CDATA section');
    ReadCData;
    Exit;
  end;
  { DOCTYPE and other declarations: no internal subset in a package part }
  SkipPast('>');
  FToken := xtNone;
end;

procedure TXlsxXmlReader.ReadText;
var
  VByte: Byte;
begin
  FAccLen := 0;
  while PeekByte(VByte) and (VByte <> Ord('<')) do
  begin
    Inc(FPos);
    if VByte = Ord('&') then
      ReadEntity
    else
      AccByte(VByte);
  end;
  FToken := xtText;
  FText := TakeAcc;
end;

function TXlsxXmlReader.Next: TXlsxXmlToken;
var
  VByte: Byte;
begin
  FText := '';
  repeat
    if not PeekByte(VByte) then
    begin
      FToken := xtEof;
      Exit(FToken);
    end;
    if VByte <> Ord('<') then
    begin
      ReadText;
      Exit(FToken);
    end;
    Inc(FPos);
    VByte := ReadByte;
    case VByte of
      Ord('/'):
        ReadEndTag;
      Ord('?'):
        begin
          SkipPast('?>');
          FToken := xtNone;
        end;
      Ord('!'):
        ReadMarkup;
    else
      Dec(FPos);
      ReadStartTag;
    end;
  until FToken <> xtNone;
  Result := FToken;
end;

function TXlsxXmlReader.TryAttr(const pLocalName: string; out pValue: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to FAttrCount - 1 do
    if FAttrNames[I] = pLocalName then
    begin
      pValue := FAttrValues[I];
      Exit(True);
    end;
  pValue := '';
  Result := False;
end;

function TXlsxXmlReader.Attr(const pLocalName: string; const pDefault: string): string;
begin
  if not TryAttr(pLocalName, Result) then
    Result := pDefault;
end;

function TXlsxXmlReader.ReadElementText: string;
var
  VStop: Integer;
  VText: TStringBuilder;
begin
  if (FToken <> xtStart) or FIsEmptyElement then
    Exit('');
  VStop := FDepth - 1;
  VText := TStringBuilder.Create;
  try
    while Next <> xtEof do
    begin
      if FToken = xtText then
        VText.Append(FText)
      else if (FToken = xtEnd) and (FDepth = VStop) then
        Break;
    end;
    Result := VText.ToString;
  finally
    VText.Free;
  end;
end;

procedure TXlsxXmlReader.SkipElement;
var
  VStop: Integer;
begin
  if (FToken <> xtStart) or FIsEmptyElement then
    Exit;
  VStop := FDepth - 1;
  while Next <> xtEof do
    if (FToken = xtEnd) and (FDepth = VStop) then
      Break;
end;

function XlsxUnescapeXString(const pText: string): string;
var
  I: Integer;
  VCode: Integer;
  VOut: TStringBuilder;
begin
  if not pText.Contains('_x') then
    Exit(pText);
  VOut := TStringBuilder.Create(Length(pText));
  try
    I := 1;
    while I <= Length(pText) do
    begin
      if (pText[I] = '_') and (I + XESC_LEN - 1 <= Length(pText)) and (pText[I + 1] = 'x')
        and (pText[I + XESC_LEN - 1] = '_')
        and TryStrToInt('$' + Copy(pText, I + 2, HEX_DIGITS_X), VCode) then
      begin
        VOut.Append(Char(VCode));
        Inc(I, XESC_LEN);
      end
      else
      begin
        VOut.Append(pText[I]);
        Inc(I);
      end;
    end;
    Result := VOut.ToString;
  finally
    VOut.Free;
  end;
end;

end.
