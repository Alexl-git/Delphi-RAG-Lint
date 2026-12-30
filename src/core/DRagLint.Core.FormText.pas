unit DRagLint.Core.FormText;

{ 2.7 EXTR27: the text of a form file (.dfm / .fmx) for readers that know only the text form. Delphi 5 saves a form as a
  binary stream unless told otherwise, and a text form with pictures can be larger than the parse limit: both had no rows in
  the index, so their event handlers looked unused. }

interface

uses
  System.Generics.Collections,
  System.SysUtils;

type
  /// <summary>A binary form that ends too early or holds a value of an unknown kind; the message says which, without the file name.</summary>
  EFormDamaged = class(Exception);

  /// <summary>A stretch of a binary form.</summary>
  TFormPart = record
    /// <summary>The name of the property; '' for a string of a list.</summary>
    Name: string;
    /// <summary>The offset of the first byte, that of the kind of the value.</summary>
    Start: Integer;
    /// <summary>The offset behind the last byte.</summary>
    Finish: Integer;
  end;

  /// <summary>2.14 (before: inside the form writer): walks a binary form without changing it to text.</summary>
  TFormStream = class
  strict private
    procedure SkipCollection;
    procedure ReadProps;
    procedure ReadObject;
  strict protected
    /// <summary>The bytes given to Create.</summary>
    FBytes: TBytes;
    /// <summary>The place of the walk.</summary>
    FPos: Integer;
    /// <summary>The properties in the order of the text form.</summary>
    FProps: TList<TFormPart>;
    /// <summary>The ANSI strings with a byte above 127, those in lists too.</summary>
    FAnsi: TList<TFormPart>;
    /// <summary>Moves on.</summary>
    /// <param name="pCount">The number of bytes.</param>
    /// <exception cref="EFormDamaged">The form is shorter.</exception>
    procedure Skip(pCount: Integer);
    /// <summary>Moves behind the next bytes.</summary>
    /// <param name="pCount">Their number.</param>
    /// <returns>The offset of the first.</returns>
    function Take(pCount: Integer): Integer;
    /// <summary>The next byte; does not move.</summary>
    /// <returns>Its value.</returns>
    function Peek: Integer;
    /// <summary>Reads a length of four bytes.</summary>
    /// <returns>The length.</returns>
    function ReadLength: Integer;
    /// <summary>Reads a name.</summary>
    /// <returns>The text.</returns>
    function ReadShort: string;
    /// <summary>Moves behind a value.</summary>
    procedure SkipValue;
  public
    /// <summary>Walks the whole form.</summary>
    /// <param name="pBytes">All bytes of the file.</param>
    /// <param name="pStart">The offset of TPF0.</param>
    /// <exception cref="EFormDamaged">The form cannot be walked to its end.</exception>
    constructor Create(const pBytes: TBytes; pStart: Integer);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>The form with each string of FAnsi as a UTF-16 string, which the RTL reads alike on every PC.</summary>
    /// <param name="pPage">The code page of the strings.</param>
    /// <returns>The bytes given to Create when there is none.</returns>
    /// <remarks>For readers only: the size in the resource header is not changed.</remarks>
    function WithWideStrings(pPage: TEncoding): TBytes;
  end;

/// <summary>Whether a text form has letters as numbers of bytes: #128 to #255 in a value without a number above 255.</summary>
/// <param name="ABytes">The form.</param>
/// <returns>True for the first such value.</returns>
/// <remarks>Delphi 2007 and older write a letter that is none of ASCII so. Pure.</remarks>
function HasByteCodes(const ABytes: TBytes): Boolean;

/// <summary>A text form of Delphi 2007 or older with the numbers of the characters where it has numbers of bytes.</summary>
/// <param name="ABytes">The form, text of one or two bytes a letter.</param>
/// <param name="APage">Its code page; nil = all numbers are characters already and are only marked.</param>
/// <returns>The form; every line keeps its number. The number of a character has a leading zero (#01055), which Delphi reads alike and never
/// writes: so a second call changes nothing, and the index takes the letter into its text search. Bytes that are no letter of the page keep their
/// numbers.</returns>
/// <remarks>For readers only, never written into a file. Pure.</remarks>
function CodesToCharacters(const ABytes: TBytes; APage: TEncoding): TBytes;

/// <summary>The other way, for a writer: the numbers of characters in new text become numbers of bytes.</summary>
/// <param name="AText">Text of a form in ASCII.</param>
/// <param name="APage">The code page.</param>
/// <param name="AMissing">The first number that cannot be written for certain; 0 = none. The page does not have that character, or it is a number up
/// to 255 that means one letter as a character and another one as a byte, in a value that does not say which it is.</param>
/// <returns>The text; to be used only when AMissing is 0.</returns>
/// <remarks>A value with a number above 255 is one of characters. Pure.</remarks>
function CharactersToCodes(const AText: string; APage: TEncoding; out AMissing: Integer): string;

/// <summary>A binary form as the RTL has to get it, so that its ANSI strings come out in the page of the project and not in that of this PC.</summary>
/// <param name="ABytes">All bytes of the file.</param>
/// <param name="APath">The file.</param>
/// <returns>ABytes when no page is declared for the file, when it has no such string, and when it is no form that can be walked.</returns>
/// <remarks>For readers only.</remarks>
function FormInItsPage(const ABytes: TBytes; const APath: string): TBytes;

/// <summary>Whether the bytes are a binary form: a resource header (FF 0A 00) or a bare TPF0 stream.</summary>
/// <param name="ABytes">The first bytes of the file, or all of them.</param>
/// <returns>False for a text form and for anything else.</returns>
/// <remarks>Pure.</remarks>
function IsBinaryForm(const ABytes: TBytes): Boolean;

/// <summary>Converts a binary form to the text Delphi itself writes for it (View as Text).</summary>
/// <param name="ABytes">All bytes of the file.</param>
/// <param name="AText">The text as bytes, #13#10 line ends; nil when the result is False.</param>
/// <param name="AError">Why the form cannot be read (a file cut short, damaged data), one line; '' when the result is True.</param>
/// <param name="APath">The file: its ANSI strings are read in the page declared for it, without one in the page of this PC.</param>
/// <returns>False when the bytes are no binary form or cannot be read to the end. A part is never returned.</returns>
/// <remarks>The conversion is ObjectBinaryToText of the RTL. No exception leaves the routine. Line numbers of the text are
/// those the IDE shows after View as Text; the file itself has no lines. A 64-bit program reads the ten-byte numbers of the
/// stream as Double: 0.33 can come out as 0.3299999999999999.</remarks>
function BinaryFormToText(const ABytes: TBytes; out AText: TBytes; out AError: string; const APath: string = ''): Boolean;

/// <summary>Leaves out the content of the binary values of a text form (<c>Picture.Data = {..}</c>), which the index never
/// stores.</summary>
/// <param name="AText">A text form in an encoding that keeps ASCII as single bytes.</param>
/// <returns>The text with empty lines in place of the data and the closing brace at its old line and column, so every other
/// place keeps its line and column. A value that never closes is left as it is.</returns>
/// <remarks>Pure. A brace inside a string opens nothing.</remarks>
function WithoutBinaryValues(const AText: TBytes): TBytes;

/// <summary>The bytes of a form file for a reader of the text form.</summary>
/// <param name="APath">An existing .dfm / .fmx file.</param>
/// <returns>The file as it is; for a binary form its text; a binary form that cannot be read unchanged, so the reader's own test
/// for a binary file still finds it.</returns>
/// <remarks>What TSourceFile.ReadAllBytes raises for a file that cannot be opened goes to the caller.</remarks>
function ReadFormBytes(const APath: string): TBytes;

implementation

uses
  System.Classes,
  System.Math,
  System.StrUtils,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.SourcePages;

const
  RESOURCE_MARK: array[0..2] of Byte = ($FF, $0A, $00);
  STREAM_MARK  : array[0..3] of Byte = (Ord('T'), Ord('P'), Ord('F'), Ord('0'));
  { the resource header holds the class name; the stream starts within this many bytes }
  HEADER_LIMIT = 300;

function HasMark(const ABytes: TBytes; AAt: Integer; const AMark: array of Byte): Boolean;
begin
  Result:= (AAt + Length(AMark) <= Length(ABytes)) and CompareMem(@ABytes[AAt], @AMark[0], Length(AMark));
end;

function IsBinaryForm(const ABytes: TBytes): Boolean;
begin
  Result:= HasMark(ABytes, 0, RESOURCE_MARK) or HasMark(ABytes, 0, STREAM_MARK);
end;

{ The RTL puts the property name it stopped at into its message; in a damaged file that name is any bytes. }
function OneReadableLine(const AMessage: string): string;
const
  LIMIT = 200;
begin
  Result:= Copy(AMessage, 1, LIMIT);
  for var I: Integer:= 1 to Length(Result) do
    if (Result[I] < ' ') or ((Result[I] >= #127) and (Result[I] <= #159)) or (Result[I] = #$FFFD) then Result[I]:= '?';
end;

{ The page declared for a file, nil when none is or when it is UTF-8. }
function DeclaredEncoding(const APath: string; out AOldForms: Boolean): TEncoding;
const
  CP_UTF8 = 65001;
begin
  var Declared: TDeclaredPage:= TSourcePages.DeclaredFor(APath);
  AOldForms:= Declared.OldForms;
  Result:= if (Declared.Page = 0) or (Declared.Page = CP_UTF8) then nil else TSourcePage.Shared(Declared.Page);
end;

function BinaryFormToText(const ABytes: TBytes; out AText: TBytes; out AError: string; const APath: string): Boolean;
begin
  Result:= False;
  AText := nil;
  AError:= 'not a binary form';
  if not IsBinaryForm(ABytes) then Exit;
  var Start: Integer:= 0;
  while (Start < Min(Length(ABytes), HEADER_LIMIT)) and not HasMark(ABytes, Start, STREAM_MARK) do Inc(Start);
  AError:= 'no TPF0 stream after the resource header';
  if not HasMark(ABytes, Start, STREAM_MARK) then Exit;
  var Source: TBytesStream:= TBytesStream.Create(FormInItsPage(ABytes, APath));
  var Target: TBytesStream:= TBytesStream.Create;
  try
    Source.Position:= Start;
    try
      ObjectBinaryToText(Source, Target);
      AText := Copy(Target.Bytes, 0, Target.Size);
      var IsOld: Boolean;
      { a reader of old forms must not take the numbers for bytes; and what has letters of the page is found by a text search }
      if (DeclaredEncoding(APath, IsOld) <> nil) and (IsOld or (Source.Size <> Length(ABytes))) then AText:= CodesToCharacters(AText, nil);
      AError:= '';
      Result:= True;
    except
      { damaged data: a stream error, a conversion error, a string length no memory can hold }
      on E: Exception do AError:= OneReadableLine(E.Message);
    end;
  finally
    Target.Free;
    Source.Free;
  end;
end;

function ReadFormBytes(const APath: string): TBytes;
begin
  Result:= TSourceFile.ReadAllBytes(APath);
  var Text: TBytes;
  var Error: string;
  if IsBinaryForm(Result) then
  begin
    if BinaryFormToText(Result, Text, Error, APath) then Result:= Text;
    Exit;
  end;
  var IsOld: Boolean;
  var Page: TEncoding:= DeclaredEncoding(APath, IsOld);
  if IsOld and (Page <> nil) then Result:= CodesToCharacters(Result, Page);
end;

{ ---- numbers in a text form ---- }

const
  QUOTE = Ord('''');
  NUMBER_SIGN = Ord('#');
  LINE_FEED = 10;
  FIRST_CODE = 128;
  LAST_CODE = 255;

type
  { One #nnn of a value. }
  TFormCode = record
    Start, Finish, Number: Integer;
    IsMarked: Boolean; { a leading zero: the number of a character }
  end;

  { Gives the values of a text form that hold numbers, one after the other. }
  TFormCodes = record
  strict private
    FBytes: TBytes;
    FPos: Integer;
    function At(APos: Integer): Integer;
    function SkipPart(var ACodes: TArray<TFormCode>): Boolean;
    procedure SkipJoin;
  public
    constructor Create(const ABytes: TBytes);
    { False at the end; ACodes = the numbers of one value, never empty }
    function Next(out ACodes: TArray<TFormCode>): Boolean;
  end;

constructor TFormCodes.Create(const ABytes: TBytes);
begin
  FBytes:= ABytes;
  FPos  := 0;
end;

function TFormCodes.At(APos: Integer): Integer;
begin
  Result:= if APos < Length(FBytes) then FBytes[APos] else -1;
end;

{ One quoted part or one number. }
function TFormCodes.SkipPart(var ACodes: TArray<TFormCode>): Boolean;
begin
  Result:= At(FPos) in [QUOTE, NUMBER_SIGN];
  if not Result then Exit;
  Inc(FPos);
  if FBytes[FPos - 1] = QUOTE then
  begin
    while (At(FPos) >= 0) and not (At(FPos) in [QUOTE, LINE_FEED]) do Inc(FPos);
    Result:= At(FPos) = QUOTE;
    if Result then Inc(FPos);
    Exit;
  end;
  var Code: TFormCode;
  Code.Start:= FPos - 1;
  while InRange(At(FPos), Ord('0'), Ord('9')) do Inc(FPos);
  Code.Finish:= FPos;
  Code.Number:= StrToIntDef(TEncoding.ASCII.GetString(FBytes, Code.Start + 1, Code.Finish - Code.Start - 1), 0);
  Code.IsMarked:= At(Code.Start + 1) = Ord('0');
  ACodes:= ACodes + [Code];
end;

{ Moves behind the plus that joins two lines of one value. }
procedure TFormCodes.SkipJoin;
begin
  var I: Integer:= FPos;
  while InRange(At(I), 0, Ord(' ')) do Inc(I);
  if At(I) <> Ord('+') then Exit;
  Inc(I);
  while InRange(At(I), 0, Ord(' ')) do Inc(I);
  if At(I) in [QUOTE, NUMBER_SIGN] then FPos:= I;
end;

function TFormCodes.Next(out ACodes: TArray<TFormCode>): Boolean;
begin
  ACodes:= nil;
  while (ACodes = nil) and (FPos < Length(FBytes)) do
  begin
    case FBytes[FPos] of
      QUOTE, NUMBER_SIGN:
        while SkipPart(ACodes) do SkipJoin;
      Ord('{'):
        while (At(FPos) >= 0) and (At(FPos) <> Ord('}')) do Inc(FPos);
    else
      Inc(FPos);
    end;
  end;
  Result:= ACodes <> nil;
end;

{ Are the numbers of a value those of bytes? }
function AreBytes(const ACodes: TArray<TFormCode>): Boolean;
begin
  Result:= False;
  for var Code: TFormCode in ACodes do
  begin
    if (Code.Number > LAST_CODE) or Code.IsMarked then Exit(False);
    if Code.Number >= FIRST_CODE then Result:= True;
  end;
end;

function HasByteCodes(const ABytes: TBytes): Boolean;
begin
  var Values: TFormCodes:= TFormCodes.Create(ABytes);
  var Codes: TArray<TFormCode>;
  while Values.Next(Codes) do
    if AreBytes(Codes) then Exit(True);
  Result:= False;
end;

{ The numbers ACodes[AFirst..ALast] as characters; '' = no letters of the page. }
function CharactersOf(const ACodes: TArray<TFormCode>; AFirst, ALast: Integer; APage: TEncoding): string;
begin
  Result:= '';
  var Letters: string:= '';
  if APage = nil then
    for var I: Integer:= AFirst to ALast do Result:= Result + (if ACodes[I].IsMarked then '#' else '#0') + IntToStr(ACodes[I].Number) // dl:ok concat-in-loop@b57c -- the numbers of one value of a form
  else
  begin
    var Bytes: TBytes:= nil;
    for var I: Integer:= AFirst to ALast do Bytes:= Bytes + [Byte(ACodes[I].Number)];
    { strict: Windows gives another letter for half a pair }
    var Page: TSourcePage:= Default(TSourcePage);
    Page.TextPage:= APage.CodePage;
    var FirstBad: Integer;
    Letters:= Page.Text(Bytes, FirstBad);
    if FirstBad >= 0 then Exit;
  end;
  for var Letter: Char in Letters do Result:= Result + '#0' + IntToStr(Ord(Letter)); // dl:ok concat-in-loop@70fb -- the letters of one value of a form
end;

function CodesToCharacters(const ABytes: TBytes; APage: TEncoding): TBytes;
begin
  var Values: TFormCodes:= TFormCodes.Create(ABytes);
  var Codes: TArray<TFormCode>;
  var Done: Integer:= 0;
  var Target: TBytesStream:= TBytesStream.Create;
  try
    while Values.Next(Codes) do
    begin
      if (APage <> nil) and not AreBytes(Codes) then Continue;
      var I: Integer:= 0;
      while I <= High(Codes) do
      begin
        var Last: Integer:= I;
        while (Last < High(Codes)) and (Codes[Last + 1].Start = Codes[Last].Finish) and (Codes[Last + 1].Number >= FIRST_CODE) do Inc(Last);
        var Written: string:= if Codes[I].Number < FIRST_CODE then '' else CharactersOf(Codes, I, Last, APage);
        if Written = '' then Last:= if Codes[I].Number < FIRST_CODE then I else Last
        else
        begin
          Target.Write(ABytes, Done, Codes[I].Start - Done);
          Target.Write(TEncoding.ASCII.GetBytes(Written), 0, Length(Written));
          Done:= Codes[Last].Finish;
        end;
        I:= Last + 1;
      end;
    end;
    if Done = 0 then Exit(ABytes);
    Target.Write(ABytes, Done, Length(ABytes) - Done);
    Result:= Copy(Target.Bytes, 0, Target.Size);
  finally
    Target.Free;
  end;
end;

function CharactersToCodes(const AText: string; APage: TEncoding; out AMissing: Integer): string;
begin
  AMissing:= 0;
  var Parts: TArray<string>:= nil;
  var Bytes: TBytes:= TEncoding.ASCII.GetBytes(AText);
  var Values: TFormCodes:= TFormCodes.Create(Bytes);
  var Codes: TArray<TFormCode>;
  var Done: Integer:= 0;
  while Values.Next(Codes) do
  begin
    var IsText: Boolean:= False;
    for var Code: TFormCode in Codes do IsText:= IsText or (Code.Number > LAST_CODE);
    for var Code: TFormCode in Codes do
    begin
      if Code.Number < FIRST_CODE then Continue;
      var Letter: string:= Char(Min(Code.Number, Ord(High(Char))));
      var Written: TBytes:= APage.GetBytes(Letter);
      var IsSameNumber: Boolean:= (Length(Written) = 1) and (Written[0] = Code.Number);
      if (Code.Number > Ord(High(Char))) or (APage.GetString(Written) <> Letter) or not (IsText or IsSameNumber) then
      begin
        if AMissing = 0 then AMissing:= Code.Number;
        Continue;
      end;
      if IsSameNumber then Continue;
      Parts:= Parts + [AText.Substring(Done, Code.Start - Done)];
      for var B: Byte in Written do Parts:= Parts + ['#' + IntToStr(B)];
      Done:= Code.Finish;
    end;
  end;
  Result:= string.Join('', Parts) + AText.Substring(Done);
end;

{ ---- the binary form ---- }

const
  PREFIX_MARK = $F0;
  FLAG_CHILD_POS = $02;
  EXTENDED_SIZE = 10;
  WIDE_CHAR_SIZE = 2;

constructor TFormStream.Create(const pBytes: TBytes; pStart: Integer);
begin
  inherited Create;
  FProps:= TList<TFormPart>.Create;
  FAnsi := TList<TFormPart>.Create;
  FBytes:= pBytes;
  FPos  := pStart + Length(STREAM_MARK);
  ReadObject;
end;

destructor TFormStream.Destroy;
begin
  FAnsi.Free;
  FProps.Free;
  inherited;
end;

procedure TFormStream.Skip(pCount: Integer);
begin
  if (pCount < 0) or (pCount > Length(FBytes) - FPos) then raise EFormDamaged.Create('the binary form is damaged: a value goes past its end');
  Inc(FPos, pCount);
end;

function TFormStream.Take(pCount: Integer): Integer;
begin
  Result:= FPos;
  Skip(pCount);
end;

function TFormStream.Peek: Integer;
begin
  Result:= FBytes[Take(1)];
  Dec(FPos);
end;

function TFormStream.ReadLength: Integer;
begin
  Move(FBytes[Take(SizeOf(Integer))], Result, SizeOf(Integer));
end;

function TFormStream.ReadShort: string;
begin
  var Count: Integer:= FBytes[Take(1)];
  Result:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(Copy(FBytes, Take(Count), Count)));
end;

{ Items until an end mark: [an integer: the index] a list of properties. }
procedure TFormStream.SkipCollection;
begin
  while Peek <> Ord(vaNull) do
  begin
    if TValueType(Peek) in [vaInt8, vaInt16, vaInt32] then SkipValue;
    Skip(1); { vaList }
    ReadProps;
  end;
  Skip(1);
end;

procedure TFormStream.SkipValue;
begin
  var Part: TFormPart:= Default(TFormPart);
  Part.Start:= FPos;
  var Kind: TValueType:= TValueType(FBytes[Take(1)]);
  var Count: Integer:= 0;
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
        if Count > Length(FBytes) then Count:= -1;
        Count:= Count * WIDE_CHAR_SIZE;
      end;
    vaSet:
      begin
        var Item: string:= ReadShort;
        while Item <> '' do Item:= ReadShort;
      end;
    vaList:
      begin
        while Peek <> Ord(vaNull) do SkipValue;
        Count:= 1;
      end;
    vaCollection: SkipCollection;
  else
    raise EFormDamaged.CreateFmt('the binary form has a value of the unknown kind %d', [Ord(Kind)]);
  end;
  var From: Integer:= Take(Count);
  if Kind not in [vaString, vaLString] then Exit;
  Part.Finish:= FPos;
  for var I: Integer:= From to FPos - 1 do
    if FBytes[I] >= FIRST_CODE then
    begin
      FAnsi.Add(Part);
      Exit;
    end;
end;

{ The order is that of the text form: a collection property stands before the properties of its items. }
procedure TFormStream.ReadProps;
begin
  var Prop: TFormPart:= Default(TFormPart);
  Prop.Name:= ReadShort;
  while Prop.Name <> '' do
  begin
    Prop.Start:= FPos;
    var Index: Integer:= FProps.Add(Prop);
    SkipValue;
    Prop.Finish:= FPos;
    FProps[Index]:= Prop;
    Prop.Name:= ReadShort;
  end;
end;

procedure TFormStream.ReadObject;
begin
  if ((Peek and PREFIX_MARK) = PREFIX_MARK) and ((FBytes[Take(1)] and FLAG_CHILD_POS) <> 0) then SkipValue;
  ReadShort; { class }
  ReadShort; { name }
  ReadProps;
  while Peek <> Ord(vaNull) do ReadObject;
  Skip(1);
end;

function TFormStream.WithWideStrings(pPage: TEncoding): TBytes;
const
  SHORT_HEAD = 2; { the kind and one byte of length }
  LONG_HEAD  = 5; { the kind and four bytes of length }
begin
  if FAnsi.Count = 0 then Exit(FBytes);
  var Done: Integer:= 0;
  var Target: TBytesStream:= TBytesStream.Create;
  try
    for var Part: TFormPart in FAnsi do
    begin
      var Start: Integer:= Part.Start + (if FBytes[Part.Start] = Ord(vaString) then SHORT_HEAD else LONG_HEAD);
      var Letters: string:= pPage.GetString(FBytes, Start, Part.Finish - Start);
      var Head: TBytes:= [Byte(Ord(vaWString)), 0, 0, 0, 0];
      var Count: Integer:= Length(Letters);
      Move(Count, Head[1], SizeOf(Count));
      Target.Write(FBytes, Done, Part.Start - Done);
      Target.Write(Head, 0, Length(Head));
      Target.Write(TEncoding.Unicode.GetBytes(Letters), 0, Count * WIDE_CHAR_SIZE);
      Done:= Part.Finish;
    end;
    Target.Write(FBytes, Done, Length(FBytes) - Done);
    Result:= Copy(Target.Bytes, 0, Target.Size);
  finally
    Target.Free;
  end;
end;

{ The offset of the stream; -1 = none. }
function StreamStart(const ABytes: TBytes): Integer;
begin
  for var I: Integer:= 0 to Min(Length(ABytes), HEADER_LIMIT) - 1 do
    if HasMark(ABytes, I, STREAM_MARK) then Exit(I);
  Result:= -1;
end;

function FormInItsPage(const ABytes: TBytes; const APath: string): TBytes;
begin
  Result:= ABytes;
  var IsOld: Boolean;
  var Page: TEncoding:= DeclaredEncoding(APath, IsOld);
  if (Page = nil) or not IsBinaryForm(ABytes) then Exit;
  var Start: Integer:= StreamStart(ABytes);
  if Start < 0 then Exit;
  var Stream: TFormStream:= nil;
  try
    try
      Stream:= TFormStream.Create(ABytes, Start);
      Result:= Stream.WithWideStrings(Page);
    except
      on EFormDamaged do Result:= ABytes; { the RTL says what is wrong with it }
    end;
  finally
    Stream.Free;
  end;
end;

function WithoutBinaryValues(const AText: TBytes): TBytes;
var
  Used: Integer;

  procedure Keep(AByte: Byte);
  begin
    Result[Used]:= AByte;
    Inc(Used);
  end;

  { The index of the brace that closes the value opened at AOpen; -1 when none does. }
  function ClosingBrace(AOpen: Integer): Integer;
  begin
    for var I: Integer:= AOpen + 1 to High(AText) do
      if AText[I] = Ord('}') then Exit(I);
    Result:= -1;
  end;

  { The index past the last line end before AClose; AOpen + 1 when the value is on one line. }
  function LastLineStart(AOpen, AClose: Integer): Integer;
  begin
    Result:= AClose;
    while (Result > AOpen + 1) and (AText[Result - 1] <> Ord(#10)) do Dec(Result);
  end;

begin
  SetLength(Result, Length(AText));
  Used:= 0;
  var InString: Boolean:= False;
  var I: Integer:= 0;
  while I <= High(AText) do
  begin
    Keep(AText[I]);
    if AText[I] = Ord('''') then InString:= not InString
    else if AText[I] = Ord(#10) then InString:= False;
    var Close: Integer:= if (AText[I] = Ord('{')) and not InString then ClosingBrace(I) else -1;
    if Close > 0 then
    begin
      var Tail: Integer:= LastLineStart(I, Close);
      for var K: Integer:= I + 1 to Tail - 1 do
        if AText[K] in [Ord(#13), Ord(#10)] then Keep(AText[K]);
      for var K: Integer:= Tail to Close - 1 do Keep(Ord(' '));
      I:= Close - 1;
    end;
    Inc(I);
  end;
  SetLength(Result, Used);
end;

end.
