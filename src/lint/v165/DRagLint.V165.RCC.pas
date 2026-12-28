unit DRagLint.V165.RCC;

{ Wave v165 (1.65.0-alpha) lane RC-C -- the one coded rule of PLAN-RULES-166 section 4: RC-C.1 assign-override-unsafe-cast.
  (RC-C.5 screen-cursor-not-restored was DROPPED: begin-end-pair-not-in-finally already reports the busy-cursor /
  crDefault pair, see the lane report.) It reads ONE unit's parse tree plus the masked text of each routine
  (comments and string literals blanked): no index, no library, no extractor fact.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText).

  assign-override-unsafe-cast (CWE-704, default ON): the implementation of `<C>.Assign(Source: TPersistent)` where
    the unit declares `procedure Assign(..: TPersistent); override` inside class C. (a) a hard cast `T(Source)` with no
    `Source is ..` test before it in the routine; (b) every cast is guarded but the routine has no `inherited` and
    no `raise`, so a Source of another class is silently ignored. `Source as T` is a checked cast and never fires.
    The parameter name comes from the header. A guard is any `Source is` test earlier in the routine (the then
    branch, an `and` chain and an early `if not (Source is T) then Exit` are all that shape). }
interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a hard cast of the Assign parameter without an is test, or an Assign override with no inherited fallback.</summary>
  RULE_ASSIGN_OVERRIDE_CAST = 'assign-override-unsafe-cast';

type
  /// <summary>The RC-C rule over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V165.RCC.TV165RCCRules.CheckFile (DRagLint.V165.RCC.pas)</para>
  /// <para>Used in units: DRagLint.V165.RCC</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRccChecks = class
  public
    /// <summary>Runs the RC-C rule over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>Findings in source order per routine; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.RCC.TV165RCCRules.CheckFile (DRagLint.V165.RCC.pas)</para>
    /// <para>Calls: DRagLint.V165.RCC.TRccRun.Create, DRagLint.V165.RCC.TRccRun.Run</para>
    /// <para>Returns: LRun.Run</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCC.TRccRun.Create"/>
    /// <seealso cref="DRagLint.V165.RCC.TRccRun.Run"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v165 lane RC-C; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165RCCRules = class
  public
    /// <summary>Declares every rule id this lane may emit (assign-override-unsafe-cast: a bug-patterns warning, ON).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the RC-C rule when this run enabled it, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no RC-C rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V165.RCC.TRccChecks.Check, DRagLint.V165.RCC.TV165RCCRules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TRccChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V165.RCC.TRccChecks.Check"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckFile.Enabled"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.Catalog"/>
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
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckProject"/>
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
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCC.TV165RCCRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V165.RCA
  ;

const
  CATEGORY = 'bug-patterns';
  SEVERITY = 'warning';
  N_ROUTINE = 'defProc';
  F_BODY = 'body';
  F_HEADER = 'header';
  RX_OPTS = [roIgnoreCase];

type
  { One run over one unit. }
  TRccRun = class
  private
    FFile: string;
    FSrc: TBytes;
    FRoot: TTSNode;
    FOut: TList<TLintFinding>;
    class function Overriders(const AUnitText: string): THashSet<string>; static;
    procedure Report(const ADef: TTSNode; const AMasked: string; AOffset: Integer; const ARule, AMsg: string);
    procedure ReportHeader(const ADef: TTSNode; const AMsg: string);
    procedure CheckAssign(const ADef: TTSNode; const AMasked: string; AOverriders: THashSet<string>);
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TRccRun.Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FOut:= TList<TLintFinding>.Create;
end;

destructor TRccRun.Destroy;
begin
  FOut.Free;
  inherited Destroy;
end;

{ Lower-case names of the classes that declare `procedure Assign(x: TPersistent); override`. The class is the
  nearest `Name = class` before the declaration. }
class function TRccRun.Overriders(const AUnitText: string): THashSet<string>;
begin
  Result:= THashSet<string>.Create;
  var LClasses: TMatchCollection:= TRegEx.Matches(AUnitText, '\b(\w+)\s*=\s*(packed\s+)?class\b(?!\s+of\b)', RX_OPTS);
  var LDecls: TMatchCollection:= TRegEx.Matches(AUnitText,
    '\bprocedure\s+Assign\s*\(\s*\w+\s*:\s*TPersistent\s*\)\s*;\s*override\b', RX_OPTS);
  for var D: TMatch in LDecls do
  begin
    var LName: string:= '';
    for var C: TMatch in LClasses do
      if C.Index < D.Index then LName:= LowerCase(C.Groups[1].Value);
    if LName <> '' then Result.Add(LName);
  end;
end;

procedure TRccRun.Report(const ADef: TTSNode; const AMasked: string; AOffset: Integer; const ARule, AMsg: string);  // dl:ok duplicate-code@8639 -- REVIEWED 2026-12-03 INT-165: sibling rule-lane scaffolding (per-lane provider pattern); merging lanes is a refactor of its own, not part of the 1.65 integration
begin
  // AOffset is 1-based into the masked body text, which starts where the body node starts.
  var LBody: TTSNode:= ADef.ChildByField(F_BODY);
  var LLine: Integer:= 0;
  var LLineStart: Integer:= 1;
  for var I: Integer:= 1 to AOffset - 1 do
    if AMasked[I] = #10 then
    begin
      Inc(LLine);
      LLineStart:= I + 1;
    end;
  var LCol: Integer:= AOffset - LLineStart + 1;
  if LLine = 0 then LCol:= LCol + TAstParseCache.CharCol(FFile, LBody.StartPoint) - 1;
  var F: TLintFinding:= Default(TLintFinding);
  F.RuleId:= ARule;
  F.Severity:= SEVERITY;
  F.Message:= AMsg;
  F.FilePath:= FFile;
  F.StartLine:= Integer(LBody.StartPoint.Row) + 1 + LLine;
  F.StartCol:= LCol;
  F.EndLine:= F.StartLine;
  F.EndCol:= LCol + 1;
  FOut.Add(F);
end;

procedure TRccRun.ReportHeader(const ADef: TTSNode; const AMsg: string);
begin
  var F: TLintFinding:= Default(TLintFinding);
  F.RuleId:= RULE_ASSIGN_OVERRIDE_CAST;
  F.Severity:= SEVERITY;
  F.Message:= AMsg;
  F.FilePath:= FFile;
  F.StartLine:= Integer(ADef.StartPoint.Row) + 1;
  F.StartCol:= 1;
  F.EndLine:= F.StartLine;
  F.EndCol:= 2;
  FOut.Add(F);
end;

procedure TRccRun.CheckAssign(const ADef: TTSNode; const AMasked: string; AOverriders: THashSet<string>);
const
  MSG_CAST = 'Hard cast of the Assign parameter without an is test: a Source of another class corrupts memory (use Source as T, or test Source is T first)';
  MSG_FALLBACK = 'Assign override never reaches inherited Assign for a Source of another class: it is ignored silently (add else inherited Assign(Source))';
begin
  var LHeader: TTSNode:= ADef.ChildByField(F_HEADER);
  if LHeader.IsNull then Exit;
  var M: TMatch:= TRegEx.Match(CmpText(FSrc, LHeader), '\b(\w+)\s*\.\s*Assign\s*\(\s*(\w+)\s*:\s*TPersistent\s*\)', RX_OPTS);
  if (not M.Success) or not AOverriders.Contains(LowerCase(M.Groups[1].Value)) then Exit;
  var LParam: string:= TRegEx.Escape(M.Groups[2].Value);
  var LIs: TMatch:= TRegEx.Match(AMasked, '\b' + LParam + '\s*(?:\s+is\b|\.\s*InheritsFrom\b)', RX_OPTS);
  var LFirstIs: Integer:= 0;
  if LIs.Success then LFirstIs:= LIs.Index;
  var LUnguarded: Boolean:= False;
  for var C: TMatch in TRegEx.Matches(AMasked, '\bT[A-Z]\w*\s*\(\s*(?i:' + LParam + ')\s*\)') do
    if (LFirstIs = 0) or (LFirstIs > C.Index) then
    begin
      LUnguarded:= True;
      Report(ADef, AMasked, C.Index, RULE_ASSIGN_OVERRIDE_CAST, MSG_CAST);
    end;
  if (not LUnguarded) and (LFirstIs > 0)
    and not TRegEx.IsMatch(AMasked, '\b(inherited|raise)\b', RX_OPTS) then
    ReportHeader(ADef, MSG_FALLBACK);
end;

function TRccRun.Run: TArray<TLintFinding>;
begin
  var LOverriders: THashSet<string>:= nil;
  var LDefs: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    LOverriders:= Overriders(MaskCode(CmpText(FSrc, FRoot)));
    CmpCollect(FRoot, N_ROUTINE, LDefs);
    for var D: TTSNode in LDefs do
    begin
      if D.ChildByField(F_BODY).IsNull then Continue;
      var LMasked: string:= MaskCode(CmpText(FSrc, D.ChildByField(F_BODY)));
      CheckAssign(D, LMasked, LOverriders);
    end;
  finally
    LDefs.Free;
    LOverriders.Free;
  end;
  Result:= FOut.ToArray;
end;

class function TRccChecks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
begin
  var LRun: TRccRun:= TRccRun.Create(AFile, ASrc, ARoot);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

class procedure TV165RCCRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_ASSIGN_OVERRIDE_CAST, CATEGORY, SEVERITY, 'Assign(Source: TPersistent) override that hard-casts ' +
    'Source without an is test, or never reaches inherited Assign for a Source of another class. Source as T is a ' +
    'checked cast and is not reported', True));
end;

class function TV165RCCRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  if not Enabled(RULE_ASSIGN_OVERRIDE_CAST) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TRccChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode);
end;

class function TV165RCCRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@4353 -- REVIEWED 2026-12-02 v165 RC-C: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165RCCRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@bc83 -- REVIEWED 2026-12-02 v165 RC-C: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165RCCRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@c28d -- REVIEWED 2026-12-02 v165 RC-C: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.