unit DRagLint.Refactor.DfmValueEdit;

{ drag-lint 2.8 -- lane FONTREPL28: changes single string and integer values, since 2.11 also names, of a .dfm and no other byte.

  Text form: the bytes of the value are replaced; encoding, line ends and layout of the file stay. Binary form: the value is
  replaced inside the component stream, the resource header (when there is one) gets the new size. The stream is walked here
  instead of being converted to text and back, because the RTL does not give back the same bytes for many forms of older Delphi
  versions (97 of 696 real files). The RTL is the judge of the result: the text form of the new stream must be the text form of
  the old one with the same values changed. }

interface

uses
  System.SysUtils;

type
  /// <summary>One value to change.</summary>
  TDfmValueEdit = record
    /// <summary>1-based line of the property; for a binary form the line of its text form.</summary>
    Line: Integer;
    /// <summary>The property as the .dfm writes it (Title.Font.Name).</summary>
    Prop: string;
    /// <summary>The value the file must have now: the decoded string, or the digits.</summary>
    OldValue: string;
    /// <summary>The new value.</summary>
    NewValue: string;
    /// <summary>True for an integer property.</summary>
    IsNumber: Boolean;
    /// <summary>True when the new value is a name such as clWindow; the old one is a name or a number, as the text form writes it.</summary>
    IsWord: Boolean;
  end;

  /// <summary>The file cannot be changed as asked; the message says why, without the file name.</summary>
  EDfmValueEdit = class(Exception);

/// <summary>The bytes of a .dfm with some values changed.</summary>
/// <param name="pBytes">The content of the file, text or binary.</param>
/// <param name="pEdits">The values, in any order, each property once.</param>
/// <returns>The new content in the same form. Bytes outside the changed values are the same, apart from the size in the
/// resource header of a binary form.</returns>
/// <exception cref="EDfmValueEdit">A value is not where the edit says, the stream is damaged, or Delphi could not read the
/// result.</exception>
/// <remarks>Pure: reads and writes no file.</remarks>
function EditDfmValues(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>): TBytes;

implementation

uses
  System.Classes
, System.Math
, System.Generics.Collections
, System.Generics.Defaults
, DRagLint.Core.Encoding
, DRagLint.FieldRepo.DfmWrite // dl:unit DRagLint.FieldRepo.DfmWrite accepted -- the two RTL conversions with one error text, shared with the repository writer
, DRagLint.Report.FontCode
, DRagLint.Report.FormSource
  ;

const
  RESOURCE_BYTE = $FF;
  SIGNATURE = 'TPF0';
  SIGNATURE_SCAN = 1024; { a resource header is shorter }
  PREFIX_MARK = $F0;
  FLAG_CHILD_POS = $02;
  QUOTE = Ord('''');
  LAST_BLANK = Ord(' ');
  LINE_FEED = 10;
  EXTENDED_SIZE = 10;
  WIDE_CHAR_SIZE = 2;

type
  { a stretch of the old bytes and what takes its place }
  TPatch = record
    Start, Finish: Integer;
    Bytes: TBytes;
  end;

function Ascii(const pText: string): TBytes;
begin
  Result:= TEncoding.ASCII.GetBytes(pText);
end;

function Patched(const pBytes: TBytes; const pPatches: TArray<TPatch>): TBytes;
begin
  var Sorted:= Copy(pPatches);
  TArray.Sort<TPatch>(Sorted, TComparer<TPatch>.Construct(
    function(const pA, pB: TPatch): Integer
    begin
      Result:= CompareValue(pA.Start, pB.Start);
    end));
  Result:= nil;
  var At:= 0;
  for var Patch in Sorted do
  begin
    if Patch.Start < At then
      raise EDfmValueEdit.Create('two changes meet in one value');
    Result:= Result + Copy(pBytes, At, Patch.Start - At) + Patch.Bytes;
    At:= Patch.Finish;
  end;
  Result:= Result + Copy(pBytes, At, Length(pBytes) - At);
end;

procedure RefuseValue(const pEdit: TDfmValueEdit; const pWhy: string);  // dl:ok noreturn-contract@1b5e -- REVIEWED 2026-12-25 INT28: every caller uses it as its last statement; the name says it refuses
begin
  raise EDfmValueEdit.CreateFmt('line %d, %s: %s', [pEdit.Line, pEdit.Prop, pWhy]);
end;

{ ---------- text ---------- }

type
  TDfmText = record
  private
    FBytes: TBytes;
    FLines: TArray<Integer>; { the offset of each line }
    function At(pPos: Integer): Integer;
    procedure SkipBlanks(var pPos: Integer);
    function SkipSegment(var pPos: Integer): Boolean;
    function ValueStart(pLine: Integer; const pProp: string): Integer;
    function ValueFinish(pStart: Integer; const pEdit: TDfmValueEdit): Integer;
  public
    constructor Create(const pBytes: TBytes);
    { how many lines before and with pLine set a property of this name; pLine = 0 counts the whole form }
    function Ordinal(pLine: Integer; const pProp: string): Integer;
    function Apply(const pEdits: TArray<TDfmValueEdit>): TBytes;
  end;

constructor TDfmText.Create(const pBytes: TBytes);
begin
  FBytes:= pBytes;
  var Lines:= TList<Integer>.Create;
  try
    Lines.Add(0);
    for var I:= 0 to High(pBytes) do
      if pBytes[I] = LINE_FEED then
        Lines.Add(I + 1);
    FLines:= Lines.ToArray;
  finally
    Lines.Free;
  end;
end;

function TDfmText.At(pPos: Integer): Integer;
begin
  Result:= if InRange(pPos, 0, High(FBytes)) then FBytes[pPos] else -1;
end;

procedure TDfmText.SkipBlanks(var pPos: Integer);
begin
  while InRange(At(pPos), 0, LAST_BLANK) do
    Inc(pPos);
end;

{ One quoted part or one #nnn; False when there is none. A doubled quote starts the next part. }
function TDfmText.SkipSegment(var pPos: Integer): Boolean;
begin
  Result:= True;
  if At(pPos) = QUOTE then
  begin
    Inc(pPos);
    while (At(pPos) not in [QUOTE, LINE_FEED]) and (At(pPos) >= 0) do
      Inc(pPos);
    Result:= At(pPos) = QUOTE;
    Inc(pPos);
  end
  else if At(pPos) = Ord('#') then
  begin
    Inc(pPos);
    while (At(pPos) >= 0) and CharInSet(Char(At(pPos)), ['0'..'9', 'A'..'F', 'a'..'f', '$']) do
      Inc(pPos);
  end
  else
    Result:= False;
end;

{ The byte after `Prop =`; -1 when the line sets something else. The value can start on the next line. }
function TDfmText.ValueStart(pLine: Integer; const pProp: string): Integer;
begin
  Result:= -1;
  if not InRange(pLine, 1, Length(FLines)) then
    Exit;
  var Pos:= FLines[pLine - 1];
  while (At(Pos) = LAST_BLANK) or (At(Pos) = Ord(#9)) do
    Inc(Pos);
  var Name:= Copy(FBytes, Pos, Length(pProp));
  if (Length(Name) < Length(pProp)) or not SameText(TEncoding.ANSI.GetString(Name), pProp) then
    Exit;
  Inc(Pos, Length(pProp));
  while At(Pos) = LAST_BLANK do
    Inc(Pos);
  if At(Pos) = Ord('=') then
    Result:= Pos + 1;
end;

function TDfmText.ValueFinish(pStart: Integer; const pEdit: TDfmValueEdit): Integer;
begin
  Result:= pStart;
  if pEdit.IsNumber or pEdit.IsWord then
  begin
    var Allowed: TSysCharSet:= ['-', '0'..'9'];
    if pEdit.IsWord then
      Allowed:= Allowed + ['$', '_', '.', 'A'..'Z', 'a'..'z'];
    while (At(Result) >= 0) and CharInSet(Char(At(Result)), Allowed) do
      Inc(Result);
    Exit;
  end;
  var Pos:= pStart;
  while SkipSegment(Pos) do
  begin
    Result:= Pos;
    if (At(Pos) = QUOTE) or (At(Pos) = Ord('#')) then
      Continue;
    SkipBlanks(Pos);
    if At(Pos) <> Ord('+') then
      Exit;
    Inc(Pos);
    SkipBlanks(Pos);
  end;
end;

function TDfmText.Ordinal(pLine: Integer; const pProp: string): Integer;
begin
  Result:= 0;
  for var Line:= 1 to if pLine = 0 then Length(FLines) else pLine do
    if ValueStart(Line, pProp) >= 0 then
      Inc(Result);
end;

function TDfmText.Apply(const pEdits: TArray<TDfmValueEdit>): TBytes;
begin
  var Patches: TArray<TPatch>:= nil;
  for var Edit in pEdits do
  begin
    var Patch: TPatch;
    Patch.Start:= ValueStart(Edit.Line, Edit.Prop);
    if Patch.Start < 0 then
      RefuseValue(Edit, 'the property is not on that line');
    SkipBlanks(Patch.Start);
    Patch.Finish:= ValueFinish(Patch.Start, Edit);
    var Slice:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(Copy(FBytes, Patch.Start, Patch.Finish - Patch.Start)));
    var Old:= Slice;
    var IsPlain: Boolean:= Edit.IsNumber or Edit.IsWord;
    if not IsPlain and not DecodeStringLiteral(Slice.Replace(#13, ' ').Replace(#10, ' '), Old) or (Old <> Edit.OldValue) then
      RefuseValue(Edit, 'the value is not ' + QuotedStr(Edit.OldValue));
    Patch.Bytes:= Ascii(if IsPlain then Edit.NewValue else DfmStringLiteral(Edit.NewValue).Trim);
    Patches:= Patches + [Patch];
  end;
  Result:= Patched(FBytes, Patches);
end;

{ ---------- binary ---------- }

type
  TStreamProp = record
    Name: string;
    Start, Finish: Integer; { the value with its type byte }
  end;

  TDfmStream = class
  private
    FBytes: TBytes;
    FPos: Integer;
    FProps: TList<TStreamProp>;
    procedure Skip(pCount: Integer);
    function Take(pCount: Integer): Integer;
    function Peek: Integer;
    function ReadLength: Integer;
    function ReadShort: string;
    procedure SkipValue;
    procedure SkipCollection;
    procedure ReadProps;
    procedure ReadObject;
    function Decoded(const pProp: TStreamProp): string;
  public
    constructor Create(const pBytes: TBytes; pStart: Integer);
    destructor Destroy; override;
    function Find(const pProp: string; pOrdinal: Integer; out pFound: TStreamProp): Integer;
    function Apply(const pText: TDfmText; const pEdits: TArray<TDfmValueEdit>): TArray<TPatch>;
  end;

constructor TDfmStream.Create(const pBytes: TBytes; pStart: Integer);
begin
  inherited Create;
  FProps:= TList<TStreamProp>.Create;
  FBytes:= pBytes;
  FPos:= pStart + Length(SIGNATURE);
  ReadObject;
end;

destructor TDfmStream.Destroy;
begin
  FProps.Free;
  inherited;
end;

procedure TDfmStream.Skip(pCount: Integer);
begin
  if (pCount < 0) or (pCount > Length(FBytes) - FPos) then
    raise EDfmValueEdit.Create('the binary form is damaged: a value goes past its end');
  Inc(FPos, pCount);
end;

{ The position of the next pCount bytes; moves behind them. }
function TDfmStream.Take(pCount: Integer): Integer;
begin
  Result:= FPos;
  Skip(pCount);
end;

function TDfmStream.Peek: Integer;
begin
  Result:= FBytes[Take(1)];
  Dec(FPos);
end;

function TDfmStream.ReadLength: Integer;
begin
  Move(FBytes[Take(SizeOf(Integer))], Result, SizeOf(Integer));
end;

function TDfmStream.ReadShort: string;
begin
  var Count: Integer:= FBytes[Take(1)];
  Result:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(Copy(FBytes, Take(Count), Count)));
end;

{ Items until an end mark: [an integer: the index] a list of properties. }
procedure TDfmStream.SkipCollection;
begin
  while Peek <> Ord(vaNull) do
  begin
    if TValueType(Peek) in [vaInt8, vaInt16, vaInt32] then
      SkipValue;
    Skip(1); { vaList }
    ReadProps;
  end;
  Skip(1);
end;

procedure TDfmStream.SkipValue;
begin
  var Kind:= TValueType(FBytes[Take(1)]);
  var Count:= 0;
  case Kind of
    vaNull, vaFalse, vaTrue, vaNil: Count:= 0;
    vaInt8: Count:= SizeOf(Int8);
    vaInt16: Count:= SizeOf(Int16);
    vaInt32, vaSingle: Count:= SizeOf(Int32);
    vaExtended: Count:= EXTENDED_SIZE;
    vaCurrency, vaDate, vaInt64, vaDouble: Count:= SizeOf(Int64);
    vaString, vaIdent: Count:= FBytes[Take(1)];
    vaBinary, vaLString, vaUTF8String: Count:= ReadLength;
    vaWString:
      begin
        Count:= ReadLength;
        if Count > Length(FBytes) then
          Count:= -1;
        Count:= Count * WIDE_CHAR_SIZE;
      end;
    vaSet:
      begin
        var Item:= ReadShort;
        while Item <> '' do
          Item:= ReadShort;
      end;
    vaList:
      begin
        while Peek <> Ord(vaNull) do
          SkipValue;
        Count:= 1;
      end;
    vaCollection: SkipCollection;
  else
    raise EDfmValueEdit.CreateFmt('the binary form has a value of the unknown kind %d', [Ord(Kind)]);
  end;
  Skip(Count);
end;

{ The order is that of the text form: a collection property stands before the properties of its items. }
procedure TDfmStream.ReadProps;
begin
  var Prop: TStreamProp;
  Prop.Name:= ReadShort;
  while Prop.Name <> '' do
  begin
    Prop.Start:= FPos;
    var Index:= FProps.Add(Prop);
    SkipValue;
    Prop.Finish:= FPos;
    FProps[Index]:= Prop;
    Prop.Name:= ReadShort;
  end;
end;

procedure TDfmStream.ReadObject;
begin
  if ((Peek and PREFIX_MARK) = PREFIX_MARK) and ((FBytes[Take(1)] and FLAG_CHILD_POS) <> 0) then
    SkipValue;
  ReadShort; { class }
  ReadShort; { name }
  ReadProps;
  while Peek <> Ord(vaNull) do
    ReadObject;
  Skip(1);
end;

{ The pOrdinal-th property of a name; the result is the number of properties with that name. }
function TDfmStream.Find(const pProp: string; pOrdinal: Integer; out pFound: TStreamProp): Integer;
begin
  Result:= 0;
  pFound:= Default(TStreamProp);
  for var Prop in FProps do
    if SameText(Prop.Name, pProp) then
    begin
      Inc(Result);
      if Result = pOrdinal then
        pFound:= Prop;
    end;
end;

{ A string, a name or an integer value as text; '' for every other kind. }
function TDfmStream.Decoded(const pProp: TStreamProp): string;
begin
  Result:= '';
  FPos:= pProp.Start;
  var Kind:= TValueType(FBytes[Take(1)]);
  case Kind of
    vaInt8: Result:= IntToStr(Int8(FBytes[FPos]));
    vaInt16: Result:= IntToStr(PSmallInt(@FBytes[FPos])^);
    vaInt32: Result:= IntToStr(PInteger(@FBytes[FPos])^);
    vaString, vaIdent, vaLString, vaUTF8String:
      begin
        var Count:= if Kind in [vaString, vaIdent] then Integer(FBytes[Take(1)]) else ReadLength;
        Result:= if Kind = vaUTF8String then TEncoding.UTF8.GetString(FBytes, FPos, Count) else TEncoding.ANSI.GetString(FBytes, FPos, Count);
      end;
    vaWString:
      begin
        var Count:= ReadLength;
        Result:= TEncoding.Unicode.GetString(FBytes, FPos, Count * WIDE_CHAR_SIZE);
      end;
  end;
end;

{ A short string as every Delphi version writes it; characters above 127 go into a wide string (Delphi 4 and later). }
function StreamString(const pValue: string): TBytes;
begin
  var Plain:= Ascii(pValue);
  if (TEncoding.ASCII.GetString(Plain) = pValue) and (Length(Plain) <= High(Byte)) then
    Exit(TBytes.Create(Ord(vaString), Length(Plain)) + Plain);
  var Count: Integer:= Length(pValue);
  Result:= TBytes.Create(Ord(vaWString), 0, 0, 0, 0);
  Move(Count, Result[1], SizeOf(Count));
  Result:= Result + TEncoding.Unicode.GetBytes(pValue);
end;

{ A name such as clWindow. }
function StreamWord(const pValue: string): TBytes;
begin
  Result:= [Byte(Ord(vaIdent)), Byte(Length(pValue))];
  Result:= Result + Ascii(pValue);
end;

function StreamNumber(const pValue: string): TBytes;
begin
  var Value:= StrToInt(pValue);
  if InRange(Value, Low(Int8), High(Int8)) then
    Exit(TBytes.Create(Ord(vaInt8), Byte(Value)));
  var Small:= SmallInt(Value);
  Result:= TBytes.Create(Ord(vaInt16), 0, 0);
  Move(Small, Result[1], SizeOf(Small));
end;

function TDfmStream.Apply(const pText: TDfmText; const pEdits: TArray<TDfmValueEdit>): TArray<TPatch>;
begin
  Result:= nil;
  for var Edit in pEdits do
  begin
    var Prop: TStreamProp;
    if Find(Edit.Prop, pText.Ordinal(Edit.Line, Edit.Prop), Prop) <> pText.Ordinal(0, Edit.Prop) then
      RefuseValue(Edit, 'the binary form and its text form do not have the same properties');
    if Prop.Finish = 0 then
      RefuseValue(Edit, 'the property is not in the binary form');
    if Decoded(Prop) <> Edit.OldValue then
      RefuseValue(Edit, 'the value is not ' + QuotedStr(Edit.OldValue));
    var Patch: TPatch;
    Patch.Start:= Prop.Start;
    Patch.Finish:= Prop.Finish;
    Patch.Bytes:= if Edit.IsNumber then StreamNumber(Edit.NewValue)
      else if Edit.IsWord then StreamWord(Edit.NewValue) else StreamString(Edit.NewValue);
    Result:= Result + [Patch];
  end;
end;

{ ---------- both ---------- }

function StreamStart(const pBytes: TBytes): Integer;
begin
  Result:= TEncoding.ANSI.GetString(pBytes, 0, Min(Length(pBytes), SIGNATURE_SCAN)).IndexOf(SIGNATURE);
end;

function StreamText(const pBytes: TBytes; pStart: Integer): TBytes;
begin
  var Source:= TBytesStream.Create(pBytes);
  var Target:= TBytesStream.Create;
  try
    Source.Position:= pStart;
    try
      ObjectBinaryToText(Source, Target);
    except
      on E: Exception do
        Exception.RaiseOuterException(EDfmValueEdit.Create('Delphi cannot read the binary form: ' + E.Message));
    end;
    Result:= Copy(Target.Bytes, 0, Target.Size);
  finally
    Target.Free;
    Source.Free;
  end;
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((pA = nil) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function EditBinary(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>; pStart: Integer): TBytes;
begin
  var Text:= TDfmText.Create(StreamText(pBytes, pStart));
  var Stream:= TDfmStream.Create(pBytes, pStart);
  try
    Result:= Patched(pBytes, Stream.Apply(Text, pEdits));
  finally
    Stream.Free;
  end;
  if pStart >= SizeOf(Integer) then
  begin
    { the last field of the resource header is the size of what follows }
    var Size: Integer;
    Move(Result[pStart - SizeOf(Size)], Size, SizeOf(Size));
    Inc(Size, Length(Result) - Length(pBytes));
    Move(Size, Result[pStart - SizeOf(Size)], SizeOf(Size));
  end;
  if not SameBytes(StreamText(Result, pStart), Text.Apply(pEdits)) then
    raise EDfmValueEdit.Create('Delphi reads the changed binary form in another way than planned');
end;

function EditText(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>): TBytes;
begin
  Result:= TDfmText.Create(pBytes).Apply(pEdits);
  try
    DfmTextToBinary(Result);
  except
    on E: EDfmWriteError do
      Exception.RaiseOuterException(EDfmValueEdit.Create(E.Message));
  end;
end;

function EditDfmValues(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>): TBytes;
begin
  if pEdits = nil then
    Exit(Copy(pBytes));
  if IsUtf16Form(pBytes) then
    raise EDfmValueEdit.Create('the form is UTF-16; Delphi loads a form in ANSI or UTF-8 only: save it as one of these first');
  var Start:= if (Length(pBytes) > 0) and (pBytes[0] in [RESOURCE_BYTE, Ord(SIGNATURE[1])]) then StreamStart(pBytes) else -1;
  Result:= if Start >= 0 then EditBinary(pBytes, pEdits, Start) else EditText(pBytes, pEdits);
end;

end.