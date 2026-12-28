unit DRagLint.V165.RCB;

{ Wave v165 (1.65.0-alpha) lane RC-B -- the thread rules of PLAN-RULES-166 section 3. Called only by
  DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText).

  thread-configured-after-start (RC-B.1, CWE-362, default ON): `T := C.Create(False)` with C a TThread descendant,
    then, later in the SAME statement list, an assignment `T.<member> := ..`. The thread already runs: Execute can
    read the member before the write, and FreeOnTerminate set now races the thread's own end. Reported on the
    member assignment. Create(True), calls `T.X(..)` and a reassignment of T end the case.
  thread-start-in-constructor (RC-B.2, CWE-362, default ON): a constructor of a TThread descendant whose body calls
    Start / Resume (bare or Self-qualified) as a statement. On Delphi 2010+ TThread.AfterConstruction starts a
    Create(False) thread after the WHOLE constructor chain; an explicit Start inside a constructor runs Execute
    before a descendant's constructor has set its fields. Calls on another object, inside an anonymous method or a
    nested routine are not reported.
  The third rule of the lane, waitfor-synchronize-deadlock, lives in DRagLint.V270.MainDeadlock since 2.8.
  Without an index (Store nil) or when the index does not know the class, nothing is reported. }
interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a member of a running thread (Create(False)) assigned after the Create.</summary>
  RULE_THREAD_CONFIGURED_AFTER_START = 'thread-configured-after-start';
  /// <summary>Rule id: Start / Resume called inside a constructor of a TThread descendant.</summary>
  RULE_THREAD_START_IN_CONSTRUCTOR = 'thread-start-in-constructor';

type
  /// <summary>The two per-file RC-B rules over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Reads the index only for class ancestry.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V165.RCB.TV165RCBRules.CheckFile (DRagLint.V165.RCB.pas)</para>
  /// <para>Used in units: DRagLint.V165.RCB</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcbChecks = class
  public
    /// <summary>Runs thread-configured-after-start and thread-start-in-constructor over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AStore">The project index; must not be nil.</param>
    /// <param name="ALibStore">The platform library index, or nil.</param>
    /// <param name="AFileId">The file's id in AStore; decides between two classes of one name.</param>
    /// <param name="AWantCfg">True to run thread-configured-after-start.</param>
    /// <param name="AWantCtor">True to run thread-start-in-constructor.</param>
    /// <returns>Findings in source order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.RCB.TV165RCBRules.CheckFile (DRagLint.V165.RCB.pas)</para>
    /// <para>Calls: DRagLint.V165.RCB.TRcbRun.Create, DRagLint.V165.RCB.TRcbRun.Run</para>
    /// <para>Returns: LRun.Run(ARoot, AWantCfg, AWantCtor)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCB.TRcbRun.Create"/>
    /// <seealso cref="DRagLint.V165.RCB.TRcbRun.Run"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; const AStore,
      ALibStore: ISymbolStore; AFileId: Int64; AWantCfg, AWantCtor: Boolean): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v165 lane RC-B; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165RCBRules = class
  public
    /// <summary>Declares the two RC-B rule ids (bug-patterns warnings).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the two per-file thread rules when this run enabled them.</summary>
    /// <param name="ACtx">The file being linted; Store nil means no finding.</param>
    /// <returns>Findings; nil when none, when no RC-B rule is enabled, without an index or when the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V165.RCB.TRcbChecks.Check, DRagLint.V165.RCB.TV165RCBRules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TRcbChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, ACtx.Store, ACtx.LibStore, ACtx.FileId, LCfg, LCtor)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V165.RCB.TRcbChecks.Check"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckFile.Enabled"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.Catalog"/>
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
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.StrUtils
  , DRagLint.Lint.RefTypeRules
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  CATEGORY = 'bug-patterns';
  SEVERITY = 'warning';
  ANCESTOR_THREAD = 'TThread';
  N_ASSIGN = 'assignment';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_IDENT = 'identifier';
  N_STATEMENT = 'statement';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  MSG_CFG = 'The thread created at line %d with Create(False) is already running when %s.%s is assigned here: ' +
    'Execute may read it first (and FreeOnTerminate set now races the thread''s end) -- create it suspended ' +
    '(Create(True)), configure it, then call Start';
  MSG_CTOR = '%s called in the constructor of %s: Execute starts before a descendant''s constructor has run ' +
    '-- create the thread with Create(False) and let AfterConstruction start it, or call Start after the Create';

type
  { One run of the two per-file rules over one unit. }
  TRcbRun = class
  private
    FFile: string;
    FSrc: TBytes;
    FReader: TExprTypeReader;
    FThreads: TDictionary<string, Boolean>;
    FOut: TList<TLintFinding>;
    function Text(const ANode: TTSNode): string;
    function IsThread(const AClass: string): Boolean;
    procedure Emit(const ANode: TTSNode; const ARule, AMsg: string);
    function CreateFalseOf(const AStmt: TTSNode; out AVar, AClass: string): Boolean;
    procedure CheckList(const AList: TTSNode);
    function StartCallName(const AStmt: TTSNode): string;
    procedure WalkCtor(const ANode: TTSNode; const AClass: string);
    procedure CheckCtor(const ADef: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const AStore, ALibStore: ISymbolStore; AFileId: Int64);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode; AWantCfg, AWantCtor: Boolean): TArray<TLintFinding>;
  end;

{ TRcbRun }

constructor TRcbRun.Create(const AFile: string; const ASrc: TBytes; const AStore, ALibStore: ISymbolStore; AFileId: Int64);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FReader:= TExprTypeReader.Create(AStore, ALibStore, AFileId, ASrc);
  FThreads:= TDictionary<string, Boolean>.Create;
  FOut:= TList<TLintFinding>.Create;
end;

destructor TRcbRun.Destroy;
begin
  FOut.Free;
  FThreads.Free;
  FReader.Free;
  inherited Destroy;
end;

function TRcbRun.Text(const ANode: TTSNode): string;
begin
  Result:= if ANode.IsNull then '' else Trim(CmpText(FSrc, ANode));
end;

function TRcbRun.IsThread(const AClass: string): Boolean;
begin
  var LKey: string:= LowerCase(CmpLeaf(AClass));
  if FThreads.TryGetValue(LKey, Result) then Exit;
  Result:= (LKey <> '') and (FReader.Descends(LKey, ANCESTOR_THREAD) = tdYes);
  FThreads.Add(LKey, Result);
end;

procedure TRcbRun.Emit(const ANode: TTSNode; const ARule, AMsg: string);
begin
  FOut.Add(CmpFinding(FFile, ARule, SEVERITY, AMsg, ANode, ANode));
end;

{ `V := C.Create(False)` -> AVar = V, AClass = C (its last dotted part). }
function TRcbRun.CreateFalseOf(const AStmt: TTSNode; out AVar, AClass: string): Boolean;
begin
  Result:= False;
  AVar:= '';
  AClass:= '';
  if AStmt.NodeType <> N_ASSIGN then Exit;
  var LLhs: TTSNode:= AStmt.ChildByField(F_LHS);
  var LRhs: TTSNode:= AStmt.ChildByField(F_RHS);
  if LLhs.IsNull or LRhs.IsNull or (LLhs.NodeType <> N_IDENT) or (LRhs.NodeType <> N_CALL) then Exit;
  var LEnt: TTSNode:= LRhs.ChildByField(F_ENTITY);
  var LArgs: TTSNode:= LRhs.ChildByField(F_ARGS);
  if LEnt.IsNull or LArgs.IsNull or (LEnt.NodeType <> N_DOT) or (LArgs.NamedChildCount < 1) then Exit;
  if not SameText(Text(LEnt.ChildByField(F_RHS)), 'Create') then Exit;
  if not SameText(Text(LArgs.NamedChild(0)), 'False') then Exit;
  AVar:= Text(LLhs);
  AClass:= Text(LEnt.ChildByField(F_LHS));
  Result:= (AVar <> '') and (AClass <> '');
end;

procedure TRcbRun.CheckList(const AList: TTSNode);
var
  LVar, LClass: string;
begin
  var LRunning: string:= '';
  var LCreateLine: Integer:= 0;
  for var I: Integer:= 0 to AList.NamedChildCount - 1 do
  begin
    var LStmt: TTSNode:= AList.NamedChild(I);
    if CreateFalseOf(LStmt, LVar, LClass) then
    begin
      LRunning:= if IsThread(LClass) then LVar else '';
      LCreateLine:= Integer(LStmt.StartPoint.Row) + 1;
      Continue;
    end;
    if LRunning = '' then Continue;
    { REVFIX-165: a call on the thread (T.Terminate, T.WaitFor ...) ends the case, as the comment above says }
    if LStmt.NodeType <> N_ASSIGN then
    begin
      if StartsText(LowerCase(LRunning) + '.', LowerCase(Text(LStmt))) then LRunning:= '';
      Continue;
    end;
    var LLhs: TTSNode:= LStmt.ChildByField(F_LHS);
    if LLhs.IsNull then Continue;
    if (LLhs.NodeType = N_IDENT) and SameText(Text(LLhs), LRunning) then
      LRunning:= ''
    else if (LLhs.NodeType = N_DOT) and (LLhs.ChildByField(F_LHS).NodeType = N_IDENT)
      and SameText(Text(LLhs.ChildByField(F_LHS)), LRunning) then
      Emit(LStmt, RULE_THREAD_CONFIGURED_AFTER_START,
        Format(MSG_CFG, [LCreateLine, LRunning, Text(LLhs.ChildByField(F_RHS))]));
  end;
end;

{ 'Start' / 'Resume' when the statement is a bare or Self-qualified call of one with no argument, else ''. }
function TRcbRun.StartCallName(const AStmt: TTSNode): string;
begin
  Result:= '';
  if AStmt.NamedChildCount <> 1 then Exit;
  var LExpr: TTSNode:= AStmt.NamedChild(0);
  if LExpr.NodeType = N_CALL then
  begin
    var LArgs: TTSNode:= LExpr.ChildByField(F_ARGS);
    if (not LArgs.IsNull) and (LArgs.NamedChildCount > 0) then Exit;
    LExpr:= LExpr.ChildByField(F_ENTITY);
    if LExpr.IsNull then Exit;
  end;
  var LName: string:= '';
  if LExpr.NodeType = N_IDENT then LName:= Text(LExpr)
  else if (LExpr.NodeType = N_DOT) and SameText(Text(LExpr.ChildByField(F_LHS)), 'Self') then
    LName:= Text(LExpr.ChildByField(F_RHS));
  if SameText(LName, 'Start') or SameText(LName, 'Resume') then Result:= LName;
end;

procedure TRcbRun.WalkCtor(const ANode: TTSNode; const AClass: string);
begin
  if ANode.IsNull or (ANode.NodeType = 'lambda') or (ANode.NodeType = 'defProc') then Exit;
  if ANode.NodeType = N_STATEMENT then
  begin
    var LName: string:= StartCallName(ANode);
    if LName <> '' then
      Emit(ANode, RULE_THREAD_START_IN_CONSTRUCTOR, Format(MSG_CTOR, [LName, AClass]));
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do WalkCtor(ANode.NamedChild(I), AClass);
end;

procedure TRcbRun.CheckCtor(const ADef: TTSNode);
begin
  var LHdr: TTSNode:= ADef.ChildByField('header');
  if LHdr.IsNull or (LHdr.ChildCount = 0) or (LHdr.Child(0).NodeType <> 'kConstructor') then Exit;
  var LName: TTSNode:= LHdr.ChildByField('name');
  if LName.IsNull or (LName.NodeType <> 'genericDot') then Exit;
  var LClass: string:= CmpLeaf(Text(LName.ChildByField(F_LHS)));
  if (LClass = '') or not IsThread(LClass) then Exit;
  var LBody: TTSNode:= ADef.ChildByField('body');
  if LBody.IsNull then Exit;
  for var I: Integer:= 0 to LBody.NamedChildCount - 1 do WalkCtor(LBody.NamedChild(I), LClass);
end;

function TRcbRun.Run(const ARoot: TTSNode; AWantCfg, AWantCtor: Boolean): TArray<TLintFinding>;
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    if AWantCfg then
    begin
      { A statement list: begin..end holds its statements directly, as does the try part of a try. }
      CmpCollect(ARoot, 'block', LNodes);
      CmpCollect(ARoot, 'statements', LNodes);
      CmpCollect(ARoot, 'try', LNodes);
      for var N: TTSNode in LNodes do CheckList(N);
    end;
    if AWantCtor then
    begin
      LNodes.Clear;
      CmpCollect(ARoot, 'defProc', LNodes);
      for var N: TTSNode in LNodes do CheckCtor(N);
    end;
  finally
    LNodes.Free;
  end;
  Result:= FOut.ToArray;
end;

{ TRcbChecks }

class function TRcbChecks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; const AStore,
  ALibStore: ISymbolStore; AFileId: Int64; AWantCfg, AWantCtor: Boolean): TArray<TLintFinding>;
begin
  var LRun: TRcbRun:= TRcbRun.Create(AFile, ASrc, AStore, ALibStore, AFileId);
  try
    Result:= LRun.Run(ARoot, AWantCfg, AWantCtor);
  finally
    LRun.Free;
  end;
end;

{ TV165RCBRules }

class procedure TV165RCBRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_THREAD_CONFIGURED_AFTER_START, CATEGORY, SEVERITY, 'A member of a thread created ' +
    'running (Create(False)) is assigned after the Create -- Execute may already read it; create suspended, ' +
    'configure, then Start; needs an index for the TThread ancestry', True));
  ADecls.Add(V151Rule(RULE_THREAD_START_IN_CONSTRUCTOR, CATEGORY, SEVERITY, 'Start or Resume called inside a ' +
    'constructor of a TThread descendant -- Execute runs before a descendant''s constructor finishes; ' +
    'inherited Create(False) alone is safe (AfterConstruction starts it); needs an index', True));
end;

class function TV165RCBRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  if ACtx.Store = nil then Exit;
  var LCfg: Boolean:= Enabled(RULE_THREAD_CONFIGURED_AFTER_START);
  var LCtor: Boolean:= Enabled(RULE_THREAD_START_IN_CONSTRUCTOR);
  if not (LCfg or LCtor) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TRcbChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, ACtx.Store, ACtx.LibStore, ACtx.FileId, LCfg, LCtor);
end;

class function TV165RCBRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@ab19 -- REVIEWED 2026-12-02 v165 RC-B: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165RCBRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@2ea0 -- REVIEWED 2026-12-02 v165 RC-B: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
