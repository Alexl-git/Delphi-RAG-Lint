unit DRagLint.V165.DivZeroFlow;

{ Wave v165 (1.65.0-alpha) lane S2b -- rule C4 division-by-zero-flow (PLAN-RULES-165 section C; INBOX-sonarqube-gaps
  item 5, Sonar S3518 "zero should not be a possible denominator"). Called only by DRagLint.V151.Dispatch (the ONE
  provider mechanism; INT adds the HelpText and registry rows -- see the lane report).

  division-by-zero-flow: `X / V`, `X div V` or `X mod V` where V is a local, parameter or Result of the routine and a
  definition `V := <literal 0>` (also an inline `var V := 0`) REACHES the division on at least one CFG path -- a
  forward may-analysis over the routine's control-flow graph (DRagLint.Analysis.Cfg + TDataFlowSolver), the same
  graph the flow rules use. A literal 0 written straight into the divisor (`X / 0`) or a zero CONSTANT is
  division-by-zero-literal's, never this rule's.

  WHY NOT data_flows: the brief said "uses the existing data_flows facts". It cannot: data_flows rows end at a call
  argument, a member write, Result, a field, a unit variable or an out parameter (DF_DST_*) -- never at a divisor --
  and a literal emits no row at all (TDataFlowRow remarks: "Literals, constants and nil emit no row"). The rule
  therefore reads the parse tree and builds the CFG itself; no extractor fact, no index read, no re-parse.

  What kills a zero definition (on that path): any other whole-variable assignment, a call argument or `@V` (a call may
  write it -- FP-safe), a `with` item (opaque), the iterator of a `for..in`. A variable a nested routine captures is
  never reported. A partial write (`V.F :=`, `V[I] :=`) neither defines nor kills.

  GUARD (FP control): the division is not reported when V is named, anywhere in the routine BEFORE the division, in an
  if / while / repeat-until / ternary condition, a case selector, or a comparison (`=`, `<>`, `<`, `>`, `<=`, `>=`) --
  `if V > 0 then`, `if V = 0 then Exit`, `(V <> 0) and (X / V > 1)`, `while V = 0 do`. The analysis is not
  path-sensitive; the guard is syntactic and errs toward silence. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a divisor that a literal-0 definition reaches on at least one path.</summary>
  RULE_DIVISION_BY_ZERO_FLOW = 'division-by-zero-flow';

type
  /// <summary>The division-by-zero-flow analysis over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V165.DivZeroFlow.ApplyItem (DRagLint.V165.DivZeroFlow.pas), DRagLint.V165.DivZeroFlow.CollectZeroDefs (DRagLint.V165.DivZeroFlow.pas), DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckFile (DRagLint.V165.DivZeroFlow.pas)</para>
  /// <para>Used in units: DRagLint.V165.DivZeroFlow</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDivZeroFlowChecks = class
  public
    /// <summary>True when ANode is a numeric literal whose value is zero (`0`, `0.0`, `$00`, `0e0`).</summary>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ANode">Any node; a parenthesised literal counts.</param>
    /// <returns>True for a zero literal; False for any other node (a constant, a call, a non-zero literal).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.DivZeroFlow.ApplyItem (DRagLint.V165.DivZeroFlow.pas), DRagLint.V165.DivZeroFlow.CollectZeroDefs (DRagLint.V165.DivZeroFlow.pas)</para>
    /// <para>Calls: DRagLint.V151.CMP.Support.CmpLow, DRagLint.V165.DivZeroFlow.Unparen, System.Math.IsZero/2, System.SysUtils.TFormatSettings.Invariant, System.SysUtils.TryStrToFloat/3, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.Substring/1, System.SysUtils.TStringHelper.Trim/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Returns: False; LText.Substring(1).Trim(['0']) = ''; TryStrToFloat(LText, LValue, TFormatSettings.Invariant) and IsZero(LValue)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpLow"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.Unparen"/>
    /// <seealso cref="System.Math.IsZero"/>
    /// <seealso cref="System.SysUtils.TFormatSettings.Invariant"/>
    /// <seealso cref="System.SysUtils.TryStrToFloat"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsZeroLiteral(const ASrc: TBytes; const ANode: TTSNode): Boolean; static;
    /// <summary>Runs division-by-zero-flow over every routine of one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>Findings in routine order; nil when none. A routine with goto / asm (a skipped CFG) reports nothing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckFile (DRagLint.V165.DivZeroFlow.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.CfgFindProcs, DRagLint.V165.DivZeroFlow.CheckRoutine, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.CfgFindProcs"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.CheckRoutine"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TDivZeroFlowChecks.IsZeroLiteral"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v165 lane S2b; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165DivZeroFlowRules = class
  public
    /// <summary>Declares division-by-zero-flow (bug-patterns, warning, OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas from its parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when the rule is not enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.Config.TLintConfig.IsEnabled, DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V165.DivZeroFlow.TDivZeroFlowChecks.Check, System.SysUtils.SameText/2, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TDivZeroFlowChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.IsEnabled"/>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TDivZeroFlowChecks.Check"/>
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
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckProject"/>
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
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.Math
  , System.Generics.Defaults
  , DRagLint.Analysis.Cfg
  , DRagLint.Analysis.DataFlow
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  SEV_WARNING = 'warning';
  N_ASSIGNMENT = 'assignment';
  N_BINARY = 'exprBinary';
  N_PARENS = 'exprParens';
  N_IDENT = 'identifier';
  N_DEFPROC = 'defProc';
  DIV_OPS: array[0..2] of string = ('/', 'div', 'mod');
  CMP_OPS: array[0..5] of string = ('=', '<>', '<', '>', '<=', '>=');
  COND_OWNERS: array[0..4] of string = ('if', 'ifElse', 'exprIf', 'while', 'repeat');

type
  { May-reach lattice: bit I is True when a `V := 0` definition of var I reaches this point on some path. }
  TZeroReach = class(TInterfacedObject, IDataFlowAnalysis<TArray<Boolean>>)
  strict private
    FVars: TRoutineVarTable;
    FSrc : TBytes;
  public
    constructor Create(AVars: TRoutineVarTable; const ASrc: TBytes);
    function Direction: TFlowDir;
    function Bottom: TArray<Boolean>;
    function Boundary: TArray<Boolean>;
    function Join(const A, B: TArray<Boolean>): TArray<Boolean>;
    function Transfer(const ABlock: TCfgBlock; const AIn: TArray<Boolean>): TArray<Boolean>;
    function Equals(const A, B: TArray<Boolean>): Boolean; reintroduce;
  end;

  { One name mentioned by a guard (condition, case selector, comparison), with its byte offset. }
  TGuardMention = record
    Name : string;
    Start: Integer;
  end;

function InList(const AText: string; const AList: array of string): Boolean;
begin
  Result:= False;
  for var S: string in AList do
    if AText = S then Exit(True);
end;

function Unparen(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do
    Result:= Result.NamedChild(0);
end;

{ Applies one CFG item to the zero-reach state, in place. }
procedure ApplyItem(const AItem: TCfgItem; const ASrc: TBytes; AVars: TRoutineVarTable; var AState: TArray<Boolean>);
var
  LReads, LDefs: TList<Integer>;
  LTgt: Integer;
begin
  if AItem.Opaque then
  begin
    for var I: Integer:= 0 to High(AState) do AState[I]:= False;
    Exit;
  end;
  LReads:= TList<Integer>.Create;
  LDefs:= TList<Integer>.Create;
  try
    CollectReadsAndCallDefs(AItem.Node, ASrc, AVars, LReads, LDefs);
    for var D: Integer in LDefs do AState[D]:= False;
    if AItem.Node.NodeType = N_ASSIGNMENT then
    begin
      LTgt:= AssignmentTargetIndex(AItem.Node, ASrc, AVars);
      if LTgt >= 0 then AState[LTgt]:= TDivZeroFlowChecks.IsZeroLiteral(ASrc, AItem.Node.ChildByField('rhs'));
    end;
  finally
    LReads.Free;
    LDefs.Free;
  end;
end;

{ Clears the state bits of a block's synthetic entry defs (the `for..in` iterator). }
procedure ApplyEntry(const ABlock: TCfgBlock; AVars: TRoutineVarTable; var AState: TArray<Boolean>);
var
  LDummy: TArray<Boolean>;
begin
  if Length(ABlock.EntryDefs) = 0 then Exit;
  LDummy:= Copy(AState);
  ApplyEntryDefs(ABlock, AVars, AState, LDummy, False);
end;

{ TZeroReach }

constructor TZeroReach.Create(AVars: TRoutineVarTable; const ASrc: TBytes);
begin
  inherited Create;
  FVars:= AVars;
  FSrc:= ASrc;
end;

function TZeroReach.Direction: TFlowDir;
begin
  Result:= fdForward;
end;

function TZeroReach.Bottom: TArray<Boolean>;
begin
  SetLength(Result, FVars.Count);
  for var I: Integer:= 0 to High(Result) do Result[I]:= False;
end;

function TZeroReach.Boundary: TArray<Boolean>;
begin
  Result:= Bottom;
end;

function TZeroReach.Join(const A, B: TArray<Boolean>): TArray<Boolean>;
begin
  Result:= Copy(A);
  for var I: Integer:= 0 to Min(High(A), High(B)) do Result[I]:= A[I] or B[I];
end;

function TZeroReach.Transfer(const ABlock: TCfgBlock; const AIn: TArray<Boolean>): TArray<Boolean>;
begin
  Result:= Copy(AIn);
  ApplyEntry(ABlock, FVars, Result);
  for var I: Integer:= 0 to ABlock.Items.Count - 1 do
    ApplyItem(ABlock.Items[I], FSrc, FVars, Result);
end;

function TZeroReach.Equals(const A, B: TArray<Boolean>): Boolean;
begin
  Result:= Length(A) = Length(B);
  if not Result then Exit;
  for var I: Integer:= 0 to High(A) do
    if A[I] <> B[I] then Exit(False);
end;

{ Every identifier under ANode, lower-cased, with its byte offset, appended to AOut. }
procedure CollectIdents(const ASrc: TBytes; const ANode: TTSNode; AOut: TList<TGuardMention>);
var
  LMention: TGuardMention;
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = N_IDENT then
  begin
    LMention.Name:= CmpLow(ASrc, ANode);
    LMention.Start:= Integer(ANode.StartByte);
    AOut.Add(LMention);
    Exit;
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    CollectIdents(ASrc, ANode.NamedChild(I), AOut);
end;

{ The guard mentions of one routine: identifiers in conditions, case selectors and comparisons. }
procedure CollectGuards(const ASrc: TBytes; const ANode: TTSNode; AOut: TList<TGuardMention>);
var
  LKind: string;
  LOp: TTSNode;
begin
  if ANode.IsNull then Exit;
  LKind:= ANode.NodeType;
  if InList(LKind, COND_OWNERS) then
    CollectIdents(ASrc, ANode.ChildByField('condition'), AOut)
  else if LKind = 'case' then
  begin
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    begin
      if (ANode.NamedChild(I).NodeType = 'kOf') or (ANode.NamedChild(I).NodeType = 'caseCase') then Break;
      CollectIdents(ASrc, ANode.NamedChild(I), AOut);
    end;
  end
  else if LKind = N_BINARY then
  begin
    LOp:= ANode.ChildByField('operator');
    if (not LOp.IsNull) and InList(CmpLow(ASrc, LOp), CMP_OPS) then
      CollectIdents(ASrc, ANode, AOut);
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    CollectGuards(ASrc, ANode.NamedChild(I), AOut);
end;

function IsGuarded(const AGuards: TList<TGuardMention>; const AName: string; ADivStart: Integer): Boolean;
begin
  Result:= False;
  for var G: TGuardMention in AGuards do
    if (G.Start < ADivStart) and (G.Name = AName) then Exit(True);
end;

{ Lines of the `V := 0` definitions of the routine, per var index (for the message). }
procedure CollectZeroDefs(const ASrc: TBytes; const ANode: TTSNode; AVars: TRoutineVarTable;
  ADefs: TList<TPair<Integer, TTSNode>>);
var
  LTgt: Integer;
begin
  if ANode.IsNull then Exit;
  if (ANode.NodeType = N_ASSIGNMENT) and TDivZeroFlowChecks.IsZeroLiteral(ASrc, ANode.ChildByField('rhs')) then
  begin
    LTgt:= AssignmentTargetIndex(ANode, ASrc, AVars);
    if LTgt >= 0 then ADefs.Add(TPair<Integer, TTSNode>.Create(LTgt, ANode));
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    CollectZeroDefs(ASrc, ANode.NamedChild(I), AVars, ADefs);
end;

function ZeroDefLine(const ADefs: TList<TPair<Integer, TTSNode>>; AVar, ADivStart: Integer): Integer;
begin
  Result:= 0;
  for var P: TPair<Integer, TTSNode> in ADefs do
    if (P.Key = AVar) and ((Result = 0) or (Integer(P.Value.StartByte) < ADivStart)) then
      Result:= Integer(P.Value.StartPoint.Row) + 1;
end;

type
  { Per-routine state of one check run: what the division scan needs beside the solved state. }
  TRoutineScan = record
    File_ : string;
    Src   : TBytes;
    Vars  : TRoutineVarTable;
    Guards: TList<TGuardMention>;
    Defs  : TList<TPair<Integer, TTSNode>>;
    Best  : TDictionary<Integer, TPair<Integer, TLintFinding>>;  { var index -> (division start byte, finding) }
  end;

{ Records every division under ANode whose bare divisor var is zero-reached in AState and not guarded; per divisor
  var only the FIRST such division in source order is kept (one root cause, one finding). }
procedure ScanDivisions(const AScan: TRoutineScan; const ANode: TTSNode; const AState: TArray<Boolean>);
var
  LOp, LRhs: TTSNode;
  LIdx, LStart: Integer;
  LName: string;
begin
  if ANode.IsNull or (ANode.NodeType = N_DEFPROC) then Exit;
  if ANode.NodeType = N_BINARY then
  begin
    LOp:= ANode.ChildByField('operator');
    LRhs:= Unparen(ANode.ChildByField('rhs'));
    if (not LOp.IsNull) and InList(CmpLow(AScan.Src, LOp), DIV_OPS) and (not LRhs.IsNull)
       and (LRhs.NodeType = N_IDENT) then
    begin
      LName:= CmpLow(AScan.Src, LRhs);
      LIdx:= AScan.Vars.IndexOfAt(LName, Integer(LRhs.StartByte));
      LStart:= Integer(ANode.StartByte);
      var LZero: Boolean:= InRange(LIdx, 0, High(AState)) and AState[LIdx] and not AScan.Vars.Get(LIdx).Captured;
      var LEarlier: Boolean:= LZero and AScan.Best.ContainsKey(LIdx) and (AScan.Best[LIdx].Key <= LStart);
      if LZero and not LEarlier and not IsGuarded(AScan.Guards, LName, LStart) then
        AScan.Best.AddOrSetValue(LIdx, TPair<Integer, TLintFinding>.Create(LStart, CmpFinding(AScan.File_, RULE_DIVISION_BY_ZERO_FLOW, SEV_WARNING,
          Format('Divisor %s can be zero here: the literal 0 assigned at line %d reaches this division on at least one ' +
            'path with no test of %s -- guard it, or give it a non-zero value on every path',
            [AScan.Vars.Get(LIdx).Display, ZeroDefLine(AScan.Defs, LIdx, LStart), AScan.Vars.Get(LIdx).Display]), ANode, ANode)));
    end;
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    ScanDivisions(AScan, ANode.NamedChild(I), AState);
end;

procedure CheckRoutine(const AFile: string; const ASrc: TBytes; const AProc: TTSNode; AOut: TList<TLintFinding>);
var
  LCfg: TCfg;
  LScan: TRoutineScan;
  LIn, LOut: TArray<TArray<Boolean>>;
  LState: TArray<Boolean>;
  LBlock: TCfgBlock;
begin
  LCfg:= TCfgBuilder.Build(AProc, ASrc);
  try
    if LCfg.Skipped then Exit;
    LScan.File_:= AFile;
    LScan.Src:= ASrc;
    LScan.Vars:= TRoutineVarTable.Build(AProc, ASrc, True);
    LScan.Guards:= TList<TGuardMention>.Create;
    LScan.Defs:= TList<TPair<Integer, TTSNode>>.Create;
    LScan.Best:= TDictionary<Integer, TPair<Integer, TLintFinding>>.Create;
    try
      CollectZeroDefs(ASrc, AProc.ChildByField('body'), LScan.Vars, LScan.Defs);
      if LScan.Defs.Count = 0 then Exit;  { no `V := 0` in the routine: nothing can reach }
      CollectGuards(ASrc, AProc, LScan.Guards);
      if not TDataFlowSolver<TArray<Boolean>>.Solve(LCfg, TZeroReach.Create(LScan.Vars, ASrc), LIn, LOut) then Exit;
      for var B: Integer:= 0 to LCfg.BlockCount - 1 do
      begin
        LBlock:= LCfg.Blocks[B];
        LState:= Copy(LIn[B]);
        ApplyEntry(LBlock, LScan.Vars, LState);
        for var I: Integer:= 0 to LBlock.Items.Count - 1 do
        begin
          if not LBlock.Items[I].Opaque then
            ScanDivisions(LScan, LBlock.Items[I].Node, LState);  { the division reads before the item defines }
          ApplyItem(LBlock.Items[I], ASrc, LScan.Vars, LState);
        end;
      end;
      var LSorted: TArray<TPair<Integer, TLintFinding>>:= LScan.Best.Values.ToArray;
      TArray.Sort<TPair<Integer, TLintFinding>>(LSorted, TComparer<TPair<Integer, TLintFinding>>.Construct(
        function(const A, B: TPair<Integer, TLintFinding>): Integer
        begin
          Result:= A.Key - B.Key;
        end));
      for var P: TPair<Integer, TLintFinding> in LSorted do AOut.Add(P.Value);
    finally
      LScan.Best.Free;
      LScan.Defs.Free;
      LScan.Guards.Free;
      LScan.Vars.Free;
    end;
  finally
    LCfg.Free;
  end;
end;

{ TDivZeroFlowChecks }

class function TDivZeroFlowChecks.IsZeroLiteral(const ASrc: TBytes; const ANode: TTSNode): Boolean;
var
  LNode: TTSNode;
  LText: string;
  LValue: Double;
begin
  Result:= False;
  LNode:= Unparen(ANode);
  if LNode.IsNull or (LNode.NodeType <> 'literalNumber') then Exit;
  LText:= CmpLow(ASrc, LNode);
  if LText.StartsWith('$') then
    Exit(LText.Substring(1).Trim(['0']) = '');
  Result:= TryStrToFloat(LText, LValue, TFormatSettings.Invariant) and IsZero(LValue);
end;

class function TDivZeroFlowChecks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;
begin
  LOut:= TList<TLintFinding>.Create;
  try
    for var LProc: TTSNode in CfgFindProcs(ARoot) do
      CheckRoutine(AFile, ASrc, LProc, LOut);
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

{ TV165DivZeroFlowRules }

class procedure TV165DivZeroFlowRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DIVISION_BY_ZERO_FLOW, 'bug-patterns', SEV_WARNING, '`X / V`, `X div V` or `X mod V` where a ' +
    '`V := 0` definition of the local reaches the division on at least one path (flow-sensitive, per routine). A divisor ' +
    'tested in an earlier condition or comparison is not reported; a literal 0 or zero constant divisor is ' +
    'division-by-zero-literal''s', False));
end;

class function TV165DivZeroFlowRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ((SameText(ACtx.NarrowRule, RULE_DIVISION_BY_ZERO_FLOW) or ACtx.Cfg.IsEnabled(RULE_DIVISION_BY_ZERO_FLOW))
     and ACtx.Wants(RULE_DIVISION_BY_ZERO_FLOW)) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TDivZeroFlowChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode);
end;

class function TV165DivZeroFlowRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@79ae -- REVIEWED 2026-12-03 v165 S2b: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165DivZeroFlowRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@c5ac -- REVIEWED 2026-12-03 v165 S2b: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165DivZeroFlowRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@a2f2 -- REVIEWED 2026-12-03 v165 S2b: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
