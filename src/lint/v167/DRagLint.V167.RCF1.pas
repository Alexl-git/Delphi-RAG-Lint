unit DRagLint.V167.RCF1;

{ Wave v167 (1.67) lane RC-F1 -- the one CODED rule of PLAN-RULES-167 P1.1 (F1.5 pascal-style-result, research row
  #52). The other five RC-F1 rules are tree-sitter queries (rules\<id>.scm/.json); their coded fixers live in
  DRagLint.Fix.V167.RCF1. Reads ONE unit's parse tree: no index, no library, no extractor fact.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText).

  pascal-style-result (refactoring hint, default OFF): inside a function, `F := Expr` where F is the function's own
    name sets the result the Turbo Pascal way; `Result := Expr` says the same thing and survives a rename.
    Silent when: Expr reads F as a word (`F := F + 1` is a recursive call); the unit switches extended syntax off
    before the routine (the X- / EXTENDEDSYNTAX OFF switch: Result does not exist); the assignment sits in a nested
    routine or an anonymous method (that one has its own result) or in a `with` body (F and Result may bind to a
    member of the with subject); the routine declares a local / parameter named Result; the function itself is named
    Result (`Result := X` there already is the result variable). }
interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a function sets its result by assigning to its own name.</summary>
  RULE_PASCAL_STYLE_RESULT = 'pascal-style-result';

type
  /// <summary>The RC-F1 coded rule over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V167.RCF1.TV167RCF1Rules.CheckFile (DRagLint.V167.RCF1.pas)</para>
  /// <para>Used in units: DRagLint.V167.RCF1</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcf1Checks = class
  public
    /// <summary>Runs pascal-style-result over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per offending assignment, on its left-hand name token; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCF1.TV167RCF1Rules.CheckFile (DRagLint.V167.RCF1.pas)</para>
    /// <para>Calls: DRagLint.V167.RCF1.TRcf1Run.Create, DRagLint.V167.RCF1.TRcf1Run.Run</para>
    /// <para>Returns: LRun.Run</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF1.TRcf1Run.Create"/>
    /// <seealso cref="DRagLint.V167.RCF1.TRcf1Run.Run"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v167 lane RC-F1; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV167RCF1Rules = class
  public
    /// <summary>Declares every rule id this lane emits from code (pascal-style-result: a refactoring hint, OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: pascal-style-result when this run enabled it, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when the rule is not enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.Config.TLintConfig.IsEnabled, DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V167.RCF1.TRcf1Checks.Check, System.SysUtils.SameText/2, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TRcf1Checks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.IsEnabled"/>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="DRagLint.V167.RCF1.TRcf1Checks.Check"/>
    /// <seealso cref="System.SysUtils.SameText"/>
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
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckProject"/>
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
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCF1.TV167RCF1Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

/// <summary>True when the text holds a switch directive that turns extended syntax OFF
/// (the X- or EXTENDEDSYNTAX OFF switch, also inside a combined H+,X- switch).</summary>
/// <param name="AText">Source text (any part of a unit).</param>
/// <returns>True when such a directive occurs anywhere in AText.</returns>
/// <remarks>
/// Shared with the fixer (DRagLint.Fix.V167.RCF1), which re-checks it before rewriting.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Fix.V167.RCF1.FixPascalStyleResult (DRagLint.Fix.V167.RCF1.pas), DRagLint.V167.RCF1.TRcf1Run.CheckRoutine (DRagLint.V167.RCF1.pas)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3</para>
/// <para>Returns: TRegEx.IsMatch(AText, RX_X_OFF, [roIgnoreCase])</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExtendedSyntaxSwitchedOff(const AText: string): Boolean;

implementation

uses
  System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V165.RCA
  ;

const
  CATEGORY = 'refactoring';
  SEVERITY = 'hint';
  MSG = 'Function result set by assigning to the function name (Turbo Pascal style); write Result := ...';
  RX_X_OFF = '\{\$(?:[A-Z]\s*[+-]\s*,\s*)*X\s*-|\{\$EXTENDEDSYNTAX\s+OFF';
  RESULT_NAME = 'result';

function ExtendedSyntaxSwitchedOff(const AText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AText, RX_X_OFF, [roIgnoreCase]);
end;

type
  { One run over one unit. }
  TRcf1Run = class
  private
    FFile: string;
    FSrc: TBytes;
    FRoot: TTSNode;
    FOut: TList<TLintFinding>;
    function FunctionName(const ADef: TTSNode): string;
    function DeclaresName(const ANode: TTSNode; const AName: string): Boolean;
    procedure Walk(const ANode: TTSNode; const AName: string);
    procedure CheckRoutine(const ADef: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TRcf1Run.Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FOut:= TList<TLintFinding>.Create;
end;

destructor TRcf1Run.Destroy;
begin
  FOut.Free;
  inherited Destroy;
end;

{ The lower-case name of the function ADef implements; '' for a procedure, constructor, destructor, operator, a
  name shape that is not a plain identifier (generic routines), or a function named Result. }
function TRcf1Run.FunctionName(const ADef: TTSNode): string;
begin
  Result:= '';
  var LHeader: TTSNode:= ADef.ChildByField('header');
  if LHeader.IsNull or (LHeader.NodeType <> 'declProc') then Exit;
  var LIsFunction: Boolean:= False;
  for var I: Integer:= 0 to LHeader.ChildCount - 1 do
    if LHeader.Child(I).NodeType = 'kFunction' then LIsFunction:= True;
  if not LIsFunction then Exit;
  var LName: TTSNode:= LHeader.ChildByField('name');
  if (not LName.IsNull) and (LName.NodeType = 'genericDot') then LName:= LName.ChildByField('rhs');
  if LName.IsNull or (LName.NodeType <> 'identifier') then Exit;
  Result:= CmpLow(FSrc, LName);
  if Result = RESULT_NAME then Result:= '';  { a function NAMED Result: its name already is the result variable }
end;

{ True when ANode (a routine header or its local sections) declares a variable, constant or parameter named
  AName (lower case). Nested routines are not entered: their declarations do not shadow this routine's names. }
function TRcf1Run.DeclaresName(const ANode: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  if ANode.IsNull or (ANode.NodeType = 'defProc') then Exit;
  { the names are the direct identifier children (the type sits below a type / typeref node) }
  if (ANode.NodeType = 'declVar') or (ANode.NodeType = 'declConst') or (ANode.NodeType = 'declArg') then
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if (ANode.NamedChild(I).NodeType = 'identifier') and (CmpLow(FSrc, ANode.NamedChild(I)) = AName) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if DeclaresName(ANode.NamedChild(I), AName) then Exit(True);
end;

procedure TRcf1Run.Walk(const ANode: TTSNode; const AName: string);
begin
  if ANode.IsNull then Exit;
  var LKind: string:= ANode.NodeType;
  { another routine's result, an anonymous method's own result, a with subject's members }
  if (LKind = 'defProc') or (LKind = 'lambda') or (LKind = 'with') then Exit;
  if LKind = 'assignment' then
  begin
    var LLhs: TTSNode:= ANode.ChildByField('lhs');
    var LRhs: TTSNode:= ANode.ChildByField('rhs');
    if (not LLhs.IsNull) and (LLhs.NodeType = 'identifier') and (CmpLow(FSrc, LLhs) = AName)
      and (LRhs.IsNull or not TRegEx.IsMatch(MaskCode(CmpText(FSrc, LRhs)), '\b' + TRegEx.Escape(AName) + '\b', [roIgnoreCase])) then
      FOut.Add(CmpFinding(FFile, RULE_PASCAL_STYLE_RESULT, SEVERITY, MSG, LLhs, LLhs));
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(I), AName);
end;

procedure TRcf1Run.CheckRoutine(const ADef: TTSNode);
begin
  var LBody: TTSNode:= ADef.ChildByField('body');
  if LBody.IsNull then Exit;
  var LName: string:= FunctionName(ADef);
  if LName = '' then Exit;
  { 2.8 PREC28-B: a method P may have a local P; the assignment then sets that variable }
  if DeclaresName(ADef.ChildByField('header'), RESULT_NAME) or DeclaresName(ADef.ChildByField('header'), LName) then Exit;
  for var I: Integer:= 0 to ADef.NamedChildCount - 1 do
    if ((ADef.NamedChild(I).NodeType = 'declVars') or (ADef.NamedChild(I).NodeType = 'declConsts'))
      and (DeclaresName(ADef.NamedChild(I), RESULT_NAME) or DeclaresName(ADef.NamedChild(I), LName)) then Exit;
  { the switch can sit anywhere above the routine, in the unit text before it }
  var LBefore: TBytes:= Copy(FSrc, 0, Integer(ADef.StartByte));
  if ExtendedSyntaxSwitchedOff(TEncoding.UTF8.GetString(LBefore)) then Exit;
  for var I: Integer:= 0 to LBody.NamedChildCount - 1 do Walk(LBody.NamedChild(I), LName);
end;

function TRcf1Run.Run: TArray<TLintFinding>;
begin
  var LDefs: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(FRoot, 'defProc', LDefs);
    for var D: TTSNode in LDefs do CheckRoutine(D);
  finally
    LDefs.Free;
  end;
  Result:= FOut.ToArray;
end;

class function TRcf1Checks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
begin
  var LRun: TRcf1Run:= TRcf1Run.Create(AFile, ASrc, ARoot);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

class procedure TV167RCF1Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_PASCAL_STYLE_RESULT, CATEGORY, SEVERITY, 'A function sets its result by assigning to ' +
    'its own name (F := Expr) instead of Result := Expr. Silent for a recursive read of F on the right-hand side, ' +
    'under the X- switch, inside a nested routine, anonymous method or with body, and when the routine declares a Result ' +
    'of its own', False)); { OFF since 2.12, profile style }
end;

class function TV167RCF1Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ((SameText(ACtx.NarrowRule, RULE_PASCAL_STYLE_RESULT) or ACtx.Cfg.IsEnabled(RULE_PASCAL_STYLE_RESULT))
    and ACtx.Wants(RULE_PASCAL_STYLE_RESULT)) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TRcf1Checks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode);
end;

class function TV167RCF1Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@4ccf -- REVIEWED 2026-12-05 v167 RC-F1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCF1Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@1042 -- REVIEWED 2026-12-05 v167 RC-F1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCF1Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@6107 -- REVIEWED 2026-12-05 v167 RC-F1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
