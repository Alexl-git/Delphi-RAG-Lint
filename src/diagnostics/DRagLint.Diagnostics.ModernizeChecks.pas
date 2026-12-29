unit DRagLint.Diagnostics.ModernizeChecks;

{ Clippy-parity wave (plan 2026-10-27-clippy-rules-plan.md), lane L12.
  L0 shipped this unit as a STUB: Check returns nil. The lane replaces the body
  and adds the emitted ids to LINT_GATE_MODERNIZE's checker (the ids are already
  in the gate list and in TRuleCatalog.BuiltinRegistry -- a lane registers
  nothing new in CLI.pas or RuleCatalog.pas).
  Rules: index-loop-to-for-in. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Checker for the index-loop-to-for-in rules. Flags ascending zero-based index loops that only read Items[I]; an element handed to a var or out parameter, or a record whose method is called, is no read.</summary>
  /// <remarks>
  /// Stateless; thread-safe. Called from DoLint and DoLintAll behind
  /// LintRuleWants(rule, LINT_GATE_MODERNIZE).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TModernizeChecker = class
  public
    /// <summary>Runs the ModernizeChecks rules against one source file.</summary>
    /// <param name="AFile">Absolute path to the .pas/.inc source file.</param>
    /// <param name="ACfg">Effective lint configuration (thresholds via ThresholdFor).</param>
    /// <param name="AStore">Optional symbol store; nil when the run has no index.</param>
    /// <param name="AFileId">File id within AStore (ignored when AStore is nil).</param>
    /// <returns>One finding per violation; empty when clean or unparsable. The CLI filters by --rule.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: CheckFor, Default, DRagLint.Diagnostics.ModernizeChecks.TModernizeChecker.Check.Walk, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, ElementIsStaticArray, Format, Integer, MakeParamModeLookup, NodeText, ParseBound, ReadsAfter, ScanBody, SpellingIn, Squash, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; Findings</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ModernizeChecks.TModernizeChecker.Check.Walk"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ACfg: TLintConfig;
      const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Core.CodeTokens { SpellingIn }
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Diagnostics.FlowChecks { MakeParamModeLookup }
  ;

const
  HIGH_PREFIX   = 'high(';
  LENGTH_PREFIX = 'length(';
  LENGTH_SUFFIX = ')-1';
  COUNT_SUFFIX  = '.count-1';
  ITEMS_SUFFIX  = '.items';
  { Methods that change a container's size or order: a loop body calling one is not a pure read. }
  MUTATOR_METHODS: array[0..9] of string = ('add', 'addrange', 'insert', 'delete', 'deleterange',
    'remove', 'removeat', 'extract', 'clear', 'setcount');
  { RTL routines that resize or edit their first argument in place. }
  STEP_ROUTINES: array[0..3] of string = ('inc', 'dec', 'include', 'exclude'); { change their first argument, declared nowhere }
  MUTATOR_ROUTINES: array[0..2] of string = ('setlength', 'delete', 'insert');

type
  /// <summary>Per-loop state shared by the body scan helpers.</summary>
  TLoopCtx = record
    Src      : TBytes ;
    LoopVar  : string ;
    Container: string ;
    UseCount : Integer;
    Store    : ISymbolStore; { nil: linted without an index }
    ParamMode: TParamModeLookup; { what a callee does with its Nth argument }
    Bad      : Boolean;
  end;

function NodeText(const ASrc: TBytes; const N: TTSNode): string;
var
  S, E: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  if (E <= S) or (S < 0) or (E > Length(ASrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASrc, S, E - S);
end;

{ Lower-cased text with every blank removed, for shape comparison. }
function Squash(const S: string): string;
var
  C : Char;
  SB: TStringBuilder;
begin
  SB:= TStringBuilder.Create;
  try
    for C in S do
      if not CharInSet(C, [' ', #9, #10, #13]) then SB.Append(LowerCase(C));
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ True when AText is a plain identifier / dotted chain (no calls, no indexes). }
function IsPlainChain(const AText: string): Boolean;
var
  C: Char;
begin
  Result:= AText <> '';
  for C in AText do
    if not (IsNameChar(C) or (C = '.')) then Exit(False);
end;

{ Splits a squashed upper bound High(X) / Length(X)-1 / X.Count-1 into X. }
function ParseBound(const ABound: string; out AContainer: string): Boolean;
begin
  AContainer:= '';
  if StartsStr(HIGH_PREFIX, ABound) and EndsStr(')', ABound) then
    AContainer:= Copy(ABound, Length(HIGH_PREFIX) + 1, Length(ABound) - Length(HIGH_PREFIX) - 1)
  else if StartsStr(LENGTH_PREFIX, ABound) and EndsStr(LENGTH_SUFFIX, ABound) then
    AContainer:= Copy(ABound, Length(LENGTH_PREFIX) + 1,
      Length(ABound) - Length(LENGTH_PREFIX) - Length(LENGTH_SUFFIX))
  else if EndsStr(COUNT_SUFFIX, ABound) then
    AContainer:= Copy(ABound, 1, Length(ABound) - Length(COUNT_SUFFIX));
  Result:= IsPlainChain(AContainer);
end;

function SameSpan(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (not B.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte);
end;

{ True when the subscript N (possibly under .Field / [..] chains) is written to. }
function IsWriteTarget(const N: TTSNode): Boolean;
var
  Cur, P: TTSNode;
begin
  Cur:= N;
  P:= Cur.Parent;
  while (not P.IsNull) and ((P.NodeType = 'exprDot') or (P.NodeType = 'exprSubscript')) do
  begin
    Cur:= P;
    P:= Cur.Parent;
  end;
  Result:= (not P.IsNull) and (P.NodeType = 'assignment') and SameSpan(P.ChildByField('lhs'), Cur);
end;

{ True when the subscript N is a record whose own method is called: C[I].Add(X) changes the element, on the variable of a
  for-in loop it changes a copy and the change is lost without a word. Without an index only a call that stands alone counts. }
function CallsRecordMethod(const N: TTSNode; const ACtx: TLoopCtx): Boolean;
var
  P: TTSNode;
  Name: string;
begin
  Result:= False;
  P:= N.Parent;
  if P.IsNull or (P.NodeType <> 'exprDot') or not SameSpan(P.ChildByField('lhs'), N) then Exit;
  if ACtx.Store = nil then Exit((not P.Parent.IsNull) and (P.Parent.NodeType = 'exprCall') and (not P.Parent.Parent.IsNull) and (P.Parent.Parent.NodeType = 'statement'));
  Name:= NodeText(ACtx.Src, P.ChildByField('rhs'));
  for var S: TSymbol in ACtx.Store.FindSymbolsByNameOfKinds(Name, [skMethod, skProcedure, skFunction]) do
    if (S.ParentId > 0) and (ACtx.Store.GetSymbolById(S.ParentId).Kind = skRecord) then Exit(True);
end;

{ True when the subscript N (possibly under .Field / [..] chains) is handed to a var or out parameter: Inc(C[I].Total),
  Fill(C[I]). The element is changed through it, while the variable of a for-in loop is a copy that cannot be passed so. }
function IsChangedByCallee(const N: TTSNode; const ACtx: TLoopCtx): Boolean;
var
  Cur, P: TTSNode;
  Callee: string;
begin
  Result:= False;
  Cur:= N;
  P:= Cur.Parent;
  while (not P.IsNull) and ((P.NodeType = 'exprDot') or (P.NodeType = 'exprSubscript')) do
  begin
    Cur:= P;
    P:= Cur.Parent;
  end;
  if P.IsNull or (P.NodeType <> 'exprArgs') or P.Parent.IsNull or (P.Parent.NodeType <> 'exprCall') then Exit;
  Callee:= Squash(NodeText(ACtx.Src, P.Parent.ChildByField('entity')));
  Callee:= Copy(Callee, LastDelimiter('.', Callee) + 1, MaxInt);
  for var I:= 0 to P.NamedChildCount - 1 do
    if SameSpan(P.NamedChild(I), Cur) then
      Exit(((I = 0) and MatchStr(Callee, STEP_ROUTINES)) or (ACtx.ParamMode(Callee, I) in [pmVar, pmOut]));
end;

{ True when the call/expression N resizes or edits the loop's container: C.Add(..),
  C.Delete(..), C.Clear, SetLength(C, ..). Such a body can raise or skip items when
  rewritten as for-in, so the loop is left alone. }
function MutatesContainer(const N: TTSNode; const ACtx: TLoopCtx): Boolean;
var
  Ent, Name: string;
  Args: TTSNode;
begin
  Result:= False;
  if N.NodeType = 'exprCall' then
    Ent:= Squash(NodeText(ACtx.Src, N.ChildByField('entity')))
  else if N.NodeType = 'exprDot' then
    Ent:= Squash(NodeText(ACtx.Src, N))
  else Exit;
  if StartsStr(ACtx.Container + '.', Ent) then
  begin
    Name:= Copy(Ent, Length(ACtx.Container) + 2, MaxInt);
    Exit(MatchStr(Name, MUTATOR_METHODS));
  end;
  if (N.NodeType = 'exprCall') and MatchStr(Ent, MUTATOR_ROUTINES) then
  begin
    Args:= N.ChildByField('args');
    Result:= (not Args.IsNull) and (Args.NamedChildCount > 0)
      and (Squash(NodeText(ACtx.Src, Args.NamedChild(0))) = ACtx.Container);
  end;
end;
{ Walks the loop body: every mention of the loop variable must be the sole
  index of a read-only C[I] / C.Items[I]; anything else marks the loop Bad. }
procedure ScanBody(const N: TTSNode; var ACtx: TLoopCtx);
var
  I   : Integer;
  Ent : string;
  Args: TTSNode;
  IsIdx: Boolean;
begin
  if ACtx.Bad or N.IsNull then Exit;
  if MutatesContainer(N, ACtx) then
  begin
    ACtx.Bad:= True;
    Exit;
  end;
  if N.NodeType = 'identifier' then
  begin
    if SameText(NodeText(ACtx.Src, N), ACtx.LoopVar) then ACtx.Bad:= True;
    Exit;
  end;
  if N.NodeType = 'exprSubscript' then
  begin
    Ent := Squash(NodeText(ACtx.Src, N.ChildByField('entity')));
    Args:= N.ChildByField('args');
    IsIdx:= (not Args.IsNull) and (Args.NamedChildCount = 1)
      and (Args.NamedChild(0).NodeType = 'identifier')
      and SameText(NodeText(ACtx.Src, Args.NamedChild(0)), ACtx.LoopVar);
    if IsIdx and ((Ent = ACtx.Container) or (Ent = ACtx.Container + ITEMS_SUFFIX)) then
    begin
      if IsWriteTarget(N) or IsChangedByCallee(N, ACtx) or CallsRecordMethod(N, ACtx) then ACtx.Bad:= True else Inc(ACtx.UseCount);
      Exit;
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do ScanBody(N.NamedChild(I), ACtx);
end;

{ True when AName is mentioned at or after AFromByte, other than as the
  counter of another for loop (which re-initialises it). }
function ReadsAfter(const ASrc: TBytes; const N: TTSNode; const AName: string;
  AFromByte: Cardinal): Boolean;
var
  I: Integer;
  P: TTSNode;
begin
  Result:= False;
  if N.IsNull or (N.EndByte <= AFromByte) then Exit;
  if (N.NodeType = 'identifier') and (N.StartByte >= AFromByte)
    and SameText(NodeText(ASrc, N), AName) then
  begin
    P:= N.Parent;
    Exit(not ((not P.IsNull) and (P.NodeType = 'assignment') and (not P.Parent.IsNull)
      and (P.Parent.NodeType = 'for') and SameSpan(P.ChildByField('lhs'), N)));
  end;
  for I:= 0 to N.NamedChildCount - 1 do
    if ReadsAfter(ASrc, N.NamedChild(I), AName, AFromByte) then Exit(True);
end;

{ True when an element of the container AName is a static array: with an inferred type the compiler has no elements for the
  variable of the for-in loop, LPair[0] is E2157. The declaration is read from ARoutine, the text around the loop, else from the
  file: another routine can have a variable of the same name. The element type is read also from the index. }
function ElementIsStaticArray(const ASource, ARoutine, AName: string; const AStore: ISymbolStore): Boolean;
const
  DECLARED = '(?<![\w.])%s\s*(?:,[\w\s,]*)?:\s*(?:(array)\s*(\[[^\]]*\])?\s*of\s+(array\s*\[|[\w.]+)|[\w.]+<\s*([\w.]+)\s*>)';
  G_RANGE  = 2; { group: the index range of the outer array; the last group is its element or the type argument }
  STATIC   = '^\s*(?:packed\s+)?array\s*\[';
begin
  Result:= False;
  var StaticType: TRegEx:= TRegEx.Create(STATIC, [roIgnoreCase]);
  var Leaf: string:= Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
  var Pattern: string:= Format(DECLARED, [TRegEx.Escape(Leaf)]);
  var Own: Boolean:= TRegEx.IsMatch(ARoutine, '(?<![\w.])' + TRegEx.Escape(Leaf) + '\s*(?:,[\w\s,]*)?:(?!=)', [roIgnoreCase]);
  for var M: TMatch in TRegEx.Matches(if Own then ARoutine else ASource, Pattern, [roIgnoreCase]) do
  begin
    if (M.Groups.Count > G_RANGE) and M.Groups[G_RANGE].Value.Contains(',') then Exit(True);
    var Element: string:= M.Groups[M.Groups.Count - 1].Value;
    if Element.EndsWith('[') then Exit(True);
    Element:= Copy(Element, LastDelimiter('.', Element) + 1, MaxInt);
    if TRegEx.IsMatch(ASource, '(?<![\w.])' + TRegEx.Escape(Element) + '\s*=\s*(?:packed\s+)?array\s*\[', [roIgnoreCase]) then Exit(True);
    if AStore <> nil then
      for var S: TSymbol in AStore.FindSymbolsByExactName(Element) do
        if StaticType.IsMatch(S.Signature) then Exit(True);
  end;
end;

class function TModernizeChecker.Check(const AFile: string; const ACfg: TLintConfig; // dl:ok unused-parameter@2dbb -- fixed signature shared by every built-in checker; this rule is AST-only
  const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>;
var
  PF       : TParsedFile;
  ParamMode: TParamModeLookup;
  Findings: TArray<TLintFinding>;

  procedure CheckFor(const F: TTSNode); // dl:ok too-many-exit-points@7661 -- a chain of shape guards; each Exit is a distinct 'not our pattern' bail-out
  var
    Start, Lhs, BodyN, Scope: TTSNode;
    Ctx     : TLoopCtx;
    IsInline: Boolean;
    I       : Integer;
    HasTo   : Boolean;
    LF      : TLintFinding;
  begin
    HasTo:= False;
    for I:= 0 to F.NamedChildCount - 1 do
    begin
      if F.NamedChild(I).NodeType = 'kDownto' then Exit;
      if F.NamedChild(I).NodeType = 'kTo' then HasTo:= True;
    end;
    Start:= F.ChildByField('start');
    if (not HasTo) or Start.IsNull or (Start.NodeType <> 'assignment') then Exit;
    if Squash(NodeText(PF.Src, Start.ChildByField('rhs'))) <> '0' then Exit;
    Ctx:= Default(TLoopCtx);
    Ctx.Src:= PF.Src;
    if not ParseBound(Squash(NodeText(PF.Src, F.ChildByField('end'))), Ctx.Container) then Exit;
    Lhs:= Start.ChildByField('lhs');
    IsInline:= Lhs.NodeType = 'varAssignDef';
    if IsInline then
    begin
      if Lhs.NamedChildCount = 0 then Exit;
      Lhs:= Lhs.NamedChild(Lhs.NamedChildCount - 1);
    end;
    if Lhs.NodeType <> 'identifier' then Exit;
    Ctx.LoopVar:= NodeText(PF.Src, Lhs);
    BodyN:= F.ChildByField('body');
    if not Assigned(ParamMode) then ParamMode:= MakeParamModeLookup(AStore, nil, AFileId, PF.Src);
    Ctx.ParamMode:= ParamMode;
    Ctx.Store:= AStore;
    ScanBody(BodyN, Ctx);
    if Ctx.Bad or (Ctx.UseCount = 0) then Exit;
    var Routine: TTSNode:= F.Parent;
    while not Routine.IsNull and (Routine.NodeType <> 'defProc') do Routine:= Routine.Parent;
    if ElementIsStaticArray(TEncoding.UTF8.GetString(PF.Src), if Routine.IsNull then '' else NodeText(PF.Src, Routine), Ctx.Container, AStore) then Exit;
    if not IsInline then
    begin
      Scope:= F.Parent;
      while (not Scope.IsNull) and (Scope.NodeType <> 'defProc') do Scope:= Scope.Parent;
      if Scope.IsNull then Scope:= PF.Tree.RootNode;
      if ReadsAfter(PF.Src, Scope, Ctx.LoopVar, F.EndByte) then Exit;
    end;
    LF:= Default(TLintFinding);
    LF.RuleId   := 'index-loop-to-for-in';
    var Written: string:= SpellingIn(NodeText(PF.Src, F.ChildByField('end')), Ctx.Container); { MSG312: Container is in lower case }
    LF.Severity := 'hint';
    LF.Message  := Format('Index loop only reads %s[%s] -- use "for ... in %s do" (it copies each element: keep the index where the elements are large records)',
      [Written, Ctx.LoopVar, Written]);
    LF.FilePath := AFile;
    LF.StartLine:= Integer(F.StartPoint.Row) + 1;
    LF.StartCol := TAstParseCache.CharCol(LF.FilePath, F.StartPoint); { 1.52 BK-COLS2: character column }
    LF.EndLine  := Integer(F.EndPoint.Row) + 1;
    LF.EndCol   := TAstParseCache.CharCol(LF.FilePath, F.EndPoint); { 1.52 BK-COLS2: character column }
    Findings:= Findings + [LF];
  end;

  procedure Walk(const N: TTSNode);
  var
    I: Integer;
  begin
    if N.NodeType = 'for' then CheckFor(N);
    for I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  Result:= nil;
  Findings:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Walk(PF.Tree.RootNode);
  Result:= Findings;
end;

end.
