unit DRagLint.Report.TextsSecret;

{ drag-lint 2.17, translation helper, lane TRANSA317: the table of texts goes to translators, so no cell of it may hold a password. The rule
  for a text nobody reads is the one of the index, TSecretMask: when unsure, mask. A text for the user often speaks of passwords
  (`Enter your password:`), so there it takes a value that looks like a password behind such a word. }

interface

uses
  System.RegularExpressions,
  DRagLint.Core.NameRegEx,
  DRagLint.Parser.SecretMask;

const
  /// <summary>The reason of a text that is replaced by MASKED_VALUE.</summary>
  SECRET_REASON = 'password or connection';

type
  /// <summary>Finds passwords in the cells of the table.</summary>
  /// <remarks>Holds compiled expressions; not thread-safe.</remarks>
  TTextSecrets = class
  strict private
    FMask: TSecretMask;
    FPair: TRegEx;
    FAfterWord: TRegEx;
    FAddress: TRegEx;
    FPlaceholder: TRegEx;
    FNumberWord: TRegEx;
    FAboutSecrets: TRegEx;
    function HasToken(const pText: string): Boolean;
    function IsNumberWord(const pWord, pSource, pTranslation: string): Boolean;
  public
    /// <summary>Creates the check and compiles its expressions.</summary>
    constructor Create;
    /// <summary>Frees the mask.</summary>
    destructor Destroy; override;
    /// <summary>Must this text be replaced as a whole?</summary>
    /// <param name="pText">The decoded text.</param>
    /// <param name="pIsForUser">True = a text for the user: words about passwords are no password.</param>
    /// <returns>True = it holds a password, or can hold one.</returns>
    function IsSecret(const pText: string; pIsForUser: Boolean): Boolean;
    /// <summary>Does a translation hold a password that its text does not have?</summary>
    /// <param name="pSource">The text it is made for; '' = not known.</param>
    /// <param name="pTranslation">The translation.</param>
    /// <returns>True = it looks like a password.</returns>
    /// <remarks>Let through are: a word with a digit that stands in the text, when nothing around it has a digit (`(BLOBS=1?)x` for
    /// `(BLOBS=1?)`, `2FA-Code` for `2FA`); other letters between the same digits and three or more signs (`(Felder=1?)`); a number of the text
    /// with words behind hyphens (`8-stellig` for `8 digits`), also another number when the translation does not speak of passwords.</remarks>
    function IsSecretTranslation(const pSource, pTranslation: string): Boolean;
    /// <summary>A key, a place, a property or a note without the passwords in it.</summary>
    /// <param name="pCell">The cell.</param>
    /// <returns>The cell; each password in it is MASKED_VALUE, the rest is kept.</returns>
    function Clean(const pCell: string): string;
  end;

/// <summary>Does a name say that it holds a password: Password, DB_PWD, FApiKey, edtPassword, Decrypt?</summary>
/// <param name="pName">The name of a variable, property, component, routine or setting.</param>
/// <returns>True = what is given to it is taken for a password.</returns>
/// <remarks>Pure. Narrower than TSecretMask.IsSecretKey: a serial number or a signature on a form is a text.</remarks>
function NamesSecret(const pName: string): Boolean;

/// <summary>Can a text that is given to such a name be the password?</summary>
/// <param name="pText">The decoded text.</param>
/// <returns>False for a text with a blank inside, for one without letters and digits, and for a word that is such a name itself.</returns>
/// <remarks>Pure.</remarks>
function CanBeSecret(const pText: string): Boolean;

/// <summary>An expression of the source as a note may show it: each text in quotes is '...', comments are left out.</summary>
/// <param name="pSource">The source.</param>
/// <returns>One line.</returns>
/// <remarks>Pure.</remarks>
function SourceWithoutTexts(const pSource: string): string;

implementation

uses
  System.SysUtils,
  System.Character;

const
  { tokens and tokenizers belong to a parser }
  WORDS = '(?:pass(?:word|wort|wd|phrase|code|key)|pwd|kennwort|wachtwoord|secret|token(?!s|iz)|credentials?|connectionstring|(?:api|access|private|master)[ _\-]?key)';
  { Password=x }
  PAIR = '(?i)(' + WORDS + '[\w.\- ]{0,30}["'']?\s*=\s*["'']?)[^\s;,"''\])]+';
  { password: x12345, the password x12345, -password x12345; letters and digits }
  AFTER_WORD = '(?i)(' + WORDS + '\w*["''\])]*(?:\s*[:=>]\s*|\s+(?:(?:is|to|as)\s+)?)["''(\[]?)(?=\S*\d)(?=\S*[a-z])\S{5,}';
  ADDRESS = '(://)[^\s/@]*:[^\s/@]*@';
  { %s, %-10.2f and the marks of joined texts }
  PLACEHOLDER = '%(?:\d+:)?-?[\d*]*(?:\.[\d*]+)?[a-zA-Z]|\{\d+\}';
  { 8-stellig, (3-Monats-Durchschnitt) }
  NUMBER_WORD = '^[(\["'']*(\d{1,4})(?:-\p{Lu}?\p{Ll}+)+[)\]"''.,:;!?]*$';
  KEEP_WORD = '$1' + MASKED_VALUE;

function NamesSecret(const pName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pName, '(?i)' + WORDS + '|pswd|crypt|connstr') or TRegEx.IsMatch(pName, '(^|[a-z_])(P[Aa][Ss][Ss]|P[Ww]|P[Ii][Nn])\d*$');
end;

function CanBeSecret(const pText: string): Boolean;
const
  SHORTEST = 3;
begin
  var Text:= pText.Trim;
  Result:= False;
  if (Text.Length < SHORTEST) or NamesSecret(Text) then
    Exit;
  for var Ch in Text do
    if Ch.IsWhiteSpace then
      Exit(False)
    else
      Result:= Result or Ch.IsLetterOrDigit;
end;

function SourceWithoutTexts(const pSource: string): string;
begin
  { from left to right, because a quote in a comment and a brace in a text mean nothing }
  var Parts: TArray<string>:= nil;
  var Start:= 0;
  for var Match in TRegEx.Matches(pSource, '(?:''(?:[^'']|'''')*''|#\$?[0-9A-Fa-f]+)+|\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\r\n]*') do
  begin
    var IsText:= CharInSet(Match.Value.Chars[0], ['''', '#']);
    Parts:= Parts + [pSource.Substring(Start, Match.Index - 1 - Start), if IsText then '''...''' else ' '];
    Start:= Match.Index - 1 + Match.Length;
  end;
  Result:= TRegEx.Replace(string.Join('', Parts) + pSource.Substring(Start), '\s+', ' ').Trim;
end;

{ ---------- TTextSecrets ---------- }

constructor TTextSecrets.Create;
begin
  inherited Create;
  FMask:= TSecretMask.Create;
  FPair:= TRegEx.Create(PAIR);
  FAfterWord:= TRegEx.Create(AFTER_WORD);
  FAddress:= TRegEx.Create(ADDRESS);
  FPlaceholder:= TRegEx.Create(PLACEHOLDER);
  FNumberWord:= TRegEx.Create(NUMBER_WORD);
  FAboutSecrets:= TRegEx.Create('(?i)' + WORDS);
end;

destructor TTextSecrets.Destroy;
begin
  FMask.Free;
  inherited;
end;

function WordsOf(const pText: string): TArray<string>;
begin
  Result:= pText.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty);
end;

function HasDigit(const pText: string): Boolean;
begin
  Result:= False;
  for var Ch in pText do
    Result:= Result or Ch.IsDigit;
end;

{ Long enough for a password, with letters and digits. }
function CanBeToken(const pWord: string): Boolean;
const
  SHORTEST = 8;
begin
  var HasLetter:= False;
  for var Ch in pWord do
    HasLetter:= HasLetter or Ch.IsLetter;
  Result:= HasLetter and (pWord.Length >= SHORTEST) and HasDigit(pWord);
end;

{ A word of letters and digits that TSecretMask takes for a key or a password. }
function TTextSecrets.HasToken(const pText: string): Boolean;
begin
  Result:= False;
  for var Word in WordsOf(pText) do
    if CanBeToken(Word) and (FMask.MaskText(Word) <> Word) then
      Exit(True);
end;

function TTextSecrets.IsSecret(const pText: string; pIsForUser: Boolean): Boolean;
begin
  if not pIsForUser then
    Exit(FMask.IsSecretValue(pText));
  { the & of a menu text is no sign of a password: &Blueprint4 }
  var Text:= FPlaceholder.Replace(pText, ' ').Replace('&', '');
  Result:= FPair.IsMatch(Text) or FAfterWord.IsMatch(Text) or FAddress.IsMatch(Text) or Text.Contains('-----BEGIN') or HasToken(Text);
end;

{ A word without the signs around it. }
function CoreOf(const pWord: string): string;
begin
  Result:= TRegEx.Replace(pWord, '^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', '');
end;

{ What is left of a word when the word pKnown of the text is taken out; it must stand there on its own unless it is a long one. }
function Without(const pWord, pKnown: string): string;
begin
  Result:= if CanBeToken(pKnown) then pWord.Replace(pKnown, '', [rfReplaceAll, rfIgnoreCase]) else pWord;
  var Core:= CoreOf(pKnown);
  if HasDigit(Core) and TRegEx.IsMatch(Core, '\p{L}') then
    Result:= TRegEx.Replace(Result, '(?i)(?<![\p{L}\p{N}])' + TRegEx.Escape(Core) + '(?![\p{L}\p{N}])', '');
end;

{ `(BLOBS=1?)` and `(Felder=1?)`: each row of letters is one a. '' = it has too few signs to be known again. }
function FrameOf(const pWord: string): string;
const
  FEWEST_SIGNS = 3;
begin
  Result:= TRegEx.Replace(pWord, '\p{L}+', 'a');
  if TRegEx.Matches(Result, '[^\p{L}\p{N}]').Count < FEWEST_SIGNS then
    Result:= '';
end;

function TTextSecrets.IsNumberWord(const pWord, pSource, pTranslation: string): Boolean;
begin
  var Match:= FNumberWord.Match(pWord);
  Result:= Match.Success and (not FAboutSecrets.IsMatch(pTranslation) or TRegEx.IsMatch(pSource, '(?<![\p{L}\p{N}])' + Match.Groups[1].Value + '(?![\p{L}\p{N}])'));
end;

function TTextSecrets.IsSecretTranslation(const pSource, pTranslation: string): Boolean;
begin
  Result:= IsSecret(pTranslation, True);
  if not Result then
    Exit;
  var Words:= WordsOf(pTranslation);
  for var I:= 0 to High(Words) do
    if IsNumberWord(Words[I], pSource, pTranslation) then
      Words[I]:= ''
    else if HasDigit(Words[I]) then
      for var Known in WordsOf(pSource) do
      begin
        var Rest:= if (FrameOf(Known) <> '') and (FrameOf(Known) = FrameOf(Words[I])) then '' else Without(Words[I], Known);
        if not HasDigit(Rest) then
        begin
          Words[I]:= Rest;
          Break;
        end;
      end;
  Result:= IsSecret(string.Join(' ', Words), True);
end;

function TTextSecrets.Clean(const pCell: string): string;
begin
  Result:= FPair.Replace(pCell, KEEP_WORD);
  Result:= FAfterWord.Replace(Result, KEEP_WORD);
  Result:= FAddress.Replace(Result, KEEP_WORD + '@');
end;

end.
