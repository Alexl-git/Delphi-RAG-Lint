unit DRagLint.V210.SecretFiles;

{ 2.1 N41 -- secrets by KEY NAME in the files a program reads (Q11 answer: build, OFF by default).

  secret-value-in-config-file (CWE-798): a line of a configuration file beside the project's sources (.ini .json .dproj
    and the other extensions secret-in-config-file reads) whose KEY names a secret (Password, Pwd, Secret, Token, ApiKey,
    PrivateKey, AccessKey, ClientSecret ... -- the name must END in the secret word, so PasswordChar and TokenType are
    not secrets) and whose VALUE is plain text. A password inside a connection string (Password=x; Pwd=x;) counts the
    same. Silent, because the value is not a stored secret or cannot be judged: an empty value, a placeholder (angle-bracket text,
    xxx, changeme, true), a reference (dollar-brace VAR, %VAR%), an encrypted or hashed value (enc:..., ENC(..),
    bcrypt $2a$, a 32+ character base64 / hex blob under a password name), a URL or a path, prose with spaces, a comment line.
    secret-in-config-file (the SHAPE of a well-known token, ON) is the sibling; one line never gets both messages from
    this rule. The finding never repeats the value.

  secret-read-not-decrypted: a secret-named key literal read from a file (ReadString / ReadValue / GetValue / Values)
    in a unit that holds no decryption call at all (decrypt, decipher, unprotect, DPAPI, AES, cipher, base64 ...). The
    test is the UNIT, not the routine: a value decrypted two routines later is not reported (a miss, never a false
    alarm). Encrypted or complicated cases are the user's: no finding. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a secret-named key with a plain-text value in a configuration file.</summary>
  RULE_SECRET_VALUE_IN_CONFIG = 'secret-value-in-config-file';  // dl:ok hardcoded-credential@7f48 -- REVIEWED 2026-12-20 v210 N41: the constant holds a rule id, not a credential
  /// <summary>Rule id: a secret-named value read from a file in a unit with no decryption call.</summary>
  RULE_SECRET_READ_NOT_DECRYPTED = 'secret-read-not-decrypted';  // dl:ok hardcoded-credential@3824 -- REVIEWED 2026-12-20 v210 N41: the constant holds a rule id, not a credential

type
  /// <summary>The checks of both N41 rules over one text or one parse tree.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// </remarks>
  TSecretFileChecks = class
  public
    /// <summary>True when a key or field name names a secret.</summary>
    /// <param name="AName">Key name as written (Password, db_password, API-Key, clientSecret).</param>
    /// <returns>True when the name, without separators, ENDS in a secret word; False for PasswordChar, TokenType, Key.</returns>
    class function IsSecretName(const AName: string): Boolean; static;
    /// <summary>True when AValue is a plain-text secret under a secret-named key.</summary>
    /// <param name="AName">The secret-named key (decides whether a long base64 / hex value is a hash).</param>
    /// <param name="AValue">Value text, quotes still allowed.</param>
    /// <returns>False for an empty, placeholder, reference, encrypted, hashed, URL, path or prose value.</returns>
    class function IsPlaintextValue(const AName, AValue: string): Boolean; static;
    /// <summary>The plain-text secret lines of one configuration text.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="AText">Decoded file text.</param>
    /// <returns>One warning per line (column 1); nil when none.</returns>
    class function ScanConfigText(const AFile, AText: string): TArray<TLintFinding>; static;
    /// <summary>ScanConfigText over one file on disk.</summary>
    /// <param name="AFile">Configuration file; a missing file or one over 1 MB gives nil.</param>
    /// <returns>The findings; a byte-order mark picks the encoding, no mark reads as the ANSI code page.</returns>
    class function ScanConfigFile(const AFile: string): TArray<TLintFinding>; static;
    /// <summary>The secret-named reads of one unit that has no decryption call.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One warning per key literal; nil when the unit decrypts anywhere or reads no secret-named key.</returns>
    class function CheckSource(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

  /// <summary>Provider of the N41 rules for TV151Dispatch.</summary>
  /// <remarks>Stateless; class methods only. A method with nothing to check returns nil.</remarks>
  TV210SecretFilesRules = class
  public
    /// <summary>Declares both rules (security, warning, OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: secret-read-not-decrypted when the run enables it.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Findings; nil when the rule is not enabled or the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the rules have none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the rules have none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide: secret-value-in-config-file over the config files beside the sources.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Findings; nil when the rule is not enabled or no file is flagged.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.IOUtils
  , System.RegularExpressions
  , System.StrUtils
  , System.Math
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V169.Sonar4
  ;

const
  SEV_WARNING = 'warning';
  N_LITERAL = 'literalString';
  MAX_CONFIG_BYTES = 1024 * 1024;
  KEY_LOOKBEHIND_BYTES = 120;
  KEY_LOOKAHEAD_BYTES = 24;
  MAX_PLAIN_SPACES = 1;
  MSG_CONFIG = 'Plain-text value for the secret-named key "%s" in a configuration file (CWE-798): anyone who can read the ' +
    'file or the repository has it -- store it encrypted (DPAPI / AES), or read it from the environment or a vault';
  MSG_SOURCE = 'The secret-named key "%s" is read from a file in a unit that never decrypts (CWE-798): the file holds it ' +
    'in plain text -- store it encrypted (DPAPI / AES), or read it from the environment or a vault';
  SECRET_NAME_ENDS: array[0..17] of string = ('password', 'passwd', 'pwd', 'passphrase', 'secret', 'secretkey', 'token',
    'apikey', 'privatekey', 'accesskey', 'clientsecret', 'sharedsecret', 'authkey', 'secretaccesskey', 'accesstoken',
    'authtoken', 'masterkey', 'encryptionkey');
  JSON_PAIR = '"([^"\\]+)"\s*:\s*"((?:[^"\\]|\\.)*)"';
  XML_ELEMENT = '<([\w.:\-]+)>([^<]*)</\1>';
  XML_ATTRIBUTE = '([\w.:\-]+)\s*=\s*"([^"]*)"';
  INI_PAIR = '^\s*(?:export\s+)?([\w.\-\[\] ]+?)\s*[=:]\s*(.+?)\s*$';
  CONN_PAIR = '(?:^|[;\s"''])(password|pwd|passwd)\s*=\s*([^;"''\s<]+)';
  REFERENCE_VALUE = '^(?:\$\{|\$\(|\{\{|%[^%]+%|<.*>|\[.*\]|\$[A-Za-z_]\w*$|@\w+@|#\{)';
  ENCRYPTED_VALUE = '^(?:enc[:(\[{]|encrypted|\{(?:enc|aes|cipher|crypt)|aes[:\-]|dpapi|crypt:|vault:|kv:|env:|file:|' +
    'keyring|ssm:|\$2[abxy]\$|base64:)';
  PLACEHOLDER_VALUE = '^(?:[x*.?_\-#]+|n/?a|none|null|nil|empty|tbd|todo|undefined|changeme|change[_\- ]?me|your[\w\- ]*|' +
    'enter[\w\- ]*|insert[\w\- ]*|example|sample|placeholder|redacted|hidden|dummy|true|false|yes|no|on|off|\d)$';
  LOCATION_VALUE = '^(?:[a-z][a-z0-9+.\-]*://|[A-Za-z]:\\|\.{0,2}[\\/])';
  TOKEN_WORD_VALUE = '^[-a-z]+$';
  ASSIGNED_KEY = '^\s*\]\s*:=';
  BLOB_VALUE = '^(?:[A-Za-z0-9+/=]{32,}|[0-9A-Fa-f]{32,})$';
  READ_BEFORE_KEY = '(?:\.(?:ReadString|ReadValue|ReadBinaryString|ReadText|GetValue(?:<[^>]*>)?|GetString|ReadStr|FindValue)' +
    '\s*\(\s*(?:(?:[\w.]+|''[^'']*'')\s*,\s*)?|\.Values\s*\[\s*)$';
  { 2.10 R6: asked with IsMatch only, so no \w* round the words, and nothing in these two that is tried again: a word or a literal of
    200 KB (a damaged file) did not end. }
  DECRYPT_CALL = 'decrypt|decipher|unprotect|dpapi|deobfus|descramble|unscramble|cipher|rijndael|blowfish|base64|\bAES';
  COMMENTS_AND_STRINGS = '\{[^}]*+\}|\(\*.*?\*\)|//[^\r\n]*+|''[^'']*+''';

{ Name without separators, lower case: db_password -> dbpassword. }
function Squash(const AName: string): string;
begin
  Result:= TRegEx.Replace(LowerCase(AName), '[^a-z0-9]', '');
end;

class function TSecretFileChecks.IsSecretName(const AName: string): Boolean;
begin
  Result:= False;
  var LName: string:= Squash(AName);
  for var LEnd: string in SECRET_NAME_ENDS do
    if EndsStr(LEnd, LName) then
      Exit(True);
end;

{ True when a value is a reference, encrypted, a placeholder or a location: nothing is stored here. }
function IsReferenceLike(const AValue: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AValue, REFERENCE_VALUE)
    or TRegEx.IsMatch(AValue, ENCRYPTED_VALUE, [roIgnoreCase])
    or TRegEx.IsMatch(AValue, PLACEHOLDER_VALUE, [roIgnoreCase])
    or TRegEx.IsMatch(AValue, LOCATION_VALUE, [roIgnoreCase]);
end;

{ True when a value cannot be a stored secret of this key: the key's own name, prose, a plain-word token, a hash. }
function IsWordOrHashValue(const AName, AValue: string): Boolean;
begin
  var LSquashed: string:= Squash(AName);
  Result:= SameText(Squash(AValue), LSquashed) or (Length(AValue.Split([' '])) - 1 > MAX_PLAIN_SPACES);
  if EndsStr('token', LSquashed) then
    Result:= Result or TRegEx.IsMatch(AValue, TOKEN_WORD_VALUE) or AValue.Contains(' ');
  if MatchText(Copy(LSquashed, Length(LSquashed) - 1, 2), ['rd', 'wd']) then
    Result:= Result or TRegEx.IsMatch(AValue, BLOB_VALUE);
end;
class function TSecretFileChecks.IsPlaintextValue(const AName, AValue: string): Boolean;
begin
  var LValue: string:= Trim(AValue);
  while (LValue <> '') and CharInSet(LValue[Length(LValue)], [',', ';']) do
    Delete(LValue, Length(LValue), 1);
  if (Length(LValue) >= 2) and CharInSet(LValue[1], ['"', '''']) and (LValue[Length(LValue)] = LValue[1]) then
    LValue:= Copy(LValue, 2, Length(LValue) - 2);
  Result:= (LValue <> '') and not IsReferenceLike(LValue) and not IsWordOrHashValue(AName, LValue);
end;
{ The secret-named key of a line whose value is plain text; '' when the line has none. First rule of the five that
  judges a pair a secret wins, so one line is one finding. }
function SecretKeyOfLine(const ALine: string): string;

  function Try1(const APattern: string; AOptions: TRegexOptions): string;
  begin
    Result:= '';
    for var LMatch: TMatch in TRegEx.Matches(ALine, APattern, AOptions) do
      if TSecretFileChecks.IsSecretName(LMatch.Groups[1].Value) and
         TSecretFileChecks.IsPlaintextValue(LMatch.Groups[1].Value, LMatch.Groups[2].Value) then
        Exit(LMatch.Groups[1].Value);
  end;

begin
  var LTrim: string:= TrimLeft(ALine);
  if (LTrim = '') or CharInSet(LTrim[1], [';', '#']) or StartsStr('//', LTrim) or StartsStr('<!--', LTrim) then
    Exit('');
  Result:= Try1(JSON_PAIR, []);
  if Result = '' then Result:= Try1(XML_ELEMENT, []);
  if Result = '' then Result:= Try1(XML_ATTRIBUTE, []);
  if Result = '' then Result:= Try1(INI_PAIR, []);
  if Result = '' then Result:= Try1(CONN_PAIR, [roIgnoreCase]);
end;

class function TSecretFileChecks.ScanConfigText(const AFile, AText: string): TArray<TLintFinding>;
begin
  Result:= nil;
  var LLines: TArray<string>:= AText.Split([#13#10, #10, #13]);
  for var I: Integer:= 0 to High(LLines) do
  begin
    var LKey: string:= SecretKeyOfLine(LLines[I]);
    if LKey = '' then
      Continue;
    var F: TLintFinding:= Default(TLintFinding);
    F.RuleId:= RULE_SECRET_VALUE_IN_CONFIG;
    F.Severity:= SEV_WARNING;
    F.FilePath:= AFile;
    F.StartLine:= I + 1;
    F.StartCol:= 1;
    F.EndLine:= I + 1;
    F.EndCol:= Length(LLines[I]) + 1;
    F.Message:= Format(MSG_CONFIG, [LKey]);
    Result:= Result + [F];
  end;
end;

class function TSecretFileChecks.ScanConfigFile(const AFile: string): TArray<TLintFinding>;
begin
  Result:= nil;
  if not TFile.Exists(AFile) then
    Exit;
  if TFile.GetSize(AFile) > MAX_CONFIG_BYTES then
    Exit;
  var LBytes: TBytes:= TSourceFile.ReadAllBytes(AFile);
  var LEnc: TEncoding:= nil;
  var LSkip: Integer:= TEncoding.GetBufferEncoding(LBytes, LEnc, TEncoding.Default);
  Result:= ScanConfigText(AFile, LEnc.GetString(LBytes, LSkip, Length(LBytes) - LSkip));
end;

class function TSecretFileChecks.CheckSource(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;

  procedure Walk(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if N.NodeType = N_LITERAL then
    begin
      var LKey: string:= CmpText(ASrc, N);
      if (Length(LKey) >= 2) and (LKey[1] = '''') then
        LKey:= StringReplace(Copy(LKey, 2, Length(LKey) - 2), '''''', '''', [rfReplaceAll]);
      if IsSecretName(LKey) then
      begin
        var LFrom: Integer:= Max(0, Integer(N.StartByte) - KEY_LOOKBEHIND_BYTES);
        var LBefore: string:= TEncoding.UTF8.GetString(ASrc, LFrom, Integer(N.StartByte) - LFrom);
        var LAfter: string:= TEncoding.UTF8.GetString(ASrc, Integer(N.EndByte), Min(KEY_LOOKAHEAD_BYTES, Length(ASrc) - Integer(N.EndByte)));
        if TRegEx.IsMatch(LBefore, READ_BEFORE_KEY, [roIgnoreCase]) and not TRegEx.IsMatch(LAfter, ASSIGNED_KEY) then
          LOut.Add(CmpFinding(AFile, RULE_SECRET_READ_NOT_DECRYPTED, SEV_WARNING, Format(MSG_SOURCE, [LKey]), N, N));
      end;
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      Walk(N.NamedChild(I));
  end;

begin
  Result:= nil;
  var LCode: string:= TRegEx.Replace(TEncoding.UTF8.GetString(ASrc), COMMENTS_AND_STRINGS, ' ', [roSingleLine]);
  if TRegEx.IsMatch(LCode, DECRYPT_CALL, [roIgnoreCase]) then
    Exit;
  LOut:= TList<TLintFinding>.Create;
  try
    Walk(ARoot);
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

class procedure TV210SecretFilesRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_SECRET_VALUE_IN_CONFIG, 'security', SEV_WARNING, 'A line of a configuration file next to the ' +
    'sources (.ini, .json, .dproj, .env, .cfg, .config, .properties, .yaml) whose KEY names a secret (Password, Pwd, Secret, ' +
    'Token, ApiKey, PrivateKey ...) and whose value is plain text; a password in a connection string counts. Empty, ' +
    'placeholder, reference (${VAR}), encrypted or hashed values are not reported (CWE-798)', False));
  ADecls.Add(V151Rule(RULE_SECRET_READ_NOT_DECRYPTED, 'security', SEV_WARNING, 'A secret-named key (Password, Token, ApiKey ...) ' +
    'read from a file (ReadString, GetValue, Values[..]) in a unit that calls no decryption (decrypt, DPAPI, AES, cipher, ' +
    'base64): the file holds it in plain text (CWE-798)', False));
end;

class function TV210SecretFilesRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ((SameText(ACtx.NarrowRule, RULE_SECRET_READ_NOT_DECRYPTED) or ACtx.Cfg.IsEnabled(RULE_SECRET_READ_NOT_DECRYPTED)) and
          ACtx.Wants(RULE_SECRET_READ_NOT_DECRYPTED)) then
    Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TSecretFileChecks.CheckSource(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode);
end;

class function TV210SecretFilesRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@4c28 -- REVIEWED 2026-12-20 v210 N41: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV210SecretFilesRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@e97f -- REVIEWED 2026-12-20 v210 N41: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV210SecretFilesRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ACtx.Wants(RULE_SECRET_VALUE_IN_CONFIG) then
    Exit;
  for var LFile: string in TSonar4Checks.ConfigFilesBeside(ACtx.FilePaths, ACtx.ProjectPath) do
    Result:= Result + TSecretFileChecks.ScanConfigFile(LFile);
end;

end.
