unit DRagLint.V166.RCE1;

{ Wave v166 (1.66.0-alpha) lane RC-E, first unit -- three research rules of PLAN-RULES-166 section 6. Every rule ships OFF.
  (RC-E.1 createprocess-unquoted-path / #19 was DROPPED: unsafe-shellexecute already reports both BAD lines of the
  plan's own fixture, so it would be a variant id. 2.6 brought the id back for CreateProcess / WinExec: DRagLint.V260.CreateProcQuote.) The rules read ONE unit's parse tree and
  the masked text of each routine: no index, no library, no extractor fact.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText).

  hardcoded-crypto-key (RC-E.3, CWE-321): a literal reaches a KEY position of THashSHA2/MD5/SHA1.GetHMAC (2nd argument),
    <X>.InitStr / <X>.Init (1st argument, X a TDCP_* object) or <X>.Key := (X a TIdHMAC* object). A key is a literal when
    it is a non-empty string literal, TEncoding.<x>.GetBytes('..') / BytesOf('..') / ToBytes('..') of one, or an identifier bound to a
    unit const with a string-literal value. IV arguments, empty literals and keys from parameters / fields / calls are
    not reported.
  raise-in-except-without-inner (RC-E.5): inside `on E: T do`, `raise <ctor>(..)` whose arguments read E.Message or
    E.ClassName but never pass E itself: the new exception loses the original (use Exception.RaiseOuterException).
  regex-redos-literal (RC-E.6, CWE-1333): a literal pattern given to TRegEx.Create / IsMatch / Match / Matches /
    Replace / Split, or assigned to TPerlRegEx.RegEx, with a quantified group that contains a quantifier and is itself
    repeated without bound (a+)+, or a repeated group with two identical alternatives (a|a)*. Atomic groups and
    possessive quantifiers are exempt; a pattern that is not one literal is not read. }
interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a literal key reaches an HMAC / cipher key argument.</summary>
  RULE_HARDCODED_CRYPTO_KEY = 'hardcoded-crypto-key';
  /// <summary>Rule id: a new exception raised in a handler from E.Message without E as inner exception.</summary>
  RULE_RAISE_WITHOUT_INNER = 'raise-in-except-without-inner';
  /// <summary>Rule id: a literal regular expression with nested or duplicated repetition.</summary>
  RULE_REGEX_REDOS = 'regex-redos-literal';

type
  /// <summary>The RC-E rules of the first unit over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile (DRagLint.V166.RCE1.pas)</para>
  /// <para>Used in units: DRagLint.V166.RCE1</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRce1Checks = class
  public
    /// <summary>Runs the three rules over one unit; a rule that is not wanted is skipped.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AWantKey">True to run hardcoded-crypto-key.</param>
    /// <param name="AWantRaise">True to run raise-in-except-without-inner.</param>
    /// <param name="AWantRegex">True to run regex-redos-literal.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile (DRagLint.V166.RCE1.pas)</para>
    /// <para>Calls: DRagLint.V151.CMP.Support.CmpText, DRagLint.V166.RCE.Support.RceRoutines, DRagLint.V166.RCE1.TRce1Run.Create, DRagLint.V166.RCE1.TRce1Run.Run</para>
    /// <para>Returns: LRun.Run(RceRoutines(ASrc, ARoot), AWantKey, AWantRaise, AWantRegex)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpText"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.RceRoutines"/>
    /// <seealso cref="DRagLint.V166.RCE1.TRce1Run.Create"/>
    /// <seealso cref="DRagLint.V166.RCE1.TRce1Run.Run"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
      AWantKey, AWantRaise, AWantRegex: Boolean): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v166 lane RC-E, first unit; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV166RCE1Rules = class
  public
    /// <summary>Declares the three rule ids (all OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no rule of the unit is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V166.RCE1.TRce1Checks.Check, DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TRce1Checks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LKey, LRaise, LRegex)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V166.RCE1.TRce1Checks.Check"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile.Enabled"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.Catalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the unit has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.Catalog"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the unit has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.Catalog"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the unit has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.Catalog"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.RCE1.TV166RCE1Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Math
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V165.RCA
  , DRagLint.V166.RCE.Support
  ;

const
  SEV_WARNING = 'warning';
  SEV_HINT = 'hint';
  RX_OPTS = [roIgnoreCase];
  RX_LITERAL = '^''((?:[^'']|'''')+)''$';
  RX_LITERAL_ANY = '^''((?:[^'']|'''')*)''$';
  RX_WRAPPED = '^(?:TEncoding\s*\.\s*\w+\s*\.\s*GetBytes|BytesOf|(?:IdGlobal\s*\.\s*)?ToBytes|AnsiToBytes|RawByteString|UTF8Encode)\s*\(\s*(.+?)\s*\)$';
  RX_HMAC = '\bTHash(?:SHA2|MD5|SHA1)\s*\.\s*GetHMAC(?:AsBytes)?\s*\(';
  RX_INIT = '\b(\w+)\s*\.\s*(?:InitStr|Init)\s*\(';
  RX_KEY_ASSIGN = '\b(\w+)\s*\.\s*Key\s*:=\s*';
  RX_ON = '\bon\s+(\w+)\s*:\s*[\w.]+\s+do\b';
  RX_RAISE = '\braise\s+';
  RX_TREGEX = '\bTRegEx\s*\.\s*(Create|IsMatch|Match|Matches|Replace|Split)\s*\(';
  RX_PERL = '\b(\w+)\s*\.\s*RegEx\s*:=\s*';
  HMAC_KEY_ARG = 1;
  MAX_BOUNDED_REPEAT = 1;
  MSG_KEY = 'A literal is used as a cryptographic key here: it ships in the binary and cannot be rotated -- read the key from protected storage';
  MSG_RAISE = 'raise builds a new exception from E.Message but drops E: the original type and stack are lost -- use Exception.RaiseOuterException(%s.Create(..)) or pass E as the inner exception';
  MSG_REGEX = 'The regular expression %s repeats a repeated group (or a group with two identical alternatives): a failing match backtracks exponentially (ReDoS, CWE-1333) -- make the inner part unambiguous or use an atomic group (?>..)';

type
  { The kind of one parsed regex item. }
  TRxKind = (rxChars, rxGroup, rxZero);

  { ASCII characters as two 64-bit halves, plus one flag that stands for every character above #127. }
  TRxSet = record
    Lo, Hi: UInt64;
    Wide: Boolean;
  end;

  { One parsed regex item: a character class, a group or a zero-width assertion, with its quantifier. }
  TRxItem = record
    Kind: TRxKind;
    Chars: TRxSet;                  // rxChars: the class; rxGroup: every character any of its items can match
    Alts: TArray<TArray<Integer>>;  // rxGroup: the alternatives as item indices
    AltText: TArray<string>;        // rxGroup: the source text of each alternative (duplicate check)
    Atomic: Boolean;                // (?>..)
    MinZero: Boolean;               // * ? {0,..}: the item may match nothing
    Repeats: Boolean;               // * + {n,m} with m > 1: more than one way to count
    Unbounded: Boolean;             // * + {n,}
    Possessive: Boolean;            // *+ ++ ?+ {..}+
  end;

  { One step of the path from a repeated group down to an inner repetition: the sequence and the item taken in it. }
  TRxFrame = record
    Seq: TArray<Integer>;
    Pos: Integer;
  end;

  { FP-F4 (1.67): parses one pattern into items, then decides whether an unbounded repeated group can split the same
    text into its iterations in more than one way. Owns its lists; one instance per pattern. }
  TRxScan = class
  private
    FPat: string;
    FPos: Integer;
    FItems: TList<TRxItem>;
    FFrames: TList<TRxFrame>;
    function Add(const AItem: TRxItem): Integer;
    class function NewChars(const ASet: TRxSet): TRxItem; static;
    function ParseAlts(out ATexts: TArray<string>): TArray<TArray<Integer>>;
    function ParseGroup: Integer;
    function ParseClass: TRxSet;
    function ParseEscape(AInClass: Boolean; out AKind: TRxKind): TRxSet;
    procedure ParseQuantifier(AIdx: Integer);
    function Compatible(AIdx: Integer; const ASet: TRxSet): Boolean;
    function PathCompatible(const ASet: TRxSet): Boolean;
    function Walk(const ASeq: TArray<Integer>): Boolean;
    function LoopIsAmbiguous(const AGroup: TRxItem): Boolean;
  public
    constructor Create(const APattern: string);
    destructor Destroy; override;
    function IsRedos: Boolean;
  end;

const
  RX_ALL_BITS = High(UInt64);
  RX_HALF = 64;
  RX_ASCII_TOP = 127;
  RX_POSIX_END = ':]';
  RX_COUNT = '^\{(\d+)(,(\d*))?\}';
  RX_HEX_BRACED = '^\{([0-9A-Fa-f]+)\}';
  RX_HEX_PLAIN = '^([0-9A-Fa-f]{1,2})';
  CH_BEL = 7;
  CH_BS = 8;
  CH_TAB = 9;
  CH_LF = 10;
  CH_FF = 12;
  CH_CR = 13;
  CH_ESC = 27;

{ The quantifier that starts at AIndex (1-based) in APattern.
  AUnbounded: star, plus or an open count; ARepeats: anything but a plain ? ; APossessive: followed by +; ALen: characters it takes. }
procedure ReadQuantifier(const APattern: string; AIndex: Integer; out ARepeats, AUnbounded, APossessive: Boolean; out ALen: Integer);
begin
  ARepeats := False;
  AUnbounded := False;
  APossessive := False;
  ALen := 0;
  if AIndex > Length(APattern) then Exit;
  var C: Char := APattern[AIndex];
  if (C = '*') or (C = '+') then
  begin
    ARepeats := True;
    AUnbounded := True;
    ALen := 1;
  end
  else if C = '?' then
    ALen := 1
  else if C = '{' then
  begin
    var M: TMatch := TRegEx.Match(Copy(APattern, AIndex, MaxInt), '^\{(\d+)(,(\d*))?\}');
    if not M.Success then Exit;
    ALen := M.Length;
    // TMatch.Groups leaves out trailing groups that did not take part: a plain repeat count has no Groups[2]
    // (reading it raised ERegularExpressionError and the lane skipped the whole unit -- INT-166).
    if (M.Groups.Count > 2) and M.Groups[2].Success then
    begin
      AUnbounded := M.Groups[3].Value = '';
      ARepeats := AUnbounded or (StrToIntDef(M.Groups[3].Value, 0) > MAX_BOUNDED_REPEAT);
    end;
  end;
  if ALen = 0 then Exit;
  var LNext: Integer := AIndex + ALen;
  if (LNext <= Length(APattern)) and (APattern[LNext] = '+') then
  begin
    APossessive := True;
    Inc(ALen);
  end
  else if (LNext <= Length(APattern)) and (APattern[LNext] = '?') then
    Inc(ALen);
end;

procedure SetAdd(var ASet: TRxSet; ACode: Integer);

begin
  if ACode > RX_ASCII_TOP then ASet.Wide := True
  else if ACode < RX_HALF then ASet.Lo := ASet.Lo or (UInt64(1) shl ACode)
  else ASet.Hi := ASet.Hi or (UInt64(1) shl (ACode - RX_HALF));
end;

procedure SetAddRange(var ASet: TRxSet; AFrom, ATo: Integer);
begin
  for var C: Integer := AFrom to Min(ATo, RX_ASCII_TOP) do SetAdd(ASet, C);
  if ATo > RX_ASCII_TOP then ASet.Wide := True;
end;

function SetAll: TRxSet;
begin
  Result.Lo := RX_ALL_BITS;
  Result.Hi := RX_ALL_BITS;
  Result.Wide := True;
end;

function SetUnion(const A, B: TRxSet): TRxSet;
begin
  Result.Lo := A.Lo or B.Lo;
  Result.Hi := A.Hi or B.Hi;
  Result.Wide := A.Wide or B.Wide;
end;

function SetMeets(const A, B: TRxSet): Boolean;
begin
  if ((A.Lo and B.Lo) or (A.Hi and B.Hi)) <> 0 then Exit(True);
  Result := A.Wide and B.Wide;
end;

function SetIsEmpty(const A: TRxSet): Boolean;
begin
  Result := (A.Lo = 0) and (A.Hi = 0) and not A.Wide;
end;

{ Everything not in ASet; the wide flag is always set (a negated class matches every non-ASCII character). }
function SetNot(const A: TRxSet): TRxSet;
begin
  Result.Lo := not A.Lo;
  Result.Hi := not A.Hi;
  Result.Wide := True;
end;

{ ASet with the other case of every ASCII letter added: the pattern may run with roIgnoreCase or (?i). }
function SetFold(const A: TRxSet): TRxSet;
begin
  Result := A;
  for var C: Integer := Ord('A') to Ord('Z') do
  begin
    var LPair: TRxSet := Default(TRxSet);
    SetAdd(LPair, C);
    SetAdd(LPair, C + Ord('a') - Ord('A'));
    if SetMeets(A, LPair) then Result := SetUnion(Result, LPair);
  end;
end;

{ The class of one shorthand letter (d w s h v and their upper-case complements); False for any other letter. }
function SetShorthand(ALetter: Char; out ASet: TRxSet): Boolean;
begin
  ASet := Default(TRxSet);
  Result := True;
  case ALetter of
    'd', 'D': SetAddRange(ASet, Ord('0'), Ord('9'));
    'w', 'W':
      begin
        SetAddRange(ASet, Ord('0'), Ord('9'));
        SetAddRange(ASet, Ord('A'), Ord('Z'));
        SetAddRange(ASet, Ord('a'), Ord('z'));
        SetAdd(ASet, Ord('_'));
        ASet.Wide := True;
      end;
    's', 'S':
      begin
        SetAddRange(ASet, CH_TAB, CH_CR);
        SetAdd(ASet, Ord(' '));
      end;
    'h', 'H':
      begin
        SetAdd(ASet, CH_TAB);
        SetAdd(ASet, Ord(' '));
      end;
    'v', 'V', 'R': SetAddRange(ASet, CH_LF, CH_CR);
  else
    Exit(False);
  end;
  if CharInSet(ALetter, ['D', 'W', 'S', 'H', 'V']) then ASet := SetNot(ASet);
end;

constructor TRxScan.Create(const APattern: string);
begin
  inherited Create;
  FPat := APattern;
  FPos := 1;
  FItems := TList<TRxItem>.Create;
  FFrames := TList<TRxFrame>.Create;
end;

destructor TRxScan.Destroy;
begin
  FFrames.Free;
  FItems.Free;
  inherited Destroy;
end;

function TRxScan.Add(const AItem: TRxItem): Integer;
begin
  Result := FItems.Add(AItem);
end;

class function TRxScan.NewChars(const ASet: TRxSet): TRxItem;
begin
  Result := Default(TRxItem);
  Result.Kind := rxChars;
  Result.Chars := ASet;
end;

{ The escape whose backslash is at FPos; FPos moves past it. AKind is rxZero for an assertion (\b \A \z ..), else rxChars. }
function TRxScan.ParseEscape(AInClass: Boolean; out AKind: TRxKind): TRxSet;
begin
  Result := Default(TRxSet);
  AKind := rxChars;
  Inc(FPos);
  if FPos > Length(FPat) then
  begin
    SetAdd(Result, Ord('\'));
    Exit;
  end;
  var C: Char := FPat[FPos];
  Inc(FPos);
  if SetShorthand(C, Result) then Exit;
  if (not AInClass) and CharInSet(C, ['b', 'B', 'A', 'z', 'Z', 'G', 'K']) then
  begin
    AKind := rxZero;
    Exit;
  end;
  if CharInSet(C, ['p', 'P', '1'..'9']) then
  begin
    var LProperty: Boolean := CharInSet(C, ['p', 'P']);
    if LProperty and (FPos <= Length(FPat)) and (FPat[FPos] = '{') then
      FPos := Max(FPos, Pos('}', FPat, FPos) + 1)
    else if LProperty then Inc(FPos);
    Exit(SetAll);
  end;
  if C = 'x' then
  begin
    var LHexRx: string := if (FPos <= Length(FPat)) and (FPat[FPos] = '{') then RX_HEX_BRACED else RX_HEX_PLAIN;
    var M: TMatch := TRegEx.Match(Copy(FPat, FPos, MaxInt), LHexRx);
    if M.Success then
    begin
      Inc(FPos, M.Length);
      SetAdd(Result, StrToIntDef('$' + M.Groups[1].Value, 0));
      Exit;
    end;
  end;
  case C of
    'n': SetAdd(Result, CH_LF);
    'r': SetAdd(Result, CH_CR);
    't': SetAdd(Result, CH_TAB);
    'f': SetAdd(Result, CH_FF);
    'e': SetAdd(Result, CH_ESC);
    'a': SetAdd(Result, CH_BEL);
    'b': SetAdd(Result, CH_BS);
  else
    SetAdd(Result, Ord(C));
  end;
end;

{ The bracket class whose [ is at FPos; FPos moves past its ]. }
function TRxScan.ParseClass: TRxSet;
begin
  Result := Default(TRxSet);
  Inc(FPos);
  var LNegate: Boolean := (FPos <= Length(FPat)) and (FPat[FPos] = '^');
  if LNegate then Inc(FPos);
  var LFirst: Boolean := True;
  while (FPos <= Length(FPat)) and ((FPat[FPos] <> ']') or LFirst) do
  begin
    LFirst := False;
    if (FPat[FPos] = '[') and (FPos < Length(FPat)) and (FPat[FPos + 1] = ':') and (Pos(RX_POSIX_END, FPat, FPos) > 0) then
    begin
      FPos := Pos(RX_POSIX_END, FPat, FPos) + Length(RX_POSIX_END);
      Result := SetUnion(Result, SetAll);
      Continue;
    end;
    if FPat[FPos] = '\' then
    begin
      var LKind: TRxKind;
      Result := SetUnion(Result, ParseEscape(True, LKind));
      Continue;
    end;
    var LCode: Integer := Ord(FPat[FPos]);
    Inc(FPos);
    if (FPos + 1 <= Length(FPat)) and (FPat[FPos] = '-') and (FPat[FPos + 1] <> ']') and (FPat[FPos + 1] <> '\') then
    begin
      SetAddRange(Result, LCode, Ord(FPat[FPos + 1]));
      Inc(FPos, 2);
    end
    else
      SetAdd(Result, LCode);
  end;
  if FPos <= Length(FPat) then Inc(FPos);
  Result := if LNegate then SetNot(Result) else SetFold(Result);
end;

{ The quantifier after item AIdx, if any; FPos moves past it. A quantifier on an assertion is read and ignored. }
procedure TRxScan.ParseQuantifier(AIdx: Integer);
begin
  if FPos > Length(FPat) then Exit;
  var C: Char := FPat[FPos];
  if not CharInSet(C, ['*', '+', '?', '{']) then Exit;
  var LRepeats, LUnbounded, LPossessive: Boolean;
  var LLen: Integer;
  ReadQuantifier(FPat, FPos, LRepeats, LUnbounded, LPossessive, LLen);
  if LLen = 0 then Exit;
  var LItem: TRxItem := FItems[AIdx];
  LItem.MinZero := (C = '*') or (C = '?') or ((C = '{') and TRegEx.Match(Copy(FPat, FPos, MaxInt), RX_COUNT).Groups[1].Value.Trim(['0']).IsEmpty);
  LItem.Repeats := LRepeats;
  LItem.Unbounded := LUnbounded;
  LItem.Possessive := LPossessive;
  if LItem.Kind <> rxZero then FItems[AIdx] := LItem;
  Inc(FPos, LLen);
end;

{ The group whose ( is at FPos; FPos moves past its ). Lookarounds are zero-width items, (?flags) adds nothing (-1). }
function TRxScan.ParseGroup: Integer;
begin
  var LItem: TRxItem := Default(TRxItem);
  LItem.Kind := rxGroup;
  Inc(FPos);
  if (FPos <= Length(FPat)) and (FPat[FPos] = '?') then
  begin
    var LNext: Char := if FPos < Length(FPat) then FPat[FPos + 1] else #0;
    var LThird: Char := if FPos + 1 < Length(FPat) then FPat[FPos + 2] else #0;
    if LNext = '#' then
    begin
      FPos := Max(FPos, Pos(')', FPat, FPos) + 1);
      Exit(-1);
    end;
    if CharInSet(LNext, ['=', '!']) or ((LNext = '<') and CharInSet(LThird, ['=', '!'])) then LItem.Kind := rxZero;
    LItem.Atomic := LNext = '>';
    var M: TMatch := TRegEx.Match(Copy(FPat, FPos, MaxInt), '^\?(?:[:>|=!]|<[=!]|P?<[^>]*>|''[^'']*''|[a-zA-Z-]*[:)])');
    if not M.Success then Inc(FPos)
    else if M.Value.EndsWith(')') then
    begin
      Inc(FPos, M.Length);
      Exit(-1);
    end
    else Inc(FPos, M.Length);
  end;
  LItem.Alts := ParseAlts(LItem.AltText);
  if FPos <= Length(FPat) then Inc(FPos);
  for var LAlt: TArray<Integer> in LItem.Alts do
    for var I: Integer in LAlt do LItem.Chars := SetUnion(LItem.Chars, FItems[I].Chars);
  if LItem.Kind = rxZero then LItem.Chars := Default(TRxSet);
  Result := Add(LItem);
end;

{ The alternatives from FPos up to the ) that closes them (not consumed) or the end of the pattern. }
function TRxScan.ParseAlts(out ATexts: TArray<string>): TArray<TArray<Integer>>;
begin
  Result := nil;
  ATexts := nil;
  var LSeq: TArray<Integer> := nil;
  var LStart: Integer := FPos;
  while (FPos <= Length(FPat)) and (FPat[FPos] <> ')') do
  begin
    var C: Char := FPat[FPos];
    var LIdx: Integer;
    var LSet: TRxSet := Default(TRxSet);
    if C = '|' then
    begin
      Result := Result + [LSeq];
      ATexts := ATexts + [Copy(FPat, LStart, FPos - LStart)];
      LSeq := nil;
      Inc(FPos);
      LStart := FPos;
      Continue;
    end;
    if C = '(' then LIdx := ParseGroup
    else if C = '[' then LIdx := Add(NewChars(ParseClass))
    else if C = '\' then
    begin
      var LKind: TRxKind;
      LSet := ParseEscape(False, LKind);
      var LItem: TRxItem := NewChars(LSet);
      LItem.Kind := LKind;
      LItem.MinZero := LKind = rxZero;
      LIdx := Add(LItem);
    end
    else if (C = '^') or (C = '$') then
    begin
      var LItem: TRxItem := Default(TRxItem);
      LItem.Kind := rxZero;
      LItem.MinZero := True;
      Inc(FPos);
      LIdx := Add(LItem);
    end
    else
    begin
      if C = '.' then LSet := SetAll else SetAdd(LSet, Ord(C));
      Inc(FPos);
      LIdx := Add(NewChars(SetFold(LSet)));
    end;
    if LIdx < 0 then Continue;
    ParseQuantifier(LIdx);
    LSeq := LSeq + [LIdx];
  end;
  Result := Result + [LSeq];
  ATexts := ATexts + [Copy(FPat, LStart, FPos - LStart)];
end;

{ Item AIdx can match some (possibly empty) text made only of characters in ASet. }
function TRxScan.Compatible(AIdx: Integer; const ASet: TRxSet): Boolean;
begin
  var LItem: TRxItem := FItems[AIdx];
  if LItem.MinZero or (LItem.Kind = rxZero) then Exit(True);
  if LItem.Kind = rxChars then Exit(SetMeets(LItem.Chars, ASet));
  for var LAlt: TArray<Integer> in LItem.Alts do
  begin
    Result := True;
    for var I: Integer in LAlt do
      if not Compatible(I, ASet) then Result := False;
    if Result then Exit;
  end;
  Result := False;
end;

{ Every item beside the path (FFrames) can be crossed with characters of ASet: the text a repetition of ASet takes can
  also run from that repetition to the end of the loop body, round the loop and back. }
function TRxScan.PathCompatible(const ASet: TRxSet): Boolean;
begin
  for var LFrame: TRxFrame in FFrames do
    for var K: Integer := 0 to High(LFrame.Seq) do
      if (K <> LFrame.Pos) and not Compatible(LFrame.Seq[K], ASet) then Exit(False);
  Result := True;
end;

{ True when some repetition below ASeq (atomic groups and possessive items not entered) is ambiguous against the loop. }
function TRxScan.Walk(const ASeq: TArray<Integer>): Boolean;
begin
  Result := False;
  for var P: Integer := 0 to High(ASeq) do
  begin
    var LFrame: TRxFrame;
    LFrame.Seq := ASeq;
    LFrame.Pos := P;
    FFrames.Add(LFrame);
    try
      var LItem: TRxItem := FItems[ASeq[P]];
      if (LItem.Kind <> rxZero) and LItem.Repeats and (not LItem.Possessive) and (not SetIsEmpty(LItem.Chars)) and
        PathCompatible(LItem.Chars) then Exit(True);
      if (LItem.Kind = rxGroup) and (not LItem.Atomic) and (not LItem.Possessive) then
        for var LAlt: TArray<Integer> in LItem.Alts do
          if Walk(LAlt) then Exit(True);
    finally
      FFrames.Delete(FFrames.Count - 1);
    end;
  end;
end;

{ An unbounded loop AGroup is ambiguous when an inner repetition R can take a run of its own characters that could
  equally be read as R ending, the rest of the body, the next iteration's start and R again (a+)+, (\w+\s?)*, ((a+)a)+.
  A body whose repetitions are fenced off by characters they cannot take, (\.\w+)* or (\s*,\s*\w+)*, is linear. }
function TRxScan.LoopIsAmbiguous(const AGroup: TRxItem): Boolean;
begin
  Result := False;
  for var LAlt: TArray<Integer> in AGroup.Alts do
    if Walk(LAlt) then Exit(True);
end;

function TRxScan.IsRedos: Boolean;
begin
  Result := False;
  while FPos <= Length(FPat) do
  begin
    var LTexts: TArray<string>;
    ParseAlts(LTexts);
    if FPos <= Length(FPat) then Inc(FPos);
  end;
  for var LItem: TRxItem in FItems do
  begin
    if (LItem.Kind <> rxGroup) or LItem.Atomic or LItem.Possessive or (not LItem.Repeats) then Continue;
    for var I: Integer := 0 to High(LItem.AltText) do
      for var J: Integer := I + 1 to High(LItem.AltText) do
        if (LItem.AltText[I] <> '') and (LItem.AltText[I] = LItem.AltText[J]) then Exit(True);
    if LItem.Unbounded and LoopIsAmbiguous(LItem) then Exit(True);
  end;
end;

/// <summary>Decides whether a regular expression has an ambiguous unbounded loop or a repeated duplicate alternative.</summary>
/// <param name="APattern">The pattern text (a decoded literal).</param>
/// <returns>True when the pattern can backtrack catastrophically in the two shapes the rule knows: an unbounded group
/// whose inner repetition can also take the text around it in the loop body ((a+)+, (\w+\s?)*, ((a+)a)+), or a
/// repeated group with two identical alternatives ((a|a)*).</returns>
/// <remarks>Pure text scan, no regex engine run. Atomic groups and possessive quantifiers are never reported. FP-F4
/// (1.67): a repeated group whose inner repetitions are fenced off by characters they cannot take ((\.\w+)*) is linear
/// and is no longer reported (MEASURE-ON: 11 of 12 DL samples).</remarks>
function RceRegexIsRedos(const APattern: string): Boolean;
begin
  var LScan: TRxScan := TRxScan.Create(APattern);
  try
    Result := LScan.IsRedos;
  finally
    LScan.Free;
  end;
end;
type
  { One run of the rules over one unit. }
  TRce1Run = class
  private
    FFile: string;
    FUnitRaw: string;
    FOut: TList<TLintFinding>;
    function IsLiteralKey(const AArg: string): Boolean;
    function TypeOf(const ARoutine: TRceRoutine; const AName: string): string;
    procedure Report(const ARoutine: TRceRoutine; AOffset: Integer; const ARule, ASev, AMsg: string);
    procedure CheckKeyArg(const ARoutine: TRceRoutine; AOffset: Integer; const ASpan: TRceSpan);
    procedure CheckCrypto(const ARoutine: TRceRoutine);
    procedure CheckRaise(const ARoutine: TRceRoutine);
    procedure CheckRegexArg(const ARoutine: TRceRoutine; AOffset: Integer; const ASpan: TRceSpan);
    procedure CheckRegex(const ARoutine: TRceRoutine);
  public
    constructor Create(const AFile, AUnitRaw: string);
    destructor Destroy; override;
    function Run(const ARoutines: TArray<TRceRoutine>; AWantKey, AWantRaise, AWantRegex: Boolean): TArray<TLintFinding>;
  end;

constructor TRce1Run.Create(const AFile, AUnitRaw: string);
begin
  inherited Create;
  FFile := AFile;
  FUnitRaw := AUnitRaw;
  FOut := TList<TLintFinding>.Create;
end;

destructor TRce1Run.Destroy;
begin
  FOut.Free;
  inherited Destroy;
end;

procedure TRce1Run.Report(const ARoutine: TRceRoutine; AOffset: Integer; const ARule, ASev, AMsg: string);
begin
  FOut.Add(RceFinding(FFile, ARule, ASev, AMsg, RceLine(ARoutine, AOffset)));
end;

{ A key expression that is a literal: 'x', TEncoding.UTF8.GetBytes('x'), or a unit const bound to a string literal. }
function TRce1Run.IsLiteralKey(const AArg: string): Boolean;
begin
  var LArg: string := Trim(AArg);
  if TRegEx.IsMatch(LArg, RX_LITERAL) then Exit(True);
  var MW: TMatch := TRegEx.Match(LArg, RX_WRAPPED, RX_OPTS);
  if MW.Success then LArg := Trim(MW.Groups[1].Value);
  if TRegEx.IsMatch(LArg, RX_LITERAL) then Exit(True);
  Result := TRegEx.IsMatch(LArg, '^[A-Za-z_]\w*$') and
    TRegEx.IsMatch(FUnitRaw, '(?<![\w.:])' + TRegEx.Escape(LArg) + '\s*(?::\s*\w+\s*)?=\s*''(?:[^'']|'''')+''\s*;', RX_OPTS);
end;

{ The declared type of a name: a local or parameter first, then a unit-level field or variable. }
function TRce1Run.TypeOf(const ARoutine: TRceRoutine; const AName: string): string;
begin
  Result := RceDeclType(ARoutine.Decl, AName);
  if Result = '' then Result := RceDeclType(MaskCode(FUnitRaw), AName);
end;

procedure TRce1Run.CheckKeyArg(const ARoutine: TRceRoutine; AOffset: Integer; const ASpan: TRceSpan);
begin
  if IsLiteralKey(RceCopy(ARoutine.Body, ASpan)) then Report(ARoutine, AOffset, RULE_HARDCODED_CRYPTO_KEY, SEV_WARNING, MSG_KEY);
end;

procedure TRce1Run.CheckCrypto(const ARoutine: TRceRoutine);
begin
  for var M: TMatch in TRegEx.Matches(ARoutine.Masked, RX_HMAC, RX_OPTS) do
  begin
    var LOpen: Integer := M.Index + M.Length - 1;
    var LArgs: TArray<TRceSpan> := RceArgs(ARoutine.Masked, LOpen, RceClose(ARoutine.Masked, LOpen));
    if Length(LArgs) > HMAC_KEY_ARG then CheckKeyArg(ARoutine, M.Index, LArgs[HMAC_KEY_ARG]);
  end;
  for var M: TMatch in TRegEx.Matches(ARoutine.Masked, RX_INIT, RX_OPTS) do
  begin
    if not TRegEx.IsMatch(TypeOf(ARoutine, M.Groups[1].Value), '^TDCP_\w+', RX_OPTS) then Continue;
    var LOpen: Integer := M.Index + M.Length - 1;
    var LArgs: TArray<TRceSpan> := RceArgs(ARoutine.Masked, LOpen, RceClose(ARoutine.Masked, LOpen));
    if Length(LArgs) > 0 then CheckKeyArg(ARoutine, M.Index, LArgs[0]);
  end;
  for var M: TMatch in TRegEx.Matches(ARoutine.Masked, RX_KEY_ASSIGN, RX_OPTS) do
  begin
    if not TRegEx.IsMatch(TypeOf(ARoutine, M.Groups[1].Value), '^TIdHMAC\w*', RX_OPTS) then Continue;
    var LStart: Integer := M.Index + M.Length;
    var LSpan: TRceSpan;
    LSpan.First := LStart;
    LSpan.Last := RceStmtEnd(ARoutine.Masked, LStart);
    CheckKeyArg(ARoutine, M.Index, LSpan);
  end;
end;

procedure TRce1Run.CheckRaise(const ARoutine: TRceRoutine);
begin
  var LDone: THashSet<Integer> := THashSet<Integer>.Create;
  try
    for var MO: TMatch in TRegEx.Matches(ARoutine.Masked, RX_ON, RX_OPTS) do
    begin
      var LVar: string := TRegEx.Escape(MO.Groups[1].Value);
      var LFrom: Integer := MO.Index + MO.Length;
      var LTo: Integer := RceStmtEnd(ARoutine.Masked, LFrom);
      var LHandler: string := Copy(ARoutine.Masked, LFrom, LTo - LFrom + 1);
      for var MR: TMatch in TRegEx.Matches(LHandler, RX_RAISE, RX_OPTS) do
      begin
        var LAt: Integer := LFrom + MR.Index - 1;
        var LExpr: string := Copy(ARoutine.Masked, LAt + MR.Length, RceStmtEnd(ARoutine.Masked, LAt + MR.Length) - (LAt + MR.Length) + 1);
        if not TRegEx.IsMatch(LExpr, '^[\w.]+\s*\(') then Continue;
        if not TRegEx.IsMatch(LExpr, '\b' + LVar + '\s*\.\s*(?:Message|ClassName)\b', RX_OPTS) then Continue;
        if TRegEx.IsMatch(LExpr, '\b' + LVar + '\b(?!\s*\.)', RX_OPTS) then Continue;
        if LDone.Add(LAt) then
          Report(ARoutine, LAt, RULE_RAISE_WITHOUT_INNER, SEV_HINT, Format(MSG_RAISE, [MO.Groups[1].Value]));
      end;
    end;
  finally
    LDone.Free;
  end;
end;

procedure TRce1Run.CheckRegexArg(const ARoutine: TRceRoutine; AOffset: Integer; const ASpan: TRceSpan);
begin
  var M: TMatch := TRegEx.Match(Trim(RceCopy(ARoutine.Body, ASpan)), RX_LITERAL_ANY);
  if not M.Success then Exit;
  var LPattern: string := StringReplace(M.Groups[1].Value, '''''', '''', [rfReplaceAll]);
  if RceRegexIsRedos(LPattern) then
    Report(ARoutine, AOffset, RULE_REGEX_REDOS, SEV_WARNING, Format(MSG_REGEX, [LPattern]));
end;

procedure TRce1Run.CheckRegex(const ARoutine: TRceRoutine);
begin
  for var M: TMatch in TRegEx.Matches(ARoutine.Masked, RX_TREGEX, RX_OPTS) do
  begin
    var LOpen: Integer := M.Index + M.Length - 1;
    var LArgs: TArray<TRceSpan> := RceArgs(ARoutine.Masked, LOpen, RceClose(ARoutine.Masked, LOpen));
    var LIndex: Integer := Ord(not SameText(M.Groups[1].Value, 'Create'));
    if Length(LArgs) > LIndex then CheckRegexArg(ARoutine, M.Index, LArgs[LIndex]);
  end;
  for var M: TMatch in TRegEx.Matches(ARoutine.Masked, RX_PERL, RX_OPTS) do
  begin
    if not SameText(TypeOf(ARoutine, M.Groups[1].Value), 'TPerlRegEx') then Continue;
    var LStart: Integer := M.Index + M.Length;
    var LSpan: TRceSpan;
    LSpan.First := LStart;
    LSpan.Last := RceStmtEnd(ARoutine.Masked, LStart);
    CheckRegexArg(ARoutine, M.Index, LSpan);
  end;
end;

function TRce1Run.Run(const ARoutines: TArray<TRceRoutine>; AWantKey, AWantRaise, AWantRegex: Boolean): TArray<TLintFinding>;
begin
  for var R: TRceRoutine in ARoutines do
  begin
    if AWantKey then CheckCrypto(R);
    if AWantRaise then CheckRaise(R);
    if AWantRegex then CheckRegex(R);
  end;
  Result := FOut.ToArray;
end;

class function TRce1Checks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
  AWantKey, AWantRaise, AWantRegex: Boolean): TArray<TLintFinding>;
begin
  var LRun: TRce1Run := TRce1Run.Create(AFile, CmpText(ASrc, ARoot));
  try
    Result := LRun.Run(RceRoutines(ASrc, ARoot), AWantKey, AWantRaise, AWantRegex);
  finally
    LRun.Free;
  end;
end;

class procedure TV166RCE1Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_HARDCODED_CRYPTO_KEY, 'security', SEV_WARNING, 'A literal (or a const bound to one) used as the key of an HMAC ' +
    'or of a DCP / Indy cipher: the key ships in the binary. IVs and keys from parameters, fields or calls are not reported', False));
  ADecls.Add(V151Rule(RULE_RAISE_WITHOUT_INNER, 'bug-patterns', SEV_HINT, 'raise of a new exception built from E.Message / E.ClassName ' +
    'inside an except handler without passing E as the inner exception (use Exception.RaiseOuterException)', True));
  ADecls.Add(V151Rule(RULE_REGEX_REDOS, 'security', SEV_WARNING, 'A literal regular expression with a repeated group that contains a ' +
    'repetition, or a repeated group with two identical alternatives (catastrophic backtracking, CWE-1333). Atomic groups and possessive ' +
    'quantifiers are exempt', False));
end;

class function TV166RCE1Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result := (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result := nil;
  var LKey: Boolean := Enabled(RULE_HARDCODED_CRYPTO_KEY);
  var LRaise: Boolean := Enabled(RULE_RAISE_WITHOUT_INNER);
  var LRegex: Boolean := Enabled(RULE_REGEX_REDOS);
  if not (LKey or LRaise or LRegex) then Exit;
  var LParsed: TParsedFile := TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result := TRce1Checks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LKey, LRaise, LRegex);
end;

class function TV166RCE1Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@19e1 -- REVIEWED 2026-12-03 v166 RC-E: fixed TV151 frame hook signature; the unit has no check here
begin
  Result := nil;
end;

class function TV166RCE1Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@6bbe -- REVIEWED 2026-12-03 v166 RC-E: fixed TV151 frame hook signature; the unit has no check here
begin
  Result := nil;
end;

class function TV166RCE1Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@dec1 -- REVIEWED 2026-12-03 v166 RC-E: fixed TV151 frame hook signature; the unit has no check here
begin
  Result := nil;
end;

end.
