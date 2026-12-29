unit DRagLint.Parser.SecretMask;

(* 1.69 MASK-169: keeps credentials out of the index.

   DRagLint.Parser.TextDoc turns .ini / .json / .pdf files into searchable text
   rows. A value that may be a secret is replaced by MASKED_VALUE BEFORE the row
   exists, so neither string_literals nor its full-text tables ever hold it.

   The rule is "when unsure, mask": a masked harmless value costs one search hit,
   a stored password is a leak. Two questions are asked:
     * does the NAME say so (password, token, apiKey, ConnectionString ...);
     * does the VALUE look like one whatever its name is (a connection string with
       a password, a URL with user:password@, a PEM block, a Bearer header, a known
       token prefix, a long random token).
   Not recognisable, so not masked: a short password of plain letters or digits
   under a name that does not say what it is. *)

interface

uses
  System.RegularExpressions
  ;

const
  /// <summary>What the index stores in place of a value that may be a secret.</summary>
  MASKED_VALUE = '<masked>';

type
  /// <summary>Decides which names and values of a configuration file may be secrets, and masks them.</summary>
  /// <remarks>
  /// Holds compiled expressions: create one per parse, never share one between threads.
  /// No method raises on any input.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Parser.TextDoc.pas) ?, DRagLint.Parser.TextDoc.AddMasked (DRagLint.Parser.TextDoc.pas) ?, DRagLint.Parser.TextDoc.ParseIni (DRagLint.Parser.TextDoc.pas) ?, DRagLint.Parser.TextDoc.ParseIniEntry (DRagLint.Parser.TextDoc.pas) ?, DRagLint.Parser.TextDoc.TTextDocParser.Parse (DRagLint.Parser.TextDoc.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.Parser.TextDoc</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSecretMask = class
    strict private
      FNamed   : TRegEx;
      FLoose   : TRegEx;
      FShape   : TRegEx;
      FPem     : TRegEx;
      FTextUrl : TRegEx;
      FTextPair: TRegEx;
      FTextWord: TRegEx;
      FTextAuth: TRegEx;
      function MaskWords(const AText: string): string;
    public
      /// <summary>Creates the mask and compiles its expressions.</summary>
      constructor Create;
      /// <summary>True when a key, section or path part names a secret.</summary>
      /// <param name="AKey">The name; case, separators and trailing digits do not matter.</param>
      /// <returns>True for password, pwd, secret, token, apiKey, ConnectionString and the like, and
      /// for MASKED_VALUE itself.</returns>
      class function IsSecretKey(const AKey: string): Boolean; static;
      /// <summary>True when a VALUE is the name of a secret, as in { "name": "DB_PASSWORD", "value": ".." }.</summary>
      /// <param name="AValue">A scalar value.</param>
      /// <returns>True for one word (leading dashes allowed) that IsSecretKey accepts.</returns>
      class function IsSecretName(const AValue: string): Boolean; static;
      /// <summary>True when a value may carry a secret whatever its key is called.</summary>
      /// <param name="AValue">The value of one entry.</param>
      /// <returns>False for an empty value.</returns>
      function IsSecretValue(const AValue: string): Boolean;
      /// <summary>A key as it may be stored.</summary>
      /// <param name="AKey">A key or section name.</param>
      /// <returns>AKey, or MASKED_VALUE when the key itself carries a secret (a name of a secret is kept).</returns>
      function MaskKey(const AKey: string): string;
      /// <summary>Prose with the secrets in it replaced, the rest kept.</summary>
      /// <param name="AText">Single-line text (a PDF content stream).</param>
      /// <returns>The text; each password after its label, URL with credentials, PEM block, authorization
      /// header and long random token is MASKED_VALUE.</returns>
      function MaskText(const AText: string): string;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Character
  ;

const
  { A name that contains one of these (lower case, letters and digits only) names a secret. }
  NAME_PARTS: array[0..33] of string = ('passw', 'passphrase', 'passcode', 'passkey', 'pwd', 'pswd', 'secret', 'token',
    'credential', 'connectionstring', 'connstr', 'connectionstr', 'connstring', 'authoriz', 'bearer', 'cookie',
    'sessionid', 'signature', 'sharedaccess', 'crypt', 'cipher', 'activation', 'hmac', 'jwt', 'webhook', 'kennwort',
    'motdepasse', 'contrasen', 'senha', 'parol', 'privkey', 'licencekey', 'serialnumber', 'masked');
  { ... or one of these before 'key'. }
  KEY_OWNERS: array[0..33] of string = ('api', 'access', 'private', 'client', 'account', 'shared', 'master', 'license',
    'product', 'auth', 'session', 'storage', 'service', 'ssh', 'pgp', 'gpg', 'rsa', 'aes', 'webhook', 'consumer',
    'subscription', 'security', 'registration', 'serial', 'host', 'user', 'admin', 'root', 'signing', 'sign', 'crypt',
    'cipher', 'crypto', 'app');
  { ... or is / ends in one of these words (PwdSalt, DB_PW, userPass). }
  NAME_WORDS: array[0..11] of string = ('pass', 'pw', 'psw', 'pin', 'otp', 'dsn', 'auth', 'salt', 'sas', 'pat', 'sid', 'nonce');

  WORD_RX = '(?:pass(?:w|phrase|code|key)|\bpass\b|[_a-z]pass\b|pwd|pswd|\bpsw\b|\bpw\b|\bpin\b|secret|token|credential|signature|kennwort|' +
    '(?:api|access|private|client|account|shared|master|encryption|license|signing|auth)[ _\-]?key)';
  { a secret word, up to the separator, then anything: Password=x, "pwd": "x", <token>x }
  NAMED_RX = '(?i)' + WORD_RX + '[\w.\- ]{0,30}["''\\\])]*\s*[:=>]\s*[^\s;]';
  { a secret word followed by any text: "password hunter2" }
  LOOSE_RX = '(?i)' + WORD_RX + '\w*\s+\S';
  SHAPE_RX =
    '(?i)://\S*@'                                                                  { scheme://user:password@host }
    + '|[^\s/:@][/:][^\s@]+@\S'                                                    { user/password@host }
    + '|-----BEGIN|PRIVATE KEY'
    + '|\b(?:bearer|basic|digest|negotiate|ntlm)\s+[A-Za-z0-9+/=._\-]{6,}'
    + '|\beyJ[A-Za-z0-9_\-]{6,}'                                                   { JWT }
    + '|\b(?:AKIA|ASIA)[0-9A-Z]{8,}|\bgh[pousr]_\w{8,}|\bgithub_pat_|\bxox[a-z]-|\b[sprw]k_(?:live|test)_|\bsk-\w{6,}'
    + '|\bwhsec_|\bAIza\w{6,}|\bglpat-|\bnpm_\w{8,}|\bSG\.\w{8,}|\bya29\.|\bhf_\w{8,}'
    + '|[?&](?:sig|code|key|auth|sid)=[^&\s]{4,}'
    + '|\bidentified\s+by\b|\bmasterkey\b'
    + '|(?:^|\s)[\-/]{1,2}p(?:w|as|ass)?\s+\S'                                     { isql -p x }
    + '|^[a-z]{4} [a-z]{4} [a-z]{4} [a-z]{4}$';                                    { an app password }

  MIN_TOKEN = 16;          { shortest run of token characters looked at }
  MIN_HEX = 20;            { shortest hexadecimal run taken for a key }
  MAX_WORD_DIGITS = 4;     { an identifier has at most one group of digits, this long }
  MAX_NUMBER = 14;         { a longer number is no count, date or size }
  MAX_CONSONANTS = 5;      { a longer run of consonants is no word }
  MIN_PASSWORD = 8;
  MAX_NAME = 64;

constructor TSecretMask.Create;
begin
  inherited Create;
  FNamed   := TRegEx.Create(NAMED_RX);
  FLoose   := TRegEx.Create(LOOSE_RX);
  FShape   := TRegEx.Create(SHAPE_RX);
  FPem     := TRegEx.Create('(?is)-----BEGIN.*?(?:-----END[^\-]*-----|$)');
  FTextUrl := TRegEx.Create('(?i)\S*://\S*@\S*');
  FTextPair:= TRegEx.Create('(?i)(' + WORD_RX + '[\w.\- ]{0,30}["''\\\])]*\s*[:=>]\s*)(?:"[^"]*"|\S+)');
  FTextWord:= TRegEx.Create('(?i)(' + WORD_RX + '\w*\s+(?:(?:is|to|as)\s+)?)(?=\S*[0-9!@#$%^&*])\S+');
  FTextAuth:= TRegEx.Create('(?i)\b(bearer|basic|digest|negotiate|ntlm)\s+(?=\S*[0-9A-Z+/=._\-])[A-Za-z0-9+/=._\-]{8,}');
end;

{ Lower case, letters and digits only, trailing digits dropped: 'DB_Password2' -> 'dbpassword'. }
function NormalName(const AKey: string): string;
begin
  Result:= TRegEx.Replace(AKey.ToLower, '[^\p{L}\p{N}]+', '').TrimRight(['0', '1', '2', '3', '4', '5', '6', '7', '8', '9']);
end;

{ True when AWord is the last word of AKey, words being split at separators and capitals. }
function EndsInWord(const AKey, AWord: string): Boolean;
begin
  var Key: string:= AKey.TrimRight(['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '_', '-', '.', ' ', '"', '''']);
  if not EndsText(AWord, Key) then Exit(False);
  var At: Integer:= Length(Key) - Length(AWord);   { the char before the word }
  Result:= (At = 0) or not Key[At].IsLetterOrDigit or Key[At].IsDigit
    or (Key[At + 1].IsUpper and Key[At].IsLower);
end;

class function TSecretMask.IsSecretKey(const AKey: string): Boolean;
begin
  var Norm: string:= NormalName(AKey);
  if Norm = '' then Exit(False);
  for var Part: string in NAME_PARTS do
    if ContainsStr(Norm, Part) then Exit(True);
  for var Owner: string in KEY_OWNERS do
    if ContainsStr(Norm, Owner + 'key') then Exit(True);
  if EndsStr('pass', Norm) or StartsStr('pass', Norm) and (Length(Norm) <= Length('pass') + 1) then Exit(True);
  for var Word: string in NAME_WORDS do
    if EndsInWord(AKey, Word) then Exit(True);
  Result:= False;
end;

class function TSecretMask.IsSecretName(const AValue: string): Boolean;
begin
  var Name: string:= Trim(AValue);
  if (Name = '') or (Length(Name) > MAX_NAME) or Name.Contains(' ') then Exit(False);
  Name:= Name.TrimLeft(['-', '/']);
  if Name.IndexOfAny(['/', '\', '%', '(', '<', ',']) >= 0 then Exit(False);   { a path or an expression, not a name }
  Result:= IsSecretKey(Name);
end;

{ A run of letters with at most one short group of digits that reads like a word or an identifier. }
function IsWordLike(const ASeg: string): Boolean;
begin
  var Digits: Integer:= 0;
  var Groups: Integer:= 0;
  var Run   : Integer:= 0;
  var Flips : Integer:= 0;
  for var K: Integer:= 1 to Length(ASeg) do
  begin
    var Ch: Char:= ASeg[K];
    if Ch.IsDigit then
    begin
      Inc(Digits);
      if (K = 1) or not ASeg[K - 1].IsDigit then Inc(Groups);
      Run:= 0;
      Continue;
    end;
    Run:= if CharInSet(Ch, ['a', 'e', 'i', 'o', 'u', 'y', 'A', 'E', 'I', 'O', 'U', 'Y']) then 0 else Run + 1;
    if Run > MAX_CONSONANTS then Exit(False);
    if (K > 1) and ASeg[K - 1].IsLetter and (ASeg[K - 1].IsUpper <> Ch.IsUpper) then Inc(Flips);
  end;
  if Digits = Length(ASeg) then Exit(Digits <= MAX_NUMBER);
  Result:= (Groups <= 1) and (Digits <= MAX_WORD_DIGITS) and ((Length(ASeg) < MIN_TOKEN) or (Flips * 2 <= Length(ASeg)));
end;

{ ARun: token characters only (A-Z a-z 0-9 + / = _ -). }
function IsRandomToken(const ARun: string): Boolean;
begin
  if Length(ARun) < MIN_TOKEN then Exit(False);
  var Hex: string:= ARun.Replace('-', '');
  var IsHex: Boolean:= Length(Hex) >= MIN_HEX;
  var HasDigit: Boolean:= False;
  for var Ch: Char in Hex do
  begin
    if not CharInSet(Ch, ['0'..'9', 'a'..'f', 'A'..'F']) then IsHex:= False;
    if Ch.IsDigit then HasDigit:= True;
  end;
  if IsHex and HasDigit then Exit(True);
  if EndsStr('=', ARun) or ARun.Contains('+') then Exit(True);
  for var Seg: string in ARun.Split(['-', '_', '/', '=']) do
    if not IsWordLike(Seg) then Exit(True);
  Result:= False;
end;

function IsTokenChar(ACh: Char): Boolean;
begin
  Result:= CharInSet(ACh, ['A'..'Z', 'a'..'z', '0'..'9', '+', '/', '=', '_', '-']);
end;

function HasRandomToken(const AText: string): Boolean;
begin
  var Start: Integer:= 1;
  for var K: Integer:= 1 to Length(AText) + 1 do
    if (K > Length(AText)) or not IsTokenChar(AText[K]) then
    begin
      if IsRandomToken(Copy(AText, Start, K - Start)) then Exit(True);
      Start:= K + 1;
    end;
  Result:= False;
end;

{ One word with upper case, lower case, a digit and a sign: what a password policy asks for. }
function IsPolicyPassword(const AWord: string): Boolean;
begin
  if (Length(AWord) < MIN_PASSWORD) or (Length(AWord) > MAX_NAME) then Exit(False);
  var Upper: Boolean:= False;
  var Lower: Boolean:= False;
  var Digit: Boolean:= False;
  var Sign : Boolean:= False;
  for var Ch: Char in AWord do
  begin
    if CharInSet(Ch, [#0..' ', '\', '/']) then Exit(False);
    if Ch.IsUpper then Upper:= True
    else if Ch.IsLower then Lower:= True
    else if Ch.IsDigit then Digit:= True
    else if CharInSet(Ch, ['!', '@', '#', '$', '%', '^', '&', '*', '?', '~']) then Sign:= True;
  end;
  Result:= Upper and Lower and Digit and Sign;
end;

function TSecretMask.IsSecretValue(const AValue: string): Boolean;
begin
  if Trim(AValue) = '' then Exit(False);
  try
    Result:= FNamed.IsMatch(AValue) or FLoose.IsMatch(AValue) or FShape.IsMatch(AValue)
      or IsPolicyPassword(Trim(AValue)) or HasRandomToken(AValue);
  except
    on Exception do Result:= True;   { a value the expressions cannot judge is masked, by contract }
  end;
end;

function TSecretMask.MaskKey(const AKey: string): string;
begin
  Result:= AKey;
  try
    if FNamed.IsMatch(AKey) or FShape.IsMatch(AKey) or HasRandomToken(AKey) then Result:= MASKED_VALUE;
  except
    on Exception do Result:= MASKED_VALUE;
  end;
end;

function TSecretMask.MaskWords(const AText: string): string;
begin
  var Words: TArray<string>:= AText.Split([' ']);
  for var K: Integer:= 0 to High(Words) do
    if HasRandomToken(Words[K]) or IsPolicyPassword(Words[K]) or FShape.IsMatch(Words[K]) then Words[K]:= MASKED_VALUE;
  Result:= string.Join(' ', Words);
end;

function TSecretMask.MaskText(const AText: string): string;
begin
  if AText = '' then Exit('');
  try
    Result:= FPem.Replace(AText, MASKED_VALUE);
    Result:= FTextUrl.Replace(Result, MASKED_VALUE);
    Result:= FTextAuth.Replace(Result, '$1 ' + MASKED_VALUE);   { before the pairs: Authorization: Bearer x }
    Result:= FTextPair.Replace(Result, '$1' + MASKED_VALUE);
    Result:= FTextWord.Replace(Result, '$1' + MASKED_VALUE);
    Result:= MaskWords(Result);
  except
    on Exception do Result:= MASKED_VALUE;
  end;
end;

end.
