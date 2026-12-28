unit DRagLint.V167.RCG1;

{ Wave v167 (1.67) lane RC-G1 -- the two CODED rules of PLAN-RULES-167 section P2.1 (the other five RC-G1 rules are
  rules\*.scm). Both read ONE unit's parse tree: no index, no library, no extractor fact. Both ship OFF.

  class-too-large (G1.1, complexity, info): per class path P (enclosing class names + own name, joined by '.'), the sum of
    the lines of every `defProc` whose header name is `P.Method` (a genericDot whose lhs text, blanks and generic
    arguments removed, equals P, case-insensitive). Over the threshold (config thresholds."class-too-large", default
    1500) -> one finding on the type name. Records, helpers, interfaces and `object` types are not classes here.
    Methods implemented through an include file are not in the tree (accepted false negative).
    FP-F4 (1.67): a SHORT ACCESSOR -- a method named Get* / Set* whose implementation spans at most ACCESSOR_MAX_LINES
    lines -- is not counted (generated property getters / setters are size without logic), and a class whose methods are
    at least thresholds."class-too-large.accessor-pct" (default 90) per cent short accessors is a generated data class
    and is not reported at all (MEASURE-ON: 10 of 28 samples were DB-RAD / settings accessor classes).
  routine-nesting-depth (G1.6, complexity, info): a routine with more than max_depth (thresholds."routine-nesting-depth",
    default 2 since 1.68, was 1) defProc ancestors reports on its header ("nested N levels deep"); a routine with more than max_nested
    (thresholds."routine-nesting-depth.max-nested", default 6 since 1.68, was 3) directly nested routines reports on its own header.
    Anonymous methods are not routines here; a forward declaration of a nested routine is a declProc, not counted.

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
  /// <summary>Rule id: a class whose methods hold more implementation lines than the threshold.</summary>
  RULE_CLASS_TOO_LARGE = 'class-too-large';
  /// <summary>Rule id: a routine nested too deep, or holding too many nested routines.</summary>
  RULE_ROUTINE_NESTING_DEPTH = 'routine-nesting-depth';
  /// <summary>Default for class-too-large: implementation lines of one class.</summary>
  DEFAULT_CLASS_LINES = 1500;
  /// <summary>Default max_depth of routine-nesting-depth: defProc ancestors a routine may have.</summary>
  DEFAULT_MAX_DEPTH = 2;  { 1.68 DEFAULTS168: was 1 (DefaultReasonFor('routine-nesting-depth')) }
  /// <summary>Default max_nested of routine-nesting-depth: routines one routine may directly nest.</summary>
  DEFAULT_MAX_NESTED = 6;  { 1.68 DEFAULTS168: was 3 }
  /// <summary>Config threshold key of max_nested (max_depth uses the rule id itself).</summary>
  THRESHOLD_MAX_NESTED = 'routine-nesting-depth.max-nested';
  /// <summary>Longest implementation (lines, header to end) of a Get* / Set* method that class-too-large treats as a
  /// short accessor and does not count.</summary>
  ACCESSOR_MAX_LINES = 6;
  /// <summary>Default for class-too-large.accessor-pct: a class whose methods are at least this many per cent short
  /// accessors is a generated data class and is not reported.</summary>
  DEFAULT_ACCESSOR_PCT = 90;
  /// <summary>Config threshold key of the accessor share above which class-too-large skips a class (101 = never skip).</summary>
  THRESHOLD_ACCESSOR_PCT = 'class-too-large.accessor-pct';

type
  /// <summary>The two RC-G1 coded checks over one unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile (DRagLint.V167.RCG1.pas)</para>
  /// <para>Used in units: DRagLint.V167.RCG1</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcg1Checks = class
  public
    /// <summary>G1.1: classes whose method implementations, short accessors not counted, exceed a line threshold.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AThreshold">Largest class size (implementation lines of methods that are not short accessors) that is
    /// not reported.</param>
    /// <param name="AAccessorPct">A class whose methods are at least this many per cent short Get* / Set* accessors
    /// (at most ACCESSOR_MAX_LINES lines) is a generated data class and is never reported; 101 or more disables the skip.</param>
    /// <returns>One finding per oversized class, on its type name, in source order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile (DRagLint.V167.RCG1.pas)</para>
    /// <para>Calls: CmpText, CollectMethod, DRagLint.V151.CMP.Support.CmpFinding, DRagLint.V167.RCG1.CountOf, DRagLint.V167.RCG1.PathKey, DRagLint.V167.RCG1.TRcg1Checks.ClassTooLarge.Walk, Integer, IsAccessorName, PlainClass, System.Generics.Collections.TDictionary.Create/0 (+8 more)</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpFinding"/>
    /// <seealso cref="DRagLint.V167.RCG1.CountOf"/>
    /// <seealso cref="DRagLint.V167.RCG1.PathKey"/>
    /// <seealso cref="DRagLint.V167.RCG1.TRcg1Checks.ClassTooLarge.Walk"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ClassTooLarge(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; AThreshold: Integer;
      AAccessorPct: Integer = DEFAULT_ACCESSOR_PCT): TArray<TLintFinding>; static;
    /// <summary>G1.6: routines nested deeper than AMaxDepth or nesting more than AMaxNested routines.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AMaxDepth">Most defProc ancestors a routine may have.</param>
    /// <param name="AMaxNested">Most routines one routine may nest directly.</param>
    /// <returns>Findings on routine headers, in source order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile (DRagLint.V167.RCG1.pas)</para>
    /// <para>Calls: CmpFinding, DRagLint.V167.RCG1.TRcg1Checks.RoutineNesting.Walk, Format, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCG1.TRcg1Checks.RoutineNesting.Walk"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V167.RCG1.TRcg1Checks.ClassTooLarge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RoutineNesting(const AFile: string; const ARoot: TTSNode; AMaxDepth, AMaxNested: Integer): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v167 lane RC-G1; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV167RCG1Rules = class
  public
    /// <summary>Declares the two rule ids (both complexity / info, default OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the rules this run enabled, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no RC-G1 rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.Config.TLintConfig.ThresholdFor, DRagLint.V167.RCG1.TRcg1Checks.ClassTooLarge, DRagLint.V167.RCG1.TRcg1Checks.RoutineNesting, DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ThresholdFor"/>
    /// <seealso cref="DRagLint.V167.RCG1.TRcg1Checks.ClassTooLarge"/>
    /// <seealso cref="DRagLint.V167.RCG1.TRcg1Checks.RoutineNesting"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile.Enabled"/>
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
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckProject"/>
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
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG1.TV167RCG1Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  SEV_INFO = 'info';
  CATEGORY = 'complexity';
  N_ROUTINE = 'defProc';
  N_TYPE_DECL = 'declType';
  N_CLASS = 'declClass';
  N_KW_CLASS = 'kClass';
  N_GENERIC_DOT = 'genericDot';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_TYPE = 'type';
  F_LHS = 'lhs';
  GENERIC_OPEN = '<';
  GENERIC_CLOSE = '>';
  F_RHS = 'rhs';
  ACCESSOR_GET = 'Get';
  ACCESSOR_SET = 'Set';
  PERCENT = 100;

type
  { One class declaration found by the walk. }
  TClassDecl = record
    Path: string;
    NameNode: TTSNode;
  end;

{ A class path or lhs text without blanks and without generic arguments, lower-cased. }
function PathKey(const AText: string): string;
begin
  var LBuilder: TStringBuilder:= TStringBuilder.Create;
  try
    var LDepth: Integer:= 0;
    for var C: Char in AText do
    begin
      if C = GENERIC_OPEN then Inc(LDepth)
      else if C = GENERIC_CLOSE then Dec(LDepth)
      else if (LDepth = 0) and (C > ' ') then LBuilder.Append(C);
    end;
    Result:= LowerCase(LBuilder.ToString);
  finally
    LBuilder.Free;
  end;
end;

{ The declClass node of a declType's `type:` child when it is a plain `class` (kClass first); a null node otherwise. }
function PlainClass(const AType: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if AType.IsNull then Exit;
  var LCand: TTSNode:= AType;
  if LCand.NodeType <> N_CLASS then
  begin
    LCand:= Default(TTSNode);
    for var I: Integer:= 0 to AType.NamedChildCount - 1 do
      if AType.NamedChild(I).NodeType = N_CLASS then LCand:= AType.NamedChild(I);
  end;
  if (not LCand.IsNull) and (LCand.ChildCount > 0) and (LCand.Child(0).NodeType = N_KW_CLASS) then Result:= LCand;
end;

{ True for a Get* / Set* method name: the prefix, then an upper-case letter, a digit or an underscore (GetName, Set_X;
  not Setup or Getaway). Both prefixes have the same length. }
function IsAccessorName(const AName: string): Boolean;
begin
  var LLen: Integer:= Length(ACCESSOR_GET);
  Result:= (Length(AName) > LLen) and CharInSet(AName[LLen + 1], ['A'..'Z', '0'..'9', '_']) and
    (SameText(Copy(AName, 1, LLen), ACCESSOR_GET) or SameText(Copy(AName, 1, LLen), ACCESSOR_SET));
end;

{ The count stored under AKey; 0 when absent. }
function CountOf(const ADict: TDictionary<string, Integer>; const AKey: string): Integer;
begin
  if not ADict.TryGetValue(AKey, Result) then Result:= 0;
end;

class function TRcg1Checks.ClassTooLarge(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; AThreshold: Integer;
  AAccessorPct: Integer): TArray<TLintFinding>;
var
  LClasses: TList<TClassDecl>;
  LLines, LMethods, LAccessors: TDictionary<string, Integer>;

  procedure CollectMethod(const ADef: TTSNode);
  begin
    var LHdr: TTSNode:= ADef.ChildByField(F_HEADER);
    if LHdr.IsNull then Exit;
    var LName: TTSNode:= LHdr.ChildByField(F_NAME);
    if LName.IsNull or (LName.NodeType <> N_GENERIC_DOT) then Exit;
    var LLhs: TTSNode:= LName.ChildByField(F_LHS);
    if LLhs.IsNull then Exit;
    var LKey: string:= PathKey(CmpText(ASrc, LLhs));
    var LSpan: Integer:= Integer(ADef.EndPoint.Row) - Integer(ADef.StartPoint.Row) + 1;
    var LRhs: TTSNode:= LName.ChildByField(F_RHS);
    if (LSpan <= ACCESSOR_MAX_LINES) and (not LRhs.IsNull) and IsAccessorName(Trim(CmpText(ASrc, LRhs))) then
    begin
      LAccessors.AddOrSetValue(LKey, CountOf(LAccessors, LKey) + 1);
      Exit;
    end;
    LLines.AddOrSetValue(LKey, CountOf(LLines, LKey) + LSpan);
    LMethods.AddOrSetValue(LKey, CountOf(LMethods, LKey) + 1);
  end;

  procedure Walk(const N: TTSNode; const APrefix: string);
  begin
    if N.IsNull then Exit;
    var LPrefix: string:= APrefix;
    if N.NodeType = N_TYPE_DECL then
    begin
      var LName: TTSNode:= N.ChildByField(F_NAME);
      if (not LName.IsNull) and (not PlainClass(N.ChildByField(F_TYPE)).IsNull) then
      begin
        var LDecl: TClassDecl;
        LDecl.Path:= APrefix + Trim(CmpText(ASrc, LName));
        LDecl.NameNode:= LName;
        LClasses.Add(LDecl);
        LPrefix:= LDecl.Path + '.';
      end;
    end
    else if N.NodeType = N_ROUTINE then CollectMethod(N);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), LPrefix);
  end;

begin
  LClasses:= TList<TClassDecl>.Create;
  LLines:= TDictionary<string, Integer>.Create;
  LMethods:= TDictionary<string, Integer>.Create;
  LAccessors:= TDictionary<string, Integer>.Create;
  var LOut: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    Walk(ARoot, '');
    for var LDecl: TClassDecl in LClasses do
    begin
      var LKey: string:= PathKey(LDecl.Path);
      var LTotal: Integer:= CountOf(LLines, LKey);
      var LAcc: Integer:= CountOf(LAccessors, LKey);
      var LCount: Integer:= CountOf(LMethods, LKey);
      if (LTotal <= AThreshold) or (LAcc * PERCENT >= AAccessorPct * (LAcc + LCount)) then Continue;
      var LAccNote: string:= if LAcc > 0 then Format('; %d short Get/Set accessors not counted', [LAcc]) else '';
      LOut.Add(CmpFinding(AFile, RULE_CLASS_TOO_LARGE, SEV_INFO,
        Format('%s: %d implementation lines in %d methods (threshold %d)', [LDecl.Path, LTotal, LCount, AThreshold]) + LAccNote,
        LDecl.NameNode, LDecl.NameNode));
    end;
    Result:= LOut.ToArray;
  finally
    LOut.Free;
    LAccessors.Free;
    LMethods.Free;
    LLines.Free;
    LClasses.Free;
  end;
end;

class function TRcg1Checks.RoutineNesting(const AFile: string; const ARoot: TTSNode; AMaxDepth, AMaxNested: Integer): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;

  procedure Walk(const N: TTSNode; AAncestors: Integer);
  begin
    if N.IsNull then Exit;
    var LChildAncestors: Integer:= AAncestors;
    if N.NodeType = N_ROUTINE then
    begin
      var LHdr: TTSNode:= N.ChildByField(F_HEADER);
      if LHdr.IsNull then LHdr:= N;
      if AAncestors > AMaxDepth then
        LOut.Add(CmpFinding(AFile, RULE_ROUTINE_NESTING_DEPTH, SEV_INFO,
          Format('This routine is nested %d levels deep (limit %d): move it out or flatten the helper chain', [AAncestors, AMaxDepth]), LHdr, LHdr));
      var LNested: Integer:= 0;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do
        if N.NamedChild(I).NodeType = N_ROUTINE then Inc(LNested);
      if LNested > AMaxNested then
        LOut.Add(CmpFinding(AFile, RULE_ROUTINE_NESTING_DEPTH, SEV_INFO,
          Format('This routine has %d nested routines (limit %d): move some of them out', [LNested, AMaxNested]), LHdr, LHdr));
      Inc(LChildAncestors);
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), LChildAncestors);
  end;

begin
  LOut:= TList<TLintFinding>.Create;
  try
    Walk(ARoot, 0);
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

class procedure TV167RCG1Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_CLASS_TOO_LARGE, CATEGORY, SEV_INFO, 'A class whose method implementations add up to more than ' +
    '1500 lines (threshold class-too-large): the sum over every Class.Method of the unit, nested classes counted under their own ' +
    'path; short Get*/Set* accessors (at most 6 lines) are not counted, and a class whose methods are 90 % or more such ' +
    'accessors (class-too-large.accessor-pct) is a generated data class and is skipped. Records, helpers, interfaces and object ' +
    'types are not classes here. Split the class', True));
  ADecls.Add(V151Rule(RULE_ROUTINE_NESTING_DEPTH, CATEGORY, SEV_INFO, 'A routine nested inside more than max_depth (2) routines, ' +
    'or a routine that directly nests more than max_nested (6) routines. Anonymous methods and forward declarations are not ' +
    'counted. Move the helpers out', True));
end;

class function TV167RCG1Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LSize: Boolean:= Enabled(RULE_CLASS_TOO_LARGE);
  var LNest: Boolean:= Enabled(RULE_ROUTINE_NESTING_DEPTH);
  if not (LSize or LNest) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  if LSize then
    Result:= Result + TRcg1Checks.ClassTooLarge(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode,
      ACtx.Cfg.ThresholdFor(RULE_CLASS_TOO_LARGE, DEFAULT_CLASS_LINES),
      ACtx.Cfg.ThresholdFor(THRESHOLD_ACCESSOR_PCT, DEFAULT_ACCESSOR_PCT));
  if LNest then
    Result:= Result + TRcg1Checks.RoutineNesting(ACtx.Path, LParsed.Tree.RootNode,
      ACtx.Cfg.ThresholdFor(RULE_ROUTINE_NESTING_DEPTH, DEFAULT_MAX_DEPTH),
      ACtx.Cfg.ThresholdFor(THRESHOLD_MAX_NESTED, DEFAULT_MAX_NESTED));
end;

class function TV167RCG1Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@9f6b -- REVIEWED 2026-12-04 v167 RC-G1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCG1Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@df52 -- REVIEWED 2026-12-04 v167 RC-G1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCG1Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@2a3f -- REVIEWED 2026-12-04 v167 RC-G1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.