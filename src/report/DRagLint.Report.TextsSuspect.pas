unit DRagLint.Report.TextsSuspect;

{ drag-lint 2.19, translation helper, lane TRANS319: TTextSecrets masks what a name or a shape says is a password. A password under a name
  that says nothing stays in the table. This unit finds the words that can be one, for a person to look at; it changes nothing. }

interface

uses
  DRagLint.Report.Texts;

type
  /// <summary>A text that can be a password.</summary>
  TSuspect = record
    /// <summary>Its index in the texts.</summary>
    Index: Integer;
    /// <summary>Why it is one. Says nothing of the text: not how it begins, how long it is or what it is made of.</summary>
    Why: string;
  end;

/// <summary>Finds the single words that can be a password and are not masked.</summary>
/// <param name="pTexts">All texts of the program: words that differ in their number only are a series of names and are left out.</param>
/// <returns>The suspects in the order of the texts.</returns>
/// <remarks>Pure. A text with a Doubt is one whatever it says. A password of several words, or one that is a plain word, is found by its Doubt only.</remarks>
function SuspiciousTexts(const pTexts: TArray<TUserText>): TArray<TSuspect>;

implementation

uses
  System.Generics.Collections,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Core.NameRegEx,
  DRagLint.Parser.SecretMask;

const
  SHORTEST = 5;
  LONGEST = 40;
  { a path, a list, an expression, a pattern, a part put in later }
  NO_PASSWORD_SIGNS = [#0..' ', '{', '}', '(', ')', '[', ']', '<', '>', '\', '/', '|', '=', ',', ';', ':', '"', '''', '`', '%', '&', '+'];
  DEFAULT_ONES = '(?i)^(masterkey|masterke|changeme|changeit|letmein|iloveyou|qwert[yz]?\w*|asdfgh\w*|abc123|admin\d+|test\d{3,}|pass\d+|default\d{3,}|welcome\d+|geheim|topsecret|trustno1)$';
  OFTEN_USED = 'secret|pass?word|passwort|geheim|admin|master|letmein|welcome|hunter|dragon|qwert';
  { the number behind them is a version, a size or a code page }
  TECHNICAL = '(?i)^(win|windows|utf|ucs|sha|md|u?int|base|float|double|single|ansi|ascii|iso|cp|aes|des|rsa|crc|bmp|png|sqlite|firebird|interbase|oracle|mssql|sql|excel|office|word|access|delphi|bds|' +
    'studio|vcl|cpp|python|net|arm|amd|intel|code|ean|upc|dbase|paradox|tls|ssl|http|lib|libeay|msvcr|msvcp|user|kernel|gdi|comctl|shell|advapi|version|ver|blowfish|twofish|rijndael|camellia|gost|' +
    'keccak|blake|ripemd|haval|tiger|whirlpool|unicode|latin|big|koi|euc|mac|bit|rgb|cmyk|gray|color|colour|amiga)$';
  { Real48, StrToInt64, DateToISO8601 }
  SIZES: array[0..9] of string = ('16', '32', '48', '64', '80', '128', '256', '386', '486', '8601');
  WORD_NUMBER = '^([A-Z]?[a-z]{3,})(\d{2,6})[!?.*#$]?$';
  ANY_NUMBER = '^(.*?)(\d+)$';
  { an address of a mail, Item#12, PROGRA~1, RDB$1, Sheet1!A1, *.txt, a word that goes on }
  NAME_WITH_SIGN = '@\w+\.\w|[#~$]\d{1,3}$|![A-Z]+\d+$|^[#$*?^]|[*?].|[.\-]$';
  MIXED = '^(?!0x|[0-9a-fA-F]+$|\w*ISO\d)(?=.*[a-z])(?=.*\d[A-Za-z]+\d)(?=.*[A-Za-z]\d+[A-Za-z])[A-Za-z0-9]{8,}$';

type
  { Looks at the words of one program. }
  TSuspectFinder = class
  strict private
    FDefaults: TRegEx;
    FOftenUsed: TRegEx;
    FTechnical: TRegEx;
    FWordNumber: TRegEx;
    FAnyNumber: TRegEx;
    FNameWithSign: TRegEx;
    FMixed: TRegEx;
    FSeries: TDictionary<string, string>; { a word without its number, and its number; '' = there are several }
    function IsWordAndNumber(const pWord, pUnit: string): Boolean;
    function HasLettersReplaced(const pWord: string): Boolean;
    function HasSignAndNumber(const pWord: string): Boolean;
  public
    constructor Create(const pTexts: TArray<TUserText>);
    destructor Destroy; override;
    function LooksLikeOne(const pText: TUserText): Boolean;
  end;

constructor TSuspectFinder.Create(const pTexts: TArray<TUserText>);
begin
  inherited Create;
  FDefaults:= TRegEx.Create(DEFAULT_ONES);
  FOftenUsed:= TRegEx.Create(OFTEN_USED);
  FTechnical:= TRegEx.Create(TECHNICAL);
  FWordNumber:= TRegEx.Create(WORD_NUMBER);
  FAnyNumber:= TRegEx.Create(ANY_NUMBER);
  FNameWithSign:= TRegEx.Create(NAME_WITH_SIGN);
  FMixed:= TRegEx.Create(MIXED);
  FSeries:= TDictionary<string, string>.Create;
  for var Text in pTexts do
  begin
    if (Text.Text.Length > LONGEST) or (Text.Text = '') or not CharInSet(Text.Text.Chars[Text.Text.Length - 1], ['0'..'9']) then
      Continue;
    var Match:= FAnyNumber.Match(Text.Text);
    if not Match.Success then
      Continue; { it has two lines }
    var Stem:= LowerCase(Match.Groups[1].Value);
    var Number: string;
    if not FSeries.TryGetValue(Stem, Number) then
      FSeries.Add(Stem, Match.Groups[2].Value)
    else if Number <> Match.Groups[2].Value then
      FSeries[Stem]:= '';
  end;
end;

destructor TSuspectFinder.Destroy;
begin
  FSeries.Free;
  inherited;
end;

{ sommer2024; not room101 beside room102, not win2019, not the unit dacvcl10 }
function TSuspectFinder.IsWordAndNumber(const pWord, pUnit: string): Boolean;
begin
  var Match:= FWordNumber.Match(pWord);
  Result:= Match.Success and not MatchStr(Match.Groups[2].Value, SIZES) and not FTechnical.IsMatch(Match.Groups[1].Value) and not SameText(pWord, pUnit);
  if not Result then
    Exit;
  var Number: string;
  Result:= not FSeries.TryGetValue(LowerCase(Match.Groups[1].Value), Number) or (Number <> '');
end;

{ s3cret, p@ssword }
function TSuspectFinder.HasLettersReplaced(const pWord: string): Boolean;
const
  SIGNS = '013457@$!';
  LETTERS = 'oieastasi';
begin
  var Lower:= LowerCase(pWord);
  var Plain:= Lower;
  for var I:= 0 to SIGNS.Length - 1 do
    Plain:= Plain.Replace(SIGNS.Chars[I], LETTERS.Chars[I]);
  Result:= (Plain <> Lower) and FOftenUsed.IsMatch(Plain) and not FOftenUsed.IsMatch(Lower);
end;

{ blue!sky7 }
function TSuspectFinder.HasSignAndNumber(const pWord: string): Boolean;
const
  FEWEST_LETTERS = 3;
begin
  var Letters:= 0;
  var HasDigit:= False;
  var HasSmall:= False;
  for var Ch in pWord do
  begin
    Inc(Letters, if CharInSet(Ch, ['A'..'Z', 'a'..'z']) then 1 else 0);
    HasSmall:= HasSmall or CharInSet(Ch, ['a'..'z']);
    HasDigit:= HasDigit or CharInSet(Ch, ['0'..'9']);
  end;
  Result:= HasDigit and HasSmall and (Letters >= FEWEST_LETTERS) and (pWord.IndexOfAny(['!', '@', '#', '$', '^', '~', '*', '?']) >= 0) and not FNameWithSign.IsMatch(pWord);
end;

{ A password many programs begin with, a word and a number, digits or signs for letters, letters with digits and signs. Which of them stays here:
  it would tell a reader of the answer what to try. }
function TSuspectFinder.LooksLikeOne(const pText: TUserText): Boolean;
begin
  Result:= False;
  var Word:= pText.Text.Trim;
  if (Word.Length < SHORTEST) or (Word.Length > LONGEST) or (Word = MASKED_VALUE) or MatchStr(pText.NoText, ['font', 'GUID', 'file or address', 'no letters', 'SQL']) then
    Exit;
  for var Ch in Word do
    if CharInSet(Ch, NO_PASSWORD_SIGNS) then
      Exit;
  Result:= FDefaults.IsMatch(Word) or HasLettersReplaced(Word) or HasSignAndNumber(Word) or FMixed.IsMatch(Word) or
    IsWordAndNumber(Word, ChangeFileExt(ExtractFileName(pText.FilePath), ''));
end;

function SuspiciousTexts(const pTexts: TArray<TUserText>): TArray<TSuspect>;
begin
  Result:= nil;
  var Finder:= TSuspectFinder.Create(pTexts);
  try
    for var I:= 0 to High(pTexts) do
    begin
      var One: TSuspect;
      One.Index:= I;
      One.Why:= if pTexts[I].Text.Trim = MASKED_VALUE then '' else pTexts[I].Doubt;
      if (One.Why = '') and Finder.LooksLikeOne(pTexts[I]) then
        One.Why:= 'it looks like a password';
      if One.Why <> '' then
        Result:= Result + [One];
    end;
  finally
    Finder.Free;
  end;
end;

end.