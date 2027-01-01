unit DRagLint.V164.Sonar;

{ Wave v164 (1.64.0-alpha) lane S1 -- the Sonar parity rules C1 sql-injection-format and C2 weak-tls-version
  (PLAN-RULES-165 section C). Both read ONE unit's parse tree: no index, no library, no extractor fact.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the lane line, the .dpr / .dproj
  entries, the RuleCatalog rows and the HelpText -- see the lane report).

  sql-injection-format (CWE-89): `Format('select .. where a = %s', [X])` handed to an SQL sink -- the right-hand
    side of `<q>.SQL.Text :=` / `<q>.CommandText :=`, or an argument of `.SQL.Add`, `.SQL.Append`, `.Open`,
    `.ExecSQL`, `.Execute`, `.ExecuteSQL`, `.Exec`. The format string must be a literal that looks like a
    statement (a leading verb AND a clause keyword, as sql-injection-concat requires) and must hold a `%s`
    specifier. NOT reported: only numeric specifiers (%d %f ... cannot carry text); every `%s` sitting right
    after an identifier quote (" [ `) -- an identifier position has no parameterized form; every value
    argument, in every operand of its + chain, a literal, an ALL_CAPS named constant or wrapped in QuotedStr /
    AnsiQuotedStr / IntToStr / FloatToStr (a quoted or numeric value). A statement held in a variable first (S := Format(..); Q.SQL.Text := S) is not followed.

  weak-tls-version (CWE-327): a protocol version older than TLS 1.2 enabled on a TLS client:
    `<c>.SSLOptions.Method :=`, `<c>.SSLOptions.SSLVersions :=` (Indy), `<c>.SecureProtocols :=`
    (THTTPClient / TNetHTTPClient), or `.SSLVersions.Add(..)` with SSLv2, SSLv3, TLS 1.0 or TLS 1.1. A set that
    lists a weak version beside strong ones still fires (the weak one is enabled). sslvSSLv23 (negotiate) is
    not reported. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: Format() with a %s value handed to an SQL sink.</summary>
  RULE_SQL_INJECTION_FORMAT = 'sql-injection-format';
  /// <summary>Rule id: a protocol older than TLS 1.2 enabled on a TLS client.</summary>
  RULE_WEAK_TLS_VERSION = 'weak-tls-version';

type
  /// <summary>The two Sonar rules over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V164.Sonar.TSonarRun.CheckTls (DRagLint.V164.Sonar.pas), DRagLint.V164.Sonar.TSonarRun.FormatCallInjectable (DRagLint.V164.Sonar.pas), DRagLint.V164.Sonar.TV164SonarRules.CheckFile (DRagLint.V164.Sonar.pas)</para>
  /// <para>Used in units: DRagLint.V164.Sonar</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSonarChecks = class
  public
    /// <summary>True when ASql is a statement text that is not provably safe once %s values are spliced in.</summary>
    /// <param name="AFormat">The decoded format-string literal (quotes removed, '' folded).</param>
    /// <param name="AValueArgs">The top-level elements of the Format array argument, source text.</param>
    /// <returns>True when sql-injection-format must fire for this Format call.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.Sonar.TSonarRun.FormatCallInjectable (DRagLint.V164.Sonar.pas)</para>
    /// <para>Calls: DRagLint.V164.Sonar.IsSafeValue, DRagLint.V164.Sonar.LooksLikeSql, DRagLint.V164.Sonar.ScanSpecifiers</para>
    /// <para>Returns: False</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.Sonar.IsSafeValue"/>
    /// <seealso cref="DRagLint.V164.Sonar.LooksLikeSql"/>
    /// <seealso cref="DRagLint.V164.Sonar.ScanSpecifiers"/>
    /// <seealso cref="DRagLint.V164.Sonar.TSonarChecks.Check"/>
    /// <seealso cref="DRagLint.V164.Sonar.TSonarChecks.NamesWeakProtocol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FormatIsInjectable(const AFormat: string; const AValueArgs: TArray<string>): Boolean; static;
    /// <summary>True when AText (an assigned set / enum / call argument) names a protocol older than TLS 1.2.</summary>
    /// <param name="AText">Source text of the right-hand side or the argument.</param>
    /// <returns>True when SSLv2, SSLv3, TLS 1.0 or TLS 1.1 is named.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.Sonar.TSonarRun.CheckTls (DRagLint.V164.Sonar.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.Encoding.IsNameChar, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: False</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Encoding.IsNameChar"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.V164.Sonar.TSonarChecks.Check"/>
    /// <seealso cref="DRagLint.V164.Sonar.TSonarChecks.FormatIsInjectable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NamesWeakProtocol(const AText: string): Boolean; static;
    /// <summary>Runs the wanted Sonar rules over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AFormat">Compute sql-injection-format.</param>
    /// <param name="ATls">Compute weak-tls-version.</param>
    /// <returns>Findings in source order per rule; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.Sonar.TV164SonarRules.CheckFile (DRagLint.V164.Sonar.pas)</para>
    /// <para>Calls: DRagLint.V164.Sonar.TSonarRun.Create, DRagLint.V164.Sonar.TSonarRun.Run</para>
    /// <para>Returns: LRun.Run(AFormat, ATls)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.Sonar.TSonarRun.Create"/>
    /// <seealso cref="DRagLint.V164.Sonar.TSonarRun.Run"/>
    /// <seealso cref="DRagLint.V164.Sonar.TSonarChecks.FormatIsInjectable"/>
    /// <seealso cref="DRagLint.V164.Sonar.TSonarChecks.NamesWeakProtocol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
      AFormat, ATls: Boolean): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v164 lane S1; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV164SonarRules = class
  public
    /// <summary>Declares every rule id this lane may emit (both ON by default, severity warning).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the Sonar rules this run enabled, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no Sonar rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V164.Sonar.TSonarChecks.Check, DRagLint.V164.Sonar.TV164SonarRules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TSonarChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LFormat, LTls)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V164.Sonar.TSonarChecks.Check"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckFile.Enabled"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.Catalog"/>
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
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckProject"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckProject"/>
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
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.Sonar.TV164SonarRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Math
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  CATEGORY = 'security';
  SEVERITY = 'warning';
  N_ASSIGN = 'assignment';
  N_CALL = 'exprCall';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  SQL_VERBS: array[0..4] of string = ('select', 'insert', 'update', 'delete', 'execute');
  SQL_CLAUSES: array[0..8] of string = (' from ', ' values', ' set ', ' where ', ' into ', ' join ', ' order by ',
    ' group by ', ' select ');
  SQL_ASSIGN_SINKS: array[0..1] of string = ('.sql.text', '.commandtext');
  SQL_CALL_SINKS: array[0..7] of string = ('.sql.add', '.sql.append', '.open', '.execsql', '.execute',
    '.executesql', '.exec', '.opensql');
  SAFE_VALUE_WRAPPERS: array[0..4] of string = ('quotedstr(', 'ansiquotedstr(', 'inttostr(', 'floattostr(', 'int64tostr(');
  CONST_NAME_RX = '^[A-Z][A-Z0-9]*(_[A-Z0-9]+)+$';  // the name of a declared constant by convention, as in sql-injection-concat
  IDENT_QUOTES = '"[`';
  TLS_ASSIGN_SINKS: array[0..2] of string = ('.ssloptions.method', '.ssloptions.sslversions', '.secureprotocols');
  TLS_CALL_SINKS: array[0..1] of string = ('.sslversions.add', '.ssloptions.sslversions.add');
  WEAK_TOKENS: array[0..7] of string = ('sslvsslv2', 'sslvsslv3', 'sslvtlsv1', 'sslvtlsv1_1', 'ssl2', 'ssl3', 'tls1',
    'tls11');

{ Source text of a node, blanks folded to nothing, lower case: the form every sink / token test reads. }
function Squeezed(const ASrc: TBytes; const N: TTSNode): string;
begin
  Result:= LowerCase(CmpText(ASrc, N));
  Result:= StringReplace(StringReplace(StringReplace(StringReplace(Result, ' ', '', [rfReplaceAll]),
    #9, '', [rfReplaceAll]), #13, '', [rfReplaceAll]), #10, '', [rfReplaceAll]);
end;

function EndsWithAny(const AText: string; const ASuffixes: array of string): Boolean;
begin
  for var S: string in ASuffixes do
    if AText.EndsWith(S) then Exit(True);
  Result:= False;
end;

{ Splits the text between the outer pair of brackets of AText (open char at AOpen) into top-level elements. }
function SplitTop(const AText: string; AOpen: Integer): TArray<string>;
begin
  var LList: TList<string>:= TList<string>.Create;
  try
    var LDepth: Integer:= 0;
    var LInStr: Boolean:= False;
    var LStart: Integer:= AOpen + 1;
    for var I: Integer:= AOpen to Length(AText) do
    begin
      var C: Char:= AText[I];
      if C = '''' then LInStr:= not LInStr
      else if LInStr then Continue
      else if CharInSet(C, ['(', '[']) then Inc(LDepth)
      else if CharInSet(C, [')', ']']) then
      begin
        Dec(LDepth);
        if LDepth = 0 then
        begin
          if I > LStart then LList.Add(Trim(Copy(AText, LStart, I - LStart)));
          Break;
        end;
      end
      else if (C = ',') and (LDepth = 1) then
      begin
        LList.Add(Trim(Copy(AText, LStart, I - LStart)));
        LStart:= I + 1;
      end;
    end;
    Result:= LList.ToArray;
  finally
    LList.Free;
  end;
end;

{ Decodes a Pascal string literal ('it''s') to its text; '' when AText is not a single literal. }
function DecodeLiteral(const AText: string): string;
begin
  Result:= '';
  if (Length(AText) < 2) or (AText[1] <> '''') or (AText[Length(AText)] <> '''') then Exit;
  Result:= StringReplace(Copy(AText, 2, Length(AText) - 2), '''''', '''', [rfReplaceAll]);
end;

{ True when AText (lower case) starts with a statement verb and holds a clause keyword. }
function LooksLikeSql(const AText: string): Boolean;
begin
  Result:= False;
  var T: string:= ' ' + Trim(LowerCase(AText)) + ' ';
  var LVerb: Boolean:= False;
  for var V: string in SQL_VERBS do
    if StartsText(' ' + V + ' ', T) then LVerb:= True;
  if not LVerb then Exit;
  for var K: string in SQL_CLAUSES do
    if ContainsText(T, K) then Exit(True);
end;

{ True when the text before a %s is an SQL position that needs an identifier (a table, column or generator name):
  GEN_ID(%s, 1), after FROM / INTO / UPDATE / JOIN / TABLE / SELECT / BY, or a list element after a comma or an
  opening bracket whose nearest clause keyword is a select / order by / group by / from / into list. A value
  position (after = <> like in ( values ( where set and or) is not one: only a bound parameter fits there. }
function IsIdentifierPosition(const APrefix: string): Boolean;
begin
  var P: string:= ' ' + LowerCase(TrimRight(APrefix));
  if P.EndsWith('gen_id(') then Exit(True);
  if P.EndsWith(',') or P.EndsWith('(') then
  begin
    var LIdent: Integer:= 0;
    var LValue: Integer:= 0;
    var Q: string:= StringReplace(P, '(', ' ( ', [rfReplaceAll]) + ' ';
    for var K: string in ['select', 'order by', 'group by', 'from', 'into', 'join', 'update'] do
      LIdent:= Max(LIdent, Q.LastIndexOf(' ' + K + ' ') + 1);
    for var K: string in ['where', 'values', 'set', 'and', 'or', 'in', 'like', 'having', 'on'] do
      LValue:= Max(LValue, Q.LastIndexOf(' ' + K + ' ') + 1);
    Exit(LIdent > LValue);
  end;
  var LWord: string:= P.Substring(P.LastIndexOf(' ') + 1);
  Result:= MatchText(LWord, ['from', 'into', 'update', 'join', 'table', 'by', 'select', 'distinct', 'generator']);
end;

{ The kinds of format specifier: counts %s specifiers and those in an identifier position (right after an
  identifier quote, or where IsIdentifierPosition holds). }
procedure ScanSpecifiers(const AFormat: string; out AStringSpecs, AQuotedSpecs: Integer);
begin
  AStringSpecs:= 0;
  AQuotedSpecs:= 0;
  var I: Integer:= 1;
  while I <= Length(AFormat) do
  begin
    if AFormat[I] <> '%' then
    begin
      Inc(I);
      Continue;
    end;
    if (I < Length(AFormat)) and (AFormat[I + 1] = '%') then
    begin
      Inc(I, 2);
      Continue;
    end;
    var J: Integer:= I + 1;
    while (J <= Length(AFormat)) and CharInSet(AFormat[J], ['0'..'9', '-', ':', '.', '*']) do Inc(J);
    if (J <= Length(AFormat)) and CharInSet(AFormat[J], ['s', 'S']) then
    begin
      Inc(AStringSpecs);
      if ((I > 1) and IDENT_QUOTES.Contains(AFormat[I - 1])) or IsIdentifierPosition(Copy(AFormat, 1, I - 1)) then Inc(AQuotedSpecs);
    end;
    I:= J + 1;
  end;
end;

{ The operands of the + chain AArg: its text cut at every + outside quotes and brackets. }
function PlusParts(const AArg: string): TArray<string>;
begin
  Result:= nil;
  var LDepth: Integer:= 0;  // dl:ok duplicate-code@43c0 -- REVIEWED 2026-12-24 v250 INT25: a small bracket-aware splitter; the twin is a nested routine of the resolver with another separator, and a shared one would add a resolver to rule edge
  var LInStr: Boolean:= False;
  var LStart: Integer:= 1;
  for var I: Integer:= 1 to Length(AArg) do
    if AArg[I] = '''' then LInStr:= not LInStr
    else if LInStr then Continue
    else if CharInSet(AArg[I], ['(', '[']) then Inc(LDepth)
    else if CharInSet(AArg[I], [')', ']']) then Dec(LDepth)
    else if (AArg[I] = '+') and (LDepth = 0) then
    begin
      Result:= Result + [Trim(Copy(AArg, LStart, I - LStart))];
      LStart:= I + 1;
    end;
  Result:= Result + [Trim(Copy(AArg, LStart, MaxInt))];
end;

{ True when APart, one operand, cannot carry injected text: a literal, a number, a named constant or a quoting / numeric wrapper. }
function IsSafePart(const APart: string): Boolean;
begin
  if APart = '' then Exit(False);
  if CharInSet(APart[1], ['''', '0'..'9']) or TRegEx.IsMatch(APart, CONST_NAME_RX) then Exit(True);
  for var W: string in SAFE_VALUE_WRAPPERS do
    if StartsText(W, APart) then Exit(True);
  Result:= False;
end;

{ True when AArg is a value that cannot carry injected text: EVERY operand of its + chain is safe (2.5 SQLINJNEG25:
  `QuotedStr(A) + B` was judged by its first operand alone). }
function IsSafeValue(const AArg: string): Boolean;
begin
  Result:= True;
  for var LPart: string in PlusParts(AArg) do
    if not IsSafePart(LPart) then Exit(False);
end;

{ What a %s stands for in the statement; a later value is the more dangerous one. }
type
  TSqlPlace = (spName, spPiece, spValue);

const
  MSG_BY_PLACE: array[TSqlPlace] of string = (
    'SQL text built with Format(): a %s puts a name into the statement, and a parameter cannot stand for a name -- take the name from a ' +
      'fixed list or from the schema and quote it; text that a user typed must not get here',
    'SQL text built with Format(): a %s puts a piece of SQL into the statement, and a parameter cannot replace it -- build the piece from ' +
      'constants and schema names only and bind the values in it as parameters',
    'SQL text built with Format(): a %s value is spliced into the statement -- bind it as a parameter (ParamByName)');
  COMPARES_RX = '^\s*(?:[=<>!]|(?:not\s+)?(?:in|like|between|starting|containing|similar)\b|is\b)';

{ The place of the %s between APrefix and ASuffix. }
function PlaceOf(const APrefix, ASuffix: string): TSqlPlace;
begin
  if ((APrefix <> '') and IDENT_QUOTES.Contains(APrefix[Length(APrefix)])) or IsIdentifierPosition(APrefix) then Exit(spName);
  if TRegEx.IsMatch(APrefix, '\w$') or TRegEx.IsMatch(ASuffix, '^(?:\w|%(?!%))') then Exit(spPiece); { :KEYVAL%s, %sERR, %s%s: part of a list }
  if TRegEx.IsMatch(APrefix, '\bbetween\s+\S+\s+and\s+$', [roIgnoreCase])
    or not TRegEx.IsMatch(APrefix, '\b(?:where|and|or|on|having|not|set|for)\s*\(?\s*$', [roIgnoreCase]) then Exit(spValue);
  Result:= if TRegEx.IsMatch(ASuffix, COMPARES_RX, [roIgnoreCase]) then spName else spPiece;
end;

{ The most dangerous place that an unsafe value of AValues gets in AFormat. }
function WorstPlace(const AFormat: string; const AValues: TArray<string>): TSqlPlace;
begin
  Result:= spName;
  var LNext: Integer:= 0;
  for var LSpec: TMatch in TRegEx.Matches(AFormat, '%(?:%|(?:(\d+):)?-?\d*(?:\.\d+)?([a-z]))', [roIgnoreCase]) do
  begin
    if LSpec.Groups.Count = 1 then Continue; { %% takes no value and has no groups }
    if LSpec.Groups[1].Value <> '' then LNext:= StrToInt(LSpec.Groups[1].Value);
    var LValue: string:= if LNext < Length(AValues) then AValues[LNext] else '';
    Inc(LNext);
    if not SameText(LSpec.Groups[2].Value, 's') or IsSafeValue(LValue) then Continue;
    var LPlace: TSqlPlace:= PlaceOf(Copy(AFormat, 1, LSpec.Index - 1), Copy(AFormat, LSpec.Index + LSpec.Length, MaxInt));
    if LPlace > Result then Result:= LPlace;
  end;
end;

class function TSonarChecks.FormatIsInjectable(const AFormat: string; const AValueArgs: TArray<string>): Boolean;
begin
  Result:= False;
  if not LooksLikeSql(AFormat) then Exit;
  var LStrings, LQuoted: Integer;
  ScanSpecifiers(AFormat, LStrings, LQuoted);
  if (LStrings = 0) or (LStrings = LQuoted) then Exit;
  for var A: string in AValueArgs do
    if not IsSafeValue(A) then Exit(True);
end;

class function TSonarChecks.NamesWeakProtocol(const AText: string): Boolean;
begin
  Result:= False;
  var LStart: Integer:= 0;
  var LText: string:= LowerCase(AText) + ' ';
  for var I: Integer:= 1 to Length(LText) do
    if IsNameChar(LText[I]) then
    begin
      if LStart = 0 then LStart:= I;
    end
    else if LStart > 0 then
    begin
      var LToken: string:= Copy(LText, LStart, I - LStart);
      for var W: string in WEAK_TOKENS do
        if LToken = W then Exit(True);
      LStart:= 0;
    end;
end;

{ The Format call inside ACallText (squeezed? no: raw), or '' : returns the array-elements via AValues and the
  decoded format string. }
function ReadFormatCall(const ACallText: string; out AFormat: string; out AValues: TArray<string>): Boolean;
begin
  Result:= False;
  AFormat:= '';
  AValues:= nil;
  var T: string:= Trim(ACallText);
  var LOpen: Integer:= Pos('(', T);
  if LOpen = 0 then Exit;
  var LName: string:= LowerCase(Trim(Copy(T, 1, LOpen - 1)));
  if (LName <> 'format') and (LName <> 'system.sysutils.format') and (LName <> 'sysutils.format') then Exit;
  var LArgs: TArray<string>:= SplitTop(T, LOpen);
  if Length(LArgs) < 2 then Exit;
  AFormat:= DecodeLiteral(LArgs[0]);
  if AFormat = '' then Exit;
  var LArr: string:= Trim(LArgs[1]);
  if (LArr = '') or (LArr[1] <> '[') then Exit;
  AValues:= SplitTop(LArr, 1);
  Result:= True;
end;

type
  { One run over one unit. }
  TSonarRun = class
  private
    FFile: string;
    FSrc: TBytes;
    FRoot: TTSNode;
    FOut: TList<TLintFinding>;
    class procedure Collect(const N: TTSNode; const AType: string; AOut: TList<TTSNode>); static;
    class function FormatCallAdvice(const AText: string): string; static;
    procedure CheckFormat;
    procedure CheckTls;
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    function Run(AFormat, ATls: Boolean): TArray<TLintFinding>;
  end;

constructor TSonarRun.Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FOut:= TList<TLintFinding>.Create;
end;

destructor TSonarRun.Destroy;
begin
  FOut.Free;
  inherited Destroy;
end;

class procedure TSonarRun.Collect(const N: TTSNode; const AType: string; AOut: TList<TTSNode>);
begin
  N.AddNamedOfType(AType, AOut);
end;

{ The text of the finding for a Format call, '' when it is none or has only safe values. }
class function TSonarRun.FormatCallAdvice(const AText: string): string;
begin
  var LFormat: string;
  var LValues: TArray<string>;
  Result:= if ReadFormatCall(AText, LFormat, LValues) and TSonarChecks.FormatIsInjectable(LFormat, LValues) then MSG_BY_PLACE[WorstPlace(LFormat, LValues)] else '';
end;

procedure TSonarRun.CheckFormat;
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    Collect(FRoot, N_ASSIGN, LNodes);
    for var N: TTSNode in LNodes do
    begin
      if not EndsWithAny(Squeezed(FSrc, N.ChildByField(F_LHS)), SQL_ASSIGN_SINKS) then Continue;
      var LAdvice: string:= FormatCallAdvice(CmpText(FSrc, N.ChildByField(F_RHS)));
      if LAdvice <> '' then FOut.Add(CmpFinding(FFile, RULE_SQL_INJECTION_FORMAT, SEVERITY, LAdvice, N, N));
    end;
    LNodes.Clear;
    Collect(FRoot, N_CALL, LNodes);
    for var N: TTSNode in LNodes do
    begin
      var LText: string:= CmpText(FSrc, N);
      var LOpen: Integer:= Pos('(', LText);
      if (LOpen = 0) or not EndsWithAny(StringReplace(LowerCase(Trim(Copy(LText, 1, LOpen - 1))), ' ', '', [rfReplaceAll]), SQL_CALL_SINKS) then Continue;
      for var A: string in SplitTop(LText, LOpen) do
      begin
        var LAdvice: string:= FormatCallAdvice(A);
        if LAdvice = '' then Continue;
        FOut.Add(CmpFinding(FFile, RULE_SQL_INJECTION_FORMAT, SEVERITY, LAdvice, N, N));
        Break;
      end;
    end;
  finally
    LNodes.Free;
  end;
end;

procedure TSonarRun.CheckTls;
const
  MSG = 'Protocol older than TLS 1.2 enabled (SSLv2 / SSLv3 / TLS 1.0 / TLS 1.1): allow TLS 1.2 and newer only';
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    Collect(FRoot, N_ASSIGN, LNodes);
    for var N: TTSNode in LNodes do
      if EndsWithAny(Squeezed(FSrc, N.ChildByField(F_LHS)), TLS_ASSIGN_SINKS)
        and TSonarChecks.NamesWeakProtocol(CmpText(FSrc, N.ChildByField(F_RHS))) then
        FOut.Add(CmpFinding(FFile, RULE_WEAK_TLS_VERSION, SEVERITY, MSG, N, N));
    LNodes.Clear;
    Collect(FRoot, N_CALL, LNodes);
    for var N: TTSNode in LNodes do
    begin
      var LText: string:= CmpText(FSrc, N);
      var LOpen: Integer:= Pos('(', LText);
      if (LOpen > 0) and EndsWithAny(StringReplace(LowerCase(Trim(Copy(LText, 1, LOpen - 1))), ' ', '', [rfReplaceAll]), TLS_CALL_SINKS)
        and TSonarChecks.NamesWeakProtocol(Copy(LText, LOpen, MaxInt)) then
        FOut.Add(CmpFinding(FFile, RULE_WEAK_TLS_VERSION, SEVERITY, MSG, N, N));
    end;
  finally
    LNodes.Free;
  end;
end;

function TSonarRun.Run(AFormat, ATls: Boolean): TArray<TLintFinding>;
begin
  if AFormat then CheckFormat;
  if ATls then CheckTls;
  Result:= FOut.ToArray;
end;

class function TSonarChecks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
  AFormat, ATls: Boolean): TArray<TLintFinding>;
begin
  var LRun: TSonarRun:= TSonarRun.Create(AFile, ASrc, ARoot);
  try
    Result:= LRun.Run(AFormat, ATls);
  finally
    LRun.Free;
  end;
end;

class procedure TV164SonarRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_SQL_INJECTION_FORMAT, CATEGORY, SEVERITY, 'Format() with a %s value builds an SQL statement ' +
    'handed to SQL.Text / CommandText / SQL.Add / Open / ExecSQL: bind a value as a parameter, take a name from a fixed list or the schema. Not reported for numeric ' +
    'specifiers only, an identifier position ("%s"), or values wrapped in QuotedStr / IntToStr', True));
  ADecls.Add(V151Rule(RULE_WEAK_TLS_VERSION, CATEGORY, SEVERITY, 'A protocol older than TLS 1.2 (SSLv2, SSLv3, TLS 1.0, ' +
    'TLS 1.1) is enabled on an Indy SSLOptions.Method / SSLVersions or a THTTPClient.SecureProtocols', True));
end;

class function TV164SonarRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LFormat: Boolean:= Enabled(RULE_SQL_INJECTION_FORMAT);
  var LTls: Boolean:= Enabled(RULE_WEAK_TLS_VERSION);
  if not (LFormat or LTls) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TSonarChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LFormat, LTls);
end;

class function TV164SonarRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@f21f -- REVIEWED 2026-12-02 v164 S1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV164SonarRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@0d0a -- REVIEWED 2026-12-02 v164 S1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV164SonarRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@3884 -- REVIEWED 2026-12-02 v164 S1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
