unit DRagLint.Diagnostics.FlowChecks;  // dl:ok unit-too-large@5e09 -- REVIEWED 2026-11-21 SLZ-S04: 5558 lines; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

{ Flow-sensitive lint checks (M2): runs the data-flow analyses per routine and
  maps results to TLintFinding. Mirrors the TAstChecker.CheckXxx integration
  (parse cache + optional ISymbolStore, nil-safe). Definite violations =
  warning, possible violations = info. }

interface

uses
  System.Diagnostics,
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Character,
  TreeSitter,
  System.RegularExpressions,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Analysis.Flow.Lattices, { TParamModeLookup (2.5 USEAFTERFREE25: MakeParamModeLookup)}
  { ParseSignatureParams. A LEAF unit -- it uses only DRagLint.Core.Model -- so
    consuming it here introduces no layering inversion despite its src\cli home.
    Reused rather than reimplemented: it already splits on TOP-LEVEL semicolons
    and expands `a, b: Integer` into one part per name, which is exactly what a
    POSITIONAL lookup needs and is where a hand-rolled split would go wrong. }
  DRagLint.Hover.Renderer;  // dl:ok uses-movable-to-implementation@aa11 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

type
  /// <summary>Raised by the DRAGLINT_VERIFY_ORACLE self-check when a
  /// store-lifetime flow-oracle memo disagrees with a fresh computation.</summary>
  /// <remarks>
  /// Never raised in normal operation -- the check runs only when the env var
  /// is set, and it fires only when a memoised answer has stopped matching the
  /// uncached path, which is a code or invalidation defect rather than a data
  /// condition. DRAGLINT_VERIFY_ORACLE=break injects a fault so the check is
  /// SEEN to fail; DLTester DLT.T4ds1.FlowOracleMemo asserts both directions.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Diagnostics.FlowChecks.OracleCheck (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.OracleCheckPM (DRagLint.Diagnostics.FlowChecks.pas)</para>
  /// <para>Used in units: DRagLint.Diagnostics.FlowChecks</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFlowOracleMismatch = class(Exception);

  /// <summary>Flow-sensitive checks over a single file's routines.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.BeginLintMemory (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.EndLintMemory (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.CLI.OtherVerbs</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFlowChecker = class
  public
    /// <summary>Run every flow check on AFile. AStore (optional, nil-safe)
    /// enables exact managed-type classification via M1 ResolveTypeCategory and
    /// interprocedural object-leak refinement. ALibStore (optional, nil-safe)
    /// supplements AStore for library-only symbols (e.g., VCL TComponent)
    /// when checking ownership transfer.</summary>
    /// <param name="AFile">Path to the .pas/.inc file.</param>
    /// <param name="AStore">Optional symbol store; nil on the bare lint path.</param>
    /// <param name="AFileId">File id within AStore (0 when no store).</param>
    /// <param name="ALibStore">Optional library symbol store for cross-DB lookups; nil disables.</param>
    /// <param name="AKeep">Optional "is this rule id kept by the run" predicate (RuleKeptByRun).
    /// nil computes every rule. When assigned, each pass (definite assignment, freed objects, liveness, object
    /// ownership, loop variables, member checks) runs only when a rule that reads it is kept; a pass that runs may
    /// still return findings of a rule that is not. Skipping changes no kept finding.</param>
    /// <param name="ACaseElseExhaustive">Rule parameter case-else-assumed-exhaustive: True assumes a case without
    /// else covers every selector value (no path through it that assigns nothing). Default False = unchanged.</param>
    /// <returns>All flow findings for the file.</returns>
    /// <exception cref="EFlowOracleMismatch"><!-- drag-lint:auto exc -->via DRagLint.Diagnostics.FlowChecks.OracleCheck: %s: cached %s but a fresh computation says %s, for key "%s". The; via DRagLint.Diagnostics.FlowChecks.OracleCheckPM: oracle param-mode: cached mode %d but a fresh computation says %d, for</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas)</para>
    /// <para>Calls: AddReadsBeforeWrite, AKeep, ApplyArrayHandOver, ApplyCallArgRebinds, ApplyEntryDefs, ApplyWithRecordEntity, AssignedUnderSameGuard, AssignmentBaseIndex, AssignmentDefIndex, AssignmentTargetIndex (+156 more)</para>
    /// <para>Returns: (One &lt;&gt; Two) and MatchStr(One, ['true', 'false']) and MatchStr(Two, ['true', 'false']); False; nil; True; not ParamClearlyNonOwning(DP, PName, CPF.Src); RecordHelperMethod([AStore, ALibStore], ATypeText, AMemberName)</para>
    /// <para>Complexity: 71 (cyclomatic, outer body), 1885 lines (full implementation)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.CfgFindProcs"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindReferenceAt"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FlowOracles"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const AStore: ISymbolStore = nil;
      AFileId: Int64 = 0; const ALibStore: ISymbolStore = nil;
      const AKeep: TFunc<string, Boolean> = nil;
      ACaseElseExhaustive: Boolean = False): TArray<TLintFinding>;
    /// <summary>Seconds accumulated in one named phase of Check. See the
    /// sub-breakdown block in the implementation.</summary>
    /// <param name="APhase"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Double -- Observed: 0; GFlowT[APhase] /
    /// TStopwatch.Frequency.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.EndRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.HelperNameReads"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.OracleCalls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function PhaseSeconds(APhase: Integer): Double; static;
    /// <summary>The name of phase APhase, for a profile line.</summary>
    /// <param name="APhase"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; FLOW_PHASE_NAMES[APhase].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.EndRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.HelperNameReads"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.OracleCalls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function PhaseName(APhase: Integer): string; static;
    /// <summary>How many phases there are.</summary>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: FLOW_PHASES.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.EndRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.HelperNameReads"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.OracleCalls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function PhaseCount: Integer; static;
    /// <summary>Routines analysed since process start -- the denominator for a
    /// per-routine cost.</summary>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: GFlowRoutines.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.EndRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.HelperNameReads"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.OracleCalls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RoutinesAnalysed: Int64; static;
    /// <summary>Seconds spent inside flow ORACLE AOracle (Step 0 of
    /// docs\PLAN-flowchecker-transfer.md). Nested time is excluded, so the
    /// slots partition rather than overlap.</summary>
    /// <param name="AOracle"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Double -- Observed: 0; GOracleT[AOracle] /
    /// TStopwatch.Frequency.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.EndRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.HelperNameReads"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.OracleCalls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function OracleSeconds(AOracle: Integer): Double; static;
    /// <summary>Calls made to oracle AOracle.</summary>
    /// <param name="AOracle"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; GOracleCalls[AOracle].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.EndRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.HelperNameReads"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.OracleCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function OracleCalls(AOracle: Integer): Int64; static;
    /// <summary>Calls to AOracle that did NOT come back from a cache -- the
    /// size of the prize a store-lifetime memo would claim.</summary>
    /// <param name="AOracle"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; GOracleMiss[AOracle].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.EndRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.HelperNameReads"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.OracleCalls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function OracleMisses(AOracle: Integer): Int64; static;
    /// <summary>The name of oracle AOracle, for a profile line.</summary>
    /// <param name="AOracle"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; ORACLE_NAMES[AOracle].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.EndRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.HelperNameReads"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.OracleCalls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function OracleName(AOracle: Integer): string; static;
    /// <summary>How many oracle slots there are.</summary>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: ORACLE_SLOTS.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.EndRunMemo"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.HelperNameReads"/>
    /// <seealso cref="DRagLint.Diagnostics.FlowChecks.TFlowChecker.OracleCalls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function OracleCount: Integer; static;
    /// <summary>Starts a run over many files (lint-all): "which types does a helper of this name extend" is then
    /// read once per name for the whole run (2.6 LINTPERF26). Without a run each Check keeps its own answers.</summary>
    /// <remarks>Pair with EndRunMemo in a finally. Only while the indexes do not change; for the thread that
    /// opened it. A second call drops what the first kept. The findings are the same with and without it.</remarks>
    class procedure BeginRunMemo; static;
    /// <summary>Ends the run BeginRunMemo opened and drops what it kept; does nothing without one.</summary>
    class procedure EndRunMemo; static;
    /// <summary>Helper-name questions that went to a store since ResetHelperNameReads (a test seam).</summary>
    /// <returns>The number of names read, not answered from a kept result.</returns>
    /// <remarks>Counts every thread; not thread-safe.</remarks>
    class function HelperNameReads: Integer; static;
    /// <summary>Sets HelperNameReads back to zero.</summary>
    class procedure ResetHelperNameReads; static;
  end;

/// <summary>True when a constructor call builds an object that something else frees: a component given an owner, or a thread
/// whose constructor sets FreeOnTerminate.</summary>
/// <param name="ANode">The constructor expression: `TFoo.Create` or `TFoo.Create(..)`.</param>
/// <param name="ASrc">The bytes the node was parsed from.</param>
/// <param name="AStore">The project index, or nil (then only an argument named Self / Owner / AOwner / Application counts).</param>
/// <param name="ALibStore">The platform library index, or nil.</param>
/// <param name="AFileId">The unit's id in AStore.</param>
/// <returns>False for any other expression, for Create(nil) and when no owner can be shown.</returns>
/// <remarks>
/// The ownership test object-leak uses, shared with the rules of DRagLint.V171.RuleRes.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V171.RuleRes.TResScan.IsOwnedNew (DRagLint.V171.RuleRes.pas)</para>
/// <para>Calls: DRagLint.Analysis.Flow.Lattices.ExprIsConstructor, DRagLint.Diagnostics.FlowChecks.ConstructedThreadFreesItself, DRagLint.Diagnostics.FlowChecks.ConstructedTypeText, DRagLint.Diagnostics.FlowChecks.ConstructorTransfersOwnership, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.ExprIsConstructor"/>
/// <seealso cref="DRagLint.Diagnostics.FlowChecks.ConstructedThreadFreesItself"/>
/// <seealso cref="DRagLint.Diagnostics.FlowChecks.ConstructedTypeText"/>
/// <seealso cref="DRagLint.Diagnostics.FlowChecks.ConstructorTransfersOwnership"/>
/// <seealso cref="System.SysUtils.TEncoding.GetString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ConstructedObjectHasOtherOwner(const ANode: TTSNode; const ASrc: TBytes; const AStore, ALibStore: ISymbolStore;
  AFileId: Int64): Boolean;

/// <summary>The lookup of what a callee does with its Nth argument, read off its signature.</summary>
/// <param name="AStore">The project index, or nil (then only same-unit signatures answer).</param>
/// <param name="ALibStore">The platform library index, or nil.</param>
/// <param name="AFileId">The unit being checked in AStore; 0 when it is not indexed, then every routine of a name counts.</param>
/// <param name="ASrc">The bytes of the unit being checked; its own routine signatures are read from them.</param>
/// <returns>A lookup (callee bare name, 0-based argument index) -> pmVar / pmOut / pmConst / pmValue, or pmUnknown when
/// the callee cannot be resolved or its same-named routines disagree. Never nil.</returns>
/// <remarks>The one parameter-mode oracle of the flow rules, shared by TFlowChecker.Check and
/// TAstChecker.CheckUseAfterFree (2.5 USEAFTERFREE25). Pure apart from the store's FlowOracles memo; the result holds
/// no reference cycle, so dropping it releases AStore.</remarks>
function MakeParamModeLookup(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ASrc: TBytes): TParamModeLookup;
implementation

uses
  DRagLint.Core.NameRegEx,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.CodeTokens, { NameAsWritten }
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Analysis.Cfg,
  DRagLint.Analysis.DataFlow,
  System.Math,
  System.StrUtils,
  System.Classes, { TThread: the run memo belongs to the thread that opened it }
  DRagLint.V156.FACTA.Support,
  DRagLint.Diagnostics.LeakProof,
  DRagLint.Diagnostics.OncePerCause,
  DRagLint.Diagnostics.UnassignedProof,
  DRagLint.Lint.InReach,
  DRagLint.Lint.RefTypeRules; { TExprTypeReader: the receiver's static type, index fact F1 }

{ Line pLine (from 1) of a file of the parse cache, as it is stored. }
function LineOfFile(const pFile: string; pLine: Integer): string;
const
  LF_BYTE = 10;
begin
  var Src: TBytes:= TAstParseCache.Get(pFile).RawSrc;
  var Line: Integer:= 1;
  var Start: Integer:= 0;
  while (Start < Length(Src)) and (Line < pLine) do
  begin
    if Src[Start] = LF_BYTE then Inc(Line);
    Inc(Start);
  end;
  var Stop: Integer:= Start;
  while (Stop < Length(Src)) and (Src[Stop] <> LF_BYTE) do Inc(Stop);
  Result:= TEncoding.UTF8.GetString(Src, Start, Stop - Start);
end;

{ FLOWCHECKER SUB-BREAKDOWN. INBOX-flowchecker-is-half-of-lint-all.

  Measured 2026-08-28 on this repo's own 110 files: FlowChecker.Check is
  113.45 s of a 209.53 s lint-all -- 54.1%, 1031 ms/file, and 5.7x the next
  item. Until now that was ONE number with nothing inside it, and the note is a
  record of FOUR hypotheses about it that measured dead, one at literally
  0.00 s. This exists so the next attempt is aimed rather than guessed.

  Exported the same way DRagLint.Lint.Linter.LinterParseTicks already is, and
  printed by the CLI as "of which" sub-lines. Accumulation is unconditional --
  two timestamp reads per phase per routine -- and only the PRINTING is gated on
  DRAGLINT_PROFILE. That keeps this out of the "is the profiler changing what it
  measures?" class of question: the same code runs either way. }
const
  { 7 -> 9: definite-assignment and escape each split into SOLVE and the work
    that follows it. Both were single windows holding two very different costs,
    and their fixes are different -- a fixpoint solver gets faster by narrowing
    the lattice or the iteration order, a per-item replay by touching fewer
    items. Optimising against the merged number would have aimed at whichever
    half happened to be smaller. }
  FLOW_PHASES = 9;
  FLOW_PHASE_NAMES: array[0..FLOW_PHASES - 1] of string = (
    'CFG build', 'var table', 'definite-assignment solve', 'interface derefs',
    'freed/dangling', 'liveness', 'escape rest',
    'definite-assignment replay', 'escape solve');
  { 2.9 FLOWPREC29: what is proved keeps the id, what depends on a condition has its own and is OFF }
  RULE_LEAK       = 'object-leak';
  RULE_MAYBE_LEAK = 'maybe-object-leak';
  RULE_UBA        = 'used-before-assignment';
  RULE_MAYBE_UBA  = 'maybe-used-before-assignment';

var
  GFlowT: array[0..FLOW_PHASES - 1] of Int64;
  GFlowRoutines: Int64;

{ Charge the time since AStart to APhase and re-arm AStart. One call per phase
  boundary, so a phase skipped for a routine costs nothing and reports nothing --
  itself a signal worth seeing.

  AEXCLUDE KEEPS THE BREAKDOWN A PARTITION. `interface derefs` is measured
  exactly, from inside the replay loop, because a window there would swallow the
  loop itself. Without subtracting it here, that time would be counted TWICE --
  once in its own bucket and once inside the enclosing window -- and the
  percentages would not sum to the whole. Measured: that inflated the total to
  121.12 s against a 114.38 s slot, and percentages that do not partition are
  exactly how a profile sends an optimisation at the wrong target. }
procedure FlowTick(APhase: Integer; var AStart, AExclude: Int64);
var N: Int64;
begin
  N:= TStopwatch.GetTimeStamp;
  if (APhase >= 0) and (APhase < FLOW_PHASES) then
    Inc(GFlowT[APhase], (N - AStart) - AExclude);
  AExclude:= 0;
  AStart  := N;
end;

class function TFlowChecker.PhaseSeconds(APhase: Integer): Double;
begin
  Result:= 0;
  if (APhase < 0) or (APhase >= FLOW_PHASES) then Exit;
  Result:= GFlowT[APhase] / TStopwatch.Frequency;
end;

class function TFlowChecker.PhaseName(APhase: Integer): string;
begin
  Result:= '';
  if (APhase < 0) or (APhase >= FLOW_PHASES) then Exit;
  Result:= FLOW_PHASE_NAMES[APhase];
end;

class function TFlowChecker.PhaseCount: Integer;
begin
  Result:= FLOW_PHASES;
end;

class function TFlowChecker.RoutinesAnalysed: Int64;
begin
  Result:= GFlowRoutines;
end;

{ ---------------------------------------------------------------------------
  STEP 0 INSTRUMENTATION (docs\PLAN-flowchecker-transfer.md sec. 6).

  The C1 candidate is a store-lifetime memo for the flow ORACLES. Its whole case
  rests on an INFERENCE from a table -- a 95x gap between two calls of the same
  walk -- and this repo's record on GUESSED flow-perf targets is 100% failure.
  So the oracles are measured before anything is cached, and the plan's kill
  gate is arithmetic on these numbers: oracle seconds must reach 50% of
  (DefAsgn solve + replay + escape solve) or C1 dies here.

  MISSES are the interesting column, not calls. OwnsOracle and ParamMode ALREADY
  memoise -- but their caches are locals of TFlowChecker.Check, which runs once
  per FILE, so every file pays its own cold misses. That per-file rebuild is
  exactly what C1 would remove, so "misses" is the size of the prize and "calls"
  only says how often the existing cache earns its keep.

  Accumulation is unconditional and PRINTING is gated on DRAGLINT_PROFILE --
  the same rule as FlowPhaseTicks and TDataFlowStats: the measured code has to
  be the shipped code, or the measurement describes a build nobody runs.

  THE EXCLUDE KEEPS IT A PARTITION. RecMethodDef CALLS IsRecordType, so without
  subtracting the nested time record-def would be charged twice and the two rows
  could sum past the phase that contains them. FlowTick above carries the same
  mechanism for the same reason, and its comment records what happened when it
  did not: a 121.12 s total against a 114.38 s slot, which is precisely how a
  profile aims an optimisation at the wrong target. --------------------------- }
const
  ORACLE_OWNS     = 0;
  ORACLE_PARAM    = 1;
  ORACLE_RECDEF   = 2;
  ORACLE_MANAGED  = 3;
  ORACLE_RECTYPE  = 4;
  ORACLE_SLOTS    = 5;
  ORACLE_NAMES: array[0..ORACLE_SLOTS - 1] of string = (
    'oracle owns', 'oracle param-mode', 'oracle record-def',
    'oracle managed-type', 'oracle record-type');

var
  GOracleT    : array[0..ORACLE_SLOTS - 1] of Int64;
  GOracleCalls: array[0..ORACLE_SLOTS - 1] of Int64;
  GOracleMiss : array[0..ORACLE_SLOTS - 1] of Int64;

{ C1a (docs\PLAN-flowchecker-transfer.md, Step 0 result): memos for the two type
  predicates, which Step 0 measured at a 100% MISS RATE -- 46,236 and 34,394
  full recomputations of ResolveTypeCategory in one lint-all, 22.41 s between
  them, with no cache of any kind.

  SCOPE IS ONE FILE, deliberately, and that is why these are safe. Both
  functions are called ONLY from inside TFlowChecker.Check's dynamic extent
  (three call sites plus IsManagedType's own element-type recursion), Check
  runs once per file with a FIXED AStore and AFileId, and ClearOracleMemos
  empties both at its entry. So nothing survives a file, and no answer can be
  carried across a different store -- which is the correctness question that
  makes the store-lifetime step (C1b) a bigger change than this one.

  The key CASE-SENSITIVELY includes the type text as written, plus the file id.
  Delphi type names are case-insensitive, so folding case would hit more often
  -- and would also change which answers are shared. This change is gated on a
  BYTE-IDENTICAL lint-all, so it takes the conservative key: a missed hit costs
  time, a wrongly shared hit costs correctness. Normalising is a separate change
  with its own A/B, exactly as section 7 says for the owns key.

  AFileId is in the key even though it is constant within one Check. It costs
  nothing, it documents what the entry is actually scoped to, and it is what
  lets C1b lift these to store lifetime by deleting the Clear call rather than
  by redesigning the key.

  C1b DID EXACTLY THAT. With a store the answers now live in AStore.FlowOracles
  and survive the file, which is the whole of C1b's prize. What remains here is
  the STORE-FREE FALLBACK, and it is needed for exactly ONE oracle:
  IsManagedType is the only one reachable with AStore = nil (its name-heuristic
  path). IsRecordType returns False without a store and so never memoises
  without one, and the other three are only wired up when a store is present.
  The fallback keeps C1a's per-file lifetime exactly, because without a store
  there is no lifecycle to hang invalidation on. }
  GManagedMemoLocal: TDictionary<string, Boolean>;

function OracleMemoKey(AFileId: Int64; const AText: string): string;
begin
  Result:= IntToStr(AFileId) + '#' + AText;
end;

{ The managed-type memo: the STORE's when there is one (C1b, lives as long as
  the store), else the per-file fallback above. One function rather than an
  inlined conditional at each site, so "which cache am I in?" has exactly one
  answer. }
function ManagedMemo(const AStore: ISymbolStore): TDictionary<string, Boolean>;
begin
  Result:= if Assigned(AStore) then AStore.FlowOracles.Managed else GManagedMemoLocal;
end;

{ Empties the STORE-FREE fallback only. Called at TFlowChecker.Check entry, as
  in C1a -- but it deliberately no longer reaches a store-backed memo, because
  surviving the file IS C1b. A store's memo is invalidated by the store, on the
  same path as FAnchorCache (TSQLiteSymbolStore.ResolveAncestry). }
procedure ClearOracleMemos;
begin
  GManagedMemoLocal.Clear;
end;

{ DRAGLINT_VERIFY_ORACLE turns on the flow-oracle self-check (C1b).

    1      -- on every cache HIT, recompute through the uncached path and raise
              EFlowOracleMismatch if the two disagree.
    break  -- the same, but CORRUPT the cached answer first, so the check MUST
              fire. This is the self-check's POSITIVE CONTROL.

  `break` exists for the reason DRAGLINT_VERIFY_GEN's does, and the reason is
  sharper here: C1a's memos were cleared at every Check entry, so a stale answer
  was structurally impossible and a byte-identical A/B was a sufficient gate.
  C1b's memos persist across files and for the life of a store, so an A/B proves
  only that the answers agree on the corpora that were linted -- it cannot see an
  entry that is correct on every file linted and wrong on one that was not. This
  check is what turns that from unobserved into checked, and `break` is what
  proves the check is wired up at all. A verifier never observed to fail is
  indistinguishable from one that was never wired up, and this repo has shipped
  that mistake twice.

  Costs exactly what the memo saves, so it is gated. Read once and cached. }
var
  GVerifyOracle: Integer = -1;   { -1 unread | 0 off | 1 check | 2 check + inject }

function VerifyOracleMode: Integer;
var V: string;
begin
  if GVerifyOracle < 0 then
  begin
    V:= LowerCase(GetEnvironmentVariable('DRAGLINT_VERIFY_ORACLE'));
    if V = 'break' then GVerifyOracle:= 2
    else if V = '1' then GVerifyOracle:= 1
    else GVerifyOracle:= 0;
  end;
  Result:= GVerifyOracle;
end;

{ True when the caller may answer from ACached -- a real hit, not being verified.

  Under verify a hit returns FALSE, which sends the caller through its normal
  uncached computation, and sets AVerifying so the caller's finally compares the
  two. ACached is corrupted here under =break; the corruption stays in this OUT
  parameter and is never written back to the dictionary, so a =break run cannot
  poison the cache it is testing. }
function OracleHit(ACache: TDictionary<string, Boolean>; const AKey: string;
  out ACached, AVerifying: Boolean): Boolean;
begin
  AVerifying:= False;
  Result    := ACache.TryGetValue(AKey, ACached);
  if Result and (VerifyOracleMode > 0) then
  begin
    if VerifyOracleMode = 2 then ACached:= not ACached; { positive control }
    AVerifying:= True;
    Result    := False;
  end;
end;

procedure OracleCheck(AVerifying, ACached, AFresh: Boolean; const AOracle, AKey: string);
begin
  if AVerifying and (ACached <> AFresh) then
    raise EFlowOracleMismatch.CreateFmt(
      '%s: cached %s but a fresh computation says %s, for key "%s". The ' +
      'store-lifetime memo (C1b) is serving a stale or wrongly shared answer.',
      [AOracle, BoolToStr(ACached, True), BoolToStr(AFresh, True), AKey]);
end;

{ The param-mode oracle answers with an ENUM, so it needs its own pair of the
  two above. Same contract exactly. The =break corruption moves the value to a
  DIFFERENT mode rather than negating a boolean, which is the same idea: make
  the cached answer one the fresh computation cannot agree with. Stored as
  Ord(TParamMode) because TFlowOracleCache lives in DRagLint.Core.Interfaces,
  which must not depend on the analysis layer where the enum is declared. }
function OracleHitPM(ACache: TDictionary<string, Integer>; const AKey: string;
  out ACached: TParamMode; out AVerifying: Boolean): Boolean;
var V: Integer;
begin
  AVerifying:= False;
  ACached   := pmUnknown;
  Result    := ACache.TryGetValue(AKey, V);
  if Result then ACached:= TParamMode(V);
  if Result and (VerifyOracleMode > 0) then
  begin
    if VerifyOracleMode = 2 then
      ACached:= if ACached = pmUnknown then pmVar else pmUnknown;
    AVerifying:= True;
    Result    := False;
  end;
end;

procedure OracleCheckPM(AVerifying: Boolean; ACached, AFresh: TParamMode; const AKey: string);
begin
  if AVerifying and (ACached <> AFresh) then
    raise EFlowOracleMismatch.CreateFmt(
      'oracle param-mode: cached mode %d but a fresh computation says %d, for ' +
      'key "%s". The store-lifetime memo (C1b) is serving a stale or wrongly ' +
      'shared answer.', [Ord(ACached), Ord(AFresh), AKey]);
end;

{ Charge (now - AStart - AExclude) to AOracle and count the call. AMiss marks a
  call that did NOT come back from an existing cache -- for the two oracles that
  have no cache of their own it is always True, which reads correctly: every
  call is a full computation. }
procedure OracleTick(AOracle: Integer; AStart, AExclude: Int64; AMiss: Boolean);
begin
  if (AOracle < 0) or (AOracle >= ORACLE_SLOTS) then Exit;
  Inc(GOracleT[AOracle], (TStopwatch.GetTimeStamp - AStart) - AExclude);
  Inc(GOracleCalls[AOracle]);
  if AMiss then Inc(GOracleMiss[AOracle]);
end;

class function TFlowChecker.OracleSeconds(AOracle: Integer): Double;
begin
  Result:= 0;
  if (AOracle < 0) or (AOracle >= ORACLE_SLOTS) then Exit;
  Result:= GOracleT[AOracle] / TStopwatch.Frequency;
end;

class function TFlowChecker.OracleCalls(AOracle: Integer): Int64;
begin
  Result:= 0;
  if (AOracle < 0) or (AOracle >= ORACLE_SLOTS) then Exit;
  Result:= GOracleCalls[AOracle];
end;

class function TFlowChecker.OracleMisses(AOracle: Integer): Int64;
begin
  Result:= 0;
  if (AOracle < 0) or (AOracle >= ORACLE_SLOTS) then Exit;
  Result:= GOracleMiss[AOracle];
end;

class function TFlowChecker.OracleName(AOracle: Integer): string;
begin
  Result:= '';
  if (AOracle < 0) or (AOracle >= ORACLE_SLOTS) then Exit;
  Result:= ORACLE_NAMES[AOracle];
end;

class function TFlowChecker.OracleCount: Integer;
begin
  Result:= ORACLE_SLOTS;
end;



{ Pascal text without comments, directives and string literals. }
function WithoutCommentsAndTexts(const AText: string): string;
begin
  Result := TRegEx.Replace(AText, '''(?:[^''\r\n]|'''')*''|\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\r\n]*', ' ');
end;

function NodeStr(const N: TTSNode; const ASrc: TBytes): string;
var S, E, L: Integer;
begin
  Result := '';
  if N.IsNull then Exit;
  S := Integer(N.StartByte);
  E := Integer(N.EndByte);
  L := E - S;
  if (L <= 0) or (S < 0) or (E > Length(ASrc)) then Exit;
  Result := TEncoding.UTF8.GetString(ASrc, S, L);
end;

{ Managed (compiler zero-initialized) types are skipped by used-before /
  function-result-not-set, matching W1036. Store-exact when present, name
  heuristic otherwise. }
function IsManagedType(const ATypeText: string; const AStore: ISymbolStore; AFileId: Int64): Boolean;
var
  Cat: TTypeCategory; T: string; T0, E0: Int64; Miss: Boolean; MK: string;
  Memo: TDictionary<string, Boolean>; Cached, Verifying: Boolean;
begin
  T0 := TStopwatch.GetTimeStamp;
  Miss := False;
  E0 := GOracleT[ORACLE_MANAGED]; { see the finally: this function RECURSES }
  MK := OracleMemoKey(AFileId, ATypeText);
  Memo := ManagedMemo(AStore); { C1b: the store's, or the store-free fallback }
  try
  { Guard BLOCK, not `if hit then Exit`. The Exit form would take this routine
    from 5 exit points to 6 and trip too-many-exit-points -- a new finding in
    new code, which the lint-clean standard does not allow. On a hit the answer
    comes from Cached and the finally still runs. }
  if OracleHit(Memo, MK, Cached, Verifying) then Result := Cached
  else
  begin
  if not Verifying then Miss := True;
  if AStore <> nil then
  begin
    Cat := CategoryInReach(AStore, ATypeText, AFileId);
    if Cat <> tcUnknown then
      Exit((Cat = tcString) or (Cat = tcInterface));
  end;
  T := LowerCase(Trim(ATypeText));
  if (T = 'string') or (T = 'unicodestring') or (T = 'ansistring') or (T = 'widestring')
     or (T = 'rawbytestring') or (T = 'variant') or (T = 'olevariant') then Exit(True);
  if (T.Contains('array of')) or (T.Contains('tarray<')) then Exit(True);
  { A STATIC array is managed iff its ELEMENT type is. `array[0..2] of string`
    is zero-initialised by the compiler exactly as a bare string local is, so
    reading an element before any write yields '' -- defined behaviour, and not
    something used-before-assignment can describe as a defect.

    The dynamic-array test above misses it: 'array of' is not a substring of
    'array[0..2] of'. That gap produced all three surviving
    used-before-assignment findings on DataCopy (uZeissRoutines LRestore/LBackup,
    both `array[0..2] of string`), and the rule was already declining to report
    the ANALOGOUS scalar case -- a bare `string` local, and even an uninitialised
    `Integer` -- so reporting the array was inconsistent with its own bar.

    Recurse rather than assume: `array[0..2] of Integer` is NOT zero-initialised
    on the stack and stays reportable. Split on the LAST ' of ' so nested
    `array[..] of array[..] of string` resolves to the innermost element.
    See docs\INBOX-used-before-assignment-array-local-never-counted-as-defined.md. }
  if T.StartsWith('array') then
  begin
    var OfPos: Integer := T.LastIndexOf(' of ');
    if OfPos > 0 then
      Exit(IsManagedType(Trim(Copy(T, OfPos + 5, MaxInt)), AStore, AFileId));  // dl:ok magic-literal@8a06 -- REVIEWED 2026-11-21 SLZ-S04: literal 5; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
  end;
  { I-prefixed interface convention: 'I' + uppercase letter }
  if (Length(ATypeText) >= 2) and (ATypeText[1] = 'I') and ATypeText[2].IsUpper then Exit(True);
  Result := False;
  end;
  finally
    { The answer is stored HERE because this function returns through six
      different Exit(...) paths; storing at each one is how a path gets missed.
      Only on a miss -- re-storing a hit would be harmless but pointless.
      The verify check sits on the same finally for the same reason: it must see
      whatever Result the function is actually about to return, by whichever
      path. Under verify Miss stays False, so the entry is checked, not rewritten. }
    OracleCheck(Verifying, Cached, Result, 'oracle managed-type', MK);
    if Miss then Memo.AddOrSetValue(MK, Result);
    { RECURSES for static arrays (it re-asks about the ELEMENT type), so the
      nested frames' time is subtracted here. Without this a two-deep array
      type is charged twice and the slot can outgrow the phase containing it. }
    OracleTick(ORACLE_MANAGED, T0, GOracleT[ORACLE_MANAGED] - E0, Miss);
  end;
end;

{ 2.8 PREC28-B: the library's declarations of ALeaf that the file AFileId can see: with more than one, those of the units
  it uses (Doors for Vendor.Doors too); all of them when no used unit declares the name or a used unit only repeats it
  (TRect = System.Types.TRect in Winapi.Windows). }
function LibraryDeclarations(const ALibStore, AStore: ISymbolStore; AFileId: Int64; const ALeaf: string): TArray<TSymbol>;
begin
  Result := nil;
  if ALibStore = nil then Exit;
  Result := ALibStore.FindSymbolsByNameAnyCase(ALeaf);
  if (Length(Result) < 2) or (AStore = nil) or (AFileId <= 0) then Exit;
  var UsedUnits: TArray<TUnitUse> := AStore.GetUnitUsesForFile(AFileId);
  var Seen: TArray<TSymbol> := nil;
  for var S: TSymbol in Result do
  begin
    var Home: string := '.' + LowerCase(Copy(S.QualifiedName, 1, Length(S.QualifiedName) - Length(S.Name) - 1));
    for var U: TUnitUse in UsedUnits do
      if Home.EndsWith('.' + LowerCase(U.UnitName)) then
      begin
        if (S.Kind = skTypeAlias) and SameText(Copy(S.Signature, LastDelimiter('.', S.Signature) + 1, MaxInt), ALeaf) then Exit;
        Seen := Seen + [S];
        Break;
      end;
  end;
  if Seen <> nil then Result := Seen;
end;

{ 1.69 LINT-FP2: whether a local of this type is a DYNAMIC ARRAY, which Delphi starts as nil -- the empty array, a value
  the code may mean. IsManagedType misses three spellings: `TArray<T>` when the index also holds the RTL's class TArray
  (System.Generics.Collections; the category lookup drops the type arguments and answers "class"), a named
  `array of T` / `TArray<T>`, and TBytes, which only the library index declares. A static array, a pointer to an array
  and the class TArray itself are none. Asked by used-before-assignment only, for a read it is about to report, so it
  needs no memo; function-result-not-set keeps IsManagedType (a function's Result does NOT start as nil). }
function StartsAsEmptyArray(const ATypeText: string; const AStore, ALibStore: ISymbolStore; AFileId: Int64; ADepth: Integer = 0): Boolean;
const
  MAX_ALIAS_HOPS = 8;

  { 2.8 PREC28-B: every field of the record is a dynamic array or a string, so the compiler starts all of it empty:
    Vector<T> = record private fData: TArray<T>. }
  function HoldsArraysOnly(const AIn: ISymbolStore; ARecordId, AHome: Int64): Boolean;
  begin
    Result:= True; { a record without fields has nothing to read }
    for var M: TSymbol in AIn.FindAllChildSymbols(ARecordId) do
    begin
      if M.Kind <> skField then Continue;
      Result:= SameText(Trim(M.Signature), 'string') or StartsAsEmptyArray(M.Signature, AStore, ALibStore, AHome, ADepth + 1);
      if not Result then Exit;
    end;
  end;

  { Every declaration of the type named ALeaf (the file's own alone when it has one) is a dynamic array. }
  function NamedSo(const AIn: ISymbolStore; const ALeaf: string; out AFound: Boolean): Boolean;
  begin
    Result:= True;
    AFound:= False;
    if AIn = nil then Exit;
    var Decls: TArray<TSymbol>:= if AIn = ALibStore then LibraryDeclarations(ALibStore, AStore, AFileId, ALeaf) else InReach(AIn, AFileId, AIn.FindSymbolsByNameAnyCase(ALeaf));
    for var S: TSymbol in Decls do
    begin
      { an alias or a field of another unit of the project names its type as that unit sees it }
      var Home: Int64:= if AIn = AStore then S.FileId else AFileId;
      if S.Kind not in [skClass, skInterface, skEnum, skRecord, skTypeAlias] then Continue;
      AFound:= True;
      var One: Boolean:= if S.Kind = skRecord then HoldsArraysOnly(AIn, S.Id, Home)
        else (S.Kind = skTypeAlias) and StartsAsEmptyArray(S.Signature, AStore, ALibStore, Home, ADepth + 1);
      if (AIn = AStore) and (AFileId > 0) and (S.FileId = AFileId) then Exit(One);
      Result:= Result and One;
    end;
  end;

begin
  Result:= False;
  if ADepth > MAX_ALIAS_HOPS then Exit;
  var T: string:= LowerCase(Trim(ATypeText));
  if T.StartsWith('type ') then T:= Trim(Copy(T, Length('type ') + 1, MaxInt));
  { 2.8 PREC28-B: an alias of a string (TFileName) starts empty as well; the bare spelling never comes here }
  if (ADepth > 0) and MatchStr(T, ['string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring', 'utf8string']) then Exit(True);
  if T.StartsWith('array') and Trim(Copy(T, Length('array') + 1, MaxInt)).StartsWith('of ') then Exit(True);
  if (T = '') or not IsNameStart(T[1]) then Exit;  { ^T, (a, b), 1 .. 2 }
  var Head: string:= T.Split(['<'])[0];
  var Leaf: string:= Trim(Copy(Head, LastDelimiter('.', Head) + 1, MaxInt));
  if Leaf.IndexOfAny([' ', '[']) >= 0 then Exit;  { a static array, a set, a procedural type }
  if (Leaf = 'tarray') and (Head <> T) then Exit(True);
  var Found: Boolean;
  Result:= NamedSo(AStore, Leaf, Found);
  if not Found then Result:= NamedSo(ALibStore, Leaf, Found);
  if not Found then Result:= Leaf = 'tbytes';
end;

{ Interface-typed subset of IsManagedType, for not-assigned-interface: store-exact
  via ResolveTypeCategory = tcInterface when a store is present, else the same
  'I' + uppercase-letter naming-convention fallback used by IsManagedType. }
function IsInterfaceType(const ATypeText: string; const AStore: ISymbolStore; AFileId: Int64): Boolean;
var Cat: TTypeCategory; T: string;
begin
  if AStore <> nil then
  begin
    Cat := CategoryInReach(AStore, ATypeText, AFileId);
    if Cat <> tcUnknown then Exit(Cat = tcInterface);
  end;
  T := Trim(ATypeText);
  Result := (Length(T) >= 2) and (T[1] = 'I') and T[2].IsUpper;
end;

{ 2.9 W52: ICONINFO, IMAGE_NT_HEADERS: a name of capitals only is a record of the Windows headers, not an interface. }
function NamedLikeWindowsRecord(const ATypeText: string): Boolean;
begin
  Result := TRegEx.IsMatch(Trim(ATypeText), '^(?:Winapi\.)?(?:Windows\.)?I[A-Z0-9_]{5,}$');
end;

/// <summary>Record-typed subset of the type-category family (IsManagedType /
/// IsInterfaceType): True only when a store is present and ATypeText resolves to
/// tcRecord.</summary>
/// <param name="ATypeText">The variable's declared type text, verbatim from the
/// routine var table.</param>
/// <param name="AStore">Symbol store used to resolve the type's KIND; nil
/// disables this check entirely (returns False).</param>
/// <param name="AFileId">File id scoping the resolution (0 when no store).</param>
/// <returns>True only when AStore resolves ATypeText to tcRecord.</returns>
/// <remarks>Deliberately carries NO naming-convention fallback, unlike
/// IsInterfaceType's 'I'+uppercase spelling convention -- a record has no
/// reliable name shape to guess from, and this predicate feeds the record-
/// method-call-defines-the-local seam in CollectReadsAndCallDefs (see
/// TRecordMethodDefPredicate). Guessing "this looks like a record" would risk
/// widening that used-before-assignment suppression to CLASS references that
/// merely look record-like, which is exactly the false negative the task's
/// hard constraint forbids: a method call on an uninitialised class reference
/// is a genuine nil-dereference bug and must keep being flagged. Without a
/// store this returns False; the store-free path answers instead from the
/// unit's OWN record declarations (CollectSameUnitRecordMethods, QRULES24) -- a
/// same-unit declaration is a fact, not a guess, so it cannot over-suppress.</remarks>
function IsRecordType(const ATypeText: string; const AStore: ISymbolStore; AFileId: Int64): Boolean;
var T0: Int64; Miss, Cached, Verifying: Boolean; K: string;
begin
  T0 := TStopwatch.GetTimeStamp;
  Miss := False;
  Verifying := False;
  Cached := False;
  try
    Result := False;
    if AStore = nil then Exit;
    K := OracleMemoKey(AFileId, ATypeText);
    { C1b: the store's memo, so this survives the file. }
    if OracleHit(AStore.FlowOracles.RecType, K, Cached, Verifying) then Exit(Cached);
    if not Verifying then Miss := True;
    Result := CategoryInReach(AStore, ATypeText, AFileId) = tcRecord;
    OracleCheck(Verifying, Cached, Result, 'oracle record-type', K);
    if Miss then AStore.FlowOracles.RecType.AddOrSetValue(K, Result);
  finally
    OracleTick(ORACLE_RECTYPE, T0, 0, Miss);
  end;
end;

{ 2.8 PREC28-B: ATypeText is a STATIC array whose elements are records: `array[1..9] of TNode`, or the name of such a
  type. `with Stack[Top] do Node := P` then writes into the local's own storage. }
function HoldsRecords(const ATypeText: string; const AStore: ISymbolStore; AFileId: Int64; const AIsRecord: TRecordMethodDefPredicate): Boolean;
const
  STATIC_ARRAY = '^\s*(packed\s+)?array\s*\[[^\]]*\]\s*of\s+([\w.]+)\s*;?\s*$';
  ELEMENT_GROUP = 2;
begin
  Result := False;
  if AStore = nil then Exit;
  var M: TMatch := TRegEx.Match(ATypeText, STATIC_ARRAY, [roIgnoreCase]);
  if M.Success then Exit(AIsRecord(M.Groups[ELEMENT_GROUP].Value, ''));
  for var S: TSymbol in InReach(AStore, AFileId, AStore.FindSymbolsByNameAnyCase(Trim(ATypeText))) do
    if S.Kind = skTypeAlias then
    begin
      M := TRegEx.Match(S.Signature, STATIC_ARRAY, [roIgnoreCase]);  // dl:ok regex-created-in-loop@abcb -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
      if not M.Success then Exit(False);
      Result := IsRecordType(M.Groups[ELEMENT_GROUP].Value, AStore, S.FileId);
      if (S.FileId = AFileId) or not Result then Exit;
    end;
end;

/// <summary>Store-free type classification for used-before-assignment: maps
/// the lower-cased name of every type this FILE declares to True when EVERY
/// declaration of that name is a CLASS (a declClass whose shape token is
/// kClass), else False.</summary>
/// <param name="ARoot">The parsed file's root node.</param>
/// <param name="ASrc">The file's source bytes.</param>
/// <param name="AKinds">Filled in place; the caller owns it.</param>
/// <remarks>Consulted only when ResolveTypeCategory answers tcUnknown (no store,
/// or a file the store has not indexed). A same-unit declaration is a fact, not a guess: no `T`-prefix
/// convention is used, because records and classes share it. A name declared
/// twice with different shapes (a local `type TFoo = record` shadowing a unit
/// `TFoo = class`) answers False, so a shadowed name never fires. Records parse
/// as declClass too (shape token kRecord), as do `object` types; both answer
/// False.</remarks>
procedure CollectSameUnitClassKinds(const ARoot: TTSNode; const ASrc: TBytes;
  AKinds: TDictionary<string, Boolean>);

  function IsClassShape(const ATypeN: TTSNode): Boolean;
  var I: Integer; T: string; Cls: TTSNode;
  begin
    Result := False;
    if ATypeN.IsNull then Exit;
    { the `type` field is either the declClass itself or a wrapper holding it
      (same two shapes AstChecks' class-name collectors accept) }
    Cls := ATypeN;
    if Cls.NodeType <> 'declClass' then
    begin
      Cls := Default(TTSNode);
      for I := 0 to ATypeN.ChildCount - 1 do
        if ATypeN.Child(I).NodeType = 'declClass' then
        begin
          Cls := ATypeN.Child(I);
          Break;
        end;
      if Cls.IsNull then Exit;
    end;
    for I := 0 to Cls.ChildCount - 1 do
    begin
      T := Cls.Child(I).NodeType;
      if T = 'kClass' then Exit(True);
      if (T = 'kRecord') or (T = 'kObject') then Exit;
    end;
  end;

  procedure Walk(const N: TTSNode);
  var I: Integer; NmN: TTSNode; Nm: string; IsCls, Prev: Boolean;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declType' then
    begin
      NmN := N.ChildByField('name');
      if not NmN.IsNull then
      begin
        Nm := LowerCase(Trim(NodeStr(NmN, ASrc)));
        IsCls := IsClassShape(N.ChildByField('type'));
        if AKinds.TryGetValue(Nm, Prev) then IsCls := IsCls and Prev;
        if Nm <> '' then AKinds.AddOrSetValue(Nm, IsCls);
      end;
    end;
    for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  Walk(ARoot);
end;
/// <summary>Store-free fact table for the record-method-call-defines-the-local
/// seam (TRecordMethodDefPredicate): maps the lower-cased name of every type
/// this FILE declares as a RECORD to the set of its method names.</summary>
/// <param name="ARoot">The parsed file's root node.</param>
/// <param name="ASrc">The file's source bytes.</param>
/// <param name="AMethods">Filled in place; the caller owns it. Value of a record
/// name: ';m1;m2;' (lower-cased procedure / function / constructor names of the
/// record's own body, ';' when it has none). Value '!' marks a name that is
/// declared at least once with another shape.</param>
/// <remarks>Consulted only when the store cannot classify the type (no store,
/// or tcUnknown for a file the store has not indexed), like
/// CollectSameUnitClassKinds. A name enters as a record only when EVERY
/// same-unit declaration of it, at any nesting depth, is a record: a record
/// TTwin beside a nested class TTwin is poisoned, so the call keeps firing.
/// Nested type bodies are not descended for methods. QRULES24.</remarks>
procedure CollectSameUnitRecordMethods(const ARoot: TTSNode; const ASrc: TBytes;
  AMethods: TDictionary<string, string>);
const
  POISONED = '!';

  function ShapeNode(const ATypeN: TTSNode): TTSNode;
  var I: Integer;
  begin
    Result := ATypeN;
    if Result.IsNull or (Result.NodeType = 'declClass') then Exit;
    Result := Default(TTSNode);
    for I := 0 to ATypeN.ChildCount - 1 do
      if ATypeN.Child(I).NodeType = 'declClass' then Exit(ATypeN.Child(I));
  end;

  function IsRecordShape(const ACls: TTSNode): Boolean;
  var I: Integer; T: string;
  begin
    Result := False;
    for I := 0 to ACls.ChildCount - 1 do
    begin
      T := ACls.Child(I).NodeType;
      if T = 'kRecord' then Exit(True);
      if (T = 'kClass') or (T = 'kObject') then Exit;
    end;
  end;

  function MethodSet(const ACls: TTSNode): string;
  var
    I: Integer;
    J: Integer;
    Sec: TTSNode;

    procedure AddProc(const AProc: TTSNode; var ASet: string);
    var Nm: string;
    begin
      Nm := LowerCase(Trim(NodeStr(AProc.ChildByField('name'), ASrc)));
      if Nm <> '' then ASet := ASet + Nm + ';';
    end;

  begin
    Result := ';';
    for I := 0 to ACls.NamedChildCount - 1 do
    begin
      Sec := ACls.NamedChild(I);
      if Sec.NodeType = 'declProc' then AddProc(Sec, Result)
      else if Sec.NodeType = 'declSection' then
        for J := 0 to Sec.NamedChildCount - 1 do
          if Sec.NamedChild(J).NodeType = 'declProc' then AddProc(Sec.NamedChild(J), Result);
    end;
  end;

  procedure Walk(const N: TTSNode);
  var
    I: Integer;
    NmN: TTSNode;
    Cls: TTSNode;
    Nm: string;
    Shape: string;
    Prev: string;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declType' then
    begin
      NmN := N.ChildByField('name');
      Nm := if NmN.IsNull then '' else LowerCase(Trim(NodeStr(NmN, ASrc)));
      if Nm <> '' then
      begin
        Cls := ShapeNode(N.ChildByField('type'));
        Shape := if (not Cls.IsNull) and IsRecordShape(Cls) then MethodSet(Cls) else POISONED;
        if AMethods.TryGetValue(Nm, Prev) then Shape := POISONED;
        AMethods.AddOrSetValue(Nm, Shape);
      end;
    end;
    for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  Walk(ARoot);
end;
/// <summary>Tests whether AConstructorNode (an already-confirmed constructor
/// call/dot-expr per ExprIsConstructor) transfers ownership of the created
/// object to a VCL owner, per TComponent's owner-parenting contract: a
/// TComponent descendant constructed with a non-nil AOwner argument is
/// inserted into that owner's Components list and freed automatically when
/// the owner is destroyed, so the local holding the reference is NOT a leak
/// candidate even if never separately stored or freed. With a store, the type
/// must resolve as a TComponent descendant (project index, then library
/// index). WITHOUT a store the type cannot be proven, so only the owner idiom
/// counts: a first argument of exactly Self, Application, Owner or AOwner.
/// Always False for Create(nil) (explicit nil owner: no owner, so no transfer
/// -- genuinely leak-checked), for a parameterless Create, and store-free for
/// any other argument (e.g. Create(Holder)).</summary>
/// <param name="AConstructorNode">The constructor RHS expr node (exprCall or
/// exprDot), as passed to ExprIsConstructor.</param>
/// <param name="ASrc">The routine's source bytes (for node-text extraction).</param>
/// <param name="AStore">Optional symbol store; nil disables this check.</param>
/// <param name="AFileId">File id within AStore (0 when no store).</param>
/// <returns>With a store: True when the constructed type is a TComponent
/// descendant and the first constructor argument is present and not the literal
/// "nil". Without a store: True only when the first argument is Self,
/// Application, Owner or AOwner.</returns>
/// <summary>True when ATypeText names a type that CANNOT leak, so a
/// "created but never freed" finding about it would be unfalsifiable: an
/// INTERFACE (reference-counted by the runtime -- freeing it manually is the
/// bug) or a RECORD / value type (never heap-allocated; there is no Free to
/// call).</summary>
/// <param name="ATypeText">The variable's declared type text, verbatim from the
/// routine var table. Generic arguments are ignored -- only the head name is
/// resolved, so IList&lt;TFoo&gt; is judged on IList.</param>
/// <param name="AStore">Symbol store used to resolve the type's KIND. When nil
/// or when the type is not indexed, falls back to the naming convention.</param>
/// <param name="ALibStore">v162 FP-ORM3C: the platform LIBRARY store, asked when
/// the project store does not know the type (RTL records such as TRttiContext
/// and TRectF live only there). Nil skips it.</param>
/// <returns>True to SUPPRESS an object-leak finding for this variable.</returns>
/// <remarks>INDEX-GROUNDED FIRST, convention only as a fallback. Resolving the
/// kind through the store is what separates this from a name sniff: a CLASS
/// deliberately named <c>IniFile</c> would be misjudged by an "starts with I"
/// test, and that class CAN leak. The convention fallback is therefore
/// deliberately strict -- 'I' followed by an UPPERCASE letter -- and applies
/// only when the index cannot answer, which is the same absence-over-a-wrong-
/// verdict policy the ownership fact uses.</remarks>
function TypeIsRefCountedOrValue(const ATypeText: string;
  const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore = nil): Boolean;
var
  Head: string;
  P   : Integer;
  Syms: TArray<TSymbol>;
  S   : TSymbol;
begin
  Result:= False;
  Head:= Trim(ATypeText);
  if Head = '' then Exit;
  if SameText(Head, 'string') or SameText(Head, 'AnsiString') or SameText(Head, 'UnicodeString') then Exit(True);  { string.Create(' ', 4) }
  { Strip a generic argument list: IList<TFoo> -> IList. The head is what
    carries the kind; the argument is a different type entirely. }
  P:= Pos('<', Head);
  if P > 0 then Head:= Trim(Copy(Head, 1, P - 1));
  if Head = '' then Exit;

  { Index-grounded: an interface or a record cannot leak. The type IS indexed
    and is not an interface/record -> it is a class or similar and CAN leak;
    trust the index over the convention below. v162 FP-ORM3C: the project index
    has never seen an RTL type, so the LIBRARY index is asked next, by the same
    verdict rule. }
  for var Store in [AStore, ALibStore] do
  begin
    if Store = nil then Continue;
    Syms:= Store.FindSymbolsByExactName(Head);
    if Store = AStore then Syms:= InReach(AStore, AFileId, Syms);
    { 2.8 PREC28-B: a parameter or a field spelled like the type says nothing about the type; `Buf := TBytes.Create(1, 2)` makes
      a dynamic array }
    var Known: Boolean:= False;
    for S in Syms do
    begin
      Known:= Known or (S.Kind in [skInterface, skRecord, skClass, skTypeAlias, skEnum]);
      Result:= Result or (S.Kind in [skInterface, skRecord])
        or ((S.Kind = skTypeAlias) and TRegEx.IsMatch(S.Signature, '^\s*(array\b|TArray\s*<)', [roIgnoreCase]));  // dl:ok regex-created-in-loop@db98 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
    end;
    if Known then Exit;
  end;

  { Fallback: RTL/third-party value types the index does not cover, plus the
    'I'+uppercase interface convention. TRegEx is named explicitly because it is
    this rule's single most common false positive (a record constructor, four of
    twelve sampled findings) and lives in System.RegularExpressions, which a
    project index does not contain. }
  if SameText(Head, 'TRegEx') or SameText(Head, 'TMatch') or SameText(Head, 'TMatchCollection')
     or SameText(Head, 'TGUID') or SameText(Head, 'TPoint') or SameText(Head, 'TRect')
     { 1.56 FIX-FLOW: RTL record types with a Create class function (INBOX-object-leak-record-thashsha2) }
     or SameText(Head, 'THashSHA2') or SameText(Head, 'THashSHA1') or SameText(Head, 'THashMD5')
     or SameText(Head, 'THashBobJenkins') or SameText(Head, 'TStopwatch') or SameText(Head, 'TTimeSpan')
     { v156 LEAKFP }
     or SameText(Head, 'TFormatSettings')
     { v162 FP-ORM3C: System.Rtti / System.Types records with a Create (TTOTA, ORM3 PDFImport) }
     or SameText(Head, 'TRttiContext') or SameText(Head, 'TRectF') or SameText(Head, 'TPointF')
     or SameText(Head, 'TSizeF') or SameText(Head, 'TSize') then
    Exit(True);
  Result:= (Length(Head) >= 2) and (Head[1] = 'I') and CharInSet(Head[2], ['A'..'Z']);
end;

{ The type a constructor expression names, bare: `TRegEx.Create(..)` -> TRegEx,
  `System.RegularExpressions.TRegEx.Create(..)` -> TRegEx. Empty when ANode is
  not one of the two constructor shapes ExprIsConstructor accepts.

  This exists ONLY to give TypeIsRefCountedOrValue something to decide on for an
  inline `var X := T.Create(..)`, which carries no declared type. It is not a
  general type inference and must not be used as one: it reports what the source
  WROTE at the call, which for a class-reference variable or a virtual
  constructor is not the runtime type. That is safe here because the only
  question asked of it is "is this a record/interface, which cannot leak" -- a
  question about the named type itself. }
function ConstructedTypeText(const ANode: TTSNode; const ASrc: TBytes): string;
var Recv, Ent: TTSNode; P: Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  Recv:= Default(TTSNode);
  if ANode.NodeType = 'exprDot' then
    Recv:= ANode.ChildByField('lhs')
  else if ANode.NodeType = 'exprCall' then
  begin
    Ent:= ANode.ChildByField('entity');
    if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then Recv:= Ent.ChildByField('lhs');
  end;
  if Recv.IsNull then Exit;
  Result:= Trim(NodeStr(Recv, ASrc));
  { keep the last dotted segment -- the unit qualification is not the type }
  P:= LastDelimiter('.', Result);
  if P > 0 then Result:= Trim(Copy(Result, P + 1, MaxInt));
end;

{ v162 FP-ORM3C -- THE SELF-FREEING THREAD. ORM3 COMMON Pipes.Step2.Threads.pas
  `Worker:= TPipeGreetingThread.Create(..); Worker.Start;` was reported as a leak:
  an ancestor constructor sets FreeOnTerminate := True, so the thread frees
  itself and a Free by the caller would be the bug. Text-level on purpose: the
  question is one assignment inside a constructor body, which no index fact
  carries. A wrong True only SUPPRESSES (the direction this rule is tuned for). }

{ True when one `constructor <AClass>.<Name>` body in AText sets FreeOnTerminate
  := True. A body runs to the next line that starts, in column 1, another
  routine or a unit section. }
function ConstructorSetsFreeOnTerminate(const AText, AClass: string): Boolean;
const
  CStop = '(?im)^(?:(?:constructor|destructor|procedure|function|class|implementation|initialization|finalization)\b|end\.)';
  CSets = '(?i)\bFreeOnTerminate\s*:=\s*True\b';
begin
  Result:= False;
  if (AText = '') or (AClass = '') then Exit;
  for var M in TRegEx.Matches(AText, '(?im)^\s*constructor\s+' + TRegEx.Escape(AClass) + '\s*\.') do
  begin
    var Rest: string:= Copy(AText, M.Index + M.Length, MaxInt);
    var Stop: TMatch:= TRegEx.Match(Rest, CStop);
    if TRegEx.IsMatch(if Stop.Success then Copy(Rest, 1, Stop.Index - 1) else Rest, CSets) then Exit(True);
  end;
end;

{ The first heritage name of `AClass = class(TParent, ..)` in AText; '' when the
  class is not declared there or declares no parent. }
function ClassParentInText(const AText, AClass: string): string;
begin
  var M: TMatch:= TRegEx.Match(AText, '(?i)\b' + TRegEx.Escape(AClass) + '\s*=\s*class\s*\(\s*([A-Za-z_][\w.]*)');
  Result:= if M.Success then M.Groups[1].Value else '';
  if Result.Contains('.') then Result:= Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
end;

{ True when a constructor of ATypeName, or of one of its ancestors, sets
  FreeOnTerminate := True. The unit being linted is searched by text (store-free
  too); with a store, the declaring files of the type and its resolved
  ancestors are searched as well. Bounded: 16 in-unit hops. }
function ConstructedThreadFreesItself(const ATypeName, AUnitText: string;
  const AStore: ISymbolStore; AFileId: Int64): Boolean;
const
  CMaxHops = 16;
begin
  Result:= False;
  if ATypeName = '' then Exit;
  var Cls: string:= ATypeName;
  for var Hop:= 1 to CMaxHops do
  begin
    if ConstructorSetsFreeOnTerminate(AUnitText, Cls) then Exit(True);
    Cls:= ClassParentInText(AUnitText, Cls);
    if Cls = '' then Break;
  end;
  if AStore = nil then Exit;
  for var S in NamedInReach(AStore, AFileId, ATypeName) do
  begin
    if S.Kind <> skClass then Continue;
    var Chain: TArray<TTypeAncestor>:= AStore.GetTransitiveAncestors(S.Id);
    var Own: TTypeAncestor:= Default(TTypeAncestor);
    Own.Name:= S.Name;
    Own.FileId:= S.FileId;
    Own.Resolved:= True;
    for var A in [Own] + Chain do
    begin
      if (not A.Resolved) or (A.FileId <= 0) then Continue;
      var Path: string:= AStore.GetFilePath(A.FileId);
      if (Path = '') or not TFile.Exists(Path) then Continue;
      { ANSI never raises; the search is pure ASCII, so the code page of any
        non-ASCII byte cannot change the answer. }
      var Bytes: TBytes:= TSourceFile.ReadAllBytes(Path);
      var Text: string:= TSourcePage.ByteText(Bytes);
      if ContainsText(Text, 'FreeOnTerminate') and ConstructorSetsFreeOnTerminate(Text, A.Name) then Exit(True); { a cheap look first: few units have the word }
    end;
  end;
end;

{ True when the assignment's TARGET variable also appears among the constructor
  call's arguments -- `Cur := TNode.Create(Cur)`. See the call site for why that
  is a structure-linking idiom rather than an owned allocation. Reuses
  CollectCallArgs so this agrees with the escape lattice by construction instead
  of by a second parse of the same node. }
function SelfLinkedConstruction(const AAssignNode: TTSNode; const ASrc: TBytes;
  const AVars: TRoutineVarTable; ATargetIdx: Integer): Boolean;
var
  CA: TCallArgRef;
begin
  Result := False;
  if ATargetIdx < 0 then Exit;
  for CA in CollectCallArgs(AAssignNode, ASrc, AVars) do
    if CA.VarIdx = ATargetIdx then Exit(True);
end;

{ THE ANCESTRY BRIDGE, for ownership. Same move as Harvest in AstChecks (search
  that file for the phrase): when the PROJECT walk ends on an edge the project
  index could not resolve, the climb continues BY NAME in the LIBRARY index.

  Why neither store alone can answer. `TMyForm = class(TForm)` declared in a
  project unit gives the project index an ancestor edge whose target -- TForm,
  in Vcl.Forms -- it has never seen, so GetTransitiveAncestors stops there and
  IsDescendantOf(TMyForm, TComponent) is False. Asking the LIBRARY index instead
  fails for the opposite reason: TMyForm is not in it. Both answers are False,
  both are honest about their own index, and together they said "not a
  component" about a form. 3 of the 5 object-leak findings on this repo were
  that shape, and every VCL-derived form in every project is a candidate for it.

  The bridge only ever ADDS ownership detection, which only ever SUPPRESSES a
  finding, so the risk it carries is a missed leak rather than a false one. That
  is the direction this rule is already tuned for (see TypeCandidateIds' note:
  "a false suppression costs a missed leak report, a false positive costs the
  rule its credibility"). It is bounded to one hop by construction -- the
  library store resolves its own ancestry internally, so there is nothing for a
  second hop to bridge. }
function DescendsViaSplitChain(const ATypeName: string; const AStore: ISymbolStore;
  AFileId: Int64; const ALibStore: ISymbolStore): Boolean;
var
  Anc: string;
begin
  Result:= False;
  if AStore = nil then Exit;
  { 2.10: without a library the well-known components answer; Create(Self) of a form must not look like a leak }
  for Anc in AStore.UnresolvedAncestorNames(ATypeName, AFileId) do
    if SameText(Anc, 'TComponent') or TKnownClasses.IsComponent(TKnownClasses.Find(AStore, AFileId, Anc))
       or ((ALibStore <> nil) and ALibStore.IsDescendantOf(Anc, 'TComponent', 0)) then Exit(True);
end;

function ConstructorTransfersOwnership(const AConstructorNode: TTSNode; const ASrc: TBytes;  // dl:ok too-many-exit-points@0f60 -- REVIEWED 2026-11-21 SLZ-S04: 11 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain); REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
  const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore = nil; const ADeclaredType: string = ''): Boolean;
var
  Ent, TypeNode, ArgsN, FirstArg: TTSNode;
  TypeName: string;
  OwnerArg: string;

  function NamesClass(const AName: string): Boolean;
  begin
    Result := False;
    for var St: ISymbolStore in [AStore, ALibStore] do
      if St <> nil then
      begin
        var Named: TArray<TSymbol> := St.FindSymbolsByNameAnyCase(AName);
        if St = AStore then Named := InReach(AStore, AFileId, Named);
        for var S: TSymbol in Named do
          if S.Kind = skClass then Exit(True);
      end;
  end;

begin
  Result := False;
  if AConstructorNode.IsNull then Exit;
  { Only the exprCall shape carries an args list (Create(Self) / Create(nil) /
    Create()); the bare exprDot shape (parameterless `TFoo.Create`) has no
    argument to inspect, so it can never be an owner-transfer. }
  if AConstructorNode.NodeType <> 'exprCall' then Exit;
  { STORE-FREE (2026-09-28, converter INBOX 2026-09-24 #2): nothing can prove the
    type is a TComponent, so the ARGUMENT decides, and only the component-owner
    idiom counts -- a first argument of exactly Self / Application / Owner /
    AOwner. `BtnOpen := TButton.Create(Self)` was reported as a leak on every
    store-free lint while the same file was clean with --db. Create(nil), a
    Create(<other variable>) and a parameterless Create stay leak-checked. A wrong
    guess here can only SUPPRESS a finding -- a missed leak, never a false one,
    the direction this rule is tuned for (see DescendsViaSplitChain). }
  if AStore = nil then
  begin
    ArgsN := AConstructorNode.ChildByField('args');
    if ArgsN.IsNull or (ArgsN.NamedChildCount = 0) then Exit;
    FirstArg := ArgsN.NamedChild(0);
    if FirstArg.IsNull then Exit;
    OwnerArg := Trim(NodeText(FirstArg, ASrc)); { NodeText lowercases }
    Exit((OwnerArg = 'self') or (OwnerArg = 'application') or (OwnerArg = 'owner') or (OwnerArg = 'aowner'));
  end;
  Ent := AConstructorNode.ChildByField('entity');
  if Ent.IsNull or (Ent.NodeType <> 'exprDot') then Exit;
  { The constructed type is the lhs of the `TType.Create` dot-expr; take the
    rightmost identifier segment so a qualified `Unit.TType.Create` still
    resolves the bare type name. Original-case text (NodeStr, NOT the
    lowercasing NodeText): the symbol store's exact-name lookup underlying
    IsDescendantOf is case-sensitive on the indexed declaration's casing. }
  TypeNode := Ent.ChildByField('lhs');
  if TypeNode.IsNull then Exit;
  if TypeNode.NodeType = 'exprDot' then TypeNode := TypeNode.ChildByField('rhs');
  TypeName := Trim(NodeStr(TypeNode, ASrc));
  if TypeName = '' then Exit;
  { 2.8 PREC28-B: `Item := GetItemClass.Create(Items)` names no class; the variable's own type is the next best answer }
  if (ADeclaredType <> '') and not NamesClass(TypeName) then TypeName := Trim(ADeclaredType);
  { Is it a TComponent? Ask the PROJECT store first, then the LIBRARY store.

    Both are needed, and neither alone is enough. A project-local component
    (`TMyPanel = class(TPanel)`) is only in the project index; TTimer, TButton and
    every other stock VCL component is only in the library index. Asking the
    project store alone -- which is what this did until 2026-08-13 -- meant
    IsDescendantOf returned False for the entire VCL, ownership was never
    detected, and `Timer := TTimer.Create(Self)` was reported as a leak. That is
    the owner's two-DB model in miniature: the question needs both databases and
    this call site only had one.

    AFileId is meaningful only for the project store (it scopes the lookup to the
    file's own resolution context); the library store is asked with 0, since a
    project file id names nothing in it. }
  if not (AStore.IsDescendantOf(TypeName, 'TComponent', AFileId)
          or ((ALibStore <> nil) and ALibStore.IsDescendantOf(TypeName, 'TComponent', 0))
          or DescendsViaSplitChain(TypeName, AStore, AFileId, ALibStore)
          { 2.8 PREC28-B: a collection item is owned by the collection it is created with }
          or AStore.IsDescendantOf(TypeName, 'TCollectionItem', AFileId)) then
  begin
    { 2.1 TAILS21A (F02): a type NEITHER store declares -- TPanel / TLabel with no
      library index attached -- cannot be proven a TComponent, and it cannot be
      proven NOT one either. That is the store-free case, so it gets the store-free
      answer: the owner idiom (Self / Application / Owner / AOwner) counts. A type
      the index DOES declare and that is not a component stays leak-checked. }
    if (Length(NamedInReach(AStore, AFileId, TypeName)) > 0)
      or ((ALibStore <> nil) and (Length(ALibStore.FindSymbolsByExactName(TypeName)) > 0)) then Exit;
    Exit(ConstructorTransfersOwnership(AConstructorNode, ASrc, nil, AFileId));
  end;
  ArgsN := AConstructorNode.ChildByField('args');
  if ArgsN.IsNull or (ArgsN.NamedChildCount = 0) then Exit; { no AOwner arg at all }
  FirstArg := ArgsN.NamedChild(0);
  if FirstArg.IsNull then Exit;
  { the nil-literal check IS case-insensitive (Pascal keyword) -- NodeText's
    lowercasing is correct and safe here, unlike for the type name above. }
  Result := NodeText(FirstArg, ASrc) <> 'nil';
end;

function ConstructedObjectHasOtherOwner(const ANode: TTSNode; const ASrc: TBytes; const AStore, ALibStore: ISymbolStore;
  AFileId: Int64): Boolean;
begin
  Result:= ExprIsConstructor(ANode, ASrc) and (ConstructorTransfersOwnership(ANode, ASrc, AStore, AFileId, ALibStore)
    or ConstructedThreadFreesItself(ConstructedTypeText(ANode, ASrc), TEncoding.UTF8.GetString(ASrc), AStore, AFileId));
end;

{ True for the Try-pattern: a FUNCTION whose name begins with `Try`.

  `TryXxx(const AInput; out AResult): Boolean` is a universal Delphi idiom in
  which AResult is defined ONLY when the function returns True. Leaving it
  unassigned on the False path is the contract being honoured, not a defect --
  and Delphi zero-initialises `out` parameters on entry regardless, so there is
  no uninitialised read to warn about either. All 7 `out-param-not-set` findings
  on YADF were this exact shape (`ARec`, across several TryParse* helpers).

  Name-based on purpose. The precise test would be "every path that leaves the
  parameter unassigned returns False": UnsetOnlyWhenFalse asks exactly that for
  every other Boolean function (2.6 FLAGFLOW26). The `Try` prefix stays a contract
  of its own, for a Try function whose Result that test cannot follow.

  A `Try`-named PROCEDURE gets no exemption: with no Result there is no
  True/False contract for the caller to key off, so an unassigned `out` really is
  a defect. }
function IsTryStyleFunction(const AProc: TTSNode; const ASrc: TBytes): Boolean;
var
  Hdr, Nm: TTSNode;
  N      : string ;
  DotPos : Integer;
begin
  Result := False;
  if AProc.IsNull then Exit;
  Hdr := AProc.ChildByField('header');
  if Hdr.IsNull then Exit;
  Nm := Hdr.ChildByField('name');
  if Nm.IsNull then Exit;
  N := LowerCase(Trim(NodeStr(Nm, ASrc)));
  { A qualified implementation name (TFoo.TryParse) carries the class prefix. }
  DotPos := LastDelimiter('.', N);
  if DotPos > 0 then N := Copy(N, DotPos + 1, MaxInt);
  Result := (Length(N) > 3) and N.StartsWith('try');  // dl:ok magic-literal@882d -- REVIEWED 2026-11-21 SLZ-S04: literal 3; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
end;

{ A single interface dereference site: the routine-var index of the base
  identifier plus the position of the dereferencing node (the `exprDot` /
  `as`-exprBinary itself, so the finding points at the member access, not the
  whole containing statement). }
type
  TIfaceDeref = record
    VarIdx: Integer;
    Row, Col: Integer;
    Node: TTSNode;
  end;

{ Collect every interface-var dereference under ANode: an `exprDot` whose lhs
  base identifier resolves to an interface-typed routine var (`X.Member`). Recurses into both sides so a chained/nested
  expression (`(X as IBar).Member`, call arguments, rhs of an assignment)
  still surfaces every base-var deref, not just the outermost one. Skips the
  member-name child of an exprDot (kDot rhs) since it is not itself a var read.
  Does not treat a bare identifier reference (a plain copy `Y := X`) as a
  dereference -- callers only see explicit exprDot nodes here.

  Sequencing within `and`/`or` chains: Delphi short-circuit evaluates left to
  right, so the common `Supports(Intf, IFoo, V) and V.Method` idiom assigns V
  (a call-arg def, see CollectReadsAndCallDefs) BEFORE the rhs dereferences it,
  even though both operands are one AST node / one CFG item. ALocallyAssigned
  accumulates such intra-item defs (identifiers whose text names a var made
  Must-assigned by an earlier operand in the SAME `and`/`or` chain) so the rhs
  walk does not re-flag them; it does not touch the caller's real May/Must
  arrays -- it is a same-item, left-to-right refinement only. }
procedure CollectInterfaceDerefs(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable; const AStore: ISymbolStore; AFileId: Int64; AAcc: TList<TIfaceDeref>);
var
  LocallyAssigned: TList<Integer>;

  { Vars this subtree assigns via a call argument (e.g. Supports(.., V)) -- used
    to seed sequencing for the NEXT operand of an enclosing and/or chain. }
  procedure CollectLocalCallDefs(const N: TTSNode);
  var Reads, CallDefs: TList<Integer>;
  begin
    Reads := TList<Integer>.Create;
    CallDefs := TList<Integer>.Create;
    try
      CollectReadsAndCallDefs(N, ASrc, AVars, Reads, CallDefs);
      for var LItem in CallDefs do
        if LocallyAssigned.IndexOf(LItem) < 0 then LocallyAssigned.Add(LItem);
    finally
      Reads.Free;
      CallDefs.Free;
    end;
  end;

  procedure Walk(const N: TTSNode);
  var
    I, VarIdx: Integer; Op, L, R: TTSNode; D: TIfaceDeref; OpText: string;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'exprDot' then
    begin
      L := N.ChildByField('lhs');
      VarIdx := LeftmostBaseVar(L, ASrc, AVars);
      if (VarIdx >= 0) and (LocallyAssigned.IndexOf(VarIdx) < 0)
         and IsInterfaceType(AVars.Get(VarIdx).TypeText, AStore, AFileId) then
      begin
        D.VarIdx := VarIdx;
        D.Row := Integer(N.StartPoint.Row) + 1;
        D.Col := Integer(N.StartPoint.Column) + 1;
        D.Node := N;
        AAcc.Add(D);
      end;
      Walk(L); { the lhs may itself contain other derefs / calls }
      Exit; { skip rhs: it's the member name, not a var read }
    end;
    if N.NodeType = 'exprBinary' then
    begin
      Op := N.ChildByField('operator');
      OpText := '';
      if not Op.IsNull then OpText := LowerCase(Trim(NodeStr(Op, ASrc)));
      if OpText = 'as' then
      begin
        { 2.8 PREC28-B: `X as IFoo` is no dereference. System._IntfCast answers nil for a nil source and raises only for
          a live object without the interface; `(X as IFoo).Go` is reported by the exprDot branch above. }
        Walk(N.ChildByField('lhs'));
        Exit; { rhs is a type reference, not a var read }
      end;
      if (OpText = 'and') or (OpText = 'or') then
      begin
        L := N.ChildByField('lhs');
        R := N.ChildByField('rhs');
        Walk(L);
        CollectLocalCallDefs(L); { seed rhs sequencing: Supports(.., V) and V.Method }
        Walk(R);
        Exit;
      end;
    end;
    for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  LocallyAssigned := TList<Integer>.Create;
  try
    Walk(ANode);
  finally
    LocallyAssigned.Free;
  end;
end;

{ ===== interprocedural object-leak: callee-ownership helpers ===== }

{ Lowercased leftmost-identifier text of an expression (x / x.f / x[i] -> x). }
function BaseIdentText(const N: TTSNode; const ASrc: TBytes): string;
var Cur, Nxt: TTSNode; G: Integer;
begin
  Result := '';
  Cur := N;
  G := 0;
  while (not Cur.IsNull) and (G < 32) do  // dl:ok magic-literal@e006 -- REVIEWED 2026-11-21 SLZ-S04: literal 32; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
  begin
    Inc(G);
    if Cur.NodeType = 'identifier' then Exit(LowerCase(Trim(NodeStr(Cur, ASrc))));
    Nxt := Cur.ChildByField('lhs');
    if Nxt.IsNull then Nxt := Cur.ChildByField('entity');
    if Nxt.IsNull and (Cur.NamedChildCount > 0) then Nxt := Cur.NamedChild(0);
    if Nxt.IsNull then Exit('');
    Cur := Nxt;
  end;
end;

{ True if the lowercased identifier AName appears anywhere in N. }
function ExprMentionsIdent(const N: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var I: Integer;
begin
  Result := False;
  if N.IsNull then Exit;
  if (N.NodeType = 'identifier') and (LowerCase(Trim(NodeStr(N, ASrc))) = AName) then Exit(True);
  for I := 0 to N.NamedChildCount - 1 do
    if ExprMentionsIdent(N.NamedChild(I), AName, ASrc) then Exit(True);
end;

{ True when S contains AWhat at an IDENTIFIER BOUNDARY -- 'l.free' must not be
  found inside 'xl.free'. Cheap left-boundary check; the right side is already
  pinned by the '.' or '(' the caller appends. }
{ Removes whitespace that merely pads punctuation, so a literal match for
  `x.free` survives the column-aligned `x  .Free` style used throughout this
  codebase. Whitespace is dropped only when the run abuts a '.' on either side,
  or directly follows '(' -- never between two identifier characters, so no two
  tokens can be merged into one. See FreedInFinallyBlock for the measurement. }
function TightenPunct(const S: string): string;
var
  I, J   : Integer      ;
  B      : TStringBuilder;
  PrevCh : Char         ;
  NextCh : Char         ;
begin
  B:= TStringBuilder.Create;
  try
    I:= 1;
    while I <= Length(S) do
    begin
      if CharInSet(S[I], [' ', #9]) then
      begin
        J:= I;
        while (J <= Length(S)) and CharInSet(S[J], [' ', #9]) do Inc(J);
        PrevCh:= #0;
        if B.Length > 0 then PrevCh:= B.Chars[B.Length - 1];
        NextCh:= #0;
        if J <= Length(S) then NextCh:= S[J];
        { Drop the run only where it is pure padding around punctuation. }
        if (NextCh <> '.') and (PrevCh <> '.') and (PrevCh <> '(') then
          B.Append(' ');
        I:= J;
      end
      else
      begin
        B.Append(S[I]);
        Inc(I);
      end;
    end;
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  SAME-PREDICATE SUPPRESSION for used-before-assignment.

  The narrow, deliberately-minimal case (INBOX-used-before-assignment...):

      if Profiled then TMark := TStopwatch.GetTimeStamp;
      ...
      if Profiled then Inc(AccRes, TStopwatch.GetTimeStamp - TMark);

  The read of TMark is guarded by the SAME predicate that guarded its
  assignment, so it cannot execute unassigned -- but the lattice carries no
  predicate at all (TDefAsgnVal is just Must/May bit arrays) and the CFG models
  branching purely as edges, so the correlation is invisible to the analysis.
  This is therefore a syntactic AST check at EMISSION time, not a lattice
  extension; the latter would be path-sensitivity.

  SCOPE, AND WHY IT IS THIS SMALL. Only a BARE LOCAL IDENTIFIER predicate, or
  that identifier compared with nil (`X <> nil` / `X = nil`, YADF 2026-11-03,
  NilComparePredicate), is honoured, and only when the assignment sits under a
  textually identical one.
  That is the measured shape and nothing more. Deliberately NOT handled:

    * witness-flag pairs (`if C then begin X := ..; HaveX := True end;
      if HaveX then Use(X)`) -- the predicates differ, so proving that one
      implies the other needs a pairing argument, and ANY GAP in that argument
      SUPPRESSES A TRUE POSITIVE. Wrong failure direction for this rule.
    * `if not F` forms, else-arms, case, and loop-crossing guards.
    * arrays/records only ever element-written -- a granularity problem that no
      predicate check can reach.

  A compound or call-bearing predicate is rejected outright: `if Ready(X) then`
  twice is not a guarantee that the second call returns what the first did.
  --------------------------------------------------------------------------- }

{ The bare local identifier a THEN-branch is guarded by, '' for anything else.
  Anything with a call, a dot, an index or an operator is refused -- only a
  simple identifier can be compared textually and still mean the same thing at
  two different points in the routine. }
{ `X <> nil` / `X = nil` (either operand order) with X a bare local identifier,
  normalised to 'x#<>nil' / 'x#=nil'; '' for anything else. YADF FP 2026-11-03
  (`if View <> nil then` twice, DLTester DLT.T4ds1.FlowNilGuardPredicate): a comparison of
  ONE variable with the constant nil means the same thing at two points exactly
  when that variable is not rewritten in between -- the same argument, and the
  same AssignedInRange check, as a bare boolean predicate. The variable is the
  part before '#' (GuardVarOf). `=` and `<>` stay distinct tokens: the two are
  opposite predicates and must never pair. }
function NilComparePredicate(const ACond: TTSNode; const ASrc: TBytes): string;
var
  Op, L, R: TTSNode;
  OpText  : string ;
begin
  Result := '';
  if ACond.IsNull then Exit;
  if ACond.NodeType = 'exprCall' then { 2.8 PREC28-B: Assigned(X) is X <> nil }
  begin
    if not SameText(Trim(NodeStr(ACond.ChildByField('entity'), ASrc)), 'Assigned') then Exit;
    L := ACond.ChildByField('args');
    if not L.IsNull and (L.NamedChildCount = 1) and (L.NamedChild(0).NodeType = 'identifier') then
      Result := LowerCase(Trim(NodeStr(L.NamedChild(0), ASrc))) + '#<>nil';
    Exit;
  end;
  if ACond.NodeType <> 'exprBinary' then Exit;
  Op := ACond.ChildByField('operator');
  if Op.IsNull then Exit;
  OpText := Trim(NodeStr(Op, ASrc));
  if (OpText <> '<>') and (OpText <> '=') then Exit;
  L := ACond.ChildByField('lhs');
  R := ACond.ChildByField('rhs');
  if L.IsNull or R.IsNull then Exit;
  if SameText(Trim(NodeStr(L, ASrc)), 'nil') then
  begin
    var T: TTSNode := L;
    L := R;
    R := T;
  end;
  if (L.NodeType = 'identifier') and SameText(Trim(NodeStr(R, ASrc)), 'nil') then
    Exit(LowerCase(Trim(NodeStr(L, ASrc))) + '#' + OpText + 'nil');
  { 2.8 PREC28-B: `if DC = 0 then BeginPaint(..)` .. `if DC = 0 then EndPaint(..)`: a number is as constant as nil }
  if (L.NodeType = 'identifier') and (R.NodeType = 'literalNumber') then
    Result := LowerCase(Trim(NodeStr(L, ASrc))) + '#' + OpText + LowerCase(Trim(NodeStr(R, ASrc)));
end;

{ The predicate VARIABLE of a signed guard token: '+view#<>nil' -> 'view',
  '-p' -> 'p'. AssignedInRange must be handed this, never the token. }
function GuardVarOf(const AToken: string): string;
var
  P: Integer;
begin
  Result := Copy(AToken, 2, MaxInt);
  P := Pos('#', Result);
  if P > 0 then Result := Copy(Result, 1, P - 1);
end;

{ 2.8 PREC28-B: the names a guard token looks at; every one must keep its value for two equal tokens to mean the same. }
function GuardNames(const AToken: string): TArray<string>;
const
  GUARD_WORDS: array[0..10] of string = ('case', 'and', 'or', 'xor', 'not', 'in', 'nil', 'true', 'false', 'div', 'mod');
begin
  Result := nil;
  for var M: TMatch in TRegEx.Matches(AToken, '[a-z_][\w.]*') do
    if not MatchText(M.Value, GUARD_WORDS) then Result := Result + [M.Value];
end;

{ 2.8 PREC28-B: a condition without a call, as text (`(akind=ktwo)`, `aonand(acount>3)`): two equal texts give the same
  answer while its names keep their values. A cursor test (Q.Eof) changes by itself, so it is refused; '' then. }
function PlainConditionText(const ACond: TTSNode; const ASrc: TBytes): string;

  function HasCall(const N: TTSNode): Boolean;
  begin
    if (N.NodeType = 'exprCall') or (N.NodeType = 'exprDeref') or (N.NodeType = 'exprSubscript') then Exit(True);
    Result := False;
    for var K: Integer := 0 to N.NamedChildCount - 1 do
      if HasCall(N.NamedChild(K)) then Exit(True);
  end;

begin
  Result := '';
  if ACond.IsNull or HasCall(ACond) then Exit;
  Result := Trim(TRegEx.Replace(LowerCase(NodeStr(ACond, ASrc)), '\s+', ' '));
  if TRegEx.IsMatch(Result, '\.(eof|bof|state|modified|terminated|count|position)\b|[{/]') then Result := '';
end;

{ 2.8 PREC28-B: `case K of 1: ..` twice: the arm with the same labels of a case over the same selector. SizeOf(T) and
  GetTypeKind(T) are constants. }
function CaseArmToken(const ACase, AArm: TTSNode; const ASrc: TBytes): string;
begin
  Result := '';
  if AArm.NodeType <> 'caseCase' then Exit;
  for var K: Integer := 0 to ACase.NamedChildCount - 1 do
  begin
    var Sel: TTSNode := ACase.NamedChild(K);
    if Sel.NodeType.StartsWith('k') then Continue;
    var T: string := PlainConditionText(Sel, ASrc);
    if (T = '') and TRegEx.IsMatch(NodeStr(Sel, ASrc), '^(SizeOf|GetTypeKind)\(\w+\)$', [roIgnoreCase]) then T := LowerCase(NodeStr(Sel, ASrc));
    if T <> '' then Result := '+case ' + T + ' = ' + LowerCase(NodeStr(AArm.ChildByField('label'), ASrc));
    Exit;
  end;
end;

function GuardToken(const AIf, AChild: TTSNode; const ASrc: TBytes): string;
var
  I, CondIx, ThenIx, ElseIx: Integer;
  C, Cond                  : TTSNode;
begin
  Result := '';
  if AIf.IsNull then Exit;
  if AIf.NodeType = 'case' then Exit(CaseArmToken(AIf, AChild, ASrc));
  { 'ifElse' is the grammar's spelling of the WITH-ELSE form -- a third node
    type, not an 'if' with an extra child (INBOX-then-guard-blind-to-ifelse;
    fifth member of the "node name the grammar spells differently than assumed"
    family, after kAt/exprIf/kVar/typerefTpl). Refusing it meant the
    suppression below could never fire for ANY if..then..else, so two
    textually equivalent programs got different answers. The else-arm
    containment check below already rejects a child sitting in the else arm --
    that arm is guarded by the NEGATION -- so accepting the node type is the
    whole fix. Because this widens a SUPPRESSION (removes findings), it was
    gated on measurement: see the widening note in
    run_flow_same_predicate_guard.ps1 for the counts and the per-site check. }
  { 2.8 PREC28-B: `if Assigned(N) then R := ..; while Assigned(N) do Use(R)`: the body of a while runs under its test }
  if (AIf.NodeType <> 'if') and (AIf.NodeType <> 'exprIf')
     and (AIf.NodeType <> 'ifElse') and (AIf.NodeType <> 'while') then Exit;
  { Children are POSITIONAL (kIf, cond, kThen, then, kElse, else) -- exprIf
    exposes no 'then'/'else' fields, which is why this indexes rather than
    calling ChildByField. Same lesson as MaxNest in AstChecks. }
  CondIx := -1;
  ThenIx := -1;
  ElseIx := -1;
  for I := 0 to AIf.ChildCount - 1 do
  begin
    C := AIf.Child(I);
    if      (C.NodeType = 'kIf') or (C.NodeType = 'kWhile') then CondIx := I + 1
    else if (C.NodeType = 'kThen') or (C.NodeType = 'kDo') then ThenIx := I + 1
    else if C.NodeType = 'kElse' then ElseIx := I + 1;
  end;
  if (CondIx < 0) or (ThenIx < 0) or (CondIx >= AIf.ChildCount) or (ThenIx >= AIf.ChildCount) then Exit;
  if IsElseOfCase(AIf) then ElseIx := -1;
  { WHICH ARM, rather than "the THEN arm or nothing".

    C4: this used to refuse an else-arm child outright, reasoning that such a
    child is "guarded by the NEGATION". That is true, and it is not a reason to
    refuse -- it is a reason to RECORD THE POLARITY. Two positions both in the
    ELSE arm of one predicate are exactly as correlated as two in the then arm.

    DataCopy's real shape is that one, and it is why the FP survived a
    suppression that had shipped since v1.4.0-alpha: LPlan is assigned in the
    else arm of `if LWasNew then ... else ...` and read, later, in the else arm
    of the same predicate. The backlog paraphrase ("assigned in one branch and
    read in a branch guarded by the SAME condition") was polarity-inverted
    relative to the field code, which is why reading the source mattered.

    The token carries the sign -- '+name' for the then arm, '-name' for the else
    arm -- so matching stays a plain string compare AND a then-arm assignment can
    never excuse an else-arm read. That pairing is a genuine
    used-before-assignment and goes on being reported; it is the positive control
    in DLTester DLT.T4ds1.FlowCorrelatedElseArms. }
  var InThen: Boolean := (AChild.StartByte >= AIf.Child(ThenIx).StartByte)
                     and (AChild.EndByte   <= AIf.Child(ThenIx).EndByte  );
  var InElse: Boolean := False;
  if (ElseIx >= 0) and (ElseIx < AIf.ChildCount) then
    InElse := (AChild.StartByte >= AIf.Child(ElseIx).StartByte)
          and (AChild.EndByte   <= AIf.Child(ElseIx).EndByte  );
  { The two refusals are one test, and neither arm falls out as Result = '',
    rather than as a third Exit: this routine is a guard-clause chain already
    sitting at the too-many-exit-points limit, and adding polarity must not
    spend the budget. }
  Cond := AIf.Child(CondIx);
  { 2.8 PREC28-B: (C) is C, and `not C` is C with the arms changed over }
  while not Cond.IsNull do
    if (Cond.NodeType = 'exprParens') and (Cond.NamedChildCount = 1) then
      Cond := Cond.NamedChild(0)
    else if (Cond.NodeType = 'exprUnary') and TRegEx.IsMatch(NodeStr(Cond, ASrc), '^not\b', [roIgnoreCase]) then  // dl:ok regex-created-in-loop@10cb -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
    begin
      Cond := Cond.NamedChild(Cond.NamedChildCount - 1);
      var Swapped: Boolean := InThen;
      InThen := InElse;
      InElse := Swapped;
    end
    else
      Break;
  var Pred: string := NilComparePredicate(Cond, ASrc);
  if (Pred = '') and (not Cond.IsNull) and (Cond.NodeType = 'identifier') then
    Pred := LowerCase(Trim(NodeStr(Cond, ASrc)));
  if (Pred = '') and not Cond.IsNull then Pred := PlainConditionText(Cond, ASrc);
  if Pred = '' then Exit; { a call }
  if      InThen then Result := '+' + Pred
  else if InElse then Result := '-' + Pred;
end;

{ Collects the signed guard tokens governing ANode ('+name' then-arm,'-name'
  else-arm), innermost first,
  stopping at ARoutine. }
procedure CollectGuardTokens(const ANode, ARoutine: TTSNode; const ASrc: TBytes;
  AAcc: TList<string>);
var
  Cur, Par: TTSNode;
  G       : string ;
begin
  Cur := ANode;
  while True do
  begin
    Par := Cur.Parent;
    if Par.IsNull then Break;
    G := GuardToken(Par, Cur, ASrc);
    if G <> '' then AAcc.Add(G);
    if Par.StartByte = ARoutine.StartByte then Break;
    Cur := Par;
  end;
end;

{ True when AName is assigned anywhere in the byte range (AFrom, ATo). Used to
  refuse the suppression when the predicate variable itself is rewritten between
  the guarded assignment and the guarded read -- the one way two textually equal
  predicates can denote different values. }
function AssignedInRange(const ANode: TTSNode; const ASrc: TBytes;
  const AName: string; AFrom, ATo: Integer): Boolean;
var
  I  : Integer;
  Lhs: TTSNode;
begin
  Result := False;
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'assignment' then
  begin
    Lhs := ANode.ChildByField('lhs');
    if (not Lhs.IsNull)
       and (Integer(ANode.StartByte) > AFrom) and (Integer(ANode.StartByte) < ATo)
       and SameText(Trim(NodeStr(Lhs, ASrc)), AName) then Exit(True);
  end;
  for I := 0 to ANode.NamedChildCount - 1 do
    if AssignedInRange(ANode.NamedChild(I), ASrc, AName, AFrom, ATo) then Exit(True);
end;

{ 2.9 W52: a call between AFrom and ATo changes the plain variable AName: Inc(N), Readln(N), or a routine known to take it as
  a var or out parameter. A routine nobody knows is not counted. }
function ChangedByCall(const ANode: TTSNode; const ASrc: TBytes; const AName: string; AFrom, ATo: Integer;
  const AMode: TParamModeLookup): Boolean;
begin
  Result := False;
  if ANode.NodeType = 'exprCall' then
  begin
    var Callee: TTSNode := ANode.ChildByField('entity');
    var Args: TTSNode := ANode.ChildByField('args');
    if (Integer(ANode.StartByte) > AFrom) and (Integer(ANode.EndByte) <= ATo) and (Callee.NodeType = 'identifier') and not Args.IsNull
       and not MatchText(NodeStr(Callee, ASrc), ['Assigned', 'SizeOf', 'High', 'Low', 'Length']) then
      for var K: Integer := 0 to Args.NamedChildCount - 1 do
        if (Args.NamedChild(K).NodeType = 'identifier') and SameText(NodeStr(Args.NamedChild(K), ASrc), AName)
           and (MatchText(NodeStr(Callee, ASrc), ['Inc', 'Dec', 'Read', 'Readln'])
             or (Assigned(AMode) and (AMode(NodeStr(Callee, ASrc), K) in [pmVar, pmOut]))) then Exit(True);
  end;
  for var I: Integer := 0 to ANode.NamedChildCount - 1 do
    if ChangedByCall(ANode.NamedChild(I), ASrc, AName, AFrom, ATo, AMode) then Exit(True);
end;

{ 2.9 W52: the interface AVar is set at ADeref although not every way sets it, because a flag keeps the other ways out:
    try M := Open; Bad := not Assigned(M); except Bad := True; end; if Bad then Continue; M.Save;
  or if not Bad then M.Save;
  The store is a statement of the try part itself, the handler takes every exception and sets the flag, and nothing sets the
  flag again before the test.
  The flag may also say that all went well: Ok := Succeeded(Make(1, M)); .. if Ok then M.Save; }
function SetUnlessFlagged(const ADeref, ARoutine: TTSNode; const ASrc: TBytes; const AVar: string): Boolean;

  function CodeOf(const N: TTSNode): string;
  begin
    Result := TRegEx.Replace(WithoutCommentsAndTexts(NodeStr(N, ASrc)), '\s+', ' ').Trim;
  end;

  { try X := ..; except AFlag := True; end }
  function FlagsFailure(const ATry: TTSNode; const AFlag: string): Boolean;
  begin
    if (ATry.NodeType <> 'try') or ATry.ChildByField('try').IsNull then Exit(False);
    var IsSet: Boolean := False;
    var Part: TTSNode := ATry.ChildByField('try');
    for var K: Integer := 0 to Part.NamedChildCount - 1 do
      if TRegEx.IsMatch(CodeOf(Part.NamedChild(K)), '^' + TRegEx.Escape(AVar) + ' ?:=', [roIgnoreCase]) then IsSet := True;
    Result := IsSet and TRegEx.IsMatch(CodeOf(ATry), '\bexcept (?:on (?:\w+ ?: ?)?Exception do (?:begin )?)?' + TRegEx.Escape(AFlag) + ' ?:= ?True ?;[^;]*$|\bexcept ' + TRegEx.Escape(AFlag) + ' ?:= ?True ?;', [roIgnoreCase]);
  end;

  { ACond can only be True when the routine it asks has answered for AVar: Supports(X, IDoc, AVar) and .. }
  function AnswersFor(const ACond: string): Boolean;
  begin
    var Outside: string := ACond;  { what stands in the brackets of a call is no part of the condition }
    var Inner: TRegEx := TRegEx.Create('(?<=\w) ?\([^()]*\)');
    while Inner.IsMatch(Outside) do Outside := Inner.Replace(Outside, '');
    Result := not TRegEx.IsMatch(Outside, '\b(?:or|xor|not)\b|<>|=|;', [roIgnoreCase])
      and TRegEx.IsMatch(ACond, '\b(?:Supports|Succeeded) ?\((?:.*[,(])? ?[^()]*, ?' + TRegEx.Escape(AVar) + ' ?\)', [roIgnoreCase]);
  end;

  { What stands before the test `if AGood then`, read upwards: the store that makes AGood True only after AVar was set. }
  function GoodSaysSet(const ATest: TTSNode; const AGood: string): Boolean;
  begin
    Result := False;
    if not MatchStr(ATest.Parent.NodeType, ['block', 'statements', 'try']) then Exit;
    var G: string := TRegEx.Escape(AGood);
    var Plain  : TRegEx := TRegEx.Create('^(if ' + G + ' then (?:begin )?)?' + G + ' ?:= ?([^;]*?) ?;?(?: end)? ?;?$', [roIgnoreCase]);
    var Trying : TRegEx := TRegEx.Create('^(try) ' + G + ' ?:= ?([^;]*?) ?; ?except (?:on (?:\w+ ?: ?)?Exception do )?' + G + ' ?:= ?False ?;? ?end ?;?$', [roIgnoreCase]);
    var Changes: TRegEx := TRegEx.Create('(?<![\w.])' + G + ' ?:=|[,(] ?' + G + ' ?[,)]', [roIgnoreCase]);
    var Before: TTSNode := ATest.PrevNamedSibling;
    while not Before.IsNull do
    begin
      var Code: string := CodeOf(Before);
      var Store: TMatch := Plain.Match(Code);
      if not Store.Success then Store := Trying.Match(Code);
      if Store.Success then
      begin
        if AnswersFor(Store.Groups[2].Value) then Exit(True);
        if not StartsText('if', Store.Groups[1].Value) then Exit;  { only `if Ok then Ok := ..` leaves what Ok said before }
      end
      else if Changes.IsMatch(Code) then Exit;
      Before := Before.PrevNamedSibling;
    end;
  end;

begin
  Result := False;
  var IfNot : TRegEx := TRegEx.Create('^if not (\w+) then\b', [roIgnoreCase]);
  var IfGood: TRegEx := TRegEx.Create('^if (\w+) then\b', [roIgnoreCase]);
  var IfBad : TRegEx := TRegEx.Create('^if (\w+) then (?:begin )?(?:Continue|Exit|Break|raise\b[^;]*) ?;?(?: end)? ?;?$', [roIgnoreCase]);
  var Child: TTSNode := ADeref;
  while not Child.IsNull and not (Child = ARoutine) do  // dl:ok nonminimal-bool@ba12 -- TTSNode declares Equal only, no NotEqual
  begin
    var Flag: string := '';
    if MatchStr(Child.NodeType, ['if', 'ifElse']) then
    begin
      var Other: TTSNode := OwnElse(Child);
      var Cond: TMatch := IfNot.Match(CodeOf(Child));
      if Cond.Success and (Other.IsNull or (ADeref.StartByte < Other.StartByte)) then Flag := Cond.Groups[1].Value;
      var Good: TMatch := IfGood.Match(CodeOf(Child));
      if Good.Success and (Other.IsNull or (ADeref.StartByte < Other.StartByte)) and GoodSaysSet(Child, Good.Groups[1].Value) then Exit(True);
    end;
    var Before: TTSNode := Child.PrevNamedSibling;
    while not Before.IsNull and MatchStr(Child.Parent.NodeType, ['block', 'statements', 'try']) do
    begin
      var Code: string := CodeOf(Before);
      if Flag = '' then
      begin
        var Leaves: TMatch := IfBad.Match(Code);
        if Leaves.Success then Flag := Leaves.Groups[1].Value;
      end
      else if FlagsFailure(Before, Flag) then Exit(True)
      else if TRegEx.IsMatch(Code, '(?<![\w.])' + TRegEx.Escape(Flag) + ' ?:=', [roIgnoreCase]) then Flag := '';
      Before := Before.PrevNamedSibling;
    end;
    Child := Child.Parent;
  end;
end;

{ True when AVar has an assignment EARLIER in the routine that is governed by
  exactly one of AGuards, and that guard variable is not rewritten in between. }
function AssignedUnderSameGuard(const ANode, ARoutine: TTSNode; const ASrc: TBytes;
  const AVar: string; AReadStart: Integer; AGuards: TList<string>; const AMode: TParamModeLookup): Boolean;
var
  I    : Integer;
  Own  : string ;
  Cur  : TTSNode;

  function Rewritten(const AToken: string): Boolean;
  begin
    Result := False;
    for var Nm: string in GuardNames(AToken) do
      if AssignedInRange(ARoutine, ASrc, Nm, Integer(ANode.EndByte), AReadStart)
         or ChangedByCall(ARoutine, ASrc, Nm, Integer(ANode.EndByte), AReadStart, AMode) then Exit(True);
  end;

  { AStmt runs only sometimes and does not fill AVar in every case: a test, a loop or a case arm between the filling
    statement and the guard. An if with else that names AVar as a target in both arms does fill it. }
  function MaySkip(const AStmt, AChild: TTSNode): Boolean;
  begin
    { the condition itself always runs: if not Open(H) then Exit }
    if (AStmt.NodeType.StartsWith('if') or (AStmt.NodeType = 'while')) and (AStmt.NamedChildCount > 1)
       and (AChild.EndByte <= AStmt.NamedChild(1).EndByte) then Exit(False);
    Result := MatchStr(AStmt.NodeType, ['if', 'while', 'for', 'case']);
    if AStmt.NodeType = 'ifElse' then
      Result := TRegEx.Matches(NodeStr(AStmt, ASrc), '\b' + TRegEx.Escape(AVar) + '\s*:=', [roIgnoreCase]).Count < 2;
  end;

  { ANode fills AVar: it assigns it, or it is a call that is handed the bare name (a by-value argument is a read of
    its own and reported there; the caller asks only for a variable that some path does fill). }
  function Fills: Boolean;
  begin
    if ANode.NodeType = 'assignment' then
    begin
      var Lhs: TTSNode := ANode.ChildByField('lhs');
      Exit((not Lhs.IsNull) and SameText(Trim(NodeStr(Lhs, ASrc)), AVar));
    end;
    Result := False;
    if ANode.NodeType <> 'exprCall' then Exit;
    var Args: TTSNode := ANode.ChildByField('args');
    if Args.IsNull then Exit;
    for var K: Integer := 0 to Args.NamedChildCount - 1 do
      if (Args.NamedChild(K).NodeType = 'identifier') and SameText(NodeStr(Args.NamedChild(K), ASrc), AVar) then Exit(True);
  end;

begin
  Result := False;
  if ANode.IsNull then Exit;
  if (ANode.NodeType = 'assignment') or (ANode.NodeType = 'exprCall') then
  begin
    if (Integer(ANode.EndByte) <= AReadStart) and Fills then
    begin
      { 2.8 PREC28-B: only a guard that ENDS above the read pairs with a guard of the read. One if around both says
        nothing: if S <> 0 then begin if R = M then H := 1; Use(H) end.
        The token match must keep the SIGN -- an assignment in the then arm does not excuse a read in the else arm --
        while AssignedInRange asks about the predicate VARIABLE and must be handed the bare name with the sign
        stripped. Passing the token there would look for a local literally called '+lwasnew', never find one, and
        silently disable the "was the predicate rewritten in between?" safety check that makes this suppression sound. }
      Cur := ANode;
      var Skipped: Boolean := False;
      while not Cur.Parent.IsNull and (Cur.StartByte <> ARoutine.StartByte) do
      begin
        Own := if Integer(Cur.Parent.EndByte) <= AReadStart then GuardToken(Cur.Parent, Cur, ASrc) else '';
        if (Own <> '') and (AGuards.IndexOf(Own) >= 0)
           and not Rewritten(Own)
           { 2.8 PREC28-B: the wider tokens (a comparison, a path, a case arm) ask for a filling the guard alone decides }
           and not (Skipped and TRegEx.IsMatch(Own, '[ .(]')) then  // dl:ok regex-created-in-loop@91c9 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
          Exit(True);
        Skipped := Skipped or MaySkip(Cur.Parent, Cur);
        Cur := Cur.Parent;
      end;
    end;
  end;
  for I := 0 to ANode.NamedChildCount - 1 do
    if AssignedUnderSameGuard(ANode.NamedChild(I), ARoutine, ASrc, AVar, AReadStart, AGuards, AMode) then Exit(True);
end;

{ The name of a WITNESS FLAG that plausibly guards a read of AVar, or ''.

  Loose sibling of AssignedUnderSameGuard. That function demands the read's
  guard and the assignment's guard be the SAME predicate, and SUPPRESSES when
  they are. This one asks a strictly weaker question: is one of the read's
  guards a boolean flag set to literal True in the SAME BLOCK that assigns AVar?

      if C then begin X := ..; HaveX := True; end;
      ...
      if HaveX then Use(X);           <- HaveX is the witness flag

  IT MUST NEVER BE USED TO SUPPRESS, and the caller only tiers on it. A Fable
  analysis (2026-08-26) produced three Pascal counter-examples in which a
  pairing argument of exactly this shape holds and X is still genuinely
  unassigned:

    * the flag itself is never initialised, so on the else-path it is stack
      garbage and can read True;
    * the flag is set by a NON-LITERAL write (`HaveX := HaveX or Retry`), which
      no `:= True` site scan can see;
    * the flag is set from a NESTED routine, where "in the same block" has no
      meaning at all.

  So an airtight pairing needs roughly six clauses, and every clause omitted
  SUPPRESSES A TRUE POSITIVE -- the failure direction the SAME-PREDICATE
  SUPPRESSION block refuses in writing, on a rule that is now ERROR severity.
  Tiering bounds the cost of a gap in THIS classifier at one severity level
  instead: the finding survives, lint-all still counts it, and the message names
  the flag so a human can check the pairing in seconds.

  Pinned by DLTester DLT.T3s11.WitnessFlagTiering, whose controls assert
  that a NON-witness read stays at warning and a DEFINITE read stays an error. }
function WitnessFlagForRead(const ANode, ARoutine: TTSNode; const ASrc: TBytes;
  const AVar: string; AReadStart: Integer; AGuards: TList<string>): string;

  { Nearest enclosing `block`, or null. Bounded so a malformed tree cannot spin. }
  function EnclosingBlock(const N: TTSNode): TTSNode;
  var
    Cur: TTSNode;
    Hop: Integer;
  begin
    Result := Default(TTSNode);
    Cur    := N;
    Hop    := 0;
    while (not Cur.IsNull) and (Hop < 64) do  // dl:ok magic-literal@1020 -- REVIEWED 2026-11-21 SLZ-S04: literal 64; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    begin
      if Cur.NodeType = 'block' then Exit(Cur);
      if Cur.StartByte = ARoutine.StartByte then Break;
      Cur := Cur.Parent;
      Inc(Hop);
    end;
  end;

  { `G := True` for some G in AGuards anywhere inside ABlock -> G, else ''. }
  function FlagSetTrueIn(const ABlock: TTSNode): string;
  var
    I       : Integer;
    Lhs, Rhs: TTSNode;
    Nm      : string ;
  begin
    Result := '';
    if ABlock.IsNull then Exit;
    if ABlock.NodeType = 'assignment' then
    begin
      Lhs := ABlock.ChildByField('lhs');
      Rhs := ABlock.ChildByField('rhs');
      if (not Lhs.IsNull) and (not Rhs.IsNull) and (Lhs.NodeType = 'identifier') then
      begin
        Nm := LowerCase(Trim(NodeStr(Lhs, ASrc)));
        { AGuards holds lowercased SIGNED tokens (GuardToken lowercases the name
          and prefixes '+' for a then-arm position, '-' for an else-arm one), so
          Nm is lowercased to match; the literal test uses SameText rather than
          another LowerCase allocation.

          C4: '+' EXPLICITLY, not a sign-stripping compare. The witness form this
          recognises is `if HaveX then Use(X)`, whose read sits in the THEN arm,
          so '+' is the token it produced before polarity existed and matching it
          alone keeps this path's behaviour byte-identical to what shipped. An
          else-arm witness may well be sound too, but widening a TIERING rule is
          a separate decision with its own measurement, and doing it silently
          here as a side effect of the suppression fix is exactly how an
          unreviewed behaviour change gets in. }
        if (AGuards.IndexOf('+' + Nm) >= 0)
           and SameText(Trim(NodeStr(Rhs, ASrc)), 'True') then Exit(Nm);
      end;
    end;
    for I := 0 to ABlock.NamedChildCount - 1 do
    begin
      Result := FlagSetTrueIn(ABlock.NamedChild(I));
      if Result <> '' then Exit;
    end;
  end;

var
  I  : Integer;
  Lhs: TTSNode;
  Blk: TTSNode;
begin
  Result := '';
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'assignment' then
  begin
    Lhs := ANode.ChildByField('lhs');
    if (not Lhs.IsNull) and (Integer(ANode.StartByte) < AReadStart)
       and SameText(Trim(NodeStr(Lhs, ASrc)), AVar) then
    begin
      Blk := EnclosingBlock(ANode);
      if not Blk.IsNull then
      begin
        Result := FlagSetTrueIn(Blk);
        if Result <> '' then Exit;
      end;
    end;
  end;
  for I := 0 to ANode.NamedChildCount - 1 do
  begin
    Result := WitnessFlagForRead(ANode.NamedChild(I), ARoutine, ASrc, AVar, AReadStart, AGuards);
    if Result <> '' then Exit;
  end;
end;

{ The operator node type of an exprBinary / exprUnary ('kAnd', 'kNot', ...), or ''. }
function WitnessOpType(const N: TTSNode): string;
var
  O: TTSNode;
begin
  Result := '';
  if N.IsNull then Exit;
  O := N.ChildByField('operator');
  if not O.IsNull then Result := O.NodeType;
end;

{ Adds '+flag' for every bare identifier that is KNOWN TRUE when ACond evaluates
  to (not ANegate): the conjuncts of an `and`, the negated disjuncts of an `or`
  taken false, through `not` and parentheses. Anything else adds nothing. }
procedure TrueFlagsOf(const ACond: TTSNode; const ASrc: TBytes; ANegate: Boolean; AAcc: TList<string>);
var
  E : TTSNode;
  Op: string ;
begin
  E := ACond;
  while (not E.IsNull) and (E.NodeType = 'exprParens') and (E.NamedChildCount = 1) do E := E.NamedChild(0);
  if E.IsNull then Exit;
  if E.NodeType = 'identifier' then
  begin
    if not ANegate then AAcc.Add('+' + LowerCase(Trim(NodeStr(E, ASrc))));
  end
  else if (E.NodeType = 'exprUnary') and (WitnessOpType(E) = 'kNot') then
    TrueFlagsOf(E.ChildByField('operand'), ASrc, not ANegate, AAcc)
  else if E.NodeType = 'exprBinary' then
  begin
    Op := WitnessOpType(E);
    if ((Op = 'kAnd') and not ANegate) or ((Op = 'kOr') and ANegate) then
    begin
      TrueFlagsOf(E.ChildByField('lhs'), ASrc, ANegate, AAcc);
      TrueFlagsOf(E.ChildByField('rhs'), ASrc, ANegate, AAcc);
    end;
  end;
end;

{ True when AStmt never falls through: `Exit`, `Exit(V)`, `Continue`, `Break`,
  `raise`, or a begin..end / statement list whose LAST statement is one of those. }
function IsDivertStmt(const AStmt: TTSNode; const ASrc: TBytes): Boolean;
var
  C: TTSNode;
  I: Integer;
  K: string ;
begin
  Result := False;
  if AStmt.IsNull then Exit;
  K := AStmt.NodeType;
  if K = 'raise' then Exit(True);
  if (K = 'block') or (K = 'statements') then
  begin
    for I := AStmt.NamedChildCount - 1 downto 0 do
    begin
      C := AStmt.NamedChild(I);
      if (C.NodeType = 'comment') or (C.NodeType = 'kEnd') or (C.NodeType = 'kBegin') then Continue;
      Exit(IsDivertStmt(C, ASrc));
    end;
    Exit;
  end;
  C := AStmt;
  if (K = 'statement') and (C.NamedChildCount > 0) then C := C.NamedChild(0);
  if C.NodeType = 'exprCall' then C := C.ChildByField('entity');
  if C.IsNull or (C.NodeType <> 'identifier') then Exit;
  K := LowerCase(Trim(NodeStr(C, ASrc)));
  Result := (K = 'exit') or (K = 'continue') or (K = 'break');
end;

{ The positional cond / then / else children of an if, ifElse or exprIf
  (exprIf exposes no fields -- see GuardToken). False when AIf is not one. }
function IfArms(const AIf: TTSNode; out ACond, AThen, AElse: TTSNode): Boolean;
var
  I, CondIx, ThenIx, ElseIx: Integer;
  K                        : string ;
begin
  ACond := Default(TTSNode);
  AThen := Default(TTSNode);
  AElse := Default(TTSNode);
  K := AIf.NodeType;
  Result := (K = 'if') or (K = 'ifElse') or (K = 'exprIf');
  if not Result then Exit;
  CondIx := -1;
  ThenIx := -1;
  ElseIx := -1;
  for I := 0 to AIf.ChildCount - 1 do
  begin
    K := AIf.Child(I).NodeType;
    if      K = 'kIf'   then CondIx := I + 1
    else if K = 'kThen' then ThenIx := I + 1
    else if K = 'kElse' then ElseIx := I + 1;
  end;
  if (CondIx >= 0) and (CondIx < AIf.ChildCount) then ACond := AIf.Child(CondIx);
  if (ThenIx >= 0) and (ThenIx < AIf.ChildCount) then AThen := AIf.Child(ThenIx);
  if (ElseIx >= 0) and (ElseIx < AIf.ChildCount) then AElse := AIf.Child(ElseIx);
end;

function NodeWithin(const AInner, AOuter: TTSNode): Boolean;
begin
  Result := (not AOuter.IsNull) and (AInner.StartByte >= AOuter.StartByte) and (AInner.EndByte <= AOuter.EndByte);
end;

{ 1.52.1 SLZ-RULE2 (self-LoopZero: 16 of 23 used-before-assignment findings).
  The '+flag' tokens of every boolean flag that DOMINATES the read ANode as True,
  beyond the bare `if F then` form CollectGuardTokens sees:

    * `F and (.. X ..)`       -- the rhs of `and` runs only when the lhs is True;
    * `(not F) or (.. X ..)`  -- the rhs of `or` runs only when the lhs is False;
    * `if A and F then X`     -- every conjunct of a then-arm's condition, and the
                                 negated disjuncts of an else-arm's;
    * `if not F then Exit; X` -- an earlier statement of the same block or
                                 statement list whose then-arm never falls through
                                 (Exit / Continue / Break / raise).

  Each is domination by construction, which is what clause 6 of
  WitnessPairingProven needs (its header names this widening). The two operator
  forms assume short-circuit evaluation, the Delphi default (B- : complete boolean evaluation off).

  This is a RECOGNISER only, like WitnessFlagForRead: the tokens feed it, and a
  finding is dropped only when WitnessPairingProven also proves the pairing.

  ANode is the CFG ITEM (a statement or an if-condition), not the identifier, so
  a read INSIDE the item (`if HasBest and (Best > 3)`) is judged per occurrence of
  AVar under ANode: a token counts only when EVERY occurrence is guarded by it. }

{ One step of the climb: the guards AParent puts on its child ACur. }
procedure WitnessGuardStep(const AParent, ACur: TTSNode; const ASrc: TBytes; AAcc: TList<string>);
var
  Rhs               : TTSNode;
  Cond, ThenA, ElseA: TTSNode;
  Op                : string ;
begin
  if AParent.NodeType = 'exprBinary' then
  begin
    Rhs := AParent.ChildByField('rhs');
    if Rhs.IsNull or not NodeWithin(ACur, Rhs) then Exit;
    Op := WitnessOpType(AParent);
    if      Op = 'kAnd' then TrueFlagsOf(AParent.ChildByField('lhs'), ASrc, False, AAcc)
    else if Op = 'kOr'  then TrueFlagsOf(AParent.ChildByField('lhs'), ASrc, True , AAcc);
  end
  else if IfArms(AParent, Cond, ThenA, ElseA) then
  begin
    if      NodeWithin(ACur, ThenA) then TrueFlagsOf(Cond, ASrc, False, AAcc)
    else if NodeWithin(ACur, ElseA) then TrueFlagsOf(Cond, ASrc, True , AAcc);
  end;
end;

procedure CollectWitnessGuards(const ANode, ARoutine: TTSNode; const ASrc: TBytes; const AVar: string;
  AAcc: TList<string>);
var
  Cur, Par, S       : TTSNode;
  Cond, ThenA, ElseA: TTSNode;
  I                 : Integer;
  K                 : string ;
  Inner, Mine       : TList<string>;
  First             : Boolean;

  { Every AVar identifier under N: its guards up to ANode, intersected into Inner. }
  procedure Occurrences(const N: TTSNode);
  var
    J: Integer;
    C: TTSNode;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'identifier') and SameText(Trim(NodeStr(N, ASrc)), AVar) then
    begin
      Mine.Clear;
      C := N;
      while (C.StartByte <> ANode.StartByte) or (C.EndByte <> ANode.EndByte) do
      begin
        if C.Parent.IsNull then Break;
        WitnessGuardStep(C.Parent, C, ASrc, Mine);
        C := C.Parent;
      end;
      if First then Inner.AddRange(Mine)
      else
        for J := Inner.Count - 1 downto 0 do
          if Mine.IndexOf(Inner[J]) < 0 then Inner.Delete(J);
      First := False;
      Exit;
    end;
    for J := 0 to N.NamedChildCount - 1 do Occurrences(N.NamedChild(J));
  end;

begin
  Inner := TList<string>.Create;
  Mine  := TList<string>.Create;
  try
    First := True;
    Occurrences(ANode);
    AAcc.AddRange(Inner);
  finally
    Mine.Free;
    Inner.Free;
  end;
  Cur := ANode;
  while True do
  begin
    Par := Cur.Parent;
    if Par.IsNull then Break;
    K := Par.NodeType;
    WitnessGuardStep(Par, Cur, ASrc, AAcc);
    if (K = 'block') or (K = 'statements') then
      for I := 0 to Par.ChildCount - 1 do
      begin
        S := Par.Child(I);
        if S.StartByte >= Cur.StartByte then Break;
        if IfArms(S, Cond, ThenA, ElseA) and (S.NodeType <> 'exprIf') and IsDivertStmt(ThenA, ASrc) then
          TrueFlagsOf(Cond, ASrc, True, AAcc);
      end;
    if Par.StartByte = ARoutine.StartByte then Break;
    Cur := Par;
  end;
end;

{ True only when the pairing WitnessFlagForRead RECOGNISED can also be PROVEN,
  which is the one condition under which the finding may be dropped entirely --
  the top row of the owner's ladder (2026-08-30).

  READ WitnessFlagForRead'S HEADER FIRST. It ends with "IT MUST NEVER BE USED TO
  SUPPRESS", and that is still true: it is a recogniser, and its three Pascal
  counter-examples are pairings of exactly the recognised shape where the
  variable is genuinely unassigned. This function exists to answer the strictly
  stronger question those counter-examples pose, and every clause it omits
  SILENTLY HIDES A TRUE POSITIVE. Clauses may be added here; none may be
  removed without a fixture pair proving the case is still caught.

  Clauses 3, 4 and 5 live here. Clauses 1 (the flag is a routine LOCAL, never a
  var/out parameter -- a caller can set a var param, so no in-routine scan can
  bound it) and 2 (the flag is must-assigned where it is read, which is
  counter-example 1: an uninitialised flag is stack garbage and can read True)
  are checked at the call site, because both are already computed there -- the
  var table knows the kind and the same must-lattice that found the finding
  knows the flag.

  Clause 6 of the design -- the read is dominated by the flag -- holds by
  construction rather than by test: this is only ever called after
  CollectGuardTokens returned the flag as a THEN-guard of the read, which IS
  domination for that form. If CollectGuardTokens is ever widened to early-exit
  or conjunction guards, that widening must re-establish domination or this
  becomes unsound.

  THE WALK IS OVER THE BODY BLOCK, NOT THE defProc. The var section declares the
  flag, and a declaration is neither an assignment nor an if-condition, so
  walking the whole routine would refuse every proof on the declaration itself.
  No body block -> no proof, which is the safe direction.

  2.6 FLAGFLOW26, AInlineFlag: True also reads the inline declaration of the flag,
  `var HaveX: Boolean := False`, as the write it is (clauses 3 and 5 apply to its
  initializer). False keeps the older refusal of every inline-declared flag. }
function WitnessPairingProven(const ARoutine: TTSNode; const ASrc: TBytes;
  const AVar, AFlag: string; AVars: TRoutineVarTable; AInlineFlag: Boolean = False): Boolean;
var
  Ok         : Boolean;
  SawTrueSite: Boolean;

  { CLAUSE 5's test: does ABlock contain `AName := ..` as a DIRECT statement
    BEFORE ASiteStart (the flag's `:= True`)?
    Direct is the point -- an assignment buried inside a further `if` in the same
    block is conditional, so it does not pair with an unconditional flag set.
    Before is the 1.52.1 tightening that came with accepting `statements`: in
    `HaveX := True; X := F()` an exception from F leaves the flag True and X
    unassigned for an enclosing handler. }
  function BlockDirectlyAssigns(const ABlock: TTSNode; const AName: string; ASiteStart: Cardinal): Boolean;
  var
    I  : Integer;
    C  : TTSNode;
    Lhs: TTSNode;
  begin
    Result := False;
    if ABlock.IsNull then Exit;
    for I := 0 to ABlock.ChildCount - 1 do
    begin
      C := ABlock.Child(I);
      if C.StartByte >= ASiteStart then Break;
      if C.NodeType <> 'assignment' then Continue;
      Lhs := C.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier')
         and SameText(Trim(NodeStr(Lhs, ASrc)), AName) then Exit(True);
    end;
  end;

  { 2.11: AVar has its value when ASite is reached: a block around ASite assigns it directly, before the statement ASite is in. }
  function AssignedOnTheWayTo(const ASite: TTSNode): Boolean;
  begin
    Result := False;
    var Up: TTSNode := ASite.Parent;
    while not Up.IsNull and not MatchStr(Up.NodeType, ['defProc', 'lambda']) do
    begin
      if MatchStr(Up.NodeType, ['block', 'statements']) and BlockDirectlyAssigns(Up, AVar, ASite.StartByte) then Exit(True);
      Up := Up.Parent;
    end;
  end;

  { 2.11: `HaveX := True; X := I`: the variable gets its value right behind the flag. An exception between the two would leave the
    flag True, but outside of every try the routine ends with it, and a name or a number on the right side raises none. }
  function AssignedRightBehind(const ASite: TTSNode): Boolean;
  begin
    var InTry: Boolean := False;
    var Up: TTSNode := ASite.Parent;
    while not Up.IsNull and not MatchStr(Up.NodeType, ['defProc', 'lambda']) do
    begin
      InTry := InTry or (Up.NodeType = 'try');
      Up := Up.Parent;
    end;
    Result := False;
    var Next: TTSNode := ASite.NextNamedSibling;
    while not Next.IsNull and MatchStr(Next.NodeType, ['assignment', 'comment']) do
    begin
      if Next.NodeType = 'assignment' then
      begin
        var Value: TTSNode := Next.ChildByField('rhs');
        var CannotRaise: Boolean := StartsText('literal', Value.NodeType)
          or ((Value.NodeType = 'identifier') and (AVars <> nil) and (AVars.IndexOfAt(LowerCase(Trim(NodeStr(Value, ASrc))), Integer(Value.StartByte)) >= 0));
        if InTry and not CannotRaise then Exit;
        if (Next.ChildByField('lhs').NodeType = 'identifier') and SameText(Trim(NodeStr(Next.ChildByField('lhs'), ASrc)), AVar) then Exit(True);
      end;
      Next := Next.NextNamedSibling;
    end;
  end;

  { 1.52.1 SLZ-RULE2: a node of a condition's boolean skeleton -- parentheses, `not`, `and`, `or`. }
  function IsBoolSkeleton(const N: TTSNode): Boolean;
  var
    Op: string;
  begin
    Op := WitnessOpType(N);
    if N.NodeType = 'exprParens' then Result := N.NamedChildCount = 1
    else if N.NodeType = 'exprUnary' then Result := Op = 'kNot'
    else if N.NodeType = 'exprBinary' then Result := (Op = 'kAnd') or (Op = 'kOr')
    else Result := False;
  end;

  { Any mention of the flag at all, used for the nested-routine clause. }
  function MentionsFlag(const N: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result := False;
    if N.IsNull then Exit;
    if (N.NodeType = 'identifier') and SameText(Trim(NodeStr(N, ASrc)), AFlag) then
      Exit(True);
    for I := 0 to N.ChildCount - 1 do
      if MentionsFlag(N.Child(I)) then Exit(True);
  end;

  { Any nested `defProc` under N that mentions the flag. N is a child of the
    routine other than its body block -- in practice the declaration section. }
  function NestedRoutineMentionsFlag(const N: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result := False;
    if N.IsNull then Exit;
    if (N.NodeType = 'defProc') and (N.StartByte <> ARoutine.StartByte) then
      Exit(MentionsFlag(N));
    for I := 0 to N.ChildCount - 1 do
      if NestedRoutineMentionsFlag(N.Child(I)) then Exit(True);
  end;

  procedure Walk(const N: TTSNode);  // dl:ok deep-nesting@9f3d, too-many-exit-points@f8c1 -- SLZ-S04: 6 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    I       : Integer;
    Par     : TTSNode;
    Lhs, Rhs: TTSNode;
    PT, RhsT: string ;
  begin
    if (not Ok) or N.IsNull then Exit;
    { CLAUSE 4. A nested routine is a `defProc` that is not the one under
      analysis -- the same boundary TCfg.CollectProcs uses (Cfg.pas:438). "The
      same block" has no meaning across it, so ANY mention of the flag inside
      one refuses the proof rather than trying to reason about it. }
    if (N.NodeType = 'defProc') and (N.StartByte <> ARoutine.StartByte) then
    begin
      if MentionsFlag(N) then Ok := False;
      Exit;
    end;
    if (N.NodeType = 'identifier') and SameText(Trim(NodeStr(N, ASrc)), AFlag) then
    begin
      Par := N.Parent;
      if Par.IsNull then begin Ok := False;
      Exit; end;
      var Target: TTSNode := N; { what stands on the lhs: the flag, or its inline declaration }
      if AInlineFlag and (Par.NodeType = 'varAssignDef') and (not Par.Parent.IsNull) then
      begin
        Target := Par;
        Par    := Par.Parent;
      end;
      { 2.11: the variable has its value here already, so whatever happens to the flag from here on (`Ask(X, HaveX)`,
        `HaveX := X > 3`), "the flag says True, but the variable has none" cannot come of it. }
      if AssignedOnTheWayTo(N) then
      begin
        SawTrueSite := SawTrueSite or (Par.NodeType = 'assignment');
        Exit;
      end;
      if Par.NodeType = 'assignment' then
      begin
        Lhs := Par.ChildByField('lhs');
        Rhs := Par.ChildByField('rhs');
        if (not Lhs.IsNull) and (Lhs.StartByte = Target.StartByte) then
        begin
          { CLAUSE 3: every write is a True/False LITERAL. }
          if Rhs.IsNull then Ok := False
          else
          begin
            RhsT := Trim(NodeStr(Rhs, ASrc));
            if SameText(RhsT, 'True') then
            begin
              SawTrueSite := True;
              { CLAUSE 5: this site must sit beside an assignment of the
                variable. ONE stray site breaks the pairing however many
                well-formed ones surround it. }
              if not AssignedRightBehind(Par) then Ok := False; { 2.11: in front of it was asked above }
            end
            else if not SameText(RhsT, 'False') then
              Ok := False;   { counter-example 2: `HaveX := HaveX or Retry` }
          end;
        end
        else
          { 2.11: `Other := HaveX`, the flag alone on the right side, is a pure read; anything else there is refused }
          Ok := (Lhs.NodeType = 'identifier') and (not Rhs.IsNull) and (Rhs.StartByte = N.StartByte) and (Rhs.EndByte = N.EndByte);
      end
      else
      begin
        { The only other position tolerated is the flag standing ALONE as an
          if-condition, which is what made it a recognised guard in the first
          place. Everything else -- a call argument (which could define it
          through a var parameter), a compound expression, a with, a case --
          is refused rather than analysed. Over-strict here costs a silence;
          under-strict costs a hidden true positive.

          1.52.1 SLZ-RULE2: "alone" widened to "inside the condition's boolean
          skeleton" -- operands of and / or / not, in parentheses -- which is
          where CollectWitnessGuards finds its conjunct, disjunct and early-exit
          guards (`if HasBest and (..)`, `if not HaveX then Exit`). Every one of
          those positions is a pure READ: none can write the flag. A call
          argument, a comparison or an `@` still refuses. }
        while (not Par.IsNull) and IsBoolSkeleton(Par) do
          Par := Par.Parent;
        if Par.IsNull then
        begin
          Ok := False;
          Exit;
        end;
        PT := Par.NodeType;
        if not MatchStr(PT, ['if', 'exprIf', 'ifElse', 'while', 'repeat']) then Ok := False; { 2.11: the condition of a loop reads as well }
      end;
      if not Ok then Exit;
    end;
    for I := 0 to N.ChildCount - 1 do
    begin
      Walk(N.Child(I));
      if not Ok then Exit;
    end;
  end;

var
  Body: TTSNode;
  I   : Integer ;
begin
  Result := False;
  if ARoutine.IsNull or (AVar = '') or (AFlag = '') then Exit;
  Body := Default(TTSNode);
  for I := ARoutine.ChildCount - 1 downto 0 do
    if ARoutine.Child(I).NodeType = 'block' then
    begin
      Body := ARoutine.Child(I);
      Break;
    end;
  if Body.IsNull then Exit;
  Ok          := True;
  SawTrueSite := False;
  { CLAUSE 4 IS CHECKED OVER THE WHOLE ROUTINE, NOT THE BODY. A nested routine
    is declared in the DECLARATION section, before `begin` -- so it is a SIBLING
    of the body block, not a descendant, and the body walk below can never see
    one. Found by the fixture pair, which silenced the nested-routine
    counter-example while every other clause behaved: the walk's own defProc
    branch was unreachable in the position that matters. }
  for I := 0 to ARoutine.ChildCount - 1 do
    if (ARoutine.Child(I).StartByte <> Body.StartByte) and (NestedRoutineMentionsFlag(ARoutine.Child(I))) then begin
        Ok := False;
        Break;
      end;
  if Ok then Walk(Body);
  { SawTrueSite guards the vacuous case: a flag with no `:= True` site at all
    was never a pairing, and "no counter-evidence found" must not read as
    proof. }
  Result := Ok and SawTrueSite;
end;

{ True when no OTHER slot of AVars carries the name of slot AIdx. The witness
  proof matches names, so a name an inner block declares again could pair the
  flag with an assignment to the other variable. }
function OnlyVarOfItsName(AVars: TRoutineVarTable; AIdx: Integer): Boolean;
begin
  for var I: Integer := 0 to AVars.Count - 1 do
    if (I <> AIdx) and SameText(AVars.Get(I).Name, AVars.Get(AIdx).Name) then Exit(False);
  Result := True;
end;

{ 2.6 FLAGFLOW26, not-assigned-interface: True when the dereference of local AIdx in
  item ANode runs only while a flag is True that is PROVEN to be set only beside an
  assignment of that local:

      Found := False;
      for .. do begin X := Open(..); if .. then Continue; Found := True; Break; end;
      if not Found then Exit;
      X.Go;

  The proof is WitnessPairingProven's; its clauses 1 and 2 are tested here, against
  the must state AMust before the item: the flag is a routine local, assigned on
  every path. Refused besides: a captured flag (the lattice counts it as assigned
  on entry, so clause 2 would say nothing), and an inline-declared or re-declared
  local (a new, nil variable on each pass of a loop the flag may outlive). }
function DerefProvenByWitnessFlag(const ANode, ARoutine: TTSNode; const ASrc: TBytes;  // dl:ok data-clump@299e -- REVIEWED 2026-12-24 SELFLZ26: source bytes + variable table + slot is how every flow helper of this unit is called; a record would touch them all
  AVars: TRoutineVarTable; AIdx: Integer; const AMust: TArray<Boolean>): Boolean;
var
  V     : TRoutineVar;
  Guards: TList<string>;
begin
  Result := False;
  V := AVars.Get(AIdx);
  if (V.ScopeEnd > 0) or not OnlyVarOfItsName(AVars, AIdx) then Exit;
  Guards := TList<string>.Create;
  try
    CollectWitnessGuards(ANode, ARoutine, ASrc, V.Name, Guards);
    for var Token: string in Guards do
    begin
      var Flag: string := GuardVarOf(Token);
      var FIx: Integer := AVars.IndexOfAt(Flag, Integer(ANode.StartByte));
      if (FIx < 0) or (AVars.Get(FIx).Kind <> vkLocal) or AVars.Get(FIx).Captured or not AMust[FIx] then Continue;
      if WitnessPairingProven(ARoutine, ASrc, V.Name, Flag, AVars, True) then Exit(True);
    end;
  finally
    Guards.Free;
  end;
end;

{ 2.8 PREC28-B, write-only-local: True when every assignment of AVar copies a name that exists already (`Keep := Conn`),
  so the local can only be there to hold the reference. A call on the right side makes a new object: not this case. }
function HoldsReferenceOnly(const ARoutine: TTSNode; const ASrc: TBytes; const AVar: string): Boolean;
var
  Copies: Integer;

  function OnlyCopies(const N: TTSNode): Boolean;
  begin
    if N.IsNull then Exit(True);
    if (N.NodeType = 'assignment') and SameText(Trim(NodeStr(N.ChildByField('lhs'), ASrc)), AVar) then
    begin
      var Rhs: TTSNode := N.ChildByField('rhs');
      var T: string := Trim(NodeStr(Rhs, ASrc));
      if SameText(T, 'nil') then Exit(True);
      Inc(Copies);
      Exit(MatchStr(Rhs.NodeType, ['identifier', 'exprDot']) and not T.Contains('('));
    end;
    for var I: Integer := 0 to N.NamedChildCount - 1 do
      if not OnlyCopies(N.NamedChild(I)) then Exit(False);
    Result := True;
  end;

begin
  Copies := 0;
  Result := OnlyCopies(ARoutine) and (Copies > 0);
end;



{ True when the call ACall has AVar itself as an argument and the callee may give it a value: AParamMode does not know that
  argument as one the callee only reads. }
function PassesWholeVar(const ACall: TTSNode; const ASrc: TBytes; const AVar: string; const AParamMode: TParamModeLookup): Boolean;
begin
  Result := False;
  if ACall.NodeType <> 'exprCall' then Exit;
  var Args: TTSNode := ACall.ChildByField('args');
  if Args.IsNull then Exit;
  var Callee: TTSNode := ACall.ChildByField('entity');
  for var I: Integer := 0 to Args.NamedChildCount - 1 do
    if SameText(Trim(NodeStr(Args.NamedChild(I), ASrc)), AVar)
       and ((Callee.NodeType <> 'identifier') or not Assigned(AParamMode)
         or (AParamMode(Trim(NodeStr(Callee, ASrc)), I) not in [pmConst, pmValue])) then Exit(True);
end;

{ The part of AStmt behind its keyword AWord (kIf, kThen, kElse, kWhile, kDo, kUntil); null when it has none. }
function PartBehind(const AStmt: TTSNode; const AWord: string): TTSNode;
begin
  Result := Default(TTSNode);
  if AStmt.IsNull or ((AWord = 'kElse') and IsElseOfCase(AStmt)) then Exit;
  var Found: Boolean := False;
  for var I: Integer := 0 to Integer(AStmt.ChildCount) - 1 do
    if Found and (AStmt.Child(I).NodeType <> 'comment') then Exit(AStmt.Child(I))
    else if AStmt.Child(I).NodeType = AWord then Found := True;
end;

{ 2.8 PREC28-B, not-assigned-interface: True when an earlier statement gives the local a value under the conditions the
  dereference runs under:

      if not Silent then FDCreateInterface(IWaitCursor, W);   ..   if not Silent then W.Stop;

  2.9 GUARDS28: every condition around the filling statement must be one of AAround (the guard tokens of the dereference),
  and no name in it may be assigned in between. A condition with a call has no token: it can answer differently the second time. }
function FilledUnderSameCondition(const ANode, ARoutine, ADeref: TTSNode; const ASrc: TBytes; const AVar: string;
  const AParamMode: TParamModeLookup; AAround: TList<string>): Boolean;

  function EveryConditionHolds: Boolean;
  begin
    Result := False;
    var Cur: TTSNode := ANode;
    while not Cur.Parent.IsNull and (Cur.Parent.EndByte <= ADeref.StartByte) do
    begin
      var Par: TTSNode := Cur.Parent;
      var AlwaysRuns: Boolean := (Cur = PartBehind(Par, 'kIf')) or (Cur = PartBehind(Par, 'kWhile'));
      if MatchStr(Par.NodeType, ['if', 'ifElse', 'case', 'while', 'for', 'foreach']) and not AlwaysRuns then
      begin
        var Token: string := GuardToken(Par, Cur, ASrc);
        if (Token = '') or (AAround.IndexOf(Token) < 0) then Exit(False);
        for var Nm: string in GuardNames(Token) do
          if AssignedInRange(ARoutine, ASrc, Nm, Integer(ANode.EndByte), Integer(ADeref.StartByte)) then Exit(False);
        Result := True;
      end;
      Cur := Par;
    end;
  end;

begin
  Result := False;
  if ANode.IsNull or (ANode.StartByte >= ADeref.StartByte) then Exit;
  if (PassesWholeVar(ANode, ASrc, AVar, AParamMode)
      or ((ANode.NodeType = 'assignment') and SameText(Trim(NodeStr(ANode.ChildByField('lhs'), ASrc)), AVar)))
     and EveryConditionHolds then Exit(True);
  for var I: Integer := 0 to ANode.NamedChildCount - 1 do
    if FilledUnderSameCondition(ANode.NamedChild(I), ARoutine, ADeref, ASrc, AVar, AParamMode, AAround) then Exit(True);
end;

{ True when ACond coming out as AValue proves that the local is not nil: `S <> nil`, Assigned(S) and `S = nil`, each with
  its sign, through brackets, not, and, or. }
function ProvesNotNil(const ACond: TTSNode; const ASrc: TBytes; const AVar: string; AValue: Boolean): Boolean;  // dl:ok too-many-exit-points@fda3 -- REVIEWED 2026-12-26 GUARDS28: each Exit answers one kind of condition
begin
  Result := False;
  if ACond.IsNull or (ACond.NamedChildCount = 0) then Exit;
  if ACond.NodeType = 'exprParens' then Exit(ProvesNotNil(ACond.NamedChild(0), ASrc, AVar, AValue));
  if (ACond.NodeType = 'exprUnary') and StartsText('not', NodeStr(ACond, ASrc)) then
    Exit(ProvesNotNil(ACond.NamedChild(ACond.NamedChildCount - 1), ASrc, AVar, not AValue));
  var V: string := LowerCase(AVar);
  var T: string := LowerCase(NodeStr(ACond, ASrc)).Replace(' ', '');
  if ACond.NodeType = 'exprCall' then Exit(AValue and (T = 'assigned(' + V + ')'));
  if ACond.NodeType <> 'exprBinary' then Exit;
  if MatchStr(T, [V + '<>nil', 'nil<>' + V]) then Exit(AValue);
  if MatchStr(T, [V + '=nil', 'nil=' + V]) then Exit(not AValue);
  var Op: string := ACond.ChildByField('operator').NodeType;
  if not MatchStr(Op, ['kAnd', 'kOr']) then Exit;
  Result := ProvesNotNil(ACond.ChildByField('lhs'), ASrc, AVar, AValue);
  { a true `and` and a false `or` tell the value of both sides, so one is enough }
  if Result <> ((Op = 'kAnd') = AValue) then Result := ProvesNotNil(ACond.ChildByField('rhs'), ASrc, AVar, AValue);
end;

{ True when the code behind AStmt runs only with a value in the local: on every way through AStmt the local gets one, is
  tested for it, or the way leaves (Exit, raise, Break, Continue). }
function SetBehind(const AStmt: TTSNode; const ASrc: TBytes; const AVar: string; const AParamMode: TParamModeLookup): Boolean;  // dl:ok too-many-exit-points@a163 -- REVIEWED 2026-12-26 GUARDS28: guards of a tree walk: each Exit answers one kind of statement

  function Settles(const APart: TTSNode): Boolean;
  begin
    Result := SetBehind(APart, ASrc, AVar, AParamMode);
  end;

  function EveryArm: Boolean;
  begin
    Result := not PartBehind(AStmt, 'kElse').IsNull and Settles(PartBehind(AStmt, 'kElse'));
    for var I: Integer := 0 to AStmt.NamedChildCount - 1 do
      if AStmt.NamedChild(I).NodeType = 'caseCase' then
        Result := Result and Settles(AStmt.NamedChild(I).NamedChild(AStmt.NamedChild(I).NamedChildCount - 1));
  end;

  function EveryHandler: Boolean;
  begin
    Result := True;
    for var I: Integer := 0 to AStmt.NamedChildCount - 1 do
    begin
      var Part: TTSNode := AStmt.NamedChild(I);
      if Part.NodeType = 'exceptionHandler' then Result := Result and Settles(Part.NamedChild(Part.NamedChildCount - 1));
    end;
    var Plain: TTSNode := PartBehind(AStmt, 'kExcept');
    if Plain.NodeType <> 'exceptionHandler' then Result := Result and Settles(Plain);
  end;

begin
  if AStmt.IsNull then Exit(False);
  var K: string := AStmt.NodeType;
  if K = 'raise' then Exit(True);
  if K = 'assignment' then
    Exit(SameText(Trim(NodeStr(AStmt.ChildByField('lhs'), ASrc)), AVar) and (AStmt.ChildByField('rhs').NodeType <> 'kNil'));
  if K = 'identifier' then Exit(MatchText(Trim(NodeStr(AStmt, ASrc)), ['Exit', 'Break', 'Continue', 'Abort', 'Halt']));
  if K = 'exprCall' then
    Exit(MatchText(Trim(NodeStr(AStmt.ChildByField('entity'), ASrc)), ['Exit', 'Halt']) or PassesWholeVar(AStmt, ASrc, AVar, AParamMode));
  if K = 'case' then Exit(EveryArm);
  if K = 'repeat' then Exit(Settles(PartBehind(AStmt, 'kRepeat')) or ProvesNotNil(PartBehind(AStmt, 'kUntil'), ASrc, AVar, True));
  if K = 'try' then
    Exit(if PartBehind(AStmt, 'kFinally').IsNull then Settles(PartBehind(AStmt, 'kTry')) and EveryHandler
      else Settles(PartBehind(AStmt, 'kTry')) or Settles(PartBehind(AStmt, 'kFinally')));
  if (K = 'if') or (K = 'ifElse') then
  begin
    var Cond: TTSNode := PartBehind(AStmt, 'kIf');
    Exit((ProvesNotNil(Cond, ASrc, AVar, True) or Settles(PartBehind(AStmt, 'kThen')))
      and (ProvesNotNil(Cond, ASrc, AVar, False) or Settles(PartBehind(AStmt, 'kElse'))));
  end;
  Result := False;
  if MatchStr(K, ['statement', 'block', 'statements']) then
    for var I: Integer := 0 to AStmt.NamedChildCount - 1 do
      if Settles(AStmt.NamedChild(I)) then Exit(True);
end;

{ 2.8 PREC28-B, not-assigned-interface: True when a test of the local for nil decides that the dereference has a value. An
  interface local starts as nil, so nil is a value the author handles:

      while (N <> nil) and N.HasNext do N.Go;          -- the test governs the dereference
      if S = nil then S := TDefault.Create;  S.Go;     -- the test repairs the value or leaves

  2.9 GUARDS28: the sign of the test and the arm the dereference stands in decide, and a statement above it counts only when
  every way through it repairs the value or leaves. `if S = nil then S.Go` and `if S <> nil then Exit;  S.Go` prove the
  opposite. }
function DerefDependsOnNilTest(const ADeref, ARoutine: TTSNode; const ASrc: TBytes; const AVar: string; const AParamMode: TParamModeLookup): Boolean;
begin
  Result := False;
  var Cur: TTSNode := ADeref;
  while not Result and not Cur.Parent.IsNull and (Cur.StartByte <> ARoutine.StartByte) do
  begin
    var Par: TTSNode := Cur.Parent;
    if MatchStr(Par.NodeType, ['if', 'ifElse', 'exprIf']) then
      Result := ((Cur = PartBehind(Par, 'kThen')) and ProvesNotNil(PartBehind(Par, 'kIf'), ASrc, AVar, True))
        or ((Cur = PartBehind(Par, 'kElse')) and ProvesNotNil(PartBehind(Par, 'kIf'), ASrc, AVar, False))
    else if Par.NodeType = 'while' then
      Result := (Cur = PartBehind(Par, 'kDo')) and ProvesNotNil(PartBehind(Par, 'kWhile'), ASrc, AVar, True)
    else if Par.NodeType = 'exprBinary' then
    begin
      var Op: string := Par.ChildByField('operator').NodeType;
      Result := MatchStr(Op, ['kAnd', 'kOr']) and (Cur = Par.ChildByField('rhs')) and ProvesNotNil(Par.ChildByField('lhs'), ASrc, AVar, Op = 'kAnd');
    end
    else if MatchStr(Par.NodeType, ['block', 'statements']) then
      for var I: Integer := 0 to Par.NamedChildCount - 1 do
      begin
        if Par.NamedChild(I).StartByte >= Cur.StartByte then Break;
        if SetBehind(Par.NamedChild(I), ASrc, AVar, AParamMode) then Exit(True);
      end;
    Cur := Par;
  end;
end;

type
  TResultKnown = (rkNothing, rkFalse, rkTrue);

{ What ACond evaluating to AValue says about Result: known False, known True, or
  nothing. Through parentheses, `not`, a true `and` and a false `or`. }
function ResultKnownFrom(const ACond: TTSNode; const ASrc: TBytes; AValue: Boolean): TResultKnown;  // dl:ok boolean-flag-parameter@86d2 -- REVIEWED 2026-12-24 SELFLZ26: the truth value the condition is taken to have: it is the question, not a mode
var
  Op: string;
begin
  Result := rkNothing;
  if ACond.IsNull then Exit;
  Op := WitnessOpType(ACond);
  if ACond.NodeType = 'identifier' then
  begin
    if SameText(Trim(NodeStr(ACond, ASrc)), 'result') then Result := if AValue then rkTrue else rkFalse;
  end
  else if (ACond.NodeType = 'exprParens') and (ACond.NamedChildCount = 1) then
    Result := ResultKnownFrom(ACond.NamedChild(0), ASrc, AValue)
  else if (ACond.NodeType = 'exprUnary') and (Op = 'kNot') then  // dl:ok used-as-enum@1a22 -- REVIEWED 2026-12-24 SELFLZ26: operator node kinds of the grammar, texts of the parser
    Result := ResultKnownFrom(ACond.ChildByField('operand'), ASrc, not AValue)
  else if (ACond.NodeType = 'exprBinary') and (((Op = 'kAnd') and AValue) or ((Op = 'kOr') and not AValue)) then
  begin
    Result := ResultKnownFrom(ACond.ChildByField('lhs'), ASrc, AValue);
    if Result = rkNothing then Result := ResultKnownFrom(ACond.ChildByField('rhs'), ASrc, AValue);
  end;
end;

{ True when ANode is the condition of an if or a while: the only blocks whose
  first two successors are the True edge and the False edge, in that order. }
function IsBranchCondition(const ANode: TTSNode): Boolean;
var
  Par  : TTSNode;
  Cond : TTSNode;
  ThenA: TTSNode;  // dl:ok local-only-out-arg@65eb -- REVIEWED 2026-12-24 SELFLZ26: out argument this caller does not need
  ElseA: TTSNode;  // dl:ok local-only-out-arg@78b3 -- REVIEWED 2026-12-24 SELFLZ26: out argument this caller does not need
begin
  Par := ANode.Parent;
  if Par.IsNull then Exit(False);
  if Par.NodeType = 'while' then Cond := Par.ChildByField('condition')
  else if not IfArms(Par, Cond, ThenA, ElseA) then Exit(False);
  Result := (not Cond.IsNull) and (Cond.StartByte = ANode.StartByte) and (Cond.EndByte = ANode.EndByte);
end;

{ True when an exception raised at ANode can reach a handler of ARoutine: ANode is
  in the protected part of a try..except. }
function InProtectedOfExcept(const ANode, ARoutine: TTSNode): Boolean;
var
  Cur: TTSNode;
  Par: TTSNode;
begin
  Cur := ANode;
  while Cur.StartByte <> ARoutine.StartByte do
  begin
    Par := Cur.Parent;
    if Par.IsNull then Break;
    if Par.NodeType = 'try' then
      for var I: Integer := 0 to Par.ChildCount - 1 do
        if (Par.Child(I).NodeType = 'kExcept') and (Cur.StartByte < Par.Child(I).StartByte) then Exit(True);
    Cur := Par;
  end;
  Result := False;
end;

const
  { The abstract state of one out parameter: the set of ways to be here with it UNSET.
    0 = it is assigned on every path that reaches this point. }
  OUT_UNSET_FALSE = 1; { .. and Result is False }
  OUT_UNSET_OTHER = 2; { .. and Result is True, unknown or itself unset }

{ 2.6 FLAGFLOW26, out-param-not-set: True when every path that RETURNS with out
  parameter AOutIdx unset returns False -- the contract of a Boolean function
  (`FindRow(Key, Row): Boolean`): the caller reads Row only after True.

  A forward fixpoint over ACfg on the OUT_UNSET_* sets, the join is the union.
  Result is known False after `Result := False` / `Exit(False)`, and on the edge
  of an if / while condition that says so (`Result := Q > 0; if Result then ..`).
  Every other value is "other", so one path that can return True with the
  parameter unset keeps the finding. The defs of the parameter are those of
  TDefiniteAssignment (assignment, call argument, `with` record).

  Refused (False): Result is not a Boolean, or a nested routine or an anonymous
  method mentions it. In the protected part of a try..except the state between
  two statements goes to every successor, because the handler continues from it. }
function UnsetOnlyWhenFalse(ACfg: TCfg; const ASrc: TBytes; AVars: TRoutineVarTable; AOutIdx: Integer;
  const ARecMethodDef: TRecordMethodDefPredicate; const AParamMode: TParamModeLookup): Boolean;
var
  InSt    : TArray<Integer>;
  OutSt   : TArray<Integer>;
  ResIdx  : Integer;
  Reads   : TList<Integer>;
  CallDefs: TList<Integer>;

  { The state after `Result := AValue` when ASt holds before it. }
  function AfterResult(ASt: Integer; const AValue: TTSNode; AOpaque: Boolean): Integer;  // dl:ok boolean-flag-parameter@801b -- REVIEWED 2026-12-24 SELFLZ26: an opaque item hides its value: one more fact about the item, tested once
  begin
    if ASt = 0 then Result := 0
    else if (not AOpaque) and SameText(Trim(NodeStr(AValue, ASrc)), 'False') then Result := OUT_UNSET_FALSE
    else Result := OUT_UNSET_OTHER;
  end;

  function AfterItem(const AItem: TCfgItem; ASt: Integer): Integer;
  var
    IsAsg: Boolean;
    Call : TTSNode;
  begin
    Result := ASt;
    Reads.Clear;
    CallDefs.Clear;
    IsAsg := AItem.Node.NodeType = 'assignment';
    CollectReadsAndCallDefs(if IsAsg then AItem.Node.ChildByField('rhs') else AItem.Node, ASrc, AVars, Reads, CallDefs,
      ARecMethodDef, AParamMode);
    if not IsAsg then ApplyWithRecordEntity(AItem, ASrc, AVars, Reads, CallDefs, ARecMethodDef);
    if CallDefs.IndexOf(AOutIdx) >= 0 then Result := 0;
    if (Result <> 0) and (CallDefs.IndexOf(ResIdx) >= 0) then Result := OUT_UNSET_OTHER;
    if IsAsg then
    begin
      var Base: Integer := AssignmentDefIndex(AItem.Node, ASrc, AVars, ARecMethodDef);
      if Base = AOutIdx then Result := 0
      else if Base = ResIdx then Result := AfterResult(Result, AItem.Node.ChildByField('rhs'), AItem.Opaque);
    end
    else if IsValuedExit(AItem.Node, ASrc) then
    begin
      Call := AItem.Node;
      if Call.NodeType = 'statement' then Call := Call.NamedChild(0);
      Result := AfterResult(Result, Call.ChildByField('args').NamedChild(0), False);
    end;
  end;

  { ASt on the edge ABlock takes when its condition is AValue. }
  function OnEdge(const ABlock: TCfgBlock; ASt: Integer; AValue: Boolean): Integer;
  var
    Item: TCfgItem;
  begin
    Result := ASt;
    if (ASt = 0) or (ABlock.Items.Count = 0) then Exit;
    Item := ABlock.Items.Last;
    if Item.Opaque or not IsBranchCondition(Item.Node) then Exit;
    Reads.Clear;
    CallDefs.Clear;
    CollectReadsAndCallDefs(Item.Node, ASrc, AVars, Reads, CallDefs, ARecMethodDef, AParamMode);
    if CallDefs.IndexOf(ResIdx) >= 0 then Exit; { the condition itself can write Result }
    var Known: TResultKnown := ResultKnownFrom(Item.Node, ASrc, AValue);
    if Known = rkFalse then Result := OUT_UNSET_FALSE
    else if Known = rkTrue then Result := ASt and OUT_UNSET_OTHER;
  end;

  { Pushes the in-state of block AIdx to its successors; True when one of them grew. }
  function Push(AIdx: Integer): Boolean;
  var
    Blk    : TCfgBlock;
    St     : Integer;
    Between: Integer; { the states an exception can carry to a handler }
    ToSucc : Integer;
  begin
    Result  := False;
    Blk     := ACfg.Blocks[AIdx];
    St      := InSt[AIdx];
    Between := 0;
    for var Item: TCfgItem in Blk.Items do
    begin
      if InProtectedOfExcept(Item.Node, ACfg.RoutineNode) then Between := Between or St;
      St := AfterItem(Item, St);
    end;
    OutSt[AIdx] := St or Between;
    for var S: Integer := 0 to Blk.Succ.Count - 1 do
    begin
      ToSucc := St;
      if S <= 1 then ToSucc := OnEdge(Blk, St, S = 0);
      ToSucc := ToSucc or Between;
      if (InSt[Blk.Succ[S]] or ToSucc) = InSt[Blk.Succ[S]] then Continue;
      InSt[Blk.Succ[S]] := InSt[Blk.Succ[S]] or ToSucc;
      Result := True;
    end;
  end;

begin
  Result := False;
  ResIdx := AVars.IndexOf('result');
  if (ResIdx < 0) or AVars.Get(ResIdx).Captured or not SameText(AVars.Get(ResIdx).TypeText, 'Boolean') then Exit;
  SetLength(InSt, ACfg.BlockCount);
  SetLength(OutSt, ACfg.BlockCount);
  InSt[ACfg.EntryIdx] := OUT_UNSET_OTHER;
  Reads    := TList<Integer>.Create;
  CallDefs := TList<Integer>.Create;
  try
    var Grew: Boolean := True;
    while Grew do { ends: every in-state only grows, and has two bits }
    begin
      Grew := False;
      for var B: Integer := 0 to ACfg.BlockCount - 1 do
        if Push(B) then Grew := True;
    end;
  finally
    CallDefs.Free;
    Reads.Free;
  end;
  for var P: Integer in ACfg.Blocks[ACfg.ExitIdx].Pred do
    if (not ACfg.Blocks[P].NoReturn) and ((OutSt[P] and OUT_UNSET_OTHER) <> 0) then Exit;
  Result := True;
end;

function ContainsAtIdentBoundary(const S, AWhat: string): Boolean;
var P: Integer; Ch: Char;
begin
  Result := False;
  P := Pos(AWhat, S);
  while P > 0 do
  begin
    if P = 1 then Exit(True);
    Ch := S[P - 1];
    if not (IsNameChar(Ch)) then Exit(True);
    P := Pos(AWhat, S, P + 1);   { 3-arg System.Pos -- no StrUtils dependency }
  end;
end;

{ True when the routine frees AName inside a `finally` block.

  v(2026-08-13): this suppresses an object-leak FALSE POSITIVE whose cause is a
  deliberate CFG edge, and it is deliberately a syntactic guard rather than a
  change to that edge.

  MEASURED shape (probe): a create guarded by `try..finally X.Free` is reported
  as a leak the moment ANY enclosing `try..except` exists -- and only for
  except, never for finally:

      A  X := T.Create; try .. finally X.Free end;                  silent  (correct)
      B  try X := T.Create; try .. finally X.Free end; except .. end  FIRES  (wrong)
      C  X := T.Create; <never freed>                                FIRES  (correct)

  Cause: `try..except` wires tryEntry -> handler, modelling "the exception fired
  before the body ran". On that edge the inner finally never executes, so X
  reaches the exit still open. That edge is NOT a bug -- used-before-assignment
  depends on exactly the "try body's assignments never ran" state it carries,
  and the comment on it records that it was tuned twice. Rerouting it through
  nested finallys would perturb every dataflow rule at once.

  So the fix is scoped to the rule that is wrong: if the routine hands this
  variable to a `finally`, the standard Delphi ownership idiom is present and
  the remaining "leak" is the modelling artifact above. Real leaks (case C) have
  no such finally and still fire.

  Known, accepted narrowness: a variable created on a second path that the
  finally does not protect is no longer reported. That is the FP-safe direction
  for an `info` rule already recorded as majority-false
  (INBOX-group-E-dataflow-rules-are-majority-false.md). }
function FreedInFinallyBlock(const AProc: TTSNode; const AName: string; const ASrc: TBytes; const AOwns: TCallArgOwns): Boolean;
var
  Found: Boolean;
  Nm   : string;

  { 2.8 PREC28-B: `finally FDFree(X)`: a routine of another unit whose body frees its parameter }
  function GivenToFreeingRoutine(const N: TTSNode): Boolean;
  begin
    Result := False;
    if N.IsNull or not Assigned(AOwns) then Exit;
    if N.NodeType = 'exprCall' then
    begin
      var Ent: TTSNode := N.ChildByField('entity');
      var Args: TTSNode := N.ChildByField('args');
      if (Ent.NodeType = 'identifier') and not Args.IsNull then
        for var A: Integer := 0 to Args.NamedChildCount - 1 do
          if (Args.NamedChild(A).NodeType = 'identifier') and SameText(Trim(NodeStr(Args.NamedChild(A), ASrc)), Nm)
             and AOwns(Trim(NodeStr(Ent, ASrc)), A) then Exit(True);
    end;
    for var K: Integer := 0 to N.NamedChildCount - 1 do
      if GivenToFreeingRoutine(N.NamedChild(K)) then Exit(True);
  end;

  procedure Walk(const N: TTSNode);
  var I: Integer; C: TTSNode; SeenFinally: Boolean; S: string;
  begin
    if Found or N.IsNull then Exit;
    if N.NodeType = 'try' then
    begin
      SeenFinally := False;
      for I := 0 to N.ChildCount - 1 do
      begin
        C := N.Child(I);
        if C.NodeType = 'kFinally' then SeenFinally := True
        else if SeenFinally then
        begin
          if C.NodeType = 'kEnd' then Break;
          { TightenPunct, not the raw text. The match is literal, so a
            COLUMN-ALIGNED free -- `Rows  .Free;`, which is ordinary style in
            this codebase -- did not match `rows.free` and the object was
            reported as leaked despite being freed two lines away.

            Natural experiment in one finally block of Storage.SQLite.pas:
            padded `Rows  .Free;` fired, unpadded `Winner.Free;` did not; the
            longest name in each aligned column is the one that happens to be
            unpadded, which is why this looked arbitrary. Unpadding `Rows` by
            hand took that unit from 7 object-leak findings to 6, removing
            exactly `rows`. 9 findings on the self-index came from this. }
          S := TightenPunct(LowerCase(NodeStr(C, ASrc)));
          if ContainsAtIdentBoundary(S, Nm + '.free')
             or ContainsAtIdentBoundary(S, Nm + '.disposeof')
             or ContainsAtIdentBoundary(S, Nm + '.destroy')
             or ContainsAtIdentBoundary(S, 'freeandnil(' + Nm)
             or GivenToFreeingRoutine(C) then
          begin
            Found := True;
            Exit;
          end;
        end;
      end;
    end;
    for I := 0 to N.NamedChildCount - 1 do
    begin
      Walk(N.NamedChild(I));
      if Found then Exit;
    end;
  end;

begin
  Found := False;
  Nm    := LowerCase(Trim(AName));
  if Nm <> '' then Walk(AProc);
  Result := Found;
end;

{ 2.8 PREC28-B: `EndPaint(Handle, PS)` of a routine that fills PS with BeginPaint. The handler paints into the DC of the
  message or into its own one, and the two tests of that DC are rarely spelled alike. }
function ReadClosesPaint(const AItem, ARoutine: TTSNode; const AVar: string; const ASrc: TBytes): Boolean;
begin
  Result := TRegEx.IsMatch(NodeStr(AItem, ASrc), '^\s*(\w+\.)?EndPaint\s*\([^;]*\b' + AVar + '\s*\)', [roIgnoreCase])
    and TRegEx.IsMatch(NodeStr(ARoutine, ASrc), '\bBeginPaint\s*\([^;]*\b' + AVar + '\s*\)', [roIgnoreCase]);
end;

{ 2.8 PREC28-B: `X.Free; X := nil`, `ApiBufferFree(X); X := nil`: nobody reads the nil, it keeps the dangling pointer from
  a later reader. A nil that the next store replaces on every way protects nobody and stays a finding. }
function ForgetsWhatWasFreed(const AStore: TTSNode; const AVar: string; const ASrc: TBytes): Boolean;
const
  FREES = '(\w*(free|release|dispose|destroy|close)\w*\s*\(([^();]*,)?\s*{X}\s*\)|\b{X}\.(Free|DisposeOf|Destroy|Close)\s*(\(\s*\))?)\s*;?\s*$';
begin
  if AStore.ChildByField('rhs').NodeType <> 'kNil' then Exit(False);
  var Before: TTSNode := AStore.PrevNamedSibling;
  Result := not Before.IsNull and TRegEx.IsMatch(NodeStr(Before, ASrc), FREES.Replace('{X}', AVar), [roIgnoreCase]);
end;

{ 2.8 PREC28-B: a constructor of ATypeName, or of a project class above it, puts the new object into its owner:
  `AOwner.Add(Self)`, `FList.InsertItem(0, Self)`, itself or in a method of the class it calls. Read in the source of the
  constructors, so it is asked last; AStore is the project's index, with the file that names the type, or the library's. }
{ 2.9 W52: AList, a variable of the unit AText, only notes the objects: it is made as a TList, or as a list with OwnsObjects False,
  and no line frees one of its items. The object still has to be freed by whoever made it. }
function OnlyNotes(const AText, AList: string): Boolean;
begin
  var Nm: string := '\b' + TRegEx.Escape(AList) + '\b';
  Result := (AList <> '') and TRegEx.IsMatch(AText, Nm + '\s*:=\s*(?:[\w.]+\.)?(?:TList(?:<[^;>]*>)?\s*\.\s*Create\s*(?:\(\s*\))?|TObjectList(?:<[^;>]*>)?\s*\.\s*Create\s*\(\s*False\s*\))\s*;', [roIgnoreCase])
    and not TRegEx.IsMatch(AText, Nm + '\s*(?:\[|\.\s*(?:Items|First|Last|List|Extract|Count)\b)[^;]*\b(?:Free|Destroy|DisposeOf|Release)\b|\b(?:FreeAndNil|Free\w*)\s*\([^;]*' + Nm + '\s*[\[.]|\bin\s+' + Nm + '|:=[^;]*' + Nm + '\s*(?:\[|\.\s*(?:Items|First|Last|List|Extract)\b)', [roIgnoreCase]);
end;

function ConstructorRegistersSelf(const ATypeName: string; const AStore: ISymbolStore; AFileId: Int64 = 0): Boolean;
const
  PUTS_SELF = '(?:\b(\w+)\s*\.\s*)?\b(Add|Insert|Append|Register|Attach)\w*\s*\(([^()]*,)?\s*Self\s*[,)]';
  METHOD_OF = '^[ \t]*%s\s+%s(?:<[^>]*>)?\.%s\b[\s\S]*?^end;';

  function InSource(const AClass: TSymbol): Boolean;
  begin
    Result := False;
    var Path: string := AStore.GetFilePath(AClass.FileId);
    if not TFile.Exists(Path) then Exit;
    var Text: string := TSourceFile.ReadAllText(Path, TSourcePage.Machine);
    var Opts: TRegExOptions := [roIgnoreCase, roMultiLine];
    var Keeps: TFunc<string, Boolean> := function(ABody: string): Boolean
      begin
        Result := False;
        for var Put: TMatch in TRegEx.Matches(ABody, PUTS_SELF, [roIgnoreCase]) do
          if not OnlyNotes(Text, Put.Groups[1].Value) then Exit(True);
      end;
    for var M: TMatch in TRegEx.Matches(Text, Format(METHOD_OF, ['constructor', TRegEx.Escape(AClass.Name), '\w+']), Opts) do
    begin
      if Keeps(M.Value) then Exit(True);
      for var Call: TMatch in TRegEx.Matches(M.Value, '^\s*(?:Self\.)?(\w+)\s*(?:\([^;]*\))?;', Opts) do  // dl:ok regex-created-in-loop@95f4 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
        for var Body: TMatch in TRegEx.Matches(Text, Format(METHOD_OF, ['procedure', TRegEx.Escape(AClass.Name), Call.Groups[1].Value]), Opts) do
          if Keeps(Body.Value) then Exit(True);
    end;
  end;

begin
  Result := False;
  if AStore = nil then Exit;
  for var Cls: TSymbol in InReach(AStore, AFileId, AStore.FindSymbolsByExactName(ATypeName)) do
    if Cls.Kind = skClass then
    begin
      if InSource(Cls) then Exit(True);
      for var Up: TTypeAncestor in AStore.GetTransitiveAncestors(Cls.Id) do
        if Up.Resolved and SameText(Up.Kind, 'class') and InSource(AStore.GetSymbolById(Up.SymbolId)) then Exit(True);
    end;
end;

{ 2.8 PREC28-B: `for I := 1 to Level do Last[I].Next[I] := X`: every pass of a counting loop stores the object, so the loop
  keeps it. The loop stands below the creation and in a statement list that holds the creation too; a store under a test
  inside the loop may be skipped and does not count. 2.9 W52: an array of the routine that nobody reads keeps nothing. }
function StoredByEveryPass(const AProc: TTSNode; const AName: string; const ASrc: TBytes; ACreateLine: Integer): Boolean;

  { ALhs is Slot[I] of a static array the routine declares, and Slot is named nowhere else }
  function IsForgottenArray(const ALhs: TTSNode): Boolean;
  begin
    var Slot: TTSNode := ALhs.ChildByField('entity');
    if (ALhs.NodeType <> 'exprSubscript') or Slot.IsNull or (Slot.NodeType <> 'identifier') then Exit(False);
    var Nm: string := '(?<![\w.])' + TRegEx.Escape(NodeStr(Slot, ASrc)) + '\b';
    var Text: string := WithoutCommentsAndTexts(NodeStr(AProc, ASrc));
    Result := TRegEx.IsMatch(Text, Nm + '\s*:\s*array\s*\[', [roIgnoreCase]) and (TRegEx.Matches(Text, Nm, [roIgnoreCase]).Count = 2);
  end;

  function Stores(const N: TTSNode): Boolean;
  begin
    if N.NodeType = 'assignment' then
    begin
      var Lhs: TTSNode := N.ChildByField('lhs');
      var Rhs: TTSNode := N.ChildByField('rhs');
      Exit(not Lhs.IsNull and not Rhs.IsNull and MatchStr(Lhs.NodeType, ['exprDot', 'exprSubscript'])
        and (Rhs.NodeType = 'identifier') and SameText(NodeStr(Rhs, ASrc), AName) and not IsForgottenArray(Lhs));
    end;
    Result := False;
    if MatchStr(N.NodeType, ['for', 'block', 'statement', 'statements']) then
      for var K: Integer := 0 to N.NamedChildCount - 1 do
        if Stores(N.NamedChild(K)) then Exit(True);
  end;

  function Walk(const N: TTSNode): Boolean;
  begin
    if (N.NodeType = 'for') and (Integer(N.StartPoint.Row) + 1 > ACreateLine)
       and (Integer(N.Parent.StartPoint.Row) + 1 <= ACreateLine) and Stores(N) then Exit(True);
    Result := False;
    for var K: Integer := 0 to N.NamedChildCount - 1 do
      if Walk(N.NamedChild(K)) then Exit(True);
  end;

begin
  Result := Walk(AProc);
end;

{ 2.9 GUARDS28: N itself, not a part of it, hands AName over: it stores the object, or gives it to a call that may keep it.
  A routine that only looks at its argument, as AOwns knows it, does not. }
function GivesAway(const N: TTSNode; const AName: string; const ASrc: TBytes; const AOwns: TCallArgOwns): Boolean;

  function IsName(const APart: TTSNode): Boolean;
  begin
    Result := (APart.NodeType = 'identifier') and SameText(NodeStr(APart, ASrc), AName);
  end;

begin
  Result := False;
  if N.NodeType = 'assignment' then Exit(IsName(N.ChildByField('rhs')));
  if (N.NodeType <> 'exprCall') or N.ChildByField('args').IsNull then Exit;
  var Callee: TTSNode := N.ChildByField('entity');
  var Known: string := if Callee.NodeType = 'identifier' then NodeStr(Callee, ASrc) else '';
  if MatchText(Known, ['Assigned', 'SizeOf', 'Write', 'WriteLn']) then Exit;
  var Args: TTSNode := N.ChildByField('args');
  for var K: Integer := 0 to Args.NamedChildCount - 1 do
    if IsName(Args.NamedChild(K)) and ((Known = '') or not Assigned(AOwns) or AOwns(Known, K)) then Exit(True);
end;

{ 2.8 PREC28-B: `X := TA.Create; try X.Load(S); List.Add(X); except X.Free; raise; end`. The try right behind the creation
  frees the object on the exceptional path and the normal path hands it over. An outer try..except around both makes the
  flow graph see one more way out that does not exist. Without a hand-over (GivesAway) the object is lost on the normal path. }
function FreedByOwnExceptArm(const AProc: TTSNode; const AName: string; const ASrc: TBytes; ACreateLine: Integer; const AOwns: TCallArgOwns): Boolean;

  function HandsOver(const N: TTSNode): Boolean;
  begin
    if (Integer(N.StartPoint.Row) + 1 > ACreateLine) and GivesAway(N, AName, ASrc, AOwns)
       and not SameText(NodeStr(N.ChildByField('entity'), ASrc), 'FreeAndNil') then Exit(True);
    Result := False;
    for var K: Integer := 0 to N.NamedChildCount - 1 do
      if HandsOver(N.NamedChild(K)) then Exit(True);
  end;

begin
  var Lines: TArray<string> := NodeStr(AProc, ASrc).Split([#10]);
  var Below: Integer := ACreateLine - Integer(AProc.StartPoint.Row);
  if (Below < 1) or (Below > High(Lines)) then Exit(False);
  var Rest: string := string.Join(#10, Lines, Below, Length(Lines) - Below);
  var Nm: string := '\b' + TRegEx.Escape(AName) + '\b';
  Result := TRegEx.IsMatch(Rest, '^\s*try\b(?:(?!\btry\b|\bfinally\b)[\s\S])*?\bexcept\b\s*(?:on\s+[^;]*?\bdo\s+)?(?:begin\s+)?(?:'
      + Nm + '\.Free|FreeAndNil\s*\(\s*' + Nm + '\s*\))', [roIgnoreCase])
    and HandsOver(AProc);
end;

{ 2.8 PREC28-B: `X := nil; case K of 1: X := TA.Create; 2: X := TB.Create end; if X <> nil then List.Add(X)`. The object
  leaves the routine whenever there is one; the path past the test has none. The test must stand below the creation in a
  statement list that also holds the creation, and its then arm must free the object, store it or hand it to a call that may
  keep it, on every way through the arm (2.9 GUARDS28).
  The test that stands around the creation serves as well: if Marked then X := TA.Create; .. if Marked then List.Add(X). }
function HandedOverWhenAssigned(const AProc: TTSNode; const AName: string; const ASrc: TBytes; ACreateLine: Integer; const AOwns: TCallArgOwns): Boolean;
var
  CreateTest: string;

  function IsName(const N: TTSNode): Boolean;
  begin
    Result := (N.NodeType = 'identifier') and SameText(NodeStr(N, ASrc), AName);
  end;

  { The nearest test around the creation, as a guard token; '' when there is none or a name in it is assigned later on. }
  function TestAroundCreation(const N: TTSNode): string;
  begin
    Result := '';
    if (N.NodeType = 'assignment') and (Integer(N.StartPoint.Row) + 1 = ACreateLine) and IsName(N.ChildByField('lhs')) then
    begin
      var Cur: TTSNode := N;
      while (Result = '') and not Cur.Parent.IsNull and (Cur.StartByte <> AProc.StartByte) do
      begin
        Result := GuardToken(Cur.Parent, Cur, ASrc);
        Cur := Cur.Parent;
      end;
      for var Nm: string in GuardNames(Result) do
        if AssignedInRange(AProc, ASrc, Nm, Integer(N.StartByte), Integer(AProc.EndByte)) then Exit('');
      Exit;
    end;
    for var K: Integer := 0 to N.NamedChildCount - 1 do
    begin
      Result := TestAroundCreation(N.NamedChild(K));
      if Result <> '' then Exit;
    end;
  end;

  function LetsGo(const N: TTSNode): Boolean;
  begin
    if GivesAway(N, AName, ASrc, AOwns) then Exit(True);
    if N.NodeType = 'assignment' then Exit(LetsGo(N.ChildByField('rhs')));
    if N.NodeType = 'exprDot' then
      Exit(IsName(N.ChildByField('lhs')) and SameText(NodeStr(N.ChildByField('rhs'), ASrc), 'Free') or LetsGo(N.ChildByField('lhs')));
    if MatchStr(N.NodeType, ['for', 'foreach', 'while', 'case']) then Exit(False);
    if (N.NodeType = 'if') or (N.NodeType = 'ifElse') then
    begin
      if LetsGo(PartBehind(N, 'kIf')) then Exit(True);
      var InThen: Boolean := LetsGo(PartBehind(N, 'kThen'));
      if InThen and (CreateTest <> '') and (GuardToken(N, PartBehind(N, 'kThen'), ASrc) = CreateTest) then Exit(True);
      Exit(InThen and (N.NodeType = 'ifElse') and LetsGo(PartBehind(N, 'kElse')));
    end;
    Result := False;
    for var K: Integer := 0 to N.NamedChildCount - 1 do
      if LetsGo(N.NamedChild(K)) then Exit(True);
  end;

  function TestsAndGoes(const AIf: TTSNode): Boolean;
  begin
    var Cond: string := LowerCase(NodeStr(AIf.ChildByField('condition'), ASrc)).Replace(' ', '');
    var Nm: string := LowerCase(AName);
    var Top: TTSNode := AIf; { of if Done then Break else if X <> nil then List.Add(X) }
    while (Top.Parent.NodeType = 'ifElse') and (Top.StartByte > Top.Parent.StartByte) do Top := Top.Parent;
    Result := ((Cond = Nm + '<>nil') or (Cond = 'assigned(' + Nm + ')') or ((CreateTest <> '') and (GuardToken(AIf, AIf.ChildByField('then'), ASrc) = CreateTest)))  // dl:ok boolean-expression-complexity@e8d3 -- REVIEWED 2026-12-25 INT28: one shape test; its terms are the cases the comment above names
      and (Integer(AIf.StartPoint.Row) + 1 > ACreateLine) and (Integer(Top.Parent.StartPoint.Row) + 1 <= ACreateLine)
      and LetsGo(AIf.ChildByField('then'));
  end;

  function Walk(const N: TTSNode): Boolean;
  begin
    if ((N.NodeType = 'if') or (N.NodeType = 'ifElse')) and TestsAndGoes(N) then Exit(True);
    Result := False;
    for var K: Integer := 0 to N.NamedChildCount - 1 do
      if Walk(N.NamedChild(K)) then Exit(True);
  end;

begin
  CreateTest := TestAroundCreation(AProc);
  Result := Walk(AProc);
end;

{ True when the routine hands local AName to a DOCUMENTED OWNING ADDER of the
  System.JSON tree: `Arr.AddElement(X)` / `Arr.Add(X)` on a local declared
  TJSONArray, `Obj.AddPair(N, X)` on a local declared TJSONObject. The container
  takes ownership of X and frees it with itself, so X is transferred, not leaked.

  WHY THE ESCAPE LATTICE DOES NOT ALREADY CLEAR THIS. Passing X to the call does
  mark it escaped -- but only on the path through THAT statement. Inside a
  try..except the CFG also wires every body block to the handler with the
  block's own OUT state, so the block that creates X and the later block that
  hands it to the container leave X "open" on the handler edge. That edge is the
  modelled mid-body exception, not a missed Free (measured: DoSql's JRow, found
  by the ILC2 lane). The receiver must be a LOCAL of a JSON container type, so
  `Sub.AddPair('a','b')` (Sub only the receiver) and an unknown receiver stay
  reported. Absence over a wrong verdict: only ever suppresses. }
function HandedToJsonOwner(const AProc: TTSNode; const AVars: TRoutineVarTable;
  const AName: string; const ASrc: TBytes): Boolean;
var
  Found: Boolean;

  function ReceiverKind(const ARecv: TTSNode): string;
  var Ix: Integer;
  begin
    Result := '';
    if ARecv.IsNull or (ARecv.NodeType <> 'identifier') then Exit;
    Ix := AVars.IndexOf(LowerCase(Trim(NodeStr(ARecv, ASrc))));
    if Ix < 0 then Exit;
    Result := LowerCase(Trim(AVars.Get(Ix).TypeText));
    if Result.StartsWith('system.json.') then Delete(Result, 1, Length('system.json.'));
  end;

  function HandsNameToOwner(const N: TTSNode): Boolean;
  var
    I     : Integer;
    Ent   : TTSNode;
    Args  : TTSNode;
    M, K  : string;
  begin
    Result := False;
    if N.NodeType <> 'exprCall' then Exit;
    Ent := N.ChildByField('entity');
    if Ent.IsNull or (Ent.NodeType <> 'exprDot') then Exit;
    M := LowerCase(Trim(NodeStr(Ent.ChildByField('rhs'), ASrc)));
    K := ReceiverKind(Ent.ChildByField('lhs'));
    if not (((K = 'tjsonarray') and ((M = 'addelement') or (M = 'add')))
            or ((K = 'tjsonobject') and (M = 'addpair'))) then Exit;
    Args := N.ChildByField('args');
    if Args.IsNull then Exit;
    for I := 0 to Args.NamedChildCount - 1 do
      if (Args.NamedChild(I).NodeType = 'identifier')
         and SameText(Trim(NodeStr(Args.NamedChild(I), ASrc)), AName) then
        Exit(True);
  end;

  procedure Walk(const N: TTSNode);
  var I: Integer;
  begin
    if Found or N.IsNull then Exit;
    if HandsNameToOwner(N) then
    begin
      Found := True;
      Exit;
    end;
    for I := 0 to N.NamedChildCount - 1 do
    begin
      Walk(N.NamedChild(I));
      if Found then Exit;
    end;
  end;

begin
  Found := False;
  if Trim(AName) <> '' then Walk(AProc);
  Result := Found;
end;

{ SHAPE 2 of used-before-assignment: `for j := 0 to NChan - 1 do ... Arr[j]`.

  The loop only visits elements 0..Count-1, i.e. exactly the ones the routine
  stored before it incremented its count; when the count is still 0 the body
  never runs. Reporting Arr as "used before assignment" there is noise
  (GAGEFRM2.pas:788/812/831/2573). Recognised only when ALL of: the item sits in
  the body of a `for` whose bound is `<name ending in Count/Cnt/Num/Len/Length/
  Size> - 1`, and the item indexes AName with that loop's control variable.
  Name-based on the bound by design (a count has no other syntactic signal);
  `Arr[0]` and any other index stay reported. }
function ReadIsCountBoundedElement(const AItem: TTSNode; const AName: string;
  const ASrc: TBytes): Boolean;
var
  P, StartN, BodyN, C: TTSNode;
  LoopVar, Bound, Txt: string;
  I: Integer;
begin
  Result := False;
  Txt := TRegEx.Replace(LowerCase(NodeStr(AItem, ASrc)), '\s+', '');
  P := AItem.Parent;
  while (not P.IsNull) and (not Result) do
  begin
    if P.NodeType = 'for' then
    begin
      StartN := P.ChildByField('start');
      BodyN  := P.ChildByField('body');
      if (not StartN.IsNull) and (not StartN.ChildByField('lhs').IsNull) then
      begin
        LoopVar := LowerCase(Trim(NodeStr(StartN.ChildByField('lhs'), ASrc)));
        for I := 0 to P.NamedChildCount - 1 do
        begin
          C := P.NamedChild(I);
          if (C = StartN) or (C = BodyN) then Continue;
          Bound := TRegEx.Replace(LowerCase(NodeStr(C, ASrc)), '\s+', '');
          if TRegEx.IsMatch(Bound, '^[a-z_][a-z0-9_]*(count|cnt|num|len|length|size)-1$')
             and ContainsAtIdentBoundary(Txt, LowerCase(AName) + '[' + LoopVar + ']') then
            Result := True;
        end;
      end;
    end;
    P := P.Parent;
  end;
end;

{ 1.68 FP168-FLOW: True when the declaration ADecl (declVar / declConst / declArg) names AName among
  its own identifier children. }
function DeclNamesInclude(const ADecl: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to ADecl.NamedChildCount - 1 do
    if (ADecl.NamedChild(I).NodeType = 'identifier') and SameText(Trim(NodeStr(ADecl.NamedChild(I), ASrc)), AName) then Exit(True);
end;
{ 1.68 FP168-FLOW (ORM3S-11): True when ARoutine declares AName itself -- a local, a const or a
  parameter of that name, whatever its type; nested routines are not entered. Such a name shadows a
  unit-level one. }
function RoutineDeclaresName(const N: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I: Integer;
  T: string;
begin
  Result := False;
  for I := 0 to N.NamedChildCount - 1 do
  begin
    T := N.NamedChild(I).NodeType;
    if Result or (T = 'defProc') or (T = 'lambda') then Continue;
    Result := if (T = 'declVar') or (T = 'declConst') or (T = 'declArg') then DeclNamesInclude(N.NamedChild(I), AName, ASrc)
      else RoutineDeclaresName(N.NamedChild(I), AName, ASrc);
  end;
end;

{ 2.8 PREC28-B: the read stands in the except or finally part, and the try part starts with stores of a literal into plain
  variables of the routine, AName among them: `try I := 0; Work; except Log(I)`. Such a store cannot raise, so the part
  below is never reached without it. }
function StoredFirstInTry(const AItem, ARoutine: TTSNode; const AName: string; const ASrc: TBytes;
  const AVars: TRoutineVarTable): Boolean;

  function IsLiteralStore(const AStmt: TTSNode; out ATarget: string): Boolean;
  begin
    ATarget := '';
    if AStmt.NodeType <> 'assignment' then Exit(False);
    var Lhs: TTSNode := AStmt.ChildByField('lhs');
    var Rhs: TTSNode := AStmt.ChildByField('rhs');
    if Lhs.IsNull or Rhs.IsNull or (Lhs.NodeType <> 'identifier') then Exit(False);
    ATarget := NodeStr(Lhs, ASrc);
    Result := (AVars.IndexOf(LowerCase(ATarget)) >= 0)
      and (Rhs.NodeType.StartsWith('literal') or MatchText(NodeStr(Rhs, ASrc), ['nil', 'True', 'False', '-1']));
  end;

begin
  Result := False;
  var Cur: TTSNode := AItem;
  while not Cur.Parent.IsNull and (Cur.StartByte <> ARoutine.StartByte) do
  begin
    var Body: TTSNode := if Cur.Parent.NodeType = 'try' then Cur.Parent.ChildByField('try') else Default(TTSNode);
    if not Body.IsNull and (Body.EndByte <= Cur.StartByte) then
      for var I: Integer := 0 to Body.NamedChildCount - 1 do
      begin
        var Target: string;
        if Body.NamedChild(I).NodeType = 'comment' then Continue;
        if not IsLiteralStore(Body.NamedChild(I), Target) then Break;
        if SameText(Target, AName) then Exit(True);
      end;
    Cur := Cur.Parent;
  end;
end;

{ SHAPE 2b of used-before-assignment (v154 FPBATCH2 class 4): an ARRAY FILLED IN A LOOP.

  for I := 0 to High(PlanCols) do Fields[I] := .. stores element by element, and
  the compiler-style definite assignment cannot know the loop ran, so a later
  Fields[J] read is flagged. Recognised only when ALL of: a complete for statement
  DOMINATES the read -- it is an earlier member of the read's own statement list or
  of one that encloses it (a bare begin..end is looked through; a loop under an if /
  case / try, inside another loop, in the other branch or in a nested routine is
  not) --, whose bound is High( or Length( OF AName ITSELF (a bound over another array may be an
  empty range, so nothing would have been stored) or, v160 FP-ORM3, of another STATIC array this
  routine declares with AName's own static index range, or whose ends are two numbers or the ends of a for
  statement around the read (2.8 PREC28-B) (see SameStaticRange; 1.68 FP168-FLOW: or the
  unit declares, when the routine has no declaration of that name), and whose body holds, as one of its own top-level statements
  and before any Break / Continue / Exit, an assignment whose target is an element of AName (AName[..]);
  a store under an if / case or behind a jump may be skipped and stays reported. A read with no such store anywhere before it, a store
  outside a loop, and a loop whose bound is neither High nor Length all stay
  reported. Weaker than a proof on purpose (the loop may not run), the same trade
  ReadIsCountBoundedElement makes; the array part of the triage only. }
function ReadIsLoopFilledElement(const AItem, ARoutine: TTSNode; const AName: string;
  const ASrc: TBytes): Boolean;
var
  Prefix: string;

  function HasJump(const N: TTSNode): Boolean;
  var
    I: Integer;
    K: string;
  begin
    Result := False;
    if N.IsNull then Exit;
    if N.NodeType = 'identifier' then
    begin
      K := LowerCase(Trim(NodeStr(N, ASrc)));
      Exit((K = 'break') or (K = 'continue') or (K = 'exit'));
    end;
    for I := 0 to N.NamedChildCount - 1 do
      if HasJump(N.NamedChild(I)) then Exit(True);
  end;

  { True when the body stores an element of AName as one of ITS OWN top-level statements (nested
    begin..end blocks are looked through) and no statement before that store can Break / Continue /
    Exit. A store under an if / case / inner loop, or behind a jump, may be skipped on some
    iteration: the element is then not assigned and the read stays reported. }
  function StoresElement(const N: TTSNode): Boolean;
  var
    I: Integer;
    L: TTSNode;
  begin
    Result := False;
    if N.IsNull then Exit;
    if N.NodeType = 'assignment' then
    begin
      L := N.ChildByField('lhs');
      Exit((not L.IsNull)
           and TRegEx.Replace(LowerCase(NodeStr(L, ASrc)), '\s+', '').StartsWith(Prefix));
    end;
    if (N.NodeType <> 'block') and (N.NodeType <> 'statements') then Exit;
    for I := 0 to N.NamedChildCount - 1 do
    begin
      if StoresElement(N.NamedChild(I)) then Exit(True);
      if HasJump(N.NamedChild(I)) then Exit;
    end;
  end;

  { v160 FP-ORM3 shape 2: the declared index range of a STATIC array named AArr in ARoutine's own
    var / const sections ('0..3'), lowercased and without blanks; '' when AArr is not declared there
    as `array[..]` (a dynamic or open array, a named type, a field, a global, a nested routine's
    local). }
  function StaticRangeOf(const N: TTSNode; const AArr: string): string;
  var
    I: Integer;
    M: TMatch;
  begin
    Result := '';
    if N.IsNull or (N.NodeType = 'defProc') then Exit;
    if (N.NodeType = 'declVar') or (N.NodeType = 'declConst') then
    begin
      M := TRegEx.Match(NodeStr(N, ASrc), '^\s*([\w\s,]+?)\s*:\s*array\s*\[([^\]]+)\]', [roIgnoreCase]);
      if M.Success and TRegEx.IsMatch(M.Groups[1].Value, '(^|[\s,])' + TRegEx.Escape(AArr) + '($|[\s,])', [roIgnoreCase]) then
        Result := TRegEx.Replace(LowerCase(M.Groups[2].Value), '\s+', '');
      Exit;
    end;
    for I := 0 to N.NamedChildCount - 1 do
    begin
      Result := StaticRangeOf(N.NamedChild(I), AArr);
      if Result <> '' then Exit;
    end;
  end;

  { v160 FP-ORM3 shape 2 (uGenericTableRoute.pas:400 -> 421): True when the for bound ABound is
    High(X) / Length(X) of ANOTHER array X that, like AName, is a static array declared in this
    routine with the SAME index range -- `for I := 0 to High(PlanCols) do Fields[I] := ..` with
    PlanCols: array[0..3] of string and Fields: array[0..3] of TField. A static range is never
    empty, so the loop covers every element exactly as High(Fields) would. A different range, or
    either array dynamic / declared elsewhere, answers False and the read stays reported. }
  function SameStaticRange(const ABound: string): Boolean;

    { StaticRangeOf over the routine's own children (the routine node itself is a defProc). }
    function RoutineRangeOf(const AArr: string): string;
    var
      I: Integer;
    begin
      Result := '';
      for I := 0 to ARoutine.NamedChildCount - 1 do
      begin
        Result := StaticRangeOf(ARoutine.NamedChild(I), AArr);
        if Result <> '' then Exit;
      end;
    end;

  var
    M    : TMatch;
    Own  : string;
    Bound: string;
    X    : string;
    I    : Integer;
    Root : TTSNode;
  begin
    Result := False;
    M := TRegEx.Match(ABound, '(high|length)\(([a-z_][a-z0-9_]*)\)');
    if not M.Success then Exit;
    Own := RoutineRangeOf(AName);
    X := M.Groups[2].Value;
    Bound := RoutineRangeOf(X);
    { 1.68 FP168-FLOW (ORM3S-11): when the routine declares no X at all (a local, const or parameter
      of that name would shadow), a UNIT-level static array or typed const -- `Cols: array[0..3] of
      string = (..)` above the routine. StaticRangeOf stops at every defProc, so another routine's
      locals are never read. }
    if (Bound = '') and not RoutineDeclaresName(ARoutine, X, ASrc) then
    begin
      Root := ARoutine;
      while not Root.Parent.IsNull do Root := Root.Parent;
      for I := 0 to Root.NamedChildCount - 1 do
        if Bound = '' then Bound := StaticRangeOf(Root.NamedChild(I), X);
    end;
    Result := (Own <> '') and (Bound = Own);
  end;

  { 2.8 PREC28-B: the two ends of a for statement, lower-cased, the smaller one first (`downto` swapped); '' for a
    for..in. Two loops with the same ends run equally often: nothing filled means nothing read. 2.9 GUARDS28: the ends are the
    same only while no name in them is assigned between the two loops. }
  function EndsOf(const AFor: TTSNode): string;
  var
    I: Integer;
    C: TTSNode;
    A: string;
    B: string;
  begin
    Result := '';
    A := '';
    B := '';
    for I := 0 to AFor.NamedChildCount - 1 do
    begin
      C := AFor.NamedChild(I);
      if C = AFor.ChildByField('body') then Break;
      if TRegEx.IsMatch(C.NodeType, '^(k[A-Z]|comment)') then Continue;  // dl:ok regex-created-in-loop@255b -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
      if C = AFor.ChildByField('start') then
      begin
        if C.NodeType <> 'assignment' then Exit;
        A := TRegEx.Replace(LowerCase(NodeStr(C.ChildByField('rhs'), ASrc)), '\s+', '');  // dl:ok regex-created-in-loop@89c8 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
      end
      else if A <> '' then B := B + TRegEx.Replace(LowerCase(NodeStr(C, ASrc)), '\s+', '');  // dl:ok regex-created-in-loop@806e, concat-in-loop@806e -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use; REVIEWED 2026-12-25 INT28: a for has two ends, so at most two parts
    end;
    if (A = '') or (B = '') then Exit;
    Result := if TRegEx.IsMatch(NodeStr(AFor, ASrc), '^[^;]*?\bdownto\b', [roIgnoreCase]) then B + '..' + A else A + '..' + B;
  end;

  { 2.8 PREC28-B: a for statement around the read, inside the routine, has the ends AEnds of the loop AFill above }
  function ReadInLoopOver(const AEnds: string; const AFill: TTSNode): Boolean;
  var
    N: TTSNode;
  begin
    Result := False;
    for var Nm: string in GuardNames(AEnds) do
      if AssignedInRange(ARoutine, ASrc, Nm, Integer(AFill.EndByte), Integer(AItem.StartByte)) then Exit;
    N := AItem;
    while not N.IsNull and not (N = ARoutine) do  // dl:ok nonminimal-bool@7ca4 -- REVIEWED 2026-12-25 INT28: TTSNode declares Equal only, no NotEqual
    begin
      if (N.NodeType = 'for') and (EndsOf(N) = AEnds) then Exit(True);
      N := N.Parent;
    end;
  end;

  { True when N, run to its end, has stored the elements: the sized for statement itself, or a bare
    begin..end / statement list holding one as its own member. }
  function Fills(const N: TTSNode): Boolean;
  var
    I      : Integer;
    StartN : TTSNode;
    BodyN  : TTSNode;
    C      : TTSNode;
    Bound  : string;
    Sized  : Boolean;
  begin
    Result := False;
    if N.NodeType = 'for' then
    begin
      StartN := N.ChildByField('start');
      BodyN  := N.ChildByField('body');
      Sized  := False;
      for I := 0 to N.NamedChildCount - 1 do
      begin
        C := N.NamedChild(I);
        if (C = StartN) or (C = BodyN) then Continue;
        Bound := TRegEx.Replace(LowerCase(NodeStr(C, ASrc)), '\s+', '');
        { sized only by the very array that is read: a bound over ANOTHER (dynamic / open) array may be an empty range }
        if TRegEx.IsMatch(Bound, '(high|length)\(' + TRegEx.Escape(LowerCase(AName)) + '\)') then Sized := True
        else if SameStaticRange(Bound) then Sized := True;
      end;
      if not Sized then
      begin
        var Ends: string := EndsOf(N);
        Sized := (Ends <> '') and (TRegEx.IsMatch(Ends, '^\d+\.\.\d+$') or ReadInLoopOver(Ends, N));
      end;
      Exit(Sized and StoresElement(BodyN));
    end;
    if (N.NodeType <> 'block') and (N.NodeType <> 'statements') then Exit;
    for I := 0 to N.NamedChildCount - 1 do
      if Fills(N.NamedChild(I)) then Exit(True);
  end;

  { True when a member of AList that ends before AStmt fills the array. }
  function EarlierMemberFills(const AList, AStmt: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result := False;
    for I := 0 to AList.NamedChildCount - 1 do
    begin
      if AList.NamedChild(I).EndByte > AStmt.StartByte then Exit;
      if Fills(AList.NamedChild(I)) then Exit(True);
    end;
  end;

var
  Stmt: TTSNode;
  List: TTSNode;
begin
  Result := False;
  if ARoutine.IsNull then Exit;
  Prefix := LowerCase(AName) + '[';
  Stmt   := AItem;
  while (not Result) and (not Stmt.IsNull) do
  begin
    if Stmt = ARoutine then Break;
    List := Stmt.Parent;
    if (not List.IsNull) and ((List.NodeType = 'block') or (List.NodeType = 'statements')) then
      Result := EarlierMemberFills(List, Stmt);
    Stmt := List;
  end;
end;

{ 1.68 FP168-FLOW: the jump a statement names -- 'exit', 'break', 'continue' -- or ''. }
function FlowJumpWord(const N: TTSNode; const ASrc: TBytes): string;
var
  C: TTSNode;
begin
  Result := '';
  C := N;
  if (not C.IsNull) and (C.NodeType = 'statement') and (C.NamedChildCount > 0) then C := C.NamedChild(0);
  if (not C.IsNull) and (C.NodeType = 'exprCall') then C := C.ChildByField('entity');
  if (not C.IsNull) and (C.NodeType = 'identifier') then
  begin
    Result := LowerCase(Trim(NodeStr(C, ASrc)));
    if (Result <> 'exit') and (Result <> 'break') and (Result <> 'continue') then Result := '';
  end;
end;

{ 1.68 FP168-FLOW: True when N names Exit / Break / Continue anywhere. }
function FlowHasJump(const N: TTSNode; const ASrc: TBytes): Boolean;
var
  I: Integer;
begin
  Result := False;
  if N.IsNull then Exit;
  if N.NodeType = 'identifier' then Exit(FlowJumpWord(N, ASrc) <> '');
  for I := 0 to N.NamedChildCount - 1 do
    if FlowHasJump(N.NamedChild(I), ASrc) then Exit(True);
end;

{ 1.68 FP168-FLOW: True when the case-arm body N stores AName (whole, an element or a field) or leaves
  the routine (raise / Exit) as one of its own top-level statements, before any statement that may
  jump. A store under an if / loop / with answers False. }
function EnumArmSettles(const N: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I  : Integer;
  Lhs: string;
begin
  Result := False;
  if N.IsNull then Exit;
  if N.NodeType = 'assignment' then
  begin
    Lhs := TRegEx.Replace(LowerCase(NodeStr(N.ChildByField('lhs'), ASrc)), '\s+', '');
    Exit((Lhs = LowerCase(AName)) or Lhs.StartsWith(LowerCase(AName) + '[') or Lhs.StartsWith(LowerCase(AName) + '.'));
  end;
  if (N.NodeType = 'raise') or (FlowJumpWord(N, ASrc) = 'exit') then Exit(True);
  if (N.NodeType = 'block') or (N.NodeType = 'statements') then
    for I := 0 to N.NamedChildCount - 1 do
    begin
      if EnumArmSettles(N.NamedChild(I), AName, ASrc) then Exit(True);
      if FlowHasJump(N.NamedChild(I), ASrc) then Break;
    end;
end;

{ 1.68 FP168-FLOW: counts the declarations of AVar (lowercased) under N -- locals and parameters,
  nested routines not entered -- and keeps the type text of the last one in AType. }
procedure CountVarDecls(const N: TTSNode; const AVar: string; const ASrc: TBytes; var ACount: Integer; var AType: string);
var
  I  : Integer;
  TyN: TTSNode;
begin
  if N.IsNull or (N.NodeType = 'defProc') or (N.NodeType = 'lambda') then Exit;
  if (N.NodeType = 'declVar') or (N.NodeType = 'declArg') then
  begin
    TyN := N.ChildByField('type');
    for I := 0 to N.NamedChildCount - 1 do
      if (N.NamedChild(I).NodeType = 'identifier') and SameText(Trim(NodeStr(N.NamedChild(I), ASrc)), AVar)
         and (TyN.IsNull or (N.NamedChild(I).StartByte < TyN.StartByte)) then
      begin
        Inc(ACount);
        AType := if TyN.IsNull then '' else LowerCase(Trim(NodeStr(TyN, ASrc)));
      end;
    Exit;
  end;
  for I := 0 to N.NamedChildCount - 1 do CountVarDecls(N.NamedChild(I), AVar, ASrc, ACount, AType);
end;

{ 1.68 FP168-FLOW: collects the members of every enum type named ATypeName under N (nested routines
  not entered): ASeen counts the declarations, ABad is set by a non-enum declaration or an explicit
  ordinal (`(a = 1)`). }
procedure CollectEnumMembers(const N: TTSNode; const ATypeName: string; const ASrc: TBytes;
  AOut: TList<string>; var ASeen: Integer; var ABad: Boolean);
var
  I  : Integer;
  TyN: TTSNode;
  V  : TTSNode;
begin
  if N.IsNull or (N.NodeType = 'defProc') or (N.NodeType = 'lambda') then Exit;
  if N.NodeType <> 'declType' then
  begin
    for I := 0 to N.NamedChildCount - 1 do CollectEnumMembers(N.NamedChild(I), ATypeName, ASrc, AOut, ASeen, ABad);
    Exit;
  end;
  if not SameText(Trim(NodeStr(N.ChildByField('name'), ASrc)), ATypeName) then Exit;
  Inc(ASeen);
  TyN := N.ChildByField('type');
  while (not TyN.IsNull) and (TyN.NodeType <> 'declEnum') and (TyN.NamedChildCount = 1) do TyN := TyN.NamedChild(0);
  ABad := ABad or TyN.IsNull or (TyN.NodeType <> 'declEnum');
  if ABad then Exit;
  for I := 0 to TyN.NamedChildCount - 1 do
  begin
    V := TyN.NamedChild(I);
    if V.NodeType <> 'declEnumValue' then Continue;
    ABad := ABad or not V.ChildByField('value').IsNull;
    AOut.Add(LowerCase(Trim(NodeStr(V.ChildByField('name'), ASrc))));
  end;
end;

{ 1.68 FP168-FLOW: the members of the enum type of the case selector ASel -- an identifier the routine
  declares exactly once with a bare type name, that type an enum declared once in this unit with no
  explicit ordinal. False (AOut undefined) for anything else. }
function SelectorEnumMembers(const ASel, ARoutine: TTSNode; const ASrc: TBytes; AOut: TList<string>): Boolean;
var
  I    : Integer;
  Cnt  : Integer;
  Seen : Integer;
  Ty   : string;
  Bad  : Boolean;
  Root : TTSNode;
begin
  Cnt := 0;
  Ty  := '';
  if (not ASel.IsNull) and (ASel.NodeType = 'identifier') then
    for I := 0 to ARoutine.NamedChildCount - 1 do
      CountVarDecls(ARoutine.NamedChild(I), Trim(NodeStr(ASel, ASrc)), ASrc, Cnt, Ty);
  Result := (Cnt = 1) and TRegEx.IsMatch(Ty, '^[a-z_][a-z0-9_]*$');
  if not Result then Exit;
  Seen := 0;
  Bad  := False;
  Root := ARoutine;
  while not Root.Parent.IsNull do Root := Root.Parent;
  CollectEnumMembers(Root, Ty, ASrc, AOut, Seen, Bad);
  Result := (Seen = 1) and (not Bad) and (AOut.Count > 0);
end;

{ 1.68 FP168-FLOW: True when the case statement N has no else, its labels are bare member names
  (scoped `TKind.kA` read by its last part) covering every member of the selector's unit enum, and
  every arm settles AName (EnumArmSettles). }
function EnumCaseSettles(const N, ARoutine: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I, J   : Integer;
  C, Lbl : TTSNode;
  Sel, L : TTSNode;
  Members: TList<string>;
  Covered: TList<string>;
  Nm     : string;
begin
  Sel    := Default(TTSNode);
  Result := True;
  for I := 0 to N.NamedChildCount - 1 do
  begin
    C := N.NamedChild(I);
    Result := Result and (C.NodeType <> 'kElse');
    if Sel.IsNull and (C.NodeType <> 'caseCase') and not C.NodeType.StartsWith('k') then Sel := C;
  end;
  if not Result then Exit;
  Members := TList<string>.Create;
  Covered := TList<string>.Create;
  try
    Result := SelectorEnumMembers(Sel, ARoutine, ASrc, Members);
    for I := 0 to N.NamedChildCount - 1 do
    begin
      C := N.NamedChild(I);
      if (not Result) or (C.NodeType <> 'caseCase') then Continue;
      Lbl := C.ChildByField('label');
      Result := (not Lbl.IsNull) and EnumArmSettles(C.ChildByField('body'), AName, ASrc);
      { named children only: the ',' and ':' of a caseLabel are anonymous tokens }
      if not Lbl.IsNull then
        for J := 0 to Lbl.NamedChildCount - 1 do
        begin
          L := Lbl.NamedChild(J);
          if L.NodeType = 'exprDot' then L := L.ChildByField('rhs');
          Result := Result and (not L.IsNull) and (L.NodeType = 'identifier');
          if Result then Covered.Add(LowerCase(Trim(NodeStr(L, ASrc))));
        end;
    end;
    for Nm in Members do
      Result := Result and (Covered.IndexOf(Nm) >= 0);
  finally
    Covered.Free;
    Members.Free;
  end;
end;

{ 1.68 FP168-FLOW: True when the statement N, run to its end, has settled AName through a fully
  covering enum case: N is such a case, a with around one (2.12), or a bare begin..end / statement list holding one as its own
  member before any statement that may jump. }
function EnumCaseSettlesStmt(const N, ARoutine: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I: Integer;
begin
  Result := False;
  if N.NodeType = 'case' then Exit(EnumCaseSettles(N, ARoutine, AName, ASrc));
  if N.NodeType = 'with' then Exit(not N.ChildByField('body').IsNull and EnumCaseSettlesStmt(N.ChildByField('body'), ARoutine, AName, ASrc));
  if (N.NodeType <> 'block') and (N.NodeType <> 'statements') then Exit;
  for I := 0 to N.NamedChildCount - 1 do
  begin
    if EnumCaseSettlesStmt(N.NamedChild(I), ARoutine, AName, ASrc) then Exit(True);
    if FlowHasJump(N.NamedChild(I), ASrc) then Break;
  end;
end;
{ 1.68 FP168-MISC ORM3S-12: True when AExpr is a call -- under
ot / parentheses at most -- one of whose
  arguments is the bare identifier ALowName (lower case). }
function CallPassesVar(const AExpr: TTSNode; const ALowName: string; const ASrc: TBytes): Boolean;
var
  I      : Integer;
  N, Args: TTSNode;
begin
  Result := False;
  N := AExpr;
  while (not N.IsNull) and (N.NodeType <> 'exprCall') do
  begin
    if (N.NodeType <> 'exprUnary') and (N.NodeType <> 'exprParens') then Exit;
    var Inner: TTSNode := Default(TTSNode);
    for I := 0 to N.NamedChildCount - 1 do
      if not N.NamedChild(I).NodeType.StartsWith('k') then Inner := N.NamedChild(I);
    N := Inner;
  end;
  if N.IsNull then Exit;
  Args := N.ChildByField('args');
  if not Args.IsNull then
    for I := 0 to Args.NamedChildCount - 1 do
      if (Args.NamedChild(I).NodeType = 'identifier') and (LowerCase(Trim(NodeStr(Args.NamedChild(I), ASrc))) = ALowName) then Exit(True);
end;
{ 1.68 FP168-MISC ORM3S-12: True when the case arm AArm leaves no path on which the plain variable ALowName
  (lower case) is still unassigned at its end: the arm is that assignment, a divert (IsDivertStmt), or a
  begin..end / statement list one of whose DIRECT statements is such an assignment, divert or settled
  nested list. Also a call that receives the variable as a bare argument -- the statement itself, or the
  WHOLE condition of an if,
ot allowed (if not Z19_UpperQI(.., acc_QI) then exit;, ORM3 uPLANLIST.PAS):
  the read was reported MAY, so the flow lattice already counts that call as the write. Anything else inside
  a conditional is not inspected (not a proof) and answers False. }
function CaseArmSettles(const AArm: TTSNode; const ALowName: string; const ASrc: TBytes): Boolean;
var
  I  : Integer;
  Lhs: TTSNode;
  K  : string;
begin
  Result := False;
  if AArm.IsNull then Exit;
  if IsDivertStmt(AArm, ASrc) then Exit(True);
  K := AArm.NodeType;
  if (K = 'statement') and (AArm.NamedChildCount > 0) then Result := CaseArmSettles(AArm.NamedChild(0), ALowName, ASrc)
  else if K = 'assignment' then
  begin
    Lhs := AArm.ChildByField('lhs');
    Result := (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') and (LowerCase(Trim(NodeStr(Lhs, ASrc))) = ALowName);
  end
  else if (K = 'block') or (K = 'statements') then
  begin
    for I := 0 to AArm.NamedChildCount - 1 do
      if CaseArmSettles(AArm.NamedChild(I), ALowName, ASrc) then Exit(True);
  end
  else if (K = 'if') or (K = 'ifElse') then
  begin
    for I := 0 to AArm.NamedChildCount - 1 do
      if not AArm.NamedChild(I).NodeType.StartsWith('k') then Exit(CallPassesVar(AArm.NamedChild(I), ALowName, ASrc));
  end
  else
    Result := CallPassesVar(AArm, ALowName, ASrc);
end;

{ 1.68 FP168-MISC ORM3S-12: True when every label of the case arm AArm (the text before its body ABody) is a
  name -- an enum member, a..b of names -- not a number or character literal. The ruling covers a case over
  an ENUM: an integer selector (ItemIndex) has values outside its arms as a matter of course (-1). }
function CaseLabelsAreNames(const AArm, ABody: TTSNode; const ASrc: TBytes): Boolean;
var
  Len: Integer;
  Txt: string;
begin
  Result := False;
  if ABody.IsNull then Exit;
  Len := Integer(ABody.StartByte) - Integer(AArm.StartByte);
  if Len <= 0 then Exit;
  Txt := TEncoding.UTF8.GetString(ASrc, Integer(AArm.StartByte), Len);
  Txt := Trim(Txt).TrimRight([':']);
  Result := (Txt <> '') and TRegEx.IsMatch(Txt, '^\s*[A-Za-z_][\w.]*(\s*\.\.\s*[A-Za-z_][\w.]*)?(\s*,\s*[A-Za-z_][\w.]*(\s*\.\.\s*[A-Za-z_][\w.]*)?)*\s*$');
end;
{ 1.68 FP168-MISC ORM3S-12: True when the case selector ASel is a bare identifier the routine declares once with
  a bare type name, and THIS unit declares a type of that name (CountVarDecls / CollectEnumMembers, the walk
  FP168-FLOW's SelectorEnumMembers uses): such a case is FP168-FLOW's to judge -- full coverage silent there, a
  missing member or an explicit-ordinal enum (gA = 1, gB = 5: the gap values are legal) a warning. }
function SelectorTypeDeclaredHere(const ASel, ARoutine: TTSNode; const ASrc: TBytes): Boolean;
var
  I, Cnt, Seen: Integer;
  Ty          : string;
  Bad         : Boolean;
  Root        : TTSNode;
  Members     : TList<string>;
begin
  Result := False;
  if ASel.IsNull or (ASel.NodeType <> 'identifier') then Exit;
  Cnt := 0;
  Ty  := '';
  for I := 0 to ARoutine.NamedChildCount - 1 do
    CountVarDecls(ARoutine.NamedChild(I), Trim(NodeStr(ASel, ASrc)), ASrc, Cnt, Ty);
  if (Cnt <> 1) or not TRegEx.IsMatch(Ty, '^[a-z_][a-z0-9_]*$') then Exit;
  Root := ARoutine;
  while not Root.Parent.IsNull do Root := Root.Parent;
  Seen := 0;
  Bad  := False;
  Members := TList<string>.Create;
  try
    CollectEnumMembers(Root, Ty, ASrc, Members, Seen, Bad);
  finally
    Members.Free;
  end;
  Result := Seen > 0;
end;
{ 1.68 FP168-MISC ORM3S-12: True when the case statement ACase has no else, at least one arm, every arm labelled
  by names (CaseLabelsAreNames) and settling ALowName (CaseArmSettles), and a selector whose type this unit does
  not declare -- a selector type this unit declares is FP168-FLOW's to judge (SelectorTypeDeclaredHere): covered
  in full it is silent there, a missing member or an ordinal gap a true warning. The hint is for a selector whose
  type this unit cannot list (another unit's enum, a field selector), which is the ORM3S-12 shape. }
function UncoveredCaseSettles(const ACase, ARoutine: TTSNode; const ALowName: string; const ASrc: TBytes): Boolean;
var
  J     : Integer;
  C, Sel: TTSNode;
  Arms  : Integer;
begin
  Result := False;
  Arms := 0;
  Sel := Default(TTSNode);
  for J := 0 to ACase.NamedChildCount - 1 do
  begin
    C := ACase.NamedChild(J);
    if C.NodeType = 'kElse' then Exit;
    if C.NodeType <> 'caseCase' then
    begin
      if Sel.IsNull and not C.NodeType.StartsWith('k') then Sel := C;
      Continue;
    end;
    Inc(Arms);
    if not CaseLabelsAreNames(C, C.ChildByField('body'), ASrc) then Exit;
    if not CaseArmSettles(C.ChildByField('body'), ALowName, ASrc) then Exit;
  end;
  Result := (Arms > 0) and not SelectorTypeDeclaredHere(Sel, ARoutine, ASrc);
end;
{ 2.4 FPTAILS24: True when the case statement ACase HAS an else and every arm AND the else settle ALowName
  (CaseArmSettles): the case leaves no path on which the variable is unassigned. Labels may be anything -- the
  else catches every other value. }
function CoveredCaseSettles(const ACase: TTSNode; const ALowName: string; const ASrc: TBytes): Boolean;
var
  J     : Integer;
  Arms  : Integer;
  C     : TTSNode;
  InElse: Boolean;
  ElseOk: Boolean;
begin
  Result := False;
  Arms := 0;
  InElse := False;
  ElseOk := False;
  for J := 0 to ACase.NamedChildCount - 1 do
  begin
    C := ACase.NamedChild(J);
    if C.NodeType = 'kElse' then
    begin
      InElse := True;
      Continue;
    end;
    if InElse then
    begin
      if CaseArmSettles(C, ALowName, ASrc) then ElseOk := True;
      Continue;
    end;
    if C.NodeType <> 'caseCase' then Continue;
    Inc(Arms);
    if not CaseArmSettles(C.ChildByField('body'), ALowName, ASrc) then Exit;
  end;
  Result := (Arms > 0) and ElseOk;
end;
{ 2.4 FPTAILS24: how ALowName stands at the end of one branch of an if: 0 = a path may leave it unassigned (or
  the branch is not understood), 1 = settled on every path, 2 = settled except where an uncovered case (no else,
  UncoveredCaseSettles) matches no arm; ALine then holds that case's 1-based line. }
function BranchStanding(const ABranch, ARoutine: TTSNode; const ALowName: string; const ASrc: TBytes;
  out ALine: Integer): Integer;
var
  Br: TTSNode;
begin
  Result := 0;
  ALine := 0;
  Br := ABranch;
  if (Br.NodeType = 'statement') and (Br.NamedChildCount > 0) then Br := Br.NamedChild(0);
  if Br.NodeType = 'case' then
  begin
    if CoveredCaseSettles(Br, ALowName, ASrc) then Exit(1);
    if UncoveredCaseSettles(Br, ARoutine, ALowName, ASrc) then
    begin
      ALine := Integer(Br.StartPoint.Row) + 1;
      Exit(2);
    end;
    Exit;
  end;
  if CaseArmSettles(Br, ALowName, ASrc) then Result := 1;
end;
{ 2.4 FPTAILS24 (STATS.PAS shape): True when AIf is `if C then <case> else <case>` (positional children kIf,
  cond, kThen, then, kElse, else) and each branch settles ALowName (BranchStanding) except that at least one
  is an uncovered case. The only unassigned path is then that case's selector matching no arm -- the same hint as
  a case that is a plain earlier sibling. An if with no else leaves the condition-false path unassigned: False. }
function IfBranchesUncovered(const AIf, ARoutine: TTSNode; const ALowName: string; const ASrc: TBytes;
  out ALine: Integer): Boolean;
var
  I, ThenIx, ElseIx: Integer;
  StT, StE, LnT, LnE: Integer;
begin
  Result := False;
  ALine := 0;
  if (AIf.NodeType <> 'ifElse') or IsElseOfCase(AIf) then Exit;
  ThenIx := -1;
  ElseIx := -1;
  for I := 0 to AIf.ChildCount - 1 do
    if AIf.Child(I).NodeType = 'kThen' then ThenIx := I + 1
    else if AIf.Child(I).NodeType = 'kElse' then ElseIx := I + 1;
  if (ThenIx < 0) or (ElseIx < 0) or (ThenIx >= AIf.ChildCount) or (ElseIx >= AIf.ChildCount) then Exit;
  StT := BranchStanding(AIf.Child(ThenIx), ARoutine, ALowName, ASrc, LnT);
  StE := BranchStanding(AIf.Child(ElseIx), ARoutine, ALowName, ASrc, LnE);
  if (StT = 0) or (StE = 0) or ((StT = 1) and (StE = 1)) then Exit;
  ALine := if StT = 2 then LnT else LnE;
  Result := True;
end;
{ 1.68 FP168-MISC ORM3S-12 (owner ruling OQ10: hint). True when a `case` statement with NO else, every arm of
  which settles ALowName (CaseArmSettles) and is labelled by names (CaseLabelsAreNames), is an earlier sibling
  of ARead -- or of one of its ancestors below ARoutine -- in a statement list. That case then lies on every path
  to the read, and after it the variable is unassigned only on the path where the selector matches no arm. A
  selector whose type THIS unit declares is left to FP168-FLOW (SelectorTypeDeclaredHere).
  ALine: the case's 1-based line, else 0. }
function ReadAfterUncoveredCase(const ARead, ARoutine: TTSNode; const ALowName: string; const ASrc: TBytes;
  out ALine: Integer): Boolean;
var
  Cur, Par, Cs: TTSNode;
  I           : Integer;
begin
  Result := False;
  ALine := 0;
  Cur := ARead;
  while (not Cur.IsNull) and (Cur.StartByte >= ARoutine.StartByte) and (Cur.EndByte <= ARoutine.EndByte)
        and not ((Cur.StartByte = ARoutine.StartByte) and (Cur.EndByte = ARoutine.EndByte)) do
  begin
    Par := Cur.Parent;
    if Par.IsNull then Exit;
    if (Par.NodeType = 'block') or (Par.NodeType = 'statements') then
      for I := 0 to Par.NamedChildCount - 1 do
      begin
        Cs := Par.NamedChild(I);
        if Cs.EndByte > Cur.StartByte then Break;
        if (Cs.NodeType = 'statement') and (Cs.NamedChildCount > 0) then Cs := Cs.NamedChild(0);
        if (Cs.NodeType = 'case') and UncoveredCaseSettles(Cs, ARoutine, ALowName, ASrc) then
        begin
          ALine := Integer(Cs.StartPoint.Row) + 1;
          Exit(True);
        end;
        if (Cs.NodeType = 'ifElse') and IfBranchesUncovered(Cs, ARoutine, ALowName, ASrc, ALine) then Exit(True);
      end;
    Cur := Par;
  end;
end;
{ 1.68 FP168-FLOW (ORM3S-11, "DEB x13"): a `case` over an ENUM with no else whose labels name every
  member of the enum, and whose every arm either stores AName or leaves (raise / Exit):

    case Kind of
      kA: P := 1;
      kB: P := 2;
      kC: raise EInvalidOp.Create('..');
    end;
    Result := P;   <- reported "may be used before assigned" before this

  The CFG gives every case without an else a fall-through edge (an unmatched selector), which for
  an enum covered in full is a value the selector cannot hold. Recognised only when ALL of:
  - the case DOMINATES the read (an earlier member of the read's own statement list or of one
    that encloses it, as ReadIsLoopFilledElement walks);
  - it has no else (a case WITH an else is exhaustive in the CFG already);
  - its selector is a bare identifier the routine declares (a local or a parameter) with a bare
    type name, and that type is an enum declared in THIS unit, once, with no explicit ordinal
    (`(a = 1, b = 5)` has gaps a cast can land in);
  - every label is a bare member name (scoped `TKind.kA` is read by its last part); a range
    label, a constant or an expression answers False;
  - the labels cover every member;
  - every arm stores an element / field / the whole of AName as one of its own top-level
    statements, or raises / Exits, before any Break / Continue / Exit that comes first.
  Anything else answers False and the read stays reported. An enum variable that holds an
  out-of-range ordinal (a hard cast) is the one hole, the same trade the compiler-checked
  `for G := Low(T) to High(T)` widening in DRagLint.Analysis.Cfg makes. }
function ReadIsAfterExhaustiveEnumCase(const AItem, ARoutine: TTSNode; const AName: string;
  const ASrc: TBytes): Boolean;
var
  Stmt: TTSNode;
  List: TTSNode;
  I   : Integer;
begin
  Result := False;
  if ARoutine.IsNull or (Trim(AName) = '') then Exit;
  Stmt := AItem;
  while (not Result) and (not Stmt.IsNull) do
  begin
    if Stmt = ARoutine then Break;
    List := Stmt.Parent;
    if (not List.IsNull) and ((List.NodeType = 'block') or (List.NodeType = 'statements')) then
      for I := 0 to List.NamedChildCount - 1 do
      begin
        if Result or (List.NamedChild(I).EndByte > Stmt.StartByte) then Break;
        Result := EnumCaseSettlesStmt(List.NamedChild(I), ARoutine, AName, ASrc);
      end;
    Stmt := List;
  end;
end;
{ FPFIX24-3 P2 (used-before-assignment, MAY arm only): True when ATypeText declares an array and an element of
  AName is stored (`AName[..] := ..`, whitespace ignored) EARLIER in ARoutine than the read AItem -- on any path,
  nested routines excluded. A static array is a block of storage: once any element was written the array is
  "being filled", and a later whole-array pass (`Canvas.Polygon(Ps)`) or element read is not an uninitialised
  read of a local; the analysis cannot tell the elements apart, so it stays silent (BASICSF.pas:5663 shape:
  Ps[0] under a case, Ps[1..3] stored, then Polygon(Ps)). An array never written before the read, or written
  only AFTER it, still reports; so does the MUST arm (never assigned on any path), which this is not asked for.
  Examples: `Ps[0] := 1; Use(Ps)` -> True; `Use(Ps); Ps[0] := 1` -> False; a non-array AName -> False. }
function ReadFollowsElementWrite(const AItem, ARoutine: TTSNode; const AName, ATypeText: string;
  const ASrc: TBytes): Boolean;
var
  Prefix: string;
  Loops : string;  // '|i|j': variables of the for loops enclosing the node being scanned

  function Scan(const N: TTSNode): Boolean;  // dl:ok too-many-exit-points@5f7c -- REVIEWED 2026-12-23 INTFP24: recursive scan, each Exit is a found / not-found guard of one node kind; REVIEWED 2026-12-23 SELFLZ24: re-hashed after the INT24 merge; reason re-read and unchanged (guard exits only)
  var
    I: Integer;
    L: TTSNode;
    Saved, Lhs, Idx: string;
  begin
    Result := False;
    if N.IsNull or (N.StartByte >= AItem.StartByte) then Exit;
    if (N.NodeType = 'defProc') and (N.StartByte <> ARoutine.StartByte) then Exit;
    { FPFIX24-3R: a write indexed by a for variable covers only the range that loop proves, and
      ReadIsLoopFilledElement decides that: it does not count here. A counter-indexed write in a loop does. }
    if N.NodeType = 'for' then
    begin
      { INTFP24 (t4as1 soundness control): a loop bounded by High / Length of ANOTHER array may be an empty
        range (`for I := Low(ADyn) to High(ADyn) do Sums[0] := ..`), so nothing in it counts as a write --
        the same principle ReadIsLoopFilledElement applies. }
      for I := 0 to N.NamedChildCount - 1 do
      begin
        L := N.NamedChild(I);
        if (L = N.ChildByField('start')) or (L = N.ChildByField('body')) then Continue;
        Idx := TRegEx.Replace(LowerCase(NodeStr(L, ASrc)), '\s+', '');
        if TRegEx.IsMatch(Idx, '(high|length)\(\w') and
          not TRegEx.IsMatch(Idx, '(high|length)\(' + TRegEx.Escape(LowerCase(AName)) + '\)') then Exit;
      end;
      Saved := Loops;
      Loops := Loops + '|' + LowerCase(Trim(TRegEx.Replace(NodeStr(N.ChildByField('start'), ASrc), ':=.*$', '', [roSingleLine])));
      try
        for I := 0 to N.NamedChildCount - 1 do
          if Scan(N.NamedChild(I)) then Exit(True);
      finally
        Loops := Saved;
      end;
      Exit;
    end;
    if N.NodeType = 'assignment' then
    begin
      L := N.ChildByField('lhs');
      if not L.IsNull then
      begin
        Lhs := TRegEx.Replace(LowerCase(NodeStr(L, ASrc)), '\s+', '');
        Idx := Copy(Lhs, Length(Prefix) + 1, Pos(']', Lhs) - Length(Prefix) - 1);
        if Lhs.StartsWith(Prefix) and not (Loops + '|').Contains('|' + Idx + '|') then Exit(True);
      end;
    end;
    for I := 0 to N.NamedChildCount - 1 do
      if Scan(N.NamedChild(I)) then Exit(True);
  end;

begin
  Result := False;
  if not LowerCase(Trim(ATypeText)).StartsWith('array') then Exit;
  Prefix := LowerCase(AName) + '[';
  Loops  := '';
  Result := Scan(ARoutine);
end;
{ SHAPE 1b of used-before-assignment: `AStream.Read(pb[0], 2)`.

  A METHOD call cannot be resolved by name, so the parameter-mode oracle is
  silent; but every RTL Read / ReadBuffer (TStream, TFileStream, TStringReader,
  TBinaryReader ...) takes its FIRST argument by `var Buffer` and FILLS it. True
  when the item contains such a call whose first argument is an element of
  AName (`AName[...]`). Closed member list, first argument only; kept out of the
  extraction-hashed Lattices unit on purpose. (MStreams.pas:574.)

  1.52.1 SLZ-RULE2: the same for a FREE call to a Win32 API whose untyped
  `var Buffer` it fills -- ReadFile / ReadFileEx at argument 1
  (`ReadFile(Pipe, Buf[0], SizeOf(Buf) - 1, Got, nil)`, GitSince.pas:134). The
  library's parameter modes do not reach these external declarations, so the
  list is closed and by name; WriteFile (`const Buffer`) is deliberately absent. }
function ReadIsStreamFillArg(const AItem: TTSNode; const AName: string;
  const ASrc: TBytes): Boolean;
var
  Found: Boolean;
  LName: string;

  procedure Walk(const N: TTSNode);
  var I: Integer; Ent, Args: TTSNode; M, A0: string;
  begin
    if Found or N.IsNull then Exit;
    if N.NodeType = 'exprCall' then
    begin
      Ent  := N.ChildByField('entity');
      Args := N.ChildByField('args');
      if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') and (not Args.IsNull)
         and (Args.NamedChildCount > 0) then
      begin
        M := LowerCase(Trim(NodeStr(Ent.ChildByField('rhs'), ASrc)));
        A0 := TRegEx.Replace(LowerCase(NodeStr(Args.NamedChild(0), ASrc)), '\s+', '');
        if ((M = 'read') or (M = 'readbuffer')) and A0.StartsWith(LName + '[') then
        begin
          Found := True;
          Exit;
        end;
      end
      else if (not Ent.IsNull) and (Ent.NodeType = 'identifier') and (not Args.IsNull)
              and (Args.NamedChildCount > 1) then
      begin
        M := LowerCase(Trim(NodeStr(Ent, ASrc)));
        A0 := TRegEx.Replace(LowerCase(NodeStr(Args.NamedChild(1), ASrc)), '\s+', '');
        if ((M = 'readfile') or (M = 'readfileex')) and ((A0 = LName) or A0.StartsWith(LName + '[')) then
        begin
          Found := True;
          Exit;
        end;
      end;
    end;
    for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  Found := False;
  LName := LowerCase(Trim(AName));
  Walk(AItem);
  Result := Found;
end;

type
  { TMethodArgModes.HelperTargets' kept answers, shared by the files of a run. }
  IHelperTargets = interface
    ['{BDD02A7E-C609-4A2A-9258-5BE8714657F2}']
    function Map: TDictionary<string, TArray<string>>;
  end;

  THelperTargets = class(TInterfacedObject, IHelperTargets)
    strict private
      FMap: TDictionary<string, TArray<string>>;
    public
      constructor Create;
      destructor Destroy; override;
      function Map: TDictionary<string, TArray<string>>;
  end;

  { The open run (TFlowChecker.BeginRunMemo). It keeps its stores alive, so a store freed and another made at the
    same address are never taken for one. }
  THelperRun = record
    Thread    : TThreadID     ; { 0 = no run open }
    Store     : ISymbolStore  ;
    Lib       : ISymbolStore  ;
    Targets   : IHelperTargets;
  end;

var
  GHelperRun      : THelperRun;
  GHelperNameReads: Integer   ; { TFlowChecker.HelperNameReads }

constructor THelperTargets.Create;
begin
  inherited Create;
  FMap:= TDictionary<string, TArray<string>>.Create;
end;

destructor THelperTargets.Destroy;
begin
  FMap.Free;
  inherited Destroy;
end;

function THelperTargets.Map: TDictionary<string, TArray<string>>;
begin
  Result:= FMap;
end;

class procedure TFlowChecker.BeginRunMemo;
begin
  EndRunMemo;
  GHelperRun.Thread:= TThread.CurrentThread.ThreadID;
end;

class procedure TFlowChecker.EndRunMemo;
begin
  GHelperRun:= Default(THelperRun);
end;

class function TFlowChecker.HelperNameReads: Integer;
begin
  Result:= GHelperNameReads;
end;

class procedure TFlowChecker.ResetHelperNameReads;
begin
  GHelperNameReads:= 0;
end;

{ The kept answers for these two stores: the open run's on its own thread, else a new empty set. }
function HelperTargetsFor(const AStore, ALib: ISymbolStore): IHelperTargets;
begin
  if (GHelperRun.Thread = 0) or (GHelperRun.Thread <> TThread.CurrentThread.ThreadID) then Exit(THelperTargets.Create);
  if (not Assigned(GHelperRun.Targets)) or (GHelperRun.Store <> AStore) or (GHelperRun.Lib <> ALib) then
  begin
    GHelperRun.Store  := AStore;
    GHelperRun.Lib    := ALib;
    GHelperRun.Targets:= THelperTargets.Create;
  end;
  Result:= GHelperRun.Targets;
end;

type
  /// <summary>What a METHOD does with an argument, from the receiver's static type (index fact F1,
  /// ref_types): receiver type -> the method's overload set over that type's ancestry -> var/out.</summary>
  /// <remarks>Answers pmVar, pmOut or pmConst only when the proof is whole, and pmUnknown otherwise,
  /// which means "today's logic": no store, no ref_types table, no row, a receiver inside a `with`, a
  /// type name with more than one declaration none of which the unit's scope picks (its own unit's
  /// declaration wins, else the last used unit that declares the name; 1.69), an ancestry that cannot be
  /// followed to its end, a member that is not a method, a helper of an ancestor with a method of that name (a
  /// visible helper of the type itself answers in place of the type, 2.8; one of an unrelated type hides
  /// nothing, 1.69), or overloads that do not all
  /// say the same at this position. pmConst means "by value or const", and is withheld for an untyped or
  /// pointer-typed parameter; only the method by-value arm of used-before-assignment asks for it, as a post-pass, because
  /// the extractor fingerprint covers Flow.Lattices (spec 2026-11-06-liveness-out-args-by-value).
  /// One instance per file; not thread-safe; owns a TExprTypeReader, so it must not outlive the store.</remarks>
  TMethodArgModes = class
    strict private
      FStore : ISymbolStore;
      FLib   : ISymbolStore;
      FSrc   : TBytes;
      FReader: TExprTypeReader;
      FMemo  : TDictionary<string, TParamMode>;
      FFileId: Int64;
      FTargets: IHelperTargets; { HelperTargets answers: the run's (TFlowChecker.BeginRunMemo) or this file's own }
      { Lower-case used-unit name -> its place in the unit's uses (later = higher); nil until UnitRank first runs. }
      FRank  : TDictionary<string, Integer>;
      function SymbolsOf(const AName: string): TArray<TSymbol>;
    function SymbolsInSight(const AName: string): TArray<TSymbol>;
    function IsOwnerUnseen(const AMethod: TSymbol; const AOwner: string): Boolean;
      { The type each helper named AName extends (leaf, lower case; '' = the index did not record it), in store order;
        nil when no helper has the name. Kept: the owner of every same-named method is asked about, for each method. }
      function HelperTargets(const AName: string): TArray<string>;
      { True when a helper named AHelperLeaf extends the receiver's type or one of its ancestors (ATypeLeaf /
        AClosure), or names a target the index did not record; a helper of an unrelated type hides nothing. }
      function HelperHides(const AHelperLeaf, ATypeLeaf: string; AIsRecord, AScoped: Boolean;
        const AClosure: TArray<string>): Boolean;
      { 2.8 PREC28-B: the mode by the helper of ATypeLeaf that hides the type's own AMethod. pmUnknown unless every
        helper method of the name belongs to a helper of exactly this type that the file sees, and they all agree. }
      function HelperMode(const ATypeLeaf, AMethod: string; AIndex, AArgCount: Integer): TParamMode;
      function TypeIsOneDeclaration(const ATypeLeaf: string; out AIsRecord: Boolean): Boolean;
      { The place of a unit in this unit's scope: RANK_OWN_UNIT never (the caller decides that by file id),
        a used unit's place (a later one hides an earlier one), RANK_SYSTEM for System, RANK_NOT_VISIBLE else. }
      function UnitRank(const AUnit: string): Integer;
      { 1.69 READ169 (INBOX-uba-library-homonym-ancestry): of several declarations of ATypeLeaf, the one this
        unit sees -- its own unit's, else the one in the LAST used unit that declares it (Delphi scoping) -- and
        that declaration's whole ancestry by qualified name. False on a tie, on no visible declaration, or on an
        ancestor that cannot be followed. AOwners: lower-case qualified names of the type and its ancestors;
        AClosure: their lower-case leaf names. }
      function ScopedDeclaration(const ATypeLeaf: string; out AIsRecord: Boolean;
        out AOwners, AClosure: TArray<string>): Boolean;
      function MethodMode(const ATypeLeaf, AMethod: string; AIndex, AArgCount: Integer): TParamMode;
      { 2.8 PREC28-B: `GR32_Math.SinCos(A, P.Y, P.X)`: the mode by the routines of that name in the unit AUnit; without
        a unit every declaration of the name with that many parameters has to agree. }
      function UnitRoutineMode(const AUnit, ARoutine: string; AIndex, AArgCount: Integer): TParamMode;
    public
      /// <summary>Opens the unit's refs; costs one query.</summary>
      /// <param name="AStore">The project index; nil or not SQLite makes every answer pmUnknown.</param>
      /// <param name="ALib">The platform library index, or nil (an ancestor outside the project then
      /// cannot be followed, so such a type answers pmUnknown).</param>
      /// <param name="AFileId">The unit's id in AStore.</param>
      /// <param name="ASrc">The unit's source bytes, as the nodes were parsed from.</param>
      constructor Create(const AStore, ALib: ISymbolStore; AFileId: Int64; const ASrc: TBytes);
      destructor Destroy; override;
      /// <summary>The leaf name of the declared type of an expression such as `Local.Data` (2.8).</summary>
      /// <param name="AExpr">The expression node.</param>
      /// <returns>The name, or '' when the index does not tell it.</returns>
      function TypeLeaf(const AExpr: TTSNode): string;
      /// <summary>The mode of one argument of a dotted call.</summary>
      /// <param name="ACall">An exprCall node; a call whose entity is not `receiver.member` answers pmUnknown.</param>
      /// <param name="AIndex">0-based argument position.</param>
      /// <param name="AArgCount">The number of arguments the call passes.</param>
      /// <returns>pmVar, pmOut, pmConst or pmUnknown; see the class remarks.</returns>
      function ModeOfArg(const ACall: TTSNode; AIndex, AArgCount: Integer): TParamMode;
      /// <summary>True when a named type is a static array: every symbol of that name is a type alias
      /// written `array[...]`.</summary>
      /// <param name="ATypeText">A local's declared type text, written out or a type's name.</param>
      /// <returns>False on anything else, a pointer or a name the index does not know included.</returns>
      function IsStaticArrayType(const ATypeText: string): Boolean;
  end;

const
  { Not a Pascal identifier, so Descends answers tdNo for it exactly when the type's whole ancestry
    was followed and has no homonym. }
  ANCESTRY_COMPLETE_PROBE = '<no ancestor>';
  { UnitRank answers: a declaration in the unit itself outranks every used unit; System is below all of them. }
  RANK_OWN_UNIT    = MaxInt;
  RANK_SYSTEM      = 0;
  RANK_NOT_VISIBLE = -1;
  { An implementation uses clause comes after the interface one: its units hide the interface's. }
  RANK_IMPL_SECTION = 1_000_000;
  ROOT_CLASS_QNAME = 'system.tobject';
  ROOT_CLASS_LEAF  = 'tobject';

{ AText without its generic argument lists: `A.TList<T>.Add` -> `A.TList.Add`. }
function WithoutTypeArgs(const AText: string): string;
begin
  Result:= AText;
  if not AText.Contains('<') then Exit;
  var ReArgs: TRegEx:= TRegEx.Create('<[^<>]*>');
  var Before: string:= '';
  while Result <> Before do
  begin
    Before:= Result;
    Result:= ReArgs.Replace(Result, '');
  end;
end;

{ The last dotted part of a name, after its type arguments are cut. }
function LeafName(const AText: string): string;
begin
  Result:= WithoutTypeArgs(Trim(AText));
  var Dot: Integer:= Result.LastDelimiter('.');
  if Dot >= 0 then Result:= Result.Substring(Dot + 1);
end;

constructor TMethodArgModes.Create(const AStore, ALib: ISymbolStore; AFileId: Int64; const ASrc: TBytes);
begin
  inherited Create;
  FStore := AStore;
  FLib   := ALib;
  FSrc   := ASrc;
  FFileId:= AFileId;
  FReader:= TExprTypeReader.Create(AStore, ALib, AFileId, ASrc);
  FMemo  := TDictionary<string, TParamMode>.Create;
  FTargets:= HelperTargetsFor(AStore, ALib);
end;

destructor TMethodArgModes.Destroy;
begin
  FRank.Free;
  FMemo.Free;
  FReader.Free;
  inherited Destroy;
end;

function TMethodArgModes.SymbolsOf(const AName: string): TArray<TSymbol>;
begin
  Result:= FStore.FindSymbolsByExactName(AName);
  if FLib <> nil then Result:= Result + FLib.FindSymbolsByExactName(AName);
end;

{ SymbolsOf without the types and routines of units this file does not use. }
function TMethodArgModes.SymbolsInSight(const AName: string): TArray<TSymbol>;
begin
  Result:= NamedInReach(FStore, FFileId, AName);
  if FLib <> nil then Result:= Result + FLib.FindSymbolsByExactName(AName);
end;

{ AMethod belongs to AOwner (Unit.THelper) in a unit that this file does not use, or in its implementation section: a helper there changes no call here.
  A file without a uses clause (an include file) is not judged. }
function TMethodArgModes.IsOwnerUnseen(const AMethod: TSymbol; const AOwner: string): Boolean;
begin
  Result:= (AMethod.FileId <> FFileId) and (UnitRank(AOwner.Substring(0, Max(AOwner.LastIndexOf('.'), 0))) = RANK_NOT_VISIBLE) and (FRank.Count > 0)
    or IsHiddenFrom(AMethod, FFileId);
end;

function TMethodArgModes.HelperTargets(const AName: string): TArray<string>;
begin
  { The key is the name as written: a lookup spelled in another case may answer other rows. }
  if FTargets.Map.TryGetValue(AName, Result) then Exit;
  Inc(GHelperNameReads);
  Result:= nil;
  for var H: TSymbol in SymbolsOf(AName) do
    if H.IsHelper then Result:= Result + [LeafName(HelpedTypeText(H.Heritage)).ToLower];
  FTargets.Map.Add(AName, Result);
end;

function TMethodArgModes.HelperHides(const AHelperLeaf, ATypeLeaf: string; AIsRecord, AScoped: Boolean;
  const AClosure: TArray<string>): Boolean;
begin
  Result:= False;
  for var Target: string in HelperTargets(AHelperLeaf) do
  begin
    if (Target = '') or SameText(Target, ATypeLeaf) then Exit(True);
    if AScoped then
    begin
      for var C: string in AClosure do
        if C = Target then Exit(True);
    end
    else if AIsRecord then Continue { a record has no ancestry: only a helper of the record itself hides }
    else if FReader.Descends(ATypeLeaf, Target) <> tdNo then Exit(True);
  end;
end;

function TMethodArgModes.UnitRank(const AUnit: string): Integer;
begin
  if FRank = nil then
  begin
    FRank:= TDictionary<string, Integer>.Create;
    for var U: TUnitUse in FStore.GetUnitUsesForFile(FFileId) do
    begin
      var R: Integer:= 1 + U.StartLine;
      if U.Section = uusImplementation then Inc(R, RANK_IMPL_SECTION);
      FRank.AddOrSetValue(U.UnitName.ToLower, R);
    end;
  end;
  var L: string:= AUnit.ToLower;
  if FRank.TryGetValue(L, Result) then Exit;
  { A used unit written without its namespace: `Generics.Collections` is System.Generics.Collections. Two
    used units matching one declaration's unit rank the same, and ScopedDeclaration then declines the tie. }
  for var P: TPair<string, Integer> in FRank do
    if L.EndsWith('.' + P.Key) then Exit(P.Value);
  Result:= if L = 'system' then RANK_SYSTEM else RANK_NOT_VISIBLE;
end;

function TMethodArgModes.ScopedDeclaration(const ATypeLeaf: string; out AIsRecord: Boolean;
  out AOwners, AClosure: TArray<string>): Boolean;
var
  Best     : TSymbol;
  BestStore: ISymbolStore;
  BestRank : Integer;
  Tie      : Boolean;

  procedure Consider(const AFrom: ISymbolStore; AProject: Boolean);
  begin
    if AFrom = nil then Exit;
    for var S: TSymbol in AFrom.FindSymbolsByExactName(ATypeLeaf) do
    begin
      if (S.Kind not in [skClass, skInterface, skRecord]) or IsHiddenFrom(S, if AProject then FFileId else IN_LIBRARY) then Continue;
      var Q: string:= WithoutTypeArgs(S.QualifiedName);
      var Tail: string:= '.' + WithoutTypeArgs(S.Name);
      if not Q.EndsWith(Tail, True) then Continue;
      var R: Integer:= if AProject and (S.FileId = FFileId) then RANK_OWN_UNIT
                       else UnitRank(Q.Substring(0, Q.Length - Tail.Length));
      if R = RANK_NOT_VISIBLE then Continue;
      if R > BestRank then
      begin
        Best     := S;
        BestStore:= AFrom;
        BestRank := R;
        Tie      := False;
      end
      else if R = BestRank then
      begin
        if not SameText(Q, WithoutTypeArgs(Best.QualifiedName)) then Tie:= True
        { A forward declaration has the same name: keep the full one, it carries the ancestry. }
        else if (AFrom = BestStore) and (S.EndLine - S.StartLine > Best.EndLine - Best.StartLine) then Best:= S;
      end;
    end;
  end;

begin
  Result   := False;
  AIsRecord:= False;
  AOwners  := nil;
  AClosure := nil;
  BestRank := RANK_NOT_VISIBLE;
  Tie      := False;
  Consider(FStore, True);
  Consider(FLib, False);
  if (BestRank = RANK_NOT_VISIBLE) or Tie then Exit;
  AIsRecord:= Best.Kind = skRecord;
  AOwners  := [WithoutTypeArgs(Best.QualifiedName).ToLower];
  AClosure := [WithoutTypeArgs(Best.Name).ToLower];
  if not AIsRecord then
  begin
    { An ancestor that cannot be followed may declare another overload; TObject is the root either way. }
    for var A: TTypeAncestor in BestStore.GetTransitiveAncestors(Best.Id) do
      if A.Resolved and (A.SymbolId > 0) then
      begin
        var Anc: TSymbol:= BestStore.GetSymbolById(A.SymbolId);
        AOwners := AOwners + [WithoutTypeArgs(Anc.QualifiedName).ToLower];
        AClosure:= AClosure + [WithoutTypeArgs(Anc.Name).ToLower];
      end
      else if not SameText(LeafName(A.Name), ROOT_CLASS_LEAF) then Exit;
    if Best.Kind = skClass then
    begin
      AOwners := AOwners + [ROOT_CLASS_QNAME];
      AClosure:= AClosure + [ROOT_CLASS_LEAF];
    end;
  end;
  Result:= True;
end;

function TMethodArgModes.TypeIsOneDeclaration(const ATypeLeaf: string; out AIsRecord: Boolean): Boolean;
var
  QName: string;
begin
  AIsRecord:= False;
  QName    := '';
  for var S: TSymbol in SymbolsOf(ATypeLeaf) do
    if S.Kind in [skClass, skInterface, skRecord] then
    begin
      { A forward declaration has the same qualified name; another unit's type of this name does not. }
      if (QName <> '') and not SameText(QName, S.QualifiedName) then Exit(False);
      QName    := S.QualifiedName;
      AIsRecord:= S.Kind = skRecord;
    end;
  Result:= QName <> '';
end;

function TMethodArgModes.IsStaticArrayType(const ATypeText: string): Boolean;
const
  ARRAY_HEAD = '^array\s*\[';
var
  T: string;
begin
  T:= Trim(ATypeText);
  if T = '' then Exit(False);
  if T.StartsWith('array', True) then Exit(TRegEx.IsMatch(T, ARRAY_HEAD, [roIgnoreCase]));
  Result:= False;
  for var S: TSymbol in SymbolsInSight(T) do
  begin
    if (S.Kind <> skTypeAlias) or not TRegEx.IsMatch(Trim(S.Signature), ARRAY_HEAD, [roIgnoreCase]) then Exit(False);
    Result:= True;
  end;
end;

{ True when a by-value or const parameter of this written type really reads its argument.
  Pointer-typed parameters do not prove it: Delphi takes a static array's address implicitly, and the
  callee writes through the pointer (see the possible-def note in Flow.Lattices). The `P` + capital test
  belongs here and not in the oracle's closed list: a false "not proven" only leaves a rule silent. }
function ByValueParamReadsItsArgument(const ATypeText: string): Boolean;
const
  POINTER_SPELLING = '^(\^|pointer$|P[A-Z]|LP[A-Z])';
begin
  var T: string:= ATypeText;
  var Eq: Integer:= Pos('=', T);
  if Eq > 0 then T:= Copy(T, 1, Eq - 1);
  T:= Trim(T);
  Result:= (T <> '') and not TRegEx.IsMatch(T, POINTER_SPELLING)
           and not SameText(T, 'pointer');
end;

{ 2.9 FLOWPREC29: `const Buffer` without a type, as in Stream.Write: the routine reads the bytes it is given and may not
  write them. }
function IsUntypedConst(const AParam: TParamPart): Boolean;
begin
  Result:= SameText(AParam.Modifier, 'const') and (Trim(AParam.TypeText) = '');
end;

{ True when a call with AArgCount arguments fits the signature: it passes every parameter with no default. AMode: the
  mode at AIndex, pmConst for a by-value or const parameter that reads its argument, pmUnknown when nothing is proved. }
function TakesArguments(const ASignature: string; AIndex, AArgCount: Integer; out AMode: TParamMode): Boolean;
begin
  AMode:= pmUnknown;
  var PS: TArray<TParamPart>:= ParseSignatureParams(ASignature);
  var Required: Integer:= 0;
  for var P: TParamPart in PS do
    if not P.TypeText.Contains('=') then Inc(Required);
  Result:= InRange(AArgCount, Required, Length(PS)) and (AIndex <= High(PS));
  if not Result then Exit;
  if SameText(PS[AIndex].Modifier, 'var') then AMode:= pmVar
  else if SameText(PS[AIndex].Modifier, 'out') then AMode:= pmOut
  else if IsUntypedConst(PS[AIndex]) or (MatchText(PS[AIndex].Modifier, ['', 'const']) and ByValueParamReadsItsArgument(PS[AIndex].TypeText)) then AMode:= pmConst;
end;

function TMethodArgModes.HelperMode(const ATypeLeaf, AMethod: string; AIndex, AArgCount: Integer): TParamMode;
begin
  Result:= pmUnknown;
  var Seen: TParamMode:= pmUnknown;
  for var S: TSymbol in SymbolsOf(AMethod) do
  begin
    var Parts: TArray<string>:= WithoutTypeArgs(S.QualifiedName).Split(['.']);
    if (S.Kind <> skMethod) or (Length(Parts) < 3) then Continue; { unit, helper, method }
    var Targets: TArray<string>:= HelperTargets(Parts[High(Parts) - 1]);
    if Targets = nil then Continue; { a class, not a helper }
    { an unrelated helper is let through by its target alone; one of an ancestor is not followed here }
    if (Length(Targets) <> 1) or (Targets[0] = '') then Exit;
    if not SameText(Targets[0], ATypeLeaf) then
      if FReader.Descends(ATypeLeaf, Targets[0]) = tdNo then Continue else Exit;
    var UnitName: string:= string.Join('.', Parts, 0, Length(Parts) - 2);
    var M: TParamMode;
    { 2.9: not in scope, so it is not called }
    if (S.FileId <> FFileId) and (IsHiddenFrom(S, FFileId) or (UnitRank(UnitName) = RANK_NOT_VISIBLE)) then Continue;
    { with overload the type's own method stays callable beside the helper's }
    if ContainsText(S.Signature, 'overload') or not TakesArguments(S.Signature, AIndex, AArgCount, M) then Exit;
    if (M = pmUnknown) or ((Seen <> pmUnknown) and (M <> Seen)) then Exit;
    Seen:= M;
  end;
  Result:= Seen;
end;

function TMethodArgModes.MethodMode(const ATypeLeaf, AMethod: string; AIndex, AArgCount: Integer): TParamMode;
var
  IsRecord, Any, Scoped: Boolean;
  Seen, M: TParamMode;
  Owners, Closure: TArray<string>;
begin
  Result:= pmUnknown;
  Owners:= nil;
  Closure:= nil;
  { One declaration of the name: today's leaf-based proof. Several: the one the unit's scope picks (1.69). }
  Scoped:= not TypeIsOneDeclaration(ATypeLeaf, IsRecord);
  if Scoped and not ScopedDeclaration(ATypeLeaf, IsRecord, Owners, Closure) then Exit;
  { An ancestor that cannot be followed may declare another overload. A record has no ancestry. }
  if (not Scoped) and (not IsRecord) and (FReader.Descends(ATypeLeaf, ANCESTRY_COMPLETE_PROBE) <> tdNo) then Exit;
  Any := False;
  Seen:= pmUnknown;
  for var S: TSymbol in SymbolsOf(AMethod) do
  begin
    var OwnerQ: string:= WithoutTypeArgs(S.QualifiedName);
    var Dot: Integer:= OwnerQ.LastDelimiter('.');
    if Dot <= 0 then Continue;
    OwnerQ:= OwnerQ.Substring(0, Dot);
    var Owner: string:= LeafName(OwnerQ);
    var Mine: Boolean:= False;
    if Scoped then
    begin
      for var O: string in Owners do
        if SameText(O, OwnerQ) then Mine:= True;
    end
    else
    begin
      Mine:= SameText(Owner, ATypeLeaf);
      if (not Mine) and not IsRecord then
      begin
        var D: TDescent:= FReader.Descends(ATypeLeaf, Owner);
        if D = tdUnknown then Exit;
        Mine:= D = tdYes;
      end;
    end;
    if not Mine then
    begin
      { A helper's method hides the type's own, and a helper is no ancestor. }
      if (S.Kind = skMethod) and not IsOwnerUnseen(S, OwnerQ) and HelperHides(Owner, ATypeLeaf, IsRecord, Scoped, Closure) then
        Exit(if Scoped then pmUnknown else HelperMode(ATypeLeaf, AMethod, AIndex, AArgCount));
      Continue;
    end;
    if S.Kind not in [skMethod, skConstructor] then Exit; { a field or a property of this name }
    if not TakesArguments(S.Signature, AIndex, AArgCount, M) then Continue;
    if (M = pmUnknown) or (Any and (M <> Seen)) then Exit;
    Any := True;
    Seen:= M;
  end;
  if Any then Result:= Seen;
end;

function TMethodArgModes.TypeLeaf(const AExpr: TTSNode): string;
begin
  if not FReader.TypeLeafOf(AExpr, Result) then Result:= '';
end;

function TMethodArgModes.UnitRoutineMode(const AUnit, ARoutine: string; AIndex, AArgCount: Integer): TParamMode;
begin
  Result:= pmUnknown;
  var Clear: Boolean:= True;
  var Any: Boolean:= False;
  for var S: TSymbol in SymbolsInSight(ARoutine) do
  begin
    if (AUnit <> '') and not SameText(S.QualifiedName, AUnit + '.' + ARoutine) then Continue;
    { a routine of a DLL bound at run time is a variable; a routine of this name in another unit says nothing about it }
    if S.Kind in [skVarDecl, skConstDecl] then Exit(pmUnknown);
    var PS: TArray<TParamPart>:= ParseSignatureParams(S.Signature);
    if (AArgCount <> Length(PS)) or (AIndex > High(PS)) then Continue;
    { an untyped var parameter takes everything, so an overload of another type does not matter }
    if (PS[AIndex].TypeText = '') and MatchText(PS[AIndex].Modifier, ['var', 'out']) then Exit(pmVar);
    var M: TParamMode:= if SameText(PS[AIndex].Modifier, 'var') then pmVar
      else if SameText(PS[AIndex].Modifier, 'out') then pmOut
      else if ByValueParamReadsItsArgument(PS[AIndex].TypeText) or IsUntypedConst(PS[AIndex]) then pmConst
      else pmUnknown;
    Clear:= Clear and (M <> pmUnknown) and (not Any or (M = Result));
    Any:= True;
    Result:= M;
  end;
  if not Clear then Result:= pmUnknown;
end;

function TMethodArgModes.ModeOfArg(const ACall: TTSNode; AIndex, AArgCount: Integer): TParamMode;
var
  Leaf: string;
begin
  Result:= pmUnknown;
  var Ent: TTSNode:= ACall.ChildByField('entity');
  if not Ent.IsNull and (Ent.NodeType = 'identifier') then Exit(UnitRoutineMode('', NodeStr(Ent, FSrc), AIndex, AArgCount));
  if Ent.IsNull or (Ent.NodeType <> 'exprDot') then Exit;
  var Member: TTSNode:= Ent.ChildByField('rhs');
  if Member.IsNull or (Member.NodeType <> 'identifier') then Exit;
  { Inside a `with` a bare receiver may be a member of the with-expression: see TExprTypeReader. }
  var Up: TTSNode:= ACall.Parent;
  while not Up.IsNull do
  begin
    if Up.NodeType = 'with' then Exit;
    Up:= Up.Parent;
  end;
  if not FReader.TypeLeafOf(Ent.ChildByField('lhs'), Leaf) then
    Exit(UnitRoutineMode(Trim(NodeStr(Ent.ChildByField('lhs'), FSrc)), NodeStr(Member, FSrc), AIndex, AArgCount));
  { Raw spelling in the key: FindSymbolsByExactName is byte-exact first, as for the ParamMd key. }
  var Key: string:= Leaf + '.' + NodeStr(Member, FSrc) + '#' + IntToStr(AIndex) + '/' + IntToStr(AArgCount);
  if FMemo.TryGetValue(Key, Result) then Exit;
  Result:= MethodMode(Leaf, NodeStr(Member, FSrc), AIndex, AArgCount);
  FMemo.Add(Key, Result);
end;

{ A comment is a named child of an argument list, so with one in it positions are not known. }
function ArgsArePositional(const AArgs: TTSNode): Boolean;
begin
  Result:= True;
  for var I: Integer := 0 to AArgs.NamedChildCount - 1 do
    if AArgs.NamedChild(I).NodeType.Contains('omment') then Exit(False);
end;

{ SHAPE 1c of used-before-assignment: `Reader.Fill(Buf[0], 8)` with Fill's parameter `var B`.

  The lattice cannot see this and must not: Flow.Lattices is extraction-hashed and asks the mode
  oracle only for a bare-name callee, so the read reaches the replay in CheckRoutine. This withdraws
  it there, and the possible-def it records is untouched, so nothing else moves.

  True only when the item writes the local through such an argument AND no other mention of the
  local remains in the item: `R.Fill(Buf[0], Buf[1])` and `R.Fill(Buf[Buf[1]], 8)` really read it.

  ONLY STORAGE THE LOCAL ITSELF HOLDS counts as a write of it. `R.Fill(P^, 8)`, `R.Fill(P[0], 8)` and
  `R.Fill(Obj.F, 8)` read P and Obj to find the target, which is the defect this rule exists for,
  and `R.Fill(Rec.Obj.F, 8)` and `R.Fill(Arr[0].F, 8)` have a hop whose type this does not know. So:
  a static array's element, or one field of a record, and nothing else. }
function ReadIsTypedMethodWriteArg(const AItem: TTSNode; ARead: Integer; const ASrc: TBytes;
  AVars: TRoutineVarTable; AModes: TMethodArgModes; const AStore: ISymbolStore; AFileId: Int64;
  const ARecMethodDef: TRecordMethodDefPredicate): Boolean;
var
  Written, Other: Boolean;

  function IsTheLocal(const N: TTSNode): Boolean;
  begin
    Result:= (not N.IsNull) and (N.NodeType = 'identifier')
             and (AVars.IndexOfAt(LowerCase(NodeStr(N, ASrc)), Integer(N.StartByte)) = ARead);
  end;

  function IsStoredRecord(const ATypeText: string): Boolean;
  begin
    Result:= IsRecordType(ATypeText, AStore, AFileId) or ARecMethodDef(ATypeText, '');
  end;

  function ArgIsOwnStorage(const AArg: TTSNode): Boolean;
  var
    TypeText: string;
  begin
    TypeText:= AVars.Get(ARead).TypeText;
    Result:= if AArg.NodeType = 'exprSubscript' then
               IsTheLocal(AArg.ChildByField('entity')) and AModes.IsStaticArrayType(TypeText)
             else
               (AArg.NodeType = 'exprDot') and IsTheLocal(AArg.ChildByField('lhs'))
               and (AArg.ChildByField('rhs').NodeType = 'identifier') and IsStoredRecord(TypeText);
  end;

  { 2.8 PREC28-B: the local as a whole, when its storage is the value: a record or a static array. The API takes the
    address of either, whatever its header says. }
  function ArgIsWholeStorage(const AArg: TTSNode): Boolean;
  begin
    Result:= IsTheLocal(AArg) and (AModes.IsStaticArrayType(AVars.Get(ARead).TypeText) or IsStoredRecord(AVars.Get(ARead).TypeText));
  end;

  procedure Walk(const N: TTSNode; AAfterDot: Boolean); forward;

  { 2.8 PREC28-B: `Item.pszText := Buffer` with a static character array: the field gets the address, for a call that fills
    the array. A string target reads the text; without a known type the API's own field prefix decides. }
  function TakesAddress(const N: TTSNode): Boolean;
  begin
    var Lhs: TTSNode:= N.ChildByField('lhs');
    Result:= IsTheLocal(N.ChildByField('rhs')) and TRegEx.IsMatch(AVars.Get(ARead).TypeText, '^\s*array\s*\[[^\]]*\]\s*of\s+(Wide|Ansi)?Char\b', [roIgnoreCase])
             and not Lhs.IsNull and not ArrayOnlyReadAsText(N.ChildByField('rhs'), ASrc, AVars) and (MatchText(AModes.TypeLeaf(Lhs), ['PChar', 'PWideChar', 'PAnsiChar', 'LPWSTR', 'LPSTR', 'LPTSTR', 'LPCWSTR', 'LPCSTR'])
               or TRegEx.IsMatch(NodeStr(Lhs, ASrc), '\.(lp|psz|pwsz|pch|dwTypeData)\w*$'));
  end;

  { 2.8 PREC28-B: High(Temp.R), SizeOf(Temp.R): the compiler answers, the variable is not read. }
  function AsksForSize(const N: TTSNode): Boolean;
  begin
    var Args: TTSNode:= N.ChildByField('args');
    Result:= not Args.IsNull and (Args.NamedChildCount = 1) and (ArgIsOwnStorage(Args.NamedChild(0)) or IsTheLocal(Args.NamedChild(0)))
             and MatchText(NodeStr(N.ChildByField('entity'), ASrc), ['High', 'Low', 'SizeOf']);
  end;

  { 2.8 PREC28-B: Local.Data.Clear: a method of the record that is a field of the local fills it, as Local.Clear fills the
    local. Any method counts, the same trade as there. }
  function IsMethodOfField(const N: TTSNode): Boolean;
  begin
    var Lhs: TTSNode:= N.ChildByField('lhs');
    var Rhs: TTSNode:= N.ChildByField('rhs');
    Result:= not Lhs.IsNull and not Rhs.IsNull and (Lhs.NodeType = 'exprDot') and ArgIsOwnStorage(Lhs)
             and ARecMethodDef(AModes.TypeLeaf(Lhs), NodeStr(Rhs, ASrc));
  end;

  { 2.8 PREC28-B: no signature says it (untyped parameters, overloads), the name does: Move(Key[0], ..), Write(Buf[0], 4). }
  function ReadsByName(const ACall: TTSNode; AIndex: Integer): Boolean;
  begin
    var Name: string:= NodeStr(ACall.ChildByField('entity'), ASrc);
    Name:= Copy(Name, LastDelimiter('.', Name) + 1, MaxInt);
    Result:= (SameText(Name, 'Move') and (AIndex = 0)) or StartsText('Write', Name) or StartsText('Send', Name);
  end;

  { 2.9 GUARDS28: N, in the body of a with statement, may write the opened record: it assigns something, runs a method by its
    bare name, or hands something to a call that is not known to read it. `with R.Sub do Writeln(First)` only reads. }
  function MayWriteOpened(const N: TTSNode): Boolean;
  begin
    if (N.NodeType = 'assignment') or ((N.NodeType = 'statement') and (N.NamedChildCount > 0) and (N.NamedChild(0).NodeType <> 'exprCall')) then Exit(True);
    if N.NodeType = 'exprCall' then
    begin
      var Args: TTSNode:= N.ChildByField('args');
      if Args.IsNull then Exit(True);
      for var K: Integer:= 0 to Args.NamedChildCount - 1 do
        if MatchStr(Args.NamedChild(K).NodeType, ['identifier', 'exprDot', 'exprSubscript']) and not ReadsByName(N, K)
           and (AModes.ModeOfArg(N, K, Args.NamedChildCount) <> pmConst) then Exit(True);
    end;
    Result:= False;
    for var K: Integer:= 0 to N.NamedChildCount - 1 do
      if MayWriteOpened(N.NamedChild(K)) then Exit(True);
  end;

  { 2.8 PREC28-B: with Find.Range do First := 1: a record field opened by with is written there, as the local itself is. }
  function IsWithTarget(const N: TTSNode): Boolean;
  begin
    if N.Parent.IsNull or (N.Parent.NodeType <> 'with') or not ArgIsOwnStorage(N) then Exit(False);
    Result:= ((AModes.TypeLeaf(N) = '') or ARecMethodDef(AModes.TypeLeaf(N), '')) and MayWriteOpened(PartBehind(N.Parent, 'kDo'));
  end;

  procedure WalkCall(const N: TTSNode);
  begin
    if AsksForSize(N) then
    begin
      Written:= True;
      Exit;
    end;
    Walk(N.ChildByField('entity'), False);
    var Args: TTSNode:= N.ChildByField('args');
    if Args.IsNull then Exit;
    var Count: Integer:= Args.NamedChildCount;
    var Positional: Boolean:= ArgsArePositional(Args);
    for var I: Integer := 0 to Count - 1 do
    begin
      var Arg: TTSNode:= Args.NamedChild(I);
      { 2.8 PREC28-B: an unknown mode proves no read; by value is known as pmConst }
      if not ReadsByName(N, I) and ((ArgIsOwnStorage(Arg) and (not Positional or (AModes.ModeOfArg(N, I, Count) <> pmConst)))  // dl:ok boolean-expression-complexity@7124 -- REVIEWED 2026-12-25 INT28: one shape test; its terms are the cases the comment above names
        or (ArgIsWholeStorage(Arg) and (not Positional or (AModes.ModeOfArg(N, I, Count) = pmUnknown)))) then
      begin
        Written:= True;
        { The index expressions of `Buf[...]` are still reads; a record field has none. }
        if Arg.NodeType = 'exprSubscript' then
          for var J: Integer := 0 to Arg.NamedChildCount - 1 do
          begin
            if Arg.NamedChild(J) = Arg.ChildByField('entity') then Continue;
            Walk(Arg.NamedChild(J), False);
          end;
      end
      else
        Walk(Arg, False);
    end;
  end;

  procedure Walk(const N: TTSNode; AAfterDot: Boolean);
  var
    K: string;
  begin
    if N.IsNull or Other then Exit;
    K:= N.NodeType;
    if (K = 'type') or (K = 'typeref') or (K = 'varDef') then Exit;
    if K = 'identifier' then
    begin
      if (not AAfterDot) and IsTheLocal(N) then Other:= True;
      Exit;
    end;
    if (K = 'assignment') and TakesAddress(N) then
    begin
      Written:= True;
      Exit;
    end;
    if (K = 'assignment') and ArgIsOwnStorage(N.ChildByField('lhs')) and (N.ChildByField('lhs').NodeType = 'exprDot') then
    begin
      Walk(N.ChildByField('rhs'), False);
      Exit; { a store into a field of the record }
    end;
    if K = 'exprDot' then
    begin
      if IsMethodOfField(N) or IsWithTarget(N) then Written:= True
      else Walk(N.ChildByField('lhs'), False);
      Exit; { the rhs is a member name }
    end;
    if K = 'exprCall' then
    begin
      WalkCall(N);
      Exit;
    end;
    for var I: Integer := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), False);
  end;

begin
  Written:= False;
  Other  := False;
  Walk(AItem, False);
  Result:= Written and not Other;
end;

{ 2.8 PREC28-B: `on E: Exception do Log(E)` in a routine that also has a local E: the handler's own variable is read. }
function NamedByHandler(const AItem: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
begin
  Result:= False;
  var Up: TTSNode:= AItem;
  while not Up.IsNull do
  begin
    if (Up.NodeType = 'exceptionHandler') and TRegEx.IsMatch(NodeStr(Up, ASrc), '^on\s+' + TRegEx.Escape(AName) + '\s*:', [roIgnoreCase]) then Exit(True);
    Up:= Up.Parent;
  end;
end;

{ 2.8 PREC28-B: a statement above the read fills the local through a part of it or takes its address: `Load(4, Head.Sign)`, `with Head.Range do`, `Item.pszText := Buffer`.
  The lattice knows no such definition. The fill covers what follows it in its own statement list, nested statements
  included; behind a test it covers that arm only, while a fill inside the test itself covers both. 2.9 GUARDS28: a fill that
  is the body of a loop covers that body, for the loop may run no pass; one with two constant ends does run. }
function FilledThroughPart(const AItem, ARoutine: TTSNode; ARead: Integer; const ASrc: TBytes;  // dl:ok too-many-parameters@98c2 -- REVIEWED 2026-12-25 INT28: one internal helper; the values are the state of the one check that calls it
  AVars: TRoutineVarTable; AModes: TMethodArgModes; const AStore: ISymbolStore; AFileId: Int64;
  const ARecMethodDef: TRecordMethodDefPredicate): Boolean;

  function RunsForSure(const ALoop: TTSNode): Boolean;
  begin
    Result:= TRegEx.IsMatch(NodeStr(ALoop, ASrc), '^for\s+[^;]*?:=\s*(\d+|Low\s*\([^()]*\))\s+(down)?to\s+(\d+|High\s*\([^()]*\))\s+do\b', [roIgnoreCase]);
  end;

  function EndOfList(const AFill: TTSNode): Cardinal;
  begin
    var Cur: TTSNode:= AFill;
    while not Cur.Parent.IsNull and (Cur.StartByte <> ARoutine.StartByte) do
    begin
      var Up: TTSNode:= Cur.Parent;
      if MatchStr(Up.NodeType, ['block', 'statements', 'try', 'caseCase']) then Exit(Up.EndByte);
      if Up.NodeType.StartsWith('if') and (Up.NamedChildCount > 1) and (Cur.StartByte > Up.NamedChild(1).EndByte) then Exit(Cur.EndByte);
      if MatchStr(Up.NodeType, ['for', 'foreach', 'while']) and (Cur = PartBehind(Up, 'kDo')) and not RunsForSure(Up) then Exit(Cur.EndByte);
      Cur:= Up;
    end;
    Result:= Cur.EndByte;
  end;

  function Fills(const N: TTSNode): Boolean;
  begin
    Result:= (MatchStr(N.NodeType, ['exprCall', 'assignment']) or ((N.NodeType = 'exprDot') and (N.Parent.NodeType = 'with')))  // dl:ok boolean-expression-complexity@ad01 -- REVIEWED 2026-12-25 INT28: one shape test; its terms are the cases the comment above names
      and (N.EndByte <= AItem.StartByte) and (EndOfList(N) >= AItem.EndByte)
      and ReadIsTypedMethodWriteArg(N, ARead, ASrc, AVars, AModes, AStore, AFileId, ARecMethodDef);
  end;

  function Walk(const N: TTSNode): Boolean;
  begin
    if N.StartByte >= AItem.StartByte then Exit(False);
    if Fills(N) then Exit(True);
    Result:= False;
    for var K: Integer:= 0 to N.NamedChildCount - 1 do
      if Walk(N.NamedChild(K)) then Exit(True);
  end;

begin
  Result:= Walk(ARoutine);
end;

type
  { One argument's mode, whatever the call's shape. Answers pmUnknown when nothing is proved. }
  TArgModeAt = reference to function(const ACall: TTSNode; AIndex, ACount: Integer): TParamMode;

  { What one CFG item does with the routine's locals through call arguments. Every mention of a local
    named here is that argument, so `G.Two(X, X)` and `Use(X + G.Get(X))` name nothing. }
  TItemArgScan = record
    PureOut: TArray<Integer>; { bare `out` arguments of a call that certainly runs }
    ByValue: TArray<Integer>; { one bare by-value or const argument of a METHOD call }
  end;

  { Item -> its scan, once: the second solve asks for an item on every pass. One per routine; does not
    own the var table. }
  TArgScanMemo = class
  strict private
    FMemo: TDictionary<UInt64, TItemArgScan>;
    FVars: TRoutineVarTable;
    FSrc : TBytes;
    FMode: TArgModeAt;
  public
    constructor Create(AVars: TRoutineVarTable; const ASrc: TBytes; const AMode: TArgModeAt);
    destructor Destroy; override;
    function ScanOf(const AItem: TCfgItem): TItemArgScan;
  end;

  { TLiveness, except that a local held only by bare `out` arguments in an item is killed there and
    not used: the callee's contract is that it does not read an `out`. Everything but Transfer
    delegates, so the two cannot drift on the boundary or the join. Not thread-safe. }
  TOutAwareLiveness = class(TInterfacedObject, IDataFlowAnalysis<TArray<Boolean>>)
  strict private
    FBase: IDataFlowAnalysis<TArray<Boolean>>;
    FVars: TRoutineVarTable;
    FSrc : TBytes;
    FScan: TArgScanMemo;
  public
    constructor Create(const ABase: IDataFlowAnalysis<TArray<Boolean>>; AVars: TRoutineVarTable;
      const ASrc: TBytes; AScan: TArgScanMemo);
    function Direction: TFlowDir;
    function Bottom: TArray<Boolean>;
    function Boundary: TArray<Boolean>;
    function Join(const A, B: TArray<Boolean>): TArray<Boolean>;
    function Transfer(const ABlock: TCfgBlock; const AIn: TArray<Boolean>): TArray<Boolean>;
    function Equals(const A, B: TArray<Boolean>): Boolean; reintroduce;
  end;

{ The argument walk behind TItemArgScan. Which argument is `out` decides nothing unless the call
  certainly runs: `X := 1; if A and G.TryOut(X) then ..; Use(X)` keeps the store alive, so the right
  of and/or and an if-expression's branches never kill. Only a routine's vkLocal asks the oracle. }
function ScanItemArgs(const AItem: TCfgItem; const ASrc: TBytes; AVars: TRoutineVarTable;
  const AMode: TArgModeAt): TItemArgScan;
var
  Mentions, Outs, Values: TArray<Integer>;

  procedure Walk(const N: TTSNode; AMaybe: Boolean); forward;

  procedure WalkCall(const N: TTSNode; AMaybe: Boolean);
  begin
    var Ent: TTSNode:= N.ChildByField('entity');
    Walk(Ent, AMaybe);
    var Args: TTSNode:= N.ChildByField('args');
    if Args.IsNull then Exit;
    var Count: Integer:= Args.NamedChildCount;
    var Positional: Boolean:= ArgsArePositional(Args);
    for var I: Integer := 0 to Count - 1 do
    begin
      var Arg: TTSNode:= Args.NamedChild(I);
      var Idx: Integer:= -1;
      if Positional and (Arg.NodeType = 'identifier') then
        Idx:= AVars.IndexOfAt(LowerCase(NodeStr(Arg, ASrc)), Integer(Arg.StartByte));
      if (Idx < 0) or (AVars.Get(Idx).Kind <> vkLocal) then
      begin
        Walk(Arg, AMaybe);
        Continue;
      end;
      Inc(Mentions[Idx]);
      var Mode: TParamMode:= AMode(N, I, Count);
      if (Mode = pmOut) and not AMaybe then Inc(Outs[Idx])
      else if (Mode in [pmValue, pmConst]) and (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then Inc(Values[Idx]);
    end;
  end;

  function IsAndOr(const N: TTSNode): Boolean;
  begin
    var Op: TTSNode:= N.ChildByField('operator');
    var OpText: string:= if Op.IsNull then '' else LowerCase(Trim(NodeStr(Op, ASrc)));
    Result:= (OpText = 'and') or (OpText = 'or');
  end;

  procedure Walk(const N: TTSNode; AMaybe: Boolean);
  var
    K: string;
  begin
    if N.IsNull then Exit;
    K:= N.NodeType;
    if (K = 'type') or (K = 'typeref') or (K = 'varDef') then Exit;
    if K = 'identifier' then
    begin
      var Idx: Integer:= AVars.IndexOfAt(LowerCase(NodeStr(N, ASrc)), Integer(N.StartByte));
      if Idx >= 0 then Inc(Mentions[Idx]);
    end
    else if K = 'exprDot' then
      Walk(N.ChildByField('lhs'), AMaybe) { the rhs is a member name }
    else if K = 'exprCall' then
      WalkCall(N, AMaybe)
    else if (K = 'exprBinary') and IsAndOr(N) then
    begin
      Walk(N.ChildByField('lhs'), AMaybe);
      Walk(N.ChildByField('rhs'), True);
    end
    else if K = 'exprIf' then
    begin
      var Cond: TTSNode:= N.ChildByField('condition');
      Walk(Cond, AMaybe);
      for var I: Integer := 0 to N.NamedChildCount - 1 do
        if not (N.NamedChild(I) = Cond) then Walk(N.NamedChild(I), True);  // dl:ok nonminimal-bool@5e3f -- REVIEWED 2026-11-06: TTSNode declares = and no <>, so the rule's rewrite does not compile
    end
    else
      for var I: Integer := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), AMaybe);
  end;

begin
  Result:= Default(TItemArgScan);
  if AItem.Opaque then Exit;
  SetLength(Mentions, AVars.Count);
  SetLength(Outs, AVars.Count);
  SetLength(Values, AVars.Count);
  if AItem.Node.NodeType = 'assignment' then
  begin
    Walk(AItem.Node.ChildByField('rhs'), False);
    { A whole-variable target is no mention: that store is the item's own kill. }
    if AssignmentTargetIndex(AItem.Node, ASrc, AVars) < 0 then Walk(AItem.Node.ChildByField('lhs'), False);
  end
  else
    Walk(AItem.Node, False);
  for var I: Integer := 0 to AVars.Count - 1 do
    if Mentions[I] > 0 then
      if Outs[I] = Mentions[I] then Result.PureOut:= Result.PureOut + [I]
      else if (Mentions[I] = 1) and (Values[I] = 1) then Result.ByValue:= Result.ByValue + [I];
end;

constructor TArgScanMemo.Create(AVars: TRoutineVarTable; const ASrc: TBytes; const AMode: TArgModeAt);
begin
  inherited Create;
  FMemo:= TDictionary<UInt64, TItemArgScan>.Create;
  FVars:= AVars;
  FSrc := ASrc;
  FMode:= AMode;
end;

destructor TArgScanMemo.Destroy;
begin
  FMemo.Free;
  inherited Destroy;
end;

function TArgScanMemo.ScanOf(const AItem: TCfgItem): TItemArgScan;
const
  HIGH_HALF = 32;
begin
  var Key: UInt64:= (UInt64(AItem.Node.StartByte) shl HIGH_HALF) or UInt64(AItem.Node.EndByte);
  if FMemo.TryGetValue(Key, Result) then Exit;
  Result:= ScanItemArgs(AItem, FSrc, FVars, FMode);
  FMemo.Add(Key, Result);
end;

function IntInArray(AValue: Integer; const AItems: TArray<Integer>): Boolean;
begin
  Result:= False;
  for var X: Integer in AItems do
    if X = AValue then Exit(True);
end;

{ One item of TOutAwareLiveness, backwards. The caller owns the two scratch lists, so the store search
  in CheckRoutine replays exactly what the solve computed. }
procedure OutAwareBackward(const AIt: TCfgItem; const ASrc: TBytes; AVars: TRoutineVarTable;
  const APureOut: TArray<Integer>; AReads, ACallDefs: TList<Integer>; var ALive: TArray<Boolean>);

  procedure Gen(AList: TList<Integer>);
  begin
    for var X: Integer in AList do
      if not IntInArray(X, APureOut) then ALive[X]:= True;
  end;

begin
  if AIt.Opaque then
  begin
    for var J: Integer := 0 to AVars.Count - 1 do
      if AVars.Get(J).Kind = vkLocal then ALive[J]:= True;
    Exit;
  end;
  AReads.Clear;
  ACallDefs.Clear;
  if AIt.Node.NodeType = 'assignment' then
  begin
    var Tgt: Integer:= AssignmentTargetIndex(AIt.Node, ASrc, AVars);
    if Tgt >= 0 then ALive[Tgt]:= False;
    CollectReadsAndCallDefs(AIt.Node.ChildByField('rhs'), ASrc, AVars, AReads, ACallDefs);
    if Tgt < 0 then CollectReadsAndCallDefs(AIt.Node.ChildByField('lhs'), ASrc, AVars, AReads, ACallDefs);
  end
  else
    CollectReadsAndCallDefs(AIt.Node, ASrc, AVars, AReads, ACallDefs);
  for var X: Integer in APureOut do ALive[X]:= False;
  Gen(AReads);
  Gen(ACallDefs);
end;

constructor TOutAwareLiveness.Create(const ABase: IDataFlowAnalysis<TArray<Boolean>>;
  AVars: TRoutineVarTable; const ASrc: TBytes; AScan: TArgScanMemo);
begin
  inherited Create;
  FBase:= ABase;
  FVars:= AVars;
  FSrc := ASrc;
  FScan:= AScan;
end;

function TOutAwareLiveness.Direction: TFlowDir;
begin
  Result:= FBase.Direction;
end;

function TOutAwareLiveness.Bottom: TArray<Boolean>;
begin
  Result:= FBase.Bottom;
end;

function TOutAwareLiveness.Boundary: TArray<Boolean>;
begin
  Result:= FBase.Boundary;
end;

function TOutAwareLiveness.Join(const A, B: TArray<Boolean>): TArray<Boolean>;
begin
  Result:= FBase.Join(A, B);
end;

function TOutAwareLiveness.Equals(const A, B: TArray<Boolean>): Boolean;
begin
  Result:= FBase.Equals(A, B);
end;

function TOutAwareLiveness.Transfer(const ABlock: TCfgBlock; const AIn: TArray<Boolean>): TArray<Boolean>;
begin
  Result:= Copy(AIn); { AIn is the block's live-OUT; this returns live-IN }
  var Reads: TList<Integer>:= TList<Integer>.Create;
  var CallDefs: TList<Integer>:= TList<Integer>.Create;
  try
    for var I: Integer := ABlock.Items.Count - 1 downto 0 do
      OutAwareBackward(ABlock.Items[I], FSrc, FVars, FScan.ScanOf(ABlock.Items[I]).PureOut, Reads, CallDefs, Result);
  finally
    Reads.Free;
    CallDefs.Free;
  end;
end;

{ SHAPE 3 of used-before-assignment: partial record initialisation.

  True when every mention of AName in the item is a FIELD access `AName.F` and,
  for each such F, the routine contains an EARLIER assignment `AName.F := ...`.
  The definite-assignment lattice counts a partial write as defining the whole
  record, but an exception handler is also fed from the pre-try block (the
  "raised before anything ran" edge), where nothing is assigned: a handler that
  reads `HS.HeapErrorCode` after the try body's first statement set exactly that
  field was reported (uMain.pas:1213). Field-level and textual-order by design;
  it is applied to the MAY arm only, and a read of a field NOT assigned earlier
  (or of the whole record) stays reported. }
function ReadsOnlyFieldsAssignedEarlier(const AItem, ARoutine: TTSNode;
  const AName: string; const ASrc: TBytes): Boolean;
var
  Fields: TList<string>;
  Bad   : Boolean;
  LName : string;
  F     : string;

  procedure Scan(const N: TTSNode);
  var I: Integer; L: TTSNode; Fld: string;
  begin
    if Bad or N.IsNull then Exit;
    if N.NodeType = 'exprDot' then
    begin
      L := N.ChildByField('lhs');
      if (not L.IsNull) and (L.NodeType = 'identifier')
         and (LowerCase(Trim(NodeStr(L, ASrc))) = LName) then
      begin
        Fld := LowerCase(Trim(NodeStr(N.ChildByField('rhs'), ASrc)));
        if (Fld <> '') and (Fields.IndexOf(Fld) < 0) then Fields.Add(Fld);
        Exit;
      end;
    end;
    if (N.NodeType = 'identifier') and (LowerCase(Trim(NodeStr(N, ASrc))) = LName) then
    begin
      Bad := True;
      Exit;
    end;
    for I := 0 to N.NamedChildCount - 1 do Scan(N.NamedChild(I));
  end;

  function AssignedEarlier(const N: TTSNode; const AField: string): Boolean;
  var I: Integer; Lhs, L: TTSNode;
  begin
    Result := False;
    if N.IsNull or (N.StartByte >= AItem.StartByte) then Exit;
    if N.NodeType = 'assignment' then
    begin
      Lhs := N.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'exprDot') then
      begin
        L := Lhs.ChildByField('lhs');
        if (not L.IsNull) and (L.NodeType = 'identifier')
           and (LowerCase(Trim(NodeStr(L, ASrc))) = LName)
           and (LowerCase(Trim(NodeStr(Lhs.ChildByField('rhs'), ASrc))) = AField) then
          Exit(True);
      end;
    end;
    for I := 0 to N.NamedChildCount - 1 do
      if AssignedEarlier(N.NamedChild(I), AField) then Exit(True);
  end;

begin
  Result := False;
  LName  := LowerCase(Trim(AName));
  Fields := TList<string>.Create;
  try
    Bad := False;
    Scan(AItem);
    if Bad or (Fields.Count = 0) then Exit;
    for F in Fields do
      if not AssignedEarlier(ARoutine, F) then Exit;
    Result := True;
  finally
    Fields.Free;
  end;
end;

{ Vars that an EARLIER operand of an `and`/`or` chain assigns via a call argument,
  and which a LATER operand of the same chain may therefore read safely.

  Delphi short-circuits left to right, so

      if VerQueryValue(Pointer(Buf), '\', Pointer(Fixed), Len) and (Fixed <> nil)

  assigns Fixed in the left operand BEFORE the right one reads it -- but both
  operands are ONE AST node and therefore ONE CFG item, and the per-item replay
  tests every read against the state from BEFORE the item's own defs are applied.
  So the read of Fixed was reported as a use before assignment.

  CollectInterfaceDerefs already carries exactly this refinement for
  `not-assigned-interface` (its `LocallyAssigned` + `CollectLocalCallDefs`, and its
  header explains the `Supports(Intf, IFoo, V) and V.Method` idiom). The plain read
  check never had it. This is that same left-to-right refinement, extracted so the
  two checks cannot disagree about the same idiom.

  WHY HERE AND NOT INSIDE CollectReadsAndCallDefs: that function feeds liveness and
  several other rules, and dropping a read there would change what they see. This
  is consumed by the used-before-assignment read check only.

  WHY THIS SURFACED NOW: the shape above sits inside `if A then if B then ...`,
  and until the dangling-else `exprIf` arm was added to Cfg.pas.EmitStmt the whole
  nested `if` was ONE OPAQUE ITEM -- and opaque items are skipped by the read check
  entirely. Decomposing the nest correctly exposed this latent defect; the fix for
  one bug made a second one visible, which is the honest description of what
  happened rather than a new regression in the analysis itself. }
procedure CollectAndOrLeftDefs(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable; AAcc: TList<Integer>);

  procedure Walk(const N: TTSNode);
  var
    I  : Integer;
    Op, L, R: TTSNode;
    OpText: string;
    Reads, CallDefs: TList<Integer>;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'exprBinary' then
    begin
      Op := N.ChildByField('operator');
      OpText := '';
      if not Op.IsNull then OpText := LowerCase(Trim(NodeStr(Op, ASrc)));
      if (OpText = 'and') or (OpText = 'or') then
      begin
        L := N.ChildByField('lhs');
        R := N.ChildByField('rhs');
        Reads := TList<Integer>.Create;
        CallDefs := TList<Integer>.Create;
        try
          CollectReadsAndCallDefs(L, ASrc, AVars, Reads, CallDefs);
          for var LItem in CallDefs do
            if AAcc.IndexOf(LItem) < 0 then AAcc.Add(LItem);
        finally
          Reads.Free;
          CallDefs.Free;
        end;
        Walk(L);
        Walk(R);
        Exit;
      end;
    end;
    for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  Walk(ANode);
end;

{ True when S contains AWhat as a WHOLE identifier -- BOTH boundaries checked.

  ContainsAtIdentBoundary above checks only the left side, because its callers pin
  the right one by appending '.' or '(' to the name. A bare variable name cannot
  do that, so it needs its own test: without a right-boundary check, `Edges` would
  be found inside `EdgeList` and a store would be called protected by a handler
  that never mentions it. }
function ContainsWholeIdent(const S, AWhat: string): Boolean;
var P, L, N: Integer;
begin
  Result := False;
  L := Length(AWhat);
  N := Length(S);
  if (L = 0) or (N < L) then Exit;
  P := Pos(AWhat, S);
  while P > 0 do
  begin
    if ((P = 1) or (not IsNameChar(S[P - 1])))
       and ((P + L > N) or (not IsNameChar(S[P + L]))) then Exit(True);
    P := Pos(AWhat, S, P + 1);   { 3-arg System.Pos -- no StrUtils dependency }
  end;
end;

{ 2.7 RULEFIX27: True when ANext, a statement between the store AAsg and the try the caller looks for, assigns AName as a
  whole. The handler of that try then sees ANext's value, never AAsg's, so it cannot be what keeps AAsg alive.

  WHY: both guards below skipped EVERY assignment on the way to the try, one to the very same name included, so
  `L := TBox.Create; L := TBox.Create; try .. finally L.Free; end;` -- the textbook leak -- was silent.

  A plain value (nil, a constant) stays protected when a try AROUND the store names the variable in its handler: between
  `L := nil; L := TBox.Create;` the constructor can raise, and that handler then reads the nil. An object made by the first
  store is lost on the normal way whatever the handler does. }
function EndsStoreRun(const AAsg, ANext: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  Lhs  : TTSNode;
  Outer: TTSNode;
begin
  if ANext.NodeType <> 'assignment' then Exit(False);
  Lhs := ANext.ChildByField('lhs');
  if Lhs.IsNull or (Lhs.NodeType <> 'identifier') or not SameText(Trim(NodeStr(Lhs, ASrc)), Trim(AName)) then Exit(False);
  Result := True;
  if AAsg.ChildByField('rhs').NodeType.StartsWith('exprDot') or AAsg.ChildByField('rhs').NodeType.StartsWith('exprCall') then Exit;
  Outer := AAsg.Parent;
  while (not Outer.IsNull) and (Outer.NodeType <> 'defProc') and (Outer.NodeType <> 'lambda') do
  begin
    if Outer.NodeType = 'try' then
    begin
      var InHandler: Boolean := False;
      for var I: Integer := 0 to Outer.NamedChildCount - 1 do
      begin
        if (Outer.NamedChild(I).NodeType = 'kExcept') or (Outer.NamedChild(I).NodeType = 'kFinally') then InHandler := True
        else if InHandler and ContainsWholeIdent(LowerCase(NodeStr(Outer.NamedChild(I), ASrc)), LowerCase(Trim(AName))) then Exit(False);
      end;
    end;
    Outer := Outer.Parent;
  end;
end;

{ True when the store AAsg is the (possibly not last) member of a run of
  assignments immediately preceding a `try` whose except/finally MENTIONS AName.

  WHY: overwrite-before-read reported the nil-initialisation before a `try` as a
  dead store, and ITS ADVICE WAS WRONG -- deleting that store leaves an
  uninitialised variable to be tested or freed on the exception path, so
  following the finding converts correct code into a crash. Measured on this
  repo's own source at 56 findings, majority of this shape:

      Bindings := nil;                        <- reported as a dead store
      try
        Bindings := ExtractDfmEventBindings(...);
      except
        Bindings := nil;
      end;

  Liveness is right about the CFG and wrong about the code. `try..except` wires
  the handler edge from the END of the try body (Cfg.pas), modelling "the
  exception fired after the body's assignments ran", so the pre-try store is
  killed before any exception-path use is seen. That edge is deliberate and
  tuned -- used-before-assignment depends on the state it carries -- which is
  exactly the reasoning FreedInFinallyBlock above records for object-leak's
  identical cause. So this is again a SYNTACTIC guard scoped to the one wrong
  rule, not a change to the edge.

  THE RUN MATTERS. Five nil-inits before one shared `try` is the common form, so
  the walk skips over consecutive sibling assignments: protection covers every
  variable initialised between the previous statement and the `try`, not just the
  closest one. (object-leak's Cause A needs the same shape.)

  WHY "MENTIONS" AND NOT "READS": an assignment in the handler
  (`Bindings := nil` again) is itself a use for a managed type -- it releases the
  old value -- and a `finally` typically FREES rather than reads. Testing for any
  occurrence covers read, free and re-assign without having to classify them, and
  is the FP-safe direction for an `info` rule already recorded as majority-false.

  DELIBERATELY NOT the cheap version ("a try merely follows"): that suppresses a
  genuine dead store sitting before an unrelated try, which is the banned failure
  mode for this whole rule family -- the cheap fix for every one of these rules
  is to stop reporting near a `try`. A store before a try whose handler never
  names it STILL FIRES, and the guard test asserts exactly that.

  SHAPE F -- PROPOSED 2026-08-26, REJECTED 2026-08-26, and the rejection was
  REVERSED BY THE OWNER ON 2026-08-29. It is IMPLEMENTED, in
  OverwrittenInsideFollowingTry below. Do not re-derive this; the full history is
  docs\INBOX-Done\INBOX-dead-store-overwritten-inside-following-try.md.

  The proposal (OverwrittenInsideFollowingTry): also protect a store whose only
  OVERWRITE sits inside the body of a following try, handler silent about the
  name, variable read after the try:

      X := nil;                 <- reported as a dead store
      try
        X := TObject.Create;    <- the only overwrite, INSIDE the try body
      except
        Writeln('boom');        <- handler never mentions X
      end;
      R := X;                   <- X read AFTER the try

  If the body raises before the inner assignment completes, the read after the
  try observes the pre-try store; delete that store -- the rule's own advice --
  and the read is uninitialised. Implemented, it took overwrite-before-read on
  this repo from 29 to 25.

  WHY IT WAS FIRST REJECTED, AND WHY THAT ARGUMENT DID NOT SURVIVE: the
  objection was that it proves too much. The pretry guard's UnrelatedTry
  positive control was structurally IDENTICAL to the fixture above (store,
  following try whose body overwrites it, handler that never names it, read
  after) and asserted the finding MUST fire. There is no sound syntactic
  predicate separating the two -- "the overwrite is the first statement of the
  try body" does not, because a call in that position can raise first -- so any
  such predicate protects both or neither. The 2026-08-26 ruling took that as a
  reason to protect NEITHER.

  What settled it is that the same note already recorded the other horn:
  applied consistently, the exception-path argument indicts the control's OWN
  store too -- delete UnrelatedTry's Val := 1 and its Writeln(Val) prints
  garbage whenever the try raises. So "protects both or neither" was never a
  tie. One side of it asserted something false about the control's own fixture.

  OWNER RULING 2026-08-29, REVERSING 2026-08-26: "We really do not know where
  the exception might strike, so lets not report it." Both are protected. The
  UnrelatedTry control was accordingly rewritten to expect SILENCE, and
  replaced as a control by its try..FINALLY twin, which has teeth for the
  reason in the next paragraph. Neither guard was edited to make a build green:
  the assertion changed because the ruling changed, and the file says so.

  THE DISTINCTION THAT CARRIES THE WHOLE THING, established 2026-08-26 and
  still load-bearing: the exception-path argument is specific to try..EXCEPT.
  With an except handler and no re-raise, execution continues past the try's
  end, so a read after the try CAN observe the pre-try store on the exception
  path. Under try..FINALLY the exception propagates onward and the statements
  after the try are UNREACHABLE on that path, so the pre-try store really IS
  dead there and MUST still be reported. OverwrittenInsideFollowingTry is
  therefore EXCEPT-ONLY, and DLTester DLT.D2b1.DeadStoreOverwrittenInTry's
  TryFinallyTwin control exists to fail the moment that stops being true. }
function ProtectedByFollowingTry(const AAsg: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
const
  { Backstop on the walk to the try, not a tuning knob: a run of inits longer
    than this is not the shape being protected. }
  MAX_SIBLINGS_TO_TRY = 64;
var
  Cur, C: TTSNode;
  Nm, S : string;
  I     : Integer;
  Guard : Integer;
  SeenHandler: Boolean;

  { A single statement can arrive wrapped in a `statement` node -- the same
    wrapper the dangling-else fix had to unwrap in Cfg.pas.EmitStmt. }
  function Unwrap(const N: TTSNode): TTSNode;
  begin
    Result := N;
    if (not Result.IsNull) and (Result.NodeType = 'statement')
       and (Result.NamedChildCount = 1) then Result := Result.NamedChild(0);
  end;

begin
  Result := False;
  Nm := LowerCase(Trim(AName));
  if Nm = '' then Exit;

  { THE RUN TO THE TRY. Skipped: sibling ASSIGNMENTS (the several-inits-then-
    one-try form, as before) and -- D15, 2026-09-23 -- any other statement that
    never MENTIONS the name. Report.Deps.pas:686-693 has
    `for G := ... do ProjUnitsPerGroup[G] := nil;` between its nil-inits and
    the try..finally that frees them; the walk stopped at the `for`, never saw
    the try, and reported three stores the finally depends on. A statement that
    does not name the variable can neither read nor overwrite it, so it cannot
    change whether the handler observes this store. A statement that DOES name
    it still ends the run: the store is then read or overwritten before the
    try, and the handler is not what keeps it live. The handler test below is
    unchanged, so a try whose handler ignores the name still reports
    (DLTester DLT.T4cs3.OverwriteBeforeReadPretry, LoopThenUnrelatedTry). }
  { 2.8 PREC28-B: the walk stays on the statements themselves; the inside of `Beep;` has no next sibling. }
  Cur   := AAsg.NextNamedSibling;
  Guard := 0;
  while (not Cur.IsNull) and (Guard < MAX_SIBLINGS_TO_TRY) and ((Cur.NodeType = 'assignment')
    or ((Unwrap(Cur).NodeType <> 'try') and not ContainsWholeIdent(LowerCase(NodeStr(Cur, ASrc)), Nm))) do
  begin
    if EndsStoreRun(AAsg, Cur, Nm, ASrc) then Exit;
    Cur := Cur.NextNamedSibling;
    Inc(Guard);
  end;
  Cur := Unwrap(Cur);
  if Cur.IsNull or (Cur.NodeType <> 'try') then Exit;

  SeenHandler := False;
  for I := 0 to Cur.ChildCount - 1 do
  begin
    C := Cur.Child(I);
    { KEYWORDS ARE NAMED NODES in this grammar, so the handler section is found by
      walking children and watching for the keyword -- not by a field lookup. }
    if (C.NodeType = 'kExcept') or (C.NodeType = 'kFinally') then SeenHandler := True
    else if SeenHandler then
    begin
      if C.NodeType = 'kEnd' then Break;
      S := LowerCase(NodeStr(C, ASrc));
      if ContainsWholeIdent(S, Nm) then Exit(True);
    end;
  end;
end;

{ SHAPE F, per the owner ruling of 2026-08-29 that reversed 2026-08-26. The
  derivation, both rulings and the reason the first did not survive are in
  ProtectedByFollowingTry's comment block above; this comment states only the
  predicate and why each conjunct is load-bearing.

      X := nil;                 <- NOT reported
      try
        X := TObject.Create;    <- the only overwrite, INSIDE the try body
      except
        Writeln('boom');        <- handler never mentions X
      end;
      R := X;                   <- X read AFTER the try

  ProtectedByFollowingTry does not cover this: it requires the HANDLER to
  mention the name, and here the protection comes from where the OVERWRITE
  sits. The two are disjuncts, not alternatives.

  FOUR CONJUNCTS, and dropping any one of them turns this into the cheap
  "stop reporting near a try" fix that is the banned failure mode for this whole
  rule family. Each has a positive control in
  DLTester DLT.D2b1.DeadStoreOverwrittenInTry:

  1. THE HANDLER IS `except`, NOT `finally` (control: TryFinallyTwin). Under
     try..finally the exception propagates and the post-try code is unreachable
     on that path, so the pre-try store really is dead and must keep firing.
     This is the distinction the 2026-08-26 ruling ordered a revisit not to
     lose, and it is the only reason shape F is defensible at all.
  2. THE TRY BODY OVERWRITES THE NAME (control: implicit -- no body write means
     the store was never the one liveness killed here).
  3. THE NAME IS READ AFTER THE TRY (control: NeverReadAfterTry). With no
     post-try read there is no exception path that can OBSERVE the pre-try
     store, so there is nothing for it to protect and it is a genuine dead
     store.
  4. THE HANDLER FALLS THROUGH (control: HandlerContinues). Conjunct 1 is
     really a special case of this one: what makes try..finally different is
     that control does not reach the code after the try on the exception path.
     An `except Continue; end` or `except Exit; end` has exactly that property
     while still being an except, so the post-try read is unreachable there too
     and the pre-try store is genuinely dead.

     THIS CONJUNCT WAS NOT IN THE ORIGINAL PROPOSAL, and it was not derived from
     the note. It was MEASURED: with conjuncts 1-3 alone, this repo went 31 ->
     28, and one of the three silenced findings was
     DRagLint.Lint.RuleCatalog.pas:459 --

         Raw := '';
         try Raw := TSourceFile.ReadAllText(F, TEncoding.UTF8); except Continue; end;
         Root := TJSONObject.ParseJSONValue(Raw);

     -- where `Continue` means ParseJSONValue is never reached on the exception
     path and `Raw := ''` really is dead. Silencing it was a FALSE NEGATIVE
     introduced by the fix, and it is the reason a corpus delta must be read
     site by site rather than counted.

     DELIBERATELY ONLY UNCONDITIONAL TRANSFERS, at the top level of the handler.
     `except if X then Exit; end` still falls through on the other branch, so it
     stays protected -- silence is the direction the 2026-08-29 ruling asks for
     wherever the answer is genuinely unknown, and this is precisely such a
     case. StatementKeyword is REUSED from Cfg rather than re-rolled here: its
     own header records that comparing a statement's whole text against 'exit'
     is always false, because the node includes its semicolon.

  THE RUN, as in ProtectedByFollowingTry: several inits before one shared try is
  the common form, so consecutive sibling assignments are skipped to reach it.

  SCOPE, deliberately narrow: the post-try read is looked for among FOLLOWING
  SIBLINGS in the same statement list, then (2.5 FPFIX25-3) after each enclosing
  statement that is an entry of a statement list, up to the routine. A read in a
  sibling BRANCH (the else of the try's then) is never "after" and is not
  searched. That is the FP-safe direction for
  a rule whose advice, when wrong, tells the reader to delete a line that makes
  an exception path safe -- under-protecting costs a finding, over-protecting
  costs the rule its teeth. }
function OverwrittenInsideFollowingTry(const AAsg: TTSNode; const AName: string;
  const ASrc: TBytes): Boolean;
const
  { conjunct 3: how many enclosing statement lists the post-try read search climbs out of }
  MAX_TRY_READ_CLIMB = 16;
var
  Anc        : TTSNode;
  Level      : Integer;
  Cur, C, Nxt: TTSNode;
  Nm, S      : string ;
  I          : Integer;
  Guard      : Integer;
  SeenHandler: Boolean;
  IsExcept   : Boolean;
  BodyWrites : Boolean;
  FallsThru  : Boolean;

  { A single statement can arrive wrapped in a `statement` node -- the same
    wrapper the dangling-else fix had to unwrap in Cfg.pas.EmitStmt. }
  function Unwrap(const N: TTSNode): TTSNode;
  begin
    Result := N;
    if (not Result.IsNull) and (Result.NodeType = 'statement')
       and (Result.NamedChildCount = 1) then Result := Result.NamedChild(0);
  end;

  { True when ANode holds an UNCONDITIONAL transfer out of the handler, so
    control never reaches the code after the try on the exception path.
    Conjunct 4. A bare `raise` (re-raise) counts; so do exit/break/continue/halt,
    spelled via Cfg.StatementKeyword so the semicolon trap stays fixed in one
    place.

    THE HANDLER'S STATEMENT LIST IS A `statements` NODE (plural), CONFIRMED BY
    DUMPING THE TREE. The first cut of this function only unwrapped `statement`
    (singular) and so never looked inside; StatementKeyword returned '' for the
    wrapper, conjunct 4 never fired once, and the HandlerContinues control
    stayed red against a build that was supposed to fix it. Recursing into
    `statements` is what makes each of the list's statements top-level.

    A conditional transfer is deliberately NOT counted: `except if X then Exit;`
    leaves an `ifElse`/`if` node here, whose leading child is a keyword rather
    than an identifier, so StatementKeyword yields '' and the handler is treated
    as falling through. That is the silence direction the 2026-08-29 ruling asks
    for wherever the answer is genuinely unknown. }
  function HasTopLevelTransfer(const ANode: TTSNode): Boolean;
  var
    N: TTSNode;
    J: Integer;
    K: string ;
  begin
    Result := False;
    N := Unwrap(ANode);
    if N.IsNull then Exit;
    if N.NodeType = 'statements' then
    begin
      for J := 0 to N.NamedChildCount - 1 do
        if HasTopLevelTransfer(N.NamedChild(J)) then Exit(True);
      Exit;
    end;
    if N.NodeType = 'raise' then Exit(True);
    K := StatementKeyword(N, ASrc);
    { a bare `exit;` can arrive unwrapped as the identifier itself }
    if (K = '') and (N.NodeType = 'identifier') then
      K := LowerCase(Trim(NodeStr(N, ASrc)));
    Result := (K = 'exit') or (K = 'break') or (K = 'continue') or (K = 'halt');
  end;

  { conjunct 3 climb: True at the end of the routine -- no node, or a routine / anonymous method boundary }
  function IsRoutineEdge(const ANode: TTSNode): Boolean;
  begin
    Result := ANode.IsNull or (ANode.NodeType = 'defProc') or (ANode.NodeType = 'lambda');
  end;

  { conjunct 3 climb: True when ANode is an entry of a statement list (`statements`, or a begin..end `block`) }
  function IsListEntry(const ANode: TTSNode): Boolean;
  var
    P: TTSNode;
  begin
    P := ANode.Parent;
    Result := (not P.IsNull) and ((P.NodeType = 'statements') or (P.NodeType = 'block'));
  end;

  { True when ANode's subtree assigns to Nm as a WHOLE variable. Reads the
    assignment's lhs field rather than the node text, so `Other := X.Count`
    is not mistaken for a write to X. }
  function SubtreeAssignsName(const ANode: TTSNode): Boolean;
  var
    J  : Integer;
    Lhs: TTSNode;
  begin
    Result := False;
    if ANode.IsNull then Exit;
    if ANode.NodeType = 'assignment' then
    begin
      Lhs := ANode.ChildByField('lhs');
      if (not Lhs.IsNull)
         and (LowerCase(Trim(NodeStr(Lhs, ASrc))) = Nm) then Exit(True);
    end;
    for J := 0 to ANode.NamedChildCount - 1 do
      if SubtreeAssignsName(ANode.NamedChild(J)) then Exit(True);
  end;

begin
  Result := False;
  Nm := LowerCase(Trim(AName));
  if Nm = '' then Exit;

  { skip the run of sibling inits to reach the shared try. 2.5 FPFIX25-3: a COMMENT is a named sibling too --
    `X := 1500; // default` then `try` (DRagLint.CLI.pas DoQuery) stopped the run at the comment and never saw
    the try. A comment reads and writes nothing, so it is skipped like an init. }
  Cur   := Unwrap(AAsg.NextNamedSibling);
  Guard := 0;
  while (not Cur.IsNull) and ((Cur.NodeType = 'assignment') or (Cur.NodeType = 'comment')) and (Guard < 64) do  // dl:ok magic-literal@cfc8 -- REVIEWED 2026-11-21 SLZ-S04: literal 64; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
  begin
    if EndsStoreRun(AAsg, Cur, Nm, ASrc) then Exit;
    Cur := Unwrap(Cur.NextNamedSibling);
    Inc(Guard);
  end;
  if Cur.IsNull or (Cur.NodeType <> 'try') then Exit;

  { conjuncts 1 and 2, in one pass over the try's children. KEYWORDS ARE NAMED
    NODES in this grammar, so the body/handler split is found by watching for
    the keyword, not by a field lookup. }
  SeenHandler := False;
  IsExcept    := False;
  BodyWrites  := False;
  FallsThru   := True;
  for I := 0 to Cur.ChildCount - 1 do
  begin
    C := Cur.Child(I);
    if C.NodeType = 'kExcept' then
    begin
      SeenHandler := True;
      IsExcept    := True;
    end
    else if C.NodeType = 'kFinally' then
      SeenHandler := True
    else if not SeenHandler then
    begin
      if SubtreeAssignsName(C) then BodyWrites := True;
    end
    else
    begin
      { handler section: conjunct 4 }
      if C.NodeType = 'kEnd' then Break;
      if HasTopLevelTransfer(C) then FallsThru := False;
    end;
  end;
  if (not IsExcept) or (not BodyWrites) or (not FallsThru) then Exit;

  { conjunct 3: the name is read after the try. 2.5 FPFIX25-3: when the try's own statement list ends without a
    read, the search continues after the ENCLOSING statement, one statement list further out each step --
    `if C then X := 1 else begin X := 1500; try X := Load; except end; end; Use(X);` (DRagLint.CLI.pas, the
    best-effort sizeGuardMB default). Only a statement that sits in a statement list (`statements`, or the
    `block` of a begin..end) is climbed past, so a
    then-branch never searches its own else-branch, and the climb stops at the routine (a nested routine's
    caller code is not "after"). }
  Anc   := Cur;
  Level := 0;
  while (not Anc.IsNull) and (Level < MAX_TRY_READ_CLIMB) do
  begin
    Nxt   := Anc.NextNamedSibling;
    Guard := 0;
    while (not Nxt.IsNull) and (Guard < 512) do  // dl:ok magic-literal@ae06 -- REVIEWED 2026-11-21 SLZ-S04: literal 512; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    begin
      S := LowerCase(NodeStr(Nxt, ASrc));
      if ContainsWholeIdent(S, Nm) then Exit(True);
      Nxt := Nxt.NextNamedSibling;
      Inc(Guard);
    end;
    { climb to the nearest ancestor statement that is itself an entry of a statement list }
    Anc := Anc.Parent;
    while (not IsRoutineEdge(Anc)) and (not IsListEntry(Anc)) do
      Anc := Anc.Parent;
    if IsRoutineEdge(Anc) then Exit;
    Inc(Level);
  end;
end;

/// <summary>True when AAsg assigns the literal <c>nil</c> to a local whose
/// declared type is an interface -- i.e. the store RELEASES a reference rather
/// than producing a value.</summary>
/// <param name="AAsg">The assignment node under test.</param>
/// <param name="ASrc">Source bytes backing the node.</param>
/// <param name="ATypeText">The target's declared type text, verbatim from the
/// routine var table.</param>
/// <param name="AStore">Symbol store used to resolve the type's kind; may be
/// nil, in which case IsInterfaceType falls back to the 'I'+uppercase spelling
/// convention.</param>
/// <param name="AFileId">File id scoping the resolution (0 when no store).</param>
/// <returns>True when the store is a release and must not be reported as dead.</returns>
/// <remarks>
/// <para>Sibling of ProtectedByFollowingTry, and open for the same reason: the
/// rule was not merely noisy, ITS ADVICE WAS WRONG. For an interface variable
/// <c>X := nil</c> drops a reference, which for the last reference runs
/// _Release and therefore the destructor -- an observable side effect liveness
/// cannot see, because liveness models a store as producing a VALUE. Reported
/// 2026-08-25 against DataCopy, where TConfigurationService writes its INI file
/// in its destructor, so deleting the flagged line does not tidy the code, it
/// stops the file being written.</para>
/// <para>Deliberately narrow: ONLY the nil literal. A store of a non-nil
/// interface value that is overwritten before any read is still a genuine dead
/// store and still fires -- <c>X := nil</c> is the only shape that can have no
/// value purpose whatsoever, so the release is the only thing it can be for.
/// Exempting every <c>:= nil</c> instead would silence class references, where
/// there is no refcount and nothing observable happens.</para>
/// <para>v162 FP-ORM3C: an EMPTY ATypeText is an inline <c>var X:= F(..)</c>
/// whose type is inferred -- the var table holds no type to resolve. Only a
/// reference type can later take <c>nil</c>, and the function may return an
/// interface (ORM3 uAutoTest.pas:1729, <c>CADVM:= nil</c>), so the nil store
/// is treated as a possible release: a missed dead store, never wrong advice.</para>
/// </remarks>
function ReleasesInterfaceRef(const AAsg: TTSNode; const ASrc: TBytes;
  const ATypeText: string; const AStore: ISymbolStore; AFileId: Int64): Boolean;
var
  Rhs: TTSNode;
begin
  Result := False;
  Rhs := AAsg.ChildByField('rhs');
  if Rhs.IsNull then Exit;
  if not SameText(Trim(NodeStr(Rhs, ASrc)), 'nil') then Exit;
  Result := (Trim(ATypeText) = '') or IsInterfaceType(ATypeText, AStore, AFileId);
end;

{ 2.9 W3-2: True when AAsg empties a variable whose memory the compiler manages: that store gives the value back, it is not a value
  nobody reads.
    X := nil          an interface whose type is not indexed (the name starts with I), an anonymous method, a dynamic array
    V := Unassigned   a Variant (it lets go of the COM object)
    S := '', A := []  a string or a dynamic array that can hold something at this place and is not filled by the next statement
  A string is empty at the start of the routine: '' written into it there gives nothing back and stays a finding. }
function ReleasesManagedValue(const AAsg: TTSNode; const AName, ATypeText: string; const ASrc: TBytes;  // dl:ok too-many-exit-points@6c7e -- one exit per kind of empty value and type; joined they would read worse
  const AStore, ALibStore: ISymbolStore; AFileId: Int64): Boolean;
const
  STRING_TYPES : array[0..5] of string = ('string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring', 'utf8string');
  CLOSURE_TYPES: array[0..2] of string = ('tproc', 'tfunc', 'tpredicate');
  CLOSURE_WORDS = 'reference to';
  LOOPS        : array[0..3] of string = ('for', 'foreach', 'while', 'repeat');

  { AName is written at a place before ALimit, the store itself apart. }
  function NamedBefore(const ANode: TTSNode; ALimit: Cardinal): Boolean;
  begin
    if ANode.StartByte >= ALimit then Exit(False);
    if ANode.NodeType = 'identifier' then
      Exit(((ANode.StartByte < AAsg.StartByte) or (ANode.StartByte >= AAsg.EndByte)) and SameText(NodeStr(ANode, ASrc), Trim(AName)));
    Result:= False;
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if NamedBefore(ANode.NamedChild(I), ALimit) then Exit(True);
  end;

  { The variable was used before the store, or is used in a loop around it, and the next statement does not touch it. }
  function CanHoldValue: Boolean;
  begin
    var Limit: Cardinal:= AAsg.StartByte;
    var Up: TTSNode:= AAsg.Parent;
    while (not Up.IsNull) and (Up.NodeType <> 'defProc') and (Up.NodeType <> 'lambda') do
    begin
      if MatchStr(Up.NodeType, LOOPS) then Limit:= Up.EndByte;
      Up:= Up.Parent;
    end;
    if Up.IsNull then Exit(False);
    var Body: TTSNode:= Up.ChildByField('body');
    Result:= (not Body.IsNull) and NamedBefore(Body, Limit);
    { S := ''; if A then S := B else S := C: the next statement gives it a new value, so nothing is saved }
    var Next: TTSNode:= AAsg.NextNamedSibling;
    while (not Next.IsNull) and (Next.NodeType = 'comment') do Next:= Next.NextNamedSibling;
    if not Next.IsNull then Result:= Result and not ContainsWholeIdent(LowerCase(NodeStr(Next, ASrc)), LowerCase(Trim(AName)));
  end;

  { Every declaration of ALeaf that the file can see is an interface or a "reference to" type. }
  function DeclaredCounted(const ADecls: TArray<TSymbol>): Boolean;
  begin
    Result:= Length(ADecls) > 0;
    for var S: TSymbol in ADecls do
      Result:= Result and ((S.Kind = skInterface) or Trim(S.Signature).StartsWith(CLOSURE_WORDS, True));
  end;

begin
  Result:= False;
  var Rhs: TTSNode:= AAsg.ChildByField('rhs');
  if Rhs.IsNull then Exit;
  var Value: string:= LowerCase(NodeStr(Rhs, ASrc)).Replace(' ', '');
  if not MatchStr(Value, ['nil', '''''', '[]', 'unassigned', 'system.variants.unassigned', 'variants.unassigned']) then Exit;
  if Trim(ATypeText) = '' then Exit; { var X := ''; the declaration is the store, and a nil is judged above }
  var TypeName: string:= Trim(ATypeText).Split(['<'])[0];
  var Leaf: string:= Trim(Copy(TypeName, LastDelimiter('.', TypeName) + 1, MaxInt));
  if Value.EndsWith('unassigned') then Exit(MatchText(Leaf, ['Variant', 'OleVariant']));
  if Value = '[]' then Exit(CanHoldValue and StartsAsEmptyArray(ATypeText, AStore, ALibStore, AFileId));
  if Value <> 'nil' then
    Exit(CanHoldValue and (MatchText(Leaf, STRING_TYPES) or
      ((AStore <> nil) and (not SameText(Leaf, 'ShortString')) and (CategoryInReach(AStore, ATypeText, AFileId) = tcString))));
  if MatchText(Leaf, CLOSURE_TYPES) then Exit(True);
  if AStore <> nil then
  begin
    var Own: TArray<TSymbol>:= InReach(AStore, AFileId, AStore.FindSymbolsByNameAnyCase(Leaf));
    if Length(Own) > 0 then Exit(DeclaredCounted(Own));
  end;
  var Shipped: TArray<TSymbol>:= LibraryDeclarations(ALibStore, AStore, AFileId, Leaf);
  if Length(Shipped) > 0 then Exit(DeclaredCounted(Shipped));
  Result:= (Length(Leaf) > 1) and (Leaf[1] = 'I'); { nil fits no integer: a name with I is an interface }
end;

{ 2.8 PREC28-B: `except Release := True; raise; end; finally if Release then ..`: the raise runs through the finally of
  the try around it, a way the flow graph does not have. Only a store with a raise right behind it. }
function ReadByOuterFinally(const AAsg: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
begin
  Result := False;
  var After: TTSNode := AAsg.NextNamedSibling;
  while (not After.IsNull) and ((After.NodeType = 'comment') or (After.NodeType = 'assignment')) do
    After := After.NextNamedSibling;
  if After.IsNull or not TRegEx.IsMatch(NodeStr(After, ASrc), '^\s*raise\b', [roIgnoreCase]) then Exit;
  var Outer: TTSNode := AAsg.Parent;
  while (not Outer.IsNull) and (Outer.NodeType <> 'defProc') and (Outer.NodeType <> 'lambda') do
  begin
    var InFinally: Boolean := False;
    if Outer.NodeType = 'try' then
      for var I: Integer := 0 to Outer.NamedChildCount - 1 do
      begin
        var Part: TTSNode := Outer.NamedChild(I);
        if Part.NodeType = 'kFinally' then InFinally := Part.StartByte > AAsg.StartByte
        else if InFinally and ContainsWholeIdent(LowerCase(NodeStr(Part, ASrc)), LowerCase(Trim(AName))) then Exit(True);
      end;
    Outer := Outer.Parent;
  end;
end;

{ 2.8 PREC28-B: a part of the routine that this build leaves out (another branch of an IFDEF) uses the variable: the store is not
  dead in the other builds. 2.9 W52: a comment or a text there is no use. }
function UsedInInactiveCode(const ARoutine: TTSNode; const AName, AFile: string): Boolean;
begin
  Result := (not ARoutine.IsNull) and ContainsWholeIdent(LowerCase(WithoutCommentsAndTexts(TAstParseCache.InactiveText(AFile,
    Integer(ARoutine.StartPoint.Row) + 1, Integer(ARoutine.EndPoint.Row) + 1))), LowerCase(Trim(AName)));
end;

{ 2.9 W52: code that this build leaves out reads the value AStore keeps in AName: it stands below the store, or anywhere in the
  routine when a loop or a label leads back up, and does more than store again. }
function ReadInInactiveCode(const AStore, ARoutine: TTSNode; const AName, AFile: string; const ASrc: TBytes): Boolean;
begin
  if ARoutine.IsNull then Exit(False);
  var From: Integer := Integer(AStore.EndPoint.Row) + 1;
  var Up: TTSNode := AStore.Parent;
  while not Up.IsNull and not (Up = ARoutine) and not MatchStr(Up.NodeType, ['for', 'foreach', 'while', 'repeat', 'lambda', 'defProc']) do  // dl:ok nonminimal-bool@bd9e -- TTSNode declares Equal only, no NotEqual
    Up := Up.Parent;
  if Up.IsNull or not (Up = ARoutine) or TRegEx.IsMatch(NodeStr(ARoutine, ASrc), '\bgoto\b', [roIgnoreCase]) then From := Integer(ARoutine.StartPoint.Row) + 1;  // dl:ok nonminimal-bool@7d3b -- TTSNode declares Equal only, no NotEqual
  var Code: string := WithoutCommentsAndTexts(TAstParseCache.InactiveText(AFile, From, Integer(ARoutine.EndPoint.Row) + 1));
  Code := TRegEx.Replace(Code, '(?<![\w.])' + TRegEx.Escape(Trim(AName)) + '\s*:=', ' ', [roIgnoreCase]);
  Result := ContainsWholeIdent(LowerCase(Code), LowerCase(Trim(AName)));
end;

/// <summary>True when a store the liveness lattice calls DEAD carries a side
/// effect the lattice cannot see, so reporting it would give wrong advice.</summary>
/// <param name="AAsg">The assignment node under test.</param>
/// <param name="AName">The target local's name (for the try-handler scan).</param>
/// <param name="ATypeText">The target's declared type text.</param>
/// <param name="ASrc">Source bytes backing the node.</param>
/// <param name="AStore">Symbol store for type resolution; may be nil.</param>
/// <param name="AFileId">File id scoping the resolution (0 when no store).</param>
/// <returns>True when the store must NOT be reported as a dead store.</returns>
/// <remarks>
/// <para>Names the one thing these three disjuncts have in common, which is the
/// whole reason all of them exist: liveness models a store as producing a VALUE,
/// and in Delphi a store can also produce an OBSERVABLE EFFECT -- making an
/// exception path safe, or dropping the last reference to an interface and
/// running its destructor. Each was reported as a false positive whose advice,
/// followed, breaks working code. A fourth shape belongs here, not in a further
/// conjunct at the call site.</para>
/// <para>The two try-shaped disjuncts are NOT alternatives and neither subsumes
/// the other: ProtectedByFollowingTry asks whether the HANDLER mentions the
/// name, OverwrittenInsideFollowingTry asks whether the OVERWRITE sits inside
/// the try BODY with a read after it. The second is except-only; the first is
/// not, because a finally that frees the variable reads it either way.</para>
/// </remarks>
function StoreHasEffectLivenessCannotSee(const AAsg: TTSNode;
  const AName, ATypeText: string; const ASrc: TBytes;
  const AStore: ISymbolStore; AFileId: Int64): Boolean;
begin
  Result := ProtectedByFollowingTry(AAsg, AName, ASrc)
         or OverwrittenInsideFollowingTry(AAsg, AName, ASrc)
         or ReadByOuterFinally(AAsg, AName, ASrc)
         or ReleasesInterfaceRef(AAsg, ASrc, ATypeText, AStore, AFileId);
end;

{ The lowercased name of the AArgIdx-th parameter (flattening multi-name declArgs). }
function ParamNameAtIndex(const ADefProc: TTSNode; AArgIdx: Integer; const ASrc: TBytes): string;
var Hdr, Args, DA, NameId: TTSNode; I, J, Idx: Integer;
begin
  Result := '';
  Hdr := ADefProc.ChildByField('header');
  if Hdr.IsNull then Exit;
  Args := Hdr.ChildByField('args');
  if Args.IsNull then Exit;
  Idx := 0;
  for I := 0 to Args.NamedChildCount - 1 do
  begin
    DA := Args.NamedChild(I);
    if DA.NodeType <> 'declArg' then Continue;
    for J := 0 to DA.NamedChildCount - 1 do
    begin
      NameId := DA.NamedChild(J);
      if NameId.NodeType = 'identifier' then
      begin
        if Idx = AArgIdx then Exit(LowerCase(Trim(NodeStr(NameId, ASrc))));
        Inc(Idx);
      end;
    end;
  end;
end;

type
  { One defProc with its lowercase header name: what FindCalleeDefProc matches on. }
  TNamedProc = record
    LowName: string;
    Proc   : TTSNode;
  end;

{ Every named defProc under ARoot, in document order. Walks the whole tree: call once per file and keep the answer. }
function NamedProcsOf(const ARoot: TTSNode; const ASrc: TBytes): TArray<TNamedProc>;
var
  Hdr, Nm: TTSNode;
begin
  var Procs := CfgFindProcs(ARoot);
  SetLength(Result, Length(Procs));
  var N := 0;
  for var P in Procs do
  begin
    Hdr := P.ChildByField('header');
    if Hdr.IsNull then Continue;
    Nm := Hdr.ChildByField('name');
    if Nm.IsNull then Continue;
    Result[N].LowName := LowerCase(Trim(NodeStr(Nm, ASrc)));
    Result[N].Proc := P;
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ Find the implementation defProc named AName whose body spans AImplStartLine
  (falls back to the first same-named defProc). }
function FindCalleeDefProc(const AProcs: TArray<TNamedProc>; const AName: string; AImplStartLine: Integer): TTSNode;
var SR, ER: Integer; Low: string; Fallback: TTSNode;
begin
  Result := Default(TTSNode);
  Fallback := Default(TTSNode);
  Low := LowerCase(AName);
  for var NP in AProcs do
  begin
    if NP.LowName <> Low then Continue;
    if Fallback.IsNull then Fallback := NP.Proc;
    SR := Integer(NP.Proc.StartPoint.Row) + 1;
    ER := Integer(NP.Proc.EndPoint.Row) + 1;
    if InRange(AImplStartLine, SR, ER) then Exit(NP.Proc);
  end;
  Result := Fallback;
end;

{ True when AWith is a with statement over the parameter APName whose body calls a bare Free, Destroy or DisposeOf:
  with L do begin ...; Free; end frees L. }
function WithFreesParam(const AWith: TTSNode; const APName: string; const ASrc: TBytes): Boolean;

  function BareFreeIn(const ANode: TTSNode): Boolean;
  begin
    if ANode.IsNull or (ANode.NodeType = 'exprDot') then Exit(False);
    if ANode.NodeType = 'identifier' then Exit(MatchText(Trim(NodeStr(ANode, ASrc)), ['Free', 'Destroy', 'DisposeOf']));
    for var I: Integer := 0 to ANode.NamedChildCount - 1 do
      if BareFreeIn(ANode.NamedChild(I)) then Exit(True);
    Result := False;
  end;

begin
  Result := False;
  if AWith.NodeType <> 'with' then Exit;
  for var I: Integer := 0 to AWith.NamedChildCount - 2 do
    if BaseIdentText(AWith.NamedChild(I), ASrc) = APName then Exit(BareFreeIn(AWith.NamedChild(AWith.NamedChildCount - 1)));
end;

{ True ONLY when param APName is used purely as a read/receiver in the callee
  body -- never freed, never passed as a call argument, never on an assignment
  rhs (aliased/stored). Such a callee clearly does NOT take ownership. }
function ParamClearlyNonOwning(const ADefProc: TTSNode; const APName: string; const ASrc: TBytes): Boolean;
var Body: TTSNode; Bad: Boolean;
  procedure Walk(const N: TTSNode);
  var I: Integer; Args, Arg, Rhs: TTSNode; M: string;
  begin
    if N.IsNull or Bad then Exit;
    if WithFreesParam(N, APName, ASrc) then
    begin
      Bad := True;
      Exit;
    end;
    if N.NodeType = 'exprDot' then
    begin
      M := LowerCase(Trim(NodeStr(N.ChildByField('rhs'), ASrc)));
      if ((M = 'free') or (M = 'disposeof') or (M = 'destroy'))
         and (BaseIdentText(N.ChildByField('lhs'), ASrc) = APName) then
      begin Bad := True;
      Exit; end;
    end;
    if N.NodeType = 'exprCall' then
    begin
      Args := N.ChildByField('args');
      if not Args.IsNull then
        for I := 0 to Args.NamedChildCount - 1 do
        begin
          Arg := Args.NamedChild(I);
          { 2.9 W52: Show(A.Name) hands a member on, not the object }
          if (Arg.NodeType <> 'exprDot') and (BaseIdentText(Arg, ASrc) = APName) then begin Bad := True;
          Exit; end;
        end;
    end;
    if N.NodeType = 'assignment' then
    begin
      Rhs := N.ChildByField('rhs');
      if ExprMentionsIdent(Rhs, APName, ASrc) then begin Bad := True;
      Exit; end;
    end;
    for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;
begin
  Bad := False;
  Body := ADefProc.ChildByField('body');
  Walk(Body);
  Result := not Bad;
end;

{ The one implementation in this unit that the bare (or Self.) call ACall inside ARoutine
  runs, or a null node. The candidates are the routines named like the callee and the
  methods of that name of ARoutine's own class; two candidates are an overload or a
  shadowed name and give no answer. A unit-level routine called from a method gives none
  either: an inherited method of that name would win, and it may be in another unit. }
function SameUnitCallee(const ACall, ARoutine: TTSNode; const AProcs: TArray<TNamedProc>; const ASrc: TBytes): TTSNode;
var
  Ent      : TTSNode;
  Callee   : string;
  ClsName  : string; { with its trailing dot, '' outside a method }
  Hits     : Integer;
  Qualified: Integer; { hits a bare name in ARoutine surely means }
begin
  Result := Default(TTSNode);
  Ent := ACall.ChildByField('entity');
  if Ent.IsNull then Exit;
  if (Ent.NodeType = 'exprDot') and SameText(Trim(NodeStr(Ent.ChildByField('lhs'), ASrc)), 'Self') then
    Ent := Ent.ChildByField('rhs');
  if Ent.IsNull or (Ent.NodeType <> 'identifier') then Exit;
  Callee := LowerCase(Trim(NodeStr(Ent, ASrc)));
  ClsName := '';
  for var NP: TNamedProc in AProcs do
    if NodeWithin(ARoutine, NP.Proc) and (LastDelimiter('.', NP.LowName) > 0) then
      ClsName := Copy(NP.LowName, 1, LastDelimiter('.', NP.LowName));
  Hits      := 0;
  Qualified := 0;
  for var NP: TNamedProc in AProcs do
  begin
    var IsMethod: Boolean := (ClsName <> '') and (NP.LowName = ClsName + Callee);
    if not (IsMethod or SameText(NP.LowName, Callee)) then Continue;
    Inc(Hits);
    if IsMethod or NodeWithin(NP.Proc, ARoutine) then Inc(Qualified);
    Result := NP.Proc;
  end;
  if (Hits <> 1) or ((ClsName <> '') and (Qualified = 0)) then Result := Default(TTSNode);
end;

{ True when AItem itself disposes of parameter AParam (slot AIdx of AVars): frees it, stores it
  in a field or a global, or hands it to a JSON container (see HandedToJsonOwner). A store in
  a local or in Result is none of these: nobody else holds the object afterwards. }
function ItemDisposesOf(const AItem: TCfgItem; AVars: TRoutineVarTable; AIdx: Integer; const ASrc: TBytes): Boolean;
var
  Kind: TFreeKind;  // dl:ok local-only-out-arg@e3e3 -- REVIEWED 2026-12-24 SELFLZ26: out argument this caller does not need
  Lhs : TTSNode;
  Rhs : TTSNode;
begin
  if AItem.Opaque then Exit(False);
  if DetectFreedVarKind(AItem.Node, ASrc, AVars, Kind) = AIdx then Exit(True);
  if AItem.Node.NodeType <> 'assignment' then
  begin
    { the statement itself, not a call inside a condition that may not run }
    if (AItem.Node.NodeType <> 'statement') and (AItem.Node.NodeType <> 'exprCall') then Exit(False);
    Exit(HandedToJsonOwner(AItem.Node, AVars, AVars.Get(AIdx).Name, ASrc));
  end;
  Lhs := AItem.Node.ChildByField('lhs');
  Rhs := AItem.Node.ChildByField('rhs');
  Result := (Lhs.NodeType <> 'varAssignDef') and (LeftmostBaseVar(Lhs, ASrc, AVars) < 0)
    and (Rhs.NodeType = 'identifier') and (AVars.IndexOfAt(LowerCase(Trim(NodeStr(Rhs, ASrc))), Integer(Rhs.StartByte)) = AIdx);
end;

{ 2.6 LEAKXFER26: True when routine ACallee disposes of its AArgIdx-th parameter on EVERY path
  that leaves it, a raise included. Read from the callee's body: the stored alias_summaries
  cannot answer it (their `cond` flag is False for a Free after an early Exit, and a hand-over
  to a container is no summary). An exception out of a call before the disposal is not a path
  here, as in the rest of this rule. False when the parameter is var / out, is assigned, or
  is mentioned in a nested routine. }
function CalleeAlwaysDisposes(const ACallee: TTSNode; AArgIdx: Integer; const ASrc: TBytes): Boolean;
var
  Cfg : TCfg;
  Vars: TRoutineVarTable;
  Open: TArray<Boolean>; { per block: entered with the parameter not disposed of }
  Idx : Integer;

  { True when block AIdx can be left with the parameter not disposed of. }
  function OpenAfter(AIdx: Integer): Boolean;
  begin
    Result := Open[AIdx];
    for var Item: TCfgItem in Cfg.Blocks[AIdx].Items do
      if Result and ItemDisposesOf(Item, Vars, Idx, ASrc) then Result := False;
  end;

  function IsAssigned: Boolean;
  begin
    for var Blk: TCfgBlock in Cfg.Blocks do
      for var Item: TCfgItem in Blk.Items do
        if (Item.Node.NodeType = 'assignment') and (AssignmentTargetIndex(Item.Node, ASrc, Vars) = Idx) then Exit(True);
    Result := False;
  end;

begin
  Result := False;
  Vars := nil;
  Cfg := TCfgBuilder.Build(ACallee, ASrc, True);
  try
    Vars := TRoutineVarTable.Build(ACallee, ASrc, True);
    Idx := Vars.IndexOf(ParamNameAtIndex(ACallee, AArgIdx, ASrc));
    if Cfg.Skipped or (Idx < 0) or Vars.Get(Idx).Captured then Exit;
    if (Vars.Get(Idx).Kind not in [vkParamConst, vkParamValue]) or IsAssigned then Exit;
    SetLength(Open, Cfg.BlockCount);
    Open[Cfg.EntryIdx] := True;
    var Grew: Boolean := True;
    while Grew do { ends: a block only ever turns open }
    begin
      Grew := False;
      for var B: Integer := 0 to Cfg.BlockCount - 1 do
        if OpenAfter(B) then
          for var S: Integer in Cfg.Blocks[B].Succ do
            if not Open[S] then
            begin
              Open[S] := True;
              Grew := True;
            end;
    end;
    Result := not Open[Cfg.ExitIdx];
  finally
    Vars.Free;
    Cfg.Free;
  end;
end;

{ 2.6 LEAKXFER26, object-leak: True when local AIdx is open at the exit only because of the
  edge "the exception came before the first statement of the try", and that first statement
  hands the local to a routine of this unit that always disposes of it:

      Reply := TJSONObject.Create;
      try
        SendResult(AId, Reply);     // frees Reply on every path
      except
        on Exception do ;
      end;

  Nothing runs between entering the try and the call, so the callee owns the object whether
  it returns or raises. The other arguments must be plain (an argument that is itself a call
  could raise first). The escape analysis AEsc is solved again with that one edge closed for
  AIdx; every other way to reach the exit with the object open keeps the finding. }
function OpenOnlyBeforeTransferringTry(ACfg: TCfg; AVars: TRoutineVarTable; AIdx: Integer;
  const AEsc: IDataFlowAnalysis<TArray<Boolean>>; const AProcs: TArray<TNamedProc>; const ASrc: TBytes): Boolean;
var
  InSt  : TArray<TArray<Boolean>>;
  Closed: TArray<Integer>; { per block: handlers of the try whose protected part starts with the hand-over; 0 = none }

  { How many handlers the try..except has whose protected part starts with ANode; 0 = not such a node. }
  function HandlersWhenFirst(const ANode: TTSNode): Integer;
  var
    List      : TTSNode;
    TryN      : TTSNode;
    SeenExcept: Boolean;
    K         : string;
  begin
    Result := 0;
    List := ANode.Parent;
    if List.IsNull or (List.NodeType <> 'statements') then Exit;
    TryN := List.Parent;
    if TryN.IsNull or (TryN.NodeType <> 'try') then Exit;
    for var I: Integer := 0 to List.NamedChildCount - 1 do
      if (List.NamedChild(I).NodeType <> 'comment') and (List.NamedChild(I).StartByte < ANode.StartByte) then Exit;
    SeenExcept := False;
    for var I: Integer := 0 to TryN.NamedChildCount - 1 do
    begin
      K := TryN.NamedChild(I).NodeType;
      if K = 'kExcept' then
      begin
        if List.StartByte > TryN.NamedChild(I).StartByte then Exit(0); { ANode is in a handler }
        SeenExcept := True;
      end
      else if SeenExcept and ((K = 'exceptionHandler') or (K = 'exceptionElse') or (K = 'statements')) then Inc(Result);
    end;
  end;

  { True when statement ANode hands the local, as a whole argument, to a routine that always disposes of it. }
  function HandsOver(const ANode: TTSNode): Boolean;
  var
    Call  : TTSNode;
    Args  : TTSNode;
    Arg   : TTSNode;
    Callee: TTSNode;
    ArgIdx: Integer;
    VarIdx: Integer;
  begin
    Result := False;
    Call := ANode;
    if (Call.NodeType = 'statement') and (Call.NamedChildCount > 0) then Call := Call.NamedChild(0);
    if Call.NodeType <> 'exprCall' then Exit;
    Args := Call.ChildByField('args');
    if Args.IsNull then Exit;
    ArgIdx := -1;
    for var I: Integer := 0 to Args.NamedChildCount - 1 do
    begin
      Arg := Args.NamedChild(I);
      if Arg.NamedChildCount > 0 then Exit;
      if Arg.NodeType <> 'identifier' then Continue;
      VarIdx := AVars.IndexOfAt(LowerCase(Trim(NodeStr(Arg, ASrc))), Integer(Arg.StartByte));
      if VarIdx < 0 then Exit; { may be a function without arguments }
      if VarIdx = AIdx then ArgIdx := I;
    end;
    if ArgIdx < 0 then Exit;
    Callee := SameUnitCallee(Call, ACfg.RoutineNode, AProcs, ASrc);
    Result := (not Callee.IsNull) and CalleeAlwaysDisposes(Callee, ArgIdx, ASrc);
  end;

  { True when successor ASucc of block ABlock is a handler entered from before such a try. The
    builder appends the edge into the protected part and then one edge per handler. }
  function IsClosedEdge(ABlock, ASucc: Integer): Boolean;
  begin
    Result := False;
    for var S: Integer := 0 to ASucc - 1 do
      if ASucc - S <= Closed[ACfg.Blocks[ABlock].Succ[S]] then Exit(True);
  end;

  function Push(ABlock: Integer): Boolean;
  var
    After: TArray<Boolean>;
    S    : Integer;
  begin
    Result := False;
    After := AEsc.Transfer(ACfg.Blocks[ABlock], InSt[ABlock]);
    for var I: Integer := 0 to ACfg.Blocks[ABlock].Succ.Count - 1 do
    begin
      S := ACfg.Blocks[ABlock].Succ[I];
      for var X: Integer := 0 to High(After) do
        if After[X] and (not InSt[S][X]) and not ((X = AIdx) and IsClosedEdge(ABlock, I)) then
        begin
          InSt[S][X] := True;
          Result := True;
        end;
    end;
  end;

begin
  SetLength(Closed, ACfg.BlockCount);
  var Any: Boolean := False;
  for var B: Integer := 0 to ACfg.BlockCount - 1 do
  begin
    if (ACfg.Blocks[B].Items.Count = 0) or ACfg.Blocks[B].Items[0].Opaque then Continue;
    var N: Integer := HandlersWhenFirst(ACfg.Blocks[B].Items[0].Node);
    if (N = 0) or not HandsOver(ACfg.Blocks[B].Items[0].Node) then Continue;
    Closed[B] := N;
    Any := True;
  end;
  if not Any then Exit(False);
  SetLength(InSt, ACfg.BlockCount);
  for var B: Integer := 0 to ACfg.BlockCount - 1 do InSt[B] := AEsc.Bottom;
  var Grew: Boolean := True;
  while Grew do { ends: the escape transfer is monotone and every in-state only grows }
  begin
    Grew := False;
    for var B: Integer := 0 to ACfg.BlockCount - 1 do
      if Push(B) then Grew := True;
  end;
  for var P: Integer in ACfg.Blocks[ACfg.ExitIdx].Pred do
    if (not ACfg.Blocks[P].EndsProcess) and AEsc.Transfer(ACfg.Blocks[P], InSt[P])[AIdx] then Exit(False);
  Result := True;
end;
{ ===== v151 WID-FLOW: straight-line member checks =====

  The lattices above track ROUTINE variables only. These checks extend three
  host rules to MEMBER paths (`FA`, `Self.FA`, `P^.X`, `R.Inner.X`) without a
  member lattice, by looking only at two ADJACENT items of one CFG block --
  straight-line code with nothing executed in between:

    overwrite-before-read  `FA := 1; FA := 2;`   the first value is never read
    double-free            `FL.Free; FL.Free;`   the second free hits a dangling pointer
    object-leak            `TFoo.Create;`        a constructed object nobody holds

  Every member of the path must be a FIELD (declared as a field in this unit,
  or a property whose write specifier is a field, or known only as a field to
  the index). A property with a setter or getter method may act on every access,
  and an unknown name may be a function call, so either declines. }

const
  SL_UNKNOWN = 0; { the name is not declared as a member anywhere we can see }
  SL_FIELD   = 1; { every declaration seen is a field / field-backed property }
  SL_UNSAFE  = 2; { some declaration is a method-backed property, a routine, ... }
  SL_MAX_CHAIN = 32; { in-unit ancestor hops before a (cyclic) chain is given up }

type
  /// <summary>Member and class facts THIS unit declares, for the v151
  /// straight-line member checks. Built once per file on first need.</summary>
  TSlUnitFacts = class
  private
    FMembers: TDictionary<string, Integer>;
    FParents: TDictionary<string, string>;
    FPropSetters: TDictionary<string, string>;
    FMethods: TDictionary<string, Boolean>;
    procedure Note(const AName: string; AKind: Integer);
    procedure Walk(const N: TTSNode; const ASrc: TBytes);
    procedure NoteClass(const N: TTSNode; const ASrc: TBytes);
  public
    constructor Create(const ARoot: TTSNode; const ASrc: TBytes);
    destructor Destroy; override;
    /// <summary>SL_FIELD / SL_UNSAFE for a member name this unit declares,
    /// SL_UNKNOWN otherwise. ALowerName is lowercase.</summary>
    function MemberKind(const ALowerName: string): Integer;
    /// <summary>True when this unit declares class ALowerClass; AParent is its
    /// lowercase parent type name ('' when it names none).</summary>
    function ClassParent(const ALowerClass: string; out AParent: string): Boolean;
  end;

constructor TSlUnitFacts.Create(const ARoot: TTSNode; const ASrc: TBytes);
var
  P: TPair<string, string>;
  K: Integer;
begin
  inherited Create;
  FMembers := TDictionary<string, Integer>.Create;
  FParents := TDictionary<string, string>.Create;
  FPropSetters := TDictionary<string, string>.Create;
  FMethods := TDictionary<string, Boolean>.Create;
  Walk(ARoot, ASrc);
  { A property is field-like only when its write specifier names a FIELD of
    this unit that is not also a method name. Decided after the walk because
    a property may be declared above the field it writes. }
  for P in FPropSetters do
  begin
    K := if (P.Value <> '') and FMembers.TryGetValue(P.Value, K) and (K = SL_FIELD)
            and not FMethods.ContainsKey(P.Value) then SL_FIELD else SL_UNSAFE;
    Note(P.Key, K);
  end;
end;

destructor TSlUnitFacts.Destroy;
begin
  FMembers.Free;
  FParents.Free;
  FPropSetters.Free;
  FMethods.Free;
  inherited Destroy;
end;

procedure TSlUnitFacts.Note(const AName: string; AKind: Integer);
var Prev: Integer;
begin
  if AName = '' then Exit;
  if FMembers.TryGetValue(AName, Prev) and (Prev <> AKind) then AKind := SL_UNSAFE;
  FMembers.AddOrSetValue(AName, AKind);
end;

procedure TSlUnitFacts.Walk(const N: TTSNode; const ASrc: TBytes);
var
  I: Integer;
  C, Nm: TTSNode;
  S, Prev: string;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'declField' then
  begin
    { the names are the identifier children ahead of the `type` field }
    for I := 0 to N.NamedChildCount - 1 do
    begin
      C := N.NamedChild(I);
      if C.NodeType = 'identifier' then Note(LowerCase(Trim(NodeStr(C, ASrc))), SL_FIELD);
    end;
    Exit;
  end;
  if N.NodeType = 'declProp' then
  begin
    Nm := N.ChildByField('name');
    if Nm.IsNull then Exit;
    S := '';
    C := N.ChildByField('setter');
    if not C.IsNull then S := LowerCase(Trim(NodeStr(C, ASrc)));
    { a second declaration of the same property name with a different
      setter is resolved to UNSAFE by Note after the walk }
    if FPropSetters.TryGetValue(LowerCase(Trim(NodeStr(Nm, ASrc))), Prev) and (Prev <> S) then S := '';
    FPropSetters.AddOrSetValue(LowerCase(Trim(NodeStr(Nm, ASrc))), S);
    Exit;
  end;
  if (N.NodeType = 'declProc') or (N.NodeType = 'defProc') then
  begin
    Nm := N.ChildByField('name');
    if Nm.IsNull and (N.NodeType = 'defProc') then Nm := N.ChildByField('header').ChildByField('name');
    if not Nm.IsNull then
    begin
      S := LowerCase(Trim(NodeStr(Nm, ASrc)));
      if S.Contains('.') then S := Copy(S, LastDelimiter('.', S) + 1, MaxInt);
      FMethods.AddOrSetValue(S, True);
      Note(S, SL_UNSAFE);
    end;
  end;
  if N.NodeType = 'declType' then
    NoteClass(N, ASrc);
  for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), ASrc);
end;

{ The `class` body a declType declares, or a null node (a record / object
  type is a declClass too: only `class` counts). }
function SlClassBody(const ATypeN: TTSNode): TTSNode;
var I: Integer; IsCls: Boolean;
begin
  Result := Default(TTSNode);
  if ATypeN.IsNull then Exit;
  if ATypeN.NodeType = 'declClass' then Result := ATypeN
  else
    for I := 0 to ATypeN.NamedChildCount - 1 do
      if ATypeN.NamedChild(I).NodeType = 'declClass' then Result := ATypeN.NamedChild(I);
  if Result.IsNull then Exit;
  IsCls := False;
  for I := 0 to Result.ChildCount - 1 do
    if Result.Child(I).NodeType = 'kClass' then IsCls := True;
  if not IsCls then Result := Default(TTSNode);
end;

procedure TSlUnitFacts.NoteClass(const N: TTSNode; const ASrc: TBytes);
var
  Nm: TTSNode;
  Cls: TTSNode;
  S: string;
  I: Integer;
begin
  Nm := N.ChildByField('name');
  Cls := SlClassBody(N.ChildByField('type'));
  if Nm.IsNull or Cls.IsNull then Exit;
  { the first typeref is the ancestor, later ones are interfaces; the `parent` field starts at the parenthesis,
    so ChildByField('parent') gives '(' and never the name (2.7 RULETAILS27) }
  S := '';
  for I := 0 to Cls.NamedChildCount - 1 do
    if Cls.NamedChild(I).NodeType = 'typeref' then
    begin
      S := LowerCase(Trim(NodeStr(Cls.NamedChild(I), ASrc)));
      Break;
    end;
  { `TObjectList<TFoo>` -> tobjectlist, `System.Classes.TThread` -> tthread }
  if S.Contains('<') then S := Trim(Copy(S, 1, Pos('<', S) - 1));
  if S.Contains('.') then S := Copy(S, LastDelimiter('.', S) + 1, MaxInt);
  FParents.AddOrSetValue(LowerCase(Trim(NodeStr(Nm, ASrc))), S);
end;

function TSlUnitFacts.MemberKind(const ALowerName: string): Integer;
begin
  if not FMembers.TryGetValue(ALowerName, Result) then Result := SL_UNKNOWN;
end;

function TSlUnitFacts.ClassParent(const ALowerClass: string; out AParent: string): Boolean;
begin
  Result := FParents.TryGetValue(ALowerClass, AParent);
end;

{ The kind the INDEX gives a member name: SL_FIELD when every symbol of that
  name this file can mean is a field (or a form component, which is a field),
  SL_UNSAFE when any is something else, SL_UNKNOWN when neither store has it. }
function SlStoreMemberKind(const AName: string; const AStore, ALibStore: ISymbolStore; AFileId: Int64): Integer;
var
  Kind: Integer;

  procedure Scan(const ASt: ISymbolStore);
  var S: TSymbol;
  begin
    if ASt = nil then Exit;
    var Named: TArray<TSymbol> := ASt.FindSymbolsByNameAnyCase(AName); { AName is in lower case }
    if ASt = AStore then Named := InReach(AStore, AFileId, Named);
    for S in Named do
      if S.Kind in [skField, skComponent] then
      begin
        if Kind = SL_UNKNOWN then Kind := SL_FIELD;
      end
      else
        Kind := SL_UNSAFE;
  end;

begin
  Kind := SL_UNKNOWN;
  Scan(AStore);
  if Kind <> SL_UNSAFE then Scan(ALibStore);
  Result := Kind;
end;

{ The segments of a member path built only from identifiers, `.` and `^`:
  `Self.FA` -> [fa], `P^.X` -> [p, ^, x], `R.Inner.X` -> [r, inner, x].
  A leading `Self` is dropped. Empty for any other shape (a call, an index,
  a cast, an `inherited` ...), which every caller treats as "decline". }
function SlPathSegments(const N: TTSNode; const ASrc: TBytes): TArray<string>;  // dl:ok too-many-exit-points@7a0f -- REVIEWED 2026-11-14: one Exit per accepted node shape plus the declines; a guard ladder
var L, R: TArray<string>; Op: TTSNode;
begin
  Result := nil;
  if N.IsNull then Exit;
  if N.NodeType = 'identifier' then Exit(TArray<string>.Create(LowerCase(Trim(NodeStr(N, ASrc)))));
  if N.NodeType = 'exprDot' then
  begin
    R := SlPathSegments(N.ChildByField('rhs'), ASrc);
    if Length(R) <> 1 then Exit;
    L := SlPathSegments(N.ChildByField('lhs'), ASrc);
    if Length(L) = 0 then Exit;
    if (Length(L) = 1) and (L[0] = 'self') then Exit(R);
    Exit(L + R);
  end;
  if N.NodeType = 'exprUnary' then
  begin
    Op := N.ChildByField('operator');
    if Op.IsNull or (Op.NodeType <> 'kHat') then Exit;
    L := SlPathSegments(N.ChildByField('operand'), ASrc);
    if Length(L) = 0 then Exit;
    Exit(L + TArray<string>.Create('^'));
  end;
end;

{ A value whose evaluation can neither raise nor run code: a literal, nil,
  True / False, or a routine variable. Used for the SECOND store of an
  overwrite pair -- if it could raise, the first value would stay visible to
  the caller, and if it could call, the callee could read the member. }
function SlPlainValue(const N: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable): Boolean;
var T: string;
begin
  Result := False;
  if N.IsNull then Exit;
  T := N.NodeType;
  if (T = 'literalNumber') or (T = 'literalString') or (T = 'kNil')
     or (T = 'kTrue') or (T = 'kFalse') then Exit(True);
  if T = 'identifier' then Result := AVars.IndexOf(LowerCase(Trim(NodeStr(N, ASrc)))) >= 0;
end;

{ The receiver path of `X.Free` / `X.DisposeOf` / `X.Destroy` (with or without
  empty parentheses) used as a statement; nil when AItem is not one. }
function SlFreedPath(const AItem: TTSNode; const ASrc: TBytes): TArray<string>;
var Inner, Args: TTSNode; M: string;
begin
  Result := nil;
  Inner := AItem;
  if (Inner.NodeType = 'statement') and (Inner.NamedChildCount > 0) then Inner := Inner.NamedChild(0);
  if Inner.NodeType = 'exprCall' then
  begin
    Args := Inner.ChildByField('args');
    if (not Args.IsNull) and (Args.NamedChildCount > 0) then Exit;
    Inner := Inner.ChildByField('entity');
  end;
  if Inner.IsNull or (Inner.NodeType <> 'exprDot') then Exit;
  M := LowerCase(Trim(NodeStr(Inner.ChildByField('rhs'), ASrc)));
  if (M <> 'free') and (M <> 'disposeof') and (M <> 'destroy') then Exit;
  Result := SlPathSegments(Inner.ChildByField('lhs'), ASrc);
end;

{ For a constructor call used as a statement -- `TFoo.Create`, `TFoo.Create()`
  or `TFoo.Create(<literals>)` -- the constructed type name (last segment,
  original case); '' otherwise. Arguments other than literals decline: a
  constructor handed an object may link the new instance into it
  (`TNode.Create(Parent)`), which is ownership this check cannot see. The object of `with TFoo.Create do` is not lost:
  the body reaches it, a bare Free there frees it. }
function SlDiscardedCreateType(const AItem: TTSNode; const ASrc: TBytes): string;
var Inner, Ent, Args, A: TTSNode; I: Integer; T: string;
begin
  Result := '';
  Inner := AItem;
  if (Inner.NodeType = 'statement') and (Inner.NamedChildCount > 0) then Inner := Inner.NamedChild(0);
  if (not Inner.Parent.IsNull) and (Inner.Parent.NodeType = 'with') then Exit;
  Ent := Inner;
  if Inner.NodeType = 'exprCall' then
  begin
    Args := Inner.ChildByField('args');
    if not Args.IsNull then
      for I := 0 to Args.NamedChildCount - 1 do
      begin
        A := Args.NamedChild(I);
        T := A.NodeType;
        if not ((T = 'literalNumber') or (T = 'literalString') or (T = 'kTrue') or (T = 'kFalse')) then Exit;
      end;
    Ent := Inner.ChildByField('entity');
  end;
  if Ent.IsNull or (Ent.NodeType <> 'exprDot') then Exit;
  if not SameText(Trim(NodeStr(Ent.ChildByField('rhs'), ASrc)), 'create') then Exit;
  { the receiver must name a type: a bare or unit-qualified identifier }
  A := Ent.ChildByField('lhs');
  while (not A.IsNull) and (A.NodeType = 'exprDot') do A := A.ChildByField('rhs');
  if A.IsNull or (A.NodeType <> 'identifier') then Exit;
  Result := Trim(NodeStr(A, ASrc));
end;

{ A member path for a message: [p, ^, x] -> p^.x }
function SlPathDisplay(const ASegs: TArray<string>): string;
begin
  Result := string.Join('.', ASegs).Replace('.^', '^');
end;

{ The noun a used-before-assignment message uses for AVar. }
function UbaNoun(const AVar: TRoutineVar): string;
begin
  Result := if AVar.Kind = vkParamOut then 'Out parameter' else 'Local';
end;

{ True when ANode lies in the except part of a try (handlers and their else) and AOutside does not: control comes from
  AOutside to ANode only by an exception. }
function InExceptPartWithout(const ANode, AOutside: TTSNode): Boolean;
begin
  Result:= False;
  var Cur: TTSNode:= ANode.Parent;
  while not Cur.IsNull do
  begin
    if Cur.NodeType = 'try' then
      for var I: Integer:= 0 to Cur.ChildCount - 1 do
        if (Cur.Child(I).NodeType = 'kExcept') and (ANode.StartByte > Cur.Child(I).StartByte)
           and ((AOutside.StartByte < Cur.Child(I).StartByte) or (AOutside.StartByte >= Cur.EndByte)) then Exit(True);
    Cur:= Cur.Parent;
  end;
end;

type
  { What happens to a local after a dead store, over the ways to the routine's end: no later store, a later store on
    some ways only, or one on every way (the overwrite post-dominates the dead store). }
  TDeadStoreFate = (dsfNeverStored, dsfStoredOnSomeWays, dsfStoredOnAllWays);

{ 1.71: follows every way from the dead store (item AItem of block ABlock, local ATgt) to the routine's end.
  Not followed, as neither is a normal end: a block that never returns (raise, Halt) and the way into an except
  handler. A store ABOVE this one (met again through a loop) ends its way and proves nothing: the last store of a
  loop body stays dsfNeverStored. }
function DeadStoreFate(const ACfg: TCfg; const ASrc: TBytes; AVars: TRoutineVarTable;
  ABlock, AItem, ATgt: Integer): TDeadStoreFate;
var
  Store      : TTSNode;
  Seen       : TArray<Boolean>;
  Pending    : TArray<Integer>;
  Overwritten: Boolean;
  ReachesEnd : Boolean;

  { True when a store in block ABlk, from item AFrom on, ends the way. }
  function StoredAgain(ABlk, AFrom: Integer): Boolean;
  begin
    Result:= False;
    for var I: Integer:= AFrom to ACfg.Blocks[ABlk].Items.Count - 1 do
    begin
      var Node: TTSNode:= ACfg.Blocks[ABlk].Items[I].Node;
      if (Node.NodeType = 'assignment') and (AssignmentTargetIndex(Node, ASrc, AVars) = ATgt) then
      begin
        if Node.StartByte > Store.StartByte then Overwritten:= True;
        Exit(True);
      end;
    end;
  end;

  procedure FollowFrom(ABlk: Integer);
  begin
    if ACfg.Blocks[ABlk].NoReturn then Exit;
    for var Next: Integer in ACfg.Blocks[ABlk].Succ do
      if not Seen[Next] then
      begin
        Seen[Next]:= True;
        if Next = ACfg.ExitIdx then
          ReachesEnd:= True
        else if (ACfg.Blocks[Next].Items.Count = 0) or not InExceptPartWithout(ACfg.Blocks[Next].Items[0].Node, Store) then
          Pending:= Pending + [Next];
      end;
  end;

begin
  Overwritten:= False;
  ReachesEnd := False;
  Store:= ACfg.Blocks[ABlock].Items[AItem].Node;
  SetLength(Seen, ACfg.BlockCount);
  if not StoredAgain(ABlock, AItem + 1) then FollowFrom(ABlock);
  while Length(Pending) > 0 do
  begin
    var Blk: Integer:= Pending[High(Pending)];
    SetLength(Pending, High(Pending));
    if not StoredAgain(Blk, 0) then FollowFrom(Blk);
  end;
  if not Overwritten then Result:= dsfNeverStored
  else if ReachesEnd then Result:= dsfStoredOnSomeWays
  else Result:= dsfStoredOnAllWays;
end;

type
  { Owns the lazily built same-unit signature table of one MakeParamModeLookup result. }
  TUnitSigsBox = class(TInterfacedObject)
  public
    Map: TDictionary<string, TArray<string>>;
    destructor Destroy; override;
  end;

destructor TUnitSigsBox.Destroy;
begin
  Map.Free;
  inherited;
end;

{ 2.5 USEAFTERFREE25: the store half of MakeParamModeLookup, split out so its closure owns a frame of its own
  (a closure that shares a frame with the closure returned beside it is a reference cycle, see Check). }
function MakeStoreParamMode(const AStore, ALibStore: ISymbolStore; AFileId: Int64): TParamModeLookup;
begin
  { SHAPE C (INBOX-used-before-assignment-false-positives): what the callee does
    with an argument, read off its signature.

    AMBIGUITY IS ANSWERED WITH pmUnknown, NOT WITH THE FIRST MATCH. A bare name
    can hit several overloads and several unrelated homonyms; if they do not
    AGREE on the mode at this position, there is no fact here and the
    conservative both-lists behaviour is the correct answer. Picking the first
    row would be a guess dressed as a signature lookup -- and this rule is
    error-severity, so a guess that says "by value" manufactures a false
    positive on the line that fills the buffer.

    Intrinsics are asked FIRST, from the table that already exists: SetLength,
    Inc and Dec really are var parameters, and they are the commonest by-
    reference calls in this corpus. NOTE that `Writeln` is NOT in that table, so
    the `Writeln(Y)` false negative named in the note is NOT closed by this
    change -- only its resolvable equivalents are. Said plainly rather than
    left to be discovered.

    Cached per (name, index): a routine body calls the same handful of routines
    repeatedly, and each miss is a store query. }
  if AStore <> nil then
    Result :=
      function(const ACalleeName: string; AIndex: Integer): TParamMode
      var
        Key, Sig: string;
        Syms: TArray<TSymbol>;
        M, Seen, MethodSeen: TParamMode;
        Any, MethodAny: Boolean;
        I: Integer;

        { A PARAMETER WHOSE TYPE IS A POINTER TELLS US NOTHING ABOUT ITS ARGUMENT.
          `GetTempFileName(PathBuf, 'mco', 0, NameBuf)` declares lpTempFileName
          as LPWSTR -- by value -- and WRITES THROUGH IT; Delphi takes the
          array's address implicitly, so there is no `@` to notice either. Such
          a parameter is neither a reliable read nor a reliable def, so it is
          answered pmUnknown and keeps the conservative both-lists behaviour.
          Measured: without this, that one call reported NameBuf as
          used-before-assignment, at ERROR severity, on the line that fills it.

          Matched on the WRITTEN type text, deliberately: these are RTL/Win32
          spellings that no store lookup would categorise any better, and the
          list is closed and short rather than a `starts with P` guess, which
          would swallow ordinary project types like TPoint or PlanId. }
        function LooksLikePointerType(const AType: string): Boolean;
        const
          PTRS: array[0..12] of string = (
            'pointer', 'pchar', 'pansichar', 'pwidechar', 'pbyte', 'pword',
            'lpstr', 'lpcstr', 'lpwstr', 'lpcwstr', 'lptstr', 'lpctstr', 'lpvoid');
        var T: string;
        begin
          Result := False;
          T := LowerCase(Trim(AType));
          if T = '' then Exit;
          if T[1] = '^' then Exit(True);   { ^T -- an explicit pointer type }
          for var P: string in PTRS do
            if T = P then Exit(True);
        end;

        function ModeOf(const ASig: string; out AMode: TParamMode): Boolean;
        var PS: TArray<TParamPart>;
        begin
          Result := False;
          AMode := pmUnknown;
          PS := ParseSignatureParams(ASig);
          if (AIndex < 0) or (AIndex > High(PS)) then Exit;
          if      SameText(PS[AIndex].Modifier, 'var'  ) then AMode := pmVar
          else if SameText(PS[AIndex].Modifier, 'out'  ) then AMode := pmOut
          else if SameText(PS[AIndex].Modifier, 'const') then AMode := pmConst
          else if LooksLikePointerType(PS[AIndex].TypeText) then AMode := pmUnknown
          else AMode := pmValue;
          Result := True;
        end;

      var T0: Int64; Miss, Verifying: Boolean; Cached: TParamMode;
      begin
        T0 := TStopwatch.GetTimeStamp;
        Miss := False;
        Verifying := False;
        Cached := pmUnknown;
        try
        Result := pmUnknown;
        if ACalleeName = '' then Exit;
        { THE KEY IS CASE-SENSITIVE, and it was NOT before C1b. This is the one
          place the plan's section 7 was wrong, and DRAGLINT_VERIFY_ORACLE=1 is
          what proved it: on DataCopy it raised three times on key "copy#0",
          cached pmConst against a fresh pmUnknown.

          The mechanism: the answer below is computed from
          FindSymbolsByExactName, which matches BYTE-EXACTLY first and only
          falls back to a case-insensitive lookup when that finds nothing -- so
          `Copy(...)` and `copy(...)` genuinely resolve to different symbol
          sets, and the "all matches must agree" rule can collapse one of them
          to pmUnknown. DataCopy writes both spellings (93 and 44 call sites).
          A LowerCase key therefore shared one entry between two computations
          that do not agree: the key was LESS SPECIFIC than the thing it caches.

          That was already true at C1a's per-file scope -- it just needed both
          spellings in ONE file to bite. Store lifetime makes it bite across
          files, which is exactly the class of defect a corpus A/B cannot see
          and the verify mode exists to catch: the A/B was byte-identical on all
          three corpora WITH the bug present.

          The other four oracle keys were audited against this same question and
          are sound: owns is already case-sensitive over the same lookup, and
          the three type keys carry the raw type text where their computations
          trim or fold it, so those keys are MORE specific than their answers. }
        var Sight: string := '';
        if IntrinsicSignature(ACalleeName) = '' then Syms := CalleesInReach(AStore, AFileId, ACalleeName, Sight);
        Key := ACalleeName + '#' + IntToStr(AIndex) + Sight;
        { C1b: the STORE's memo. No file id in the key: the answer is read off the
          signatures of the routines the name means, and Sight (2.9) names those
          when this file does not see all routines of the name.

          THE ONE CONSTRAINT, and it is documented rather than keyed (ruled
          2026-09-06): the answer below falls back to ALibStore when AStore is
          silent, so it is a function of BOTH stores while this cache is keyed
          by AStore alone. Sound because every CLI verb builds its own store and
          passes one fixed pairing -- check-ast opens its own store and passes
          no library store at all. A future host that reuses ONE store across
          both pairings must add the library store's identity to this key.
          See TFlowOracleCache in DRagLint.Core.Interfaces. }
        if OracleHitPM(AStore.FlowOracles.ParamMd, Key, Cached, Verifying) then Exit(Cached);
        if not Verifying then Miss := True;
        try
          { INTRINSICS ANSWER ONLY IN THE var/out DIRECTION, and that restriction
            was bought with a corpus A/B, not reasoned out.

            IntrinsicSignature is documented as being "for display". Read as a
            dataflow oracle it is WRONG in the by-value direction: `SizeOf(X)`
            is declared `SizeOf(X)` with no modifier, which parses as a value
            parameter -- but SizeOf is a COMPILE-TIME TYPE QUERY and does not
            read X at all. The same holds for TypeInfo, High and Low.

            Measured on ORM3 before this restriction: treating those as reads
            added 402 findings at error severity, and the two sampled by hand
            were both false --
              FillChar(StartupInfo, SizeOf(StartupInfo), 0)
              GetSystemDirectory(path, SizeOf(path))
            i.e. it reported the buffer as used-before-assignment on the very
            line that ZEROES it, which is the exact defect shape this whole
            change exists to remove.

            So an intrinsic may say "by reference" (SetLength, Inc, Dec really
            do write their argument) and may never say "by value". }
          Sig := IntrinsicSignature(ACalleeName);
          if Sig <> '' then
          begin
            if not ModeOf(Sig, Result) then Result := pmUnknown;
            if (Result <> pmVar) and (Result <> pmOut) then Result := pmUnknown;
            Exit;
          end;
          { THE PROJECT INDEX FIRST, THE LIBRARY INDEX ONLY IF IT SAYS NOTHING.
            Shape C's own example is `ReadFile(H, Buf[0], ...)`, whose `var
            Buffer` lives in library-<platform>.sqlite and NOWHERE in a project
            index -- so a project-only lookup answers pmUnknown and the defect
            the note filed stays exactly as it was. Measured: with the library
            store not consulted, ORM3 showed ZERO removals.

            Order matters and is not arbitrary. A project routine that shadows
            an RTL name is the one the call site means, so the project answers
            first; the library is consulted only where the project is silent,
            which is the same precedence CLAUDE.md states for the authoritative
            set (project + platform library, in that order). }
          if (Length(Syms) = 0) and (ALibStore <> nil) then
            Syms := ALibStore.FindSymbolsByExactName(ACalleeName);
          Any := False;
          Seen := pmUnknown;
          MethodAny := False;
          MethodSeen := pmUnknown;
          for I := 0 to High(Syms) do  // dl:ok index-loop-to-for-in@4bc8 -- REVIEWED 2026-12-23 SELFLZ25: TSymbol is a large record of strings; for-in would copy one per overload, the subscript does not
          begin
            { ONLY A FREE ROUTINE MAY ANSWER A BARE-NAME CALL. A bare `Foo(...)`
              resolves to a free routine or to a method of the ENCLOSING class;
              it can never reach an unrelated class's method. Allowing methods
              made this a NAME MATCH rather than a resolution, which is the
              mechanism CLAUDE.md warns about, and the A/B caught it:

                New(Data)   matched PDFlibSmartAccess.TSmartPDFWriter.New
                                    (Const Version: AnsiString) -> "const" -> READ
                Move(P, N, SizeOf(N)) matched PDFlibStruct.TPDFArray.Move
                                    (Index, NewPos: Integer)   -> value  -> READ

              Both are RTL routines absent from this index and from
              IntrinsicSignature, and an unrelated PDF library answered for
              them -- reporting the buffer as used-before-assignment on the line
              that ALLOCATES it. Note the "all matches must agree" rule did NOT
              save this: there was exactly ONE match and it was the wrong one.
              Agreement is not resolution.

              A SAME-NAMED METHOD MAY NOT ANSWER, BUT IT MAY VETO. The bare call
              may be that method of the enclosing class: `Lookup(Name, Info)`
              inside TBnRun means TBnRun.Lookup(...; out AInfo), while a free
              Lookup(const AClassQName, AMember: string) in another unit said
              "const" and reported Info at error severity on the line that
              fills it (DLTester DLT.T4as4.UbaMethodHomonym). A method whose mode at
              this position differs makes the call ambiguous -> pmUnknown. }
            if Syms[I].Signature = '' then Continue;
            if Syms[I].Kind = skMethod then
            begin
              if ModeOf(Syms[I].Signature, M) then
                if not MethodAny then
                begin
                  MethodSeen := M;
                  MethodAny := True;
                end
                else if M <> MethodSeen then
                  MethodSeen := pmUnknown;
              Continue;
            end;
            if not (Syms[I].Kind in [skProcedure, skFunction]) then Continue;  // dl:ok nonminimal-bool@cf35 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
            if not ModeOf(Syms[I].Signature, M) then Continue;
            if not Any then begin Seen := M;
            Any := True; end
            else if M <> Seen then begin Seen := pmUnknown;
            Break; end;
          end;
          if Any and MethodAny and (MethodSeen <> Seen) then Seen := pmUnknown;
          Result := if Any then Seen else pmUnknown;
        finally
          OracleCheckPM(Verifying, Cached, Result, Key);
          AStore.FlowOracles.ParamMd.AddOrSetValue(Key, Ord(Result));
        end;
        finally
          OracleTick(ORACLE_PARAM, T0, 0, Miss);
        end;
      end
  else
    Result := nil;
end;

{ The lookup of a callee's parameter mode, shared by Check (double-free, the by-value / out-arg rules) and by
  TAstChecker.CheckUseAfterFree: the store's answer first, then the same-unit signatures. }
{ 2.8 PREC28-B: the untyped `var` argument of the System routines that fill memory. An index answers these names badly:
  `Move` is also a method of many classes, and FillChar has overloads. }
function FillsArgument(const ACalleeName: string; AIndex: Integer): Boolean;
begin
  Result := ((AIndex = 0) and SameText(ACalleeName, 'FillChar'))  // dl:ok boolean-expression-complexity@9e23 -- REVIEWED 2026-12-25 INT28: one shape test; its terms are the cases the comment above names
    or ((AIndex = 1) and (SameText(ACalleeName, 'Move') or SameText(ACalleeName, 'BlockRead')))
    or ((AIndex = 3) and SameText(ACalleeName, 'GetGlyphOutline')); { declared const, written all the same }  // dl:ok magic-literal@2852 -- REVIEWED 2026-12-25 INT28: position of a parameter or token in a fixed pattern
end;

{ 2.8 PREC28-B: True when the platform library declares ATypeText as a record and nothing else, and -- with a member
  name -- that record has a callable member of that name. Asked only when the project index does not know the type:
  `var M: TMarshaller; .. M.AsAnsi(S)`, `Ctx.GetType(..)` on a TRttiContext. }
function LibraryRecordMethod(const ALibStore, AStore: ISymbolStore; AFileId: Int64; const ATypeText, AMember: string; ADepth: Integer = 0): Boolean;
const
  MAX_ALIAS_DEPTH = 4;
begin
  Result := False;
  if (ALibStore = nil) or (ADepth > MAX_ALIAS_DEPTH) then Exit;
  var Leaf: string := Trim(ATypeText);
  { 2.11: TNullable<System.Integer>: the generic record itself declares the methods }
  if Leaf.EndsWith('>') then Leaf := Trim(Leaf.Split(['<'])[0]);
  Leaf := Copy(Leaf, LastDelimiter('.', Leaf) + 1, MaxInt);
  if (Leaf = '') or (Leaf.IndexOfAny([' ', '[', '<', '^']) >= 0) then Exit;
  var Records: Integer := 0;
  var Target: string := '';
  for var S: TSymbol in LibraryDeclarations(ALibStore, AStore, AFileId, Leaf) do
  begin
    if S.Kind in [skClass, skInterface, skEnum] then Exit(False);
    { TPoint = System.Types.TPoint names the record again, TDeviceMode = TDeviceModeW another one }
    if (S.Kind = skTypeAlias) and not SameText(Copy(S.Signature, LastDelimiter('.', S.Signature) + 1, MaxInt), Leaf) then Target := S.Signature;
    if S.Kind = skRecord then Inc(Records);
    if (S.Kind <> skRecord) or Result then Continue;
    Result := AMember = '';
    if not Result then
    begin
      var M: TSymbol := ALibStore.FindChildSymbolByName(S.Id, AMember);
      Result := (M.Id > 0) and CanBeCallTarget(M.Kind);
    end;
  end;
  if (Records = 0) and (Target <> '') then Result := LibraryRecordMethod(ALibStore, AStore, AFileId, Target, AMember, ADepth + 1);
end;

{ 2.8 PREC28-B: True when a helper of the record ATypeText, in the project or in the library, has a routine AMember:
  R.Init(3) on a TRect starts the record just as a method of its own does. }
function RecordHelperMethod(const AStores: array of ISymbolStore; const ATypeText, AMember: string): Boolean;
begin
  Result := False;
  var Leaf: string := Copy(Trim(ATypeText), LastDelimiter('.', Trim(ATypeText)) + 1, MaxInt);
  for var St: ISymbolStore in AStores do
    if St <> nil then
      for var Edge: THelperEdge in St.FindHelpersOfType(Leaf) do
      begin
        var M: TSymbol := St.FindChildSymbolByName(Edge.HelperSymbolId, AMember);
        if (M.Id > 0) and CanBeCallTarget(M.Kind) then Exit(True);
      end;
end;

function MakeParamModeLookup(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ASrc: TBytes): TParamModeLookup;  // dl:ok data-clump@56c3, too-many-exit-points@2f0e -- REVIEWED 2026-12-23 USEAFTERFREE25: (callee name, argument index, store, library store) are the existing oracle lookup's own parameters, moved verbatim out of Check; a record for them is a unit-wide refactor; 2026-12-26 W51: each exit is one answer of the lookup
var
  StoreModes: TParamModeLookup;
  SigBox    : TUnitSigsBox;
  Keeper    : IInterface;
begin
  StoreModes := MakeStoreParamMode(AStore, ALibStore, AFileId);
  SigBox := TUnitSigsBox.Create;
  Keeper := SigBox; { the closure keeps the frame, the frame keeps the box: freed with the closure }
  { SAME-UNIT SIGNATURES, add-only. A free routine declared in THIS file with an
    untyped `var X` / `out X` (or a typed var/out) parameter writes the matching
    argument, whether or not a store is open: `FillBuf(pb[0], 2)` then a read of
    `pb[0]` was reported on the line that fills it. Only var/out is ever
    answered (everything else stays pmUnknown, i.e. the pre-existing
    conservative behaviour), and only when every same-named routine in the file
    agrees at that position, so this can only withdraw a spurious read. }
  Result :=
    function(const ACalleeName: string; AIndex: Integer): TParamMode
    var
      Sigs: TArray<string>;
      Sg  : string;
      PS  : TArray<TParamPart>;
      M, Seen: TParamMode;
      First: Boolean;
      Mt  : TMatch;
      Key : string;
      Cur : TArray<string>;
    begin
      Result := pmUnknown;
      if FillsArgument(ACalleeName, AIndex) then Exit(pmVar);
      if Assigned(StoreModes) then Result := StoreModes(ACalleeName, AIndex);
      { Keeper is read here ONLY so the compiler captures it: a local the closure never names is released at function exit,
        which frees SigBox under the closure. }
      if (Result <> pmUnknown) or (ACalleeName = '') or (AIndex < 0) or (not Assigned(Keeper)) then Exit;
      if not Assigned(SigBox.Map) then
      begin
        SigBox.Map := TDictionary<string, TArray<string>>.Create;
        for Mt in TRegEx.Matches(TSourcePage.ByteText(ASrc),
                    '(?im)^[ \t]*(?:class[ \t]+)?(?:procedure|function)[ \t]+(\w+)[ \t]*(\([^)]*\))') do
        begin
          Key := LowerCase(Mt.Groups[1].Value);
          if not SigBox.Map.TryGetValue(Key, Cur) then Cur := nil;
          SigBox.Map.AddOrSetValue(Key, Cur + [Mt.Groups[2].Value]);
        end;
      end;
      if not SigBox.Map.TryGetValue(LowerCase(ACalleeName), Sigs) then Exit;
      First := True;
      Seen  := pmUnknown;
      for Sg in Sigs do
      begin
        PS := ParseSignatureParams(Sg);
        if AIndex > High(PS) then Exit;
        if SameText(PS[AIndex].Modifier, 'var') then M := pmVar
        else if SameText(PS[AIndex].Modifier, 'out') then M := pmOut
        else Exit;
        if First then
        begin
          Seen  := M;
          First := False;
        end
        else if M <> Seen then Exit;
      end;
      Result := Seen;
    end;
end;

type
  { 2.11: what is known of the routines called in one file. The solver asks for the same names at every step, and each answer searched
    the whole source or both indexes: a tenth of the time of a save of a large unit. }
  IUndeclaredHere = interface
    ['{0B4B7E0C-93D7-4F0B-8E0D-3C6A2A5B9E41}']
    function Has(const ACallee: string): Boolean;             { nobody declares it }
    function SetsAlways(const AMethod: string; AIndex: Integer): Boolean; { EveryMethodSets }
  end;

  TUndeclaredHere = class(TInterfacedObject, IUndeclaredHere)
  strict private
    FStore, FLibStore: ISymbolStore;
    FFileId: Int64;
    FSrc   : TBytes;
    FSource: string; { FSrc as text, made for the first question }
    FKnown : TDictionary<string, Boolean>;
    FSets  : TDictionary<string, Boolean>; { lower-case method#parameter }
    function Ask(const ACallee: string): Boolean;
  public
    constructor Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ASrc: TBytes);
    destructor Destroy; override;
    function Has(const ACallee: string): Boolean;
    function SetsAlways(const AMethod: string; AIndex: Integer): Boolean;
  end;

constructor TUndeclaredHere.Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ASrc: TBytes);
begin
  inherited Create;
  FStore := AStore;
  FLibStore := ALibStore;
  FFileId := AFileId;
  FSrc := ASrc;
  FKnown := TDictionary<string, Boolean>.Create;
  FSets := TDictionary<string, Boolean>.Create;
end;

destructor TUndeclaredHere.Destroy;
begin
  FSets.Free;
  FKnown.Free;
  inherited Destroy;
end;

function TUndeclaredHere.Has(const ACallee: string): Boolean;
begin
  if FKnown.TryGetValue(ACallee, Result) then Exit;
  Result := Ask(ACallee);
  FKnown.Add(ACallee, Result);
end;

function TUndeclaredHere.Ask(const ACallee: string): Boolean;
begin
  Result := False;
  if (IntrinsicSignature(ACallee) <> '') or (Length(NamedInReach(FStore, FFileId, ACallee)) > 0) then Exit;
  if (FLibStore <> nil) and (Length(FLibStore.FindSymbolsByExactName(ACallee)) > 0) then Exit;
  if FSource = '' then FSource := TSourcePage.ByteText(FSrc);
  Result := not TRegEx.IsMatch(FSource, '(?i)\b(procedure|function)\s+(\w+\.)?' + TRegEx.Escape(ACallee) + '\b');
end;

{ 2.11: each method AName of the project and the library that has a parameter number AIndex may give it a new value. Which of them is called
  needs no answer then. 2.17: a library method that sets nothing says so only for a file that uses its unit, unless nothing nearer sets the
  parameter: TryGetValue(AKey; AValue: Pointer) of one unit of a component library had TryGetValue of TDictionary set nothing. }
function EveryMethodSets(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const AName: string; AIndex: Integer): Boolean;
begin
  Result := False;
  var SetsNear: Boolean := False;
  var FarKeeps: Boolean := False;
  var UsedUnits: TArray<string> := nil;
  for var U: TUnitUse in AStore.GetUnitUsesForFile(AFileId) do UsedUnits := UsedUnits + [U.UnitName];
  for var St: ISymbolStore in [AStore, ALibStore] do
    if St <> nil then
      for var Sym: TSymbol in St.FindSymbolsByNameAnyCase(AName) do
      begin
        if not CanBeCallTarget(Sym.Kind) then Continue;
        var Parts: TArray<TParamPart> := ParseSignatureParams(Sym.Signature);
        if AIndex > High(Parts) then Continue;
        var IsNear: Boolean := (St = AStore) or IsUsedUnit(UsedUnits, ChangeFileExt(ExtractFileName(St.GetFilePath(Sym.FileId)), ''));
        if MatchText(Parts[AIndex].Modifier, ['var', 'out']) then
        begin
          Result := True;
          SetsNear := SetsNear or IsNear;
        end
        else if IsNear then Exit(False)
        else FarKeeps := True;
      end;
  if FarKeeps then Result := SetsNear;
end;

function TUndeclaredHere.SetsAlways(const AMethod: string; AIndex: Integer): Boolean;
begin
  var Key: string := LowerCase(AMethod) + '#' + AIndex.ToString;
  if FSets.TryGetValue(Key, Result) then Exit;
  Result := EveryMethodSets(FStore, FLibStore, FFileId, AMethod, AIndex);
  FSets.Add(Key, Result);
end;

{ 2.6 FPFIX26-2: AInner, except that a call to a routine NOBODY declares -- not the project index, not the library index, not
  this unit -- counts as re-pointing its second and later arguments. `P.Free; LoadPlan(Id, P); P.Free;` with an unindexed
  LoadPlan is the reload idiom: a routine that only reads P would read a freed object. The first argument is left alone,
  because TFoo(P) of an unindexed type parses as such a call. Without a project index nothing is known to be undeclared. }
function WithUndeclaredAsVar(const AInner: TParamModeLookup; const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ASrc: TBytes): TParamModeLookup;


begin
  Result := AInner;
  if AStore = nil then Exit;
  var Undeclared: IUndeclaredHere := TUndeclaredHere.Create(AStore, ALibStore, AFileId, ASrc);
  Result :=
    function(const ACalleeName: string; AIndex: Integer): TParamMode
    begin
      if StartsStr('.', ACalleeName) then Exit(if Undeclared.SetsAlways(Copy(ACalleeName, 2, MaxInt), AIndex) then pmVar else pmUnknown);
      Result := AInner(ACalleeName, AIndex);
      if (Result = pmUnknown) and (AIndex >= 1) and (ACalleeName <> '') and Undeclared.Has(ACalleeName) then Result := pmVar;
    end;
end;

{ 2.9 FLOWPREC29: True when ACallee is a routine of the compiler here: neither this unit nor a free routine of a
  unit it uses has the name. }
function IsIntrinsicHere(const ACallee: string; const AStore: ISymbolStore; AFileId: Int64; const ASource: string): Boolean;
begin
  if AStore <> nil then
    for var Sym: TSymbol in InReach(AStore, AFileId, AStore.FindSymbolsByNameAnyCase(ACallee)) do
      if Sym.Kind in [skProcedure, skFunction] then Exit(False);
  Result := not TRegEx.IsMatch(ASource, '(?i)\b(?:procedure|function)\s+(?:[\w<>, ]+\.)?' + TRegEx.Escape(ACallee) + '\b');
end;

type
  { 2.9: IsIntrinsicHere for one file, each name answered once. The solver asks for the same few names (Inc, Length, Write) at every step, and each answer
    searched the whole source. }
  IIntrinsicsHere = interface
    ['{5B0C2C1E-6D0B-4B62-9C39-2E7B7C0F6B11}']
    function Has(const ACallee: string): Boolean;
  end;

  TIntrinsicsHere = class(TInterfacedObject, IIntrinsicsHere)
  strict private
    FStore : ISymbolStore;
    FFileId: Int64;
    FSrc   : TBytes;
    FSource: string; { FSrc as text, made for the first question }
    FKnown : TDictionary<string, Boolean>;
  public
    constructor Create(const AStore: ISymbolStore; AFileId: Int64; const ASrc: TBytes);
    destructor Destroy; override;
    function Has(const ACallee: string): Boolean;
  end;

constructor TIntrinsicsHere.Create(const AStore: ISymbolStore; AFileId: Int64; const ASrc: TBytes);
begin
  inherited Create;
  FStore := AStore;
  FFileId:= AFileId;
  FSrc   := ASrc;
  FKnown := TDictionary<string, Boolean>.Create;
end;

destructor TIntrinsicsHere.Destroy;
begin
  FKnown.Free;
  inherited;
end;

function TIntrinsicsHere.Has(const ACallee: string): Boolean;
begin
  var Key: string := LowerCase(ACallee); { both searches ignore case }
  if FKnown.TryGetValue(Key, Result) then Exit;
  if FSource = '' then FSource := TSourcePage.ByteText(FSrc);
  Result := IsIntrinsicHere(ACallee, FStore, FFileId, FSource);
  FKnown.Add(Key, Result);
end;

{ 2.9 FLOWPREC29: AInner, which knows declared routines only, and the reading positions of Write, Str, Inc and their like. }
function WithIntrinsics(const AInner: TParamModeLookup; const AHere: IIntrinsicsHere): TParamModeLookup;
begin
  Result :=
    function(const ACalleeName: string; AIndex: Integer): TParamMode
    begin
      Result := AInner(ACalleeName, AIndex);
      if (Result = pmUnknown) and (IntrinsicUse(ACalleeName, AIndex) = iuReads) and AHere.Has(ACalleeName) then Result := pmValue;
    end;
end;

{ 2.9 FLOWPREC29: Inc(X), FreeAndNil(X): the call reads X before it writes it. The lattice knows the write only. }
procedure AddReadsBeforeWrite(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable; const AHere: IIntrinsicsHere; AReads: TList<Integer>);
begin
  if ANode.NodeType = 'lambda' then Exit;
  if ANode.NodeType = 'exprCall' then
  begin
    var Callee: TTSNode := ANode.ChildByField('entity');
    var Args: TTSNode := ANode.ChildByField('args');
    if (Callee.NodeType = 'identifier') and not Args.IsNull and (Args.NamedChildCount > 0) and (Args.NamedChild(0).NodeType = 'identifier')
       and (IntrinsicUse(NodeStr(Callee, ASrc), 0) = iuReadsAndWrites) then
    begin
      var Slot: Integer := AVars.IndexOfAt(NodeText(Args.NamedChild(0), ASrc), Integer(Args.NamedChild(0).StartByte));
      if (Slot >= 0) and (AReads.IndexOf(Slot) < 0) and AHere.Has(NodeStr(Callee, ASrc)) then AReads.Add(Slot);
    end;
  end;
  for var I: Integer := 0 to ANode.NamedChildCount - 1 do AddReadsBeforeWrite(ANode.NamedChild(I), ASrc, AVars, AHere, AReads);
end;

class function TFlowChecker.Check(const AFile: string; const AStore: ISymbolStore;  // dl:ok too-many-exit-points@41e9, cyclomatic-complexity@822f, routine-nesting-depth@efa5, cognitive-complexity@d10f, method-too-long@d062, deep-nesting@a3f9 -- W51, W33 (re-read after its edit, the reason stands) SELFLZ25: the per-file entry of the flow rules: its nested routines share the parsed file, the findings list and the per-file memos by closure; splitting it means passing that state around, a separate design step
  AFileId: Int64; const ALibStore: ISymbolStore;
  const AKeep: TFunc<string, Boolean>; ACaseElseExhaustive: Boolean): TArray<TLintFinding>;
var
  PF: TParsedFile;
  IntrinsicsHere: IIntrinsicsHere;
  WantByValue: Boolean; { by-value-arg-before-assignment is kept by this run }
  WantOutArgs: Boolean; { local-only-out-arg or dead-store-before-out-arg is kept }
  { 2.9 LINTSPEED29: which passes this run needs; a pass is skipped only when no rule that reads it is kept }
  WantUba, WantIface, WantDoubleFree, WantResult, WantOutParam: Boolean;
  WantOverwrite, WantWriteOnly, WantSplit, WantLoopVar, WantLeak: Boolean;
  NeedAssigned: Boolean; { the definite-assignment solve }
  NeedLive    : Boolean; { the liveness solve }
  NeedMembers : Boolean; { the straight-line member checks }
  Findings: TList<TLintFinding>;
  Causes  : TList<string>;       { one per finding: '' or rule, routine and variable; see OncePerCause }
  InProc  : Cardinal;            { start of the routine being checked }
  Procs: TArray<TTSNode>;
  OwnsOracle: TCallArgOwns;
  RecMethodDef: TRecordMethodDefPredicate;
  ParamMode   : TParamModeLookup;
  FreedMode   : TParamModeLookup; { ParamMode as double-free asks it, see WithUndeclaredAsVar }
  SameUnitClassKinds: TDictionary<string, Boolean>; { when the store answers tcUnknown }
  SameUnitRecMethods: TDictionary<string, string>; { QRULES24: record methods, when the store answers tcUnknown }
  StoreRecDef : TRecordMethodDefPredicate; { the store half of RecMethodDef }
  CalleeProcs : TDictionary<string, TArray<TNamedProc>>; { path -> its routines; built by OwnsOracle on first need }
  MethodModes : TMethodArgModes; { built on the first candidate finding of the file }
  NoRetFacts  : TNoReturnFacts;  { 1.56 FIX-FLOW: the stored noreturn fact, one per file; the flow graph reads it }
  SlFacts     : TSlUnitFacts;    { v151 WID-FLOW member facts, built on first need }
  SlKinds     : TDictionary<string, Integer>; { memo for SlMemberKind }
  ArgMode     : TArgModeAt;      { the three out-arg / by-value rules; see ScanItemArgs }
  Care        : TObjectCare;     { what the classes of new objects do with themselves; built on the first candidate of object-leak }

  { True when the run reports ARule. }
  function Kept(const ARule: string): Boolean;
  begin
    Result := (not Assigned(AKeep)) or AKeep(ARule);
  end;

  { AVarIx: 2.11, the variable a read is about. One missing assignment makes every read of it wrong, so the reads of one variable
    in one routine become one finding. -1 = the finding stands for itself. }
  procedure Emit(const ARule, ASev, AMsg: string; ALine, ACol: Integer; AVarIx: Integer = -1);
  var F: TLintFinding;
  begin
    F := Default(TLintFinding);
    F.RuleId := ARule;
    F.Severity := ASev;
    F.Message := NameAsWritten(AMsg, LineOfFile(AFile, ALine)); { MSG312: the flow graph keeps names in lower case }
    F.FilePath := AFile;
    { 1.52 BK-COLS2: every caller passes a tree-sitter BYTE column (node StartPoint / Lattices DeclCol);
      the finding reports the CHARACTER column. }
    var Pt: TTSPoint;
    Pt.row:= Cardinal(if ALine > 0 then ALine - 1 else 0);
    Pt.column:= Cardinal(if ACol > 0 then ACol - 1 else 0);
    F.StartLine := ALine;
    F.StartCol := if (ALine > 0) and (ACol > 0) then TAstParseCache.CharCol(AFile, Pt) else ACol;
    F.EndLine := ALine;
    F.EndCol := F.StartCol + 1;
    { 2.8 PREC28-B: a finally part stands in the flow graph once per way that reaches it, so one read was reported once per
      way. One variable read in one statement, one finding; where the ways differ the variable is assigned on one of them, so 'may be used' is the
      true text. }
    if (ARule = RULE_UBA) or (ARule = RULE_MAYBE_UBA) then
      for var K: Integer := Findings.Count - 1 downto 0 do
        if ((Findings[K].RuleId = RULE_UBA) or (Findings[K].RuleId = RULE_MAYBE_UBA)) and (Findings[K].StartLine = F.StartLine) and (Findings[K].StartCol = F.StartCol)
           and (Copy(Findings[K].Message, 1, Pos('" ', Findings[K].Message)) = Copy(F.Message, 1, Pos('" ', F.Message))) then
        begin
          if Findings[K].Message.Contains(' is used before ') then
          begin
            Findings[K] := F;
            Causes[K] := Format('%s|%d|%d', [ARule, InProc, AVarIx]);
          end;
          Exit;
        end;
    Findings.Add(F);
    Causes.Add(if AVarIx < 0 then '' else Format('%s|%d|%d', [ARule, InProc, AVarIx]));
  end;

  { v151 WID-FLOW: SL_FIELD / SL_UNSAFE / SL_UNKNOWN for a member name, from
    this unit's declarations first and the index second; memoised per file. }
  function SlMemberKind(const ALowerName: string): Integer;
  begin
    if SlFacts = nil then SlFacts := TSlUnitFacts.Create(PF.Tree.RootNode, PF.Src);
    if SlKinds = nil then SlKinds := TDictionary<string, Integer>.Create;
    if SlKinds.TryGetValue(ALowerName, Result) then Exit;
    Result := SlFacts.MemberKind(ALowerName);
    if Result = SL_UNKNOWN then Result := SlStoreMemberKind(ALowerName, AStore, ALibStore, AFileId);
    SlKinds.Add(ALowerName, Result);
  end;

  { True when ASegs is a member path the straight-line checks may judge: not
    a bare routine variable (the lattices own those), its head a routine
    variable or a field, and every later name a field. }
  function SlMemberPathOk(const ASegs: TArray<string>; AVars: TRoutineVarTable): Boolean;
  var K: Integer;
  begin
    Result := False;
    if Length(ASegs) = 0 then Exit;
    if AVars.IndexOf(ASegs[0]) >= 0 then
    begin
      if Length(ASegs) = 1 then Exit;
    end
    else if SlMemberKind(ASegs[0]) <> SL_FIELD then Exit;
    if ASegs[High(ASegs)] = '^' then Exit;
    for K := 1 to High(ASegs) do
      if (ASegs[K] <> '^') and (SlMemberKind(ASegs[K]) <> SL_FIELD) then Exit;
    Result := True;
  end;

  { 2.1 (PAS-128): True when ASegs is Result or a var / out parameter stored twice in a row, AFirst then ASecond. The
    lattices leave these to the caller, who sees only the second value. `X := nil` first may release an interface, and a
    second store that reads the variable is no overwrite. }
  function SlCallerVisible(const ASegs: TArray<string>; const AFirst, ASecond: TTSNode; AVars: TRoutineVarTable): Boolean;
  begin
    if Length(ASegs) <> 1 then Exit(False);
    var Index: Integer := AVars.IndexOf(ASegs[0]);
    Result := (Index >= 0) and (AVars.Get(Index).Kind in [vkResult, vkParamVar, vkParamOut])
              and (AFirst.ChildByField('rhs').NodeType <> 'kNil')
              and not SameText(Trim(NodeStr(ASecond.ChildByField('rhs'), PF.Src)), ASegs[0]);
  end;

  { 2.8 PREC28-B: 'Query.Filtered := False; Query.Filtered := True' switches a property off and on again to run its setter.
    The index answers by the bare name, so a property can look like a field here; an F name is one. 2.9 GUARDS28: so is a
    member the index has as a field of the type the variable is declared with (Options.Verbose of a record). }
  function SlSwitchedAgain(const ASegs: TArray<string>; const AFirst, ASecond: TTSNode; AVars: TRoutineVarTable): Boolean;

    function IsFieldOfVariable(const AMember: string): Boolean;
    begin
      Result := False;
      var Index: Integer := AVars.IndexOf(ASegs[0]);
      if (Length(ASegs) <> 2) or (Index < 0) or (AStore = nil) then Exit;
      for var T: TSymbol in InReach(AStore, AFileId, AStore.FindSymbolsByNameAnyCase(Trim(AVars.Get(Index).TypeText))) do
        if T.Kind in [skRecord, skClass] then
        begin
          var Member: TSymbol := AStore.FindChildSymbolByName(T.Id, AMember);
          if (Member.Id <= 0) or (Member.Kind <> skField) then Exit(False);
          Result := True;
        end;
    end;

  begin
    var Name: string := Trim(NodeStr(AFirst.ChildByField('lhs'), PF.Src));
    Name := Name.Substring(Name.LastIndexOf('.') + 1);
    if (Length(ASegs) < 2) or (Length(Name) > 1) and (Name[1] = 'F') and CharInSet(Name[2], ['A'..'Z']) or IsFieldOfVariable(Name) then Exit(False);
    var One: string := LowerCase(Trim(NodeStr(AFirst.ChildByField('rhs'), PF.Src)));
    var Two: string := LowerCase(Trim(NodeStr(ASecond.ChildByField('rhs'), PF.Src)));
    Result := (One <> Two) and MatchStr(One, ['true', 'false']) and MatchStr(Two, ['true', 'false']);
  end;

  function ObjectCare: TObjectCare;
  begin
    if Care = nil then
      Care := if AStore = nil then TObjectCare.CreateForSource(TEncoding.UTF8.GetString(PF.Src)) else TObjectCare.Create(AStore, ALibStore, AFileId);
    Result := Care;
  end;

  { True when ATypeName (as written) is a class whose discarded construction is
    a certain leak: a class (not a record / interface), and not one whose
    lifetime is managed elsewhere -- a thread (the self-freeing idiom), a
    component (an owner), an exception (exception-constructed-but-not-raised
    reports it) or a reference-counted object. Unknown -> False. }
  function SlLeakingClass(const ATypeName: string): Boolean;  // dl:ok too-many-exit-points@2c63 -- each Exit is one way the leak is not proven (managed ancestor, unknown chain)
  const
    MANAGED: array[0..3] of string = ('tthread', 'tcomponent', 'exception', 'tinterfacedobject');
  var
    Cls, Par, Anc: string;
    Guard: Integer;
    Syms: TArray<TSymbol>;
    IsCls: Boolean;
    S: TSymbol;
    M: string;
  begin
    Result := False;
    Cls := LowerCase(ATypeName);
    if (Length(ATypeName) >= 2) and (ATypeName[1] = 'E') and CharInSet(ATypeName[2], ['A'..'Z']) then Exit;
    if TypeIsRefCountedOrValue(ATypeName, AStore, AFileId) then Exit;
    if SlFacts = nil then SlFacts := TSlUnitFacts.Create(PF.Tree.RootNode, PF.Src);
    { 1. declared in THIS unit: walk the in-unit parent chain to its end }
    if SlFacts.ClassParent(Cls, Par) then
    begin
      Guard := 0;
      repeat
        if (Par = '') or (Par = 'tobject') then Exit(True); { the chain ends at TObject }
        for M in MANAGED do if Par = M then Exit;
        Cls := Par;
        Inc(Guard);
      until (not SlFacts.ClassParent(Cls, Par)) or (Guard > SL_MAX_CHAIN);
      if Guard > SL_MAX_CHAIN then Exit;
      { Cls is now an ancestor this unit does not declare: the index decides }
    end;
    { 2. the index: a class symbol, no managed ancestor in either store. 2.11: without one, a well-known class }
    if AStore = nil then
    begin
      var Known: string := ObjectCare.KnownWithoutIndex(ATypeName);
      Exit((Known <> '') and not TKnownClasses.IsComponent(Known));
    end;
    IsCls := False;
    Syms := NamedInReach(AStore, AFileId, Cls);
    if (Length(Syms) = 0) and (ALibStore <> nil) then Syms := ALibStore.FindSymbolsByExactName(Cls);
    for S in Syms do
      if S.Kind = skClass then IsCls := True
      else if S.Kind in [skInterface, skRecord] then Exit;
    if (Length(Syms) = 0) and not IsCls then
    begin
      var Known: string := TKnownClasses.Find(AStore, AFileId, ATypeName, 0);
      Exit((Known <> '') and not TKnownClasses.IsComponent(Known));
    end;
    if not IsCls then Exit;
    for M in MANAGED do
    begin
      if AStore.IsDescendantOf(Cls, M, AFileId) then Exit;
      if (ALibStore <> nil) and ALibStore.IsDescendantOf(Cls, M, 0) then Exit;
    end;
    for Anc in AStore.UnresolvedAncestorNames(Cls, AFileId) do
    begin
      if SameText(Anc, 'TObject') then Continue;
      if ALibStore = nil then Exit;
      for M in MANAGED do
        if SameText(Anc, M) or ALibStore.IsDescendantOf(Anc, M, 0) then Exit;
      if Length(ALibStore.FindSymbolsByExactName(Anc)) = 0 then Exit; { the chain ends unseen }
    end;
    Result := True;
  end;

  { 2.9 FLOWPREC29: a read the lattice finds unassigned on some or every path is used-before-assignment when UnassignedProved agrees. }
  function ReadProved(ACfg: TCfg; AVars: TRoutineVarTable; ABlock, AItem, ASlot: Integer): Boolean;
  begin
    if UsedInInactiveCode(ACfg.RoutineNode, AVars.Get(ASlot).Name, AFile) then Exit(False);
    var Read: TUnassignedRead;
    Read.Cfg      := ACfg;
    Read.Vars     := AVars;
    Read.Src      := PF.Src;
    Read.Block    := ABlock;
    Read.Item     := AItem;
    Read.Slot     := ASlot;
    Read.Store    := AStore;
    Read.LibStore := ALibStore;
    Read.FileId   := AFileId;
    Read.ArgMode  := TArgModeOf(ArgMode);
    Result := UnassignedProved(Read);
  end;

  { 2.9 FLOWPREC29: the finding goes out as object-leak when LeakProof proves it, else as maybe-object-leak. }
  procedure EmitLeak(ACfg: TCfg; AVars: TRoutineVarTable; AIdx: Integer; const AProc: TTSNode; ARow, ACol: Integer);
  begin
    var Name: string := AVars.Get(AIdx).Name;
    var Line: Integer := 0;
    var Proof: TLeakProof := lpNone;
    if not UsedInInactiveCode(AProc, Name, AFile) then Proof := LeakProof(ACfg, AVars, AIdx, PF.Src, ObjectCare, OwnsOracle, Line);
    case Proof of
      lpNever : Emit(RULE_LEAK, 'warning', Format('Object "%s" is never freed: nothing after its creation frees it, stores it or hands it over.', [Name]), Line,
                  if Line = ARow then ACol else 1);
      lpWayOut: Emit(RULE_LEAK, 'warning', Format('Object "%s" is lost when the routine ends after line %d: no path to that point frees it, stores it or hands it over.',
                  [Name, Line]), ARow, ACol);
    else
      Emit(RULE_MAYBE_LEAK, 'info', Format('Object "%s" may be leaked: created but not freed or transferred on some path.', [Name]), ARow, ACol);
    end;
  end;

  procedure CheckStraightLineMembers(ACfg: TCfg; AVars: TRoutineVarTable);
  var
    B, I: Integer;
    A1, A2: TTSNode;
    P1, P2: TArray<string>;
    TypeName: string;
  begin
    for B := 0 to ACfg.BlockCount - 1 do
      for I := 0 to ACfg.Blocks[B].Items.Count - 1 do
      begin
        A1 := ACfg.Blocks[B].Items[I].Node;
        if ACfg.Blocks[B].Items[I].Opaque then Continue;

        { object-leak: a constructed object that nothing holds }
        TypeName := SlDiscardedCreateType(A1, PF.Src);
        if (TypeName <> '') and (AVars.IndexOf(LowerCase(TypeName)) < 0)
           and SlLeakingClass(TypeName) then
          Emit(if ObjectCare.MakerMustFree(TypeName, 'Create') then RULE_LEAK else RULE_MAYBE_LEAK, 'warning',
            Format('Object of class "%s" is constructed and immediately lost: the result of Create ' +
                   'is not stored, so nothing can ever free it.', [TypeName]),
            Integer(A1.StartPoint.Row) + 1, Integer(A1.StartPoint.Column) + 1);

        { a comment between two statements is an item of its own (2.1): step over it }
        var Next: Integer := I + 1;
        while (Next < ACfg.Blocks[B].Items.Count) and (ACfg.Blocks[B].Items[Next].Node.NodeType = 'comment') do Inc(Next);
        if Next >= ACfg.Blocks[B].Items.Count then Continue;
        if ACfg.Blocks[B].Items[Next].Opaque then Continue;
        A2 := ACfg.Blocks[B].Items[Next].Node;

        { overwrite-before-read: two adjacent stores to one member path }
        if (A1.NodeType = 'assignment') and (A2.NodeType = 'assignment')
           and (A1.ChildByField('operator').NodeType = 'kAssign')
           and (A2.ChildByField('operator').NodeType = 'kAssign') then
        begin
          P1 := SlPathSegments(A1.ChildByField('lhs'), PF.Src);
          P2 := SlPathSegments(A2.ChildByField('lhs'), PF.Src);
          if (Length(P1) > 0) and (string.Join('.', P1) = string.Join('.', P2))
             and SlPlainValue(A2.ChildByField('rhs'), PF.Src, AVars)
             and (SlMemberPathOk(P1, AVars) or SlCallerVisible(P1, A1, A2, AVars)) and not SlSwitchedAgain(P1, A1, A2, AVars) then
            Emit('overwrite-before-read', 'warning',
              Format(if Length(P1) = 1 then 'Assignment to "%s" is overwritten before it is read (dead store).'
                else 'Member "%s" is assigned again on the next line before the first value is read (dead store).',
                [Trim(NodeStr(A1.ChildByField('lhs'), PF.Src))]),
              Integer(A1.StartPoint.Row) + 1, Integer(A1.StartPoint.Column) + 1);
        end;

        { double-free: two adjacent frees of one member path }
        P1 := SlFreedPath(A1, PF.Src);
        if Length(P1) > 0 then
        begin
          P2 := SlFreedPath(A2, PF.Src);
          if (string.Join('.', P1) = string.Join('.', P2)) and SlMemberPathOk(P1, AVars) then
            Emit('double-free', 'warning',
              Format('Member "%s" is freed twice in a row (double free) -- the second free hits a dangling pointer; ' +
                     'use FreeAndNil or drop one of the frees.', [SlPathDisplay(P1)]),
              Integer(A2.StartPoint.Row) + 1, Integer(A2.StartPoint.Column) + 1);
        end;
      end;
  end;

  { True when ANode names AName other than inside an anonymous method that declares a parameter or variable of that name. }
  { Found := True; Break; in the loop, and Found is asked before the counter is read: the counter stands where Break left it. }
  function FoundFlagAsked(const pLoop, pRead: TTSNode; const pSrc: TBytes): Boolean;
  begin
    var LoopText: string:= TSourcePage.ByteText(pSrc, Integer(pLoop.StartByte), Integer(pLoop.EndByte - pLoop.StartByte));
    if pRead.EndByte <= pLoop.EndByte then Exit(False);
    var After: string:= TSourcePage.ByteText(pSrc, Integer(pLoop.EndByte), Integer(pRead.EndByte - pLoop.EndByte));
    for var M: TMatch in TRegEx.Matches(LoopText, '\b(\w+)\s*:=\s*True\s*;\s*(?:\{[^}]*\}\s*|//[^\n]*\n\s*)*Break\b', [roIgnoreCase]) do
      if TRegEx.IsMatch(After, '\bif\b[^;]*\b' + M.Groups[1].Value + '\b', [roIgnoreCase]) then Exit(True);
    Result:= False;
  end;

  function MentionsOutsideOwner(const ANode: TTSNode; const ASrc: TBytes; const AName: string): Boolean;

    function DeclaresIt(const N: TTSNode): Boolean;
    begin
      if (N.NodeType = 'declVar') or (N.NodeType = 'declArg') then
        for var K: Integer := 0 to N.NamedChildCount - 1 do
          if (N.NamedChild(K).NodeType = 'identifier') and SameText(NodeStr(N.NamedChild(K), ASrc), AName) then Exit(True);
      for var K: Integer := 0 to N.NamedChildCount - 1 do
        if DeclaresIt(N.NamedChild(K)) then Exit(True);
      Result := False;
    end;

  begin
    if ANode.IsNull then Exit(False);
    if (ANode.NodeType = 'identifier') and SameText(NodeStr(ANode, ASrc), AName) then Exit(True);
    if (ANode.NodeType = 'lambda') and DeclaresIt(ANode) then Exit(False);
    for var K: Integer := 0 to ANode.NamedChildCount - 1 do
      if MentionsOutsideOwner(ANode.NamedChild(K), ASrc, AName) then Exit(True);
    Result := False;
  end;

  { True when the caller learns something from the routine besides parameter AOut: a function result, another var or out
    parameter, or a value behind a pointer parameter (pceltFetched: PLongint). A size the caller passed tells it too: ARoutine
    compares a value parameter by order or with 0 (if ASize > 0 then FillChar(P, ASize, 0)). So does the kind of the buffer it
    passed (case AKind of ..). }
  function TellsCaller(AVars: TRoutineVarTable; AOut: Integer; const ARoutine: TTSNode; const ASrc: TBytes): Boolean;
  begin
    Result := AVars.IndexOf('result') >= 0;
    var PointerType: TRegEx := TRegEx.Create('^(\^|Pointer$|P[A-Z])');
    for var K: Integer := 0 to AVars.Count - 1 do
      Result := Result or ((K <> AOut) and ((AVars.Get(K).Kind in [vkParamVar, vkParamOut])
        or ((AVars.Get(K).Kind in [vkParamValue, vkParamConst]) and PointerType.IsMatch(Trim(AVars.Get(K).TypeText)))));
    if Result then Exit;
    var Text: string := NodeStr(ARoutine, ASrc);
    for var M: TMatch in TRegEx.Matches(Text, '\bcase\s+([a-z_]\w*)\s+of\b|\b([a-z_]\w*)\s*(?:<=|>=|<(?!>)|>|(?:<>|(?<!:)=)\s*0\b)', [roIgnoreCase]) do
    begin
      var Slot: Integer := AVars.IndexOf(LowerCase(M.Groups[M.Groups.Count - 1].Value));
      if (Slot >= 0) and (AVars.Get(Slot).Kind in [vkParamValue, vkParamConst]) then Exit(True);
    end;
  end;

  { AStatement = X.Free(P): the method takes what it frees, so X itself lives on. }
  function FreesItsArgument(const AStatement: TTSNode): Boolean;
  begin
    var Call: TTSNode := AStatement;
    if (Call.NodeType = 'statement') and (Call.NamedChildCount > 0) then Call := Call.NamedChild(0);
    if Call.NodeType <> 'exprCall' then Exit(False);
    var Args: TTSNode := Call.ChildByField('args');
    Result := (Call.ChildByField('entity').NodeType = 'exprDot') and (not Args.IsNull) and (Args.NamedChildCount > 0);
  end;

  { AFree stands in the except part of a try whose try part frees the variable once, as its last statement: when that
    free has run, nothing is left in the try part that could raise into the except part. 2.9 GUARDS28: a free inside an
    earlier statement (`if Done then begin L.Free; Log; Exit end`) counts too, unless Exit follows it at once.
    2.10: the last statement may be an if whose branch ends with the free. 2.18: constants written to a local variable or to
    Result between the free and the Exit cannot raise either. }
  function FreedOnlyLastInTry(const AFree: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable; AVar: Integer): Boolean;

    { AStmt frees AVar at some place inside it. }
    function FreesAnywhere(const AStmt: TTSNode): Boolean;
    begin
      var Kind: TFreeKind;
      if DetectFreedVarKind(AStmt, ASrc, AVars, Kind) = AVar then Exit(True);
      for var K: Integer := 0 to AStmt.NamedChildCount - 1 do
        if FreesAnywhere(AStmt.NamedChild(K)) then Exit(True);
      Result := False;
    end;

    { sets a variable to a number, a text or True / False, and does nothing else }
    function SetsConstant(const AStmt: TTSNode): Boolean;
    begin
      var Assign: TTSNode := AStmt;
      if (Assign.NodeType = 'statement') and (Assign.NamedChildCount > 0) then Assign := Assign.NamedChild(0);
      if Assign.NodeType <> 'assignment' then Exit(False);
      var Target: TTSNode := Assign.ChildByField('lhs');
      Result := (Target.NodeType = 'identifier') and (AVars.IndexOf(LowerCase(Trim(NodeStr(Target, ASrc)))) >= 0)
        and TRegEx.IsMatch(NodeStr(Assign.ChildByField('rhs'), ASrc), '^\s*(True|False|nil|-?\d+)\s*$', [roIgnoreCase]);
    end;

    { A free of AVar inside AStmt with something behind it that could raise. ATail: nothing follows AStmt itself, so
      a free that ends a branch of it has nothing behind it either (2.10); a loop or an inner try has. }
    function FreesWithin(const AStmt: TTSNode; ATail: Boolean): Boolean;
    begin
      var Kind: TFreeKind;
      if (DetectFreedVarKind(AStmt, ASrc, AVars, Kind) = AVar) and (Kind = fkRawFree) then
      begin
        var Next: TTSNode := AStmt.NextNamedSibling;
        while (not Next.IsNull) and (MatchStr(Next.NodeType, ['comment', 'pp']) or SetsConstant(Next)) do Next := Next.NextNamedSibling;
        if Next.IsNull or (Next.NodeType = 'kEnd') or (Next.NodeType = 'kElse') then Exit(not ATail);
        Exit(not SameText(Trim(NodeStr(Next, ASrc)).TrimRight([';']), 'Exit'));
      end;
      var InTail: Boolean := ATail and not MatchText(AStmt.NodeType, ['for', 'foreach', 'while', 'repeat', 'try']);
      for var K: Integer := 0 to AStmt.NamedChildCount - 1 do
      begin
        var Kid: TTSNode := AStmt.NamedChild(K);
        var After: TTSNode := Kid.NextNamedSibling;
        while (not After.IsNull) and (After.NodeType = 'comment') do After := After.NextNamedSibling;
        if FreesWithin(Kid, InTail and (After.IsNull or MatchText(After.NodeType, ['kEnd', 'kElse', 'caseCase']))) then Exit(True);
      end;
      Result := False;
    end;

    { Does APart free AVar, each time with nothing behind the free that could raise? }
    function OnlyLastFrees(const APart: TTSNode): Boolean;
    begin
      var Last: TTSNode := Default(TTSNode);
      for var K: Integer := 0 to APart.NamedChildCount - 1 do
        if APart.NamedChild(K).NodeType <> 'comment' then
        begin
          if (not Last.IsNull) and FreesWithin(Last, False) then Exit(False);
          Last := APart.NamedChild(K);
        end;
      Result := FreesAnywhere(APart) and not FreesWithin(Last, True);
    end;

  begin
    Result := False;
    var Child: TTSNode := AFree;
    var Up: TTSNode := AFree.Parent;
    while (not Up.IsNull) and (Up.NodeType <> 'defProc') and (Up.NodeType <> 'lambda') do
    begin
      if Up.NodeType = 'try' then
      begin
        var Part: TTSNode := Up.ChildByField('try');
        var InExcept: Boolean := False;
        for var K: Integer := 0 to Up.ChildCount - 1 do
          if (Up.Child(K).NodeType = 'kExcept') and (Child.StartByte >= Up.Child(K).EndByte) then InExcept := True;
        if InExcept and not Part.IsNull then Exit(OnlyLastFrees(Part));
      end;
      Child := Up;
      Up := Up.Parent;
    end;
  end;

  procedure CheckRoutine(const AProc: TTSNode);  // dl:ok too-many-locals@9641, method-too-long@c52e, deep-nesting@c041, cyclomatic-complexity@2cb9, cognitive-complexity@8fd9 -- INT29: now method-too-long 993, cyclomatic-complexity 282, cognitive-complexity 930, more branches of the same kind, the reason stands W51, W33 (re-read after its edit, the reason stands); first 2026-11-21, re-read 2026-12-15 to 2026-12-24: one dispatch over statement kinds; restructuring it risks the checker behaviour and gains less
  var
    Cfg: TCfg; Vars: TRoutineVarTable; Ana: IDataFlowAnalysis<TDefAsgnVal>;
    AIn, AOut: TArray<TDefAsgnVal>; ExitVal: TDefAsgnVal;
    B, I, J, ROW, COL, Tgt, Idx, RIx: Integer; It: TCfgItem; V: TRoutineVar;
    Reads, CallDefs: TList<Integer>;
    SeqDefs: TList<Integer>; { and/or left-operand defs -- see CollectAndOrLeftDefs }
    CurMust, CurMay: TArray<Boolean>;
    Derefs: TList<TIfaceDeref>; Dr: TIfaceDeref;
    LiveAna: IDataFlowAnalysis<TArray<Boolean>>;
    LIn, LOut: TArray<TArray<Boolean>>;
    ReadAny, AsgnAny, Live: TArray<Boolean>;
    EscAna: IDataFlowAnalysis<TArray<Boolean>>;
    EIn2, EOut2: TArray<TArray<Boolean>>;
    CreateRow, CreateCol: TArray<Integer>;
    { The type NAME the constructor names, for locals with no declared type
      (`var Re := TRegEx.Create(..)`). TypeIsRefCountedOrValue decides from the
      DECLARED type, which an inline var does not have. }
    CreateType: TArray<string>;
    FreedAna: IDataFlowAnalysis<TFreedVal>;
    FIn, FOut: TArray<TFreedVal>;  // dl:ok local-field-prefix@da76 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    CurFMust, CurFMay: TArray<Boolean>;
    FreedV: Integer; FKind: TFreeKind;  // dl:ok local-field-prefix@f0aa -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    TickAt : Int64;  { phase cursor -- see FlowTick }
    TickEx : Int64;  { time already charged exactly, to subtract from the window }
    Scans  : TArgScanMemo; { per item of THIS routine }
    ObrReported: TArray<Integer>; { stores overwrite-before-read judged in this routine: reported, or silent by its path rule }

    { used-before-assignment, method by-value arm (was the OFF id by-value-arg-before-assignment;
      folded in 1.52 EX1, owner ruling 2026-11-18). The lattice records no read of `G.Take(X)`: its
      mode dispatch asks bare names only. Called on the state BEFORE this item's defs, as the rule
      above it; it skips a local the item already reads, so one line never carries the id twice. }
    procedure CheckByValueArgs(const AIt: TCfgItem);
    begin
      if AIt.Opaque then Exit;
      for var C: Integer in CallDefs do
      begin
        if CurMust[C] or (Reads.IndexOf(C) >= 0) or (SeqDefs.IndexOf(C) >= 0) then Continue;
        var Loc: TRoutineVar:= Vars.Get(C);
        if (Loc.Kind <> vkLocal) or IsManagedType(Loc.TypeText, AStore, AFileId) then Continue;
        if not IntInArray(C, Scans.ScanOf(AIt).ByValue) then Continue;
        { Delphi passes a static array's address, so the callee may be filling it. }
        if MethodModes.IsStaticArrayType(Loc.TypeText) then Continue;
        if StartsAsEmptyArray(Loc.TypeText, AStore, ALibStore, AFileId) then Continue;
        if CurMay[C] then
        begin
          var Guards: TList<string>:= TList<string>.Create;
          try
            CollectGuardTokens(AIt.Node, Cfg.RoutineNode, PF.Src, Guards);
            if (Guards.Count > 0) and AssignedUnderSameGuard(Cfg.RoutineNode, Cfg.RoutineNode,
                 PF.Src, Loc.Name, Integer(AIt.Node.StartByte), Guards, ParamMode) then Continue;
          finally
            Guards.Free;
          end;
        end;
        var Row: Integer:= Integer(AIt.Node.StartPoint.Row) + 1;
        var Col: Integer:= Integer(AIt.Node.StartPoint.Column) + 1;
        if ReadProved(Cfg, Vars, B, I, C) then
          Emit(RULE_UBA, 'error',
            Format('Local "%s" is passed by value to a method before it is assigned.', [Loc.Name]), Row, Col, C)
        else
          Emit(RULE_MAYBE_UBA, 'warning',
            Format('Local "%s" may be passed by value to a method before it is assigned.', [Loc.Name]), Row, Col, C);
      end;
    end;

    { local-only-out-arg and dead-store-before-out-arg. Runs a second solve, and only for a routine with
      an item a local is purely an `out` argument of; everything else pays one scan per item. }
    procedure CheckOutArgLiveness(const ALiveBase: IDataFlowAnalysis<TArray<Boolean>>);
    var
      NewIn, NewOut: TArray<TArray<Boolean>>;
      Item: TCfgItem;
    begin
      var OutAny: TArray<Boolean>;
      var NewRead: TArray<Boolean>;
      SetLength(OutAny, Vars.Count);
      SetLength(NewRead, Vars.Count);
      var HasOut: Boolean:= False;
      for var BI: Integer := 0 to Cfg.BlockCount - 1 do
        for var II: Integer := 0 to Cfg.Blocks[BI].Items.Count - 1 do
        begin
          Item:= Cfg.Blocks[BI].Items[II];
          var Pure: TArray<Integer>:= Scans.ScanOf(Item).PureOut;
          for var X: Integer in Pure do
          begin
            OutAny[X]:= True;
            HasOut:= True;
          end;
          if Item.Opaque then Continue;
          { read-anywhere, mirroring the precompute in CheckRoutine, minus the pure-out arguments }
          Reads.Clear;
          CallDefs.Clear;
          if Item.Node.NodeType = 'assignment' then
          begin
            CollectReadsAndCallDefs(Item.Node.ChildByField('rhs'), PF.Src, Vars, Reads, CallDefs);
            if AssignmentTargetIndex(Item.Node, PF.Src, Vars) < 0 then
            begin
              var Base: Integer:= AssignmentBaseIndex(Item.Node, PF.Src, Vars);
              if Base >= 0 then NewRead[Base]:= True;
              CollectReadsAndCallDefs(Item.Node.ChildByField('lhs'), PF.Src, Vars, Reads, CallDefs);
            end;
          end
          else
            CollectReadsAndCallDefs(Item.Node, PF.Src, Vars, Reads, CallDefs);
          for var X: Integer in Reads do
            if not IntInArray(X, Pure) then NewRead[X]:= True;
          for var X: Integer in CallDefs do
            if not IntInArray(X, Pure) then NewRead[X]:= True;
        end;
      if not HasOut then Exit;

      for var VI: Integer := 0 to Vars.Count - 1 do
      begin
        var Loc: TRoutineVar:= Vars.Get(VI);
        if (Loc.Kind = vkLocal) and OutAny[VI] and (not NewRead[VI]) and (not Loc.Captured) then
          Emit('local-only-out-arg', 'info',
            Format('Local "%s" only receives out arguments; nothing reads it.', [Loc.Name]),
            Loc.DeclLine, Loc.DeclCol);
      end;

      var Ana2: IDataFlowAnalysis<TArray<Boolean>>:= TOutAwareLiveness.Create(ALiveBase, Vars, PF.Src, Scans);
      if not TDataFlowSolver<TArray<Boolean>>.Solve(Cfg, Ana2, NewIn, NewOut) then Exit;
      for var BI: Integer := 0 to Cfg.BlockCount - 1 do
      begin
        var LiveNow: TArray<Boolean>:= Copy(NewOut[BI]);
        for var II: Integer := Cfg.Blocks[BI].Items.Count - 1 downto 0 do
        begin
          Item:= Cfg.Blocks[BI].Items[II];
          if (not Item.Opaque) and (Item.Node.NodeType = 'assignment') then
          begin
            var Store: Integer:= AssignmentTargetIndex(Item.Node, PF.Src, Vars);
            var IsDead: Boolean:= (Store >= 0) and (Vars.Get(Store).Kind = vkLocal) and NewRead[Store];
            IsDead:= IsDead and (not LiveNow[Store]) and (not Vars.Get(Store).Captured);
            if IsDead and (not IntInArray(Integer(Item.Node.StartByte), ObrReported))
               and (not StoreHasEffectLivenessCannotSee(Item.Node, Vars.Get(Store).Name,
                          Vars.Get(Store).TypeText, PF.Src, AStore, AFileId))
               and not ReleasesManagedValue(Item.Node, Vars.Get(Store).Name, Vars.Get(Store).TypeText, PF.Src, AStore, ALibStore, AFileId) then
            begin
              ObrReported:= ObrReported + [Integer(Item.Node.StartByte)];
              Emit('dead-store-before-out-arg', 'warning',
                Format('Assignment to "%s" is overwritten by an out argument before it is read (dead store).',
                  [Vars.Get(Store).Name]),
                Integer(Item.Node.StartPoint.Row) + 1, Integer(Item.Node.StartPoint.Column) + 1);
            end;
          end;
          OutAwareBackward(Item, PF.Src, Vars, Scans.ScanOf(Item).PureOut, Reads, CallDefs, LiveNow);
        end;
      end;
    end;

  begin
    InProc := AProc.StartByte;
    TickAt := TStopwatch.GetTimeStamp;
    TickEx := 0;
    Scans := nil;
    if NoRetFacts = nil then
    begin
      NoRetFacts := TNoReturnFacts.Create(AStore, ALibStore, AFileId, AFile, PF.Src);
      NoRetFacts.ByBody := True;
    end;
    Cfg := TCfgBuilder.Build(AProc, PF.Src, True, NoRetFacts.Oracle(), ACaseElseExhaustive);
    FlowTick(0, TickAt, TickEx);
    Vars := TRoutineVarTable.Build(AProc, PF.Src, True);
    FlowTick(1, TickAt, TickEx);
    try
      if Cfg.Skipped then Exit;
      { v151 WID-FLOW: the member checks need no routine variable -- a
        parameterless method storing a field twice has none. }
      if Vars.Count = 0 then
      begin
        if NeedMembers then CheckStraightLineMembers(Cfg, Vars);
        Exit;
      end;
      Inc(GFlowRoutines);
      Ana := TDefiniteAssignment.Create(Vars, PF.Src, RecMethodDef, ParamMode);
      if NeedAssigned and not TDataFlowSolver<TDefAsgnVal>.Solve(Cfg, Ana, AIn, AOut) then Exit;
      FlowTick(2, TickAt, TickEx);

      Reads := TList<Integer>.Create;
      CallDefs := TList<Integer>.Create;
      SeqDefs := TList<Integer>.Create;
      Derefs := TList<TIfaceDeref>.Create;
      Scans := TArgScanMemo.Create(Vars, PF.Src, ArgMode);
      try
        { ---- used-before-assignment: per-item replay of must/may within a block ---- }
        if WantUba or WantIface then
        for B := 0 to Cfg.BlockCount - 1 do
        begin
          CurMust := Copy(AIn[B].Must);
          CurMay := Copy(AIn[B].May);
          { synthetic entry defs (foreach iterator) }
          ApplyEntryDefs(Cfg.Blocks[B], Vars, CurMust, CurMay, True);
          for I := 0 to Cfg.Blocks[B].Items.Count - 1 do
          begin
            It := Cfg.Blocks[B].Items[I];
            Reads.Clear;
            CallDefs.Clear;
            if It.Node.NodeType = 'assignment' then
            begin
              CollectReadsAndCallDefs(It.Node.ChildByField('rhs'), PF.Src, Vars, Reads, CallDefs, RecMethodDef, ParamMode);
              ApplyArrayHandOver(It.Node, PF.Src, Vars, Reads, CallDefs);
              { A member/indexed WRITE through a CLASS-typed local (`Obj.K := 1`)
                reads the base pointer before the store, so the base is a read.
                The lattice counts a partial write as assigning the base -- right
                for a record, whose storage is the local itself -- so only a base
                the store classifies as tcClass is added. tcUnknown stays silent:
                no `T`-prefix fallback, since records and classes share it.
                Pinned by DLTester DLT.T4as4.UbaClassLocalDerefWrite. }
              var BaseIx: Integer := AssignmentBaseIndex(It.Node, PF.Src, Vars);
              var QualifiedLocalWrite: Boolean := (BaseIx >= 0)
                 and (AssignmentTargetIndex(It.Node, PF.Src, Vars) < 0)
                 and (Vars.Get(BaseIx).Kind = vkLocal);
              { When the store cannot classify the type (no store: `lint <file>`
                with nothing resolved; or a file the store has not indexed, which
                is what a fixture or a freshly edited unit is) only a class THIS
                unit declares qualifies -- see CollectSameUnitClassKinds. }
              var IsClassBase: Boolean := False;
              if QualifiedLocalWrite and (Reads.IndexOf(BaseIx) < 0) then
              begin
                var Cat: TTypeCategory := tcUnknown;
                if AStore <> nil then Cat := CategoryInReach(AStore, Vars.Get(BaseIx).TypeText, AFileId);
                if Cat = tcUnknown then
                begin
                  if SameUnitClassKinds = nil then
                  begin
                    SameUnitClassKinds := TDictionary<string, Boolean>.Create;
                    CollectSameUnitClassKinds(PF.Tree.RootNode, PF.Src, SameUnitClassKinds);
                  end;
                  IsClassBase := SameUnitClassKinds.TryGetValue(
                    LowerCase(Trim(Vars.Get(BaseIx).TypeText)), IsClassBase) and IsClassBase;
                end
                else IsClassBase := Cat = tcClass;
              end;
              if IsClassBase then Reads.Add(BaseIx);
            end
            else
              CollectReadsAndCallDefs(It.Node, PF.Src, Vars, Reads, CallDefs, RecMethodDef, ParamMode);
            if not It.Opaque then AddReadsBeforeWrite(It.Node, PF.Src, Vars, IntrinsicsHere, Reads);
            ApplyWithRecordEntity(It, PF.Src, Vars, Reads, CallDefs, RecMethodDef); { B-14: `with Rec do` }
            { flag reads of unmanaged locals not yet must-assigned (skip opaque with-bodies) }
            { Left-to-right sequencing inside this item's own and/or chains, so
              `Supports(.., V) and V.Method` and
              `VerQueryValue(.., Pointer(Fixed), ..) and (Fixed <> nil)` are not
              reported as reads before assignment. See CollectAndOrLeftDefs. }
            SeqDefs.Clear;
            if not It.Opaque then CollectAndOrLeftDefs(It.Node, PF.Src, Vars, SeqDefs);
            if WantUba and not It.Opaque then
              for J := 0 to Reads.Count - 1 do
              begin
                RIx := Reads[J];
                if SeqDefs.IndexOf(RIx) >= 0 then Continue;
                V := Vars.Get(RIx);
                { v151 WID-FLOW: an OUT parameter is checked like a local. It
                  is unassigned on entry (TDefiniteAssignment.Boundary), and an
                  unmanaged out parameter holds whatever the caller's variable
                  held, which the routine must not read. A managed one is
                  cleared by the compiler on entry and is skipped below with
                  the managed locals. var / const / value parameters carry the
                  caller's value and are never candidates. }
                if V.Kind not in [vkLocal, vkParamOut] then Continue;
                if IsManagedType(V.TypeText, AStore, AFileId) then Continue;
                if not CurMust[RIx] then
                begin
                  ROW := Integer(It.Node.StartPoint.Row) + 1;
                  { used-before-assignment false-positive shapes 2 and 3 -- see
                    ReadIsCountBoundedElement / ReadsOnlyFieldsAssignedEarlier.
                    Shape 3 is MAY-arm only; shape 2 applies to both. }
                  if ReadIsCountBoundedElement(It.Node, V.Name, PF.Src) then Continue;
                  if ReadIsLoopFilledElement(It.Node, Cfg.RoutineNode, V.Name, PF.Src) then Continue;
                  { 2.9 FLOWPREC29: assigned on some path, but only behind this read: Sum := Sum + X in a loop. The first pass reads
                    nothing, whatever the conditions are. }
                  var FirstPass: Boolean := CurMay[RIx] and ReadProved(Cfg, Vars, B, I, RIx);
                  var Perhaps: Boolean := CurMay[RIx] and not FirstPass;
                  if Perhaps and StoredFirstInTry(It.Node, Cfg.RoutineNode, V.Name, PF.Src, Vars) then Continue;
                  if Perhaps and ReadFollowsElementWrite(It.Node, Cfg.RoutineNode, V.Name, V.TypeText, PF.Src) then Continue;
                  if Perhaps and ReadIsAfterExhaustiveEnumCase(It.Node, Cfg.RoutineNode, V.Name, PF.Src) then Continue;
                  if NamedByHandler(It.Node, V.Name, PF.Src) then Continue;
                  if ReadIsStreamFillArg(It.Node, V.Name, PF.Src) or ReadClosesPaint(It.Node, Cfg.RoutineNode, V.Name, PF.Src) then Continue;
                  if AStore <> nil then
                  begin
                    if MethodModes = nil then MethodModes := TMethodArgModes.Create(AStore, ALibStore, AFileId, PF.Src);
                    if FilledThroughPart(It.Node, Cfg.RoutineNode, RIx, PF.Src, Vars, MethodModes, AStore, AFileId, RecMethodDef) then Continue;
                    if ReadIsTypedMethodWriteArg(It.Node, RIx, PF.Src, Vars, MethodModes, AStore, AFileId, RecMethodDef) then Continue;
                  end;
                  if Perhaps and ReadsOnlyFieldsAssignedEarlier(It.Node, Cfg.RoutineNode, V.Name, PF.Src) then Continue;
                  if StartsAsEmptyArray(V.TypeText, AStore, ALibStore, AFileId) then Continue;
                  COL := Integer(It.Node.StartPoint.Column) + 1;
                  { SAME-PREDICATE SUPPRESSION -- see GuardToken above.

                    Applied ONLY in the `may` (info) arm. A `must` finding says
                    the variable is unassigned on EVERY path, which no guard
                    correlation can excuse, so the warning arm is deliberately
                    left alone: this can downgrade noise, never hide a certain
                    use-before-assignment. }
                  var WitnessFlag  : string  := '';
                  var WitnessProven: Boolean := False;
                  if Perhaps then
                  begin
                    var Guards: TList<string> := TList<string>.Create;
                    try
                      CollectGuardTokens(It.Node, Cfg.RoutineNode, PF.Src, Guards);
                      if (Guards.Count > 0)
                         and AssignedUnderSameGuard(Cfg.RoutineNode, Cfg.RoutineNode,
                               PF.Src, V.Name, Integer(It.Node.StartByte), Guards, ParamMode) then
                        Continue;
                      { 1.52.1 SLZ-RULE2: the witness path also sees conjunct,
                        disjunct and early-exit guards. Added AFTER the same-guard
                        test, which keeps its own (bare-if) token set unchanged. }
                      CollectWitnessGuards(It.Node, Cfg.RoutineNode, PF.Src, V.Name, Guards);
                      if Guards.Count > 0 then
                      begin
                        { WITNESS-FLAG TIERING -- strictly weaker than the
                          suppression above, and it never suppresses. See
                          WitnessFlagForRead for the three counter-examples that
                          rule out turning this into a `Continue`. }
                        WitnessFlag := WitnessFlagForRead(Cfg.RoutineNode, Cfg.RoutineNode,
                             PF.Src, V.Name, Integer(It.Node.StartByte), Guards);
                        { THE LADDER'S TOP ROW. A pairing that can be PROVEN is
                          dropped; one that is merely recognised is not. Clauses 1
                          and 2 are tested here because both are already computed:
                          the var table knows the flag is a routine LOCAL rather
                          than a var/out parameter a caller could have set, and
                          CurMust -- the same lattice that produced this finding --
                          knows whether the flag is itself assigned on every path
                          reaching the read. That second test IS counter-example 1:
                          an uninitialised flag is stack garbage and can read True. }
                        if WitnessFlag <> '' then
                        begin
                          var FIx: Integer := Vars.IndexOf(LowerCase(WitnessFlag));
                          if (FIx >= 0) and (Vars.Get(FIx).Kind = vkLocal) and CurMust[FIx]
                             and WitnessPairingProven(Cfg.RoutineNode, PF.Src, V.Name, WitnessFlag, Vars) then
                            WitnessProven := True;
                        end;
                      end;
                    finally
                      Guards.Free;
                    end;
                  end;
                  { Proven -> the finding is dropped. This is the ONLY suppression
                    the witness-flag path performs, and it is reached only when all
                    five clauses hold; see WitnessPairingProven. }
                  if WitnessProven then Continue;
                  { OWNER RULING 2026-08-26: raise this rule to error. Reading an
                    unassigned local is a defect, not advice, and it sat at info/
                    warning where nobody saw it.

                    BOTH levels move up ONE step; the two are not collapsed. The
                    MAY case is a genuine maybe -- the variable is assigned on
                    some paths and not others, and the checker cannot prove which
                    path runs -- so calling it an error would assert something not
                    known. Definite -> error, may -> warning keeps the certainty
                    distinction the analysis actually computes. }
                  var CaseLine: Integer := 0;
                  if Perhaps and ReadAfterUncoveredCase(It.Node, Cfg.RoutineNode, LowerCase(V.Name), PF.Src, CaseLine) then
                    { 1.68 FP168-MISC ORM3S-12, owner ruling OQ10: the only unassigned path is a case selector that
                      matches none of the arms (no else). Kept, as a hint: a value outside the arms is possible
                      in principle (a cast, a later enum member) but is not what the analysis sees. }
                    Emit(RULE_MAYBE_UBA, 'hint',
                      Format('%s "%s" may be used before it is assigned: only when the case at line %d matches none of its arms (it has no else).',
                             [UbaNoun(V), V.Name, CaseLine]), ROW, COL, RIx)
                  else if Perhaps then
                  begin
                    { A recognised witness-flag pairing says POSSIBLE and names the
                      flag. It is not suppressed, because the pairing cannot be
                      PROVED (WitnessFlagForRead is a recogniser, not a proof --
                      see its header for the three counter-examples). The `must`
                      arm below is untouched: tiering a CERTAIN unassigned read
                      would be demoting knowledge, not uncertainty.

                      OWNER RULING 2026-08-30, and it is what dissolved a real
                      deadlock. The rule's author refused to WIDEN THE SUPPRESSION,
                      because every omitted clause of the pairing argument silently
                      hides a true positive on an error-severity rule. That
                      objection is about SUPPRESSION. The owner authorised a
                      different move: where the pairing cannot be proven, do not
                      suppress and do not call it an error -- say POSSIBLE. Nothing
                      is hidden, so the author's failure direction is never entered.

                      SEVERITY IS 'warning', NOT 'info', AND THAT IS A DELIBERATE
                      RAISE of a behaviour session 41 had tiered to info. It is the
                      owner's literal word, and it also cures a live wart:
                      Index.Manifest.pas reported the SAME variables in the SAME
                      routine at warning (986/987/990) and info (1014/1015). One
                      severity for the whole middle row ends that.

                      The severity no longer distinguishes this case from the plain
                      may-case below -- both are warning -- so THE MESSAGE is now
                      the discriminator, and DLTester DLT.T3s11.WitnessFlagTiering asserts on
                      it rather than on the level. Do not "tidy" the two messages
                      together; naming the flag is what makes the finding checkable
                      in seconds instead of minutes. }
                    if WitnessFlag <> '' then
                      Emit(RULE_MAYBE_UBA, 'warning',
                        Format('POSSIBLE use before assignment: %s "%s" is read under guard "%s", ' +
                               'which looks like a witness flag set where "%s" is assigned. Verify that pairing: ' +
                               'the flag must itself be initialised, never set except beside an assignment to "%s", ' +
                               'and never set from a nested routine.',
                               [LowerCase(UbaNoun(V)), V.Name, WitnessFlag, V.Name, V.Name]), ROW, COL, RIx)
                    else
                      Emit(RULE_MAYBE_UBA, 'warning',
                        Format('%s "%s" may be used before it is assigned.', [UbaNoun(V), V.Name]), ROW, COL, RIx);
                  end
                  else if FirstPass then
                    Emit(RULE_UBA, 'error',
                      Format('%s "%s" is used before it is assigned: on the first pass of the loop nothing has set it.', [UbaNoun(V), V.Name]), ROW, COL, RIx)
                  else if ReadProved(Cfg, Vars, B, I, RIx) then
                    Emit(RULE_UBA, 'error',
                      Format('%s "%s" is used before it is assigned.', [UbaNoun(V), V.Name]), ROW, COL, RIx)
                  else
                    Emit(RULE_MAYBE_UBA, 'warning',
                      Format('%s "%s" may be used before it is assigned: no path assigns it in plain sight, but something before may set it.',
                        [UbaNoun(V), V.Name]), ROW, COL, RIx);
                end;
              end;
            if WantByValue then CheckByValueArgs(It);
            { ---- not-assigned-interface: interface-var dereferences (exprDot /
              `as`) not yet must-assigned at this point. Interfaces are managed
              (IsManagedType skips them above), so this fills that gap on the SAME
              replay state, before it is advanced past this item's own defs. Scans
              the whole item (both the assignment's rhs AND lhs, since a partial
              write `V.Prop := x` still dereferences V's base before the store). }
            if WantIface and not It.Opaque then
            begin
              Derefs.Clear;
              { EXACT, not a window. This call sits INSIDE the per-item replay
                loop, so ticking the shared cursor here would charge phase 3
                with the whole loop body between iterations -- it measured 25.9%
                that way, which would have sent the next optimisation at the
                wrong target. Measured on its own and added, leaving the
                surrounding loop where it belongs, in the enclosing window. }
              var DerefT0: Int64:= TStopwatch.GetTimeStamp;
              CollectInterfaceDerefs(It.Node, PF.Src, Vars, AStore, AFileId, Derefs);
              var DerefDt: Int64:= TStopwatch.GetTimeStamp - DerefT0;
              Inc(GFlowT[3], DerefDt);
              Inc(TickEx  , DerefDt);   { so the enclosing window does not count it again }
              for J := 0 to Derefs.Count - 1 do
              begin
                Dr := Derefs[J];
                V := Vars.Get(Dr.VarIdx);
                if V.Kind <> vkLocal then Continue;
                if not CurMust[Dr.VarIdx] then
                begin
                  if NamedLikeWindowsRecord(V.TypeText) and ((AStore = nil) or (AStore.ResolveTypeCategory(V.TypeText, AFileId) = tcUnknown)) then Continue;
                  if CurMay[Dr.VarIdx] and DerefProvenByWitnessFlag(It.Node, Cfg.RoutineNode, PF.Src, Vars, Dr.VarIdx, CurMust) then Continue;
                  if CurMay[Dr.VarIdx] and SetUnlessFlagged(Dr.Node, Cfg.RoutineNode, PF.Src, V.Name) then Continue;
                  if CurMay[Dr.VarIdx] and DerefDependsOnNilTest(Dr.Node, Cfg.RoutineNode, PF.Src, V.Name, ParamMode) then Continue;
                  var Around: TList<string> := TList<string>.Create;
                  try
                    CollectGuardTokens(Dr.Node, Cfg.RoutineNode, PF.Src, Around);
                    if CurMay[Dr.VarIdx] and (Around.Count > 0)
                       and FilledUnderSameCondition(Cfg.RoutineNode, Cfg.RoutineNode, Dr.Node, PF.Src, V.Name, ParamMode, Around) then Continue;
                  finally
                    Around.Free;
                  end;
                  if CurMay[Dr.VarIdx] then
                    Emit('not-assigned-interface', 'info',
                      Format('Interface variable "%s" may be used before it is assigned (nil dereference).', [V.Name]),
                      Dr.Row, Dr.Col, Dr.VarIdx)
                  else
                    Emit('not-assigned-interface', 'warning',
                      Format('Interface variable "%s" is used before it is assigned (nil dereference).', [V.Name]),
                      Dr.Row, Dr.Col, Dr.VarIdx);
                end;
              end;
            end;
            { advance must/may by this item's defs (reads already handled);
              a call arg / @x is treated as assigned (callee may be a var/out sink) }
            for J := 0 to CallDefs.Count - 1 do begin CurMust[CallDefs[J]] := True;
            CurMay[CallDefs[J]] := True; end;
            if It.Node.NodeType = 'assignment' then
            begin
              Tgt := AssignmentDefIndex(It.Node, PF.Src, Vars, RecMethodDef);
              if Tgt >= 0 then begin CurMust[Tgt] := True;
              CurMay[Tgt] := True; end;
            end
            else if (It.Node.NodeType = 'exprCall')
                    and (NodeText(It.Node.ChildByField('entity'), PF.Src) = 'exit') then
            begin
              Idx := Vars.IndexOf('result');
              if Idx >= 0 then begin CurMust[Idx] := True;
              CurMay[Idx] := True; end;
            end;
          end;
        end;

        { ---- double-free: per-item replay of the freed/dangling must/may
          state within a block. Mirrors the used-before-assignment replay
          above but on the TFreedState lattice: at each free site (raw .Free/
          .DisposeOf OR FreeAndNil), check the IN-state BEFORE advancing --
          if the var may already be dangling here, this free is itself a
          double-free (freeing an already-dangling pointer, whichever kind of
          free it is). Then advance the state per the free's own kind. }
        FreedAna := TFreedState.Create(Vars, PF.Src, FreedMode);
        { Everything since the definite-assignment SOLVE tick is the per-item
          REPLAY, not the solve -- charged separately as of session 47. }
        FlowTick(7, TickAt, TickEx);  // dl:ok magic-literal@b792 -- REVIEWED 2026-11-21 SLZ-S04: literal 7; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
        if WantDoubleFree and TDataFlowSolver<TFreedVal>.Solve(Cfg, FreedAna, FIn, FOut) then
        begin
          for B := 0 to Cfg.BlockCount - 1 do
          begin
            CurFMust := Copy(FIn[B].Must);
            CurFMay := Copy(FIn[B].May);
            { Mirror TFreedState.Transfer's EntryDefs kill. FIn[B] is the JOIN of
              the predecessors, so it still carries the back-edge's dangling
              state; the replay must rebind the foreach iterator before it walks
              the items or `for L in List do L.Free` reports itself. }
            ApplyEntryDefs(Cfg.Blocks[B], Vars, CurFMust, CurFMay, False);
            for I := 0 to Cfg.Blocks[B].Items.Count - 1 do
            begin
              It := Cfg.Blocks[B].Items[I];
              if It.Opaque then Continue; { with-body: conservative, skip }
              FreedV := DetectFreedVarKind(It.Node, PF.Src, Vars, FKind);
              if FreedV >= 0 then
              begin
                { 2.8: Malloc.Free(P) frees its argument, not Malloc }
                if FreesItsArgument(It.Node) then Continue;
                V := Vars.Get(FreedV);
                if CurFMay[FreedV] and not FreedOnlyLastInTry(It.Node, PF.Src, Vars, FreedV) then
                begin
                  ROW := Integer(It.Node.StartPoint.Row) + 1;
                  COL := Integer(It.Node.StartPoint.Column) + 1;
                  if CurFMust[FreedV] then
                    Emit('double-free', 'warning',
                      Format('Object "%s" is freed twice (double free) -- reassign or FreeAndNil after the first Free.', [V.Name]),
                      ROW, COL)
                  else
                    Emit('double-free', 'info',
                      Format('Object "%s" may be freed twice (double free) -- reassign or FreeAndNil after the first Free.', [V.Name]),
                      ROW, COL);
                end;
                case FKind of
                  fkRawFree: begin CurFMust[FreedV] := True;
                  CurFMay[FreedV] := True;  end;
                  fkNiling:  begin CurFMust[FreedV] := False;
                  CurFMay[FreedV] := False; end;
                end;
                Continue;
              end;
              { 2.5 FPFIX25-3: a var / out argument re-points the local (mirror TFreedState.Transfer) }
              ApplyCallArgRebinds(It.Node, PF.Src, Vars, FreedMode, CurFMust, CurFMay);
              if It.Node.NodeType = 'assignment' then
              begin
                Tgt := AssignmentTargetIndex(It.Node, PF.Src, Vars);
                if Tgt >= 0 then begin CurFMust[Tgt] := False;
                CurFMay[Tgt] := False; end;
              end;
            end;
          end;
        end;

        { C14. What the CALLER sees on return: the meet over the predecessors of
          Exit that actually RETURN. A block marked NoReturn (raise / re-raise /
          Halt / Abort) keeps its Exit edge for the leak and liveness analyses,
          but nothing comes back from it, so it must not make a guard clause
          (`if A > 99 then raise ...;`) look like a path that returns an
          unassigned Result. Plain `Exit;` is NOT NoReturn and still counts.
          When every predecessor is NoReturn the routine never returns and the
          meet stays Bottom (Must = all assigned), which is the right answer. }
        ExitVal := Ana.Bottom;
        if NeedAssigned then
        for var PIx in Cfg.Blocks[Cfg.ExitIdx].Pred do
          if not Cfg.Blocks[PIx].NoReturn then
            ExitVal := Ana.Join(ExitVal, AOut[PIx]);

        { ---- function-result-not-set ---- }
        Idx := Vars.IndexOf('result');
        if WantResult and (Idx >= 0) then
        begin
          V := Vars.Get(Idx);
          { `with Result do` fills the fields of a record result: ApplyWithRecordEntity, at its place in the flow }
          { 2.12: a local variable a procedure names Result is no result, and a case that names every value of its enum has no way past it }
          if (V.Kind = vkResult) and (not ExitVal.Must[Idx]) and (not IsManagedType(V.TypeText, AStore, AFileId))
             and not (ExitVal.May[Idx] and EnumCaseSettlesStmt(AProc.ChildByField('body'), AProc, V.Name, PF.Src)) then
          begin
            ROW := Integer(AProc.ChildByField('header').StartPoint.Row) + 1;
            COL := Integer(AProc.ChildByField('header').StartPoint.Column) + 1;
            if ExitVal.May[Idx] then
              Emit('function-result-not-set', 'info',
                'Function Result is not assigned on every path.', ROW, COL)
            else
              Emit('function-result-not-set', 'warning',
                'Function Result is never assigned.', ROW, COL);
          end;
        end;

        { ---- out-param-not-set ---- }
        { The Try-pattern opts out: see IsTryStyleFunction. Requiring a Result
          here is what makes it "function", so a Try-named PROCEDURE is still
          checked -- it has no True/False contract to justify the omission. }
        var TryFn: Boolean := (Vars.IndexOf('result') >= 0) and IsTryStyleFunction(AProc, PF.Src);
        if WantOutParam then
        for I := 0 to Vars.Count - 1 do
        begin
          V := Vars.Get(I);
          { 2.5 FPFIX26-A: a MANAGED out parameter (string, interface, dynamic array, variant) is cleared by
            the caller before the call, so an unset one holds '' / nil, never garbage -- the same exemption
            function-result-not-set makes for a managed Result. }
          if (V.Kind = vkParamOut) and (not ExitVal.Must[I]) and (not TryFn)
             and not IsManagedType(V.TypeText, AStore, AFileId)
             and not StartsAsEmptyArray(V.TypeText, AStore, ALibStore, AFileId) then
          begin
            { 2.8 PREC28-B: an untyped out parameter is a buffer; how much of it is filled is told by a count or a status.
              2.9 GUARDS28: only a routine that can tell its caller: by a result, another var / out parameter, a pointer or the
              size the caller gave }
            if ExitVal.May[I] and (Trim(V.TypeText) = '') and TellsCaller(Vars, I, Cfg.RoutineNode, PF.Src) then Continue;
            { May arm only: a parameter NO path assigns stays reported, whatever the function returns. }
            if ExitVal.May[I] and UnsetOnlyWhenFalse(Cfg, PF.Src, Vars, I, RecMethodDef, ParamMode) then Continue;
            if ExitVal.May[I] then
              Emit('out-param-not-set', 'info',
                Format('Out parameter "%s" is not assigned on every path.', [V.Name]),
                V.DeclLine, V.DeclCol)
            else
              Emit('out-param-not-set', 'warning',
                Format('Out parameter "%s" is not assigned.', [V.Name]),
                V.DeclLine, V.DeclCol);
          end;
        end;

        { ============ liveness checks: overwrite-before-read + write-only-local ============ }
        LiveAna := TLiveness.Create(Vars, PF.Src);
        FlowTick(4, TickAt, TickEx);  // dl:ok magic-literal@8b41 -- REVIEWED 2026-11-21 SLZ-S04: literal 4; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
        if NeedLive and TDataFlowSolver<TArray<Boolean>>.Solve(Cfg, LiveAna, LIn, LOut) then
        begin
          SetLength(ReadAny, Vars.Count);
          SetLength(AsgnAny, Vars.Count);
          for I := 0 to Vars.Count - 1 do begin ReadAny[I] := False;
          AsgnAny[I] := False; end;
          { precompute read-anywhere / assigned-anywhere over all blocks }
          for B := 0 to Cfg.BlockCount - 1 do
            for I := 0 to Cfg.Blocks[B].Items.Count - 1 do
            begin
              It := Cfg.Blocks[B].Items[I];
              Reads.Clear;
              CallDefs.Clear;
              if It.Node.NodeType = 'assignment' then
              begin
                CollectReadsAndCallDefs(It.Node.ChildByField('rhs'), PF.Src, Vars, Reads, CallDefs);
                Tgt := AssignmentTargetIndex(It.Node, PF.Src, Vars);
                if Tgt >= 0 then AsgnAny[Tgt] := True
                else
                begin
                  { partial write (a[i]:= / x.f:=): assigns AND reads the base }
                  Idx := AssignmentBaseIndex(It.Node, PF.Src, Vars);
                  if Idx >= 0 then begin AsgnAny[Idx] := True;
                  ReadAny[Idx] := True; end;
                  CollectReadsAndCallDefs(It.Node.ChildByField('lhs'), PF.Src, Vars, Reads, CallDefs);
                end;
              end
              else
                CollectReadsAndCallDefs(It.Node, PF.Src, Vars, Reads, CallDefs);
              for J := 0 to Reads.Count - 1 do ReadAny[Reads[J]] := True;
              for J := 0 to CallDefs.Count - 1 do ReadAny[CallDefs[J]] := True; { call arg = use }
            end;

          { overwrite-before-read: a whole-var store to a local not live afterwards,
            where the local IS read somewhere (else it is write-only, reported below).
            dead-store-before-out-arg leaves out what this pass reports, so it needs the pass too. }
          if WantOverwrite or WantOutArgs then
          for B := 0 to Cfg.BlockCount - 1 do
          begin
            Live := Copy(LOut[B]);
            for I := Cfg.Blocks[B].Items.Count - 1 downto 0 do
            begin
              It := Cfg.Blocks[B].Items[I];
              if It.Opaque then
              begin
                for J := 0 to Vars.Count - 1 do
                  if Vars.Get(J).Kind in [vkLocal, vkParamValue] then Live[J] := True;
                Continue;
              end;
              if It.Node.NodeType = 'assignment' then
              begin
                Tgt := AssignmentTargetIndex(It.Node, PF.Src, Vars); { whole-var only }
                { v151 WID-FLOW: a by-value parameter is the routine's own copy;
                  a store to it that no later code reads is as dead as a
                  local's. var / out / const parameters are never candidates. }
                if (Tgt >= 0) and (Vars.Get(Tgt).Kind in [vkLocal, vkParamValue])  // dl:ok boolean-expression-complexity@d5cd -- REVIEWED 2026-11-14: pre-existing condition; each conjunct is one documented suppression
                   and ReadAny[Tgt] and (not Live[Tgt])
                   { A CAPTURED local is read where liveness cannot look. The CFG
                     deliberately does not descend into a nested routine (see
                     DRagLint.Analysis.Cfg), and a nested routine closes over the
                     enclosing locals -- so a store consumed only in there looks
                     dead and is not. Captured records exactly that reference,
                     and write-only-local below already honours it for the same
                     reason; this check simply never asked.

                     It matters because the false positive fires precisely when
                     someone does what method-too-long and cyclomatic-complexity
                     ASK for: in Delphi the cheapest correct extraction is a
                     nested routine, since it closes over the locals and so needs
                     no parameters and cannot trip too-many-parameters. }
                   and (not Vars.Get(Tgt).Captured)
                   { Two shapes liveness calls dead that are not: a nil-init
                     guarding an exception path (deleting it CRASHES), and
                     `X := nil` on an interface local (that store IS the release,
                     and the destructor it runs is routinely the point of the
                     line). See StoreHasEffectLivenessCannotSee. }
                   and (not StoreHasEffectLivenessCannotSee(It.Node, Vars.Get(Tgt).Name,
                              Vars.Get(Tgt).TypeText, PF.Src, AStore, AFileId))
                   { 2.8 PREC28-B: Bits := nil on a dynamic array gives its memory back }
                   and not ((It.Node.ChildByField('rhs').NodeType = 'kNil')
                            and StartsAsEmptyArray(Vars.Get(Tgt).TypeText, AStore, ALibStore, AFileId))
                   and not ReleasesManagedValue(It.Node, Vars.Get(Tgt).Name, Vars.Get(Tgt).TypeText, PF.Src, AStore, ALibStore, AFileId) then
                begin
                  ROW := Integer(It.Node.StartPoint.Row) + 1;
                  COL := Integer(It.Node.StartPoint.Column) + 1;
                  { OWNER RULING 2026-08-26: warning, not info. This is the same
                    fact a compiler reports as "value assigned ... never used"
                    (H2077), and compilers do not whisper it. }
                  { 1.71: "overwritten" only when every way to the end stores again (the overwrite post-dominates),
                    "never read afterwards" when none does. On some ways only = a default written first and replaced
                    where the value is needed: silent. }
                  var Fate: TDeadStoreFate:= DeadStoreFate(Cfg, PF.Src, Vars, B, I, Tgt);
                  if (Fate <> dsfStoredOnSomeWays)
                     and ((Fate = dsfStoredOnAllWays) or not ForgetsWhatWasFreed(It.Node, Vars.Get(Tgt).Name, PF.Src))
                     and not ReadInInactiveCode(It.Node, Cfg.RoutineNode, Vars.Get(Tgt).Name, AFile, PF.Src) then
                    Emit('overwrite-before-read', 'warning',
                      Format('Assignment to %s"%s" is %s (dead store).',
                        [if Vars.Get(Tgt).Kind = vkParamValue then 'value parameter ' else '',
                         Vars.Get(Tgt).Name,
                         if Fate = dsfStoredOnAllWays then 'overwritten before it is read' else 'never read afterwards']), ROW, COL);
                  ObrReported := ObrReported + [Integer(It.Node.StartByte)];
                end;
                { backward transfer for this item (mirror TLiveness.Transfer) }
                Reads.Clear;
                CallDefs.Clear;
                if Tgt >= 0 then Live[Tgt] := False;
                CollectReadsAndCallDefs(It.Node.ChildByField('rhs'), PF.Src, Vars, Reads, CallDefs);
                for J := 0 to Reads.Count - 1 do Live[Reads[J]] := True;
                for J := 0 to CallDefs.Count - 1 do Live[CallDefs[J]] := True; { rhs call args are uses }
                if Tgt < 0 then
                begin
                  Reads.Clear;
                  CallDefs.Clear;
                  CollectReadsAndCallDefs(It.Node.ChildByField('lhs'), PF.Src, Vars, Reads, CallDefs);
                  for J := 0 to Reads.Count - 1 do Live[Reads[J]] := True;
                  for J := 0 to CallDefs.Count - 1 do Live[CallDefs[J]] := True;
                end;
              end
              else
              begin
                Reads.Clear;
                CallDefs.Clear;
                CollectReadsAndCallDefs(It.Node, PF.Src, Vars, Reads, CallDefs);
                for J := 0 to Reads.Count - 1 do Live[Reads[J]] := True;
                for J := 0 to CallDefs.Count - 1 do Live[CallDefs[J]] := True;
              end;
            end;
          end;

          { write-only-local: a local assigned at least once but read nowhere }
          if WantWriteOnly then
          for I := 0 to Vars.Count - 1 do
          begin
            V := Vars.Get(I);
            { captured locals are read inside a nested routine/lambda -> not write-only }
            { 2.8 PREC28-B: an interface local that only takes over an object that exists already (`Keep := Conn;`) is
              written for its reference: it keeps the object alive and frees it at the end of the routine. }
            if (V.Kind = vkLocal) and AsgnAny[I] and (not ReadAny[I]) and (not V.Captured)  // dl:ok boolean-expression-complexity@12c2 -- REVIEWED 2026-12-25 INT28: one shape test; its terms are the cases the comment above names
               and not (IsInterfaceType(V.TypeText, AStore, AFileId) and HoldsReferenceOnly(Cfg.RoutineNode, PF.Src, V.Name))
               and not UsedInInactiveCode(Cfg.RoutineNode, V.Name, AFile) then
              Emit('write-only-local', 'info',
                Format('Local "%s" is assigned but never read.', [V.Name]),
                V.DeclLine, V.DeclCol)
            { v151 WID-FLOW: a by-value parameter that is stored to and never
              read -- neither the caller's value nor the stored one is used. }
            else if (V.Kind = vkParamValue) and AsgnAny[I] and (not ReadAny[I]) and (not V.Captured) then
              Emit('write-only-local', 'info',
                Format('Value parameter "%s" is assigned but never read.', [V.Name]),
                V.DeclLine, V.DeclCol);
          end;

          if WantOutArgs then CheckOutArgLiveness(LiveAna);

          { ============ split-variable (refactoring, OFF): a local reused for two
            UNRELATED purposes -- it has >=2 DISJOINT def-use lifetimes. Distinct
            from overwrite-before-read (a dead store whose value is NEVER read):
            split-variable requires the EARLIER lifetime to be def+read (its value
            IS consumed) AND the later whole-var def to start a SECOND live range
            whose value is also read. Two genuinely-used ranges share one local.

            Restricted to LINEAR routines (no branch/merge) to keep it low-FP and
            sound without a per-path forward lattice: a branch could make the two
            "lifetimes" mutually exclusive alternatives (one variable, one purpose
            per path) rather than a real sequential reuse. On any branching routine
            we bail (emit nothing) -- conservative, never a false positive. }
          if WantSplit and (Cfg.BlockCount > 0) then
          begin
            var Linear := True;
            for B := 0 to Cfg.BlockCount - 1 do
              if (Cfg.Blocks[B].Succ.Count > 1) or (Cfg.Blocks[B].Pred.Count > 1) then
              begin Linear := False;
              Break; end;
            if Linear then
            begin
              { flatten items in execution order by following the single-succ chain
                from Entry; guard against cycles (a self-loop would not be linear
                anyway, but stay safe). }
              var Flat := TList<TCfgItem>.Create;
              var ChainSeen := TList<Integer>.Create;
              try
                var Cur := Cfg.EntryIdx;
                while (Cur >= 0) and (ChainSeen.IndexOf(Cur) < 0) do
                begin
                  ChainSeen.Add(Cur);
                  for I := 0 to Cfg.Blocks[Cur].Items.Count - 1 do
                    Flat.Add(Cfg.Blocks[Cur].Items[I]);
                  Cur := if Cfg.Blocks[Cur].Succ.Count = 1 then Cfg.Blocks[Cur].Succ[0] else -1;
                end;

                { LiveAfter[k][v] = local v is read on the linear tail AFTER item k
                  before being wholly redefined. Single backward sweep. }
                var LiveNow: TArray<Boolean>; SetLength(LiveNow, Vars.Count);
                for J := 0 to Vars.Count - 1 do LiveNow[J] := False;
                var LiveAfter := TList<TArray<Boolean>>.Create;
                try
                  for J := 0 to Flat.Count - 1 do LiveAfter.Add(nil);
                  for I := Flat.Count - 1 downto 0 do
                  begin
                    LiveAfter[I] := Copy(LiveNow);
                    It := Flat[I];
                    if It.Opaque then
                    begin
                      for J := 0 to Vars.Count - 1 do
                        if Vars.Get(J).Kind = vkLocal then LiveNow[J] := True;
                      Continue;
                    end;
                    Reads.Clear;
                    CallDefs.Clear;
                    if It.Node.NodeType = 'assignment' then
                    begin
                      Tgt := AssignmentTargetIndex(It.Node, PF.Src, Vars); { whole-var only }
                      if Tgt >= 0 then LiveNow[Tgt] := False; { killed by this store }
                      CollectReadsAndCallDefs(It.Node.ChildByField('rhs'), PF.Src, Vars, Reads, CallDefs);
                      if Tgt < 0 then { partial write reads its base }
                        CollectReadsAndCallDefs(It.Node.ChildByField('lhs'), PF.Src, Vars, Reads, CallDefs);
                    end
                    else
                      CollectReadsAndCallDefs(It.Node, PF.Src, Vars, Reads, CallDefs);
                    for J := 0 to Reads.Count - 1 do LiveNow[Reads[J]] := True;
                    for J := 0 to CallDefs.Count - 1 do LiveNow[CallDefs[J]] := True;
                  end;

                  { forward sweep: ReadSinceDef[v] = v has been read since its most
                    recent whole-var def. A whole-var store to a local that has been
                    read since its last def AND whose new value is live afterwards
                    starts a second used lifetime -> split-variable. }
                  { 2.5 FPFIX26-A: OneCallShape[v] = EVERY whole-var store to v in the routine is a call to the SAME
                    callee (R := RunCompare(Req); Check(R); R := RunCompare(Req2), Sw := TStopwatch.StartNew per
                    timed phase). Such a local has one role -- "the result of the latest step" -- so two variables
                    would add a name and no meaning (PLAN-240-FP section 10, split-variable 5/20). Fail-closed: any
                    store whose rhs is not a call, or names another callee, keeps the rule on for that local. }
                  var ShapeOf: TArray<string>; SetLength(ShapeOf, Vars.Count);
                  var OneCallShape: TArray<Boolean>; SetLength(OneCallShape, Vars.Count);
                  for J := 0 to Vars.Count - 1 do begin ShapeOf[J] := '';
                  OneCallShape[J] := True; end;
                  for I := 0 to Flat.Count - 1 do
                  begin
                    It := Flat[I];
                    Tgt := if It.Opaque or (It.Node.NodeType <> 'assignment') then -1
                           else AssignmentTargetIndex(It.Node, PF.Src, Vars);
                    if Tgt < 0 then Continue;
                    var ShapeRhs: TTSNode := It.Node.ChildByField('rhs');
                    var Shape: string := '';
                    if (not ShapeRhs.IsNull) and (ShapeRhs.NodeType = 'exprCall') then
                      Shape := NodeStr(ShapeRhs.ChildByField('entity'), PF.Src)
                    else if (not ShapeRhs.IsNull) and (ShapeRhs.NodeType = 'exprDot') then
                      Shape := NodeStr(ShapeRhs, PF.Src);
                    Shape := LowerCase(StringReplace(Trim(Shape), ' ', '', [rfReplaceAll]));
                    if Shape = '' then OneCallShape[Tgt] := False
                    else if ShapeOf[Tgt] = '' then ShapeOf[Tgt] := Shape
                    else if ShapeOf[Tgt] <> Shape then OneCallShape[Tgt] := False;
                  end;
                  var ReadSinceDef: TArray<Boolean>; SetLength(ReadSinceDef, Vars.Count);
                  for J := 0 to Vars.Count - 1 do ReadSinceDef[J] := False;
                  for I := 0 to Flat.Count - 1 do
                  begin
                    It := Flat[I];
                    if It.Opaque then Continue;
                    Reads.Clear;
                    CallDefs.Clear;
                    if It.Node.NodeType = 'assignment' then
                    begin
                      Tgt := AssignmentTargetIndex(It.Node, PF.Src, Vars);
                      { reads on the rhs happen BEFORE the store: mark them first }
                      CollectReadsAndCallDefs(It.Node.ChildByField('rhs'), PF.Src, Vars, Reads, CallDefs);
                      if Tgt < 0 then
                        CollectReadsAndCallDefs(It.Node.ChildByField('lhs'), PF.Src, Vars, Reads, CallDefs);
                      for J := 0 to Reads.Count - 1 do ReadSinceDef[Reads[J]] := True;
                      for J := 0 to CallDefs.Count - 1 do ReadSinceDef[CallDefs[J]] := True;
                      if (Tgt >= 0) and (Vars.Get(Tgt).Kind = vkLocal) then
                      begin
                        { this store overwrites Tgt; if a prior used lifetime exists
                          and the new value will be read, the local serves two roles }
                        { an rhs that reads Tgt (S := S.Replace(..)) continues the SAME lifetime }
                        if ReadSinceDef[Tgt] and LiveAfter[I][Tgt] and (Reads.IndexOf(Tgt) < 0) and not OneCallShape[Tgt] then
                        begin
                          ROW := Integer(It.Node.StartPoint.Row) + 1;
                          COL := Integer(It.Node.StartPoint.Column) + 1;
                          Emit('split-variable', 'info',
                            Format('Local "%s" is reused for two unrelated purposes (disjoint lifetimes); split it into two variables.',
                              [Vars.Get(Tgt).Name]), ROW, COL);
                        end;
                        ReadSinceDef[Tgt] := False; { new lifetime begins }
                      end;
                    end
                    else
                    begin
                      CollectReadsAndCallDefs(It.Node, PF.Src, Vars, Reads, CallDefs);
                      for J := 0 to Reads.Count - 1 do ReadSinceDef[Reads[J]] := True;
                      for J := 0 to CallDefs.Count - 1 do ReadSinceDef[CallDefs[J]] := True;
                    end;
                  end;
                finally
                  LiveAfter.Free;
                end;
              finally
                Flat.Free;
                ChainSeen.Free;
              end;
            end;
          end;
        end;

        { ============ loop-var-after-loop: a `for` control var read after the loop ============ }
        if WantLoopVar then
        for I := 0 to Cfg.ForVars.Count - 1 do
        begin
          Idx := Vars.IndexOf(Cfg.ForVars[I].VarName);
          if Idx < 0 then Continue;
          { BFS over post-loop blocks; flag the first read of the loop var before
            it is reassigned (a whole-var def). Visited set guards cycles. }
          var Q := TQueue<Integer>.Create;
          var Seen := TList<Integer>.Create;
          try
            Q.Enqueue(Cfg.ForVars[I].FollowIdx);
            while Q.Count > 0 do
            begin
              B := Q.Dequeue;
              if Seen.IndexOf(B) >= 0 then Continue;
              Seen.Add(B);
              { A later `for <var> in ..` re-binds the var on entry to its body
                (EntryDefs): reads inside that body are fresh, not stale (N-15). }
              var StopPath := TArray.IndexOf<string>(Cfg.Blocks[B].EntryDefs, Cfg.ForVars[I].VarName) >= 0;
              if not StopPath then
                for J := 0 to Cfg.Blocks[B].Items.Count - 1 do
                begin
                  It := Cfg.Blocks[B].Items[J];
                  { FPFIX26-A: an opaque item (a `with` body) is never read for a stale counter, so a whole-var
                    assignment there must still end the path: `with Q do begin i := 0; while .. inc(i) end;
                    N := i` (AttrInsp, VARINSP) re-binds the counter. }
                  if It.Opaque then
                  begin
                    if (It.Node.NodeType = 'assignment') and (AssignmentTargetIndex(It.Node, PF.Src, Vars) = Idx) then
                      begin
                        StopPath := True;
                        Break;
                      end;
                    Continue;
                  end;
                  Reads.Clear;
                  CallDefs.Clear;
                  { 2.7 CLAIMS27-A: ParamMode knows a by-value / const parameter, so Show(I) after the loop is a read
                    too; a callee it cannot resolve stays a possible assignment (the CallDefs test below). }
                  if It.Node.NodeType = 'assignment' then
                    CollectReadsAndCallDefs(It.Node.ChildByField('rhs'), PF.Src, Vars, Reads, CallDefs, nil, ParamMode)
                  else
                    CollectReadsAndCallDefs(It.Node, PF.Src, Vars, Reads, CallDefs, nil, ParamMode);
                  if (Reads.IndexOf(Idx) >= 0) and MentionsOutsideOwner(It.Node, PF.Src, Cfg.ForVars[I].VarName)
                    and not FoundFlagAsked(Cfg.ForVars[I].Loop, It.Node, PF.Src) then { a genuine value read of the stale counter }
                  begin
                    ROW := Integer(It.Node.StartPoint.Row) + 1;
                    COL := Integer(It.Node.StartPoint.Column) + 1;
                    Emit('loop-var-after-loop', 'warning',
                      Format('Loop variable "%s" is read after the loop; its value is undefined there.',
                        [Cfg.ForVars[I].VarName]), ROW, COL);
                    StopPath := True;
                    Break;
                  end;
                  { passed to a call: may be an out/var param that REASSIGNS it
                    (e.g. TryGetValue(.., counter)); FP-safe -> treat as reassigned }
                  if CallDefs.IndexOf(Idx) >= 0 then
                  begin
                    StopPath := True;
                    Break;
                  end;
                  if (It.Node.NodeType = 'assignment')
                     and (AssignmentTargetIndex(It.Node, PF.Src, Vars) = Idx) then
                  begin { reassigned -> safe on this path }
                    StopPath := True;
                    Break;
                  end;
                end;
              if not StopPath then
                for RIx := 0 to Cfg.Blocks[B].Succ.Count - 1 do
                  Q.Enqueue(Cfg.Blocks[B].Succ[RIx]);
            end;
          finally Q.Free;
          Seen.Free; end;
        end;

        { ============ object-leak (store-free, conservative) ============ }
        var ReleaseKeeps: TMemberKeepsObject := nil;
        if (AStore <> nil) and TRegEx.IsMatch(NodeStr(AProc, PF.Src), '\.\s*Release\b', [roIgnoreCase]) then
        begin
          var Judge: TObjectCare := ObjectCare;
          ReleaseKeeps :=
            function(const ATypeName, AMember: string): Boolean
            begin
              Result := (ATypeName <> '') and Judge.MemberKeeps(ATypeName, AMember, muCall);
            end;
        end;
        EscAna := TEscape.Create(Vars, PF.Src, OwnsOracle, ReleaseKeeps);
        FlowTick(5, TickAt, TickEx);  // dl:ok magic-literal@2673 -- REVIEWED 2026-11-21 SLZ-S04: literal 5; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
        if WantLeak and TDataFlowSolver<TArray<Boolean>>.Solve(Cfg, EscAna, EIn2, EOut2) then
        begin
          FlowTick(8, TickAt, TickEx); { the escape SOLVE; phase 6 keeps the rest }  // dl:ok magic-literal@71c4 -- REVIEWED 2026-11-21 SLZ-S04: literal 8,6; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
          SetLength(CreateRow, Vars.Count);
          SetLength(CreateCol, Vars.Count);
          SetLength(CreateType, Vars.Count);
          for I := 0 to Vars.Count - 1 do begin CreateRow[I] := 0;
          CreateCol[I] := 0;
          CreateType[I] := ''; end;
          { record each local's constructor-assignment site }
          for B := 0 to Cfg.BlockCount - 1 do
            for J := 0 to Cfg.Blocks[B].Items.Count - 1 do
            begin
              It := Cfg.Blocks[B].Items[J];
              if It.Node.NodeType <> 'assignment' then Continue;
              Tgt := AssignmentTargetIndex(It.Node, PF.Src, Vars);
              if (Tgt >= 0) and (Vars.Get(Tgt).Kind = vkLocal)
                 and ExprIsConstructor(It.Node.ChildByField('rhs'), PF.Src)
                 { a TComponent descendant constructed with a non-nil AOwner
                   transfers ownership to that owner (freed on its teardown) --
                   do NOT record it as a leak candidate. }
                 and not ConstructorTransfersOwnership(It.Node.ChildByField('rhs'), PF.Src, AStore, AFileId, ALibStore, Vars.Get(Tgt).TypeText)
                 { SELF-LINKING CONSTRUCTION IS NOT A LEAK CANDIDATE.
                   `Cur := TGroup.Create(kind, i, k, Cur)` passes the variable
                   being assigned as an ARGUMENT to its own constructor: the new
                   node takes the old one as its parent, links itself into the
                   structure, and is reachable from the root the routine returns
                   -- so it is freed with that structure. This is the surviving
                   cause in INBOX-object-leak-is-systematically-false, described
                   there as "a tree cursor whose nodes escape via the returned
                   root".

                   The guard is needed HERE as well as in TEscape.Transfer: the
                   lattice computes block state, but THIS replay is what records
                   the reportable site, so fixing only the lattice changed
                   nothing observable. Narrow on purpose -- it fires only when
                   the assignment target itself is among the arguments, so
                   `A := T.Create(B)` is untouched. }
                 and not SelfLinkedConstruction(It.Node, PF.Src, Vars, Tgt) then
              begin
                CreateRow[Tgt] := Integer(It.Node.StartPoint.Row) + 1;
                CreateCol[Tgt] := Integer(It.Node.StartPoint.Column) + 1;
                CreateType[Tgt] := ConstructedTypeText(It.Node.ChildByField('rhs'), PF.Src);
              end;
            end;
          { a created local still may-open at the routine exit -> possible leak }
          { v(2026-08-10): NARROWED BY DECLARED TYPE. Sampled 12 of this rule's
            106 findings on drag-lint's own source: ZERO were leaks. The two
            dominant shapes are not "missed frees", they are constructs where a
            leak is IMPOSSIBLE, so no amount of flow analysis could ever clear
            them and the finding was unfalsifiable:

              * A VALUE TYPE. `Rx := TRegEx.Create(...)` is a RECORD
                constructor -- nothing is heap-allocated and there is no Free to
                call. Four of the twelve were TRegEx alone.
              * AN INTERFACE. `Store: ISymbolStore := TSQLiteStore.Create(...)`
                is reference-counted by the runtime; freeing it manually would
                be the bug. Three of the twelve.

            Both are decided from the DECLARED TYPE, which the routine var table
            already carries -- no new analysis, and no chance of hiding a real
            leak, because neither shape can leak by construction. }
          { C14. A block ending in the RTL Halt reaches Exit only because the
            process ends there; nothing a Free could fix is lost on that path,
            so it stays out of the meet. A raise path stays IN: the exception
            unwinds into the caller and the object is gone. }
          var LeakAtExit := EIn2[Cfg.ExitIdx];
          for var PIx in Cfg.Blocks[Cfg.ExitIdx].Pred do
            if Cfg.Blocks[PIx].EndsProcess then
            begin
              LeakAtExit := EscAna.Bottom;
              for var QIx in Cfg.Blocks[Cfg.ExitIdx].Pred do
                if not Cfg.Blocks[QIx].EndsProcess then
                  LeakAtExit := EscAna.Join(LeakAtExit, EOut2[QIx]);
              Break;
            end;
          for I := 0 to Vars.Count - 1 do
            if (Vars.Get(I).Kind = vkLocal) and (CreateRow[I] > 0) and LeakAtExit[I]  // dl:ok boolean-expression-complexity@cdbe -- REVIEWED 2026-11-21 SLZ-S04: 5 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
               { An inline `var X := T.Create(..)` has NO declared type, so the
                 value/interface narrowing below had nothing to read and every
                 such local was a leak candidate regardless of its kind. Fall
                 back to the type the constructor names. (Latent until inline
                 vars started registering as assignment targets at all -- see
                 AssignmentTargetIndex's varAssignDef fix.) }
               { 2.5 FPFIX26-A: that fallback holds only when the constructor IS the inline declaration.
                 `var T := pCtx.Transport; if T = nil then T := TAiHttpTransport.Create` (Describe.pas)
                 takes its type from the first initialiser (here an interface), which this table does
                 not know -- type unknown, so no finding. }
               and ((Trim(Vars.Get(I).TypeText) <> '') or (CreateRow[I] = Vars.Get(I).DeclLine))
               and not TypeIsRefCountedOrValue(
                     if Trim(Vars.Get(I).TypeText) <> '' then Vars.Get(I).TypeText else CreateType[I],
                     AStore, AFileId, ALibStore)
               { v162 FP-ORM3C: a thread whose constructor chain sets FreeOnTerminate frees itself }
               and not ConstructedThreadFreesItself(CreateType[I], TEncoding.UTF8.GetString(PF.Src), AStore, AFileId)
               { the variable is handed to a `finally` -- see FreedInFinallyBlock:
                 what remains open at the exit is the try..except modelling edge,
                 not a missed Free. }
               and not FreedInFinallyBlock(AProc, Vars.Get(I).Name, PF.Src, OwnsOracle)
               { handed to a documented owning JSON adder -- see HandedToJsonOwner }
               and not HandedToJsonOwner(AProc, Vars, Vars.Get(I).Name, PF.Src)
               and not HandedOverWhenAssigned(AProc, Vars.Get(I).Name, PF.Src, CreateRow[I], OwnsOracle)
               and not FreedByOwnExceptArm(AProc, Vars.Get(I).Name, PF.Src, CreateRow[I], OwnsOracle)
               { its only open path is the exception before a hand-over that always disposes of it }
               and not OpenOnlyBeforeTransferringTry(Cfg, Vars, I, EscAna, NamedProcsOf(PF.Tree.RootNode, PF.Src), PF.Src)
               and not StoredByEveryPass(AProc, Vars.Get(I).Name, PF.Src, CreateRow[I])
               { `P := TBlock.Create(..)` where TBlock is a record: a class function that hands out memory, no object }
               and not IsRecordType(CreateType[I], AStore, AFileId)
               and not ConstructorRegistersSelf(CreateType[I], AStore, AFileId)
               and not ConstructorRegistersSelf(CreateType[I], ALibStore) then
              EmitLeak(Cfg, Vars, I, AProc, CreateRow[I], CreateCol[I]);
        end;

        if NeedMembers then CheckStraightLineMembers(Cfg, Vars);

      finally
        Reads.Free;
        CallDefs.Free;
        SeqDefs.Free;
        Derefs.Free;
        Scans.Free;
      end;
    finally
      { The escape window closes here, and with it the routine. NOTE these are
        WINDOWS, not isolated calls -- each phase is charged everything between
        its predecessor's tick and its own, exactly as the CLI's own ScanMark
        does for the per-file slots. A window therefore includes the emit/replay
        code that follows its solve, which is the honest attribution: that work
        only exists because the solve produced something. }
      FlowTick(6, TickAt, TickEx);  // dl:ok magic-literal@9f34 -- REVIEWED 2026-11-21 SLZ-S04: literal 6; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
      Cfg.Free;
      Vars.Free;
    end;
  end;

begin
  Result := nil;
  PF := TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Findings := TList<TLintFinding>.Create;
  Causes := TList<string>.Create;
  { C1b: this now clears ONLY the store-free managed-type fallback. With a store
    every oracle memo belongs to the store and deliberately OUTLIVES this Check
    -- that is the whole change. What made C1a's per-file clear necessary (a
    stale entry from another file or store being a wrong answer, not a slow one)
    is answered instead by putting the memo where the file ids come from and
    invalidating it on the store's own ResolveAncestry path. }
  ClearOracleMemos;
  { Interprocedural object-leak: with a store, the escape analysis asks this oracle
    whether a callee OWNS its argument. True (owns/unknown) keeps the conservative
    escape; False (clearly non-owning unit proc) lets a real leak surface. }
  if AStore <> nil then
    OwnsOracle :=
      function(const ACalleeName: string; AArgIdx: Integer): Boolean
      var
        Key, CPath, PName: string; Ambig, Have: Boolean; Syms: TArray<TSymbol>;
        RSym: TSymbol; FId: Int64; CPF: TParsedFile; DP: TTSNode;  // dl:ok local-field-prefix@6e41 -- SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        T0: Int64; Miss, Cached, Verifying: Boolean;
        Owns: TDictionary<string, Boolean>;
        NamedProcs: TArray<TNamedProc>;
      begin
        T0 := TStopwatch.GetTimeStamp;
        Miss := False;
        Verifying := False;
        Cached := False;
        try
        Result := True; { conservative default: owns/unknown -> escape }
        { C1b: the STORE's memo, so a callee resolved once is resolved for every
          file that calls it. NO file id in the key, and that is deliberate:
          the answer is read off the declaring source of the routine the name
          means; Sight (2.9) names it when this file does not see all of them. Case-SENSITIVE on the callee, unchanged: D4
          keeps normalising as a separate, A/B-gated change. }
        Owns := AStore.FlowOracles.Owns;
        var Sight: string;
        Syms := CalleesInReach(AStore, AFileId, ACalleeName, Sight);
        { 2.13: Writeln(List.Count) hands on a number: these routines of the RTL take numbers and text, never an object }
        if (Length(Syms) = 0) and MatchText(ACalleeName, ['Write', 'Writeln', 'IntToStr', 'SetLength', 'Inc', 'Dec']) then Exit(False);
        Key := ACalleeName + '#' + IntToStr(AArgIdx) + Sight;
        if OracleHit(Owns, Key, Cached, Verifying) then Exit(Cached);
        if not Verifying then Miss := True;
        Owns.AddOrSetValue(Key, True); { pre-seed (guards re-entry) }
        { resolve to a single routine: an interface forward-decl + its impl share a
          file (fine); only routines spanning DIFFERENT files are truly ambiguous. }
        Have := False;
        Ambig := False;
        FId := -1;
        RSym := Default(TSymbol);
        for var Elem in Syms do
          if Elem.Kind in [skProcedure, skFunction, skMethod] then
          begin
            if not Have then begin FId := Elem.FileId;
            RSym := Elem;
            Have := True; end
            else if Elem.FileId <> FId then Ambig := True;
            if Elem.ImplStartLine > 0 then RSym := Elem; { prefer the bodied one }
          end;
        if (not Have) or Ambig then Exit; { unresolved / cross-file -> conservative }
        CPath := AStore.GetFilePath(RSym.FileId);
        if (CPath = '') or (not TFile.Exists(CPath)) then Exit;
        CPF := TAstParseCache.GetCallee(CPath);
        if CPF.Tree = nil then Exit;
        { v154 LINTPERF: the callee file's routines are collected once per Check, not per callee (22 ms each on a 1.6 MB
          unit). The nodes live as long as the parse cache's tree; nothing clears that cache inside a Check. }
        if CalleeProcs = nil then CalleeProcs := TDictionary<string, TArray<TNamedProc>>.Create;
        if not CalleeProcs.TryGetValue(CPath, NamedProcs) then
        begin
          NamedProcs := NamedProcsOf(CPF.Tree.RootNode, CPF.Src);
          CalleeProcs.Add(CPath, NamedProcs);
        end;
        DP := FindCalleeDefProc(NamedProcs, ACalleeName, RSym.ImplStartLine);
        if DP.IsNull then Exit;
        PName := ParamNameAtIndex(DP, AArgIdx, CPF.Src);
        if PName = '' then Exit;
        Result := not ParamClearlyNonOwning(DP, PName, CPF.Src); { non-owning -> False (leak) }
        Owns.AddOrSetValue(Key, Result);
        finally
          { In the finally because this closure returns through six Exit paths.
            The early ones leave the pre-seeded True in place, which is both the
            conservative answer and what Result carries -- so the check compares
            like with like on every path. }
          OracleCheck(Verifying, Cached, Result, 'oracle owns', Key);
          OracleTick(ORACLE_OWNS, T0, 0, Miss);
        end;
      end
  else
    OwnsOracle := nil;
  { used-before-assignment: with a store, a method call on a RECORD local (e.g.
    `St.Reset;`) counts as a definition of that local -- the idiomatic way a
    record establishes its own initial value, since it has no constructor. Gated
    on BOTH the receiver resolving to tcRecord (IsRecordType) AND the dot's rhs
    resolving to a callable member (CanBeCallTarget) of that record type, so a
    plain field access (`St.Total`) is left as an ordinary read and a genuinely
    uninitialised record field still flags. A CLASS reference never qualifies --
    IsRecordType has no naming-convention fallback, so a store-free receiver, or
    one that resolves to anything other than tcRecord, leaves this False and a
    method call on an uninitialised class reference keeps flagging as the
    nil-dereference bug it is.

    KNOWN TRADE-OFF: CanBeCallTarget accepts ANY callable member, not only a
    mutating one -- there is no effect analysis here to tell "St.Reset" (writes
    every field) from a pure query like "St.Peek" (reads Total, writes nothing).
    So a getter called first, before any real initialiser, is ALSO (wrongly)
    treated as establishing definite assignment, and a genuine "read of garbage
    record state" would go unreported. Accepted deliberately: the alternative
    is the 24 false positives this fix removes from YADF alone, and narrowing
    to "provably mutates Self" is not information this analysis has. }
  if AStore <> nil then
    StoreRecDef :=
      function(const ATypeText, AMemberName: string): Boolean
      var
        RecSym, MemSym: TSymbol; T0, E0: Int64; Miss, Cached, Verifying: Boolean;
        DK: string;
      begin
        T0 := TStopwatch.GetTimeStamp;
        Miss := False;
        Verifying := False;
        Cached := False;
        E0 := GOracleT[ORACLE_RECTYPE]; { subtracted below -- see the finally }
        { C1b: THE FILE ID IS NOW LOAD-BEARING. At C1a's per-file lifetime the
          key could omit it, because AFileId could not vary within one Check.
          At store lifetime it can and does, and ResolveTypeNameToClass prefers
          a same-file declaration -- so without the file id two units declaring
          different records of the same name would share one answer. }
        DK := OracleMemoKey(AFileId, ATypeText + '#' + AMemberName);
        try
        Result := False;
        if OracleHit(AStore.FlowOracles.RecDef, DK, Cached, Verifying) then Exit(Cached);
        if not Verifying then Miss := True;
        { 2.8 PREC28-B: R.TryParse(S, R) on a plain number is a class function of its helper and does not read R; D.MaxValue
          is a constant of the helper }
        if MatchText(AMemberName, ['Parse', 'TryParse', 'MaxValue', 'MinValue', 'Epsilon', 'NaN', 'NegativeInfinity', 'PositiveInfinity']) and MatchText(Trim(ATypeText), ['Integer', 'Cardinal', 'Int64', 'UInt64',
             'Byte', 'Word', 'SmallInt', 'ShortInt', 'NativeInt', 'NativeUInt', 'Single', 'Double', 'Extended', 'Currency', 'Boolean']) then Exit(True);
        if not IsRecordType(ATypeText, AStore, AFileId) then
        begin
          { 2.8 PREC28-B: Kind := Kind.FromInteger(N): the helper of an enumeration makes the value, it does not read Kind }
          if TRegEx.IsMatch(AMemberName, '^(Try)?(From|Parse)', [roIgnoreCase]) and (CategoryInReach(AStore, ATypeText, AFileId) = tcEnum) then
            Exit(RecordHelperMethod([AStore, ALibStore], ATypeText, AMemberName));
          if CategoryInReach(AStore, ATypeText, AFileId) = tcUnknown then
            Result := LibraryRecordMethod(ALibStore, AStore, AFileId, ATypeText, AMemberName) or ((AMemberName <> '')
              and LibraryRecordMethod(ALibStore, AStore, AFileId, ATypeText, '') and RecordHelperMethod([AStore, ALibStore], ATypeText, AMemberName));
          Exit;
        end;
        { An EMPTY member name asks only "is this a record type" -- the `with Rec
          do` entity (ApplyWithRecordEntity, B-14) names no member. }
        if AMemberName = '' then Exit(True);
        RecSym := ClassInReach(AStore, Trim(ATypeText), AFileId);
        if RecSym.Id <= 0 then Exit;
        { records have no ancestry (no class heritage), so a direct child lookup
          is the whole answer -- unlike ResolveMemberOnType's class ancestor
          climb, which does not apply here. }
        MemSym := AStore.FindChildSymbolByName(RecSym.Id, AMemberName);
        if MemSym.Id <= 0 then Exit(RecordHelperMethod([AStore, ALibStore], ATypeText, AMemberName));
        Result := CanBeCallTarget(MemSym.Kind);
        finally
          { Stored in the finally for the same reason as IsManagedType: this
            closure returns through four Exit paths and storing at each is how
            one gets missed. The verify check sits here for the same reason --
            it must see the Result actually being returned, by whichever path. }
          OracleCheck(Verifying, Cached, Result, 'oracle record-def', DK);
          if Miss then AStore.FlowOracles.RecDef.AddOrSetValue(DK, Result);
          { RecMethodDef CALLS IsRecordType, which bills its own slot. Subtract
            it or the same work is charged to both rows and they stop being a
            partition of the phase above them. }
          OracleTick(ORACLE_RECDEF, T0, GOracleT[ORACLE_RECTYPE] - E0, Miss);
        end;
      end
  else
    StoreRecDef := nil;
  { QRULES24: when the store cannot classify the type (no store: `lint <file>`; or tcUnknown for a
    file the store has not indexed) a record THIS unit declares answers from its own declaration --
    CollectSameUnitRecordMethods. Same trade-off as the store path above (any method counts). The
    table is consulted first so a name it does not hold costs no extra store call. }
  RecMethodDef :=
    function(const ATypeText, AMemberName: string): Boolean
    var MSet: string;
    begin
      if AMemberName = RECORD_ELEMENT then Exit(HoldsRecords(ATypeText, AStore, AFileId, StoreRecDef));
      Result := Assigned(StoreRecDef) and StoreRecDef(ATypeText, AMemberName);
      if Result then Exit;
      if not Assigned(SameUnitRecMethods) then
      begin
        SameUnitRecMethods := TDictionary<string, string>.Create;
        CollectSameUnitRecordMethods(PF.Tree.RootNode, PF.Src, SameUnitRecMethods);
      end;
      if not SameUnitRecMethods.TryGetValue(LowerCase(Trim(ATypeText)), MSet) or (MSet = '!') then Exit;
      if Assigned(AStore) and (CategoryInReach(AStore, ATypeText, AFileId) <> tcUnknown) then Exit;
      Result := (AMemberName = '') or MSet.Contains(';' + LowerCase(Trim(AMemberName)) + ';');
    end;

  { 2.5 USEAFTERFREE25: the callee-mode lookup (store, then same-unit signatures) lives in MakeParamModeLookup,
    shared with use-after-free. Built after PF is parsed: the same-unit half reads PF.Src. }
  IntrinsicsHere := TIntrinsicsHere.Create(AStore, AFileId, PF.Src);
  ParamMode := WithIntrinsics(MakeParamModeLookup(AStore, ALibStore, AFileId, PF.Src), IntrinsicsHere);
  FreedMode := WithUndeclaredAsVar(ParamMode, AStore, ALibStore, AFileId, PF.Src);

  SameUnitClassKinds := nil; { built on first need, see CheckRoutine }
  SameUnitRecMethods := nil; { built on first need, see RecMethodDef }
  CalleeProcs := nil;
  MethodModes := nil;
  NoRetFacts := nil;
  Care := nil;
  SlFacts := nil;
  SlKinds := nil;
  { PF E-LINTALL-SLOWER: the two OFF out-arg/by-value passes cost lint-all on Micronite2027
    about 60 s (liveness window 1.5 -> 52 s, replay 1.8 -> 13 s); run them only when kept. }
  WantByValue := (not Assigned(AKeep)) or AKeep(RULE_UBA) or AKeep(RULE_MAYBE_UBA); { 1.52 EX1 fold }
  WantOutArgs := (not Assigned(AKeep)) or AKeep('local-only-out-arg') or AKeep('dead-store-before-out-arg');
  WantUba        := Kept(RULE_UBA) or Kept(RULE_MAYBE_UBA); { one pass finds the proved and the uncertain ones }
  WantIface      := Kept('not-assigned-interface');
  WantDoubleFree := Kept('double-free');
  WantResult     := Kept('function-result-not-set');
  WantOutParam   := Kept('out-param-not-set');
  WantOverwrite  := Kept('overwrite-before-read');
  WantWriteOnly  := Kept('write-only-local');
  WantSplit      := Kept('split-variable');
  WantLoopVar    := Kept('loop-var-after-loop');
  WantLeak       := Kept(RULE_LEAK) or Kept(RULE_MAYBE_LEAK);
  NeedAssigned   := WantUba or WantIface or WantResult or WantOutParam;
  NeedLive       := WantOverwrite or WantWriteOnly or WantSplit or WantOutArgs;
  NeedMembers    := WantLeak or WantOverwrite or WantDoubleFree;
  ArgMode :=
    function(const ACall: TTSNode; AIndex, ACount: Integer): TParamMode
    begin
      Result := pmUnknown;
      var Ent: TTSNode := ACall.ChildByField('entity');
      if Ent.IsNull then Exit;
      if Ent.NodeType = 'identifier' then
      begin
        Result := ParamMode(Trim(NodeStr(Ent, PF.Src)), AIndex);
        { 2.5 ANCESTORFIELD25: a bare call of a METHOD the resolver bound (an inherited one declared in
          another unit: no same-unit signature names it) answers its var / out position from that
          binding. Only var / out, as the same-unit rung: a by-value answer stays the conservative
          pmUnknown. }
        if (Result = pmUnknown) and Assigned(AStore) and (AFileId > 0) and (AIndex >= 0) then
        begin
          var Ref: TReference := AStore.FindReferenceAt(AFileId, Integer(Ent.StartPoint.Row) + 1,
                                                        Integer(Ent.StartPoint.Column) + 1);
          if (Ref.SymbolId > 0) and SameText(Ref.NameText, Trim(NodeStr(Ent, PF.Src))) then
          begin
            var Callee: TSymbol := AStore.GetSymbolById(Ref.SymbolId);
            if Callee.Kind in [skMethod, skConstructor] then
            begin
              var PS: TArray<TParamPart> := ParseSignatureParams(Callee.Signature);
              if AIndex <= High(PS) then
                if SameText(PS[AIndex].Modifier, 'var') then Result := pmVar
                else if SameText(PS[AIndex].Modifier, 'out') then Result := pmOut;
            end;
          end;
        end;
      end
      else if AStore <> nil then
      begin
        if MethodModes = nil then MethodModes := TMethodArgModes.Create(AStore, ALibStore, AFileId, PF.Src);
        Result := MethodModes.ModeOfArg(ACall, AIndex, ACount);
      end;
    end;
  try
    Procs := CfgFindProcs(PF.Tree.RootNode);
    for var Item in Procs do CheckRoutine(Item);
    Result := OncePerCause(Findings.ToArray, Causes.ToArray);
  finally
    Care.Free;
    CalleeProcs.Free;
    NoRetFacts.Free;
    MethodModes.Free;
    SameUnitClassKinds.Free;
    SameUnitRecMethods.Free;
    SlFacts.Free;
    SlKinds.Free;
    Causes.Free;
    Findings.Free;
    { 1.66 INPROC: every closure above lives in ONE frame, and ParamMode (via StoreModes) and
      ArgMode (via ParamMode) hold closures of that same frame -- a reference cycle that kept the
      frame, and with it AStore, alive after Check returned. In-process (DLTester, the IDE / MCP
      hosts) that left the index open: lint-all --db could not be renamed or re-indexed. }
    ArgMode := nil;
    ParamMode := nil;
    FreedMode := nil;
    RecMethodDef := nil;
    StoreRecDef := nil;
    OwnsOracle := nil;
  end;
end;

initialization
  GManagedMemoLocal:= TDictionary<string, Boolean>.Create;

finalization
  GManagedMemoLocal.Free;

end.
