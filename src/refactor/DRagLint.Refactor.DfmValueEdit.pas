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
    /// <summary>0, or the 1-based place of the number in a list such as DesignSize = (292 172); with IsNumber only.</summary>
    Item: Integer;
    /// <summary>True when the new value is a name such as clWindow; the old one is a name or a number, as the text form writes it.</summary>
    IsWord: Boolean;
    /// <summary>Not '': the property is not in the file yet. It is written before the property of this name, which is on Line; NewValue is True or False,
    /// OldValue is not used.</summary>
    Before: string;
  end;

  /// <summary>The file cannot be changed as asked; the message says why, without the file name.</summary>
  EDfmValueEdit = class(Exception);

/// <summary>The bytes of a .dfm with some values changed.</summary>
/// <param name="pBytes">The content of the file, text or binary.</param>
/// <param name="pEdits">The values, in any order, each property once.</param>
/// <param name="pPath">The file the bytes come from: it decides the code page. '' = Windows-1252 for a text form, the page of this PC for a
/// binary one.</param>
/// <returns>The new content in the same form. Bytes outside the changed values are the same, apart from the size in the
/// resource header of a binary form.</returns>
/// <exception cref="EDfmValueEdit">A value is not where the edit says, the stream is damaged, Delphi could not read the result, or the
/// declared page of the file does not have a letter of the new value.</exception>
/// <remarks>Letters outside ASCII are written as the old value has them: as bytes of the page, or as numbers. In a form of Delphi 2007 or older
/// with a declared page the numbers are those of bytes. Reads and writes no file.</remarks>
function EditDfmValues(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>; const pPath: string = ''): TBytes;

implementation

uses
  System.Classes
, System.Math
, System.Generics.Collections
, System.Generics.Defaults
, DRagLint.Core.Encoding
, DRagLint.Core.FormText
, DRagLint.Core.SourcePages
, DRagLint.FieldRepo.DfmWrite // dl:unit DRagLint.FieldRepo.DfmWrite accepted -- the two RTL conversions with one error text, shared with the repository writer
, DRagLint.Report.FontCode
, DRagLint.Report.FormSource
  ;

const
  RESOURCE_BYTE = $FF;
  SIGNATURE = 'TPF0';
  SIGNATURE_SCAN = 1024; { a resource header is shorter }
  QUOTE = Ord('''');
  LAST_BLANK = Ord(' ');
  LAST_ASCII = 127;
  LINE_FEED = 10;
  CARRIAGE_RETURN = 13;
  WORD_FALSE = 'False';
  WORD_TRUE = 'True';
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
    FPage: TEncoding; { of the bytes above 127 }
    FIsDeclared: Boolean; { somebody named FPage, and it is an ANSI page }
    FHasByteCodes: Boolean; { the numbers #128 to #255 are bytes of FPage }
    function At(pPos: Integer): Integer;
    procedure SkipBlanks(var pPos: Integer);
    function SkipSegment(var pPos: Integer): Boolean;
    function ValueStart(pLine: Integer; const pProp: string): Integer;
    function ItemStart(pStart: Integer; const pEdit: TDfmValueEdit): Integer;
    function ValueFinish(pStart: Integer; const pEdit: TDfmValueEdit): Integer;
    function Literal(const pEdit: TDfmValueEdit; const pOld: TBytes): TBytes;
    function NewLine(const pEdit: TDfmValueEdit): TPatch;
  public
    constructor Create(const pBytes: TBytes);
    { takes the page from the file }
    procedure SetPath(const pPath: string);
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

procedure TDfmText.SetPath(const pPath: string);
begin
  var Page: TSourcePage:= TSourcePage.OfFile(pPath, FBytes, spfIndex);
  var Declared: TDeclaredPage:= TSourcePages.DeclaredFor(pPath);
  FPage:= Page.Encoding;
  FIsDeclared:= Page.Origin.IsDeclared or (Page.Origin = spoAscii) and (Declared.Page <> 0) and (Page.TextPage <> TEncoding.UTF8.CodePage);
  FHasByteCodes:= FIsDeclared and Declared.OldForms;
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
  if (Length(Name) < Length(pProp)) or not SameText(TSourcePage.ByteText(Name), pProp) then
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

{ The first byte of one number of a list: pStart is at its bracket. Blanks and line ends stand between the numbers. }
function TDfmText.ItemStart(pStart: Integer; const pEdit: TDfmValueEdit): Integer;
begin
  if At(pStart) <> Ord('(') then
    RefuseValue(pEdit, 'the value is no list');
  Result:= pStart + 1;
  SkipBlanks(Result);
  for var I:= 2 to pEdit.Item do
  begin
    Result:= ValueFinish(Result, pEdit);
    SkipBlanks(Result);
  end;
end;

function TDfmText.Ordinal(pLine: Integer; const pProp: string): Integer;
begin
  Result:= 0;
  for var Line:= 1 to if pLine = 0 then Length(FLines) else pLine do
    if ValueStart(Line, pProp) >= 0 then
      Inc(Result);
end;

{ The bytes of a string literal in one line: quoted, as the bytes they are. }
function RawLiteral(const pBytes: TBytes): TBytes;
begin
  Result:= [Byte(QUOTE)];
  for var B in pBytes do
  begin
    if B = QUOTE then
      Result:= Result + [Byte(QUOTE)]; { a quote stands twice }
    Result:= Result + [B];
  end;
  Result:= Result + [Byte(QUOTE)];
end;

{ The new value in the way the old one is written: pOld are its bytes. }
function TDfmText.Literal(const pEdit: TDfmValueEdit; const pOld: TBytes): TBytes;
const
  LONG_VALUE = 255; { a longer one goes over several lines, as Delphi writes it }
begin
  var Value:= pEdit.NewValue;
  var IsRaw:= False;
  for var B in pOld do
    IsRaw:= IsRaw or (B > LAST_ASCII);
  if not FIsDeclared or (TEncoding.ASCII.GetString(Ascii(Value)) = Value) or not (IsRaw or FHasByteCodes) then
    Exit(Ascii(DfmStringLiteral(Value).Trim));
  var Why:= TUnfitText.Reason(Value, FPage);
  if Why <> '' then
  begin
    { since Delphi 2009 a number can name any character }
    if not FHasByteCodes then
      Exit(Ascii(DfmStringLiteral(Value).Trim));
    RefuseValue(pEdit, 'the form is in code page ' + IntToStr(FPage.CodePage) + ' and Delphi 2007 and older can hold no other letters: ' + Why);
  end;
  var Bytes:= FPage.GetBytes(Value);
  var IsPlain:= Length(Bytes) <= LONG_VALUE;
  for var B in Bytes do
    IsPlain:= IsPlain and (B >= LAST_BLANK);
  if IsRaw and IsPlain then
    Exit(RawLiteral(Bytes));
  { one character a byte: its number is the number of the byte }
  var Numbers:= StringOfChar(#0, Length(Bytes));
  for var I:= 0 to High(Bytes) do
    Numbers[I + 1]:= Char(Bytes[I]);
  Result:= Ascii(DfmStringLiteral(Numbers).Trim);
end;

{ A property that is not there yet, as a line before another one, with its indent and line end. }
function TDfmText.NewLine(const pEdit: TDfmValueEdit): TPatch;
begin
  if ValueStart(pEdit.Line, pEdit.Before) < 0 then
    RefuseValue(pEdit, pEdit.Before + ' is not on that line');
  Result.Start:= FLines[pEdit.Line - 1];
  Result.Finish:= Result.Start;
  var Pos:= Result.Start;
  while (At(Pos) = LAST_BLANK) or (At(Pos) = Ord(#9)) do
    Inc(Pos);
  Result.Bytes:= Copy(FBytes, Result.Start, Pos - Result.Start) + Ascii(pEdit.Prop + ' = ' + pEdit.NewValue);
  if At(Result.Start - 2) = CARRIAGE_RETURN then
    Result.Bytes:= Result.Bytes + [Byte(CARRIAGE_RETURN)];
  Result.Bytes:= Result.Bytes + [Byte(LINE_FEED)];
end;

function TDfmText.Apply(const pEdits: TArray<TDfmValueEdit>): TBytes;
begin
  var Patches: TArray<TPatch>:= nil;
  for var Edit in pEdits do
  begin
    if Edit.Before <> '' then
    begin
      Patches:= Patches + [NewLine(Edit)];
      Continue;
    end;
    var Patch: TPatch;
    Patch.Start:= ValueStart(Edit.Line, Edit.Prop);
    if Patch.Start < 0 then
      RefuseValue(Edit, 'the property is not on that line');
    SkipBlanks(Patch.Start);
    if Edit.Item > 0 then
      Patch.Start:= ItemStart(Patch.Start, Edit);
    Patch.Finish:= ValueFinish(Patch.Start, Edit);
    var OldBytes:= Copy(FBytes, Patch.Start, Patch.Finish - Patch.Start);
    var Slice:= if FIsDeclared then FPage.GetString(if FHasByteCodes then CodesToCharacters(OldBytes, FPage) else OldBytes)
      else TEncoding.UTF8.GetString(EnsureUtf8Bytes(OldBytes));
    var Old:= Slice;
    var IsPlain: Boolean:= Edit.IsNumber or Edit.IsWord;
    if not IsPlain and not DecodeStringLiteral(Slice.Replace(#13, ' ').Replace(#10, ' '), Old) or (Old <> Edit.OldValue) then
      RefuseValue(Edit, 'the value is not ' + QuotedStr(Edit.OldValue));
    Patch.Bytes:= if IsPlain then Ascii(Edit.NewValue) else Literal(Edit, OldBytes);
    Patches:= Patches + [Patch];
  end;
  Result:= Patched(FBytes, Patches);
end;

{ ---------- binary ---------- }

type
  TDfmStream = class(TFormStream)
  private
    FPage: TEncoding; { the declared one of the ANSI strings; nil = none is, they are in the page of this PC }
    function Decoded(const pProp: TFormPart): string;
    function IsAnsi(const pProp: TFormPart): Boolean;
  public
    constructor Create(const pBytes: TBytes; pStart: Integer; pPage: TEncoding);
    function Find(const pProp: string; pOrdinal: Integer; out pFound: TFormPart): Integer;
    function ItemOf(const pList: TFormPart; const pEdit: TDfmValueEdit): TFormPart;
    function NewProp(const pEdit: TDfmValueEdit; const pNext: TFormPart): TPatch;
    function Apply(const pText: TDfmText; const pEdits: TArray<TDfmValueEdit>): TArray<TPatch>;
  end;

constructor TDfmStream.Create(const pBytes: TBytes; pStart: Integer; pPage: TEncoding);
begin
  FPage:= pPage;
  try
    inherited Create(pBytes, pStart);
  except
    on E: EFormDamaged do
      Exception.RaiseOuterException(EDfmValueEdit.Create(E.Message));
  end;
end;

{ The pOrdinal-th property of a name; the result is the number of properties with that name. }
function TDfmStream.Find(const pProp: string; pOrdinal: Integer; out pFound: TFormPart): Integer;
begin
  Result:= 0;
  pFound:= Default(TFormPart);
  for var Prop in FProps do
    if SameText(Prop.Name, pProp) then
    begin
      Inc(Result);
      if Result = pOrdinal then
        pFound:= Prop;
    end;
end;

{ A string, a name or an integer value as text; '' for every other kind. }
function TDfmStream.Decoded(const pProp: TFormPart): string;
begin
  Result:= '';
  FPos:= pProp.Start;
  var Kind:= TValueType(FBytes[Take(1)]);
  case Kind of
    vaFalse: Result:= WORD_FALSE;
    vaTrue: Result:= WORD_TRUE;
    vaInt8: Result:= IntToStr(Int8(FBytes[FPos]));
    vaInt16: Result:= IntToStr(PSmallInt(@FBytes[FPos])^);
    vaInt32: Result:= IntToStr(PInteger(@FBytes[FPos])^);
    vaString, vaIdent, vaLString, vaUTF8String:
      begin
        var Count:= if Kind in [vaString, vaIdent] then Integer(FBytes[Take(1)]) else ReadLength;
        Result:= if Kind = vaUTF8String then TEncoding.UTF8.GetString(FBytes, FPos, Count) else (if FPage = nil then TSourcePage.Machine else FPage).GetString(FBytes, FPos, Count);
      end;
    vaWString:
      begin
        var Count:= ReadLength;
        Result:= TEncoding.Unicode.GetString(FBytes, FPos, Count * WIDE_CHAR_SIZE);
      end;
  end;
end;

{ One value of a list. }
function TDfmStream.ItemOf(const pList: TFormPart; const pEdit: TDfmValueEdit): TFormPart;
begin
  Result:= pList;
  FPos:= pList.Start;
  if TValueType(FBytes[Take(1)]) <> vaList then
    RefuseValue(pEdit, 'the value is no list');
  for var I:= 1 to pEdit.Item do
  begin
    Result.Start:= FPos;
    if TValueType(Peek) = vaNull then
      RefuseValue(pEdit, 'the list is shorter');
    SkipValue;
    Result.Finish:= FPos;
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

{ A string that had letters of the page in the old value: written as Delphi 2007 and older write it. }
function StreamAnsi(const pValue: string; pPage: TEncoding): TBytes;
begin
  var Bytes:= pPage.GetBytes(pValue);
  var Count: Integer:= Length(Bytes);
  if Count <= High(Byte) then
    Exit(TBytes.Create(Ord(vaString), Count) + Bytes);
  Result:= TBytes.Create(Ord(vaLString), 0, 0, 0, 0);
  Move(Count, Result[1], SizeOf(Count));
  Result:= Result + Bytes;
end;

{ A name such as clWindow; True and False have a kind of their own. }
function StreamWord(const pValue: string): TBytes;
begin
  if SameText(pValue, WORD_FALSE) then
    Exit(TBytes.Create(Ord(vaFalse)));
  if SameText(pValue, WORD_TRUE) then
    Exit(TBytes.Create(Ord(vaTrue)));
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

{ Is the value an ANSI string with a letter outside ASCII? }
function TDfmStream.IsAnsi(const pProp: TFormPart): Boolean;
begin
  Result:= False;
  for var Part in FAnsi do
    Result:= Result or (Part.Start = pProp.Start);
end;

{ A property that is not there yet, before the name of another one: a name is its length and its letters. }
function TDfmStream.NewProp(const pEdit: TDfmValueEdit; const pNext: TFormPart): TPatch;
begin
  Result.Start:= pNext.Start - Length(pNext.Name) - 1;
  Result.Finish:= Result.Start;
  Result.Bytes:= [Byte(Length(pEdit.Prop))];
  Result.Bytes:= Result.Bytes + Ascii(pEdit.Prop) + StreamWord(pEdit.NewValue);
end;

function TDfmStream.Apply(const pText: TDfmText; const pEdits: TArray<TDfmValueEdit>): TArray<TPatch>;
begin
  Result:= nil;
  for var Edit in pEdits do
  begin
    var Prop: TFormPart;
    var Name:= if Edit.Before <> '' then Edit.Before else Edit.Prop;
    if Find(Name, pText.Ordinal(Edit.Line, Name), Prop) <> pText.Ordinal(0, Name) then
      RefuseValue(Edit, 'the binary form and its text form do not have the same properties');
    if Prop.Finish = 0 then
      RefuseValue(Edit, 'the property is not in the binary form');
    if Edit.Before <> '' then
    begin
      Result:= Result + [NewProp(Edit, Prop)];
      Continue;
    end;
    if Edit.Item > 0 then
      Prop:= ItemOf(Prop, Edit);
    if Decoded(Prop) <> Edit.OldValue then
      RefuseValue(Edit, 'the value is not ' + QuotedStr(Edit.OldValue));
    var Patch: TPatch;
    Patch.Start:= Prop.Start;
    Patch.Finish:= Prop.Finish;
    Patch.Bytes:= if Edit.IsNumber then StreamNumber(Edit.NewValue)
      else if Edit.IsWord then StreamWord(Edit.NewValue)
      else if (FPage <> nil) and IsAnsi(Prop) and (TUnfitText.Reason(Edit.NewValue, FPage) = '') then StreamAnsi(Edit.NewValue, FPage) else StreamString(Edit.NewValue);
    Result:= Result + [Patch];
  end;
end;

{ ---------- both ---------- }

function StreamStart(const pBytes: TBytes): Integer;
begin
  Result:= TSourcePage.ByteText(pBytes, 0, Min(Length(pBytes), SIGNATURE_SCAN)).IndexOf(SIGNATURE);
end;

function StreamText(const pBytes: TBytes; pStart: Integer; const pPath: string): TBytes;
begin
  var Source:= TBytesStream.Create(FormInItsPage(pBytes, pPath));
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

function EditBinary(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>; pStart: Integer; const pPath: string): TBytes;
begin
  var Text:= TDfmText.Create(StreamText(pBytes, pStart, pPath));
  var Declared:= TSourcePages.DeclaredFor(pPath).Page;
  var Stream:= TDfmStream.Create(pBytes, pStart,
    if (Declared = 0) or (Declared = Integer(TEncoding.UTF8.CodePage)) then nil else TSourcePage.Shared(Declared));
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
  if not SameBytes(StreamText(Result, pStart, pPath), Text.Apply(pEdits)) then
    raise EDfmValueEdit.Create('Delphi reads the changed binary form in another way than planned');
end;

function EditText(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>; const pPath: string): TBytes;
begin
  var Why:= TSourcePage.WriteRefusal(pPath, pBytes);
  if Why <> '' then
    raise EDfmValueEdit.Create(Why);
  var Text:= TDfmText.Create(pBytes);
  Text.SetPath(pPath);
  Result:= Text.Apply(pEdits);
  try
    DfmTextToBinary(Result);
  except
    on E: EDfmWriteError do
      Exception.RaiseOuterException(EDfmValueEdit.Create(E.Message));
  end;
end;

function EditDfmValues(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>; const pPath: string): TBytes;
begin
  if pEdits = nil then
    Exit(Copy(pBytes));
  if IsUtf16Form(pBytes) then
    raise EDfmValueEdit.Create('the form is UTF-16; Delphi loads a form in ANSI or UTF-8 only: save it as one of these first');
  var Start:= if (Length(pBytes) > 0) and (pBytes[0] in [RESOURCE_BYTE, Ord(SIGNATURE[1])]) then StreamStart(pBytes) else -1;
  Result:= if Start >= 0 then EditBinary(pBytes, pEdits, Start, pPath) else EditText(pBytes, pEdits, pPath);
end;

end.