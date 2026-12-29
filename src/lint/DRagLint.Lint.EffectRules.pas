unit DRagLint.Lint.EffectRules;

{ Three store-backed rules that read the STORED purity facts (effect_free /
  effect_summary / effect_witness) and the ui_affinity fact, and re-derive
  nothing (backlog 1.37.0 lane B-EFFECT; INBOX-lint-rules-from-new-facts-
  2026-09-23 rules 5, 6 and 7):

    side-effect-in-short-circuit    a proven-effect call in the right operand
                                    of a Boolean `and` / `or`;
    property-getter-with-effect     a read accessor method with a proven self-
                                    field or global write that is not a lazy
                                    initialiser or memo;
    ui-access-in-thread-transitive  a TThread.Execute that reaches, through
                                    resolved call edges, a routine whose
                                    ui_affinity is non-empty.

  All three follow assert-with-side-effect's stance: ABSENCE OVER A WRONG
  FINDING. A '?' summary is a gap in the proof, not an effect; an unbound or
  ambiguous call never fires; source that does not parse yields nothing. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>Rule id: a proven-effect call in a short-circuited operand.</summary>
  SIDE_EFFECT_IN_SHORT_CIRCUIT_RULE = 'side-effect-in-short-circuit';
  /// <summary>Rule id: a property read accessor with a proven state change.</summary>
  PROPERTY_GETTER_WITH_EFFECT_RULE = 'property-getter-with-effect';
  /// <summary>Rule id: a thread body that reaches UI-touching code.</summary>
  UI_ACCESS_IN_THREAD_TRANSITIVE_RULE = 'ui-access-in-thread-transitive';
  /// <summary>Rule id: an effect-free call a loop could make once, before it starts.</summary>
  EFFECT_FREE_IN_LOOP_INVARIANT_RULE = 'effect-free-in-loop-invariant';

/// <summary>Finds resolved calls to a routine with a PROVEN effect that sit in
/// the RIGHT operand of a Boolean <c>and</c> / <c>or</c>, so they run only when
/// the left operand does not decide the result.</summary>
/// <param name="AStore">The project index; must carry the purity columns.</param>
/// <param name="AOnlyFileId">0 for every file; otherwise only findings in that
/// file are returned.</param>
/// <param name="ALibraryStore">The library this run reads, or nil (--library-db none). Set, a Boolean parameter-only
/// callee that calls a library-bound routine is not the exempt parse chain (2.4 PURITYG24B).</param>
/// <returns>One info finding per (call line, callee), anchored at the call line;
/// the message names the callee, its effect summary and its witness.</returns>
/// <remarks>
/// A proven effect is <c>effect_free = 0</c> with a stored summary
/// carrying <c>g</c>, <c>h</c>, <c>s</c> or <c>p&lt;k&gt;</c>; '?' alone never
/// fires, nor does an unbound or non-certain edge. The call line is parsed and
/// the call fires only when EVERY occurrence of the callee's name on that line is
/// in such a right operand. The operator must be PROVEN Boolean (an integer
/// <c>and</c> is bitwise and evaluates both sides): it is the condition of an
/// if / while / until / inline if, or one operand is a comparison, <c>not</c> of a
/// Boolean, True/False, <c>Assigned(..)</c>, another proven Boolean and/or, or
/// the call itself to a callee whose signature returns a Boolean type. A file
/// that contains <c>{$B+}</c> or <c>{$BOOLEVAL ON}</c> anywhere is skipped
/// whole. <c>xor</c> evaluates both sides and never counts.
/// DELIBERATE SHORT-CIRCUITS are exempt (1.42 tuning, 0 of 16 sampled findings
/// were actionable): a Boolean callee named <c>Try&lt;Word&gt;</c>; a Boolean
/// callee whose only proven effect is writing its own parameters (the fetch
/// shape); a parameterless memoizing callee (every write sits under an if that
/// tests nil, Assigned or what the body assigns); a MEMO CHAIN (2.3 MEMOEX23): a callee with no parameter or heap
/// write and no gap whose every non-local write is to cache state that a guard before it tests (an enclosing if,
/// or an early <c>if C then Exit</c> at the top of the body naming it), never read by its own right-hand side, and
/// whose every resolved callee is proven pure or a memo chain itself and every unresolved call a purity axiom or
/// effect-free built-in -- so a memo that also writes another global, or calls an effectful routine, still fires;
/// a callee whose proven effect is only a stored
/// SQL read; and a <c>Rcv.F</c> whose left operands include
/// <c>Assigned(Rcv)</c> or <c>Rcv &lt;&gt; nil</c>. NONE of these exempts an
/// ACCUMULATOR, <c>X:= X or F(..)</c>: there the call is lost once X is decided,
/// which is the bug this rule exists for -- with ONE exception (v162 FP-ORM3C,
/// 2,001 of 2,007 findings on ORM3 CLIENT): an all-<c>and</c> accumulator over a
/// FETCH (a Boolean callee named <c>Try&lt;Word&gt;</c> or whose only proven
/// effect is writing its own parameters), <c>Result:= Result and S.Read(F)</c>.
/// That is the stop-at-the-first-failure idiom: once X is False the fetch
/// would only fill parameters whose contract is void on failure. An
/// <c>or</c>-accumulator over a fetch, and an <c>and</c>-accumulator over any
/// other effect, still fire. 2.4 FPFIX24-6: a Boolean callee whose only PROVEN effect is writing a var / out parameter
/// (no global / own-field / heap flag; the `?` beside it is a gap, not an effect)
/// is deliberate too -- the parse chain `if ReadStr(P, S) and ScanNumber(P, N)`. 2.4 PURITYG24B: not when this run
/// has a library (ALibraryStore) and the callee calls a library-bound routine that is no purity axiom or effect-free
/// built-in: that callee was seen and left unproven (a shallow or virtual library routine), so the `?` is a possible
/// effect and the finding stays. 2.6: neither parameter-only exemption covers a callee shown to STORE something in an
/// object it was given (a parameter that is neither var nor out: a member assigned, an insert with no read back, a method
/// that assigns a plain field); a cache kept in that object and a TRegEx.IsMatch on it stay exempt. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Analysis.Purity.TEffectSummary.Decode, DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Model.ResolvedCallsOnly, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearAbove, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.EffectRules.AcceptCallSite (+35 more)</para>
/// <para>Returns: Findings.ToArray</para>
/// <para>Complexity: 36 (cyclomatic, outer body), 122 lines (full implementation)</para>
/// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Decode"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Core.Model.ResolvedCallsOnly"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectSideEffectInShortCircuit(const AStore: ISymbolStore;
  AOnlyFileId: Int64; const ALibraryStore: ISymbolStore = nil): TArray<TLintFinding>;  // dl:ok default-parameter@559e -- REVIEWED 2026-12-23 v240 PURITYG24B: nil keeps every other caller (tests, LazyInit-style direct calls) source-compatible, as CollectHeavyInitialization does

/// <summary>Finds properties whose READ accessor is a method with a PROVEN
/// self-field (<c>s</c>) or global (<c>g</c>) write.</summary>
/// <param name="AStore">The project index; must carry the purity columns.</param>
/// <param name="AOnlyFileId">0 for every file; otherwise only findings in that
/// file are returned.</param>
/// <param name="ALibraryStore">The library index of the run; nil when there is none: nothing is known of a library routine then.</param>
/// <returns>One info finding per property, anchored at its declaration; the
/// message names the getter, its effect summary and its witness.</returns>
/// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// The getter is matched by name inside the property's own class in
/// the same file (<c>Unit.TClass.Getter</c>); an inherited getter, a field
/// accessor and an indexed or dotted accessor expression are not judged.
/// LAZY-INIT / MEMO EXEMPTION: a getter whose body has an if / while condition
/// that tests <c>nil</c>, calls <c>Assigned</c>, or names a variable the getter
/// itself assigns (other than Result) is exempt. 2.4 FPFIX24-6: so is a getter that only CALLS lazy-init routines
/// (<c>ValidateListBox; Result:= FList.Top</c>): it assigns nothing but Result, has no heap or parameter write, and
/// every resolved callee is proven effect-free, a lazy-init routine or such a getter. A getter that also writes another
/// field or a global, or calls an effectful routine, still fires. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Analysis.Purity.TEffectSummary.Decode, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearAbove, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.EffectRules.CollectNodesOfType, DRagLint.Lint.EffectRules.EffectIsNear, DRagLint.Lint.EffectRules.IsLazyChainGetter, DRagLint.Lint.EffectRules.IsLazyInitGetter (+29 more)</para>
/// <para>Returns: Findings.ToArray</para>
/// <para>Complexity: 17 (cyclomatic, outer body), 79 lines (full implementation)</para>
/// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Decode"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearAbove"/>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectPropertyGetterWithEffect(const AStore: ISymbolStore;
  AOnlyFileId: Int64; const ALibraryStore: ISymbolStore = nil): TArray<TLintFinding>;

/// <summary>Finds call sites inside a <c>TThread</c> descendant's
/// <c>Execute</c> that reach, over at most CMaxHops resolved call edges, a
/// routine whose stored ui_affinity is non-empty.</summary>
/// <param name="AStore">The project index; must carry symbol_facts.</param>
/// <param name="AOnlyFileId">0 for every file; otherwise only findings in that
/// file are returned.</param>
/// <returns>One warning per Execute call line, anchored there; the message
/// prints the shortest call path and the UI names the last routine touches.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Only certain call_edges rows are walked (backwards, from each
/// UI-touching routine). An edge whose callee name sits inside the arguments of
/// a <c>Synchronize</c>, <c>Queue</c> or <c>ForceQueue</c> call is not walked,
/// and a UI routine whose own body mentions Synchronize, Queue, MainThreadID or
/// CurrentThread is taken to marshal itself. The thread class is recognised by
/// the store's descendant closure of the name <c>TThread</c>. Direct UI access
/// in Execute's own body stays the job of the AST rule
/// <c>ui-access-in-thread</c>; this rule reports hops >= 1 only. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNames, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearAbove, DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive.CallersOf, DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive.IsThreadExecute, DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive.SymOf, DRagLint.Lint.EffectRules.EdgeMarshalled, DRagLint.Lint.EffectRules.MarshalsItself (+22 more)</para>
/// <para>Returns: Findings.ToArray</para>
/// <para>Complexity: 20 (cyclomatic, outer body), 139 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNames"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearAbove"/>
/// <seealso cref="DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive.CallersOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectUiAccessInThreadTransitive(const AStore: ISymbolStore;
  AOnlyFileId: Int64): TArray<TLintFinding>;

/// <summary>Finds resolved calls to a value-returning, PROVEN effect-free routine
/// inside a loop that would answer the same on every iteration, so the call can
/// move before the loop.</summary>
/// <param name="AStore">The project index; must carry the purity columns.</param>
/// <param name="AOnlyFileId">0 for every file; otherwise only findings in that
/// file are returned.</param>
/// <returns>One info finding per (call line, callee), anchored at the call line;
/// the message names the callee, the loop's line and which proof holds.</returns>
/// <remarks>
/// ABSENCE OVER A WRONG FINDING. Inside a loop means its body or a
/// while / until condition; a for bound and a for-in enumerable run once and do
/// not count. Every overload and override of the name must be proven effect-free.
/// ARGUMENTS and RECEIVER are invariant when each name is a by-value local or
/// parameter the loop neither assigns, steps nor hands to a call not proven
/// effect-free, or a constant or type; anything reaching through a dot, subscript
/// or call needs the first proof below.
/// STATE is invariant by one of two proofs: (1) the loop writes only local
/// variables and every call in it is proven effect-free, or one of a short list of
/// RTL routines of their arguments alone, so nothing the callee reads can change
/// (a <c>.Count</c> read is taken as a read); or (2) the callee itself
/// reads no state, its body naming only its own by-value locals, constants and those
/// routines. A name a nested routine or closure mentions, or whose address is taken,
/// is no local; a with or asm around or inside the loop silences it. A one-line accessor is
/// not worth hoisting and never fires. Assumes no other thread writes what the
/// callee reads, and that a property getter has no effect (see
/// property-getter-with-effect). Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Model.ResolvedCallsOnly, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearAbove, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.EffectRules.AcceptCallSite (+33 more)</para>
/// <para>Returns: Findings.ToArray</para>
/// <para>Complexity: 23 (cyclomatic, outer body), 94 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
/// <seealso cref="DRagLint.Core.Model.ResolvedCallsOnly"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectEffectFreeInLoopInvariant(const AStore: ISymbolStore;
  AOnlyFileId: Int64): TArray<TLintFinding>;

/// <summary>Opens a purity-facts scope for AStore on the calling thread: until
/// EndPurityFactsScope, PurityAllFacts and PurityRoutines read the store once and
/// hand every later caller the same arrays (2.1 N26: the seven purity-v2 rules each
/// re-read symbol_facts and the routines with facts).</summary>
/// <param name="AStore">The store the purity-v2 block reads; nil opens nothing.</param>
/// <remarks>The caller pairs it with EndPurityFactsScope in a try-finally. Only for a
/// stretch in which AStore is not written: the arrays are a snapshot. Scopes do not
/// nest; a second Begin replaces the first. Per thread (threadvar).</remarks>
procedure BeginPurityFactsScope(const AStore: ISymbolStore);

/// <summary>Closes the scope BeginPurityFactsScope opened on this thread and frees its
/// snapshot. Safe to call with no scope open.</summary>
procedure EndPurityFactsScope;

/// <summary>AStore.GetAllSymbolFacts, read once per open scope for that store.</summary>
/// <param name="AStore">The store to read.</param>
/// <returns>The same array the store returns; outside a scope (or for another store) a
/// fresh read.</returns>
function PurityAllFacts(const AStore: ISymbolStore): TArray<TSymbolFacts>;

/// <summary>AStore.FindSymbolsWithFacts, read once per open scope for that store.</summary>
/// <param name="AStore">The store to read.</param>
/// <returns>The same array the store returns; outside a scope (or for another store) a
/// fresh read.</returns>
function PurityRoutines(const AStore: ISymbolStore): TArray<TSymbol>;

/// <summary>True when every proven effect of ASym is a write to its own lazy memo or keyed cache: the test
/// side-effect-in-short-circuit exempts a call by, for the other rules that ask the same.</summary>
/// <param name="AStore">The project index ASym is a symbol of.</param>
/// <param name="AFacts">Symbol id -> facts, of the same store; the caller owns it.</param>
/// <param name="ASym">A routine with facts.</param>
/// <returns>False for any other effect (a global, a written parameter, SQL, a touch), for a cache whose inserts are
/// not on the key-absent side of a probe, and for a routine that is not in AFacts or cannot be parsed.</returns>
/// <remarks>A batch fill, an exit guard with statements before its Exit, and a cycle of such routines count as a
/// memo.</remarks>
function WritesOnlyOwnMemo(const AStore: ISymbolStore; AFacts: TDictionary<Int64, TSymbolFacts>;
  const ASym: TSymbol; const ALibraryStore: ISymbolStore = nil): Boolean;

implementation

uses
  DRagLint.Core.DelphiName,
  DRagLint.Core.Encoding, System.Classes
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Defaults
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Diagnostics.AstChecks { RoutineAtWritesOnlyMemo -- the memo-field exemption (2.4 FPTAILS24) }
  , DRagLint.Analysis.Purity
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Lint.InReach
  , DRagLint.Index.CallSites
  , DRagLint.Index.LibraryOracle { EXTERNAL_KIND_PARENLESS_CALL }  // dl:unit DRagLint.Index.LibraryOracle accepted -- the values of refs.external_kind belong to the unit that decides them
  ;

const
  CEffectFreeNotProven = 0;
  CEffectFreeProven    = 1;
  CConfidenceCertain   = 'certain';
  CSeverityInfo        = 'info';
  CSeverityWarning     = 'warning';
  { How many resolved call hops ui-access-in-thread-transitive walks back from a
    UI-touching routine before it gives up. }
  CMaxHops             = 5;

{ ---- purity facts scope (2.1 N26) ------------------------------------------- }

type
  { The snapshot one scope holds; the store reference keeps the identity check honest. }
  TPurityFactsSnapshot = class
    Store       : ISymbolStore;
    Facts       : TArray<TSymbolFacts>;
    FactsRead   : Boolean;
    Routines    : TArray<TSymbol>;
    RoutinesRead: Boolean;
  end;

threadvar
  GPurityScope: TPurityFactsSnapshot;

procedure BeginPurityFactsScope(const AStore: ISymbolStore);
begin
  EndPurityFactsScope;
  if AStore = nil then Exit;
  GPurityScope:= TPurityFactsSnapshot.Create;
  GPurityScope.Store:= AStore;
end;

procedure EndPurityFactsScope;
begin
  FreeAndNil(GPurityScope);
end;

function PurityAllFacts(const AStore: ISymbolStore): TArray<TSymbolFacts>;
var
  S: TPurityFactsSnapshot;
begin
  S:= GPurityScope;
  if (S = nil) or (S.Store <> AStore) then Exit(AStore.GetAllSymbolFacts);
  if not S.FactsRead then
  begin
    S.Facts    := AStore.GetAllSymbolFacts;
    S.FactsRead:= True;
  end;
  Result:= Copy(S.Facts); { a copy: a caller that edits its array cannot reach the next one }
end;

function PurityRoutines(const AStore: ISymbolStore): TArray<TSymbol>;
var
  S: TPurityFactsSnapshot;
begin
  S:= GPurityScope;
  if (S = nil) or (S.Store <> AStore) then Exit(AStore.FindSymbolsWithFacts);
  if not S.RoutinesRead then
  begin
    S.Routines    := AStore.FindSymbolsWithFacts;
    S.RoutinesRead:= True;
  end;
  Result:= Copy(S.Routines); { a copy: a caller that edits its array cannot reach the next one }
end;

{ ---- shared helpers -------------------------------------------------------- }

{ The file's lines; nil when it cannot be read. The last MOST_KEPT_FILES files stay read. }
function LinesOf(const APath: string; ACache: TDictionary<string, TArray<string>>): TArray<string>;
const
  MOST_KEPT_FILES = 500;
begin
  if not ACache.TryGetValue(APath, Result) then
  begin
    try
      Result:= ReadSourceFileLines(APath);
    except  // dl:ok bare-except@8ac3 -- one unreadable file must cost its own findings, never abort the lint run
      Result:= nil;
    end;
    if ACache.Count >= MOST_KEPT_FILES then ACache.Clear;
    ACache.Add(APath, Result);
  end;
end;

function NodeText(const N: TTSNode; const ASrc: TBytes): string;
begin
  Result:= '';
  if N.IsNull then Exit;
  var S: Integer:= Integer(N.StartByte);
  var L: Integer:= Integer(N.EndByte) - S;
  if (L <= 0) or (S < 0) or (S + L > Length(ASrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASrc, S, L);
end;

function SameNode(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (not B.IsNull) and (A.StartByte = B.StartByte) and
    (A.EndByte = B.EndByte) and (A.NodeType = B.NodeType);
end;

function OperatorOf(const N: TTSNode): string;
begin
  var Op: TTSNode:= N.ChildByField('operator');
  Result:= if Op.IsNull then '' else Op.NodeType;
end;

function Unparen(const N: TTSNode): TTSNode;
begin
  Result:= N;
  while (not Result.IsNull) and (Result.NodeType = 'exprParens') and (Result.NamedChildCount > 0) do
    Result:= Result.NamedChild(0);
end;

{ The identifier that NAMES what an operand calls or reads: `F`, `X.F`,
  `F(..)`, `X.F(..)`. A null node for anything else. }
function CalleeIdentOf(const N: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if N.IsNull then Exit;
  if N.NodeType = 'identifier' then Exit(N);
  if N.NodeType = 'exprDot' then
  begin
    var R: TTSNode:= N.ChildByField('rhs');
    if (not R.IsNull) and (R.NodeType = 'identifier') then Result:= R;
  end
  else if N.NodeType = 'exprCall' then
    Result:= CalleeIdentOf(N.ChildByField('entity'));
end;

{ Every identifier node on 0-based row ARow whose text is AName. }
procedure CollectIdentsOnRow(const N: TTSNode; ARow: Integer; const AName: string;
  const ASrc: TBytes; AOut: TList<TTSNode>);
begin
  if N.IsNull then Exit;
  if (Integer(N.StartPoint.Row) > ARow) or (Integer(N.EndPoint.Row) < ARow) then Exit;
  if N.NodeType = 'identifier' then
  begin
    if (Integer(N.StartPoint.Row) = ARow) and SameText(NodeText(N, ASrc), AName) then AOut.Add(N);
    Exit;
  end;
  for var I:= 0 to N.NamedChildCount - 1 do
    CollectIdentsOnRow(N.NamedChild(I), ARow, AName, ASrc, AOut);
end;

function IsExprNode(const N: TTSNode): Boolean;
begin
  Result:= StartsStr('expr', N.NodeType) or (N.NodeType = 'identifier');
end;

{ A method's stored signature declares a return type after its parameter list,
  also when it has none (`: Integer`). }
function SignatureReturnsValue(const ASignature: string): Boolean;
begin
  var S: string:= Trim(ASignature);
  var P: Integer:= LastDelimiter(':)', S);
  Result:= (P > 0) and (S[P] = ':');
end;

{ One certain routine call worth judging, seen for the first time and in the
  file asked for. Both call-site rules start here. }
function AcceptCallSite(const AC: TResolvedCaller; ASymId, AOnlyFileId: Int64;
  AFileIdOf: TDictionary<string, Int64>; ASeen: TDictionary<string, Boolean>; out AFileId: Int64): Boolean;
begin
  Result:= False;
  AFileId:= 0;
  if (AC.Mode <> '') or (AC.Confidence <> CConfidenceCertain) then Exit;
  if (AC.FullPath = '') or (AC.CallSiteLine <= 0) then Exit;
  if not AFileIdOf.TryGetValue(AC.FullPath, AFileId) then AFileId:= 0;
  if (AOnlyFileId <> 0) and (AFileId <> AOnlyFileId) then Exit;
  var Key: string:= Format('%s|%d|%d', [AC.FullPath, AC.CallSiteLine, ASymId]);
  if ASeen.ContainsKey(Key) then Exit;
  ASeen.Add(Key, True);
  Result:= True;
end;

function IsBooleanReturn(const ASignature: string): Boolean;
const
  CBoolTypes: array[0..3] of string = ('Boolean', 'ByteBool', 'WordBool', 'LongBool');
begin
  var S: string:= Trim(ASignature);
  if EndsStr(';', S) then S:= Trim(Copy(S, 1, Length(S) - 1));
  var P: Integer:= LastDelimiter(':)', S);
  if (P = 0) or (S[P] <> ':') then Exit(False);
  var T: string:= Trim(Copy(S, P + 1, MaxInt));
  Result:= MatchText(T, CBoolTypes);
end;

type
  { One parameter of a stored signature: Mode is 'var', 'out', 'const' or empty (by value); TypeName is empty for an
    untyped parameter. }
  TSignatureParam = record
    Mode    : string;
    Name    : string;
    TypeName: string;
  end;

{ The 0-based parameter AOrdinal of a stored signature; False when the signature has no such parameter. }
function SignatureParam(const ASignature: string; AOrdinal: Integer; out AParam: TSignatureParam): Boolean;
begin
  Result:= False;
  AParam:= Default(TSignatureParam);
  var S: string:= Trim(ASignature);
  var Open: Integer:= Pos('(', S);
  if Open = 0 then Exit;
  var Depth: Integer:= 0;
  var Groups: TArray<string>:= nil;
  var GroupStart: Integer:= Open + 1;
  for var I:= Open + 1 to Length(S) do
  begin
    var C: Char:= S[I];
    if (C = '(') or (C = '<') or (C = '[') then Inc(Depth)
    else if ((C = ')') or (C = '>') or (C = ']')) and (Depth > 0) then Dec(Depth)
    else if (C = ')') or ((C = ';') and (Depth = 0)) then
    begin
      Groups:= Groups + [Copy(S, GroupStart, I - GroupStart)];
      GroupStart:= I + 1;
      if C = ')' then Break;
    end;
  end;
  var Index: Integer:= 0;
  for var G in Groups do
  begin
    var Colon: Integer:= Pos(':', G);
    var Names: TArray<string>:= Trim(if Colon = 0 then G else Copy(G, 1, Colon - 1)).Split([',']);
    if AOrdinal < Index + Length(Names) then
    begin
      var First: string:= Trim(Names[0]);
      for var Mode: string in ['var', 'out', 'const'] do
        if StartsText(Mode + ' ', First) then
        begin
          AParam.Mode:= Mode;
          Names[0]:= Trim(Copy(First, Length(Mode) + 1, MaxInt));
        end;
      AParam.Name:= Trim(Names[AOrdinal - Index]);
      if Colon > 0 then AParam.TypeName:= Trim(Copy(G, Colon + 1, MaxInt));
      Exit(True);
    end;
    Inc(Index, Length(Names));
  end;
end;

{ Is the 0-based parameter AOrdinal of a stored signature declared BY VALUE with a scalar or string type? Writing
  such a parameter (Inc(AIdx)) changes a local copy: the caller never sees it, so it is no effect. var, out and
  const are never by-value here; an array, class, pointer or untyped parameter is not judged (False). }
function IsByValueScalarParam(const ASignature: string; AOrdinal: Integer): Boolean;
const
  CScalarTypes: array[0..21] of string = ('Integer', 'Cardinal', 'Int64', 'UInt64', 'NativeInt', 'NativeUInt',
    'SmallInt', 'ShortInt', 'Byte', 'Word', 'LongInt', 'LongWord', 'Boolean', 'Char', 'string', 'Double',
    'Single', 'Extended', 'Real', 'Currency', 'AnsiChar', 'WideChar');
var
  P: TSignatureParam;
begin
  Result:= SignatureParam(ASignature, AOrdinal, P) and P.Mode.IsEmpty and MatchText(P.TypeName, CScalarTypes);
end;

{ ---- side-effect-in-short-circuit ------------------------------------------ }

type
  TShortCircuitJudge = record
    Src       : TBytes;
    Callee    : TTSNode;
    BoolCallee: Boolean;
    Binary    : TTSNode;
    function BoolOperand(const N: TTSNode): Boolean;
    function IsCondition(const N: TTSNode): Boolean;
    function BoolProven(const B: TTSNode): Boolean;
    function Guarded: Boolean;
    function IsAccumulator: Boolean;
    function AccumulatesWithAndOnly: Boolean;
    function NilGuardsReceiver: Boolean;
  end;

function TShortCircuitJudge.BoolOperand(const N: TTSNode): Boolean;
const
  CRelational: array[0..7] of string = ('kEq', 'kNeq', 'kLt', 'kGt', 'kLte', 'kGte', 'kIn', 'kIs');
  CLogical   : array[0..2] of string = ('kAnd', 'kOr', 'kXor');
begin
  var X: TTSNode:= Unparen(N);
  var T: string:= if X.IsNull then '' else X.NodeType;
  if T = 'exprBinary' then
    Exit(MatchStr(OperatorOf(X), CRelational) or
      (MatchStr(OperatorOf(X), CLogical) and
       (BoolOperand(X.ChildByField('lhs')) or BoolOperand(X.ChildByField('rhs')))));
  if T = 'exprUnary' then
    Exit((OperatorOf(X) = 'kNot') and BoolOperand(X.ChildByField('operand')));
  var IsLiteral : Boolean:= (T = 'kTrue') or (T = 'kFalse');
  var IsAssigned: Boolean:= (T = 'exprCall') and SameText(NodeText(X.ChildByField('entity'), Src), 'Assigned');
  var IsCallee  : Boolean:= (T <> '') and BoolCallee and SameNode(CalleeIdentOf(X), Callee);
  Result:= IsLiteral or IsAssigned or IsCallee;
end;

function TShortCircuitJudge.IsCondition(const N: TTSNode): Boolean;
begin
  var C: TTSNode:= N;
  var P: TTSNode:= C.Parent;
  while (not P.IsNull) and (P.NodeType = 'exprParens') do
  begin
    C:= P;
    P:= P.Parent;
  end;
  if P.IsNull then Exit(False);
  if not MatchStr(P.NodeType, ['if', 'ifElse', 'while', 'repeat', 'exprIf']) then Exit(False);
  Result:= SameNode(P.ChildByField('condition'), C);
end;

function TShortCircuitJudge.BoolProven(const B: TTSNode): Boolean;
begin
  if IsCondition(B) then Exit(True);
  if BoolOperand(B.ChildByField('lhs')) or BoolOperand(B.ChildByField('rhs')) then Exit(True);
  { An operand of an enclosing and/or/xor that is itself proven Boolean. }
  var P: TTSNode:= B.Parent;
  while (not P.IsNull) and (P.NodeType = 'exprParens') do P:= P.Parent;
  Result:= (not P.IsNull) and (P.NodeType = 'exprBinary') and
    MatchStr(OperatorOf(P), ['kAnd', 'kOr', 'kXor']) and BoolProven(P);
end;

function TShortCircuitJudge.Guarded: Boolean;
begin
  Result:= False;
  var N: TTSNode:= Callee;
  var P: TTSNode:= N.Parent;
  while not P.IsNull do
  begin
    if (P.NodeType = 'exprBinary') and MatchStr(OperatorOf(P), ['kAnd', 'kOr']) and
       SameNode(P.ChildByField('rhs'), N) and BoolProven(P) then
    begin
      Binary:= P;
      Exit(True);
    end;
    if not IsExprNode(P) then Exit;
    N:= P;
    P:= N.Parent;
  end;
end;

{ True for `X:= X or F(..)`, also over a chain or in parentheses: the leftmost
  operand of the assigned and/or tree IS the assignment target. Binary is the
  operator Guarded proved. }
function TShortCircuitJudge.IsAccumulator: Boolean;
begin
  var Top: TTSNode:= Binary;
  var P  : TTSNode:= Top.Parent;
  while (not P.IsNull) and ((P.NodeType = 'exprParens') or
        ((P.NodeType = 'exprBinary') and MatchStr(OperatorOf(P), ['kAnd', 'kOr']))) do
  begin
    Top:= P;
    P:= Top.Parent;
  end;
  if P.IsNull or (P.NodeType <> 'assignment') then Exit(False);
  var Left: TTSNode:= Unparen(Top);
  while (not Left.IsNull) and (Left.NodeType = 'exprBinary') and
        MatchStr(OperatorOf(Left), ['kAnd', 'kOr']) do
    Left:= Unparen(Left.ChildByField('lhs'));
  Result:= (not Left.IsNull) and
    SameText(Trim(NodeText(P.ChildByField('lhs'), Src)), Trim(NodeText(Left, Src)));
end;

{ v162 FP-ORM3C: True when every and/or from Binary up to the assigned tree is
  an `and` -- `X:= X and F(..)`, `X:= (X and A) and F(..)`. Only meaningful after
  IsAccumulator answered True. }
function TShortCircuitJudge.AccumulatesWithAndOnly: Boolean;
begin
  if OperatorOf(Binary) <> 'kAnd' then Exit(False);
  var P: TTSNode:= Binary.Parent;
  while (not P.IsNull) and ((P.NodeType = 'exprParens') or (P.NodeType = 'exprBinary')) do
  begin
    if (P.NodeType = 'exprBinary') and (OperatorOf(P) <> 'kAnd') then Exit(False);
    P:= P.Parent;
  end;
  Result:= True;
end;

{ True for `Assigned(R) and .. R.F`, `(R <> nil) and .. R.F`: one of the `and`
  operands left of the call tests the very receiver it is called on. }
function TShortCircuitJudge.NilGuardsReceiver: Boolean;
begin
  Result:= False;
  var Dot: TTSNode:= Callee.Parent;
  if Dot.IsNull or (Dot.NodeType <> 'exprDot') or not SameNode(Dot.ChildByField('rhs'), Callee) then Exit;
  var Rcv: string:= Trim(NodeText(Dot.ChildByField('lhs'), Src));
  if Rcv = '' then Exit;
  var B: TTSNode:= Binary;
  while (not B.IsNull) and (B.NodeType = 'exprBinary') and (OperatorOf(B) = 'kAnd') do
  begin
    var L: TTSNode:= Unparen(B.ChildByField('lhs'));
    var Conj: TTSNode:= L;
    if (not L.IsNull) and (L.NodeType = 'exprBinary') and (OperatorOf(L) = 'kAnd') then
      Conj:= Unparen(L.ChildByField('rhs'));
    if not Conj.IsNull then
    begin
      if (Conj.NodeType = 'exprCall') and SameText(NodeText(Conj.ChildByField('entity'), Src), 'Assigned') then
      begin
        var A: string:= Trim(NodeText(Conj.ChildByField('args'), Src));
        if A.StartsWith('(') and A.EndsWith(')') then A:= Trim(Copy(A, 2, Length(A) - 2));
        if SameText(A, Rcv) then Exit(True);
      end
      else if (Conj.NodeType = 'exprBinary') and (OperatorOf(Conj) = 'kNeq') and
              (Conj.ChildByField('rhs').NodeType = 'kNil') and
              SameText(Trim(NodeText(Conj.ChildByField('lhs'), Src)), Rcv) then
        Exit(True);
    end;
    B:= L;
  end;
end;

{ True for `TryFoo`, not for `Tryst`: the word after Try starts a new word. }
function IsTryName(const AName: string): Boolean;
const
  CTryLen = Length('Try');
begin
  Result:= StartsText('Try', AName) and (Length(AName) > CTryLen) and
    CharInSet(AName[CTryLen + 1], ['A'..'Z', '_']);
end;

function IsMemoRoutine(const ARoot: TTSNode; const ASrc: TBytes; const ARoutine: TSymbol): Boolean; forward;

{ 2.6 EFFRULE26: a call bound to the library's TRegEx.IsMatch. It writes the subject and match scratch inside the
  TRegEx it is called on; every call sets them again from its own argument, so no later answer depends on them. }
function IsRegexMatchCall(const ARef: TReference): Boolean;
const
  CRegexMatch = 'System.RegularExpressions.TRegEx.IsMatch';
begin
  Result:= SameText(ARef.ExternalTarget, CRegexMatch);
end;

type
  { One `FCache.Add(Key, ..)` / AddOrSetValue / TryAdd on a non-local container. Guard = the if whose probe of Key
    keeps the insert on the key-absent side, a null node when that is an exit guard at the top of the body. }
  TCacheInsert = record
    Root : string;
    Key  : string;
    Dot  : TTSNode;
    Guard: TTSNode;
  end;

  { 2.6 EFFRULE26: the body test for keyed caches, beside RoutineAtWritesOnlyMemo: it knows inline variables, an exit
    guard with statements before its Exit, and a batch fill (`if not FSeen.ContainsKey(K) then begin FSeen.Add(K, ..);
    FOther.AddOrSetValue(..) end`). Syntax only, strict: no assignment to a non-local, no nested routine, closure or
    with, every insert on the key-absent side of a probe for the same key, and an answer that reads what was filled. }
  TCacheFillBody = class
  strict private
    FSrc    : TBytes;
    FProc   : TTSNode;
    FBody   : TTSNode;
    FOwnName: string;
    FLocals : TDictionary<string, Boolean>;
    FAliases: TDictionary<string, Boolean>;
    FAssigns: TList<TTSNode>;
    FDots   : TList<TTSNode>;
    FCalls  : TList<TTSNode>;
    FIfs    : TList<TTSNode>;
    FInserts: TArray<TCacheInsert>;
    FRefused: Boolean;
    procedure Scan(const N: TTSNode);
    procedure ScanDecl(const N: TTSNode);
    procedure NoteAlias(const ATarget, ASource: TTSNode);
    function Squeezed(const N: TTSNode): string;
    class function Arg(const ACall: TTSNode; AIndex: Integer): TTSNode;
    class function CallOfDot(const ADot: TTSNode): TTSNode;
    function IsAnswerName(const AName: string): Boolean;
    function ProbeSign(const AIf: TTSNode; const ARoot, AKey: string): Integer;
    function EndsInExit(const AIf: TTSNode): Boolean;
    function EnclosingIf(const N: TTSNode): TTSNode;
    function OnAbsentSide(const N, AIf: TTSNode; const ARoot, AKey: string): Boolean;
    procedure CollectInserts;
    function FindGuard(var AInsert: TCacheInsert): Boolean;
    function InBatchFill(const AInsert: TCacheInsert): Boolean;
    function AnswerReads(const AInsert: TCacheInsert): Boolean;
    function BuiltinWritesState: Boolean;
    function CallsAsStatement(const N: TTSNode): Boolean;
  public
    constructor Create(const AProc: TTSNode; const ASrc: TBytes; const ARoutineName: string);
    destructor Destroy; override;
    function OnlyFills: Boolean;
    function IsState(const ARoot: string): Boolean;
    { Is AReceiver rooted in a local that was not read out of the routine's own or global state? }
    function IsLocalObject(const AReceiver: string): Boolean;
    { IsLocalObject, and the whole routine was read (no nested routine, closure or with). }
    function OwnsLocal(const AName: string): Boolean;
    function PassesLocal(const ACallee: string; AOrdinal: Integer): Boolean;
    { Does the body, as far as its text shows, change nothing but its locals, its parameters and its answer? Strict: an
      assignment to any other name, a member of another object called as a statement or by a name that stores, console
      output, a nested routine, a closure or a with answers False. }
    function LeavesStateAlone: Boolean;
  end;

  { 2.13 EFFECTS313: what the library index knows of the library routines a project calls, each asked once for a run. }
  TLibraryAnswers = class
  strict private
    FLibrary: ISymbolStore;
    FKnown  : TDictionary<string, Boolean>;
  public
    { ALibrary may be nil: ShowsNoWrite is False for every call then. }
    constructor Create(const ALibrary: ISymbolStore);
    destructor Destroy; override;
    { True when each overload of the routine ARef is bound to is proven free of effects in the library index, or is a function
      with nothing to write to: no write is seen, the verdict has a gap (`?`), and it has neither a parameter nor an object:
      Null, TPoint.Zero, ClassType, a method of a record helper (N.ToString). A method of any other object stays False with a
      gap: TDataSet.Next, TStack.Pop. An overload that needs an argument is left out for a call without brackets.
      For a RULE only: the second case is not a proof, a repair may not ask it. }
    function ShowsNoWrite(const ARef: TReference): Boolean;
  end;
  { 2.3 MEMOEX23: is a routine's every effect a MEMO, directly or through its callees? A routine is a memo chain
    when it is proven effect-free, or when ALL of these hold:
    * its summary has no heap write, no '?' gap and no parameter write (a by-value scalar aside);
    * every assignment to a non-local target (anything but Result or the routine's own name) is to MEMO STATE: its
      root name is read by a guard that runs before it -- an enclosing if / if-else condition, or an earlier
      `if C then Exit..` statement at the top of the body (block / statements / try only, never inside a branch or
      a loop) whose condition or exit value names it -- and its right-hand side does not read that root (a guarded
      counter `if G < N then G:= G + 1` is no memo);
    * every resolved callee (GetCallEdgesFromSymbol) is a memo chain itself;
    * every unresolved call is a purity axiom or an effect-free built-in.
    A cycle answers False (sound: a recursive routine is judged as an effect). A local variable written without a
    guard also answers False -- incomplete, never unsound. Verdicts are cached for the lint run. }
  TMemoChainJudge = class
  strict private
    FStore  : ISymbolStore;
    FLibraryAnswers: TLibraryAnswers;
    FFacts  : TDictionary<Int64, TSymbolFacts>;
    FVerdict: TDictionary<Int64, Boolean>;
    function BodyIsMemo(const ASym: TSymbol): Boolean;
    function CallsAreMemo(const ASym: TSymbol): Boolean;
    function WritesOnlyMemo(const ASym: TSymbol; AVisited: TDictionary<Int64, Boolean>): Boolean;
    function CalleeWritesOnlyMemo(const ACallee: TSymbol; const ASum: TEffectSummary; ABody: TCacheFillBody;
      AVisited: TDictionary<Int64, Boolean>): Boolean;
    function StaysInLocalObject(const AEdge: TCallEdge; const ACallee: TSymbol; const ASum: TEffectSummary;
      ABody: TCacheFillBody): Boolean;
    function StateCallsAreFills(const ASym: TSymbol; ABody: TCacheFillBody): Boolean;
    procedure CollectBodyNodes(const ASym: TSymbol; const ATypes: TArray<string>; AOut: TList<string>);
    function AssignsMemberOf(const ASym: TSymbol; const AParam: string): Boolean;
    function InsertsInto(const ASym: TSymbol; const AParam: string): Boolean;
    function CallsPlainFieldWriter(const ASym: TSymbol; const AWitness: string;
      AVisited: TDictionary<Int64, Boolean>): Boolean;
  public
    { ALibrary: the library index of the run, nil without one. }
    constructor Create(const AStore: ISymbolStore; AFacts: TDictionary<Int64, TSymbolFacts>; const ALibrary: ISymbolStore = nil);
    destructor Destroy; override;
    { Owned by the judge. }
    property LibraryAnswers: TLibraryAnswers read FLibraryAnswers;
    function IsMemoChain(ASymbolId: Int64): Boolean;
    { 2.4 FPTAILS24 (the memo-field shape left open by FPFIX24-6), 2.6 EFFRULE26: True when every proven effect of ASym
      is a write to a MEMO field of its own. Summary: no global, heap or parameter write; witness neither a touch nor
      a SQL write; every non-local write of the body a guarded memo or a keyed cache insert (RoutineAtWritesOnlyMemo,
      or TCacheFillBody for the shapes it refuses); every resolved callee with an effect of its own either a cache
      member, a call that writes only an object the caller made itself, or such a routine, whose written parameters
      receive locals of the caller. A call cycle is judged
      on the writes of its members (one refused member refuses the whole chain). An unresolved call (a `?` gap) is no
      evidence of an effect here, as in FPFIX24-6 P1. A routine absent from the facts or the parse answers False. }
    function WritesOnlyMemoField(const ASym: TSymbol): Boolean;
    { 2.6 INTFP26: True when ASym is shown to STORE something in an object it is given: one of the parameters AWritten is
      neither var nor out, and the routine assigns a member of it, inserts into or removes from it without ever reading a
      value back, or calls a method on it that assigns a plain (non-memo) field. Such a write outlives the call and is no
      fetched value. False means "not shown": a cache kept in the parameter object, or a write only the index sees. }
    function StoresInParamObject(const ASym: TSymbol; const AWritten: TArray<Integer>): Boolean;
  end;

{ The callee-level half of the deliberate-short-circuit exemption; see the
  remarks on CollectSideEffectInShortCircuit. The parse happens last and only
  for a callee that could be a memo. }
{ True for `Read` and `ReadRecord`, not for `Ready`: Read alone or followed by a new word. }
function IsReadName(const AName: string): Boolean;
const
  CReadLen = Length('Read');
begin
  Result:= StartsText('Read', AName) and
    ((Length(AName) = CReadLen) or CharInSet(AName[CReadLen + 1], ['A'..'Z', '_']));
end;

{ The fetch shape: a Boolean callee named Try<Word>, or one whose only effect --
  PROVEN, with no unknown part -- is writing its own parameters. Success is the
  answer; the parameters carry the fetched value.
  REVFIX-162A S6: a summary with efUnknown ('?': an unbound, virtual or
  unreached callee) proves nothing, so `Ok:= Ok and Saver.Commit(X)` with an
  unproven Commit is NOT a fetch and still fires (the 1.42 hazard). }
function CalleeIsFetch(const ASym: TSymbol; const ASum: TEffectSummary; ABoolRet: Boolean): Boolean;
begin
  Result:= ABoolRet and (IsTryName(ASym.Name) or
    (ASum.Flags * [efGlobal, efHeap, efSelfFields, efUnknown] = []));
end;

{ The and-accumulator exemption (v162 FP-ORM3C; reverses the 1.42 "no
  accumulator is exempt" decision for this one shape): a fetch, or a Boolean
  Read<Word> -- the ORM3 stream reader `Result:= Result and S.Read(F)` (PROBE3
  row 1), whose summary is unknown because TStream.Read is virtual. The Read
  name is NOT a deliberate-call exemption elsewhere (`if Ok and ReadCfg then`). }
function CalleeIsAccumulatorFetch(const ASym: TSymbol; const ASum: TEffectSummary; ABoolRet: Boolean): Boolean;
begin
  Result:= CalleeIsFetch(ASym, ASum, ABoolRet) or (ABoolRet and IsReadName(ASym.Name));
end;

function CalleeIsDeliberate(const AStore: ISymbolStore; const ASym: TSymbol; const ASum: TEffectSummary;
  const AWitness: string; ABoolRet: Boolean; AMemo: TMemoChainJudge): Boolean;
const
  CSqlReadWitness = 'reads SQL ';
begin
  if CalleeIsFetch(ASym, ASum, ABoolRet) then Exit(True);
  var StateOnly: Boolean:= (Length(ASum.Params) = 0) and (efHeap not in ASum.Flags);
  if StateOnly and (efSelfFields not in ASum.Flags) and StartsStr(CSqlReadWitness, AWitness) then Exit(True);
  if StateOnly and AMemo.IsMemoChain(ASym.Id) then Exit(True);
  if AMemo.WritesOnlyMemoField(ASym) then Exit(True); { 2.4 FPTAILS24 }
  if (not StateOnly) or (ASym.ImplStartLine <= 0) or ASym.Signature.Contains('(') then Exit(False);
  var PF: TParsedFile:= TAstParseCache.Get(AStore.GetFilePath(ASym.FileId));
  Result:= (PF.Tree <> nil) and IsMemoRoutine(PF.Tree.RootNode, PF.Src, ASym);
end;

{ Cheap pre-filter before any parse: the word `and` or `or` on the call line
  or the CWrapLines above it (a wrapped condition). False = cannot fire. }
function AndOrNear(const ALines: TArray<string>; ALine: Integer): Boolean;
const
  CWrapLines = 3;
begin
  if (ALines = nil) or (ALine > Length(ALines)) then Exit(False);
  for var Ln:= (if ALine > CWrapLines then ALine - CWrapLines else 1) to ALine do
  begin
    var S: string:= ALines[Ln - 1];
    var I: Integer:= 1;
    while I <= Length(S) do
    begin
      if not IsNameChar(S[I]) then
      begin
        Inc(I);
        Continue;
      end;
      var W: Integer:= I;
      while (I <= Length(S)) and IsNameChar(S[I]) do Inc(I);
      var Word: string:= Copy(S, W, I - W);
      if SameText(Word, 'and') or SameText(Word, 'or') then Exit(True);
    end;
  end;
  Result:= False;
end;

function HasCompleteBoolEval(const ARaw: TBytes): Boolean;
begin
  var S: string:= UpperCase(TEncoding.ANSI.GetString(ARaw));
  Result:= ContainsStr(S, '{$B+') or ContainsStr(S, '{$BOOLEVAL ON');
end;

/// <summary>True when an effect witness names a GAP in the proof, not an effect: an unbound callee, a callee with no
/// facts (a C import), or an unbound member.</summary>
/// <param name="AWitness">The stored effect_witness text of a routine.</param>
/// <returns>True for a gap witness. False for a proven effect (a field / global / parameter write, file system,
/// SQL) and for an empty witness.</returns>
/// <remarks>2.3 FPFIX23B: the summary keeps ONE witness. When it is a gap, a `g` / `s` flag beside the `?` has no
/// shown evidence, and the finding would read `has an effect (calls LowerCase (unbound))` -- pure RTL names such
/// as LowerCase, SameText, MatchStr and the ts_node_* getters were 1,153 of 2,028 findings on the 2.2 self-run.
/// A finding must show a proven effect (the REVFIX-162A S6 principle: a summary with `?` proves nothing). 2.3
/// PURITYWIT23: the purity stage now replaces a gap witness by the first global / own-field / parameter witness, so
/// on a fresh index a gap witness means no such write exists; an index whose purity rows predate that change can
/// still hide a real global write here until its routines are re-scanned.</remarks>
function IsGapWitness(const AWitness: string): Boolean;
begin
  Result:= ContainsStr(AWitness, '(unbound') or ContainsStr(AWitness, '(no facts for callee)') or
    ContainsStr(AWitness, '(unbound member)');
end;
{ 2.13 EFFECTS313: the calls of ASymbolId that have no call edge. `X:= Obj.Next` is a call of the library like `X:= Obj.Next()`,
  but its row is of kind member-access or read, so GetUnresolvedCallsFromSymbol alone does not give it. }
function CallsWithoutEdge(const AStore: ISymbolStore; ASymbolId: Int64): TArray<TReference>;
begin
  Result:= AStore.GetUnresolvedCallsFromSymbol(ASymbolId) + LibraryCallsWithoutParentheses(AStore, ASymbolId);
end;

{ `T.Create` without arguments, on the class itself: it makes an object nobody else has yet. A constructor called on an
  object or on a class variable answers False. }
function MakesPlainObject(const ARef: TReference): Boolean;
begin
  var Made: string:= ARef.ReceiverText;
  var Generic: Integer:= Pos('<', Made);
  if Generic > 0 then Made:= Copy(Made, 1, Generic - 1);
  Made:= Copy(Made, LastDelimiter('.', Made) + 1, MaxInt);
  Result:= (ARef.ExternalKind = EXTERNAL_KIND_PARENLESS_CALL) and SameText(ARef.NameText, 'Create') and (Made <> '')
    and (SameText(ARef.ReceiverTypeText, Made) or StartsText(Made + '<', ARef.ReceiverTypeText));
end;

constructor TLibraryAnswers.Create(const ALibrary: ISymbolStore);
begin
  inherited Create;
  FLibrary:= ALibrary;
  FKnown  := TDictionary<string, Boolean>.Create;
end;

destructor TLibraryAnswers.Destroy;
begin
  FKnown.Free;
  inherited Destroy;
end;

function TLibraryAnswers.ShowsNoWrite(const ARef: TReference): Boolean;
const
  CRoutines = [skFunction, skProcedure, skMethod, skConstructor, skDestructor];
  CNoFields = 'System.TObject';

  function OnPlainValue(const AOwner: TSymbol): Boolean;
  begin
    Result:= AOwner.IsHelper and (AOwner.Kind = skRecord);
  end;

  function NeedsArgument(const ARoutine: TSymbol): Boolean;
  begin
    Result:= Trim(ARoutine.Signature).StartsWith('(') and not ARoutine.Signature.Contains('=');
  end;

  function HasNothingToWriteTo(const ARoutine: TSymbol): Boolean;
  begin
    var Owner: TSymbol:= FLibrary.GetSymbolById(ARoutine.ParentId);
    var NoObject: Boolean:= (Owner.Kind = skUnit) or ARoutine.IsClassMethod or OnPlainValue(Owner) or SameText(Owner.QualifiedName, CNoFields);
    Result:= NoObject and Trim(ARoutine.Signature).StartsWith(':') and not ARoutine.IsVirtual;
  end;

begin
  if not Assigned(FLibrary) or (ARef.ExternalTarget = '') then Exit(False);
  var Bare: Boolean:= ARef.ExternalKind = EXTERNAL_KIND_PARENLESS_CALL;
  var Key: string:= LowerCase(ARef.ExternalTarget) + (if Bare then '' else '()');
  if FKnown.TryGetValue(Key, Result) then Exit;
  Result:= False;
  var Rows: TArray<TSymbol>:= FLibrary.FindSymbolsByQualifiedName(ARef.ExternalTarget);
  { P.GetValue<Integer>('line') is stored as a call without brackets too: then each overload needs an argument, and all count. }
  var OnlyWithout: Boolean:= False;
  for var Row: TSymbol in Rows do
    OnlyWithout:= OnlyWithout or (Bare and (Row.Kind in CRoutines) and not NeedsArgument(Row));
  for var S: TSymbol in Rows do
  begin
    if (S.Kind not in CRoutines) or (OnlyWithout and NeedsArgument(S)) then Continue;
    var Facts: TSymbolFacts:= FLibrary.GetSymbolFacts(S.Id);
    var Sum: TEffectSummary:= TEffectSummary.Decode(Facts.EffectSummary);
    var Free: Boolean:= (Facts.EffectFree = CEffectFreeProven) and not S.IsVirtual;
    var NoWriteSeen: Boolean:= (Sum.Flags = [efUnknown]) and (Length(Sum.Params) = 0);
    Result:= Facts.Present and (Free or (NoWriteSeen and HasNothingToWriteTo(S)));
    if not Result then Break;
  end;
  FKnown.Add(Key, Result);
end;

{ An unresolved call known to have no effect: a purity axiom, a read-only fact call or an effect-free built-in. }
function IsProvenFreeCall(const ARef: TReference): Boolean;
var
  BSum: TEffectSummary;
begin
  Result:= IsReadOnlyFactCall(ARef.NameText, ARef.ReceiverText) or (IsIntrinsicReceiver(ARef.ReceiverText) and
    (IsPurityAxiom(ARef.NameText) or (BuiltinSummary(ARef.NameText, BSum) and BSum.IsEffectFree)));
end;

{ 2.7: a library call that leaves nothing behind although no purity fact says so: a for-in loop steps an enumerator it
  made itself, and these routines only ask the command line or the file system. }
function IsLibraryReadCall(const ARef: TReference): Boolean;
const
  CForIn = 'System.@intrinsic.ForIn.';
  CReads: array[0..4] of string = ('System.ParamStr', 'System.IOUtils.TFile.Exists', 'System.IOUtils.TDirectory.Exists',
    'System.SysUtils.FileExists', 'System.SysUtils.DirectoryExists');
begin
  Result:= StartsText(CForIn, ARef.ExternalTarget) or MatchText(ARef.ExternalTarget, CReads);
end;

function FindDefProcAt(const ARoot: TTSNode; ARow: Integer): TTSNode; forward;

{ The body of ASym read for its own writes; nil when its source cannot be read. The caller frees it. }
function FetchBodyOf(const AStore: ISymbolStore; const ASym: TSymbol): TCacheFillBody;
begin
  Result:= nil;
  if ASym.ImplStartLine <= 0 then Exit;
  var PF: TParsedFile:= TAstParseCache.Get(AStore.GetFilePath(ASym.FileId));
  if not Assigned(PF.Tree) then Exit;
  var Proc: TTSNode:= FindDefProcAt(PF.Tree.RootNode, ASym.ImplStartLine - 1);
  if not (Proc.IsNull or Proc.ChildByField('body').IsNull) then Result:= TCacheFillBody.Create(Proc, PF.Src, ASym.Name);
end;

{ 2.7: `L.Free` in the routine that made L. False for a parameter, a field, a global and a local that holds an object read
  out of one of those. }
function FreesOwnLocal(ABody: TCacheFillBody; const ASym: TSymbol; const ARef: TReference): Boolean;
begin
  var Name: string:= Trim(ARef.ReceiverText);
  Result:= SameText(ARef.NameText, 'Free') and HasNameForm(Name) and not TRegEx.IsMatch(ASym.Signature, '(?i)\b' + Name + '\b')
    and ABody.OwnsLocal(Name);
end;
{ 2.4 PURITYG24B: True when ASym calls a routine the index bound to a library (an unresolved call with an
  external_target) that is not a purity axiom, a read-only fact call, a regex match or an effect-free built-in. Such a callee was
  SEEN and not proven free -- a shallow library verdict or a virtual library routine (RTLFACTS23 c5 / c6) -- so a
  `?` beside it is a possible effect, not the gap an unbound callee (no index saw it) leaves. The library verdict
  itself is not read (this rule has no library store), so a library callee a deep library proved free blocks the
  exemption too: the conservative direction (the finding stays). 2.7: when every parameter ASym writes (AWritten) is an out
  parameter and its body changes nothing else (LeavesStateAlone), it is a pure fetch: a library call that leaves nothing
  behind does not count. A var parameter may carry state, so there it does. }
function CallsUnprovenLibraryRoutine(const AStore: ISymbolStore; const ASym: TSymbol; const AWritten: TArray<Integer>;
  ALibrary: TLibraryAnswers): Boolean;
var
  P: TSignatureParam;
begin
  Result:= False;
  var Unproven: TArray<TReference>:= nil;
  for var R: TReference in CallsWithoutEdge(AStore, ASym.Id) do
    if not (R.ExternalTarget.IsEmpty or IsProvenFreeCall(R) or IsRegexMatchCall(R) or MakesPlainObject(R) or ALibrary.ShowsNoWrite(R)) then
      Unproven:= Unproven + [R];
  if Length(Unproven) = 0 then Exit;
  for var PIdx: Integer in AWritten do
    if not (SignatureParam(ASym.Signature, PIdx, P) and SameText(P.Mode, 'out')) then Exit(True);
  var Body: TCacheFillBody:= FetchBodyOf(AStore, ASym);
  if not Assigned(Body) then Exit(True);
  try
    if not Body.LeavesStateAlone then Exit(True);
    for var R: TReference in Unproven do
      if not (IsLibraryReadCall(R) or FreesOwnLocal(Body, ASym, R)) then Exit(True);
  finally
    Body.Free;
  end;
end;

function CollectSideEffectInShortCircuit(const AStore: ISymbolStore;
  AOnlyFileId: Int64; const ALibraryStore: ISymbolStore): TArray<TLintFinding>;
var
  Findings: TList<TLintFinding>;
  Facts   : TDictionary<Int64, TSymbolFacts>;
  FileIdOf: TDictionary<string, Int64>;
  Seen    : TDictionary<string, Boolean>;
  Idents  : TList<TTSNode>;
  LineCache: TDictionary<string, TArray<string>>;
  BoolEvalOf: TDictionary<string, Boolean>;
  Memo    : TMemoChainJudge;
begin
  Findings:= TList<TLintFinding>.Create;
  Facts   := TDictionary<Int64, TSymbolFacts>.Create;
  FileIdOf:= TDictionary<string, Int64>.Create(TIStringComparer.Ordinal);
  Seen    := TDictionary<string, Boolean>.Create;
  Idents  := TList<TTSNode>.Create;
  LineCache:= TDictionary<string, TArray<string>>.Create;
  BoolEvalOf:= TDictionary<string, Boolean>.Create;
  Memo    := TMemoChainJudge.Create(AStore, Facts, ALibraryStore);
  try
    for var Fi in AStore.GetAllFileIds do
      FileIdOf.AddOrSetValue(AStore.GetFilePath(Fi), Fi);
    for var F in PurityAllFacts(AStore) do Facts.AddOrSetValue(F.SymbolId, F);
    for var Sym in PurityRoutines(AStore) do
    begin
      TAstParseCache.ClearAbove;
      var SF: TSymbolFacts;
      if (not Facts.TryGetValue(Sym.Id, SF)) or (SF.EffectFree <> CEffectFreeNotProven) then Continue;
      var Sum: TEffectSummary:= TEffectSummary.Decode(SF.EffectSummary);
      { A write to a by-value scalar parameter is local (Inc(AIdx)); a heap flag beside a '?' is a gap in the
        proof, not a proven effect. Neither alone is an effect worth a finding. }
      var Written: TArray<Integer>:= nil;
      for var PIdx in Sum.Params do
        if not IsByValueScalarParam(Sym.Signature, PIdx) then Written:= Written + [PIdx];
      if (Sum.Flags * [efGlobal, efSelfFields] = []) and (Length(Written) = 0)
        and ((efHeap not in Sum.Flags) or (efUnknown in Sum.Flags)) then Continue;
      { 2.3 FPFIX23B: the only recorded witness is a gap in the proof, not an effect (see IsGapWitness). }
      if (efUnknown in Sum.Flags) and IsGapWitness(SF.EffectWitness) then Continue;
      var BoolRet: Boolean:= IsBooleanReturn(Sym.Signature);
      var Deliberate: Boolean:= CalleeIsDeliberate(AStore, Sym, Sum, SF.EffectWitness, BoolRet, Memo);
      var Fetch: Boolean:= CalleeIsAccumulatorFetch(Sym, Sum, BoolRet);
      { 2.4 FPFIX24-6 P1: a Boolean callee whose only PROVEN effect is writing a var / out parameter is the parse
        chain `if ReadStr(P, S) and ScanNumber(P, N)`; the `?` beside it is a gap in the proof, not an effect (a
        witness that is itself a gap never reaches here). A global, own-field or heap flag beside it still fires. }
      var ParamOnly: Boolean:= BoolRet and (Length(Written) > 0) and (Sum.Flags * [efGlobal, efSelfFields, efHeap] = []);
      { PURITYG24B: with a library in this run, a library-bound callee left unproven keeps the `?` an effect. }
      var SeenUnproven: Boolean:= (efUnknown in Sum.Flags) and Assigned(ALibraryStore) and
        CallsUnprovenLibraryRoutine(AStore, Sym, Written, Memo.LibraryAnswers);
      if ParamOnly and not SeenUnproven then
        Deliberate:= True;
      { 2.6 INTFP26: neither exemption covers a value stored in an OBJECT the callee was given: nothing is fetched. }
      if ParamOnly and Deliberate and not IsTryName(Sym.Name) and Memo.StoresInParamObject(Sym, Written) then
        Deliberate:= False;
      for var C in ResolvedCallsOnly(AStore.FindResolvedCallers(Sym.Id)) do
      begin
        var FileId: Int64;
        if not AcceptCallSite(C, Sym.Id, AOnlyFileId, FileIdOf, Seen, FileId) then Continue;
        if not AndOrNear(LinesOf(C.FullPath, LineCache), C.CallSiteLine) then Continue;
        { Get answers Tree = nil for a missing or unreadable file. }
        var PF: TParsedFile:= TAstParseCache.Get(C.FullPath);
        if PF.Tree = nil then Continue;
        { 2.1 N26: a file's complete-boolean-evaluation answer is read once, not once per call site in it }
        var CompleteEval: Boolean;
        if not BoolEvalOf.TryGetValue(C.FullPath, CompleteEval) then
        begin
          CompleteEval:= HasCompleteBoolEval(PF.RawSrc);
          BoolEvalOf.Add(C.FullPath, CompleteEval);
        end;
        if CompleteEval then Continue;
        Idents.Clear;
        CollectIdentsOnRow(PF.Tree.RootNode, C.CallSiteLine - 1, Sym.Name, PF.Src, Idents);
        if Idents.Count = 0 then Continue;
        var AllGuarded: Boolean:= True;
        var AnyAccidental: Boolean:= False;
        for var Id in Idents do
        begin
          var J: TShortCircuitJudge;
          J.Src       := PF.Src;
          J.Callee    := Id;
          J.BoolCallee:= BoolRet;
          if not J.Guarded then
          begin
            AllGuarded:= False;
            Break;
          end;
          { v162 FP-ORM3C: `X:= X and Fetch(..)` stops at the first failure on purpose. That shape is
            deliberate by itself (REVFIX-162A S6: a Read<Word> accumulator fetch is not Deliberate elsewhere). }
          var AndFetch: Boolean:= J.IsAccumulator and Fetch and J.AccumulatesWithAndOnly;
          var LostCall: Boolean:= J.IsAccumulator and not AndFetch;
          if LostCall or ((not Deliberate) and (not AndFetch) and (not J.NilGuardsReceiver)) then
            AnyAccidental:= True;
        end;
        if (not AllGuarded) or (not AnyAccidental) then Continue;
        var Fd: TLintFinding:= Default(TLintFinding);
        Fd.RuleId    := SIDE_EFFECT_IN_SHORT_CIRCUIT_RULE;
        Fd.FilePath  := C.FullPath;
        Fd.FileId    := FileId;
        Fd.StartLine := C.CallSiteLine;
        Fd.EndLine   := C.CallSiteLine;
        Fd.StartCol  := TAstParseCache.CharCol(Fd.FilePath, Idents[0].StartPoint); { 1.52 BK-COLS2: character column }
        Fd.EndCol    := Fd.StartCol + Length(Sym.Name);
        Fd.Severity  := CSeverityInfo;
        Fd.SymbolName:= Sym.Name;
        Fd.Message   := Format(
          '%s is called in the right operand of a short-circuit and/or and has an effect ' +
          '(effect_summary ''%s'': %s) -- it runs only when the left operand does not decide the result',
          [Sym.QualifiedName, SF.EffectSummary, SF.EffectWitness]);
        Findings.Add(Fd);
      end;
    end;
    Result:= Findings.ToArray;
  finally
    Memo.Free;
    BoolEvalOf.Free;
    LineCache.Free;
    Idents.Free;
    Seen.Free;
    FileIdOf.Free;
    Facts.Free;
    Findings.Free;
  end;
end; // function

{ ---- property-getter-with-effect ------------------------------------------- }

{ The class a declProp belongs to: the name of its nearest declType ancestor,
  generic argument list stripped. '' when there is none. }
function OwningTypeName(const AProp: TTSNode; const ASrc: TBytes): string;
begin
  Result:= '';
  var P: TTSNode:= AProp.Parent;
  while not P.IsNull do
  begin
    if P.NodeType = 'declType' then
    begin
      Result:= Trim(NodeText(P.ChildByField('name'), ASrc));
      var Lt: Integer:= Pos('<', Result);
      if Lt > 0 then Result:= Trim(Copy(Result, 1, Lt - 1));
      Exit;
    end;
    P:= P.Parent;
  end;
end;

procedure CollectNodesOfType(const N: TTSNode; const AType: string; AOut: TList<TTSNode>);
begin
  if N.IsNull then Exit;
  if N.NodeType = AType then AOut.Add(N);
  for var I:= 0 to N.NamedChildCount - 1 do
    CollectNodesOfType(N.NamedChild(I), AType, AOut);
end;

function FindDefProcAt(const ARoot: TTSNode; ARow: Integer): TTSNode;
begin
  Result:= Default(TTSNode);
  if ARoot.IsNull then Exit;
  if (Integer(ARoot.StartPoint.Row) > ARow) or (Integer(ARoot.EndPoint.Row) < ARow) then Exit;
  if (ARoot.NodeType = 'defProc') and (Integer(ARoot.StartPoint.Row) = ARow) then Exit(ARoot);
  for var I:= 0 to ARoot.NamedChildCount - 1 do
  begin
    Result:= FindDefProcAt(ARoot.NamedChild(I), ARow);
    if not Result.IsNull then Exit;
  end;
end;

{ True when the condition subtree tests nil, calls Assigned, or names one of
  AAssigned (lowercase). }
function ConditionGuards(const N: TTSNode; const ASrc: TBytes; AAssigned: TDictionary<string, Boolean>): Boolean;
begin
  if N.IsNull then Exit(False);
  if N.NodeType = 'kNil' then Exit(True);
  if N.NodeType = 'identifier' then
  begin
    var T: string:= LowerCase(NodeText(N, ASrc));
    Exit((T = 'assigned') or AAssigned.ContainsKey(T));
  end;
  for var I:= 0 to N.NamedChildCount - 1 do
    if ConditionGuards(N.NamedChild(I), ASrc, AAssigned) then Exit(True);
  Result:= False;
end;

function IsLazyInitGetter(const ARoot: TTSNode; const ASrc: TBytes; const AGetter: TSymbol): Boolean;
const
  CCondNodes: array[0..3] of string = ('if', 'ifElse', 'while', 'repeat');
var
  AssignedNames: TDictionary<string, Boolean>;
  Nodes    : TList<TTSNode>;
begin
  Result:= False;
  var Proc: TTSNode:= FindDefProcAt(ARoot, AGetter.ImplStartLine - 1);
  if Proc.IsNull then Exit;
  var Body: TTSNode:= Proc.ChildByField('body');
  if Body.IsNull then Exit;
  AssignedNames:= TDictionary<string, Boolean>.Create;
  Nodes    := TList<TTSNode>.Create;
  try
    CollectNodesOfType(Body, 'assignment', Nodes);
    for var A in Nodes do
    begin
      var L: string:= LowerCase(Trim(NodeText(A.ChildByField('lhs'), ASrc)));
      if StartsStr('self.', L) then L:= Copy(L, Length('self.') + 1, MaxInt);
      if (L <> '') and (L <> 'result') and not SameText(L, AGetter.Name) then
        AssignedNames.AddOrSetValue(L, True);
    end;
    for var T in CCondNodes do
    begin
      Nodes.Clear;
      CollectNodesOfType(Body, T, Nodes);
      for var C in Nodes do
        if ConditionGuards(C.ChildByField('condition'), ASrc, AssignedNames) then Exit(True);
    end;
  finally
    Nodes.Free;
    AssignedNames.Free;
  end;
end;

{ Stricter than IsLazyInitGetter, for a routine that is NOT a getter: besides the
  guarding condition, EVERY assignment other than to Result sits under an `if`
  that tests nil, Assigned or what the body assigns. A stream's Write tests the
  size it grows but moves its position unconditionally, so it is no memo. }
function IsMemoRoutine(const ARoot: TTSNode; const ASrc: TBytes; const ARoutine: TSymbol): Boolean;
var
  AssignedNames: TDictionary<string, Boolean>;
  Nodes        : TList<TTSNode>;
begin
  Result:= False;
  if not IsLazyInitGetter(ARoot, ASrc, ARoutine) then Exit;
  var Proc: TTSNode:= FindDefProcAt(ARoot, ARoutine.ImplStartLine - 1);
  if Proc.IsNull then Exit; { 2.4 RAWBYTESAV24: same guard as IsLazyInitGetter }
  var Body: TTSNode:= Proc.ChildByField('body');
  AssignedNames:= TDictionary<string, Boolean>.Create;
  Nodes        := TList<TTSNode>.Create;
  try
    CollectNodesOfType(Body, 'assignment', Nodes);
    var Writes: TArray<TTSNode>:= nil;
    for var A in Nodes do
    begin
      var L: string:= LowerCase(Trim(NodeText(A.ChildByField('lhs'), ASrc)));
      if StartsStr('self.', L) then L:= Copy(L, Length('self.') + 1, MaxInt);
      if (L = '') or (L = 'result') or SameText(L, ARoutine.Name) then Continue;
      AssignedNames.AddOrSetValue(L, True);
      Writes:= Writes + [A];
    end;
    for var W in Writes do
    begin
      var Guarded: Boolean:= False;
      var P: TTSNode:= W.Parent;
      while (not P.IsNull) and (not SameNode(P, Body)) and not Guarded do
      begin
        Guarded:= MatchStr(P.NodeType, ['if', 'ifElse']) and
          ConditionGuards(P.ChildByField('condition'), ASrc, AssignedNames);
        P:= P.Parent;
      end;
      if not Guarded then Exit;
    end;
    Result:= True;
  finally
    Nodes.Free;
    AssignedNames.Free;
  end;
end;

{ ---- memo chain (2.3 MEMOEX23) ---------------------------------------------- }

{ Every identifier under N, lowercased, into AOut. }
procedure CollectIdentNames(const N: TTSNode; const ASrc: TBytes; AOut: TDictionary<string, Boolean>);
begin
  if N.IsNull then Exit;
  if N.NodeType = 'identifier' then AOut.AddOrSetValue(LowerCase(NodeText(N, ASrc)), True);
  for var I:= 0 to N.NamedChildCount - 1 do
    CollectIdentNames(N.NamedChild(I), ASrc, AOut);
end;

{ The root name of an assignment target, lowercased: `Self.FCache[I].X` -> 'fcache'. }
function TargetRoot(const ALhs: string): string;
begin
  Result:= LowerCase(Trim(ALhs));
  if StartsStr('self.', Result) then Result:= Copy(Result, Length('self.') + 1, MaxInt);
  for var I:= 1 to Length(Result) do
    if not IsNameChar(Result[I]) then Exit(Copy(Result, 1, I - 1));
end;

{ True when N names ARoot among its identifiers. }
function NamesRoot(const N: TTSNode; const ASrc: TBytes; const ARoot: string): Boolean;
begin
  var Names: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    CollectIdentNames(N, ASrc, Names);
    Result:= Names.ContainsKey(ARoot);
  finally
    Names.Free;
  end;
end;

{ True when every node between AIf and ABody is a plain statement list: the if runs on every path through the body
  that reaches it, never only inside a branch or a loop. }
function AtBodyTop(const AIf, ABody: TTSNode): Boolean;
begin
  var P: TTSNode:= AIf.Parent;
  while (not P.IsNull) and not SameNode(P, ABody) do
  begin
    if not MatchStr(P.NodeType, ['block', 'statements', 'try']) then Exit(False);
    P:= P.Parent;
  end;
  Result:= not P.IsNull;
end;

{ ---- keyed cache fill (2.6 EFFRULE26) ----------------------------------------- }

const
  CLookup = 'trygetvalue';

{ Is N inside AOuter? }
function IsWithin(const N, AOuter: TTSNode): Boolean;
begin
  Result:= (not AOuter.IsNull) and (N.StartByte >= AOuter.StartByte) and (N.EndByte <= AOuter.EndByte);
end;

constructor TCacheFillBody.Create(const AProc: TTSNode; const ASrc: TBytes; const ARoutineName: string);
begin
  inherited Create;
  FSrc    := ASrc;
  FProc   := AProc;
  FBody   := AProc.ChildByField('body');
  FOwnName:= LowerCase(ARoutineName);
  FLocals := TDictionary<string, Boolean>.Create;
  FAliases:= TDictionary<string, Boolean>.Create;
  FAssigns:= TList<TTSNode>.Create;
  FDots   := TList<TTSNode>.Create;
  FCalls  := TList<TTSNode>.Create;
  FIfs    := TList<TTSNode>.Create;
  FLocals.Add('result', True);
  FLocals.AddOrSetValue(FOwnName, True);
  Scan(AProc);
end;

destructor TCacheFillBody.Destroy;
begin
  FIfs.Free;
  FCalls.Free;
  FDots.Free;
  FAssigns.Free;
  FAliases.Free;
  FLocals.Free;
  inherited Destroy;
end;

{ The names a parameter, variable or inline variable declaration introduces. An inline one without a type counts its
  first name only: `var L:= FList` must not make FList a local. }
procedure TCacheFillBody.ScanDecl(const N: TTSNode);
begin
  var Ty: TTSNode:= N.ChildByField('type');
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
  begin
    var Ch: TTSNode:= N.NamedChild(I);
    if Ch.NodeType <> 'identifier' then Continue;
    if (not Ty.IsNull) and (Ch.StartByte >= Ty.StartByte) then Exit;
    FLocals.AddOrSetValue(LowerCase(NodeText(Ch, FSrc)), True);
    if Ty.IsNull then Exit;
  end;
end;

{ Remembers the local ATarget names when ASource reads it out of state: FBag, FItems[0], FMap.Get(K), an item of a loop
  over FItems. An object made by a constructor or answered by a routine of the unit is no alias. }
procedure TCacheFillBody.NoteAlias(const ATarget, ASource: TTSNode);
const
  CCreate = 'create';
begin
  if ATarget.IsNull or ASource.IsNull or not MatchStr(ATarget.NodeType, ['identifier', 'varAssignDef']) then Exit;
  var Src: TTSNode:= Unparen(ASource);
  var Callee: TTSNode:= if Src.NodeType = 'exprCall' then Src.ChildByField('entity') else Src;
  if Callee.IsNull or ((Src.NodeType = 'exprCall') and (Callee.NodeType = 'identifier')) then Exit;
  if (Callee.NodeType = 'exprDot') and SameText(Squeezed(Callee.ChildByField('rhs')), CCreate) then Exit;
  if not IsState(TargetRoot(NodeText(Src, FSrc))) then Exit;
  var Name: string:= TargetRoot(NodeText(ATarget, FSrc));
  if ATarget.NodeType = 'varAssignDef' then
    for var I: Integer:= ATarget.NamedChildCount - 1 downto 0 do
      if ATarget.NamedChild(I).NodeType = 'identifier' then Name:= LowerCase(NodeText(ATarget.NamedChild(I), FSrc));
  FAliases.AddOrSetValue(Name, True);
end;

procedure TCacheFillBody.Scan(const N: TTSNode);
begin
  if N.IsNull or FRefused then Exit;
  var T: string:= N.NodeType;
  if MatchStr(T, ['lambda', 'with']) or ((T = 'defProc') and not SameNode(N, FProc)) then
  begin
    FRefused:= True;
    Exit;
  end;
  if MatchStr(T, ['declArg', 'declVar', 'varDef', 'varAssignDef']) then ScanDecl(N)
  else if T = 'assignment' then
  begin
    { `var X:= e` is an assignment to a varAssignDef: a declaration, no write }
    if N.ChildByField('lhs').NodeType <> 'varAssignDef' then FAssigns.Add(N);
    NoteAlias(N.ChildByField('lhs'), N.ChildByField('rhs'));
  end
  else if T = 'foreach' then NoteAlias(N.ChildByField('iterator'), N.ChildByField('iterable'))
  else if T = 'exprDot' then FDots.Add(N)
  else if T = 'exprCall' then FCalls.Add(N)
  else if T = 'if' then FIfs.Add(N);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do Scan(N.NamedChild(I));
end;

{ Lowercased text without blanks and without a leading `self.`. }
function TCacheFillBody.Squeezed(const N: TTSNode): string;
const
  CSelfDot = 'self.';
begin
  Result:= LowerCase(NodeText(N, FSrc)).Replace(' ', '').Replace(#9, '').Replace(#10, '').Replace(#13, '');
  if StartsStr(CSelfDot, Result) then Delete(Result, 1, Length(CSelfDot));
end;

{ Argument AIndex (0-based) of ACall, a null node when there is none. }
class function TCacheFillBody.Arg(const ACall: TTSNode; AIndex: Integer): TTSNode;
begin
  Result:= Default(TTSNode);
  if ACall.IsNull then Exit;
  var Args: TTSNode:= ACall.ChildByField('args');
  if (not Args.IsNull) and (AIndex < Args.NamedChildCount) then Result:= Args.NamedChild(AIndex);
end;

{ The call whose callee is ADot, a null node for a member used without an argument list. }
class function TCacheFillBody.CallOfDot(const ADot: TTSNode): TTSNode;
begin
  Result:= ADot.Parent;
  if Result.IsNull or (Result.NodeType <> 'exprCall') or not SameNode(Result.ChildByField('entity'), ADot) then
    Result:= Default(TTSNode);
end;

function TCacheFillBody.IsState(const ARoot: string): Boolean;
begin
  Result:= (ARoot <> '') and not FLocals.ContainsKey(ARoot);
end;

function TCacheFillBody.IsLocalObject(const AReceiver: string): Boolean;
begin
  var Root: string:= TargetRoot(AReceiver);
  if (Root = '') or IsState(Root) or FAliases.ContainsKey(Root) then Exit(False);
  if IsAnswerName(Root) then Exit(True);
  { a local a lookup fills holds an object of the container it was looked up in }
  for var D: TTSNode in FDots do
    if SameText(Squeezed(D.ChildByField('rhs')), CLookup) and SameText(Squeezed(Arg(CallOfDot(D), 1)), Root) and
       IsState(TargetRoot(NodeText(D.ChildByField('lhs'), FSrc))) then Exit(False);
  Result:= True;
end;

function TCacheFillBody.OwnsLocal(const AName: string): Boolean;
begin
  Result:= (not FRefused) and IsLocalObject(AName);
end;

function TCacheFillBody.IsAnswerName(const AName: string): Boolean;
begin
  Result:= MatchText(AName, ['result', FOwnName]);
end;

{ 1 = the condition of AIf is ARoot.ContainsKey(AKey) or ARoot.TryGetValue(AKey, <one name>), -1 = `not` that probe,
  0 = anything else, a combined condition included. }
function TCacheFillBody.ProbeSign(const AIf: TTSNode; const ARoot, AKey: string): Integer;
begin
  Result:= 1;
  var Cond: TTSNode:= Unparen(AIf.ChildByField('condition'));
  if Cond.IsNull then Exit(0);
  if (Cond.NodeType = 'exprUnary') and SameText(OperatorOf(Cond), 'kNot') then
  begin
    Result:= -1;
    Cond:= Unparen(Cond.ChildByField('operand'));
  end;
  var S: string:= Squeezed(Cond);
  if SameText(S, ARoot + '.containskey(' + AKey + ')') then Exit;
  var Probe: string:= ARoot + '.trygetvalue(' + AKey + ',';
  if not (StartsStr(Probe, S) and EndsStr(')', S)) then Exit(0);
  var OutArg: string:= Copy(S, Length(Probe) + 1, Length(S) - Length(Probe) - 1);
  if (OutArg = '') or (TargetRoot(OutArg) <> OutArg) then Result:= 0;
end;

{ Does the then branch of AIf always end in Exit? }
function TCacheFillBody.EndsInExit(const AIf: TTSNode): Boolean;
const
  CBegin = 'begin';
  CEnd   = 'end';
begin
  var S: string:= Squeezed(AIf.ChildByField('then'));
  if StartsStr(CBegin, S) and EndsStr(CEnd, S.TrimRight([';'])) then
  begin
    S:= S.TrimRight([';']);
    S:= Copy(S, Length(CBegin) + 1, Length(S) - Length(CBegin) - Length(CEnd));
  end;
  S:= S.TrimRight([';']);
  var Last: string:= Copy(S, LastDelimiter(';', S) + 1, MaxInt);
  Result:= SameText(Last, 'exit') or StartsStr('exit(', Last);
end;

{ The nearest if / if-else around N inside the body, else a null node. }
function TCacheFillBody.EnclosingIf(const N: TTSNode): TTSNode;
begin
  Result:= N.Parent;
  while (not Result.IsNull) and not SameNode(Result, FBody) do
  begin
    if MatchStr(Result.NodeType, ['if', 'ifElse']) then Exit;
    Result:= Result.Parent;
  end;
  Result:= Default(TTSNode);
end;

{ Is N in the branch of AIf that runs only when ARoot does not hold AKey? }
function TCacheFillBody.OnAbsentSide(const N, AIf: TTSNode; const ARoot, AKey: string): Boolean;
begin
  if (not IsWithin(N, AIf)) or IsWithin(N, AIf.ChildByField('condition')) then Exit(False);
  var Sign: Integer:= ProbeSign(AIf, ARoot, AKey);
  Result:= if IsWithin(N, AIf.ChildByField('then')) then Sign < 0 else Sign > 0;
end;

{ Fills FInserts; sets FRefused for an insert that is no plain `FCache.Add(Key, ..)`, whose arguments read the cache, or for
  a TryGetValue that writes a non-local. }
procedure TCacheFillBody.CollectInserts;
const
  { as a statement these change what a container holds, also when the callee stores no effect (a library Clear) }
  COtherStores: array[0..4] of string = ('insert', 'append', 'delete', 'remove', 'clear');
begin
  for var D: TTSNode in FDots do
  begin
    var Root: string:= TargetRoot(NodeText(D.ChildByField('lhs'), FSrc));
    if not IsState(Root) then Continue;
    var Member: string:= Squeezed(D.ChildByField('rhs'));
    var Call: TTSNode:= CallOfDot(D);
    if SameText(Member, CLookup) then FRefused:= FRefused or IsState(TargetRoot(Squeezed(Arg(Call, 1))));
    var Whole: TTSNode:= if Call.IsNull then D else Call;
    FRefused:= FRefused or (MatchStr(Member, COtherStores) and (Whole.Parent.NodeType = 'statement'));
    if not MatchStr(Member, ['add', 'addorsetvalue', 'tryadd']) then Continue;
    var Ins: TCacheInsert:= Default(TCacheInsert);
    Ins.Root:= Root;
    Ins.Key := Squeezed(Arg(Call, 0));
    Ins.Dot := D;
    FRefused:= FRefused or Ins.Key.IsEmpty or not SameText(Squeezed(D.ChildByField('lhs')), Root) or
      NamesRoot(Call.ChildByField('args'), FSrc, Root);
    FInserts:= FInserts + [Ins];
  end;
end;

{ The probe that keeps AInsert on the key-absent side: an enclosing if, or an exit guard that ran before it. }
function TCacheFillBody.FindGuard(var AInsert: TCacheInsert): Boolean;
begin
  var P: TTSNode:= EnclosingIf(AInsert.Dot);
  while not P.IsNull do
  begin
    if OnAbsentSide(AInsert.Dot, P, AInsert.Root, AInsert.Key) then
    begin
      AInsert.Guard:= P;
      Exit(True);
    end;
    P:= EnclosingIf(P);
  end;
  for var G: TTSNode in FIfs do
    if (G.EndByte <= AInsert.Dot.StartByte) and AtBodyTop(G, FBody) and EndsInExit(G) and
       (ProbeSign(G, AInsert.Root, AInsert.Key) > 0) then Exit(True);
  Result:= False;
end;

{ Is AInsert part of a once-per-key fill: beside an insert into ANOTHER container, both under the if that found that
  container's key absent, and that insert under no further condition? }
function TCacheFillBody.InBatchFill(const AInsert: TCacheInsert): Boolean;
begin
  for var K: TCacheInsert in FInserts do
  begin
    if SameText(K.Root, AInsert.Root) or K.Guard.IsNull or not SameNode(K.Guard, EnclosingIf(K.Dot)) then Continue;
    if OnAbsentSide(AInsert.Dot, K.Guard, K.Root, K.Key) then Exit(True);
  end;
  Result:= False;
end;

{ Is what AInsert stored read for the answer: by `TryGetValue(.., Result)` anywhere, or by an Exit(..) value or an
  assignment to Result AFTER the insert (before it, `Result:= not FSeen.ContainsKey(K)` asks "first time?")? }
function TCacheFillBody.AnswerReads(const AInsert: TCacheInsert): Boolean;
begin
  for var D: TTSNode in FDots do
    if SameText(Squeezed(D.ChildByField('lhs')), AInsert.Root) and SameText(Squeezed(D.ChildByField('rhs')), CLookup) and
       IsAnswerName(Squeezed(Arg(CallOfDot(D), 1))) then Exit(True);
  for var A: TTSNode in FAssigns do
    if (A.StartByte > AInsert.Dot.EndByte) and IsAnswerName(TargetRoot(NodeText(A.ChildByField('lhs'), FSrc))) and
       NamesRoot(A.ChildByField('rhs'), FSrc, AInsert.Root) then Exit(True);
  for var C: TTSNode in FCalls do
    if (C.StartByte > AInsert.Dot.EndByte) and SameText(Squeezed(C.ChildByField('entity')), 'exit') and
       NamesRoot(C.ChildByField('args'), FSrc, AInsert.Root) then Exit(True);
  Result:= False;
end;

{ Does a built-in that writes its first argument (Inc, SetLength, ..) get a non-local one? }
function TCacheFillBody.BuiltinWritesState: Boolean;
begin
  for var C: TTSNode in FCalls do
  begin
    var BSum: TEffectSummary;
    var Entity: TTSNode:= C.ChildByField('entity');
    if (not Entity.IsNull) and (Entity.NodeType = 'identifier') and BuiltinSummary(NodeText(Entity, FSrc), BSum) then
      for var PIdx: Integer in BSum.Params do
        if IsState(TargetRoot(Squeezed(Arg(C, PIdx)))) then Exit(True);
  end;
  Result:= False;
end;

{ Does a statement under N consist of a call of a plain routine (`Note(X);`, `Refresh;`)? What such a call answers is thrown
  away, so it is there for what it does. A built-in (Inc, SetLength) is judged by BuiltinWritesState; Exit, Break and
  Continue only steer the body. }
function TCacheFillBody.CallsAsStatement(const N: TTSNode): Boolean;
const
  CSteer: array[0..2] of string = ('exit', 'break', 'continue');
var
  BSum: TEffectSummary;
begin
  Result:= False;
  if N.IsNull then Exit;
  if (N.NodeType = 'statement') and (N.NamedChildCount > 0) then
  begin
    var Callee: TTSNode:= N.NamedChild(0);
    if Callee.NodeType = 'exprCall' then Callee:= Callee.ChildByField('entity');
    if (not Callee.IsNull) and (Callee.NodeType = 'identifier') then
    begin
      var Name: string:= Squeezed(Callee);
      if not (MatchStr(Name, CSteer) or BuiltinSummary(Name, BSum)) then Exit(True);
    end;
  end;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if CallsAsStatement(N.NamedChild(I)) then Exit(True);
end;

function TCacheFillBody.LeavesStateAlone: Boolean;
const
  CStores: array[0..13] of string = ('add', 'addorsetvalue', 'tryadd', 'insert', 'append', 'delete', 'remove', 'clear', 'push',
    'pop', 'enqueue', 'dequeue', 'extract', 'extractpair');
  COutput: array[0..1] of string = ('write', 'writeln');
begin
  Result:= False;
  if FRefused or BuiltinWritesState or CallsAsStatement(FBody) then Exit;
  for var A: TTSNode in FAssigns do
  begin
    var Root: string:= TargetRoot(NodeText(A.ChildByField('lhs'), FSrc));
    if (Root = '') or IsState(Root) then Exit;
    { naming another object is no write; writing a member of it is }
    if FAliases.ContainsKey(Root) and (A.ChildByField('lhs').NodeType <> 'identifier') then Exit;
  end;
  for var C: TTSNode in FCalls do
    if MatchStr(Squeezed(C.ChildByField('entity')), COutput) then Exit;
  for var D: TTSNode in FDots do
  begin
    if IsLocalObject(NodeText(D.ChildByField('lhs'), FSrc)) then Continue;
    var Call: TTSNode:= CallOfDot(D);
    var Whole: TTSNode:= if Call.IsNull then D else Call;
    if SameText(Whole.Parent.NodeType, 'statement') or MatchStr(Squeezed(D.ChildByField('rhs')), CStores) then Exit;
  end;
  Result:= True;
end;

{ True when the body writes nothing but locals and keyed caches the answer reads. A cache that only guards a batch
  fill counts as read when a cache filled in that batch is. }
function TCacheFillBody.OnlyFills: Boolean;
begin
  Result:= False;
  CollectInserts;
  if FRefused or BuiltinWritesState then Exit;
  for var A: TTSNode in FAssigns do
  begin
    var Root: string:= TargetRoot(NodeText(A.ChildByField('lhs'), FSrc));
    if (Root = '') or IsState(Root) then Exit;
  end;
  var Guarded: TArray<Boolean>;
  SetLength(Guarded, Length(FInserts));
  for var I: Integer:= 0 to High(FInserts) do Guarded[I]:= FindGuard(FInserts[I]);
  for var I: Integer:= 0 to High(FInserts) do
  begin
    if not (Guarded[I] or InBatchFill(FInserts[I])) then Exit;
    var Read: Boolean:= AnswerReads(FInserts[I]);
    for var Other: TCacheInsert in FInserts do
      Read:= Read or ((Other.Root <> FInserts[I].Root) and IsWithin(Other.Dot, FInserts[I].Guard) and AnswerReads(Other));
    if not Read then Exit;
  end;
  Result:= True;
end;

{ Does every call of ACallee in the body pass a plain local (or Result) as argument AOrdinal? False without a call. }
function TCacheFillBody.PassesLocal(const ACallee: string; AOrdinal: Integer): Boolean;
begin
  Result:= False;
  for var C: TTSNode in FCalls do
  begin
    if not SameText(NodeText(CalleeIdentOf(C), FSrc), ACallee) then Continue;
    var A: TTSNode:= Arg(C, AOrdinal);
    if A.IsNull or (A.NodeType <> 'identifier') or IsState(Squeezed(A)) then Exit(False);
    Result:= True;
  end;
end;

constructor TMemoChainJudge.Create(const AStore: ISymbolStore; AFacts: TDictionary<Int64, TSymbolFacts>; const ALibrary: ISymbolStore);
begin
  inherited Create;
  FLibraryAnswers:= TLibraryAnswers.Create(ALibrary);
  FStore  := AStore;
  FFacts  := AFacts;
  FVerdict:= TDictionary<Int64, Boolean>.Create;
end;

destructor TMemoChainJudge.Destroy;
begin
  FLibraryAnswers.Free;
  FVerdict.Free;
  inherited Destroy;
end;

function TMemoChainJudge.IsMemoChain(ASymbolId: Int64): Boolean;
begin
  if FVerdict.TryGetValue(ASymbolId, Result) then Exit;
  FVerdict.Add(ASymbolId, False); { in progress: a cycle back here answers False }
  var SF: TSymbolFacts;
  if not FFacts.TryGetValue(ASymbolId, SF) then Exit(False);
  if SF.EffectFree = CEffectFreeProven then Result:= True
  else
  begin
    var Sym: TSymbol:= FStore.GetSymbolById(ASymbolId);
    var Sum: TEffectSummary:= TEffectSummary.Decode(SF.EffectSummary);
    Result:= (Sym.Id = ASymbolId) and (Sym.ImplStartLine > 0) and (Sum.Flags * [efHeap, efUnknown] = []);
    for var PIdx in Sum.Params do
      if not IsByValueScalarParam(Sym.Signature, PIdx) then Result:= False;
    Result:= Result and BodyIsMemo(Sym) and CallsAreMemo(Sym);
  end;
  FVerdict[ASymbolId]:= Result;
end;

function TMemoChainJudge.WritesOnlyMemoField(const ASym: TSymbol): Boolean;
begin
  Result:= False;
  var SF: TSymbolFacts;
  if not FFacts.TryGetValue(ASym.Id, SF) or (Length(TEffectSummary.Decode(SF.EffectSummary).Params) > 0) then Exit;
  var Visited: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    Result:= WritesOnlyMemo(ASym, Visited);
  finally
    Visited.Free;
  end;
end;

function TMemoChainJudge.WritesOnlyMemo(const ASym: TSymbol; AVisited: TDictionary<Int64, Boolean>): Boolean;  // dl:ok too-many-exit-points@4d49 -- REVIEWED 2026-12-23 EFFRULE26: guard clauses, each Exit refuses one non-memo shape
const
  CTouches     = 'touches ';
  CSqlWrite    = 'writes SQL ';
  CCacheMember: array[0..4] of string = ('Add', 'AddOrSetValue', 'TryAdd', 'TryGetValue', 'ContainsKey');
var
  SF: TSymbolFacts;
  CF: TSymbolFacts;
begin
  if not AVisited.TryAdd(ASym.Id, True) then Exit(True); { a cycle: judged where it was entered }
  Result:= False;
  if (ASym.ImplStartLine <= 0) or not FFacts.TryGetValue(ASym.Id, SF) then Exit;
  if TEffectSummary.Decode(SF.EffectSummary).Flags * [efGlobal, efHeap] <> [] then Exit;
  if StartsStr(CTouches, SF.EffectWitness) or StartsStr(CSqlWrite, SF.EffectWitness) then Exit;
  var Path: string:= FStore.GetFilePath(ASym.FileId);
  var PF: TParsedFile:= TAstParseCache.Get(Path);
  if not Assigned(PF.Tree) then Exit;
  var Proc: TTSNode:= FindDefProcAt(PF.Tree.RootNode, ASym.ImplStartLine - 1);
  if Proc.IsNull or Proc.ChildByField('body').IsNull then Exit;
  var Body: TCacheFillBody:= TCacheFillBody.Create(Proc, PF.Src, ASym.Name);
  try
    if not (RoutineAtWritesOnlyMemo(Path, ASym.ImplStartLine) or (Body.OnlyFills and StateCallsAreFills(ASym, Body))) then
      Exit;
    for var E: TCallEdge in FStore.GetCallEdgesFromSymbol(ASym.Id) do
    begin
      if (E.TargetSymbolId = ASym.Id) or not FFacts.TryGetValue(E.TargetSymbolId, CF) then Continue;
      var CSum: TEffectSummary:= TEffectSummary.Decode(CF.EffectSummary);
      if (CSum.Flags * [efGlobal, efHeap, efSelfFields] = []) and (Length(CSum.Params) = 0) then Continue;
      var CSym: TSymbol:= FStore.GetSymbolById(E.TargetSymbolId);
      if CSym.Id <> E.TargetSymbolId then Exit;
      if MatchText(CSym.Name, CCacheMember) and (CSum.Flags * [efGlobal, efHeap] = []) then Continue;
      if StaysInLocalObject(E, CSym, CSum, Body) then Continue;
      if not CalleeWritesOnlyMemo(CSym, CSum, Body, AVisited) then Exit;
    end;
    Result:= True;
  finally
    Body.Free;
  end;
end;

const
  { container members that change what the container holds; judged by the shape of the routine, never by their own body }
  CContainerStores: array[0..7] of string = ('Add', 'AddOrSetValue', 'TryAdd', 'Insert', 'Append', 'Delete', 'Remove', 'Clear');
  CEnumeration: array[0..1] of string = ('GetEnumerator', 'MoveNext');

function TMemoChainJudge.StoresInParamObject(const ASym: TSymbol; const AWritten: TArray<Integer>): Boolean;
var
  P : TSignatureParam;
  SF: TSymbolFacts;
begin
  Result:= False;
  if not FFacts.TryGetValue(ASym.Id, SF) then Exit;
  var Visited: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    for var PIdx: Integer in AWritten do
      if SignatureParam(ASym.Signature, PIdx, P) and not MatchText(P.Mode, ['var', 'out']) then
      begin
        { a record passed by value is a copy: what the routine does to it is gone when it returns }
        var IsObject: Boolean:= SameText(P.Mode, 'const') or
          (CategoryInReach(FStore, P.TypeName, ASym.FileId) in [tcClass, tcInterface]);
        if IsObject and ContainsText(SF.EffectWitness, '; receiver ' + P.Name + ' is a parameter') then
          Result:= Result or CallsPlainFieldWriter(ASym, SF.EffectWitness, Visited);
        if IsObject then Result:= Result or AssignsMemberOf(ASym, P.Name);
        Result:= Result or InsertsInto(ASym, P.Name);
      end;
  finally
    Visited.Free;
  end;
end;

{ The texts of the nodes of the given types in the body of ASym; of an assignment, its target only. }
procedure TMemoChainJudge.CollectBodyNodes(const ASym: TSymbol; const ATypes: TArray<string>; AOut: TList<string>);
var
  Nodes: TList<TTSNode>;
begin
  if ASym.ImplStartLine <= 0 then Exit;
  var PF: TParsedFile:= TAstParseCache.Get(FStore.GetFilePath(ASym.FileId));
  if not Assigned(PF.Tree) then Exit;
  var Proc: TTSNode:= FindDefProcAt(PF.Tree.RootNode, ASym.ImplStartLine - 1);
  if Proc.IsNull then Exit;
  Nodes:= TList<TTSNode>.Create;
  try
    for var NodeType: string in ATypes do CollectNodesOfType(Proc.ChildByField('body'), NodeType, Nodes);
    for var N: TTSNode in Nodes do
    begin
      var Lhs: TTSNode:= N.ChildByField('lhs');
      AOut.Add(Trim(NodeText(if (N.NodeType = 'assignment') and not Lhs.IsNull then Lhs else N, PF.Src)));
    end;
  finally
    Nodes.Free;
  end;
end;

{ `P.F:= ..` or `P.Items[I]:= ..` in the body of ASym. }
function TMemoChainJudge.AssignsMemberOf(const ASym: TSymbol; const AParam: string): Boolean;
begin
  Result:= False;
  var Targets: TList<string>:= TList<string>.Create;
  try
    CollectBodyNodes(ASym, ['assignment'], Targets);
    for var Target: string in Targets do
      Result:= Result or (SameText(TargetRoot(Target), AParam) and not SameText(Target, AParam));
  finally
    Targets.Free;
  end;
end;

{ A container insert or removal on the parameter itself (`ASeen.Add(..)`). A body that reads a value back from it
  (`P.TryGetValue`, `P[K]`) uses it as a cache handed in, so its inserts do not count. }
function TMemoChainJudge.InsertsInto(const ASym: TSymbol; const AParam: string): Boolean;
begin
  Result:= False;
  var ReadsBack: Boolean:= False;
  var Texts: TList<string>:= TList<string>.Create;
  try
    CollectBodyNodes(ASym, ['exprDot', 'exprSubscript'], Texts);
    for var Text: string in Texts do
    begin
      ReadsBack:= ReadsBack or SameText(Text, AParam + '.TryGetValue') or StartsText(AParam + '[', Text);
      Result:= Result or (StartsText(AParam + '.', Text) and MatchText(Copy(Text, Length(AParam) + 2, MaxInt), CContainerStores));
    end;
  finally
    Texts.Free;
  end;
  Result:= Result and not ReadsBack;
end;
{ Does the callee that the witness AWitness of ASym names (`calls Note (writes its own fields; ..`) assign a field of its
  own that is no memo, itself or through the callee its own witness names? A container member (an insert into a field is
  as often a cache fill as not) and a loop enumeration show nothing. }
function TMemoChainJudge.CallsPlainFieldWriter(const ASym: TSymbol; const AWitness: string;
  AVisited: TDictionary<Int64, Boolean>): Boolean;
const
  CCalls       = 'calls ';
  CWritesOwn   = ' (writes its own fields';
  CWritesField = 'writes field ';
var
  CF: TSymbolFacts;
begin
  Result:= False;
  var Stop: Integer:= Pos(CWritesOwn, AWitness);
  if not StartsStr(CCalls, AWitness) or (Stop = 0) or not AVisited.TryAdd(ASym.Id, True) then Exit;
  var Callee: string:= Copy(AWitness, Length(CCalls) + 1, Stop - Length(CCalls) - 1);
  if MatchText(Callee, CContainerStores) or MatchText(Callee, CEnumeration) then Exit;
  for var E: TCallEdge in FStore.GetCallEdgesFromSymbol(ASym.Id) do
    if FFacts.TryGetValue(E.TargetSymbolId, CF) then
    begin
      var CSym: TSymbol:= FStore.GetSymbolById(E.TargetSymbolId);
      if SameText(CSym.Name, Callee) then
        Result:= Result or (StartsStr(CWritesField, CF.EffectWitness) and not WritesOnlyMemoField(CSym)) or
          CallsPlainFieldWriter(CSym, CF.EffectWitness, AVisited);
    end;
end;
function WritesOnlyOwnMemo(const AStore: ISymbolStore; AFacts: TDictionary<Int64, TSymbolFacts>;
  const ASym: TSymbol; const ALibraryStore: ISymbolStore): Boolean;
begin
  var Judge: TMemoChainJudge:= TMemoChainJudge.Create(AStore, AFacts, ALibraryStore);
  try
    Result:= Judge.WritesOnlyMemoField(ASym);
  finally
    Judge.Free;
  end;
end;

{ ACallee, called from the routine of ABody: its written parameters receive locals there, its other writes are memos. }
function TMemoChainJudge.CalleeWritesOnlyMemo(const ACallee: TSymbol; const ASum: TEffectSummary; ABody: TCacheFillBody;
  AVisited: TDictionary<Int64, Boolean>): Boolean;
begin
  for var PIdx: Integer in ASum.Params do
    if not (IsByValueScalarParam(ACallee.Signature, PIdx) or ABody.PassesLocal(ACallee.Name, PIdx)) then Exit(False);
  Result:= WritesOnlyMemo(ACallee, AVisited);
end;

{ Does the call AEdge write nothing but the fields of an object the caller holds in a local, or of the object a
  constructor called on its class makes? The effect summaries read such a call the same way (TranslateCallee). }
function TMemoChainJudge.StaysInLocalObject(const AEdge: TCallEdge; const ACallee: TSymbol; const ASum: TEffectSummary;
  ABody: TCacheFillBody): Boolean;
begin
  if (ASum.Flags * [efGlobal, efHeap] <> []) or (Length(ASum.Params) > 0) then Exit(False);
  if ABody.IsLocalObject(AEdge.ReceiverText) then Exit(True);
  if (ACallee.Kind <> skConstructor) or (AEdge.ReceiverTypeSymbolId = 0) then Exit(False);
  Result:= SameText(FStore.GetSymbolById(AEdge.ReceiverTypeSymbolId).Name, TargetRoot(AEdge.ReceiverText));
end;

{ Every unresolved call ASym makes ON its own or global state is a cache member (the inserts are judged by the body
  test), a loop enumeration, a regex match or proven free. FList.Clear or FStream.Write is none of these. }
function TMemoChainJudge.StateCallsAreFills(const ASym: TSymbol; ABody: TCacheFillBody): Boolean;
const
  CCalmMember: array[0..6] of string = ('Add', 'AddOrSetValue', 'TryAdd', 'TryGetValue', 'ContainsKey', 'GetEnumerator',
    'MoveNext');
  CStringHelper = 'TStringHelper';
begin
  Result:= False;
  for var R: TReference in CallsWithoutEdge(FStore, ASym.Id) do
  begin
    var Root: string:= TargetRoot(R.ReceiverText);
    if not ABody.IsState(Root) or MatchText(R.NameText, CCalmMember) or IsRegexMatchCall(R) or FLibraryAnswers.ShowsNoWrite(R) then Continue;
    { a call on a type name (a constructor, a class function) writes no field of ours }
    if SameText(R.ReceiverTypeText, CStringHelper) or SameText(TargetRoot(R.ReceiverTypeText), Root) then Continue;
    var BSum: TEffectSummary;
    if IsReadOnlyFactCall(R.NameText, R.ReceiverText) or (IsIntrinsicReceiver(R.ReceiverText) and
       (IsPurityAxiom(R.NameText) or (BuiltinSummary(R.NameText, BSum) and BSum.IsEffectFree))) then Continue;
    Exit;
  end;
  Result:= True;
end;

function TMemoChainJudge.BodyIsMemo(const ASym: TSymbol): Boolean;
var
  Nodes : TList<TTSNode>;
  Guards: TList<TTSNode>;
begin
  Result:= False;
  var PF: TParsedFile:= TAstParseCache.Get(FStore.GetFilePath(ASym.FileId));
  if PF.Tree = nil then Exit;
  { 2.4 RAWBYTESAV24: no defProc on the stored row (the file changed after indexing) = not proven a memo }
  var Proc: TTSNode:= FindDefProcAt(PF.Tree.RootNode, ASym.ImplStartLine - 1);
  if Proc.IsNull then Exit;
  var Body: TTSNode:= Proc.ChildByField('body');
  if Body.IsNull then Exit;
  Nodes := TList<TTSNode>.Create;
  Guards:= TList<TTSNode>.Create;
  try
    { early exits at the top of the body: `if C then Exit(V)` }
    CollectNodesOfType(Body, 'if', Nodes);
    for var G in Nodes do
    begin
      var ThenText: string:= LowerCase(Trim(NodeText(G.ChildByField('then'), PF.Src)));
      if AtBodyTop(G, Body) and ((ThenText = 'exit') or StartsStr('exit(', ThenText) or StartsStr('exit;', ThenText)) then
        Guards.Add(G);
    end;
    Nodes.Clear;
    CollectNodesOfType(Body, 'assignment', Nodes);
    for var A in Nodes do
    begin
      var Lhs: string:= Trim(NodeText(A.ChildByField('lhs'), PF.Src));
      var Root: string:= TargetRoot(Lhs);
      if SameText(Lhs, 'result') or SameText(Lhs, ASym.Name) then Continue;
      if (Root = '') or (Root = 'result') or NamesRoot(A.ChildByField('rhs'), PF.Src, Root) then Exit;
      var Guarded: Boolean:= False;
      for var G in Guards do
        if (G.EndByte <= A.StartByte) and (NamesRoot(G.ChildByField('condition'), PF.Src, Root) or
          NamesRoot(G.ChildByField('then'), PF.Src, Root)) then Guarded:= True;
      var P: TTSNode:= A.Parent;
      while (not Guarded) and (not P.IsNull) and not SameNode(P, Body) do
      begin
        Guarded:= MatchStr(P.NodeType, ['if', 'ifElse']) and NamesRoot(P.ChildByField('condition'), PF.Src, Root);
        P:= P.Parent;
      end;
      if not Guarded then Exit;
    end;
    Result:= True;
  finally
    Guards.Free;
    Nodes.Free;
  end;
end;

function TMemoChainJudge.CallsAreMemo(const ASym: TSymbol): Boolean;
begin
  Result:= False;
  for var E in FStore.GetCallEdgesFromSymbol(ASym.Id) do
    if not IsMemoChain(E.TargetSymbolId) then Exit;
  for var R in CallsWithoutEdge(FStore, ASym.Id) do
  begin
    if MakesPlainObject(R) or FLibraryAnswers.ShowsNoWrite(R) then Continue;
    var BSum: TEffectSummary;
    if (IsIntrinsicReceiver(R.ReceiverText) and IsPurityAxiom(R.NameText)) or IsReadOnlyFactCall(R.NameText, R.ReceiverText) then Continue;
    if not (IsIntrinsicReceiver(R.ReceiverText) and BuiltinSummary(R.NameText, BSum) and BSum.IsEffectFree) then Exit;
  end;
  Result:= True;
end;

{ 2.4 FPFIX24-6 P2: True when ASym's body assigns nothing but Result and its own name (a local, field or global
  assignment answers False). False too when the routine is not in the parse. }
function BodyAssignsOnlyResult(const AStore: ISymbolStore; const ASym: TSymbol): Boolean;
var
  Nodes: TList<TTSNode>;
begin
  Result:= False;
  var PF: TParsedFile:= TAstParseCache.Get(AStore.GetFilePath(ASym.FileId));
  if PF.Tree = nil then Exit;
  var Proc: TTSNode:= FindDefProcAt(PF.Tree.RootNode, ASym.ImplStartLine - 1);
  if Proc.IsNull then Exit;
  var Body: TTSNode:= Proc.ChildByField('body');
  if Body.IsNull then Exit;
  Nodes:= TList<TTSNode>.Create;
  try
    CollectNodesOfType(Body, 'assignment', Nodes);
    Result:= True;
    for var A in Nodes do
    begin
      var Lhs: string:= LowerCase(Trim(NodeText(A.ChildByField('lhs'), PF.Src)));
      if (Lhs <> 'result') and not SameText(Lhs, ASym.Name) then Result:= False;
    end;
  finally
    Nodes.Free;
  end;
end;

{ 2.4 FPFIX24-6 P2: True when every unresolved call of ASym is a purity axiom, a read-only fact call or an
  effect-free built-in (the CallsAreMemo test of TMemoChainJudge). }
function UnresolvedCallsAreFree(const AStore: ISymbolStore; const ASym: TSymbol; ALibrary: TLibraryAnswers): Boolean;
begin
  Result:= True;
  for var R in CallsWithoutEdge(AStore, ASym.Id) do
  begin
    if MakesPlainObject(R) or ALibrary.ShowsNoWrite(R) then Continue;
    var BSum: TEffectSummary;
    if (IsIntrinsicReceiver(R.ReceiverText) and IsPurityAxiom(R.NameText)) or IsReadOnlyFactCall(R.NameText, R.ReceiverText) then Continue;
    if not (IsIntrinsicReceiver(R.ReceiverText) and BuiltinSummary(R.NameText, BSum) and BSum.IsEffectFree) then Exit(False);
  end;
end;

{ 2.4 FPFIX24-6 P2: True when a getter's every effect comes through lazy-init callees -- it is proven effect-free, or
  it has no heap or parameter write, assigns nothing but Result, makes no unresolved call that is not a purity axiom
  or effect-free built-in, and every resolved callee is itself proven effect-free, a lazy-init routine
  (IsMemoRoutine: every write sits under an if that tests nil, Assigned or what the body assigns) or such a getter
  (to CMaxDepth levels), with at least one lazy-init callee. The lazy-init callee's own callees are not followed. A
  getter that assigns a second field or a global, or calls an effectful routine, answers False. }
function IsLazyChainGetter(const AStore: ISymbolStore; AFacts: TDictionary<Int64, TSymbolFacts>;
  const ASym: TSymbol; ADepth: Integer; ALibrary: TLibraryAnswers): Boolean;
const
  CMaxDepth = 3;
begin
  Result:= False;
  var SF: TSymbolFacts;
  if (ADepth > CMaxDepth) or not AFacts.TryGetValue(ASym.Id, SF) then Exit;
  if SF.EffectFree = CEffectFreeProven then Exit(True);
  var Sum: TEffectSummary:= TEffectSummary.Decode(SF.EffectSummary);
  if (efHeap in Sum.Flags) or (Length(Sum.Params) > 0) or (ASym.ImplStartLine <= 0) then Exit;
  if not (BodyAssignsOnlyResult(AStore, ASym) and UnresolvedCallsAreFree(AStore, ASym, ALibrary)) then Exit;
  var Lazy: Boolean:= False;
  var AllOk: Boolean:= True;
  for var E in AStore.GetCallEdgesFromSymbol(ASym.Id) do
  begin
    var CSym: TSymbol:= AStore.GetSymbolById(E.TargetSymbolId);
    var CF: TSymbolFacts;
    if (CSym.Id <> E.TargetSymbolId) or not AFacts.TryGetValue(CSym.Id, CF) then AllOk:= False
    else if CF.EffectFree <> CEffectFreeProven then
    begin
      var CPF: TParsedFile:= TAstParseCache.Get(AStore.GetFilePath(CSym.FileId));
      if ((CPF.Tree <> nil) and (CSym.ImplStartLine > 0) and IsMemoRoutine(CPF.Tree.RootNode, CPF.Src, CSym)) or
         IsLazyChainGetter(AStore, AFacts, CSym, ADepth + 1, ALibrary) then Lazy:= True
      else AllOk:= False;
    end;
  end;
  Result:= Lazy and AllOk;
end;

{ 2.8 PREC28-B: True when the state change belongs to the getter: its own body writes the field or the global, or it
  calls a method of the same object that does so, directly or through more methods of the same object (2.9 GUARDS28: Next reads
  through GetNext, which calls Advance, which calls Step: Inc(FPos)). Behind the first call every step has to happen each
  time (HappensAlways) and the write has to build on the old value, so that every read moves the object on: a handle made
  when it is missing and a status code kept for later are no news to the reader. An effect further down (StrToBoolDef fills a table
  of the RTL, a driver call keeps its status record) is nothing a reader of the property can notice; the 245 first
  findings on the platform library held 200 of these. The witness text of the purity stage says which it is:
  calls X (...; receiver Self) against writes .... }
function EffectIsNear(const AStore: ISymbolStore; AFacts: TDictionary<Int64, TSymbolFacts>; const AGetter: TSymbol): Boolean;
const
  BY_CALL = 'calls ';
  ON_SELF = 'receiver Self';

  { The body of ARoutine has a statement that fits APattern outside every branch, loop and handler. }
  function HappensAlways(const ARoutine: TSymbol; const APattern: string): Boolean;
  begin
    Result:= False;
    var Step: TRegEx:= TRegEx.Create(APattern, [roIgnoreCase]);
    var PF: TParsedFile:= TAstParseCache.Get(AStore.GetFilePath(ARoutine.FileId));
    if PF.Tree = nil then Exit;
    var Proc: TTSNode:= FindDefProcAt(PF.Tree.RootNode, ARoutine.ImplStartLine - 1);
    if Proc.IsNull then Exit;
    var Nodes: TList<TTSNode>:= TList<TTSNode>.Create;
    try
      for var Kind in ['assignment', 'exprCall', 'statement'] do CollectNodesOfType(Proc.ChildByField('body'), Kind, Nodes);
      for var N in Nodes do
      begin
        if not Step.IsMatch(NodeText(N, PF.Src)) then Continue;
        var Up: TTSNode:= N.Parent;
        while not Up.IsNull and (Up.NodeType <> 'defProc')
          and not MatchStr(Up.NodeType, ['if', 'ifElse', 'case', 'caseCase', 'while', 'for', 'foreach', 'exceptionHandler']) do Up:= Up.Parent;
        if not Up.IsNull and (Up.NodeType = 'defProc') then Exit(True);
      end;
    finally
      Nodes.Free;
    end;
  end;

  { ASeen: the methods on the way from the getter, so that a recursion ends }
  function Reaches(AId: Int64; const ASeen: TArray<Int64>): Boolean;
  begin
    var Facts: TSymbolFacts:= AFacts[AId];
    if not Facts.EffectWitness.StartsWith(BY_CALL) then
    begin
      { writes field FPos; writes GTick (non-local) }
      var Written: string:= TRegEx.Replace(Facts.EffectWitness, '^writes (field )?(\w+).*$', '$2');
      Exit((Length(ASeen) < 2) or HappensAlways(AStore.GetSymbolById(AId),
        Format('^(Self\.)?%0:s\b[^:;]*:=.*\b%0:s\b|^(Inc|Dec)\s*\(\s*(Self\.)?%0:s\b', [TRegEx.Escape(Written)])));
    end;
    Result:= False;
    if not Facts.EffectWitness.Contains(ON_SELF) or TArray.Contains<Int64>(ASeen, AId) then Exit;
    var Callee: string:= Facts.EffectWitness.Substring(Length(BY_CALL)).Split([' '])[0];
    if (ASeen <> nil) and not HappensAlways(AStore.GetSymbolById(AId), '\b' + TRegEx.Escape(Callee) + '\b') then Exit;
    for var Edge in AStore.GetCallEdgesFromSymbol(AId) do
    begin
      var Inner: TSymbolFacts;
      if AFacts.TryGetValue(Edge.TargetSymbolId, Inner) and SameText(AStore.GetSymbolById(Edge.TargetSymbolId).Name, Callee)
        and (Inner.EffectFree = CEffectFreeNotProven) and Reaches(Edge.TargetSymbolId, ASeen + [AId]) then Exit(True);
    end;
  end;

begin
  Result:= Reaches(AGetter.Id, nil);
end;

function CollectPropertyGetterWithEffect(const AStore: ISymbolStore;
  AOnlyFileId: Int64; const ALibraryStore: ISymbolStore): TArray<TLintFinding>;
var
  Findings: TList<TLintFinding>;
  Facts   : TDictionary<Int64, TSymbolFacts>;
  ByFile  : TObjectDictionary<Int64, TDictionary<string, TSymbol>>;
  Known   : TLibraryAnswers;
  Props   : TList<TTSNode>;
begin
  Findings:= TList<TLintFinding>.Create;
  Facts   := TDictionary<Int64, TSymbolFacts>.Create;
  ByFile  := TObjectDictionary<Int64, TDictionary<string, TSymbol>>.Create([doOwnsValues]);
  Known   := TLibraryAnswers.Create(ALibraryStore);
  Props   := TList<TTSNode>.Create;
  try
    for var F in PurityAllFacts(AStore) do Facts.AddOrSetValue(F.SymbolId, F);
    { Candidate getters: a proven s or g write, keyed per file by the
      lowercase `TClass.Getter` tail of their qualified name. }
    for var Sym in PurityRoutines(AStore) do
    begin
      if (AOnlyFileId <> 0) and (Sym.FileId <> AOnlyFileId) then Continue;
      var SF: TSymbolFacts;
      if not Facts.TryGetValue(Sym.Id, SF) or (SF.EffectFree <> CEffectFreeNotProven) then Continue;
      if TEffectSummary.Decode(SF.EffectSummary).Flags * [efGlobal, efSelfFields] = [] then Continue;
      var Parts: TArray<string>:= Sym.QualifiedName.Split(['.']);
      if Length(Parts) < 2 then Continue;
      var Map: TDictionary<string, TSymbol>;
      if not ByFile.TryGetValue(Sym.FileId, Map) then
      begin
        Map:= TDictionary<string, TSymbol>.Create;
        ByFile.Add(Sym.FileId, Map);
      end;
      Map.AddOrSetValue(LowerCase(Parts[High(Parts) - 1] + '.' + Parts[High(Parts)]), Sym);
    end;
    for var Pair in ByFile do
    begin
      TAstParseCache.ClearAbove;
      var Path: string:= AStore.GetFilePath(Pair.Key);
      if Path = '' then Continue;
      var PF: TParsedFile:= TAstParseCache.Get(Path);
      if PF.Tree = nil then Continue;
      Props.Clear;
      CollectNodesOfType(PF.Tree.RootNode, 'declProp', Props);
      for var P in Props do
      begin
        var G: TTSNode:= P.ChildByField('getter');
        if G.IsNull or (G.NodeType <> 'identifier') then Continue;
        var GName: string:= NodeText(G, PF.Src);
        var Cls  : string:= OwningTypeName(P, PF.Src);
        if Cls = '' then Continue;
        var Getter: TSymbol;
        if not Pair.Value.TryGetValue(LowerCase(Cls + '.' + GName), Getter) then Continue;
        if IsLazyInitGetter(PF.Tree.RootNode, PF.Src, Getter) then Continue;
        if IsLazyChainGetter(AStore, Facts, Getter, 0, Known) then Continue; { 2.4 FPFIX24-6 P2 }
        if not EffectIsNear(AStore, Facts, Getter) then Continue;
        var SF: TSymbolFacts:= Facts[Getter.Id];
        var PName: string:= NodeText(P.ChildByField('name'), PF.Src);
        var Fd: TLintFinding:= Default(TLintFinding);
        Fd.RuleId    := PROPERTY_GETTER_WITH_EFFECT_RULE;
        Fd.FilePath  := Path;
        Fd.FileId    := Pair.Key;
        Fd.StartLine := Integer(P.StartPoint.Row) + 1;
        Fd.EndLine   := Fd.StartLine;
        Fd.StartCol  := TAstParseCache.CharCol(Fd.FilePath, P.StartPoint); { 1.52 BK-COLS2: character column }
        Fd.EndCol    := Fd.StartCol + Length(PName);
        Fd.Severity  := CSeverityInfo;
        Fd.SymbolName:= PName;
        Fd.Message   := Format(
          'property %s.%s reads through %s, which changes state (effect_summary ''%s'': %s) ' +
          '-- reading a property should not have an effect',
          [Cls, PName, GName, SF.EffectSummary, SF.EffectWitness]);
        Findings.Add(Fd);
      end;
    end;
    Result:= Findings.ToArray;
  finally
    Known.Free;
    Props.Free;
    ByFile.Free;
    Facts.Free;
    Findings.Free;
  end;
end; // function

{ ---- effect-free-in-loop-invariant ------------------------------------------ }

type
  { What a bare name can be, from every symbol the project declares under it. }
  TLoopNameClass = (
    lncUnknown,   { no symbol: RTL, library, inherited -- could be anything }
    lncConstant,  { const, enum value, type or unit: cannot change }
    lncData,      { field, var, property: state a write can change }
    lncProven,    { every routine of the name is proven effect-free }
    lncOther);    { a routine not proven, or a mix }

  { What one loop can change. }
  TLoopChanges = record
    Written : TDictionary<string, Boolean>; { lowercase; caller owns }
    Frozen  : Boolean;                      { writes only locals, calls only proven routines }
    Rejected: Boolean;                      { with / asm: nothing is known }
  end;

  TLoopInvariantRun = class
  strict private const
    MOST_KEPT_ROWS = 100000; { a large library has millions of them }
  strict private
    FStore    : ISymbolStore;
    FFacts    : TDictionary<Int64, TSymbolFacts>;
    FNames    : TDictionary<string, TLoopNameClass>;   { of the file FFileId }
    FRows     : TDictionary<string, TArray<TSymbol>>;  { every symbol of a name; emptied at MOST_KEPT_ROWS }
    FKeptRows : Integer;
    FFileId   : Int64;
    FStateless: TDictionary<Int64, Boolean>;
    function ReadsNoState(const N: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>): Boolean;
    procedure WalkLoop(const N: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>; var AChanges: TLoopChanges);
    procedure WalkCall(const AIdent, ANode: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>; var AChanges: TLoopChanges);
  public
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    procedure LoadFacts;
    function SymbolFacts(AId: Int64; out AFacts: TSymbolFacts): Boolean;
    procedure EnterFile(AFileId: Int64);
    function ClassifyName(const ALowerName: string; ABare: Boolean = True): TLoopNameClass;
    class procedure CollectLocals(const AProc: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>); static;
    function AnalyzeLoop(const ALoop: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>; AWritten: TDictionary<string, Boolean>): TLoopChanges;
    function CalleeReadsNoState(const ASym: TSymbol): Boolean;
    function NameInvariant(const ALc: string; ABare: Boolean; ALocals: TDictionary<string, Boolean>; const AChanges: TLoopChanges): Boolean;
    function Invariant(const N, ACallee, ACall, AOwnDot: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>; const AChanges: TLoopChanges): Boolean;
  end;

{ Intrinsics and RTL routines that depend on their arguments alone and write no
  parameter. ClassifyName lets a project routine of the same name win. }
function IsStatelessRtl(const AName: string): Boolean;
const
  CStateless: array[0..31] of string = ('abs', 'assigned', 'ceil', 'charinset', 'chr', 'comparestr',
    'comparetext', 'copy', 'floor', 'high', 'inttostr', 'length', 'low', 'lowercase', 'max', 'min',
    'odd', 'ord', 'pos', 'pred', 'round', 'samestr', 'sametext', 'sizeof', 'sqr', 'succ', 'trim',
    'trimleft', 'trimright', 'trunc', 'uppercase', 'startstext');
begin
  Result:= MatchStr(AName, CStateless);
end;

function HasAddressOf(const N: TTSNode): Boolean;
begin
  Result:= False;
  if N.NodeType <> 'exprUnary' then Exit;
  for var I:= 0 to N.ChildCount - 1 do
    if N.Child(I).NodeType = 'kAt' then Exit(True);
end;

procedure MarkAll(const N: TTSNode; const ASrc: TBytes; AOut: TDictionary<string, Boolean>);
begin
  if N.IsNull then Exit;
  if N.NodeType = 'exprArgNamed' then  // the label of Foo(Name := Value) is not a store
  begin
    MarkAll(ArgValueNode(N), ASrc, AOut);
    Exit;
  end;
  if N.NodeType = 'identifier' then AOut.AddOrSetValue(LowerCase(NodeText(N, ASrc)), True);
  for var I:= 0 to N.NamedChildCount - 1 do MarkAll(N.NamedChild(I), ASrc, AOut);
end;

procedure RemoveAddressTaken(const N: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>);
begin
  if N.IsNull then Exit;
  if HasAddressOf(N) then
  begin
    var Taken: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      MarkAll(N, ASrc, Taken);
      for var K in Taken.Keys do ALocals.Remove(K);
    finally
      Taken.Free;
    end;
  end;
  for var I:= 0 to N.NamedChildCount - 1 do RemoveAddressTaken(N.NamedChild(I), ASrc, ALocals);
end;

{ A bare local, or a subscript of one: no dot, deref or call in the store. }
function LocalStore(const N: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>): Boolean;
begin
  var X: TTSNode:= Unparen(N);
  if X.IsNull then Exit(False);
  if X.NodeType = 'identifier' then Exit(ALocals.ContainsKey(LowerCase(NodeText(X, ASrc))));
  Result:= (X.NodeType = 'exprSubscript') and LocalStore(X.ChildByField('entity'), ASrc, ALocals);
end;

constructor TLoopInvariantRun.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore    := AStore;
  FFacts    := TDictionary<Int64, TSymbolFacts>.Create;
  FNames    := TDictionary<string, TLoopNameClass>.Create;
  FRows     := TDictionary<string, TArray<TSymbol>>.Create;
  FStateless:= TDictionary<Int64, Boolean>.Create;
end;

destructor TLoopInvariantRun.Destroy;
begin
  FStateless.Free;
  FNames.Free;
  FRows.Free;
  FFacts.Free;
  inherited Destroy;
end;

procedure TLoopInvariantRun.LoadFacts;
begin
  for var F in PurityAllFacts(FStore) do FFacts.AddOrSetValue(F.SymbolId, F);
end;

function TLoopInvariantRun.SymbolFacts(AId: Int64; out AFacts: TSymbolFacts): Boolean;
begin
  Result:= FFacts.TryGetValue(AId, AFacts);
end;

{ The names that follow stand in this file: what it cannot see does not count. }
procedure TLoopInvariantRun.EnterFile(AFileId: Int64);
begin
  if AFileId = FFileId then Exit;
  FFileId:= AFileId;
  FNames.Clear;
end;

{ ABare: no object stands before the name, so a member counts only for its class and the heirs. }
function TLoopInvariantRun.ClassifyName(const ALowerName: string; ABare: Boolean): TLoopNameClass;
begin
  var Key: string:= if ABare then ALowerName else '.' + ALowerName;
  if FNames.TryGetValue(Key, Result) then Exit;
  Result:= lncUnknown;
  var Rows: TArray<TSymbol>;
  if not FRows.TryGetValue(ALowerName, Rows) then
  begin
    Rows:= FStore.FindSymbolsByExactName(ALowerName);
    Inc(FKeptRows, Length(Rows));
    if FKeptRows > MOST_KEPT_ROWS then
    begin
      FRows.Clear;
      FKeptRows:= Length(Rows);
    end;
    FRows.Add(ALowerName, Rows);
  end;
  for var S in (if ABare then BareInReach(FStore, FFileId, Rows) else InReach(FStore, FFileId, Rows)) do
    begin
      if IsInlineConst(S) then Continue; { 1.71: a local whose value can change per iteration }
      var One: TLoopNameClass;
      case S.Kind of
        skUnit, skClass, skInterface, skRecord, skEnum, skEnumValue, skConstDecl, skTypeAlias: One:= lncConstant;
        skField, skVarDecl, skProperty, skComponent: One:= lncData;
        skFunction, skMethod:
          begin
            var F: TSymbolFacts;
            One:= if FFacts.TryGetValue(S.Id, F) and (F.EffectFree = CEffectFreeProven) then lncProven else lncOther;
          end;
        skProcedure, skConstructor, skDestructor: One:= lncOther;
      else
        Continue; { a local or parameter of some other routine says nothing here }
      end;
      if Result = lncUnknown then Result:= One
      else if Result <> One then
        { Constant beside data is data; a routine beside anything else is not proven. }
        Result:= if (Result in [lncConstant, lncData]) and (One in [lncConstant, lncData]) then lncData else lncOther;
    end;
  { A field called Pos does not stop Pos(..) being the RTL's; a routine called Pos does. }
  if (Result in [lncUnknown, lncData, lncConstant]) and IsStatelessRtl(ALowerName) then Result:= lncProven;
  FNames.Add(Key, Result);
end;

{ True when no object stands before the identifier. }
function IsBareName(const AIdent: TTSNode): Boolean;
begin
  Result:= AIdent.IsNull or AIdent.Parent.IsNull or (AIdent.Parent.NodeType <> 'exprDot') or SameNode(AIdent.Parent.ChildByField('lhs'), AIdent);
end;

{ Fills ALocals with the routine's by-value parameters, its variables, Result and
  Self. A name a nested routine or closure mentions is left out, because a call
  in the loop can write it there, and so is a var / out parameter: it may alias
  state. }
class procedure TLoopInvariantRun.CollectLocals(const AProc: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>);
var
  Nested: TDictionary<string, Boolean>;

  procedure Walk(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    var T: string:= N.NodeType;
    if (T = 'lambda') or ((T = 'defProc') and not SameNode(N, AProc)) then
    begin
      MarkAll(N, ASrc, Nested);
      Exit;
    end;
    if (T = 'declArg') or (T = 'declVar') then
    begin
      var ByRef: Boolean:= False;
      for var I:= 0 to N.ChildCount - 1 do
        if (N.Child(I).NodeType = 'kVar') or (N.Child(I).NodeType = 'kOut') then ByRef:= True;
      var Ty: TTSNode:= N.ChildByField('type');
      if (not ByRef) and (not Ty.IsNull) then
        for var I:= 0 to N.NamedChildCount - 1 do
        begin
          var Ch: TTSNode:= N.NamedChild(I);
          if (Ch.NodeType = 'identifier') and (Ch.StartByte < Ty.StartByte) then
            ALocals.AddOrSetValue(LowerCase(NodeText(Ch, ASrc)), True);
        end;
      Exit;
    end;
    if (T = 'varDef') or (T = 'varAssignDef') then
      for var I:= 0 to N.NamedChildCount - 1 do
        if N.NamedChild(I).NodeType = 'identifier' then
        begin
          ALocals.AddOrSetValue(LowerCase(NodeText(N.NamedChild(I), ASrc)), True);
          Break;
        end;
    for var I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  Nested:= TDictionary<string, Boolean>.Create;
  try
    Walk(AProc);
    for var K in Nested.Keys do ALocals.Remove(K);
  finally
    Nested.Free;
  end;
  ALocals.AddOrSetValue('result', True);
  ALocals.AddOrSetValue('self', True);
  RemoveAddressTaken(AProc, ASrc, ALocals);
end;

{ One call in the loop, with or without an argument list. }
procedure TLoopInvariantRun.WalkCall(const AIdent, ANode: TTSNode; const ASrc: TBytes;
  ALocals: TDictionary<string, Boolean>; var AChanges: TLoopChanges);
const
  CStepRoutines: array[0..3] of string = ('dec', 'exclude', 'inc', 'include');
  CFlow        : array[0..2] of string = ('break', 'continue', 'exit');
begin
  var Name: string:= if AIdent.IsNull then '' else LowerCase(NodeText(AIdent, ASrc));
  var Args: TTSNode:= if ANode.NodeType = 'exprCall' then ANode.ChildByField('args') else Default(TTSNode);
  if MatchStr(Name, CFlow) and (ANode.NodeType <> 'exprDot') then
  begin
    WalkLoop(Args, ASrc, ALocals, AChanges);
    Exit;
  end;
  if MatchStr(Name, CStepRoutines) and (not Args.IsNull) and (Args.NamedChildCount > 0) then
  begin
    MarkAll(Args, ASrc, AChanges.Written);
    if not LocalStore(Args.NamedChild(0), ASrc, ALocals) then AChanges.Frozen:= False;
    WalkLoop(Args, ASrc, ALocals, AChanges);
    Exit;
  end;
  var Proven: Boolean:= (Name <> '') and (not ALocals.ContainsKey(Name)) and
    (ClassifyName(Name, IsBareName(AIdent)) in [lncProven, lncConstant]);
  if not Proven then
  begin
    AChanges.Frozen:= False;
    { Maybe a var parameter, maybe a record method: its receiver and arguments may change. }
    MarkAll(ANode, ASrc, AChanges.Written);
  end;
  { The name itself was judged here; only what surrounds it is left to walk. }
  var Ent: TTSNode:= if ANode.NodeType = 'exprCall' then ANode.ChildByField('entity') else ANode;
  if Ent.NodeType = 'exprDot' then WalkLoop(Ent.ChildByField('lhs'), ASrc, ALocals, AChanges);
  WalkLoop(Args, ASrc, ALocals, AChanges);
end;

procedure TLoopInvariantRun.WalkLoop(const N: TTSNode; const ASrc: TBytes;
  ALocals: TDictionary<string, Boolean>; var AChanges: TLoopChanges);
begin
  if N.IsNull or AChanges.Rejected then Exit;
  var T: string:= N.NodeType;
  if (T = 'with') or (T = 'asm') then AChanges.Rejected:= True
  else if T = 'exprArgNamed' then WalkLoop(ArgValueNode(N), ASrc, ALocals, AChanges)  // the label is not a name
  else if T = 'assignment' then
  begin
    var Lhs: TTSNode:= N.ChildByField('lhs');
    MarkAll(Lhs, ASrc, AChanges.Written);
    if not LocalStore(Lhs, ASrc, ALocals) then AChanges.Frozen:= False;
    if Unparen(Lhs).NodeType = 'exprSubscript' then
      WalkLoop(Unparen(Lhs).ChildByField('args'), ASrc, ALocals, AChanges);
    WalkLoop(N.ChildByField('rhs'), ASrc, ALocals, AChanges);
  end
  else if T = 'exprCall' then WalkCall(CalleeIdentOf(N), N, ASrc, ALocals, AChanges)
  else if (T = 'statement') and (N.NamedChildCount = 1) and
          MatchStr(N.NamedChild(0).NodeType, ['identifier', 'exprDot']) then
    { A statement that is only a name is a parenless call. }
    WalkCall(CalleeIdentOf(N.NamedChild(0)), N.NamedChild(0), ASrc, ALocals, AChanges)
  else if (T = 'exprDot') and SameText(NodeText(N.ChildByField('rhs'), ASrc), 'Count') then
    { List.Count is a read in every library this code sees; only what it is read from is left. }
    WalkLoop(N.ChildByField('lhs'), ASrc, ALocals, AChanges)
  else if T = 'identifier' then
  begin
    var Lc: string:= LowerCase(NodeText(N, ASrc));
    { A name that may be a parenless call the index did not bind stops the proof. }
    if (not ALocals.ContainsKey(Lc)) and (ClassifyName(Lc, IsBareName(N)) not in [lncConstant, lncData, lncProven]) then
      AChanges.Frozen:= False;
  end
  else
  begin
    if HasAddressOf(N) then
    begin
      AChanges.Frozen:= False;
      MarkAll(N, ASrc, AChanges.Written);
    end;
    if (T = 'foreach') or (T = 'varDef') or (T = 'varAssignDef') then
      for var I:= 0 to N.NamedChildCount - 1 do
        if N.NamedChild(I).NodeType = 'identifier' then
        begin
          var Lc: string:= LowerCase(NodeText(N.NamedChild(I), ASrc));
          AChanges.Written.AddOrSetValue(Lc, True);
          if not ALocals.ContainsKey(Lc) then AChanges.Frozen:= False;
        end;
    if T = 'for' then
    begin
      var LoopVar: TTSNode:= N.ChildByField('start').ChildByField('lhs');
      MarkAll(LoopVar, ASrc, AChanges.Written);
      if not LocalStore(LoopVar, ASrc, ALocals) then AChanges.Frozen:= False;
    end;
    for var I:= 0 to N.NamedChildCount - 1 do
      WalkLoop(N.NamedChild(I), ASrc, ALocals, AChanges);
  end;
end;
function TLoopInvariantRun.AnalyzeLoop(const ALoop: TTSNode; const ASrc: TBytes;
  ALocals: TDictionary<string, Boolean>; AWritten: TDictionary<string, Boolean>): TLoopChanges;
begin
  Result:= Default(TLoopChanges);
  Result.Written:= AWritten;
  Result.Frozen := True;
  WalkLoop(ALoop, ASrc, ALocals, Result);
end;

{ True when no name under N is anything but a by-value local, a constant or a
  stateless intrinsic, and nothing reaches through a dot, subscript or deref. }
function TLoopInvariantRun.ReadsNoState(const N: TTSNode; const ASrc: TBytes; ALocals: TDictionary<string, Boolean>): Boolean;  // dl:ok too-many-exit-points@9ef8 -- REVIEWED 2026-11-21 SLZ-S05: 6 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
begin
  Result:= True;
  if N.IsNull then Exit;
  var T: string:= N.NodeType;
  if T = 'exprArgNamed' then Exit(ReadsNoState(ArgValueNode(N), ASrc, ALocals));  // the label is not a read
  if (T = 'exprDot') or (T = 'exprSubscript') or (T = 'with') or (T = 'asm') or HasAddressOf(N) then Exit(False);
  if (T = 'exprUnary') and not MatchStr(OperatorOf(N), ['kNot', 'kSub', 'kAdd']) then Exit(False);
  if T = 'identifier' then
  begin
    var Lc: string:= LowerCase(NodeText(N, ASrc));
    Exit(ALocals.ContainsKey(Lc) or IsStatelessRtl(Lc) or (ClassifyName(Lc) = lncConstant));
  end;
  for var I:= 0 to N.NamedChildCount - 1 do
    if not ReadsNoState(N.NamedChild(I), ASrc, ALocals) then Exit(False);
end;

function TLoopInvariantRun.CalleeReadsNoState(const ASym: TSymbol): Boolean;
var
  Locals: TDictionary<string, Boolean>;
begin
  if FStateless.TryGetValue(ASym.Id, Result) then Exit;
  Result:= False;
  var PF: TParsedFile:= TAstParseCache.Get(FStore.GetFilePath(ASym.FileId));
  if (PF.Tree <> nil) and (ASym.ImplStartLine > 0) then
  begin
    var Proc: TTSNode:= FindDefProcAt(PF.Tree.RootNode, ASym.ImplStartLine - 1);
    Locals:= TDictionary<string, Boolean>.Create;
    try
      if not Proc.IsNull then
      begin
        CollectLocals(Proc, PF.Src, Locals);
        Locals.AddOrSetValue(LowerCase(ASym.Name), True);
        Locals.Remove('self');
        { the names of the callee stand in its own file }
        var CallerFile: Int64:= FFileId;
        EnterFile(ASym.FileId);
        Result:= ReadsNoState(Proc.ChildByField('body'), PF.Src, Locals);
        EnterFile(CallerFile);
      end;
    finally
      Locals.Free;
    end;
  end;
  FStateless.Add(ASym.Id, Result);
end;

{ A name under the call: not changed by the loop, and a local or a constant --
  or, in a frozen loop, anything the proof already vouched for. }
function TLoopInvariantRun.NameInvariant(const ALc: string; ABare: Boolean; ALocals: TDictionary<string, Boolean>;
  const AChanges: TLoopChanges): Boolean;
begin
  if AChanges.Written.ContainsKey(ALc) then Exit(False);
  if ALocals.ContainsKey(ALc) then Exit(True);
  var Cl: TLoopNameClass:= ClassifyName(ALc, ABare);
  Result:= (Cl = lncConstant) or (AChanges.Frozen and (Cl in [lncData, lncProven]));
end;

{ True for the expression shapes that read nothing but their own operands. }
function ReadsOperandsOnly(const N: TTSNode): Boolean;
begin
  var T: string:= N.NodeType;
  if T = 'exprUnary' then Exit(MatchStr(OperatorOf(N), ['kNot', 'kSub', 'kAdd']));
  Result:= (N.NamedChildCount = 0) or MatchStr(T, ['exprBinary', 'exprParens', 'exprArgs']);
end;

{ True when the subtree of the call (arguments and receiver) cannot answer
  differently on a later iteration. ACallee is the callee's own identifier;
  ACall / AOwnDot are the call's own nodes, which any proof may pass through. }
function TLoopInvariantRun.Invariant(const N, ACallee, ACall, AOwnDot: TTSNode; const ASrc: TBytes;
  ALocals: TDictionary<string, Boolean>; const AChanges: TLoopChanges): Boolean;
begin
  if N.IsNull or SameNode(N, ACallee) then Exit(True);
  if N.NodeType = 'exprArgNamed' then Exit(Invariant(ArgValueNode(N), ACallee, ACall, AOwnDot, ASrc, ALocals, AChanges));  // the label is not a read
  if HasAddressOf(N) then Exit(False);
  if N.NodeType = 'identifier' then Exit(NameInvariant(LowerCase(NodeText(N, ASrc)), IsBareName(N), ALocals, AChanges));
  Result:= AChanges.Frozen or SameNode(N, ACall) or SameNode(N, AOwnDot) or ReadsOperandsOnly(N);
  for var I:= 0 to N.NamedChildCount - 1 do
    if Result then Result:= Invariant(N.NamedChild(I), ACallee, ACall, AOwnDot, ASrc, ALocals, AChanges);
end;

{ 2.11: a call that only some iterations run: C is a branch of the `if` / `case` / except part P, not its condition. Called
  once before the loop it would often run for nothing. }
function InSomeIterations(const P, C: TTSNode): Boolean;
begin
  var T: string:= P.NodeType;
  if MatchStr(T, ['if', 'ifElse', 'exprIf']) then Exit(not SameNode(P.ChildByField('condition'), C));
  if T = 'case' then
  begin
    var Before: TTSNode:= C.PrevNamedSibling; { nothing or the word case stands before the selector }
    Exit(not (Before.IsNull or (Before.NodeType = 'kCase')));
  end;
  Result:= MatchStr(T, ['caseCase', 'exceptionHandler', 'exceptionElse']);
end;

{ The nearest loop whose every iteration runs N; null when there is none or a
  `with` sits anywhere around it (it may rebind any name). }
function EnclosingIteratedLoop(const N: TTSNode; out AProc: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  AProc := Default(TTSNode);
  var C: TTSNode:= N;
  var P: TTSNode:= N.Parent;
  while not P.IsNull do
  begin
    var T: string:= P.NodeType;
    if T = 'with' then Exit(Default(TTSNode));
    if T = 'lambda' then Exit(Default(TTSNode));
    if T = 'defProc' then
    begin
      AProc:= P;
      Exit;
    end;
    if Result.IsNull then
    begin
      if InSomeIterations(P, C) then Exit(Default(TTSNode));
      if (T = 'while') or (T = 'repeat') then Result:= P
      else if ((T = 'for') or (T = 'foreach')) and SameNode(P.ChildByField('body'), C) then Result:= P;
    end;
    C:= P;
    P:= C.Parent;
  end;
  Result:= Default(TTSNode);
end;

{ The whole call an identifier names: `F`, `X.F`, `F(..)`, `X.F(..)`. AOwnDot is
  the dot of `X.F`, null without a receiver. }
function CallNodeOf(const AIdent: TTSNode; out AOwnDot: TTSNode): TTSNode;
begin
  AOwnDot:= AIdent.Parent;
  if AOwnDot.IsNull or (AOwnDot.NodeType <> 'exprDot') or not SameNode(AOwnDot.ChildByField('rhs'), AIdent) then
    AOwnDot:= Default(TTSNode);
  var Inner: TTSNode:= if AOwnDot.IsNull then AIdent else AOwnDot;
  Result:= Inner.Parent;
  if Result.IsNull or (Result.NodeType <> 'exprCall') or not SameNode(Result.ChildByField('entity'), Inner) then
    Result:= Inner;
end;

{ `Result:= FField` and the like: the hoist would save nothing. }
function IsOneLineAccessor(const ARoot: TTSNode; const ASym: TSymbol): Boolean;
var
  Nodes: TList<TTSNode>;
begin
  Result:= False;
  if ASym.ImplStartLine <= 0 then Exit;
  var Proc: TTSNode:= FindDefProcAt(ARoot, ASym.ImplStartLine - 1);
  if Proc.IsNull then Exit;
  Nodes:= TList<TTSNode>.Create;
  try
    CollectNodesOfType(Proc.ChildByField('body'), 'assignment', Nodes);
    if Nodes.Count <> 1 then Exit;
    Result:= MatchStr(Unparen(Nodes[0].ChildByField('rhs')).NodeType, ['identifier', 'exprDot']);
  finally
    Nodes.Free;
  end;
end;

function CollectEffectFreeInLoopInvariant(const AStore: ISymbolStore;
  AOnlyFileId: Int64): TArray<TLintFinding>;
var
  Run     : TLoopInvariantRun;
  Findings: TList<TLintFinding>;
  FileIdOf: TDictionary<string, Int64>;
  Seen    : TDictionary<string, Boolean>;
  Idents  : TList<TTSNode>;
  Locals  : TDictionary<string, Boolean>;
  Written : TDictionary<string, Boolean>;
begin
  Run     := TLoopInvariantRun.Create(AStore);
  Findings:= TList<TLintFinding>.Create;
  FileIdOf:= TDictionary<string, Int64>.Create(TIStringComparer.Ordinal);
  Seen    := TDictionary<string, Boolean>.Create;
  Idents  := TList<TTSNode>.Create;
  Locals  := TDictionary<string, Boolean>.Create;
  Written := TDictionary<string, Boolean>.Create;
  try
    for var Fi in AStore.GetAllFileIds do
      FileIdOf.AddOrSetValue(AStore.GetFilePath(Fi), Fi);
    Run.LoadFacts;
    for var Sym in PurityRoutines(AStore) do
    begin
      TAstParseCache.ClearAbove;
      var SF: TSymbolFacts;
      if (not Run.SymbolFacts(Sym.Id, SF)) or (SF.EffectFree <> CEffectFreeProven) then Continue;
      if not ((Sym.Kind = skFunction) or ((Sym.Kind = skMethod) and SignatureReturnsValue(Sym.Signature))) then Continue;
      { 2.8: a nested function reads the variables of its host, which the facts do not list }
      if (Sym.ParentId > 0) and
        (AStore.GetSymbolById(Sym.ParentId).Kind in [skMethod, skProcedure, skFunction, skConstructor, skDestructor]) then Continue;
      var Accessor: Integer:= -1; { unknown until a call site makes it worth a parse }
      for var C in ResolvedCallsOnly(AStore.FindResolvedCallers(Sym.Id)) do
      begin
        var FileId: Int64;
        if not AcceptCallSite(C, Sym.Id, AOnlyFileId, FileIdOf, Seen, FileId) then Continue;
        Run.EnterFile(FileId);
        if Run.ClassifyName(LowerCase(Sym.Name), Sym.Kind = skFunction) <> lncProven then Continue;
        var PF: TParsedFile:= TAstParseCache.Get(C.FullPath);
        if PF.Tree = nil then Continue;
        Idents.Clear;
        CollectIdentsOnRow(PF.Tree.RootNode, C.CallSiteLine - 1, Sym.Name, PF.Src, Idents);
        for var Id in Idents do
        begin
          var Proc: TTSNode;
          var Loop: TTSNode:= EnclosingIteratedLoop(Id, Proc);
          if Loop.IsNull or Proc.IsNull then Continue;
          if Accessor < 0 then
          begin
            var Own: TParsedFile:= TAstParseCache.Get(AStore.GetFilePath(Sym.FileId));
            Accessor:= Ord((Own.Tree <> nil) and IsOneLineAccessor(Own.Tree.RootNode, Sym));
          end;
          if Accessor = 1 then Break;
          Locals.Clear;
          Run.CollectLocals(Proc, PF.Src, Locals);
          Written.Clear;
          var Changes: TLoopChanges:= Run.AnalyzeLoop(Loop, PF.Src, Locals, Written);
          if Changes.Rejected then Continue;
          if not (Changes.Frozen or Run.CalleeReadsNoState(Sym)) then Continue;
          var OwnDot: TTSNode;
          var Call: TTSNode:= CallNodeOf(Id, OwnDot);
          if not Run.Invariant(Call, Id, Call, OwnDot, PF.Src, Locals, Changes) then Continue;
          { 2.12: a local variable by the name of the function: Wide:= Items[I].Wide }
          if OwnDot.IsNull and Locals.ContainsKey(LowerCase(Sym.Name)) then Continue;
          var Fd: TLintFinding:= Default(TLintFinding);
          Fd.RuleId    := EFFECT_FREE_IN_LOOP_INVARIANT_RULE;
          Fd.FilePath  := C.FullPath;
          Fd.FileId    := FileId;
          Fd.StartLine := C.CallSiteLine;
          Fd.EndLine   := C.CallSiteLine;
          Fd.StartCol  := TAstParseCache.CharCol(Fd.FilePath, Id.StartPoint); { 1.52 BK-COLS2: character column }
          Fd.EndCol    := Fd.StartCol + Length(Sym.Name);
          Fd.Severity  := CSeverityInfo;
          Fd.SymbolName:= Sym.Name;
          Fd.Message   := Format(
            '%s is effect-free and answers the same on every iteration of the loop at line %d ' +
            '(%s) -- call it once before the loop',
            [Sym.QualifiedName, Integer(Loop.StartPoint.Row) + 1,
             if Changes.Frozen then 'the loop writes only local variables' else 'it reads no state']);
          Findings.Add(Fd);
          Break;
        end;
      end;
    end;
    Result:= Findings.ToArray;
  finally
    Written.Free;
    Locals.Free;
    Idents.Free;
    Seen.Free;
    FileIdOf.Free;
    Findings.Free;
    Run.Free;
  end;
end; // function

{ ---- ui-access-in-thread-transitive ---------------------------------------- }

const
  CMarshalNames: array[0..2] of string = ('Synchronize', 'Queue', 'ForceQueue');

{ True when the identifier lies inside the ARGUMENTS of a Synchronize / Queue /
  ForceQueue call (bare or dotted) within its routine. }
function InsideMarshalCall(const AIdent: TTSNode; const ASrc: TBytes): Boolean;
begin
  var Prev: TTSNode:= AIdent;
  var P   : TTSNode:= AIdent.Parent;
  while (not P.IsNull) and (P.NodeType <> 'defProc') do
  begin
    if (P.NodeType = 'exprCall') and SameNode(P.ChildByField('args'), Prev) and
       MatchText(NodeText(CalleeIdentOf(P), ASrc), CMarshalNames) then
      Exit(True);
    Prev:= P;
    P   := P.Parent;
  end;
  Result:= False;
end;

{ True when every occurrence of ACallee on the call line is marshalled -- or
  when the line no longer names it (a stale index: say nothing). }
function EdgeMarshalled(const APath: string; ALine: Integer; const ACallee: string): Boolean;
var
  Idents: TList<TTSNode>;
begin
  { A missing or unreadable file (Tree = nil) counts as marshalled: absence over a wrong finding. }
  var PF: TParsedFile:= TAstParseCache.Get(APath);
  if PF.Tree = nil then Exit(True);
  Idents:= TList<TTSNode>.Create;
  try
    CollectIdentsOnRow(PF.Tree.RootNode, ALine - 1, ACallee, PF.Src, Idents);
    if Idents.Count = 0 then Exit(True);
    for var Id in Idents do
      if not InsideMarshalCall(Id, PF.Src) then Exit(False);
    Result:= True;
  finally
    Idents.Free;
  end;
end;

{ True when the routine's own body text mentions a marshalling or main-thread
  check -- it is taken to protect its own UI access. }
function MarshalsItself(const AStore: ISymbolStore; const ASym: TSymbol;
  ALineCache: TDictionary<string, TArray<string>>): Boolean;
const
  CMarkers: array[0..3] of string = ('SYNCHRONIZE', 'QUEUE', 'MAINTHREADID', 'CURRENTTHREAD');
begin
  var L: TArray<string>:= LinesOf(AStore.GetFilePath(ASym.FileId), ALineCache);
  { Unreadable source counts as marshalling: absence over a wrong finding. }
  if (L = nil) or (ASym.ImplStartLine <= 0) or (ASym.ImplEndLine > Length(L)) then Exit(True);
  for var I:= ASym.ImplStartLine to ASym.ImplEndLine do
  begin
    var U: string:= UpperCase(L[I - 1]);
    for var M in CMarkers do
      if ContainsStr(U, M) then Exit(True);
  end;
  Result:= False;
end;

{ 2.9 W52: all the routine asks of the application is Terminated, the name of the exe or how many services it holds: values that
  a worker may read. AAffinity lists what the index found the routine to touch. }
function OnlyReadsApplication(const AStore: ISymbolStore; const ASym: TSymbol; const AAffinity: string;
  ALineCache: TDictionary<string, TArray<string>>): Boolean;
begin
  if not SameText(Trim(AAffinity), 'Application') then Exit(False);
  var L: TArray<string>:= LinesOf(AStore.GetFilePath(ASym.FileId), ALineCache);
  if (L = nil) or (ASym.ImplStartLine <= 0) or (ASym.ImplEndLine > Length(L)) then Exit(False);
  var Body: string:= string.Join(#10, Copy(L, ASym.ImplStartLine - 1, ASym.ImplEndLine - ASym.ImplStartLine + 1));
  Body:= TRegEx.Replace(Body, '\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\n]*|''[^''\n]*''', ' ');
  Result:= TRegEx.IsMatch(Body, '\bApplication\b', [roIgnoreCase])
    and not TRegEx.IsMatch(Body, '\bApplication\b(?!\s*\.\s*(?:Terminated|ExeName|ServiceCount)\b)', [roIgnoreCase]);
end;

function ShortName(const AQName: string): string;
begin
  var Parts: TArray<string>:= AQName.Split(['.']);
  Result:= if Length(Parts) >= 2 then Parts[High(Parts) - 1] + '.' + Parts[High(Parts)] else AQName;
end;

function CollectUiAccessInThreadTransitive(const AStore: ISymbolStore;
  AOnlyFileId: Int64): TArray<TLintFinding>;
type
  TStep = record
    SymId: Int64;
    Name : string;
    Path : string;
  end;
var
  Findings : TList<TLintFinding>;
  Threads  : TDictionary<string, Boolean>;
  FileIdOf : TDictionary<string, Int64>;
  Emitted  : TDictionary<string, Boolean>;
  LineCache: TDictionary<string, TArray<string>>;
  Callers  : TDictionary<Int64, TArray<TResolvedCaller>>;
  Syms     : TDictionary<Int64, TSymbol>;
  Visited  : TDictionary<Int64, Boolean>;
  Frontier : TList<TStep>;
  Next     : TList<TStep>;

  function CallersOf(AId: Int64): TArray<TResolvedCaller>;
  begin
    if not Callers.TryGetValue(AId, Result) then
    begin
      Result:= ResolvedCallsOnly(AStore.FindResolvedCallers(AId));
      Callers.Add(AId, Result);
    end;
  end;

  function SymOf(AId: Int64): TSymbol;
  begin
    if not Syms.TryGetValue(AId, Result) then
    begin
      Result:= AStore.GetSymbolById(AId);
      Syms.Add(AId, Result);
    end;
  end;

  function IsThreadExecute(const S: TSymbol): Boolean;
  begin
    if not SameText(S.Name, 'Execute') then Exit(False);
    var Parts: TArray<string>:= S.QualifiedName.Split(['.']);
    Result:= (Length(Parts) >= 2) and Threads.ContainsKey(LowerCase(Parts[High(Parts) - 1]));
  end;

begin
  Findings := TList<TLintFinding>.Create;
  Threads  := TDictionary<string, Boolean>.Create;
  FileIdOf := TDictionary<string, Int64>.Create(TIStringComparer.Ordinal);
  Emitted  := TDictionary<string, Boolean>.Create;
  LineCache:= TDictionary<string, TArray<string>>.Create;
  Callers  := TDictionary<Int64, TArray<TResolvedCaller>>.Create;
  Syms     := TDictionary<Int64, TSymbol>.Create;
  Visited  := TDictionary<Int64, Boolean>.Create;
  Frontier := TList<TStep>.Create;
  Next     := TList<TStep>.Create;
  try
    for var D in AStore.FindDescendantNames('TThread') do Threads.AddOrSetValue(LowerCase(D), True);
    if Threads.Count = 0 then Exit(nil);
    for var Fi in AStore.GetAllFileIds do
      FileIdOf.AddOrSetValue(AStore.GetFilePath(Fi), Fi);
    for var SF in PurityAllFacts(AStore) do
    begin
      if SF.UiAffinity = '' then Continue;
      TAstParseCache.ClearAbove;
      var U: TSymbol:= SymOf(SF.SymbolId);
      if (U.Id = 0) or MarshalsItself(AStore, U, LineCache) or OnlyReadsApplication(AStore, U, SF.UiAffinity, LineCache) then Continue;
      Visited.Clear;
      Visited.Add(U.Id, True);
      Frontier.Clear;
      var First: TStep;
      First.SymId:= U.Id;
      First.Name := U.Name;
      First.Path := ShortName(U.QualifiedName);
      Frontier.Add(First);
      for var Hop:= 1 to CMaxHops do
      begin
        Next.Clear;
        for var St in Frontier do
          for var C in CallersOf(St.SymId) do
          begin
            if (C.Mode <> '') or (C.Confidence <> CConfidenceCertain) then Continue;
            if (C.FullPath = '') or (C.CallSiteLine <= 0) or (C.EnclosingSymbolId = 0) then Continue;
            if Visited.ContainsKey(C.EnclosingSymbolId) then Continue;
            if EdgeMarshalled(C.FullPath, C.CallSiteLine, St.Name) then Continue;
            var Caller: TSymbol:= SymOf(C.EnclosingSymbolId);
            { A thread body is a terminal: never marked visited, so EACH of its
              call sites that reaches U is reported (Emitted dedupes a line). }
            if IsThreadExecute(Caller) then
            begin
              var FileId: Int64;
              if not FileIdOf.TryGetValue(C.FullPath, FileId) then FileId:= 0;
              if (AOnlyFileId <> 0) and (FileId <> AOnlyFileId) then Continue;
              var Key: string:= Format('%s|%d', [C.FullPath, C.CallSiteLine]);
              if Emitted.ContainsKey(Key) then Continue;
              Emitted.Add(Key, True);
              var Fd: TLintFinding:= Default(TLintFinding);
              Fd.RuleId    := UI_ACCESS_IN_THREAD_TRANSITIVE_RULE;
              Fd.FilePath  := C.FullPath;
              Fd.FileId    := FileId;
              Fd.StartLine := C.CallSiteLine;
              Fd.EndLine   := C.CallSiteLine;
              Fd.StartCol  := 1;
              Fd.EndCol    := Fd.StartCol + Length(St.Name);
              Fd.Severity  := CSeverityWarning;
              Fd.SymbolName:= St.Name;
              Fd.Message   := Format(
                '%s runs on a worker thread and reaches UI code: %s -> %s, which touches %s ' +
                '-- marshal the call through Synchronize or Queue',
                [ShortName(Caller.QualifiedName), ShortName(Caller.QualifiedName), St.Path, SF.UiAffinity]);
              Findings.Add(Fd);
              Continue;
            end
            else
              Visited.Add(C.EnclosingSymbolId, True);
            var Step: TStep;
            Step.SymId:= Caller.Id;
            Step.Name := Caller.Name;
            Step.Path := ShortName(Caller.QualifiedName) + ' -> ' + St.Path;
            Next.Add(Step);
          end;
        if Next.Count = 0 then Break;
        Frontier.Clear;
        Frontier.AddRange(Next);
      end;
    end;
    Result:= Findings.ToArray;
  finally
    Next.Free;
    Frontier.Free;
    Visited.Free;
    Syms.Free;
    Callers.Free;
    LineCache.Free;
    Emitted.Free;
    FileIdOf.Free;
    Threads.Free;
    Findings.Free;
  end;
end; // function

end.
