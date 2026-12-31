unit DRagLint.Report.FontCode;

{ drag-lint 2.7 -- lane FONTS27: the font names Pascal code sets. Token level, no index and no types: a chain that ends in
  `.Font.Name` (the word before Name ends in Font) or in `.<any>FontName` on the left of `:=`, `Name :=` inside `with <any>.Font do`,
  `<any>.Font := <other>` and `<any>.Font.Assign(<other>)`.

  A value is known when it is made of string literals and string constants. A constant counts only when it is declared once in the
  file itself or in one unit the file uses, and no variable, parameter or field of the file has its name; anything else is
  reported as not known. Comments and strings are no code; both branches of a conditional directive are.

  2.13, lane FLOW314: the same for sizes. Font.Size and Font.Height are known when they are numbers, whole-number constants, or
  + - * div mod and parentheses over them. 2.16, lane FORMS316: MulDiv too, and the size of another font when the caller knows it. }

interface

uses
  System.Generics.Collections;

type
  /// <summary>What an assignment says about the font.</summary>
  TFontCodeKind = (fckNamed, fckComputed, fckCopied);

  /// <summary>A stretch of a code file: where the text of a value stands.</summary>
  TFontSpan = record
    /// <summary>The full path of the file.</summary>
    Path: string;
    /// <summary>1-based character position in the text the unit was created with.</summary>
    Start: Integer;
    /// <summary>Number of characters.</summary>
    Count: Integer;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>The constant whose declaration holds the value; '' for a value written in the statement itself.</summary>
    ConstName: string;
  end;

  /// <summary>One statement that sets a font.</summary>
  TFontCodePlace = record
    /// <summary>What it says about the font.</summary>
    Kind: TFontCodeKind;
    /// <summary>The font name; '' unless fckNamed.</summary>
    Font: string;
    /// <summary>The code before the font property, or `Self`.</summary>
    Component: string;
    /// <summary>The font property.</summary>
    Prop: string;
    /// <summary>The value as written, one line, cut when long; '' for fckNamed.</summary>
    Text: string;
    /// <summary>1-based line of the assignment.</summary>
    Line: Integer;
    /// <summary>Where the name is written: the literal, or every declaration of the one constant. Empty when the name is not
    /// known, or joined from a constant and something else.</summary>
    Spans: TArray<TFontSpan>;
    /// <summary>Position of the constant in the statement; 0 = no constant.</summary>
    ConstPos: Integer;
  end;

  /// <summary>One statement that sets the size of a font.</summary>
  TFontSizePlace = record
    /// <summary>The code before the font property, or `Self`.</summary>
    Component: string;
    /// <summary>The font property.</summary>
    Prop: string;
    /// <summary>The number with its sign; 0 when it is not known.</summary>
    Value: Integer;
    /// <summary>False when the value holds more than numbers, whole-number constants and + - * div mod.</summary>
    Known: Boolean;
    /// <summary>Where the number comes from when it is not written as one: `SMALL - 1, with SMALL = 8 (uSizes.pas, line 5)`.</summary>
    Origin: string;
    /// <summary>True for Font.Height, False for Font.Size.</summary>
    IsHeight: Boolean;
    /// <summary>1-based line of the assignment.</summary>
    Line: Integer;
  end;

  /// <summary>The kinds of Pascal token this reader tells apart.</summary>
  TFontTokenKind = (ftkWord, ftkString, ftkOther);

  /// <summary>One token.</summary>
  TFontToken = record
    /// <summary>The kind.</summary>
    Kind: TFontTokenKind;
    /// <summary>The token as written.</summary>
    Text: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>1-based character position.</summary>
    Start: Integer;
  end;

  /// <summary>One call that loads a font file.</summary>
  TFontLoad = record
    /// <summary>The routine as written: AddFontResource, AddFontResourceEx, AddFontMemResourceEx.</summary>
    Routine: string;
    /// <summary>The last part of the first argument that names a font file, as in ExtractFilePath(..) + 'Acme.ttf'; '' = not known.</summary>
    FileName: string;
    /// <summary>The first argument as written, one line, cut when long.</summary>
    Argument: string;
    /// <summary>1-based line of the call.</summary>
    Line: Integer;
  end;

  /// <summary>A font size that code reads: Label1.Font.Size on the right of an assignment.</summary>
  TFontSizeAsk = record
    /// <summary>The code before the font property, or `Self`.</summary>
    Component: string;
    /// <summary>The font property.</summary>
    Prop: string;
    /// <summary>True for Height, False for Size.</summary>
    IsHeight: Boolean;
    /// <summary>The component whose font size the statement sets.</summary>
    Target: string;
  end;

  /// <summary>Tells the size a font has before the statement runs.</summary>
  /// <param name="pAsk">What the code reads.</param>
  /// <param name="pValue">Receives the number with its sign.</param>
  /// <param name="pWhere">Receives where it comes from: `uMain.dfm, line 12`.</param>
  /// <returns>False when that is not known.</returns>
  TStoredFontSize = reference to function(const pAsk: TFontSizeAsk; out pValue: Integer; out pWhere: string): Boolean;

  TFontConstants = class;

  /// <summary>One code file as tokens, with the string constants it declares.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TFontCodeUnit = class
  private type
    TConstant = record
      Value: string;
      Typed: Boolean;
      Known: Boolean; { False: declared twice with different values }
      Spans: TArray<TFontSpan>; { the value of each declaration }
      ValueStarts: TArray<Integer>; { the token where the value of each declaration begins }
      NameStarts: TArray<Integer>;
    end;
    TWithRegion = record
      First, Last: Integer;
      Target: string;
      Tail: string; { the last word of the target }
    end;
  private
    FPath: string;
    FTokens: TArray<TFontToken>;
    FUses: TDictionary<string, Boolean>;
    FConstants: TDictionary<string, TConstant>;
    FHidden: TDictionary<string, Boolean>;
    FAssigned: TDictionary<string, Boolean>;
    FProperties: TDictionary<string, Boolean>;
    FWiths: TList<TWithRegion>;
    FParents: TDictionary<string, string>;
    FStored: TStoredFontSize; { while SizePlaces runs }
    FTarget: string;
    function SpanOf(pFirst, pLast: Integer; const pConstName: string): TFontSpan;
    procedure ReadClass(pIndex: Integer);
    function Tok(pIndex: Integer): string;
    function IsWord(pIndex: Integer): Boolean;
    function Text(pFirst, pLast: Integer): string;
    function LiteralAt(var pIndex: Integer; out pValue: string): Boolean;
    function ReadConstants(pIndex: Integer): Integer;
    function ConstantAt(pIndex: Integer): Integer;
    procedure ReadDeclarations;
    procedure HideNames(pColon: Integer);
    procedure ReadWith(pIndex: Integer);
    function StatementEnd(pIndex: Integer): Integer;
    function ChainStart(pLast: Integer): Integer;
    function SkipBack(pClose: Integer): Integer;
    function WithComponent(pIndex, pRegion: Integer): string;
    function FontOfWith(pIndex: Integer; out pProp, pComponent: string): Boolean;
    function Owner(pFirst, pLast: Integer): string;
    procedure SetValue(var pPlace: TFontCodePlace; pFirst: Integer; const pConstants: TFontConstants);
    function PlaceAt(pIndex: Integer; const pConstants: TFontConstants; out pPlace: TFontCodePlace): Boolean;
    function AssignCallAt(pIndex: Integer; out pPlace: TFontCodePlace): Boolean;
    function IsFontSize(pLast: Integer; out pProp, pComponent: string): Boolean;
    function SizeAt(pIndex: Integer; const pConstants: TFontConstants; out pPlace: TFontSizePlace): Boolean;
    function SumAt(var pIndex: Integer; const pConstants: TFontConstants; pHops: Integer; var pOrigin: string; out pValue: Integer): Boolean;
    function ProductAt(var pIndex: Integer; const pConstants: TFontConstants; pHops: Integer; var pOrigin: string; out pValue: Integer): Boolean;
    function FactorAt(var pIndex: Integer; const pConstants: TFontConstants; pHops: Integer; var pOrigin: string; out pValue: Integer): Boolean;
    function MulDivAt(var pIndex: Integer; const pConstants: TFontConstants; pHops: Integer; var pOrigin: string; out pValue: Integer): Boolean;
    function DeclaredNumber(const pItem: TConstant; const pConstants: TFontConstants; pHops: Integer; out pValue: Integer; out pLine: Integer): Boolean;
    function ArgumentEnd(pOpen: Integer): Integer;
    function PartAt(var pIndex: Integer; const pConstants: TFontConstants; out pValue: string): Boolean;
    function IsFontCheck(pIndex: Integer): Boolean;
  public
    /// <summary>Reads the tokens and the declarations.</summary>
    /// <param name="pPath">The full path of the file.</param>
    /// <param name="pText">Its text.</param>
    constructor Create(const pPath, pText: string);
    /// <summary>Frees the tables.</summary>
    destructor Destroy; override;
    /// <summary>The statements that set a font, in file order.</summary>
    /// <param name="pConstants">The constants of all files that were read; not owned.</param>
    /// <returns>The places.</returns>
    function FontPlaces(const pConstants: TFontConstants): TArray<TFontCodePlace>;
    /// <summary>The statements that set the size or height of a font, in file order.</summary>
    /// <param name="pConstants">The constants of all files that were read; not owned.</param>
    /// <param name="pStored">Tells the sizes the code reads from other fonts; nil = they are not known.</param>
    /// <returns>The places. A size that is worked out from anything else is there with Known = False.</returns>
    function SizePlaces(const pConstants: TFontConstants; const pStored: TStoredFontSize = nil): TArray<TFontSizePlace>;
    /// <summary>The fonts the code asks Windows for before it uses them: Screen.Fonts.IndexOf('X'), and a call of a routine whose name
    /// holds Font and Exist, Install or Avail: FontExists('X').</summary>
    /// <param name="pConstants">The constants of all files that were read; not owned.</param>
    /// <returns>The names, and CHECKS_OWN_FONT when the argument is the name of a font property (Font.Name).</returns>
    function CheckedFonts(const pConstants: TFontConstants): TArray<string>;
    /// <summary>The calls of AddFontResource, AddFontResourceEx and AddFontMemResourceEx.</summary>
    /// <param name="pConstants">The constants of all files that were read; not owned.</param>
    /// <returns>The calls, in file order; the declarations of the routines are left out.</returns>
    function FontLoads(const pConstants: TFontConstants): TArray<TFontLoad>;
    /// <summary>The string literals of the file, each as one token.</summary>
    /// <param name="pValue">The decoded text to look for, compared exactly.</param>
    /// <returns>Their places, in file order.</returns>
    function LiteralsOf(const pValue: string): TArray<TFontSpan>;
    /// <summary>The first ancestor of a class this file declares.</summary>
    /// <param name="pClass">The class, without case.</param>
    /// <param name="pParent">Receives the ancestor as written, without a unit name; '' for a class without one.</param>
    /// <returns>False when the file does not declare the class.</returns>
    function ClassParent(const pClass: string; out pParent: string): Boolean;
    /// <summary>The classes this file declares, in lower case.</summary>
    /// <returns>The names, in no order.</returns>
    function ClassNames: TArray<string>;
    /// <summary>Does the file name a unit in its uses clauses?</summary>
    /// <param name="pUnit">The unit name, without case.</param>
    /// <returns>True when it does.</returns>
    function UsesUnit(const pUnit: string): Boolean;
    /// <summary>The full path of the file.</summary>
    property Path: string read FPath;
  end;

  /// <summary>Finds string and whole-number constants over the files of a report.</summary>
  TFontConstants = class
  private
    FUnits: TObjectList<TFontCodeUnit>;
    FUnknown: TDictionary<string, Boolean>;
  public
    /// <summary>Keeps the list of files.</summary>
    /// <param name="pUnits">All files; not owned, must outlive this object.</param>
    constructor Create(const pUnits: TObjectList<TFontCodeUnit>);
    /// <summary>Frees the list of unknown names.</summary>
    destructor Destroy; override;
    /// <summary>The number a constant stands for, as one file sees it.</summary>
    /// <param name="pFrom">The file with the reference.</param>
    /// <param name="pQualifier">The unit name before the constant in lower case, or ''.</param>
    /// <param name="pName">The constant.</param>
    /// <param name="pHops">How many constants led here: a chain of more than eight has no value.</param>
    /// <param name="pValue">Receives the number.</param>
    /// <param name="pWhere">Receives `uSizes.pas, line 5`.</param>
    /// <returns>False when the name is not exactly one number for that file: a variable, parameter or property of the file has the
    /// name, two used units give it different values, or no file that was read declares it (see TakeUnknown).</returns>
    function FindNumber(const pFrom: TFontCodeUnit; const pQualifier, pName: string; pHops: Integer; out pValue: Integer; out pWhere: string): Boolean;
    /// <summary>The names FindNumber was asked for since the last call and that no file it could look at declares.</summary>
    /// <returns>The names in lower case, in no order. The list is empty afterwards.</returns>
    function TakeUnknown: TArray<string>;
    /// <summary>The value of a constant as one file sees it.</summary>
    /// <param name="pFrom">The file with the reference.</param>
    /// <param name="pQualifier">The unit name before the constant in lower case, or ''.</param>
    /// <param name="pName">The constant.</param>
    /// <param name="pValue">Receives the value.</param>
    /// <returns>False when the name is not exactly one string constant for that file.</returns>
    function Find(const pFrom: TFontCodeUnit; const pQualifier, pName: string; out pValue: string): Boolean; overload;
    /// <summary>As the other Find; it also gives the declarations the value comes from.</summary>
    /// <param name="pFrom">The file with the reference.</param>
    /// <param name="pQualifier">The unit name before the constant in lower case, or ''.</param>
    /// <param name="pName">The constant.</param>
    /// <param name="pValue">Receives the value.</param>
    /// <param name="pSpans">Receives the value of every declaration; more than one when a conditional directive or two used
    /// units declare it with the same text.</param>
    /// <returns>False when the name is not exactly one string constant for that file.</returns>
    function Find(const pFrom: TFontCodeUnit; const pQualifier, pName: string; out pValue: string; out pSpans: TArray<TFontSpan>): Boolean; overload;
    /// <summary>Every place that names a constant, in all files that can see it.</summary>
    /// <param name="pDecl">The declaration, as Find gives it.</param>
    /// <returns>The places. A file that also has a variable or parameter of that name is counted in: which of the two is
    /// meant is not decided here.</returns>
    function UsesOf(const pDecl: TFontSpan): TArray<TFontSpan>;
  end;

const
  /// <summary>What CheckedFonts gives for a check of the name a font property holds.</summary>
  CHECKS_OWN_FONT = '*';
  /// <summary>The extensions of font files.</summary>
  FONT_FILE_EXTENSIONS: array[0..3] of string = ('.ttf', '.otf', '.ttc', '.fon');

/// <summary>Decodes a Delphi string literal: quoted parts, #nn characters and + between them.</summary>
/// <param name="pText">The literal as written.</param>
/// <param name="pValue">Receives the text.</param>
/// <returns>False when pText holds anything else.</returns>
function DecodeStringLiteral(const pText: string; out pValue: string): Boolean;

implementation

uses
  Winapi.Windows,
  DRagLint.Core.Encoding,
  System.SysUtils
, System.StrUtils
, System.Math
  ;

const
  QUOTE = '''';
  WORD_FONT = 'Font';
  WORD_FONT_NAME = 'FontName';
  WORD_NAME = 'Name';
  WORD_SIZE = 'Size';
  WORD_HEIGHT = 'Height';
  WORD_ASSIGN = 'Assign';
  SELF_NAME = 'Self';
  ASSIGN_SIGN = ':=';
  WORD_PROPERTY = 'property';
  END_WORDS: array[0..5] of string = (';', 'end', 'else', 'until', 'except', 'finally'); { behind a value }
  MAX_HOPS = 8;
  WORD_HANDLE = 'Handle';
  WORD_FONTS = 'Fonts';
  WORD_INDEX_OF = 'IndexOf';
  CHECK_WORDS: array[0..2] of string = ('Exist', 'Install', 'Avail');
  ROUTINE_WORDS: array[0..1] of string = ('function', 'procedure');
  LOAD_ROUTINES: array[0..6] of string = ('AddFontResource', 'AddFontResourceA', 'AddFontResourceW', 'AddFontResourceEx', 'AddFontResourceExA',
    'AddFontResourceExW', 'AddFontMemResourceEx');
  DOT_STEP = 2; { a word and the sign beside it }
  MAX_TEXT = 100;
  ELLIPSIS = '...';
  { a word that cannot be the last word of a designator }
  STOP_WORDS: array[0..19] of string = ('then', 'else', 'do', 'begin', 'if', 'while', 'until', 'and', 'or', 'not', 'repeat', 'try',
    'finally', 'except', 'of', 'end', 'to', 'downto', 'in', 'with');
  { what ends a const section }
  SECTION_WORDS: array[0..27] of string = ('type', 'var', 'threadvar', 'const', 'resourcestring', 'label', 'procedure', 'function',
    'constructor', 'destructor', 'class', 'operator', 'begin', 'end', 'implementation', 'interface', 'initialization',
    'finalization', 'exports', 'uses', 'private', 'protected', 'public', 'published', 'strict', 'property', 'asm', 'case');
  { properties that end in Font and hold a Boolean }
  SWITCH_WORDS: array[0..3] of string = ('ParentFont', 'DesktopFont', 'UseFont', 'HasFont');
  BLOCK_WORDS: array[0..4] of string = ('begin', 'case', 'try', 'asm', 'record');

{ ---------- tokens ---------- }

type
  TFontLexer = record
  private
    FText: string;
    FPos: Integer;
    FLine: Integer;
    FTokens: TList<TFontToken>;
    function Next(pAhead: Integer = 0): Char;
    procedure Step(pCount: Integer = 1);
    procedure SkipPast(const pCloser: string);
    procedure SkipString;
    procedure Add(pKind: TFontTokenKind; pStart, pLine: Integer);
    procedure ReadOne;
  public
    class function Run(const pText: string): TArray<TFontToken>; static;
  end;

function IsNameChar(pChar: Char): Boolean;
begin
  Result:= CharInSet(pChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']) or (pChar > #127);
end;

function TFontLexer.Next(pAhead: Integer): Char;
begin
  Result:= if FPos + pAhead <= Length(FText) then FText[FPos + pAhead] else #0;
end;

procedure TFontLexer.Step(pCount: Integer);
begin
  for var I:= 1 to pCount do
  begin
    if (Next = #10) or ((Next = #13) and (Next(1) <> #10)) then
      Inc(FLine);
    Inc(FPos);
  end;
end;

procedure TFontLexer.SkipPast(const pCloser: string);
begin
  while (FPos <= Length(FText)) and (Copy(FText, FPos, Length(pCloser)) <> pCloser) do
    Step;
  Step(Length(pCloser));
end;

{ One quoted part; a text block ('''  line end ... ''') is one part too. An open literal ends with its line. }
procedure TFontLexer.SkipString;
const
  BLOCK_QUOTE = QUOTE + QUOTE + QUOTE;
begin
  if (Copy(FText, FPos, Length(BLOCK_QUOTE)) = BLOCK_QUOTE) and CharInSet(Next(Length(BLOCK_QUOTE)), [#10, #13]) then
  begin
    Step(Length(BLOCK_QUOTE));
    SkipPast(BLOCK_QUOTE);
    Exit;
  end;
  Step;
  while not CharInSet(Next, [#0, #10, #13, QUOTE]) do
    Step;
  if Next = QUOTE then
    Step;
end;

procedure TFontLexer.Add(pKind: TFontTokenKind; pStart, pLine: Integer);
begin
  var Token: TFontToken;
  Token.Kind:= pKind;
  Token.Text:= Copy(FText, pStart, FPos - pStart);
  Token.Line:= pLine;
  Token.Start:= pStart;
  FTokens.Add(Token);
end;

procedure TFontLexer.ReadOne;
begin
  var Start:= FPos;
  var Line:= FLine;
  if Next <= ' ' then
    Step
  else if Next = '{' then
    SkipPast('}')
  else if (Next = '(') and (Next(1) = '*') then
  begin
    Step(Length('(*'));
    SkipPast('*)');
  end
  else if (Next = '/') and (Next(1) = '/') then
    while not CharInSet(Next, [#0, #10, #13]) do
      Step
  else if CharInSet(Next, [QUOTE, '#']) then
  begin
    { 'a'#39'b' is one literal }
    while CharInSet(Next, [QUOTE, '#']) do
      if Next = QUOTE then
        SkipString
      else
      begin
        Step;
        while CharInSet(Next, ['0'..'9', 'A'..'F', 'a'..'f', '$']) do
          Step;
      end;
    Add(ftkString, Start, Line);
  end
  else if IsNameChar(Next) then
  begin
    while IsNameChar(Next) do
      Step;
    Add(ftkWord, Start, Line);
  end
  else if Next = '&' then
    Step { &Name is Name }
  else
  begin
    Step(if (Next = ':') and (Next(1) = '=') then Length(ASSIGN_SIGN) else 1);
    Add(ftkOther, Start, Line);
  end;
end;

class function TFontLexer.Run(const pText: string): TArray<TFontToken>;
begin
  var Lexer:= Default(TFontLexer);
  Lexer.FText:= pText;
  Lexer.FPos:= 1;
  Lexer.FLine:= 1;
  Lexer.FTokens:= TList<TFontToken>.Create;
  try
    while Lexer.FPos <= Length(pText) do
      Lexer.ReadOne;
    Result:= Lexer.FTokens.ToArray;
  finally
    Lexer.FTokens.Free;
  end;
end;

function DecodeStringLiteral(const pText: string; out pValue: string): Boolean;
begin
  pValue:= '';
  Result:= pText <> '';
  var I:= 1;
  while I <= Length(pText) do
    if pText[I] = QUOTE then
    begin
      Inc(I);
      while (I <= Length(pText)) and ((pText[I] <> QUOTE) or (Copy(pText, I + 1, 1) = QUOTE)) do
      begin
        if pText[I] = QUOTE then
          Inc(I); { a doubled quote is one }
        pValue:= pValue + pText[I];  // dl:ok concat-in-loop@d351 -- 2026-12-24 FONTS27: a few short parts of one literal or expression
        Inc(I);
      end;
      if I > Length(pText) then
        Exit(False);
      Inc(I);
    end
    else if pText[I] = '#' then
    begin
      var Start:= I + 1;
      Inc(I);
      while (I <= Length(pText)) and CharInSet(pText[I], ['0'..'9', 'A'..'F', 'a'..'f', '$']) do
        Inc(I);
      var Code: Integer;
      if not (TryStrToInt(Copy(pText, Start, I - Start), Code) and InRange(Code, 0, Ord(High(Char)))) then
        Exit(False);
      pValue:= pValue + Char(Code);  // dl:ok concat-in-loop@ea59 -- 2026-12-24 FONTS27: a few short parts of one literal or expression
    end
    else if CharInSet(pText[I], ['+', ' ']) then
      Inc(I)
    else
      Exit(False);
end;

{ ---------- one file ---------- }

constructor TFontCodeUnit.Create(const pPath, pText: string);
begin
  inherited Create;
  FPath:= pPath;
  FUses:= TDictionary<string, Boolean>.Create;
  FConstants:= TDictionary<string, TConstant>.Create;
  FHidden:= TDictionary<string, Boolean>.Create;
  FAssigned:= TDictionary<string, Boolean>.Create;
  FProperties:= TDictionary<string, Boolean>.Create;
  FWiths:= TList<TWithRegion>.Create;
  FParents:= TDictionary<string, string>.Create;
  FTokens:= TFontLexer.Run(pText);
  ReadDeclarations;
end;

destructor TFontCodeUnit.Destroy;
begin
  FParents.Free;
  FWiths.Free;
  FProperties.Free;
  FAssigned.Free;
  FHidden.Free;
  FConstants.Free;
  FUses.Free;
  inherited;
end;

function TFontCodeUnit.Tok(pIndex: Integer): string;
begin
  Result:= if InRange(pIndex, 0, High(FTokens)) then FTokens[pIndex].Text else '';
end;

function TFontCodeUnit.IsWord(pIndex: Integer): Boolean;
begin
  Result:= InRange(pIndex, 0, High(FTokens)) and (FTokens[pIndex].Kind = ftkWord);
end;

function TFontCodeUnit.SpanOf(pFirst, pLast: Integer; const pConstName: string): TFontSpan;
begin
  Result.Path:= FPath;
  Result.Start:= FTokens[pFirst].Start;
  Result.Count:= FTokens[pLast].Start + Length(FTokens[pLast].Text) - Result.Start;
  Result.Line:= FTokens[pFirst].Line;
  Result.ConstName:= pConstName;
end;

function TFontCodeUnit.LiteralsOf(const pValue: string): TArray<TFontSpan>;
begin
  Result:= nil;
  for var I:= 0 to High(FTokens) do
  begin
    var Value: string;
    if (FTokens[I].Kind = ftkString) and DecodeStringLiteral(FTokens[I].Text, Value) and (Value = pValue) then
      Result:= Result + [SpanOf(I, I, '')];
  end;
end;

{ `TName = class [abstract | sealed] [(TParent, IFace)]`; pIndex is `class`. A forward declaration and `class of` declare nothing. }
procedure TFontCodeUnit.ReadClass(pIndex: Integer);
begin
  if (Tok(pIndex - 1) <> '=') or not IsWord(pIndex - DOT_STEP) then
    Exit;
  var At:= pIndex + 1;
  if MatchText(Tok(At), ['abstract', 'sealed']) then
    Inc(At);
  if MatchText(Tok(At), [';', 'of']) then
    Exit;
  var Parent:= '';
  if Tok(At) = '(' then
  begin
    Inc(At);
    while IsWord(At) and (Tok(At + 1) = '.') do
      Inc(At, DOT_STEP);
    Parent:= Tok(At);
  end;
  FParents.AddOrSetValue(LowerCase(Tok(pIndex - DOT_STEP)), Parent);
end;

function TFontCodeUnit.ClassParent(const pClass: string; out pParent: string): Boolean;
begin
  Result:= FParents.TryGetValue(LowerCase(pClass), pParent);
end;

function TFontCodeUnit.ClassNames: TArray<string>;
begin
  Result:= FParents.Keys.ToArray;
end;

function TFontCodeUnit.UsesUnit(const pUnit: string): Boolean;
begin
  Result:= FUses.ContainsKey(LowerCase(pUnit));
end;

{ The code of a token range on one line, spaced only where two words or signs need it. }
function TFontCodeUnit.Text(pFirst, pLast: Integer): string;
begin
  Result:= '';
  for var I:= pFirst to Min(pLast, High(FTokens)) do
  begin
    var Tight:= (I = pFirst) or MatchStr(Tok(I), ['.', ',', ')', ']', '^', '(', '[']) or MatchStr(Tok(I - 1), ['.', '(', '[', '@']);
    Result:= Result + (if Tight then '' else ' ') + Tok(I);  // dl:ok concat-in-loop@779d -- 2026-12-24 FONTS27: a few short parts of one literal or expression
  end;
  if Length(Result) > MAX_TEXT then
    Result:= Copy(Result, 1, MAX_TEXT) + ELLIPSIS;
end;

{ A joined literal from pIndex on; pIndex moves behind it. }
function TFontCodeUnit.LiteralAt(var pIndex: Integer; out pValue: string): Boolean;
begin
  pValue:= '';
  repeat
    if not InRange(pIndex, 0, High(FTokens)) or (FTokens[pIndex].Kind <> ftkString) then
      Exit(False);
    var Part: string;
    if not DecodeStringLiteral(Tok(pIndex), Part) then
      Exit(False);
    pValue:= pValue + Part;  // dl:ok concat-in-loop@bf60 -- 2026-12-24 FONTS27: a few short parts of one literal or expression
    Inc(pIndex);
    Result:= Tok(pIndex) <> '+';
    if not Result then
      Inc(pIndex);
  until Result;
end;

{ One declaration `Name [: type] = value ;` of a const section. Returns the index behind it. A constant that is no string hides
  a string constant of the same name in another unit. }
function TFontCodeUnit.ConstantAt(pIndex: Integer): Integer;
begin
  var Name:= LowerCase(Tok(pIndex));
  var At:= pIndex + 1;
  var Item:= Default(TConstant);
  Item.Typed:= Tok(At) = ':';
  if Item.Typed then
    while (At <= High(FTokens)) and (Tok(At) <> '=') and (Tok(At) <> ';') do
      Inc(At);
  Inc(At);
  var ValueAt:= At;
  Item.Known:= LiteralAt(At, Item.Value) and (Tok(At) = ';');
  if Item.Known then
    Item.Spans:= [SpanOf(ValueAt, At - 1, Tok(pIndex))];
  Item.NameStarts:= [FTokens[pIndex].Start];
  Item.ValueStarts:= [ValueAt];
  var Prior: TConstant;
  if FConstants.TryGetValue(Name, Prior) then
  begin
    Item.Known:= Item.Known and Prior.Known and (Prior.Value = Item.Value);
    Item.Spans:= Prior.Spans + Item.Spans;
    Item.NameStarts:= Prior.NameStarts + Item.NameStarts;
    Item.ValueStarts:= Prior.ValueStarts + Item.ValueStarts;
    Item.Typed:= Item.Typed or Prior.Typed;
  end;
  FConstants.AddOrSetValue(Name, Item);
  var Depth:= 0;
  while (At <= High(FTokens)) and ((Tok(At) <> ';') or (Depth > 0)) do
  begin
    if MatchStr(Tok(At), ['(', '[']) then
      Inc(Depth)
    else if MatchStr(Tok(At), [')', ']']) then
      Dec(Depth);
    Inc(At);
  end;
  Result:= At + 1;
end;

{ A const or resourcestring section; returns the index of the first token behind it. }
function TFontCodeUnit.ReadConstants(pIndex: Integer): Integer;
begin
  Result:= pIndex;
  while IsWord(Result) and not MatchText(Tok(Result), SECTION_WORDS) and MatchStr(Tok(Result + 1), ['=', ':']) do
    Result:= ConstantAt(Result);
end;

{ The names before the colon of `A, B: Type`: variables, parameters, fields. }
procedure TFontCodeUnit.HideNames(pColon: Integer);
begin
  var At:= pColon - 1;
  while IsWord(At) and not SameText(Tok(At - 1), WORD_PROPERTY) do
  begin
    FHidden.AddOrSetValue(LowerCase(Tok(At)), True);
    if Tok(At - 1) <> ',' then
      Break;
    Dec(At, DOT_STEP);
  end;
end;

procedure TFontCodeUnit.ReadDeclarations;
begin
  var Depth:= 0;
  var I:= 0;
  while I <= High(FTokens) do
  begin
    var Word:= LowerCase(Tok(I));
    var Next:= I + 1;
    if Word = '(' then
      Inc(Depth)
    else if Word = ')' then
      Depth:= Max(0, Depth - 1)
    else if (Depth = 0) and MatchStr(Word, ['const', 'resourcestring']) then
      Next:= ReadConstants(I + 1)
    else if MatchStr(Word, ['uses', 'contains']) and (Tok(I - 1) <> '.') then
      while (Next <= High(FTokens)) and (Tok(Next) <> ';') do
      begin
        var First:= Next;
        while IsWord(Next) and (Tok(Next + 1) = '.') do
          Inc(Next, DOT_STEP);
        if IsWord(Next) and not SameText(Tok(Next), 'in') then
          FUses.AddOrSetValue(LowerCase(Text(First, Next)), True);
        Inc(Next);
      end
    else if Word = 'with' then
      ReadWith(I)
    else if Word = 'class' then
      ReadClass(I)
    else if (Word = WORD_PROPERTY) and IsWord(I + 1) then
      FProperties.AddOrSetValue(LowerCase(Tok(I + 1)), True)
    else if Word = ':' then
      HideNames(I)
    else if (Word = ASSIGN_SIGN) and IsWord(I - 1) and (Tok(I - 2) <> '.') then
      FAssigned.AddOrSetValue(LowerCase(Tok(I - 1)), True);
    I:= Next;
  end;
end;

{ The last token of the statement that starts at pIndex. }
function TFontCodeUnit.StatementEnd(pIndex: Integer): Integer;
begin
  Result:= pIndex;
  var Depth:= 0;
  var OpenIfs:= 0;
  while Result <= High(FTokens) do
  begin
    if (Depth = 0) and SameText(Tok(Result), 'if') then
      Inc(OpenIfs)
    else if (Depth = 0) and (OpenIfs > 0) and SameText(Tok(Result), 'else') then
      Dec(OpenIfs)
    else if MatchText(Tok(Result), BLOCK_WORDS) then
      Inc(Depth)
    else if SameText(Tok(Result), 'end') then
    begin
      if Depth <= 1 then
        Exit;
      Dec(Depth);
    end
    else if (Depth = 0) and ((Tok(Result) = ';') or MatchText(Tok(Result), ['else', 'until', 'except', 'finally'])) then
      Exit;
    Inc(Result);
  end;
end;

procedure TFontCodeUnit.ReadWith(pIndex: Integer);
begin
  var At:= pIndex + 1;
  while (At <= High(FTokens)) and not SameText(Tok(At), 'do') and (Tok(At) <> ';') do
    Inc(At);
  if not SameText(Tok(At), 'do') then
    Exit;
  var Region: TWithRegion;
  Region.First:= At + 1;
  Region.Last:= StatementEnd(At + 1);
  Region.Target:= Text(pIndex + 1, At - 1);
  Region.Tail:= if IsWord(At - 1) then Tok(At - 1) else '';
  FWiths.Add(Region);
end;


{ The index before the bracket that pClose closes. }
function TFontCodeUnit.SkipBack(pClose: Integer): Integer;
begin
  var Depth:= 0;
  Result:= pClose;
  while Result >= 0 do
  begin
    if MatchStr(Tok(Result), [')', ']']) then
      Inc(Depth)
    else if MatchStr(Tok(Result), ['(', '[']) then
      Dec(Depth);
    Dec(Result);
    if Depth = 0 then
      Exit;
  end;
end;

{ The first token of the designator that ends at pLast: `TLabel(Sender).Font.Name`, `Rows[I].Font`, `P^.Font`. }
function TFontCodeUnit.ChainStart(pLast: Integer): Integer;
begin
  Result:= pLast + 1;
  var At:= pLast;
  while At >= 0 do
  begin
    while MatchStr(Tok(At), [')', ']', '^']) do
    begin
      At:= if Tok(At) = '^' then At - 1 else SkipBack(At);
      Result:= At + 1;
    end;
    if IsWord(At) and not MatchText(Tok(At), STOP_WORDS) then
    begin
      Result:= At;
      Dec(At);
    end;
    if Tok(At) <> '.' then
      Exit;
    Dec(At);
  end;
end;

{ The target of the innermost `with` around a token, from region number pRegion outwards: a later region that holds the token lies inside the earlier one. A font has no font, so in
  `with FActiveFont do FFont.Size:= 7` FFont belongs to what is around the `with`. }
function TFontCodeUnit.WithComponent(pIndex, pRegion: Integer): string;
begin
  Result:= SELF_NAME;
  for var I:= pRegion downto 0 do
    if InRange(pIndex, FWiths[I].First, FWiths[I].Last) and not EndsText(WORD_FONT, FWiths[I].Tail) then
      Exit(FWiths[I].Target);
end;

{ The font of `with Label1.Font do` around a token; False when the innermost `with` is about something else. }
function TFontCodeUnit.FontOfWith(pIndex: Integer; out pProp, pComponent: string): Boolean;
begin
  var At:= FWiths.Count - 1;
  while (At >= 0) and not InRange(pIndex, FWiths[At].First, FWiths[At].Last) do
    Dec(At);
  Result:= (At >= 0) and EndsText(WORD_FONT, FWiths[At].Tail);
  if not Result then
    Exit;
  pProp:= FWiths[At].Tail;
  var Target:= FWiths[At].Target;
  pComponent:= if Target.EndsWith('.' + pProp) then Target.Substring(0, Target.Length - pProp.Length - 1) else WithComponent(pIndex, At - 1);
end;

{ The component a font property belongs to: the code before it, else the target of the `with` around it. }
function TFontCodeUnit.Owner(pFirst, pLast: Integer): string;
begin
  Result:= if pLast >= pFirst then Text(pFirst, pLast) else WithComponent(pFirst, FWiths.Count - 1);
end;

procedure TFontCodeUnit.SetValue(var pPlace: TFontCodePlace; pFirst: Integer; const pConstants: TFontConstants);
begin
  var Last:= pFirst;
  while (Last <= High(FTokens)) and (Tok(Last) <> ';') and not MatchText(Tok(Last), ['end', 'until', 'except', 'finally']) and
    not (SameText(Tok(Last), 'else') and not SameText(Tok(pFirst), 'if')) do
    Inc(Last);
  Dec(Last);
  pPlace.Text:= Text(pFirst, Last);
  pPlace.Kind:= fckComputed;
  if SameText(Tok(Last), WORD_NAME) and (Tok(Last - 1) = '.') and EndsText(WORD_FONT, Tok(Last - 2)) and
    (ChainStart(Last) = pFirst) then
  begin
    pPlace.Kind:= fckCopied;
    Exit;
  end;
  var Value:= '';
  var At:= pFirst;
  var Parts:= 0;
  var ConstSpans: TArray<TFontSpan>:= nil;
  var ConstPos:= 0;
  while At <= Last do
  begin
    Inc(Parts);
    var Part: string;
    if FTokens[At].Kind = ftkString then
    begin
      if not DecodeStringLiteral(Tok(At), Part) then
        Exit;
    end
    else
    begin
      var First:= At;
      while IsWord(At) and (Tok(At + 1) = '.') do
        Inc(At, DOT_STEP);
      if not (IsWord(At) and pConstants.Find(Self, LowerCase(Text(First, At - DOT_STEP)), Tok(At), Part, ConstSpans)) then
        Exit;
      ConstPos:= FTokens[At].Start;
    end;
    Value:= Value + Part;  // dl:ok concat-in-loop@53e5 -- 2026-12-24 FONTS27: a few short parts of one literal or expression
    Inc(At);
    if (At <= Last) and (Tok(At) <> '+') then
      Exit;
    Inc(At);
  end;
  if Value = '' then
    Exit;
  pPlace.Kind:= fckNamed;
  pPlace.Font:= Value;
  pPlace.Text:= '';
  pPlace.ConstPos:= ConstPos;
  if ConstPos = 0 then
    pPlace.Spans:= [SpanOf(pFirst, Last, '')]
  else if Parts = 1 then
    pPlace.Spans:= ConstSpans;
end;

{ pIndex is `:=`. }
function TFontCodeUnit.PlaceAt(pIndex: Integer; const pConstants: TFontConstants; out pPlace: TFontCodePlace): Boolean;
begin
  pPlace:= Default(TFontCodePlace);
  Result:= False;
  var Last:= pIndex - 1;
  if not IsWord(Last) or not (EndsText(WORD_NAME, Tok(Last)) or EndsText(WORD_FONT, Tok(Last)) or SameText(Tok(Last), WORD_HANDLE)) or
    MatchText(Tok(Last), SWITCH_WORDS) then
    Exit;
  { Font.Handle takes a Windows font: its name is never known here }
  var IsName:= MatchText(Tok(Last), [WORD_NAME, WORD_HANDLE]);
  var First:= ChainStart(Last);
  var Dotted:= First < Last;
  pPlace.Line:= FTokens[Last].Line;
  if IsName and (Tok(Last - 1) = '.') and EndsText(WORD_FONT, Tok(Last - 2)) then
  begin
    pPlace.Prop:= Tok(Last - 2);
    pPlace.Component:= Owner(First, Last - 4);  // dl:ok magic-literal@59e2 -- 2026-12-24 FONTS27: token distance: name, dot, Font, dot
  end
  else if EndsText(WORD_FONT_NAME, Tok(Last)) and Dotted then
  begin
    pPlace.Prop:= Tok(Last);
    pPlace.Component:= Owner(First, Last - DOT_STEP);
  end
  else if EndsText(WORD_FONT, Tok(Last)) and (Dotted or SameText(Tok(Last), WORD_FONT) and not FHidden.ContainsKey(LowerCase(WORD_FONT))) then
  begin
    pPlace.Prop:= Tok(Last);
    pPlace.Component:= Owner(First, Last - DOT_STEP);
    pPlace.Kind:= fckCopied;
    var Finish:= StatementEnd(pIndex + 1) - 1;
    pPlace.Text:= Text(pIndex + 1, Finish);
    { a new or an empty font object names no font }
    Exit(not MatchText(pPlace.Text, ['nil', 'True', 'False']) and not ContainsText(pPlace.Text, '.Create'));
  end
  else if not IsName or Dotted or not FontOfWith(Last, pPlace.Prop, pPlace.Component) then
    Exit;
  SetValue(pPlace, pIndex + 1, pConstants);
  Result:= True;
end;

{ `<any>.Font.Assign(<other>)`; pIndex is Assign. }
function TFontCodeUnit.AssignCallAt(pIndex: Integer; out pPlace: TFontCodePlace): Boolean;
begin
  pPlace:= Default(TFontCodePlace);
  Result:= SameText(Tok(pIndex), WORD_ASSIGN) and (Tok(pIndex - 1) = '.') and EndsText(WORD_FONT, Tok(pIndex - 2)) and
    (Tok(pIndex + 1) = '(');
  if not Result then
    Exit;
  var FontAt:= pIndex - DOT_STEP;
  pPlace.Kind:= fckCopied;
  pPlace.Line:= FTokens[pIndex].Line;
  pPlace.Prop:= Tok(FontAt);
  pPlace.Component:= Owner(ChainStart(FontAt), FontAt - DOT_STEP);
  var Close:= pIndex + 1;
  var Depth:= 0;
  while Close <= High(FTokens) do
  begin
    if Tok(Close) = '(' then
      Inc(Depth)
    else if Tok(Close) = ')' then
      Dec(Depth);
    if Depth = 0 then
      Break;
    Inc(Close);
  end;
  pPlace.Text:= Text(pIndex + DOT_STEP, Close - 1);
end;

function TFontCodeUnit.FontPlaces(const pConstants: TFontConstants): TArray<TFontCodePlace>;
begin
  Result:= nil;
  for var I:= 0 to High(FTokens) do
  begin
    var Place: TFontCodePlace;
    if (Tok(I) = ASSIGN_SIGN) and PlaceAt(I, pConstants, Place) or AssignCallAt(I, Place) then
      Result:= Result + [Place];
  end;
end;

{ A sum of numbers and constants from pIndex on; pIndex moves behind it. pOrigin names the constants. }
function TFontCodeUnit.SumAt(var pIndex: Integer; const pConstants: TFontConstants; pHops: Integer; var pOrigin: string; out pValue: Integer): Boolean;
begin
  Result:= ProductAt(pIndex, pConstants, pHops, pOrigin, pValue);
  while Result and MatchStr(Tok(pIndex), ['+', '-']) do
  begin
    var Sign:= if Tok(pIndex) = '-' then -1 else 1;
    Inc(pIndex);
    var Part: Integer;
    Result:= ProductAt(pIndex, pConstants, pHops, pOrigin, Part);
    pValue:= pValue + Sign * Part;
  end;
end;

function TFontCodeUnit.ProductAt(var pIndex: Integer; const pConstants: TFontConstants; pHops: Integer; var pOrigin: string; out pValue: Integer): Boolean;
begin
  Result:= FactorAt(pIndex, pConstants, pHops, pOrigin, pValue);
  while Result and MatchText(Tok(pIndex), ['*', 'div', 'mod']) do
  begin
    var Sign:= LowerCase(Tok(pIndex));
    Inc(pIndex);
    var Part: Integer;
    Result:= FactorAt(pIndex, pConstants, pHops, pOrigin, Part) and ((Part <> 0) or (Sign = '*'));
    if not Result then
      Exit;
    pValue:= if Sign = '*' then pValue * Part else if Sign = 'div' then pValue div Part else pValue mod Part;
  end;
end;

function TFontCodeUnit.FactorAt(var pIndex: Integer; const pConstants: TFontConstants; pHops: Integer; var pOrigin: string; out pValue: Integer): Boolean;
begin
  pValue:= 0;
  if MatchStr(Tok(pIndex), ['+', '-']) then
  begin
    var Sign:= if Tok(pIndex) = '-' then -1 else 1;
    Inc(pIndex);
    Result:= FactorAt(pIndex, pConstants, pHops, pOrigin, pValue);
    pValue:= Sign * pValue;
    Exit;
  end;
  if Tok(pIndex) = '(' then
  begin
    Inc(pIndex);
    Result:= SumAt(pIndex, pConstants, pHops, pOrigin, pValue) and (Tok(pIndex) = ')');
    Inc(pIndex);
    Exit;
  end;
  if not IsWord(pIndex) then
    Exit(False);
  if TryStrToInt(Tok(pIndex), pValue) then
  begin
    Inc(pIndex);
    Exit(Tok(pIndex) <> '.'); { 8.5 is no whole number }
  end;
  if SameText(Tok(pIndex), 'MulDiv') and (Tok(pIndex + 1) = '(') then
    Exit(MulDivAt(pIndex, pConstants, pHops, pOrigin, pValue));
  var First:= pIndex;
  while IsWord(pIndex) and (Tok(pIndex + 1) = '.') do
    Inc(pIndex, DOT_STEP);
  var Where: string;
  var Ask:= Default(TFontSizeAsk);
  var Name:= Tok(pIndex);
  if Assigned(FStored) and IsFontSize(pIndex, Ask.Prop, Ask.Component) then
  begin
    Ask.IsHeight:= SameText(Name, WORD_HEIGHT);
    Ask.Target:= FTarget;
    Name:= Ask.Component + '.' + Ask.Prop + '.' + Name;
    Result:= FStored(Ask, pValue, Where);
  end
  else
    Result:= IsWord(pIndex) and pConstants.FindNumber(Self, LowerCase(Text(First, pIndex - DOT_STEP)), Name, pHops, pValue, Where);
  if Result then
    pOrigin:= pOrigin + (if pOrigin = '' then '' else ', ') + Format('%s = %d (%s)', [Name, pValue, Where]);
  Inc(pIndex);
end;

{ `MulDiv(A, B, C)`; pIndex is its name. }
function TFontCodeUnit.MulDivAt(var pIndex: Integer; const pConstants: TFontConstants; pHops: Integer; var pOrigin: string; out pValue: Integer): Boolean;
begin
  Inc(pIndex, DOT_STEP);
  var Times, Per: Integer;
  Result:= SumAt(pIndex, pConstants, pHops, pOrigin, pValue) and (Tok(pIndex) = ',');
  Inc(pIndex);
  Result:= Result and SumAt(pIndex, pConstants, pHops, pOrigin, Times) and (Tok(pIndex) = ',');
  Inc(pIndex);
  Result:= Result and SumAt(pIndex, pConstants, pHops, pOrigin, Per) and (Tok(pIndex) = ')') and (Per <> 0);
  Inc(pIndex);
  if Result then
    pValue:= MulDiv(pValue, Times, Per);
end;

{ The number that every declaration of a constant gives; one that has another value, or none, makes it unknown. }
function TFontCodeUnit.DeclaredNumber(const pItem: TConstant; const pConstants: TFontConstants; pHops: Integer; out pValue: Integer; out pLine: Integer): Boolean;
begin
  Result:= False;
  pValue:= 0;
  pLine:= 0;
  for var Start in pItem.ValueStarts do
  begin
    var At:= Start;
    var Number: Integer;
    var Origin:= '';
    if not SumAt(At, pConstants, pHops, Origin, Number) or (Tok(At) <> ';') or Result and (Number <> pValue) then
      Exit(False);
    if not Result then
      pLine:= FTokens[Start].Line;
    pValue:= Number;
    Result:= True;
  end;
end;

{ pLast is the last word of `Label1.Font.Size`, or `Size` alone inside `with Label1.Font do`. }
function TFontCodeUnit.IsFontSize(pLast: Integer; out pProp, pComponent: string): Boolean;
begin
  if not MatchText(Tok(pLast), [WORD_SIZE, WORD_HEIGHT]) then
    Exit(False);
  var First:= ChainStart(pLast);
  if (Tok(pLast - 1) <> '.') or not EndsText(WORD_FONT, Tok(pLast - DOT_STEP)) then
    Exit((First = pLast) and FontOfWith(pLast, pProp, pComponent));
  pProp:= Tok(pLast - DOT_STEP);
  pComponent:= Owner(First, pLast - DOT_STEP - DOT_STEP);
  Result:= True;
end;

{ pIndex is `:=`: `Label1.Font.Size:= 7`, and `Size:= SMALL - 1` inside `with Label1.Font do`. }
function TFontCodeUnit.SizeAt(pIndex: Integer; const pConstants: TFontConstants; out pPlace: TFontSizePlace): Boolean;
begin
  pPlace:= Default(TFontSizePlace);
  var Last:= pIndex - 1;
  Result:= IsFontSize(Last, pPlace.Prop, pPlace.Component);
  if not Result then
    Exit;
  pPlace.IsHeight:= SameText(Tok(Last), WORD_HEIGHT);
  pPlace.Line:= FTokens[Last].Line;
  FTarget:= pPlace.Component;
  var At:= pIndex + 1;
  pPlace.Known:= SumAt(At, pConstants, 0, pPlace.Origin, pPlace.Value) and MatchText(Tok(At), END_WORDS);
  if not pPlace.Known then
    pPlace.Value:= 0;
  if not pPlace.Known or (pPlace.Origin = '') then
    pPlace.Origin:= ''
  else if At > pIndex + DOT_STEP then { more than the one name }
    pPlace.Origin:= Text(pIndex + 1, At - 1) + ', with ' + pPlace.Origin;
end;

function TFontCodeUnit.SizePlaces(const pConstants: TFontConstants; const pStored: TStoredFontSize): TArray<TFontSizePlace>;
begin
  Result:= nil;
  { pStored may call SizePlaces itself }
  var Outer: TStoredFontSize:= FStored;
  var OuterTarget:= FTarget;
  FStored:= pStored;
  try
    for var I:= 0 to High(FTokens) do
    begin
      var Place: TFontSizePlace;
      if (Tok(I) = ASSIGN_SIGN) and SizeAt(I, pConstants, Place) then
        Result:= Result + [Place];
    end;
  finally
    FStored:= Outer;
    FTarget:= OuterTarget;
  end;
end;

{ The index of the comma or bracket that ends the first argument; pOpen is the opening bracket. }
function TFontCodeUnit.ArgumentEnd(pOpen: Integer): Integer;
begin
  Result:= pOpen + 1;
  var Depth:= 0;
  while (Result <= High(FTokens)) and (Tok(Result) <> ';') do
  begin
    if MatchStr(Tok(Result), ['(', '[']) then
      Inc(Depth)
    else if (Depth = 0) and MatchStr(Tok(Result), [')', ',']) then
      Exit
    else if MatchStr(Tok(Result), [')', ']']) then
      Dec(Depth);
    Inc(Result);
  end;
end;

{ A literal or a string constant at pIndex; pIndex moves to its last token. }
function TFontCodeUnit.PartAt(var pIndex: Integer; const pConstants: TFontConstants; out pValue: string): Boolean;
begin
  if (pIndex <= High(FTokens)) and (FTokens[pIndex].Kind = ftkString) then
    Exit(DecodeStringLiteral(Tok(pIndex), pValue));
  pValue:= '';
  var First:= pIndex;
  while IsWord(pIndex) and (Tok(pIndex + 1) = '.') do
    Inc(pIndex, DOT_STEP);
  Result:= IsWord(pIndex) and pConstants.Find(Self, LowerCase(Text(First, pIndex - DOT_STEP)), Tok(pIndex), pValue);
end;

{ pIndex is a word before an opening bracket: `Fonts.IndexOf(` or `<..Font..Exists..>(`. }
function TFontCodeUnit.IsFontCheck(pIndex: Integer): Boolean;
begin
  if SameText(Tok(pIndex), WORD_INDEX_OF) then
    Exit((Tok(pIndex - 1) = '.') and SameText(Tok(pIndex - DOT_STEP), WORD_FONTS));
  Result:= False;
  if ContainsText(Tok(pIndex), WORD_FONT) and not MatchText(Tok(pIndex - 1), ROUTINE_WORDS) then
    for var Word in CHECK_WORDS do
      Result:= Result or ContainsText(Tok(pIndex), Word);
end;

function TFontCodeUnit.CheckedFonts(const pConstants: TFontConstants): TArray<string>;
begin
  Result:= nil;
  for var I:= 0 to High(FTokens) - 1 do
  begin
    if not IsWord(I) or (Tok(I + 1) <> '(') or not IsFontCheck(I) then
      Continue;
    var Finish:= ArgumentEnd(I + 1);
    var Last:= Finish - 1; { of the argument }
    if SameText(Tok(Last), WORD_NAME) and (Tok(Last - 1) = '.') and EndsText(WORD_FONT, Tok(Last - DOT_STEP)) then
    begin
      Result:= Result + [CHECKS_OWN_FONT];
      Continue;
    end;
    var At: Integer:= I + 2;
    var Value: string;
    if PartAt(At, pConstants, Value) and (At = Finish - 1) then
      Result:= Result + [Value];
  end;
end;

function TFontCodeUnit.FontLoads(const pConstants: TFontConstants): TArray<TFontLoad>;
begin
  Result:= nil;
  for var I:= 0 to High(FTokens) - 1 do
  begin
    if not IsWord(I) or (Tok(I + 1) <> '(') or not MatchText(Tok(I), LOAD_ROUTINES) or MatchText(Tok(I - 1), ROUTINE_WORDS) then
      Continue;
    var Finish:= ArgumentEnd(I + 1);
    var Load:= Default(TFontLoad);
    Load.Routine:= Tok(I);
    Load.Line:= FTokens[I].Line;
    Load.Argument:= Text(I + 2, Finish - 1);
    var At: Integer:= I + 2;
    while At < Finish do
    begin
      var Value: string;
      if PartAt(At, pConstants, Value) and MatchText(ExtractFileExt(Value), FONT_FILE_EXTENSIONS) then
        Load.FileName:= Value;
      Inc(At);
    end;
    Result:= Result + [Load];
  end;
end;

{ ---------- constants ---------- }

constructor TFontConstants.Create(const pUnits: TObjectList<TFontCodeUnit>);
begin
  inherited Create;
  FUnits:= pUnits;
  FUnknown:= TDictionary<string, Boolean>.Create;
end;

destructor TFontConstants.Destroy;
begin
  FUnknown.Free;
  inherited;
end;

function TFontConstants.TakeUnknown: TArray<string>;
begin
  Result:= FUnknown.Keys.ToArray;
  FUnknown.Clear;
end;

function TFontConstants.FindNumber(const pFrom: TFontCodeUnit; const pQualifier, pName: string; pHops: Integer; out pValue: Integer; out pWhere: string): Boolean;
begin
  pValue:= 0;
  pWhere:= '';
  Result:= False;
  var Name:= LowerCase(pName);
  { a name the file assigns to is a variable there, an inline one too }
  if (pHops >= MAX_HOPS) or (pQualifier = '') and
    (pFrom.FHidden.ContainsKey(Name) or pFrom.FProperties.ContainsKey(Name) or pFrom.FAssigned.ContainsKey(Name)) then
    Exit;
  var Seen:= False;
  for var Other in FUnits do
  begin
    var OtherName:= LowerCase(ChangeFileExt(ExtractFileName(Other.Path), ''));
    var Own:= (Other = pFrom) and ((pQualifier = '') or (OtherName = pQualifier));
    var Found: TFontCodeUnit.TConstant;
    if (pQualifier = '') and not Own and pFrom.FConstants.ContainsKey(Name) then
      Continue; { the file's own constant is the nearest }
    var Reached:= Own or (if pQualifier <> '' then OtherName = pQualifier else pFrom.UsesUnit(OtherName) or SameText(ExtractFileExt(Other.Path), '.inc'));
    if not Reached or not Other.FConstants.TryGetValue(Name, Found) then
      Continue;
    Seen:= True;
    var Number: Integer;
    var Line: Integer;
    { a typed constant that some file assigns to is a variable }
    if Found.Typed and Other.FAssigned.ContainsKey(Name) or
      not Other.DeclaredNumber(Found, Self, pHops + 1, Number, Line) or Result and (Number <> pValue) then
      Exit(False);
    if not Result then
      pWhere:= Format('%s, line %d', [ExtractFileName(Other.Path), Line]);
    pValue:= Number;
    Result:= True;
  end;
  if not Seen then
    FUnknown.AddOrSetValue(Name, True);
end;

function TFontConstants.Find(const pFrom: TFontCodeUnit; const pQualifier, pName: string; out pValue: string): Boolean;
begin
  var Spans: TArray<TFontSpan>;
  Result:= Find(pFrom, pQualifier, pName, pValue, Spans);
end;

function TFontConstants.UsesOf(const pDecl: TFontSpan): TArray<TFontSpan>;
begin
  Result:= nil;
  var DeclUnit:= ChangeFileExt(ExtractFileName(pDecl.Path), '');
  var InInclude:= SameText(ExtractFileExt(pDecl.Path), '.inc');
  for var CodeUnit in FUnits do
  begin
    if not (SameText(CodeUnit.Path, pDecl.Path) or InInclude or CodeUnit.UsesUnit(DeclUnit)) then
      Continue;
    var Own: TFontCodeUnit.TConstant;
    var HasOwn:= CodeUnit.FConstants.TryGetValue(LowerCase(pDecl.ConstName), Own);
    for var I:= 0 to High(CodeUnit.FTokens) do
    begin
      if not CodeUnit.IsWord(I) or not SameText(CodeUnit.Tok(I), pDecl.ConstName) then
        Continue;
      { the word after a dot is a member of something else, unless the unit name stands before it }
      if (CodeUnit.Tok(I - 1) = '.') and not EndsText('.' + CodeUnit.Tok(I - DOT_STEP), '.' + DeclUnit) then
        Continue;
      if HasOwn and (TArray.IndexOf<Integer>(Own.NameStarts, CodeUnit.FTokens[I].Start) >= 0) then
        Continue;
      Result:= Result + [CodeUnit.SpanOf(I, I, pDecl.ConstName)];
    end;
  end;
end;

function TFontConstants.Find(const pFrom: TFontCodeUnit; const pQualifier, pName: string; out pValue: string; out pSpans: TArray<TFontSpan>): Boolean;
begin
  pSpans:= nil;
  pValue:= '';
  Result:= False;
  var Name:= LowerCase(pName);
  if (pQualifier = '') and pFrom.FHidden.ContainsKey(Name) then
    Exit;
  var Found: TFontCodeUnit.TConstant;
  if (pQualifier = '') and pFrom.FConstants.TryGetValue(Name, Found) then
  begin
    pValue:= Found.Value;
    pSpans:= Found.Spans;
    Exit(Found.Known and not (Found.Typed and pFrom.FAssigned.ContainsKey(Name)));
  end;
  for var Other in FUnits do
  begin
    var OtherName:= LowerCase(ChangeFileExt(ExtractFileName(Other.Path), ''));
    var Reached:= if pQualifier <> '' then OtherName = pQualifier else
      pFrom.FUses.ContainsKey(OtherName) or SameText(ExtractFileExt(Other.Path), '.inc');
    if not Reached or not Other.FConstants.TryGetValue(Name, Found) then
      Continue;
    if not Found.Known or Result and (Found.Value <> pValue) or  // dl:ok boolean-expression-complexity@c146 -- 2026-12-24 FONTS27: the two reasons why a constant is no answer, side by side
      Found.Typed and (pFrom.FAssigned.ContainsKey(Name) or Other.FAssigned.ContainsKey(Name)) then
      Exit(False);
    pValue:= Found.Value;
    pSpans:= pSpans + Found.Spans;
    Result:= True;
  end;
end;

end.
