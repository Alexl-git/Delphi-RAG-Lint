unit DRagLint.V166.RCE1;

{ Wave v166 (1.66.0-alpha) lane RC-E, first unit -- three research rules of PLAN-RULES-166 section 6. Every rule ships OFF.
  (RC-E.1 createprocess-unquoted-path / #19 was DROPPED: unsafe-shellexecute already reports both BAD lines of the
  plan's own fixture, so it would be a variant id -- see the lane report.) The rules read ONE unit's parse tree and
  the masked text of each routine: no index, no library, no extractor fact.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText).

  hardcoded-crypto-key (RC-E.3, CWE-321): a literal reaches a KEY position of THashSHA2/MD5/SHA1.GetHMAC (2nd argument),
    <X>.InitStr / <X>.Init (1st argument, X a TDCP_* object) or <X>.Key := (X a TIdHMAC* object). A key is a literal when
    it is a non-empty string literal, TEncoding.<x>.GetBytes('..') / BytesOf('..') of one, or an identifier bound to a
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
  /// <remarks>Stateless; class methods only. Never touches the index.</remarks>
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
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
      AWantKey, AWantRaise, AWantRegex: Boolean): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v166 lane RC-E, first unit; every method is called by TV151Dispatch.</summary>
  /// <remarks>Stateless; class methods only. A method that has nothing to check returns nil.</remarks>
  TV166RCE1Rules = class
  public
    /// <summary>Declares the three rule ids (all OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>Called ONCE at start-up; must not touch files or stores.</remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no rule of the unit is enabled or the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the unit has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the unit has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the unit has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.RegularExpressions
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V165.RCA
  , DRagLint.V166.RCE.Support
  ;

const
  SEV_WARNING = 'warning';
  SEV_HINT = 'hint';
  RX_OPTS = [roIgnoreCase];
  ALT_END = #1;
  RX_LITERAL = '^''((?:[^'']|'''')+)''$';
  RX_LITERAL_ANY = '^''((?:[^'']|'''')*)''$';
  RX_WRAPPED = '^(?:TEncoding\s*\.\s*\w+\s*\.\s*GetBytes|BytesOf|AnsiToBytes|RawByteString|UTF8Encode)\s*\(\s*(.+?)\s*\)$';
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
  { One regex group while the pattern scanner runs. }
  TReGroup = record
    Atomic: Boolean;
    HasQuant: Boolean;
    Cur: string;
    Alts: string;
  end;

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

{ The alternatives of a group are kept in one string, each followed by ALT_END. }
function HasDuplicate(const AAlts: string): Boolean;
begin
  Result := False;
  var LAlts: TArray<string> := AAlts.Split([ALT_END]);
  for var I: Integer := 0 to High(LAlts) do
    for var J: Integer := I + 1 to High(LAlts) do
      if (LAlts[I] <> '') and (LAlts[I] = LAlts[J]) then Exit(True);
end;

/// <summary>Decides whether a regular expression has nested unbounded repetition or a repeated duplicate alternative.</summary>
/// <param name="APattern">The pattern text (a decoded literal).</param>
/// <returns>True when the pattern can backtrack catastrophically in the two shapes the rule knows.</returns>
/// <remarks>Pure text scan, no regex engine run. Atomic groups and possessive quantifiers are never reported.</remarks>
function RceRegexIsRedos(const APattern: string): Boolean;  // dl:ok cyclomatic-complexity@8708 -- REVIEWED 2026-12-03 v166 RC-E: one pass over the pattern that owns the group stack; splitting it would only pass the stack around
begin
  Result := False;
  var LStack: TList<TReGroup> := TList<TReGroup>.Create;
  try
    LStack.Add(Default(TReGroup));
    var I: Integer := 1;
    var LLen: Integer := Length(APattern);
    while I <= LLen do
    begin
      var C: Char := APattern[I];
      var G: TReGroup := LStack[LStack.Count - 1];
      if C = '\' then
      begin
        G.Cur := G.Cur + Copy(APattern, I, 2);
        Inc(I, 2);
      end
      else if C = '[' then
      begin
        var J: Integer := I + 1;
        if (J <= LLen) and (APattern[J] = '^') then Inc(J);
        if (J <= LLen) and (APattern[J] = ']') then Inc(J);
        while (J <= LLen) and (APattern[J] <> ']') do
        begin
          if APattern[J] = '\' then Inc(J);
          Inc(J);
        end;
        G.Cur := G.Cur + Copy(APattern, I, J - I + 1);
        I := J + 1;
      end
      else if C = '(' then
      begin
        LStack[LStack.Count - 1] := G;
        var N: TReGroup := Default(TReGroup);
        Inc(I);
        if (I <= LLen) and (APattern[I] = '?') then
        begin
          N.Atomic := (I < LLen) and (APattern[I + 1] = '>');
          if (I < LLen) and (APattern[I + 1] = '<') and (I + 2 <= LLen) and not CharInSet(APattern[I + 2], ['=', '!']) then
            I := Pos('>', APattern, I) + 1
          else
            Inc(I, 2);
        end;
        LStack.Add(N);
        Continue;
      end
      else if (C = ')') and (LStack.Count > 1) then
      begin
        G.Alts := G.Alts + G.Cur + ALT_END;
        LStack.Delete(LStack.Count - 1);
        var P: TReGroup := LStack[LStack.Count - 1];
        var LRepeats: Boolean;
        var LUnbounded: Boolean;
        var LPossessive: Boolean;
        var LQLen: Integer;
        ReadQuantifier(APattern, I + 1, LRepeats, LUnbounded, LPossessive, LQLen);
        if (not G.Atomic) and (not LPossessive) then
        begin
          if G.HasQuant and LUnbounded then Exit(True);
          if LRepeats and HasDuplicate(G.Alts) then Exit(True);
        end;
        if LRepeats and not LPossessive then P.HasQuant := True;
        P.Cur := P.Cur + '(' + StringReplace(G.Alts, ALT_END, '|', [rfReplaceAll]) + ')';
        LStack[LStack.Count - 1] := P;
        Inc(I, 1 + LQLen);
        Continue;
      end
      else if C = '|' then
      begin
        G.Alts := G.Alts + G.Cur + ALT_END;
        G.Cur := '';
        Inc(I);
      end
      else if (C = '*') or (C = '+') or (C = '{') then
      begin
        var LRepeats: Boolean;
        var LUnbounded: Boolean;
        var LPossessive: Boolean;
        var LQLen: Integer;
        ReadQuantifier(APattern, I, LRepeats, LUnbounded, LPossessive, LQLen);
        if LQLen = 0 then
        begin
          G.Cur := G.Cur + C;
          Inc(I);
        end
        else
        begin
          if LRepeats and not LPossessive then G.HasQuant := True;
          G.Cur := G.Cur + Copy(APattern, I, LQLen);
          Inc(I, LQLen);
        end;
      end
      else
      begin
        G.Cur := G.Cur + C;
        Inc(I);
      end;
      LStack[LStack.Count - 1] := G;
    end;
  finally
    LStack.Free;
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
    'inside an except handler without passing E as the inner exception (use Exception.RaiseOuterException)', False));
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
