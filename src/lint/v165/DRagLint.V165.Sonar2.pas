unit DRagLint.V165.Sonar2;

{ Wave v165 (1.65.0-alpha) lane S2a -- the Sonar parity rules C3 secret-literal-value and C5 catch-all-not-handled
  (PLAN-RULES-165 section C; INBOX-sonarqube-gaps items 3 and 4). Both read ONE unit's parse tree: no index, no
  library, no extractor fact. Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the lane
  line, the .dpr / .dproj entries, the HelpText and the registry entries -- see the lane report).

  secret-literal-value (CWE-798): a string literal whose VALUE has the shape of a well-known secret, whatever the
    name it is assigned to (hardcoded-credential keys on the NAME). Shapes: AWS access key id (AKIA / ASIA + 16),
    GitHub token (ghp_ gho_ ghu_ ghs_ ghr_ + 36, github_pat_), a PEM private-key header (-----BEGIN [RSA |EC |DSA |
    OPENSSH |PGP |ENCRYPTED ]PRIVATE KEY-----), Slack token (xox[baprs]-), Stripe live key (sk_live_ / rk_live_),
    Google API key (AIza + 35). A literal holding EXAMPLE or a run of one repeated character is a documentation
    placeholder and is not reported. The finding message never repeats the value. .pas only in 1.65.

  catch-all-not-handled (S1181): a handler `on E: Exception do <stmt>` (or `on Exception do`) whose statement holds
    no raise / Abort, never reads the exception variable and calls nothing that logs or reports (a name holding log,
    trace, report, debug, error, warn, handleexception, showexception, messagedlg, showmessage, messagebox, eureka,
    madexcept or outputdebugstring). An EMPTY handler body is left to try-except-swallowed, so one handler never gets
    two findings. Only the catch-all class Exception counts; a specific class (EAbort, EConvertError) does not. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a string literal whose value has the shape of a known secret.</summary>
  RULE_SECRET_LITERAL_VALUE = 'secret-literal-value';
  /// <summary>Rule id: an `on E: Exception do` handler that neither raises, logs nor uses the exception.</summary>
  RULE_CATCH_ALL_NOT_HANDLED = 'catch-all-not-handled';

type
  /// <summary>The two Sonar rules of lane S2a over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile (DRagLint.V165.Sonar2.pas), DRagLint.V169.Sonar4.TSonar4Checks.ScanConfigText (DRagLint.V169.Sonar4.pas)</para>
  /// <para>Used in units: DRagLint.V165.Sonar2, DRagLint.V169.Sonar4</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSonar2Checks = class
  public
    /// <summary>True when AValue (the decoded text of one string literal) has a known secret shape.</summary>
    /// <param name="AValue">Literal text, quotes removed.</param>
    /// <returns>True when secret-literal-value must fire; False for a documentation placeholder.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.Sonar2.TSonar2Checks.Check.Walk (DRagLint.V165.Sonar2.pas), DRagLint.V169.Sonar4.TSonar4Checks.ScanConfigText (DRagLint.V169.Sonar4.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Match/2, DRagLint.V165.Sonar2.HasRepeatedRun, System.StrUtils.ContainsText</para>
    /// <para>Returns: False; True</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
    /// <seealso cref="DRagLint.V165.Sonar2.HasRepeatedRun"/>
    /// <seealso cref="System.StrUtils.ContainsText"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TSonar2Checks.Check"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TSonar2Checks.HandlerIgnoresException"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsSecretShaped(const AValue: string): Boolean; static;
    /// <summary>True when an `on ... do` handler is a catch-all that does nothing with the exception.</summary>
    /// <param name="AHandlerText">Source text of the whole exceptionHandler node.</param>
    /// <returns>True when catch-all-not-handled must fire; False for a specific class, an empty body, a raise, a use of the variable or a logging call.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.Sonar2.TSonar2Checks.Check.Walk (DRagLint.V165.Sonar2.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Core.DelphiName.TNameRegEx.Match/3, DRagLint.V165.Sonar2.StripCommentsAndStrings, System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
    /// <para>Returns: False; True</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
    /// <seealso cref="DRagLint.V165.Sonar2.StripCommentsAndStrings"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function HandlerIgnoresException(const AHandlerText: string): Boolean; static;
    /// <summary>Runs the wanted rules over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="ASecret">Compute secret-literal-value.</param>
    /// <param name="ACatchAll">Compute catch-all-not-handled.</param>
    /// <returns>Findings in source order per rule; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile (DRagLint.V165.Sonar2.pas)</para>
    /// <para>Calls: CmpFinding, CmpText, DRagLint.V165.Sonar2.TSonar2Checks.Check.Walk, HandlerIgnoresException, IsSecretShaped, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.Sonar2.TSonar2Checks.Check.Walk"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TSonar2Checks.HandlerIgnoresException"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TSonar2Checks.IsSecretShaped"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
      ASecret, ACatchAll: Boolean): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v165 lane S2a; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165Sonar2Rules = class
  public
    /// <summary>Declares every rule id this lane may emit (secret-literal-value ON, catch-all-not-handled OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the rules this run enabled, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V165.Sonar2.TSonar2Checks.Check, DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TSonar2Checks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LSecret, LCatchAll)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TSonar2Checks.Check"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile.Enabled"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.Catalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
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
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.StrUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  SEV_WARNING = 'warning';
  N_LITERAL = 'literalString';
  N_HANDLER = 'exceptionHandler';
  SECRET_PATTERN = '\b(?:(?:AKIA|ASIA)[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{40,}' +
    '|xox[baprs]-[A-Za-z0-9-]{10,}|[sr]k_live_[A-Za-z0-9]{16,}|AIza[0-9A-Za-z_-]{35})\b' +
    '|-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP |ENCRYPTED )?PRIVATE KEY(?: BLOCK)?-----';
  SHORTEST_SECRET = 15;  { xoxb- and ten characters: no form of SECRET_PATTERN is shorter }
  HANDLER_PATTERN = '^on\s+(?:([A-Za-z_]\w*)\s*:\s*)?((?:[A-Za-z_]\w*\.)*Exception)\s+do\b(.*)$';
  HANDLED_NAME_PARTS: array[0..13] of string = ('log', 'trace', 'report', 'debug', 'error', 'warn', 'handleexception',
    'showexception', 'messagedlg', 'showmessage', 'messagebox', 'eureka', 'madexcept', 'outputdebugstring');
  MIN_REPEAT_RUN = 10;

{ Removes comments and string literals from a statement text, so a keyword inside either never counts. }
function StripCommentsAndStrings(const AText: string): string;
begin
  Result:= TRegEx.Replace(AText, '\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*|''(?:''''|[^''])*''', ' ', [roSingleLine]);
end;

{ True when AText holds a run of AMin or more copies of one character (a dummy value like AKIAXXXXXXXXXXXXXXXX). }
function HasRepeatedRun(const AText: string; AMin: Integer): Boolean;
begin
  var LRun: Integer:= 1;
  for var I: Integer:= 2 to Length(AText) do
  begin
    if AText[I] = AText[I - 1] then Inc(LRun) else LRun:= 1;
    if LRun >= AMin then Exit(True);
  end;
  Result:= False;
end;

class function TSonar2Checks.IsSecretShaped(const AValue: string): Boolean;
begin
  Result:= False;
  if Length(AValue) < SHORTEST_SECRET then Exit;
  var LMatch: TMatch:= TRegEx.Match(AValue, SECRET_PATTERN);
  if not LMatch.Success then Exit;
  if ContainsText(AValue, 'EXAMPLE') or HasRepeatedRun(LMatch.Value, MIN_REPEAT_RUN) then Exit;
  Result:= True;
end;

class function TSonar2Checks.HandlerIgnoresException(const AHandlerText: string): Boolean;
begin
  Result:= False;
  var LMatch: TMatch:= TRegEx.Match(Trim(AHandlerText), HANDLER_PATTERN, [roIgnoreCase, roSingleLine]);
  if not LMatch.Success then Exit;
  var LBody: string:= LowerCase(Trim(StripCommentsAndStrings(LMatch.Groups[3].Value)));
  if TRegEx.IsMatch(LBody, '^(?:begin\s+end\s*;?|;?)$') then Exit;
  if TRegEx.IsMatch(LBody, '\b(?:raise|abort)\b') then Exit;
  var LVar: string:= LowerCase(LMatch.Groups[1].Value);
  if (LVar <> '') and TRegEx.IsMatch(LBody, '\b' + LVar + '\b') then Exit;
  for var LPart: string in HANDLED_NAME_PARTS do
    if TRegEx.IsMatch(LBody, '\b' + LPart) then Exit; // leading word boundary: Dialog / Catalog no longer match 'log'
  Result:= True;
end;

class function TSonar2Checks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
  ASecret, ACatchAll: Boolean): TArray<TLintFinding>;

  procedure Walk(const N: TTSNode; AOut: TList<TLintFinding>);
  begin
    if N.IsNull then Exit;
    if ASecret and (N.NodeType = N_LITERAL) and IsSecretShaped(CmpText(ASrc, N)) then
      AOut.Add(CmpFinding(AFile, RULE_SECRET_LITERAL_VALUE, SEV_WARNING,
        'String literal has the shape of a secret (key, token or private key): keep it out of the source -- read it from the environment or a vault', N, N))
    else if ACatchAll and (N.NodeType = N_HANDLER) and HandlerIgnoresException(CmpText(ASrc, N)) then
      AOut.Add(CmpFinding(AFile, RULE_CATCH_ALL_NOT_HANDLED, SEV_WARNING,
        'Catch-all handler (on E: Exception) neither re-raises, logs nor uses the exception: log it, re-raise it, or catch a specific class', N, N));
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      Walk(N.NamedChild(I), AOut);
  end;

begin
  var LOut: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    Walk(ARoot, LOut);
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

class procedure TV165Sonar2Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_SECRET_LITERAL_VALUE, 'security', SEV_WARNING, 'A string literal whose VALUE has the shape of a ' +
    'known secret (AWS key id, GitHub / Slack / Stripe / Google token, PEM private key header), whatever the name it is ' +
    'assigned to. Documentation placeholders (EXAMPLE, a repeated character) are not reported', True));
  ADecls.Add(V151Rule(RULE_CATCH_ALL_NOT_HANDLED, 'bug-patterns', SEV_WARNING, '`on E: Exception do` whose statement neither ' +
    'raises, logs nor reads the exception. An empty handler is try-except-swallowed''s; a specific exception class is not reported', False));
end;

class function TV165Sonar2Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LSecret: Boolean:= Enabled(RULE_SECRET_LITERAL_VALUE);
  var LCatchAll: Boolean:= Enabled(RULE_CATCH_ALL_NOT_HANDLED);
  if not (LSecret or LCatchAll) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TSonar2Checks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LSecret, LCatchAll);
end;

class function TV165Sonar2Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@dba4 -- REVIEWED 2026-12-02 v165 S2a: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165Sonar2Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@be61 -- REVIEWED 2026-12-02 v165 S2a: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165Sonar2Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@bf80 -- REVIEWED 2026-12-02 v165 S2a: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
