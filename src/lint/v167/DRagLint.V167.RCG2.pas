unit DRagLint.V167.RCG2;

{ Wave v167 (1.67) lane RC-G2 -- the three CODED rules of PLAN-RULES-167 section P2.2 (the other two RC-G2 rules,
  manual-rounding and kdf-low-iterations, are rules\*.scm). All read ONE unit's parse tree (and, for G2.2, the raw bytes the
  tree was parsed from): no index, no library, no extractor fact. All three ship OFF.

  directive-not-restored (G2.1, other, hint): a compiler switch directive (`pp` node, long or short or compound form) that sets
    one of the 14 switches of the table below to a NON-default value AFTER the first routine of the implementation section
    and is not followed, anywhere later in the file, by a directive that sets the same switch back to its default. R / Q / J,
    WARN / WARNINGS / HINTS and the project-dependent switches (O, D, L, Y, C, W) are not in the table. Directives before the
    first routine are unit-wide intent and stay silent. A directive inside a pp_else_tail is invisible (accepted false negative).
  report-memory-leaks-in-release (G2.2, other, hint): `ReportMemoryLeaksOnShutdown := True` (also `System.` qualified) that is
    not under a positive DEBUG guard. The guard is read from the RAW source with a small lexer (strings, // comments and
    brace and paren-star comments are skipped) that keeps a stack of the open conditional directives.
  case-without-else (G2.3, structure, hint): a `case` statement with no direct kElse child and at least one literal label
    (number, string, char or range). A case whose labels are all identifiers is exhaustive-enum-case's domain. Silent for a
    character scanner and when every arm assigns one variable that already has its default (FPFIX26-6).
  type-alias-not-distinct (structure, hint) is declared and called here; its check is DRagLint.V260.IdAlias.

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a compiler switch left at a non-default value for the rest of the unit.</summary>
  RULE_DIRECTIVE_NOT_RESTORED = 'directive-not-restored';
  /// <summary>Rule id: ReportMemoryLeaksOnShutdown := True outside a DEBUG guard.</summary>
  RULE_REPORT_LEAKS_IN_RELEASE = 'report-memory-leaks-in-release';
  /// <summary>Rule id: a case statement over literal labels with no else branch.</summary>
  RULE_CASE_WITHOUT_ELSE = 'case-without-else';

type
  /// <summary>The three RC-G2 coded checks over one unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile (DRagLint.V167.RCG2.pas)</para>
  /// <para>Used in units: DRagLint.V167.RCG2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcg2Checks = class
  public
    /// <summary>G2.1: switch directives set to a non-default value after the first routine and never set back.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per directive node, on the directive, in source order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile (DRagLint.V167.RCG2.pas)</para>
    /// <para>Calls: DRagLint.V151.CMP.Support.CmpCollect, DRagLint.V151.CMP.Support.CmpFinding, DRagLint.V151.CMP.Support.CmpText, DRagLint.V167.RCG2.DefaultOf, DRagLint.V167.RCG2.ParseDirective, DRagLint.V167.RCG2.RawBytes, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0 (+6 more)</para>
    /// <para>Returns: nil; LOut.ToArray</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 56 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpCollect"/>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpFinding"/>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpText"/>
    /// <seealso cref="DRagLint.V167.RCG2.DefaultOf"/>
    /// <seealso cref="DRagLint.V167.RCG2.ParseDirective"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function DirectiveNotRestored(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>G2.2: ReportMemoryLeaksOnShutdown := True with no positive DEBUG conditional around it.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per unguarded assignment, in source order; nil when none.</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile (DRagLint.V167.RCG2.pas)</para>
    /// <para>Calls: DRagLint.V151.CMP.Support.CmpCollect, DRagLint.V151.CMP.Support.CmpFinding, DRagLint.V167.RCG2.IsLeaksTarget, DRagLint.V167.RCG2.RawBytes, DRagLint.V167.RCG2.TRcg2Checks.IsDebugGuarded, Integer, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0 (+8 more)</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpCollect"/>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpFinding"/>
    /// <seealso cref="DRagLint.V167.RCG2.IsLeaksTarget"/>
    /// <seealso cref="DRagLint.V167.RCG2.RawBytes"/>
    /// <seealso cref="DRagLint.V167.RCG2.TRcg2Checks.IsDebugGuarded"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ReportLeaksInRelease(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>G2.3: case statements over literal labels that have no else branch.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per such case, on the `case` keyword; nil when none. Silent for a character scanner (character
    /// labels over an element at a running position, `S[I]`, or with a punctuation mark) and when every arm only assigns one variable that a
    /// statement running before the case has already set.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile (DRagLint.V167.RCG2.pas)</para>
    /// <para>Calls: DRagLint.V151.CMP.Support.CmpCollect, DRagLint.V151.CMP.Support.CmpFinding, DRagLint.V167.RCG2.HasLiteralLabel, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.ToArray, TreeSitter.TTSNodeHelper.Child, TreeSitter.TTSNodeHelper.ChildCount, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 34 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpCollect"/>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpFinding"/>
    /// <seealso cref="DRagLint.V167.RCG2.HasLiteralLabel"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CaseWithoutElse(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>Guard test of G2.2 on a prefix of the raw source: is the position under a positive DEBUG conditional.</summary>
    /// <param name="APrefix">Source text from offset 0 up to (not including) the assignment.</param>
    /// <returns>True when an open conditional entry is (DEBUG, +), (RELEASE or NDEBUG, -) or an IF holding DEFINED(DEBUG).</returns>
    /// <remarks>
    /// Public so the lexer can be tested on text without a parse tree.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG2.TRcg2Checks.ReportLeaksInRelease (DRagLint.V167.RCG2.pas)</para>
    /// <para>Calls: Copy, DRagLint.V167.RCG2.ApplyConditional, DRagLint.V167.RCG2.EntryGuards, Pos, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.Trim</para>
    /// <para>Returns: False</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 47 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCG2.ApplyConditional"/>
    /// <seealso cref="DRagLint.V167.RCG2.EntryGuards"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsDebugGuarded(const APrefix: string): Boolean; static;
  end;

  /// <summary>Checker entry points of v167 lane RC-G2; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV167RCG2Rules = class
  public
    /// <summary>Declares the three coded rule ids (all default OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas / .dpr: the rules this run enabled, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no RC-G2 rule is enabled or the file does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V167.RCG2.TRcg2Checks.CaseWithoutElse, DRagLint.V167.RCG2.TRcg2Checks.DirectiveNotRestored, DRagLint.V167.RCG2.TRcg2Checks.ReportLeaksInRelease, DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V167.RCG2.TRcg2Checks.CaseWithoutElse"/>
    /// <seealso cref="DRagLint.V167.RCG2.TRcg2Checks.DirectiveNotRestored"/>
    /// <seealso cref="DRagLint.V167.RCG2.TRcg2Checks.ReportLeaksInRelease"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile.Enabled"/>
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
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckProject"/>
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
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG2.TV167RCG2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.IOUtils
  , System.StrUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V260.IdAlias // dl:unit DRagLint.V260.IdAlias accepted -- the rule id travels with CheckTypeAlias, the check that reports it
  ;

const
  SEV_HINT = 'hint';
  CATEGORY_OTHER = 'other';
  CATEGORY_STRUCTURE = 'structure';
  N_PP = 'pp';
  N_IMPLEMENTATION = 'implementation';
  N_ROUTINE = 'defProc';
  N_ASSIGNMENT = 'assignment';
  N_CASE = 'case';
  N_CASE_CASE = 'caseCase';
  N_CASE_LABEL = 'caseLabel';
  N_ELSE = 'kElse';
  N_TRUE = 'kTrue';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  LEAKS_VAR = 'reportmemoryleaksonshutdown';
  LEAKS_QUALIFIED = 'system.' + LEAKS_VAR;
  DIRECTIVE_BRACE_OPEN = '{$';
  DIRECTIVE_PAREN_OPEN = '(*$';
  DIRECTIVE_BRACE_CLOSE = '}';
  DIRECTIVE_PAREN_CLOSE = '*)';
  VAL_ON = 'ON';
  VAL_OFF = 'OFF';
  DEFINED_DEBUG = 'DEFINED(DEBUG)';
  NOT_WORD = 'NOT';
  COND_DEBUG = 'DEBUG';
  COND_RELEASE = 'RELEASE';
  COND_NDEBUG = 'NDEBUG';

type
  { One entry of the default table: long name, short letter ('' when none) and default value. }
  TSwitchInfo = record
    LongName: string;
    ShortName: Char;
    DefaultValue: string;
  end;

  { One switch setting found in a directive. }
  TSwitchSetting = record
    Key: string;
    Value: string;
  end;

  { A directive node with the switches it sets. }
  TDirective = record
    Node: TTSNode;
    Settings: TArray<TSwitchSetting>;
  end;

  { One open conditional of the G2.2 lexer. }
  TCondEntry = record
    Expr: string;
    Positive: Boolean;
    IsIf: Boolean;
  end;

const
  SWITCH_TABLE: array[0..13] of TSwitchInfo = (
    (LongName: 'BOOLEVAL'; ShortName: 'B'; DefaultValue: VAL_OFF),
    (LongName: 'LONGSTRINGS'; ShortName: 'H'; DefaultValue: VAL_ON),
    (LongName: 'TYPEDADDRESS'; ShortName: 'T'; DefaultValue: VAL_OFF),
    (LongName: 'EXTENDEDSYNTAX'; ShortName: 'X'; DefaultValue: VAL_ON),
    (LongName: 'IOCHECKS'; ShortName: 'I'; DefaultValue: VAL_ON),
    (LongName: 'ALIGN'; ShortName: 'A'; DefaultValue: '8'),
    (LongName: 'MINENUMSIZE'; ShortName: 'Z'; DefaultValue: '1'),
    (LongName: 'POINTERMATH'; ShortName: #0; DefaultValue: VAL_OFF),
    (LongName: 'SCOPEDENUMS'; ShortName: #0; DefaultValue: VAL_OFF),
    (LongName: 'SAFEDIVIDE'; ShortName: 'U'; DefaultValue: VAL_OFF),
    (LongName: 'VARSTRINGCHECKS'; ShortName: 'V'; DefaultValue: VAL_ON),
    (LongName: 'OPENSTRINGS'; ShortName: 'P'; DefaultValue: VAL_ON),
    (LongName: 'ZEROBASEDSTRINGS'; ShortName: #0; DefaultValue: VAL_OFF),
    (LongName: 'HIGHCHARUNICODE'; ShortName: #0; DefaultValue: VAL_OFF));
  ALIGN_LONG = 'ALIGN';
  ZSIZE_LONG = 'MINENUMSIZE';
  ALIGN_ON = '8';
  ALIGN_OFF = '1';
  ZSIZE_ON = '4';
  ZSIZE_OFF = '1';

{ The table row of a long name (upper-case) or of a short letter; -1 when the switch is not in the table. }
function FindSwitch(const AName: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= Low(SWITCH_TABLE) to High(SWITCH_TABLE) do
    if (SWITCH_TABLE[I].LongName = AName) or ((Length(AName) = 1) and (SWITCH_TABLE[I].ShortName = AName[1])) then Exit(I);
end;

{ Maps the value text of one switch to its normal form: ON / OFF for the boolean switches, a number for ALIGN and MINENUMSIZE. }
function NormalValue(const AKey, AValue: string): string;
begin
  Result:= '';
  var LIsAlign: Boolean:= AKey = ALIGN_LONG;
  var LIsSize: Boolean:= AKey = ZSIZE_LONG;
  if (AValue = '+') or (AValue = VAL_ON) then
  begin
    if LIsAlign then Result:= ALIGN_ON
    else if LIsSize then Result:= ZSIZE_ON
    else Result:= VAL_ON;
  end
  else if (AValue = '-') or (AValue = VAL_OFF) then
  begin
    if LIsAlign then Result:= ALIGN_OFF
    else if LIsSize then Result:= ZSIZE_OFF
    else Result:= VAL_OFF;
  end
  else if (LIsAlign or LIsSize) and (AValue <> '') and (StrToIntDef(AValue, -1) >= 0) then
    Result:= IntToStr(StrToInt(AValue));
end;

{ The directive text between its opening brace-dollar or paren-star-dollar and its closing delimiter; empty for anything else. }
function DirectiveBody(const AText: string): string;
begin
  Result:= '';
  if AText.StartsWith(DIRECTIVE_BRACE_OPEN) and AText.EndsWith(DIRECTIVE_BRACE_CLOSE) then
    Result:= Trim(Copy(AText, Length(DIRECTIVE_BRACE_OPEN) + 1, Length(AText) - Length(DIRECTIVE_BRACE_OPEN) - Length(DIRECTIVE_BRACE_CLOSE)))
  else if AText.StartsWith(DIRECTIVE_PAREN_OPEN) and AText.EndsWith(DIRECTIVE_PAREN_CLOSE) then
    Result:= Trim(Copy(AText, Length(DIRECTIVE_PAREN_OPEN) + 1, Length(AText) - Length(DIRECTIVE_PAREN_OPEN) - Length(DIRECTIVE_PAREN_CLOSE)));
end;

{ Parses one item of a directive (`B+`, `A8`, `POINTERMATH ON`) into a switch setting of the table; False when it is none. }
function ParseItem(const AItem: string; out ASetting: TSwitchSetting): Boolean;
begin
  Result:= False;
  ASetting:= Default(TSwitchSetting);
  var LText: string:= UpperCase(Trim(AItem));
  if LText = '' then Exit;
  var LNameLen: Integer:= 0;
  while (LNameLen < Length(LText)) and CharInSet(LText[LNameLen + 1], ['A'..'Z']) do Inc(LNameLen);
  if LNameLen = 0 then Exit;
  var LName: string:= Copy(LText, 1, LNameLen);
  var LRest: string:= Trim(Copy(LText, LNameLen + 1, MaxInt));
  var LRow: Integer:= FindSwitch(LName);
  if (LRow < 0) or (LRest = '') then Exit;
  var LKey: string:= SWITCH_TABLE[LRow].LongName;
  var LValue: string:= NormalValue(LKey, LRest);
  if LValue = '' then Exit;
  ASetting.Key:= LKey;
  ASetting.Value:= LValue;
  Result:= True;
end;

{ Parses a whole directive node text into the switch settings of the table it holds (none for everything else). }
function ParseDirective(const AText: string): TArray<TSwitchSetting>;
begin
  Result:= nil;
  var LBody: string:= DirectiveBody(AText);
  if LBody = '' then Exit;
  var LList: TList<TSwitchSetting>:= TList<TSwitchSetting>.Create;
  try
    for var LItem: string in LBody.Split([',']) do
    begin
      var LSetting: TSwitchSetting;
      if ParseItem(LItem, LSetting) then LList.Add(LSetting);
    end;
    Result:= LList.ToArray;
  finally
    LList.Free;
  end;
end;

{ The default value of a table switch by its long name. }
function DefaultOf(const AKey: string): string;
begin
  Result:= '';
  var LRow: Integer:= FindSwitch(AKey);
  if LRow >= 0 then Result:= SWITCH_TABLE[LRow].DefaultValue;
end;

{ The file as UTF-8, as the parser gets it, so the positions of the nodes fit. The parse buffer (ASrc) has its conditional directives blanked out (same length), so the guard lexer
  must read the real file; falls back to the parse buffer when the file cannot be read. }
function RawBytes(const AFile: string; const ASrc: TBytes): TBytes;
begin
  Result:= ASrc;
  try
    if FileExists(AFile) then Result:= EnsureUtf8Bytes(TSourceFile.ReadAllBytes(AFile));
  except
    on Exception do Result:= ASrc;
  end;
end;

class function TRcg2Checks.DirectiveNotRestored(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LNodes: TList<TTSNode>;
  LImpl: TList<TTSNode>;
  LRoutines: TList<TTSNode>;
  LDirs: TList<TDirective>;
  LOut: TList<TLintFinding>;
begin
  Result:= nil;
  LNodes:= TList<TTSNode>.Create;
  LImpl:= TList<TTSNode>.Create;
  LRoutines:= TList<TTSNode>.Create;
  LDirs:= TList<TDirective>.Create;
  LOut:= TList<TLintFinding>.Create;
  try
    var LRaw: TBytes:= RawBytes(AFile, ASrc);
    CmpCollect(ARoot, N_IMPLEMENTATION, LImpl);
    if LImpl.Count = 0 then Exit;
    CmpCollect(LImpl[0], N_ROUTINE, LRoutines);
    if LRoutines.Count = 0 then Exit;
    var LFirstRoutine: Cardinal:= LRoutines[0].StartByte;
    CmpCollect(ARoot, N_PP, LNodes);
    for var LNode: TTSNode in LNodes do
    begin
      var LDir: TDirective;
      LDir.Node:= LNode;
      LDir.Settings:= ParseDirective(Trim(CmpText(LRaw, LNode)));
      if Length(LDir.Settings) > 0 then LDirs.Add(LDir);
    end;
    for var I: Integer:= 0 to LDirs.Count - 1 do
    begin
      if LDirs[I].Node.StartByte < LFirstRoutine then Continue;
      var LLeft: string:= '';
      for var LSet: TSwitchSetting in LDirs[I].Settings do
      begin
        if LSet.Value = DefaultOf(LSet.Key) then Continue;
        var LRestored: Boolean:= False;
        for var J: Integer:= I + 1 to LDirs.Count - 1 do
          for var LLater: TSwitchSetting in LDirs[J].Settings do
            if (LLater.Key = LSet.Key) and (LLater.Value = DefaultOf(LSet.Key)) then LRestored:= True;
        if not LRestored then
          LLeft:= LLeft + IfThen(LLeft = '', '', ', ') + LSet.Key + ' = ' + LSet.Value;
      end;
      if LLeft <> '' then
        LOut.Add(CmpFinding(AFile, RULE_DIRECTIVE_NOT_RESTORED, SEV_HINT,
          'Compiler switch left at a non-default value for the rest of the unit (' + LLeft +
          '): set it back to its default after the code that needs it', LDirs[I].Node, LDirs[I].Node));
    end;
    Result:= LOut.ToArray;
  finally
    LOut.Free;
    LDirs.Free;
    LRoutines.Free;
    LImpl.Free;
    LNodes.Free;
  end;
end;

{ Pushes / flips / pops the conditional stack for one directive body (without the `$`); other directives are ignored. }
procedure ApplyConditional(const ABody: string; AStack: TList<TCondEntry>);
var
  LEntry: TCondEntry;
begin
  var LSpace: Integer:= Pos(' ', ABody);
  var LName: string:= UpperCase(ABody);
  var LArg: string:= '';
  if LSpace > 0 then
  begin
    LName:= UpperCase(Copy(ABody, 1, LSpace - 1));
    LArg:= UpperCase(Trim(Copy(ABody, LSpace + 1, MaxInt)));
  end;
  LEntry.Expr:= LArg;
  LEntry.Positive:= True;
  LEntry.IsIf:= False;
  if LName = 'IFDEF' then AStack.Add(LEntry)
  else if LName = 'IFNDEF' then
  begin
    LEntry.Positive:= False;
    AStack.Add(LEntry);
  end
  else if (LName = 'IF') or (LName = 'IFOPT') then
  begin
    LEntry.IsIf:= True;
    AStack.Add(LEntry);
  end
  else if LName = 'ELSE' then
  begin
    if AStack.Count > 0 then
    begin
      LEntry:= AStack.Last;
      LEntry.Positive:= not LEntry.Positive;
      AStack[AStack.Count - 1]:= LEntry;
    end;
  end
  else if LName = 'ELSEIF' then
  begin
    if AStack.Count > 0 then
    begin
      LEntry.IsIf:= True;
      AStack[AStack.Count - 1]:= LEntry;
    end;
  end
  else if ((LName = 'ENDIF') or (LName = 'IFEND')) and (AStack.Count > 0) then AStack.Delete(AStack.Count - 1);
end;

{ True when one open conditional makes the code a debug-only branch. }
function EntryGuards(const AEntry: TCondEntry): Boolean;
begin
  Result:= False;
  if AEntry.IsIf then
  begin
    if not AEntry.Positive then Exit;
    var LExpr: string:= StringReplace(AEntry.Expr, ' ', '', [rfReplaceAll]);
    var LPos: Integer:= Pos(DEFINED_DEBUG, LExpr);
    Result:= (LPos > 0) and not ((LPos > Length(NOT_WORD)) and (Copy(LExpr, LPos - Length(NOT_WORD), Length(NOT_WORD)) = NOT_WORD));
  end
  else if AEntry.Positive then Result:= AEntry.Expr = COND_DEBUG
  else Result:= (AEntry.Expr = COND_RELEASE) or (AEntry.Expr = COND_NDEBUG);
end;

class function TRcg2Checks.IsDebugGuarded(const APrefix: string): Boolean;
var
  LStack: TList<TCondEntry>;
begin
  Result:= False;
  LStack:= TList<TCondEntry>.Create;
  try
    var LPos: Integer:= 1;
    var LLen: Integer:= Length(APrefix);
    while LPos <= LLen do
    begin
      var LCh: Char:= APrefix[LPos];
      var LNext: Char:= #0;
      if LPos < LLen then LNext:= APrefix[LPos + 1];
      if LCh = '''' then
      begin
        Inc(LPos);
        while (LPos <= LLen) and (APrefix[LPos] <> '''') and (APrefix[LPos] <> #10) do Inc(LPos);
        Inc(LPos);
      end
      else if (LCh = '/') and (LNext = '/') then
      begin
        while (LPos <= LLen) and (APrefix[LPos] <> #10) do Inc(LPos);
      end
      else if (LCh = '{') or ((LCh = '(') and (LNext = '*')) then
      begin
        var LBrace: Boolean:= LCh = '{';
        var LOpenLen: Integer:= 1;
        var LClose: string:= '}';
        if not LBrace then
        begin
          LOpenLen:= 2;
          LClose:= '*)';
        end;
        var LEnd: Integer:= Pos(LClose, APrefix, LPos + LOpenLen);
        if LEnd = 0 then LEnd:= LLen + 1;
        if (LPos + LOpenLen <= LLen) and (APrefix[LPos + LOpenLen] = '$') then
          ApplyConditional(Trim(Copy(APrefix, LPos + LOpenLen + 1, LEnd - LPos - LOpenLen - 1)), LStack);
        LPos:= LEnd + Length(LClose);
      end
      else Inc(LPos);
    end;
    for var LEntry: TCondEntry in LStack do
      if EntryGuards(LEntry) then Exit(True);
  finally
    LStack.Free;
  end;
end;

{ True when an assignment target is ReportMemoryLeaksOnShutdown or System.ReportMemoryLeaksOnShutdown. }
function IsLeaksTarget(const ASrc: TBytes; const ALhs: TTSNode): Boolean;
begin
  var LText: string:= CmpLow(ASrc, ALhs);
  Result:= (LText = LEAKS_VAR) or (LText = LEAKS_QUALIFIED);
end;

class function TRcg2Checks.ReportLeaksInRelease(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LAssigns: TList<TTSNode>;
  LOut: TList<TLintFinding>;
begin
  LAssigns:= TList<TTSNode>.Create;
  LOut:= TList<TLintFinding>.Create;
  try
    var LRaw: TBytes:= RawBytes(AFile, ASrc);
    CmpCollect(ARoot, N_ASSIGNMENT, LAssigns);
    for var LAssign: TTSNode in LAssigns do
    begin
      var LLhs: TTSNode:= LAssign.ChildByField(F_LHS);
      var LRhs: TTSNode:= LAssign.ChildByField(F_RHS);
      if LLhs.IsNull or LRhs.IsNull or (LRhs.NodeType <> N_TRUE) or not IsLeaksTarget(ASrc, LLhs) then Continue;
      var LStart: Integer:= Integer(LAssign.StartByte);
      if (LStart < 0) or (LStart > Length(LRaw)) then Continue;
      if IsDebugGuarded(TEncoding.UTF8.GetString(LRaw, 0, LStart)) then Continue;
      LOut.Add(CmpFinding(AFile, RULE_REPORT_LEAKS_IN_RELEASE, SEV_HINT,
        'ReportMemoryLeaksOnShutdown := True also runs in the release build (a leak report dialog at the customer): ' +
        'put it under {$IFDEF DEBUG}, or assign DebugHook <> 0', LAssign, LAssign));
    end;
    Result:= LOut.ToArray;
  finally
    LOut.Free;
    LAssigns.Free;
  end;
end;

{ True when one caseLabel node holds a literal number, string, char or a range. }
function HasLiteralLabel(const ALabel: TTSNode): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to ALabel.NamedChildCount - 1 do
  begin
    var LType: string:= ALabel.NamedChild(I).NodeType;
    if (LType = 'literalNumber') or (LType = 'literalString') or (LType = 'literalChar') or (LType = 'range') then Exit(True);
  end;
end;

{ A case that reads text character by character: the labels are characters and the selector is an element at a running
  position (`case S[I] of`) or a label is a punctuation mark. Every other character is meant to do nothing. A case over a
  stored one-letter code (`case Row.Kind of 'A': .. 'B': ..`, `case S[1] of`) is no scanner. }
function IsCharScanner(const ASrc: TBytes; const ACase: TTSNode): Boolean;
begin
  Result:= False;
  var LSelector: string:= '';
  var LRunning: Boolean:= False;
  for var I: Integer:= 0 to ACase.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ACase.NamedChild(I);
    if LChild.NodeType = N_CASE_CASE then
    begin
      for var J: Integer:= 0 to LChild.NamedChildCount - 1 do
        if LChild.NamedChild(J).NodeType = N_CASE_LABEL then
        begin
          var LLabel: string:= CmpText(ASrc, LChild.NamedChild(J)).Trim;
          if not (LLabel.StartsWith('''') or LLabel.StartsWith('#')) then Exit(False);
          Result:= Result or LRunning or LLabel.StartsWith('#') or not CharInSet((LLabel + '  ').Chars[1], ['A'..'Z', 'a'..'z', '0'..'9']);
        end;
    end
    else if (LSelector = '') and not MatchStr(LChild.NodeType, ['kCase', 'comment']) then
    begin
      LSelector:= CmpText(ASrc, LChild);
      var LIndex: string:= LSelector.Substring(LSelector.LastIndexOf('[') + 1).Trim;
      LRunning:= LSelector.Contains('[') and (LIndex <> '') and not CharInSet(LIndex.Chars[0], ['0'..'9']);
    end;
  end;
end;

{ The one target every statement of the case assigns, lowercase; '' when an arm does anything else. }
function OnlyTarget(const ASrc: TBytes; const ACase: TTSNode): string;
var
  LTarget: string;

  function Accept(const ANode: TTSNode): Boolean;
  begin
    if ANode.NodeType = N_ASSIGNMENT then
    begin
      var LName: string:= CmpLow(ASrc, ANode.ChildByField(F_LHS));
      if LTarget = '' then LTarget:= LName;
      Exit(LTarget = LName);
    end;
    Result:= ANode.NodeType = 'block';
    if Result then
      for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
        if not MatchStr(ANode.NamedChild(I).NodeType, ['kBegin', 'kEnd', 'comment']) and not Accept(ANode.NamedChild(I)) then Exit(False);
  end;

begin
  LTarget:= '';
  for var I: Integer:= 0 to ACase.NamedChildCount - 1 do
  begin
    var LArm: TTSNode:= ACase.NamedChild(I);
    if LArm.NodeType <> N_CASE_CASE then Continue;
    if LArm.ChildByField('body').IsNull or not Accept(LArm.ChildByField('body')) then Exit('');
  end;
  Result:= LTarget;
end;

{ True when every arm assigns one variable that already got a value in a statement that always runs before the case: the
  missing else is written above the case. }
function HasDefaultBefore(const ASrc: TBytes; const ACase: TTSNode): Boolean;
begin
  Result:= False;
  var LTarget: string:= OnlyTarget(ASrc, ACase);
  if LTarget = '' then Exit;
  var LUp: TTSNode:= ACase.Parent;
  while (not LUp.IsNull) and (LUp.NodeType <> 'defProc') do
  begin
    { only a statement list runs its earlier statements first; the then part of an if beside the case does not }
    if MatchStr(LUp.NodeType, ['block', 'statements', 'try']) then
    for var I: Integer:= 0 to LUp.NamedChildCount - 1 do
    begin
      var LBefore: TTSNode:= LUp.NamedChild(I);
      if LBefore.StartByte >= ACase.StartByte then Break;
      if LBefore.NodeType <> N_ASSIGNMENT then Continue;
      { an inline variable is declared by its default: var X: T:= V }
      var LName: string:= CmpLow(ASrc, LBefore.ChildByField(F_LHS));
      if (LName = LTarget) or (LName = 'var' + LTarget) or StartsStr('var' + LTarget + ':', LName) then Exit(True);
    end;
    LUp:= LUp.Parent;
  end;
end;

class function TRcg2Checks.CaseWithoutElse(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LCases: TList<TTSNode>;
  LOut: TList<TLintFinding>;
begin
  LCases:= TList<TTSNode>.Create;
  LOut:= TList<TLintFinding>.Create;
  try
    CmpCollect(ARoot, N_CASE, LCases);
    for var LCase: TTSNode in LCases do
    begin
      var LHasElse: Boolean:= False;
      var LLiteral: Boolean:= False;
      for var I: Integer:= 0 to LCase.ChildCount - 1 do
        if LCase.Child(I).NodeType = N_ELSE then LHasElse:= True;
      if LHasElse then Continue;
      for var I: Integer:= 0 to LCase.NamedChildCount - 1 do
      begin
        var LArm: TTSNode:= LCase.NamedChild(I);
        if LArm.NodeType <> N_CASE_CASE then Continue;
        for var J: Integer:= 0 to LArm.NamedChildCount - 1 do
          if (LArm.NamedChild(J).NodeType = N_CASE_LABEL) and HasLiteralLabel(LArm.NamedChild(J)) then LLiteral:= True;
      end;
      if not LLiteral or IsCharScanner(ASrc, LCase) or HasDefaultBefore(ASrc, LCase) then Continue;
      var LKeyword: TTSNode:= LCase.Child(0);
      LOut.Add(CmpFinding(AFile, RULE_CASE_WITHOUT_ELSE, SEV_HINT,
        'case over literal labels has no else branch: add one (even an assertion) so an unexpected value is not silently ignored',
        LKeyword, LKeyword));
    end;
    Result:= LOut.ToArray;
  finally
    LOut.Free;
    LCases.Free;
  end;
end;

class procedure TV167RCG2Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DIRECTIVE_NOT_RESTORED, CATEGORY_OTHER, SEV_HINT, 'A compiler switch ({$POINTERMATH ON}, {$B+}, ' +
    '{$H-} ...; 14 switches, long, short and compound forms) set to a non-default value after the first routine of the ' +
    'implementation and never set back later in the file. R / Q / J, WARN / WARNINGS / HINTS and project-dependent switches ' +
    'belong to checks-disabled-directive and warnings-off-not-restored. Restore the default', False));
  ADecls.Add(V151Rule(RULE_REPORT_LEAKS_IN_RELEASE, CATEGORY_OTHER, SEV_HINT, 'ReportMemoryLeaksOnShutdown := True outside a ' +
    'positive DEBUG conditional ({$IFDEF DEBUG}, {$IFNDEF RELEASE}, {$IF DEFINED(DEBUG)}): the release build then shows the ' +
    'leak report to the customer. Guard it or assign DebugHook <> 0', False));
  ADecls.Add(V151Rule(RULE_CASE_WITHOUT_ELSE, CATEGORY_STRUCTURE, SEV_HINT, 'A case statement over literal labels (numbers, ' +
    'strings, chars, ranges) with no else branch: an unexpected value is silently ignored. Case statements over enum ' +
    'identifiers are exhaustive-enum-case''s domain. Policy rule, expect false positives', False));
  ADecls.Add(V151Rule(RULE_TYPE_ALIAS_NOT_DISTINCT, CATEGORY_STRUCTURE, SEV_HINT, 'A plain alias of a named integer or string ' +
    'type (TPlanID = TSystID): the two are interchangeable, so ids of two kinds mix. Write = type X for a distinct type', False));
end;

class function TV167RCG2Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LDirective: Boolean:= Enabled(RULE_DIRECTIVE_NOT_RESTORED);
  var LLeaks: Boolean:= Enabled(RULE_REPORT_LEAKS_IN_RELEASE);
  var LCase: Boolean:= Enabled(RULE_CASE_WITHOUT_ELSE);
  var LAlias: Boolean:= Enabled(RULE_TYPE_ALIAS_NOT_DISTINCT);
  if not (LDirective or LLeaks or LCase or LAlias) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  if LDirective then
    Result:= Result + TRcg2Checks.DirectiveNotRestored(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode);
  if LLeaks then
    Result:= Result + TRcg2Checks.ReportLeaksInRelease(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode);
  if LCase then
    Result:= Result + TRcg2Checks.CaseWithoutElse(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode);
  if LAlias then Result:= Result + CheckTypeAlias(ACtx, LParsed.Src, LParsed.Tree.RootNode);
end;

class function TV167RCG2Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@3eef -- REVIEWED 2026-12-04 v167 RC-G2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCG2Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@134e -- REVIEWED 2026-12-04 v167 RC-G2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCG2Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@eeea -- REVIEWED 2026-12-04 v167 RC-G2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
