unit DRagLint.Core.DelphiName;

/// <summary>2.11: the one check of a name of the source, and regular expressions that know those names.</summary>
/// <remarks>What a name may contain was measured with the compiler (Delphi 13, dcc64), one name for each character: every character of the
/// Unicode base plane from $80 up is taken, the ideographic space U+3000 is not, and the ten full-width digits cannot be the first one. A
/// character outside the base plane (two surrogates) is an illegal character.</remarks>

interface

uses
  System.RegularExpressions;

/// <summary>Whether a text is a name that Delphi takes: letters of every alphabet, no reserved word unless "&amp;" stands before it.</summary>
/// <param name="AName">The text, without blanks around it.</param>
/// <param name="AAllowDots">True: a dotted name (Unit.Name) is one too; each part must be a name.</param>
/// <returns>True when DelphiNameFault has no reason against it.</returns>
/// <remarks>Thread-safe. IsValidIdent of the RTL refuses names the compiler takes (a currency sign, a combining mark) and takes reserved words.</remarks>
function IsDelphiName(const AName: string; AAllowDots: Boolean = False): Boolean;

/// <summary>Whether a text has the form of a name: as IsDelphiName, but a reserved word is one too.</summary>
/// <param name="AName">The text, without blanks around it and without "&amp;".</param>
/// <param name="AAllowDots">See IsDelphiName.</param>
/// <returns>True for `Type`, which a form file and a table can have as a name.</returns>
/// <remarks>Thread-safe. Use it for names that do not stand in Delphi code, or that come without their "&amp;".</remarks>
function HasNameForm(const AName: string; AAllowDots: Boolean = False): Boolean;

/// <summary>Why a text is no name.</summary>
/// <param name="AName">The text.</param>
/// <param name="AAllowDots">See IsDelphiName.</param>
/// <returns>Empty for a name; else one short reason, such as `"a b" is not a name: a blank at position 2`.</returns>
/// <remarks>Thread-safe. A hard space and a byte order mark are refused although the compiler takes them: nobody can see them.</remarks>
function DelphiNameFault(const AName: string; AAllowDots: Boolean = False): string;

/// <summary>Whether a word is reserved by the language: it is a name only with "&amp;" before it.</summary>
/// <param name="AName">The word, in any case.</param>
/// <returns>False for directives such as `read` or `message`: those are names too.</returns>
/// <remarks>Thread-safe.</remarks>
function IsReservedDelphiWord(const AName: string): Boolean;

/// <summary>A name without the "&amp;" that marks a reserved word used as a name: `&amp;Type` and `Type` are one name.</summary>
/// <param name="AName">The name.</param>
/// <returns>The name as the index has it.</returns>
/// <remarks>Thread-safe.</remarks>
function WithoutNameEscape(const AName: string): string;
/// <summary>The types of a heritage list, trimmed; a comma between type arguments does not part two of them.</summary>
/// <param name="AHeritage">`TBase, IFoo&lt;Integer, string&gt;`</param>
/// <returns>An empty array for an empty list.</returns>
function HeritageTypes(const AHeritage: string): TArray<string>;

/// <summary>A source text with blanks for its comments, compiler directives and string literals.</summary>
/// <param name="AText">The text.</param>
/// <returns>A text of the same length with the same line breaks, so that every other character keeps its place.</returns>
/// <remarks>A `'''` literal over several lines is not known as one; its lines count as code.</remarks>
function BlankedCode(const AText: string): string;

/// <summary>Whether two entries of a uses clause can name one unit of the library: `Controls` and `Vcl.Controls`.</summary>
/// <param name="AOne">One entry.</param>
/// <param name="AOther">The other one.</param>
/// <returns>True for equal names, and when one name is the last part of the other: the project adds the unit scope.</returns>
/// <remarks>Do not ask it about units of the project, where `Forms` and `My.Forms` are two units.</remarks>
function SameLibraryUnit(const AOne, AOther: string): Boolean;

type
  /// <summary>TRegEx for text of the source: \w, \b, A-Za-z_ and A-Za-z0-9_ know the letters of every alphabet.</summary>
  /// <remarks>A text in plain ASCII is searched with the pattern as it is written, so nothing changes there, the speed included; any other
  /// text with a pattern that knows the letters of every alphabet. Thread-safe like TRegEx: use one instance in one thread. The class
  /// functions keep their compiled patterns for the next call and may be called from any thread.</remarks>
  TNameRegEx = record
  strict private
    FPattern: string;
    FOptions: TRegExOptions;
    FByKind: array[0..3] of TRegEx; { by TNameText, made at the first one }
    FMade: array[0..3] of Boolean;
    FAsked: Integer; { searches answered with the kept patterns of the class functions }
    function Compiled(AKind: Integer): TRegEx;
    function AsksKept: Boolean;
    function ForText(const AText: string): TRegEx;
    class function PatternFor(const AText, APattern: string; AOptions: TRegExOptions): string; static;
  public
    /// <summary>A pattern for many texts; it is compiled at the first one.</summary>
    /// <param name="APattern">The pattern.</param>
    /// <param name="AOptions">As for TRegEx.</param>
    constructor Create(const APattern: string; AOptions: TRegExOptions = []);
    /// <summary>TRegEx.IsMatch with the pattern of this instance.</summary>
    /// <param name="AText">The text.</param>
    /// <returns>Whether the pattern is found.</returns>
    function IsMatch(const AText: string): Boolean; overload;
    /// <summary>TRegEx.Match with the pattern of this instance.</summary>
    /// <param name="AText">The text.</param>
    /// <returns>The first match.</returns>
    function Match(const AText: string): TMatch; overload;
    /// <summary>TRegEx.Match from a position, with the pattern of this instance.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="AStart">1-based position to start at.</param>
    /// <returns>The first match from there.</returns>
    function Match(const AText: string; AStart: Integer): TMatch; overload;
    /// <summary>TRegEx.Matches with the pattern of this instance.</summary>
    /// <param name="AText">The text.</param>
    /// <returns>All matches.</returns>
    function Matches(const AText: string): TMatchCollection; overload;
    /// <summary>TRegEx.Matches from a position, with the pattern of this instance.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="AStart">Position to start at, as TRegEx takes it.</param>
    /// <returns>All matches from there.</returns>
    function Matches(const AText: string; AStart: Integer): TMatchCollection; overload;
    /// <summary>TRegEx.Replace with the pattern of this instance.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="AReplacement">The new text of a match.</param>
    /// <returns>The changed text.</returns>
    function Replace(const AText, AReplacement: string): string; overload;
    /// <summary>TRegEx.Replace of the first matches, with the pattern of this instance.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="AReplacement">The new text of a match.</param>
    /// <param name="ACount">How many matches are replaced.</param>
    /// <returns>The changed text.</returns>
    function Replace(const AText, AReplacement: string; ACount: Integer): string; overload;
    /// <summary>TRegEx.Split with the pattern of this instance.</summary>
    /// <param name="AText">The text.</param>
    /// <returns>The parts between the matches.</returns>
    function Split(const AText: string): TArray<string>; overload;
    /// <summary>TRegEx.IsMatch for text of the source.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="APattern">The pattern.</param>
    /// <param name="AOptions">As for TRegEx.</param>
    /// <returns>Whether the pattern is found.</returns>
    class function IsMatch(const AText, APattern: string; AOptions: TRegExOptions = []): Boolean; overload; static;
    /// <summary>TRegEx.Match for text of the source.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="APattern">The pattern.</param>
    /// <param name="AOptions">As for TRegEx.</param>
    /// <returns>The first match.</returns>
    class function Match(const AText, APattern: string; AOptions: TRegExOptions = []): TMatch; overload; static;
    /// <summary>TRegEx.Matches for text of the source.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="APattern">The pattern.</param>
    /// <param name="AOptions">As for TRegEx.</param>
    /// <returns>All matches.</returns>
    class function Matches(const AText, APattern: string; AOptions: TRegExOptions = []): TMatchCollection; overload; static;
    /// <summary>TRegEx.Replace for text of the source.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="APattern">The pattern.</param>
    /// <param name="AReplacement">The new text of a match.</param>
    /// <param name="AOptions">As for TRegEx.</param>
    /// <returns>The changed text.</returns>
    class function Replace(const AText, APattern, AReplacement: string; AOptions: TRegExOptions = []): string; overload; static;
    /// <summary>TRegEx.Replace for text of the source, with a routine that makes the new text.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="APattern">The pattern.</param>
    /// <param name="AEvaluator">Gives the new text of a match.</param>
    /// <param name="AOptions">As for TRegEx.</param>
    /// <returns>The changed text.</returns>
    class function Replace(const AText, APattern: string; AEvaluator: TMatchEvaluator; AOptions: TRegExOptions = []): string; overload; static;
    /// <summary>TRegEx.Split for text of the source.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="APattern">The pattern.</param>
    /// <param name="AOptions">As for TRegEx.</param>
    /// <returns>The parts between the matches.</returns>
    class function Split(const AText, APattern: string; AOptions: TRegExOptions = []): TArray<string>; overload; static;
    /// <summary>TRegEx.Escape.</summary>
    /// <param name="AText">The text to be found as it is.</param>
    /// <returns>The pattern for it.</returns>
    class function Escape(const AText: string): string; static;
  end;

/// <summary>How many patterns the class functions of TNameRegEx have compiled so far.</summary>
/// <returns>A count that only grows: equal before and after a call that found its pattern kept.</returns>
/// <remarks>For tests and measurements. Safe from any thread.</remarks>
function KeptPatternsCompiled: Integer;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  System.Math,
  System.StrUtils,
  System.Character,
  DRagLint.Core.Encoding;

const
  NAME_ESCAPE = '&';
  MAX_ASCII   = #127; { not #$80: such a constant is an ANSI character, the euro sign U+20AC }

function IsReservedDelphiWord(const AName: string): Boolean;
const
  RESERVED: array[0..63] of string = (
    'and','array','as','asm','begin','case','class','const','constructor','destructor',
    'dispinterface','div','do','downto','else','end','except','exports','file','finalization',
    'finally','for','function','goto','if','implementation','in','inherited','initialization',
    'inline','interface','is','label','library','mod','nil','not','object','of','or',
    'packed','procedure','program','property','raise','record','repeat','resourcestring',
    'set','shl','shr','string','then','threadvar','to','try','type','unit','until','uses',
    'var','while','with','xor');
begin
  Result:= MatchText(AName, RESERVED);
end;

function BlankedCode(const AText: string): string;
begin
  Result:= AText;
  for var Hit: TMatch in TRegEx.Matches(AText, '\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\r\n]*|''[^''\r\n]*''') do
    for var I: Integer:= Hit.Index to Hit.Index + Hit.Length - 1 do
      if not CharInSet(Result[I], [#10, #13]) then Result[I]:= ' ';
end;

function SameLibraryUnit(const AOne, AOther: string): Boolean;
begin
  Result:= SameText(AOne, AOther) or (not AOne.Contains('.') and EndsText('.' + AOne, AOther)) or (not AOther.Contains('.') and EndsText('.' + AOther, AOne));
end;

function HeritageTypes(const AHeritage: string): TArray<string>;
begin
  Result:= nil;
  var Depth: Integer:= 0;
  var From: Integer:= 1;
  for var I: Integer:= 1 to Length(AHeritage) + 1 do
  begin
    var Ends: Boolean:= I > Length(AHeritage);
    if not Ends then
    begin
      if AHeritage[I] = '<' then Inc(Depth);
      if AHeritage[I] = '>' then Dec(Depth);
      Ends:= (AHeritage[I] = ',') and (Depth <= 0);
    end;
    if not Ends then Continue;
    var Part: string:= Trim(Copy(AHeritage, From, I - From));
    if Part <> '' then Result:= Result + [Part];
    From:= I + 1;
  end;
end;

function WithoutNameEscape(const AName: string): string;
begin
  Result:= if AName.StartsWith(NAME_ESCAPE) then AName.Substring(1) else AName;
end;

{ Empty for a character that can stand at this place of a name. }
function CharFault(AChar: Char; AFirst: Boolean): string;
const
  IDEOGRAPHIC_SPACE = #$3000;
  HARD_SPACE        = #$00A0;
  BYTE_ORDER_MARK   = #$FEFF;
begin
  Result:= '';
  if CharInSet(AChar, [' ', #9, #10, #13]) or (AChar = IDEOGRAPHIC_SPACE) then Exit('a blank');
  if (AChar = HARD_SPACE) or (AChar = BYTE_ORDER_MARK) then Exit('a character that cannot be seen');
  if AChar.IsSurrogate then Exit('a character the compiler refuses');
  if AFirst and (CharInSet(AChar, ['0'..'9']) or ((AChar >= #$FF10) and (AChar <= #$FF19))) then Exit('a digit');
  if (AChar <= MAX_ASCII) and not IsNameChar(AChar) then Exit(Format('"%s"', [AChar]));
end;

function PartFault(const APart: string): string;
begin
  var Name: string:= WithoutNameEscape(APart);
  if Name = '' then Exit('it is empty');
  for var I: Integer:= 1 to Length(Name) do
  begin
    var Fault: string:= CharFault(Name[I], I = 1);
    if Fault <> '' then Exit(Format('%s at position %d', [Fault, I + Length(APart) - Length(Name)]));
  end;
  Result:= if (Name = APart) and IsReservedDelphiWord(Name) then 'a reserved word; "&" before it makes it one' else '';
end;

function DelphiNameFault(const AName: string; AAllowDots: Boolean): string;
begin
  var Parts: TArray<string>:= [AName];
  if AAllowDots and (AName <> '') then Parts:= AName.Split(['.']);
  for var Part: string in Parts do
  begin
    var Fault: string:= PartFault(Part);
    if Fault <> '' then Exit(Format('"%s" is not a name: %s', [Part, Fault]));
  end;
  Result:= '';
end;

function IsDelphiName(const AName: string; AAllowDots: Boolean): Boolean;
begin
  Result:= DelphiNameFault(AName, AAllowDots) = '';
end;

function HasNameForm(const AName: string; AAllowDots: Boolean): Boolean;
begin
  Result:= False;
  var Parts: TArray<string>:= [AName];
  if AAllowDots and (AName <> '') then Parts:= AName.Split(['.']);
  for var Part: string in Parts do
    if PartFault(NAME_ESCAPE + Part) <> '' then Exit;
  Result:= True;
end;

type
  { What a text needs: the pattern as it is written; PCRE's own knowledge of letters, which is exact for it and faster; the exact pattern;
    no search at all, because the masked text does not have the pattern. }
  TNameText = (ntPlain, ntLetters, ntExact, ntNever);

const
  LETTER_MASK = '_'; { counts to a word, and stands in no class of letters }
  SIGN_MASK   = #1;  { counts to nothing }
  NEVER_FOUND = '\A(?!)';

{ Whether every character is in ASCII; four characters at a time, for it runs before every search. }
function IsPlainText(const AText: string): Boolean;
const
  STEP      = SizeOf(UInt64) div SizeOf(Char);
  WIDE_BITS = UInt64($FF80FF80FF80FF80); { the bits an ASCII character does not have }
begin
  var Block: PUInt64:= PUInt64(PChar(AText));
  for var I: Integer:= 1 to Length(AText) div STEP do
  begin
    if Block^ and WIDE_BITS <> 0 then Exit(False);
    Inc(Block);
  end;
  for var I: Integer:= Length(AText) - Length(AText) mod STEP + 1 to Length(AText) do
    if AText[I] > MAX_ASCII then Exit(False);
  Result:= True;
end;
{ PCRE counts letters and digits of every alphabet to a word, but no sign (a currency sign, a combining mark), which the compiler takes in a
  name. A sign that touches no name (a bullet or a copyright sign in a comment) makes no difference.
  AMasked: the text with an ASCII character for each other one. A pattern that is not found in it as it is written is not in the text. }
function KindOfText(const AText: string; out AMasked: string): TNameText;

  function InWord(AIndex: Integer): Boolean;
  begin
    Result:= InRange(AIndex, 1, Length(AText)) and IsNameChar(AText[AIndex]);
  end;

begin
  Result := ntPlain;
  AMasked:= AText;
  for var I: Integer:= 1 to Length(AText) do
    if AText[I] > MAX_ASCII then
    begin
      if Result = ntPlain then Result:= ntLetters;
      if AText[I].IsLetterOrDigit then AMasked[I]:= LETTER_MASK
      else if not InWord(I - 1) and not InWord(I + 1) then AMasked[I]:= if AText[I].IsWhiteSpace then ' ' else SIGN_MASK
      else
      begin
        AMasked[I]:= LETTER_MASK;
        Result    := ntExact;
      end;
    end;
end;

{ The pattern for a text with letters outside ASCII and no sign in a name. }
function LetterPattern(const APattern: string): string;
begin
  Result:= '(*UCP)' + APattern.Replace('A-Za-z0-9_', '\w').Replace('A-Za-z_', '\p{L}_').Replace('a-zA-Z_', '\p{L}_');
end;

{ The pattern for a kind of text. }
function PatternOf(AKind: TNameText; const APattern: string): string;
begin
  case AKind of
    ntLetters: Result:= LetterPattern(APattern);
    ntExact  : Result:= NamePattern(APattern);
    ntNever  : Result:= NEVER_FOUND;
  else
    Result:= APattern;
  end;
end;

{ Whether the masked text can stand for the text: the pattern has no letter outside ASCII and does not ask for the mask itself. A code
  such as [^\x20-\x7E] asks for the very characters that the mask takes away. }
function CanSearchMasked(const APattern: string): Boolean;
begin
  Result:= IsPlainText(APattern) and not APattern.Contains('^_') and not APattern.Contains('\p') and not APattern.Contains('\P')
    and not APattern.Contains('\x');
end;
type
  { One compiled pattern. Busy while a search runs with it: a second search with the same pattern (another thread, or the evaluator of a
    replacement) then compiles its own. }
  TKeptPattern = class
    Options: TRegExOptions;
    RegEx  : TRegEx;
    Made   : Boolean;
    Busy   : Boolean;
    Next   : TKeptPattern; { the same pattern with other options }
    destructor Destroy; override;
  end;

  { The compiled patterns of the class functions. The rules ask with a constant pattern, file after file and line after line, and compiling
    it took longer than the search. }
  TKeptPatterns = class
  strict private
    FLock     : TCriticalSection;
    FByPattern: TObjectDictionary<string, TKeptPattern>;
    FBusy     : Integer;
    function KeptFor(const APattern: string; AOptions: TRegExOptions): TKeptPattern;
  public
    Compiled: Integer;
    constructor Create;
    destructor Destroy; override;
    { The kept pattern, busy until GiveBack; nil when it is busy already. }
    function Take(const APattern: string; AOptions: TRegExOptions): TKeptPattern;
    { AKeep = False: the caller goes on with the compiled pattern, the next one compiles again. }
    procedure GiveBack(AKept: TKeptPattern; const AText: string; AKeep: Boolean);
  end;

const
  MOST_KEPT   = 2048; { patterns with a name of the source in them would grow without end }
  LARGE_TEXT  = 1024; { characters: a text over it is not held until the next search }
  OWN_PATTERN = 16;   { after so many searches an instance has a compiled pattern of its own and saves the lookup }

var
  GKept: TKeptPatterns;

destructor TKeptPattern.Destroy;
begin
  Next.Free;
  inherited;
end;

constructor TKeptPatterns.Create;
begin
  inherited Create;
  FLock     := TCriticalSection.Create;
  FByPattern:= TObjectDictionary<string, TKeptPattern>.Create([doOwnsValues]);
end;

destructor TKeptPatterns.Destroy;
begin
  FByPattern.Free;
  FLock.Free;
  inherited;
end;

{ The entry of the pattern, made when there is none. Under FLock. }
function TKeptPatterns.KeptFor(const APattern: string; AOptions: TRegExOptions): TKeptPattern;
begin
  var First: TKeptPattern:= nil;
  if FByPattern.TryGetValue(APattern, First) then
  begin
    Result:= First;
    while (Result <> nil) and (Result.Options <> AOptions) do Result:= Result.Next;
    if Result <> nil then Exit;
  end
  else if (FByPattern.Count >= MOST_KEPT) and (FBusy = 0) then FByPattern.Clear;
  Result:= TKeptPattern.Create;
  Result.Options:= AOptions;
  if First = nil then FByPattern.Add(APattern, Result)
  else
  begin
    Result.Next:= First.Next;
    First.Next := Result;
  end;
end;

function TKeptPatterns.Take(const APattern: string; AOptions: TRegExOptions): TKeptPattern;
begin
  FLock.Enter;
  try
    Result:= KeptFor(APattern, AOptions);
    if Result.Busy then Exit(nil);
    Result.Busy:= True;
    Inc(FBusy);
  finally
    FLock.Leave;
  end;
  if Result.Made then Exit;
  try
    AtomicIncrement(Compiled);
    Result.RegEx:= TRegEx.Create(APattern, AOptions);
    Result.Made := True;
  except
    GiveBack(Result, '', False); { roCompiled raises here for a pattern that is no pattern }
    raise;
  end;
end;

procedure TKeptPatterns.GiveBack(AKept: TKeptPattern; const AText: string; AKeep: Boolean);
begin
  if not AKeep then
  begin
    AKept.RegEx:= Default(TRegEx);
    AKept.Made := False;
  end
  else if Length(AText) > LARGE_TEXT then AKept.RegEx.Matches('');
  FLock.Enter;
  try
    AKept.Busy:= False;
    Dec(FBusy);
  finally
    FLock.Leave;
  end;
end;

function KeptPatternsCompiled: Integer;
begin
  Result:= GKept.Compiled;
end;

{ nil when the pattern is busy, and while the program ends. }
function TakeKept(const APattern: string; AOptions: TRegExOptions): TKeptPattern;
begin
  Result:= nil;
  if GKept <> nil then Result:= GKept.Take(APattern, AOptions);
end;

{ The four searches with the kept pattern, or with one of their own when that is busy or the program ends. }
function KeptIsMatch(const AText, APattern: string; AOptions: TRegExOptions): Boolean;
begin
  var Kept: TKeptPattern:= TakeKept(APattern, AOptions);
  if Kept = nil then Exit(TRegEx.IsMatch(AText, APattern, AOptions));
  var Ok: Boolean:= False;
  try
    Result:= Kept.RegEx.IsMatch(AText);
    Ok:= True;
  finally
    GKept.GiveBack(Kept, AText, Ok);
  end;
end;

{ A match that was found goes on with the compiled pattern (TMatch.NextMatch): it is given away with it. Most searches find nothing. }
function KeptMatch(const AText, APattern: string; AOptions: TRegExOptions): TMatch;
begin
  var Kept: TKeptPattern:= TakeKept(APattern, AOptions);
  if Kept = nil then Exit(TRegEx.Match(AText, APattern, AOptions));
  var Ok: Boolean:= False;
  try
    Result:= Kept.RegEx.Match(AText);
    Ok:= not Result.Success;
  finally
    GKept.GiveBack(Kept, AText, Ok);
  end;
end;

{ A collection holds all its matches when it is made. Its matches ask the pattern for the number of a named group only, which no search
  changes; NextMatch of a match in a collection is not used (it goes on behind the last search in the RTL too). }
function KeptMatches(const AText, APattern: string; AOptions: TRegExOptions): TMatchCollection;
begin
  var Kept: TKeptPattern:= TakeKept(APattern, AOptions);
  if Kept = nil then Exit(TRegEx.Matches(AText, APattern, AOptions));
  var Ok: Boolean:= False;
  try
    Result:= Kept.RegEx.Matches(AText);
    Ok:= True;
  finally
    GKept.GiveBack(Kept, AText, Ok);
  end;
end;

function KeptReplace(const AText, APattern, AReplacement: string; AOptions: TRegExOptions): string;
begin
  var Kept: TKeptPattern:= TakeKept(APattern, AOptions);
  if Kept = nil then Exit(TRegEx.Replace(AText, APattern, AReplacement, AOptions));
  var Ok: Boolean:= False;
  try
    Result:= Kept.RegEx.Replace(AText, AReplacement);
    Ok:= True;
  finally
    GKept.GiveBack(Kept, AText, Ok);
  end;
end;

{ TNameRegEx }

{ Whether this search goes to the kept patterns. Most instances live for one routine and search once or twice. }
function TNameRegEx.AsksKept: Boolean;
begin
  Result:= FAsked < OWN_PATTERN;
  if Result then Inc(FAsked);
end;

constructor TNameRegEx.Create(const APattern: string; AOptions: TRegExOptions);
begin
  Self:= Default(TNameRegEx);
  FPattern:= APattern;
  FOptions:= AOptions;
end;

function TNameRegEx.Compiled(AKind: Integer): TRegEx;
begin
  if not FMade[AKind] then
  begin
    FByKind[AKind]:= TRegEx.Create(PatternOf(TNameText(AKind), FPattern), FOptions);
    FMade[AKind]  := True;
  end;
  Result:= FByKind[AKind];
end;

{ Most patterns are in no line of most texts, and the search as written is several times faster: it goes first, in the masked text. }
function TNameRegEx.ForText(const AText: string): TRegEx;
begin
  if IsPlainText(AText) then Exit(Compiled(Ord(ntPlain)));
  var Masked: string;
  var Kind: TNameText:= KindOfText(AText, Masked);
  if CanSearchMasked(FPattern) and not Compiled(Ord(ntPlain)).IsMatch(Masked) then Kind:= ntNever;
  Result:= Compiled(Ord(Kind));
end;
function TNameRegEx.IsMatch(const AText: string): Boolean;
begin
  Result:= if AsksKept then IsMatch(AText, FPattern, FOptions) else ForText(AText).IsMatch(AText);
end;

function TNameRegEx.Match(const AText: string): TMatch;
begin
  Result:= if AsksKept then Match(AText, FPattern, FOptions) else ForText(AText).Match(AText);
end;

function TNameRegEx.Match(const AText: string; AStart: Integer): TMatch;
begin
  Result:= ForText(AText).Match(AText, AStart);
end;

function TNameRegEx.Matches(const AText: string): TMatchCollection;
begin
  Result:= if AsksKept then Matches(AText, FPattern, FOptions) else ForText(AText).Matches(AText);
end;

function TNameRegEx.Matches(const AText: string; AStart: Integer): TMatchCollection;
begin
  Result:= ForText(AText).Matches(AText, AStart);
end;

function TNameRegEx.Replace(const AText, AReplacement: string): string;
begin
  Result:= if AsksKept then Replace(AText, FPattern, AReplacement, FOptions) else ForText(AText).Replace(AText, AReplacement);
end;

function TNameRegEx.Replace(const AText, AReplacement: string; ACount: Integer): string;
begin
  Result:= ForText(AText).Replace(AText, AReplacement, ACount);
end;

function TNameRegEx.Split(const AText: string): TArray<string>;
begin
  Result:= ForText(AText).Split(AText);
end;

class function TNameRegEx.PatternFor(const AText, APattern: string; AOptions: TRegExOptions): string;
begin
  if IsPlainText(AText) then Exit(APattern);
  var Masked: string;
  var Kind: TNameText:= KindOfText(AText, Masked);
  if CanSearchMasked(APattern) and not KeptIsMatch(Masked, APattern, AOptions) then Kind:= ntNever;
  Result:= PatternOf(Kind, APattern);
end;
class function TNameRegEx.IsMatch(const AText, APattern: string; AOptions: TRegExOptions): Boolean;
begin
  Result:= KeptIsMatch(AText, PatternFor(AText, APattern, AOptions), AOptions);
end;

class function TNameRegEx.Match(const AText, APattern: string; AOptions: TRegExOptions): TMatch;
begin
  Result:= KeptMatch(AText, PatternFor(AText, APattern, AOptions), AOptions);
end;

class function TNameRegEx.Matches(const AText, APattern: string; AOptions: TRegExOptions): TMatchCollection;
begin
  Result:= KeptMatches(AText, PatternFor(AText, APattern, AOptions), AOptions);
end;

class function TNameRegEx.Replace(const AText, APattern, AReplacement: string; AOptions: TRegExOptions): string;
begin
  Result:= KeptReplace(AText, PatternFor(AText, APattern, AOptions), AReplacement, AOptions);
end;

class function TNameRegEx.Replace(const AText, APattern: string; AEvaluator: TMatchEvaluator; AOptions: TRegExOptions): string;
begin
  Result:= TRegEx.Replace(AText, PatternFor(AText, APattern, AOptions), AEvaluator, AOptions);
end;

class function TNameRegEx.Split(const AText, APattern: string; AOptions: TRegExOptions): TArray<string>;
begin
  Result:= TRegEx.Split(AText, PatternFor(AText, APattern, AOptions), AOptions);
end;

class function TNameRegEx.Escape(const AText: string): string;
begin
  Result:= TRegEx.Escape(AText);
end;

initialization
  GKept:= TKeptPatterns.Create;

finalization
  FreeAndNil(GKept);

end.
