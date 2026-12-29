unit DRagLint.Analysis.Purity;

{ Interprocedural purity v2 -- the PURE half of the model (spec
  docs\superpowers\specs\2026-09-15-interprocedural-purity.md, sections 3, 5.3
  and 7.3). No database, no file I/O: an effect-summary lattice, the closed
  axiom list and built-in table, a call-argument lexer, a routine-body scanner,
  an argument classifier and the callee -> caller translation. The resolve
  stage (plan C6.1 Task 3) drives these against symbol_facts; this unit never
  sees the store, which is what makes tests\PurityModelTests.dpr a plain dcc64
  console build. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.RegularExpressions;

type
  /// <summary>One coordinate of the effect lattice (spec 3.1): a routine
  /// writes global state, frees or resizes heap storage, writes fields of its
  /// own instance, writes a variable of the routine it is nested in, or does
  /// something this build cannot classify.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Purity.pas) ?, DRagLint.Analysis.Purity.TEffectSummary.AddFlag (DRagLint.Analysis.Purity.pas) ?, DRagLint.Analysis.PurityStage.TPurityRun.AddOperatorUses (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.LibOperatorsOf (DRagLint.Analysis.PurityStage.pas) ?</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEffectFlag  = (efGlobal, efHeap, efSelfFields, efOuterFrame, efUnknown);
  /// <summary>The flag half of an effect summary.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Purity.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEffectFlags = set of TEffectFlag;

  /// <summary>A routine's effect summary (spec 3.1): the set of flags plus the
  /// 0-based ordinals of the parameters it writes through, and ONE blocker
  /// recorded as a human-readable witness: the first PROVEN write (global,
  /// own field or parameter) once one exists, else the first blocker.</summary>
  /// <remarks>
  /// Invariants: <c>Params</c> is ascending and distinct; <c>Witness</c>
  /// is set by the first <c>AddFlag</c>/<c>AddParam</c> that changes the summary;
  /// a GAP witness (set by <c>efUnknown</c>, <c>WitnessIsGap</c>) is replaced once,
  /// by the first <c>efGlobal</c> / <c>efSelfFields</c> / parameter witness, and a
  /// proven witness is never overwritten (2.3 PURITYWIT23: a <c>'g,?'</c> summary
  /// showed <c>'calls X (unbound)'</c> and hid the global write). A zero-initialised record is the bottom element
  /// (effect-free). Arity is NOT checked here -- the stage enforces
  /// <c>k &lt; ParamCount</c> before calling <c>AddParam</c>.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Analysis.Purity.BuiltinSummary (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.Purity.TEffectSummary.Decode (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.PurityStage.TPurityRun.ComputeSourceRanks (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.LibOperatorsOf (DRagLint.Analysis.PurityStage.pas) (+51 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Purity, DRagLint.Analysis.PurityStage, DRagLint.Lint.EffectRules, DRagLint.Lint.ProjectRules, DRagLint.V210.EvalOrder, DRagLint.V210.LastError</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEffectSummary = record
    Flags  : TEffectFlags;
    Params : TArray<Integer>;
    Witness: string;
    /// <summary>True while <c>Witness</c> came from an <c>efUnknown</c> blocker (a gap in the proof).</summary>
    WitnessIsGap: Boolean;
    /// <summary>True when no flag is set and no parameter is written.</summary>
    /// <returns><c>(Flags = []) and (Length(Params) = 0)</c>.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ComputeSourceRanks (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.WriteVerdicts (DRagLint.Analysis.PurityStage.pas), DRagLint.Lint.EffectRules.IsProvenFreeCall (DRagLint.Lint.EffectRules.pas), DRagLint.Lint.EffectRules.TMemoChainJudge.CallsAreMemo (DRagLint.Lint.EffectRules.pas), DRagLint.Lint.EffectRules.TMemoChainJudge.StateCallsAreFills (DRagLint.Lint.EffectRules.pas) (+1 more)</para>
    /// <para>Returns: (Flags = []) and (Length(Params) = 0)</para>
    /// <para>Reads: Flags, Params</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddFlag"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddParam"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Decode"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Encode"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.WritesParam"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsEffectFree: Boolean;
    /// <summary>Whether the routine writes through the given 0-based parameter.</summary>
    /// <param name="AOrdinal">0-based parameter ordinal.</param>
    /// <returns>True when <c>AOrdinal</c> is in <c>Params</c>.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V210.EvalOrder.TOrderScan.OfCall (DRagLint.V210.EvalOrder.pas)</para>
    /// <para>Returns: False</para>
    /// <para>Reads: Params</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddFlag"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddParam"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Decode"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Encode"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.IsEffectFree"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function WritesParam(AOrdinal: Integer): Boolean;
    /// <summary>Serialises the summary as the stored effect string: tokens
    /// <c>g</c>, <c>h</c>, <c>s</c>, <c>o</c>, then <c>p&lt;k&gt;</c> per parameter in
    /// ascending order, then <c>?</c>, joined with commas.</summary>
    /// <returns>E.g. <c>'g,p0,p3,?'</c>; <c>''</c> for an effect-free summary.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.CanonicalWitnesses (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.ImplicitStamp (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.WriteVerdicts (DRagLint.Analysis.PurityStage.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Purity.TEffectSummary.Encode.Add, System.SysUtils.IntToStr/1</para>
    /// <para>Returns: ''</para>
    /// <para>Reads: Flags, Params</para>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Encode.Add"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddFlag"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddParam"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Decode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Encode: string;
    /// <summary>Parses an effect string written by <c>Encode</c>.</summary>
    /// <param name="AText">Comma-separated tokens; blanks around tokens are ignored.</param>
    /// <returns>The decoded summary. An unrecognised token sets <c>efUnknown</c>:
    /// a summary this build cannot read is not clean.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Purity.BuiltinSummary (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.StoredSummary (DRagLint.Analysis.PurityStage.pas), DRagLint.Lint.EffectRules.CollectPropertyGetterWithEffect (DRagLint.Lint.EffectRules.pas), DRagLint.Lint.EffectRules.CollectSideEffectInShortCircuit (DRagLint.Lint.EffectRules.pas) (+9 more)</para>
    /// <para>Calls: Copy, Default, DRagLint.Analysis.Purity.TEffectSummary.AddFlag, DRagLint.Analysis.Purity.TEffectSummary.AddParam, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TryStrToInt, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Returns: Default(TEffectSummary)</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 22 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddFlag"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddParam"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="System.SysUtils.TryStrToInt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Decode(const AText: string): TEffectSummary; static;
    /// <summary>Joins one flag into the summary.</summary>
    /// <param name="AFlag">The flag to include.</param>
    /// <param name="AWitness">Recorded as <c>Witness</c> only when this call is
    /// the first change to the summary.</param>
    /// <param name="AChanged">Set True when the flag was not already present;
    /// left untouched otherwise.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Purity.TEffectSummary.Decode (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.Purity.TranslateCallee (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.PurityStage.TPurityRun.AddInheritedUse (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.AddOperatorUses (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.AddPointerWrites (DRagLint.Analysis.PurityStage.pas) (+15 more)</para>
    /// <para>Calls: Include</para>
    /// <para>Reads: Flags, Witness, WitnessIsGap   Writes: Witness, WitnessIsGap</para>
    /// <para>Mutates: AChanged (var)</para>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddParam"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Decode"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Encode"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.IsEffectFree"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.WritesParam"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddFlag(AFlag: TEffectFlag; const AWitness: string; var AChanged: Boolean);
    /// <summary>Joins one written-parameter ordinal into the summary, keeping
    /// <c>Params</c> ascending and distinct.</summary>
    /// <param name="AOrdinal">0-based parameter ordinal; not range-checked here.</param>
    /// <param name="AWitness">Recorded as <c>Witness</c> only when this call is
    /// the first change to the summary.</param>
    /// <param name="AChanged">Set True when the ordinal was not already present;
    /// left untouched otherwise.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Purity.TEffectSummary.Decode (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.Purity.TranslateCallee (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.PurityStage.TPurityRun.AddPointerWrites (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.ApplyFacts (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas) (+2 more)</para>
    /// <para>Calls: Insert</para>
    /// <para>Reads: Params, Witness, WitnessIsGap   Writes: Witness, WitnessIsGap</para>
    /// <para>Mutates: AChanged (var)</para>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddFlag"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Decode"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Encode"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.IsEffectFree"/>
    /// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.WritesParam"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddParam(AOrdinal: Integer; const AWitness: string; var AChanged: Boolean);
  end;

  /// <summary>How a call argument (or a receiver) relates to the caller's own
  /// storage (spec 3.5): a literal, a non-escaping local, one of the caller's
  /// parameters, the caller's own instance or a field of it, or unclassified.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Purity.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TArgClass = (acLiteral, acLocal, acParam, acSelfOrField, acUnknown);

  /// <summary>One classified argument.</summary>
  /// <remarks>
  /// <c>ParamOrdinal</c> is meaningful only when <c>Cls = acParam</c>
  /// and is -1 otherwise. <c>RootName</c> is the leading identifier exactly as
  /// written ('' for a literal or an address-of); <c>Text</c> is the whole
  /// argument, trimmed.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Analysis.Purity.ClassifyArgument (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.PurityStage.TPurityRun.AddInheritedUse (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.CallRef (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.LibraryCall (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.ReceiverOf (DRagLint.Analysis.PurityStage.pas) (+10 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Purity, DRagLint.Analysis.PurityStage</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TArgInfo = record
    Cls         : TArgClass;
    ParamOrdinal: Integer;
    RootName    : string;
    Text        : string;
    { 2.8: an acLocal of the routine around this one: a write to it leaves a nested routine }
    IsOuter     : Boolean;
  end;

  /// <summary>Syntactic facts about a routine body that the resolve stage uses
  /// to decide whether the body can be trusted at all (spec 7.3).</summary>
  /// <remarks>
  /// <c>HasVarBlock</c> is a <c>var</c> section before the first
  /// <c>begin</c>; <c>HasInlineVar</c> an inline <c>var X</c> (including
  /// <c>for var</c>) at or after it; <c>HasWith</c> a <c>with</c> statement at
  /// or after it; <c>HasBareInherited</c> a bare <c>inherited;</c> anywhere in
  /// the range. Comments, directives and string literals are never counted.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Purity.pas) ?, declaration (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Analysis.Purity.ScanRoutineBody (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.PurityStage.TPurityRun.ScanBody (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.ScanBody.Merge (DRagLint.Analysis.PurityStage.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Purity, DRagLint.Analysis.PurityStage</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TBodyScan = record
    HasWith, HasBareInherited, HasVarBlock, HasInlineVar: Boolean;
  end;

  /// <summary>A set of identifier names; keys are LOWERCASED by the caller.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Purity.pas) ?, declaration (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Analysis.Purity.ClassifyArgument (DRagLint.Analysis.Purity.pas) ?, DRagLint.Analysis.PurityStage.TPurityRun.Create (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Analysis.PurityStage.TPurityRun.NewSet (DRagLint.Analysis.PurityStage.pas) (+6 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNameSet   = TDictionary<string, Boolean>;
  /// <summary>Lowercased parameter name -> 0-based ordinal.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Purity.pas) ?, declaration (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Analysis.Purity.ClassifyArgument (DRagLint.Analysis.Purity.pas) ?, DRagLint.Analysis.PurityStage.TPurityRun.Create (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Analysis.PurityStage.TPurityRun.NewMap (DRagLint.Analysis.PurityStage.pas) (+3 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TParamMap  = TDictionary<string, Integer>;

const
  /// <summary>The lexer gives up on an argument list that spans more lines
  /// than this (spec 3.4 option 1).</summary>
  CMaxArgListLines = 64;

/// <summary>Whether <c>AName</c> is one of the CLOSED list of compiler
/// intrinsics and cast type names that never write anything (spec 5.3,
/// "survives"). Case-insensitive.</summary>
/// <param name="AName">Bare callee name as written.</param>
/// <returns>True for an axiom; a name not in the list is not an axiom,
/// whatever it is. There is no growth hook.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.CallRef (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.CollectEscapes (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.DefaultPropOf (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.IsCastName (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.MayBeUnknownCall (DRagLint.Analysis.PurityStage.pas) (+5 more)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: False</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsPurityAxiom(const AName: string): Boolean;

/// <summary>2.8: whether a call spelled <c>AReceiver.AName</c> can be the compiler intrinsic of that name: it is bare or
/// qualified by <c>System</c>. <c>FItems.Insert(0, S)</c> is a method, whatever its name.</summary>
/// <param name="AReceiver">Receiver text as written ('' for a bare call).</param>
/// <returns>True for '' and <c>System</c>, case-insensitive.</returns>
function IsIntrinsicReceiver(const AReceiver: string): Boolean;

/// <summary>2.8: whether an intrinsic that writes takes this many arguments. In a class that descends from one outside
/// the index a bare <c>Delete(0)</c> is the inherited method: System.Delete takes three.</summary>
/// <param name="AName">Bare callee name as written.</param>
/// <param name="ACount">Number of arguments at the call.</param>
/// <returns>False only for a name with a fixed number of arguments that differs.</returns>
function IntrinsicTakes(const AName: string; ACount: Integer): Boolean;

/// <summary>TSFACTS23: whether a call that binds to no project routine is a fact-backed
/// no-effect call -- a tree-sitter C import that only READS (the whole <c>ts_node_*</c> family
/// takes its TSNode by value, plus <c>ts_tree_root_node</c>, <c>ts_tree_language</c>,
/// <c>ts_parser_language</c> and the cursor getters), or <c>TMonitor.Enter</c> /
/// <c>TMonitor.Exit</c>, a non-observable synchronisation (the lock word is not program state).</summary>
/// <param name="AName">Bare callee name as written.</param>
/// <param name="AReceiver">Receiver text as written ('' for a bare call).</param>
/// <returns>True for a read-only tree-sitter import or a TMonitor Enter / Exit. A mutating import
/// (<c>ts_tree_cursor_goto_*</c>, <c>ts_parser_parse*</c>, <c>ts_tree_delete</c>, ...) is False and
/// stays an unbound <c>?</c> gap.</returns>
/// <remarks>Case-insensitive. Consulted only for a call with no call edge, after the axiom test, so
/// a project routine of the same name keeps its own summary. Changes stored purity rows on the next
/// purity run (gaps drop); no extraction change.</remarks>
function IsReadOnlyFactCall(const AName, AReceiver: string): Boolean;

/// <summary>Looks up the known effect summary of a compiler intrinsic that
/// WRITES (spec 5.3, second table): <c>Inc</c>, <c>SetLength</c>, <c>Val</c>,
/// <c>Dispose</c> and friends. Case-insensitive.</summary>
/// <param name="AName">Bare callee name as written.</param>
/// <param name="ASummary">The intrinsic's summary when found; undefined otherwise.</param>
/// <returns>True when <c>AName</c> is in the table.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.CallRef (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.CollectEscapes (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.SeedVarArguments (DRagLint.Analysis.PurityStage.pas), DRagLint.Lint.EffectRules.IsProvenFreeCall (DRagLint.Lint.EffectRules.pas), DRagLint.Lint.EffectRules.TCacheFillBody.BuiltinWritesState (DRagLint.Lint.EffectRules.pas) (+4 more)</para>
/// <para>Calls: Default, DRagLint.Analysis.Purity.TEffectSummary.Decode, System.SysUtils.SameText/2</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: ASummary (out)</para>
/// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.Decode"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuiltinSummary(const AName: string; out ASummary: TEffectSummary): Boolean;

/// <summary>2.5 PURITYRAISE25: whether the call whose callee NAME starts at <c>ACol</c> on line
/// <c>ALine</c> is part of a <c>raise</c> statement -- the raised object's constructor
/// (<c>raise EFoo.CreateFmt(..)</c>) or a call in its arguments (<c>raise EFoo.Create(Format(..))</c>).</summary>
/// <param name="ALines">The unit's lines.</param>
/// <param name="ALine">1-based line of the callee name.</param>
/// <param name="ACol">1-based column of the callee name (the receiver, if any, lies before it).</param>
/// <returns>True when, reading backwards from the name over masked text (at most <c>CMaxArgListLines</c>
/// lines), the word <c>raise</c> comes before any <c>;</c>, <c>:=</c> or statement keyword
/// (<c>begin end then else do try except finally repeat until of case if while for with exit</c>).</returns>
/// <remarks>Comments and string literals are masked per line. Incomplete, never unsound in the other
/// direction: a raise statement the scan cannot see keeps the call's effects.</remarks>
function IsRaiseStatementSite(const ALines: TArray<string>; ALine, ACol: Integer): Boolean;

/// <summary>2.5 PURITYRAISE25: whether a routine always ends by raising -- the last statement of its
/// body, at the body's top level, is a <c>raise</c>, and the body holds no <c>Exit</c>.</summary>
/// <param name="ALines">The unit's lines.</param>
/// <param name="AImplStart">1-based first line of the routine's implementation (its header).</param>
/// <param name="AImplEnd">1-based last line of the implementation (its closing <c>end;</c>).</param>
/// <returns>True for <c>... ; raise E;</c> or <c>begin raise E.Create(..) end;</c> as the final
/// statement. False when the last statement is anything else, when the raise is conditional
/// (<c>then raise</c>, <c>else raise</c>, <c>do raise</c>, a case label) or sits inside a nested
/// compound (<c>try</c> / <c>begin</c> / <c>case</c> ... <c>end</c>), and when an <c>Exit</c> occurs
/// anywhere in the range (nested routines included: conservative).</returns>
/// <remarks>Comments and string literals do not count (masked across lines).</remarks>
function BodyEndsInRaise(const ALines: TArray<string>; AImplStart, AImplEnd: Integer): Boolean;

/// <summary>2.5 PURITYRAISE25: whether <c>AName</c>, declared in unit <c>System</c>, is a runtime
/// helper that works on the CALLER's own data -- a compiler helper of the managed-type, string,
/// dynamic-array, interface, variant or memory-manager families (<c>_LStrAsg</c>, <c>_UStrAsg</c>,
/// <c>_DynArrayCopy</c>, <c>_CopyArray</c>, <c>_GetMem</c> ...) or their public twins
/// (<c>CopyArray</c>, <c>FinalizeArray</c>, <c>InitializeArray</c>, <c>CopyRecord</c>,
/// <c>DynArraySetLength</c>, <c>Move</c>, <c>FillChar</c>, <c>UniqueString</c>, <c>GetMem</c> ...).</summary>
/// <param name="AName">Bare routine name. The CALLER checks that it is declared in unit System.</param>
/// <returns>True for a name of the closed list or prefix families; a System routine outside them
/// (<c>SetMemoryManager</c>, <c>Randomize</c>, <c>_Halt</c>, <c>_RunError</c> ...) is False.</returns>
/// <remarks>Case-insensitive. What such a helper writes is the caller's storage (through its
/// pointer arguments) or the runtime's own reference counts and allocator, never program state:
/// the purity stage drops the helper's 'g' at the call site and keeps its h, p&lt;k&gt; and '?'.</remarks>
function IsRuntimeDataHelper(const AName: string): Boolean;

/// <summary>2.7 EXTR27: whether this is a call of <c>System.SysUtils.BoolToStr</c> that cannot ask for the true / false
/// words: the argument UseBoolStrs is left out or is the literal <c>False</c>.</summary>
/// <param name="AQualifiedName">Qualified name of the routine called, any case.</param>
/// <param name="AArgs">The texts of the arguments at the call.</param>
/// <returns>True when the call answers '-1' or '0' and writes nothing.</returns>
/// <remarks>With the words, BoolToStr fills the public lists TrueBoolStrs and FalseBoolStrs on first use, so the routine
/// itself keeps its effects; the purity stage scores nothing for such a call. Anything else than the literal scores.</remarks>
function IsPlainBoolToStr(const AQualifiedName: string; const AArgs: TArray<string>): Boolean;

/// <summary>2.5 PURITYRAISE25: whether <c>AName</c>, declared in unit <c>System</c>, is part of the
/// resource-string lookup whose module cache is a benign memo: <c>LoadResString</c>,
/// <c>FindResourceHInstance</c>, <c>DelayLoadResourceModule</c>.</summary>
/// <param name="AName">Bare routine name. The CALLER checks that it is declared in unit System.</param>
/// <returns>True for exactly those three names (case-insensitive).</returns>
/// <remarks>The lazy load of the language resource module is not observable program state: a second
/// call returns the same string. The purity stage drops their 'g' at the call site.</remarks>
function IsResourceCacheRoutine(const AName: string): Boolean;

/// <summary>2.5 PURITYNESTED25: whether <c>AName</c>, declared in unit <c>System</c>, is a runtime-error
/// routine: <c>Error</c>, <c>ErrorAt</c>, <c>RunError</c>, <c>RunErrorAt</c>, <c>_RunError</c>,
/// <c>_Run0Error</c>.</summary>
/// <param name="AName">Bare routine name. The CALLER checks that it is declared in unit System.</param>
/// <returns>True for exactly those names (case-insensitive); <c>Halt</c> and every other System routine
/// is False.</returns>
/// <remarks>They are <c>noreturn</c>: they record the error address and raise (ErrorProc) or end the
/// process. A call to one is the raise path, like a call inside a <c>raise</c> statement: the purity
/// stage drops their 'g' at the call site (TList&lt;T&gt;.Create -> UpdateComparer -> _LookupVtableInfo
/// -> System.Error was 'g').</remarks>
function IsRuntimeErrorRoutine(const AName: string): Boolean;

/// <summary>2.5 PURITYNESTED25: whether parameter number <c>AOrdinal</c> of a stored signature is passed
/// by reference as a <c>var</c> or <c>out</c> parameter.</summary>
/// <param name="ASignature">The routine's stored signature, <c>(params): TResult</c>.</param>
/// <param name="AOrdinal">0-based parameter position, in declaration order.</param>
/// <returns>True for a <c>var</c> / <c>out</c> parameter, and when the position cannot be placed in the
/// signature or the group starts with an attribute (unknown is by reference); False for a by-value or
/// <c>const</c> parameter.</returns>
/// <remarks>A write to a by-value parameter lands in the routine's own frame; only a <c>var</c> /
/// <c>out</c> one reaches the caller's variable.</remarks>
function IsVarOrOutParam(const ASignature: string; AOrdinal: Integer): Boolean;

/// <summary>2.6 EFFFREE26: whether parameter number <c>AOrdinal</c> of a stored signature is a
/// <c>const</c> parameter.</summary>
/// <param name="ASignature">The stored signature.</param>
/// <param name="AOrdinal">0-based position; <c>A, B: T</c> counts as two.</param>
/// <returns>False for a by-value, <c>var</c> or <c>out</c> parameter and for a position the signature does not
/// have.</returns>
function IsConstParam(const ASignature: string; AOrdinal: Integer): Boolean;

/// <summary>2.5 PURITYRAISE25: whether the class or record member declared as a variable on line
/// <c>ADeclLine</c> is an INSTANCE field -- it sits in a plain <c>var</c> section of the type
/// (<c>private var</c>, <c>var</c>, <c>strict private var</c> ...), not in a <c>class var</c> one.</summary>
/// <param name="ALines">The unit's lines.</param>
/// <param name="ADeclLine">1-based line of the member's declaration.</param>
/// <returns>True when the nearest section header at or above the declaration (at most 400 lines
/// up) is a var section without <c>class</c>; False for <c>class var</c> / <c>class threadvar</c>,
/// for a method, property or type header met first, and when no header is found.</returns>
/// <remarks>The index stores both kinds as a variable child of the type; only the instance kind
/// is the object's own storage (a write in a method is 's', never 'g').</remarks>
function IsInstanceVarSection(const ALines: TArray<string>; ADeclLine: Integer): Boolean;

/// <summary>2.5 PURITYLAZY25: whether a routine creates the object held by its own field <c>AField</c> on first use
/// -- `if FX = nil then FX:= TX.Create;` or `if not Assigned(FX) then begin FX:= TX.Create(..); FX.Add(..); end;` --
/// and where that creation block sits.</summary>
/// <param name="ALines">The unit's lines.</param>
/// <param name="AImplStart">1-based first line of the routine's implementation (its header).</param>
/// <param name="AImplEnd">1-based last line of the implementation (its closing <c>end;</c>).</param>
/// <param name="AField">The field's name as written (<c>FX</c>); case-insensitive, a <c>Self.</c> spelling counts.</param>
/// <param name="AFirstLine">1-based first line of the guarded block (the statement after <c>then</c>).</param>
/// <param name="ALastLine">1-based last line of the guarded block.</param>
/// <returns>True when ALL hold: exactly one <c>if</c> in the range tests the field for nil
/// (<c>FX = nil</c>, <c>nil = FX</c>, <c>not Assigned(FX)</c>, optionally parenthesised); the statement after its
/// <c>then</c> (one statement or a <c>begin</c>..<c>end</c> block, with no <c>else</c> after it) holds every
/// assignment to the field, at least one, and each assigns a constructor call (<c>T.Create</c>,
/// <c>TDictionary&lt;K, V&gt;.Create(..)</c>); outside that block the field is never assigned, never passed as an
/// argument (a <c>var</c> parameter could write it), never under <c>@</c> or <c>with</c>; and no other statement
/// shares a line with the block. PURITYCACHE26: also True for the early-exit spelling
/// <c>if FX &lt;&gt; nil then Exit(FX); FX:= TX.Create; .. Result:= FX;</c> when the routine is a function without
/// parameters, that test (or <c>if Assigned(FX) then Exit(FX);</c>) is its first statement, the field is not used
/// between it and the creation, and the creation is its only assignment, a constructor call that is a plain statement
/// of the body (not of an if, a loop or a try); the block then runs from the creation to the routine's end. False
/// otherwise, and for a range outside <c>ALines</c>.</returns>
/// <remarks>Comments and string literals do not count (masked across lines). Such a write is a memo of the
/// object's own storage: the field goes from nil to the object every later call returns, so the purity stage
/// does not score it, nor the fill of the new object inside the block (calls on it, writes to its members,
/// passing it to a routine that fills it). A global write, a write to another object or field, a heap free and a
/// parameter write in the block still score. Incomplete, never unsound in the other direction: a shape the scan
/// does not recognise keeps every effect.</remarks>
function LazyBackingRegion(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AField: string;
  out AFirstLine, ALastLine: Integer): Boolean;

/// <summary>2.5 PURITYMEMO25: whether a routine fills the cache variable <c>AVar</c> (an own field or a unit-level
/// variable) the first time it is asked, guarded by a sentinel test of that SAME variable --
/// `if FHasX &lt; 0 then FHasX:= ..`, `if FState = CUnknown then FState:= ..`, or the tried flag
/// `if not FTried then begin FTried:= True; .. end` -- and where the guarded block sits.</summary>
/// <param name="ALines">The unit's lines.</param>
/// <param name="AImplStart">1-based first line of the routine's implementation (its header).</param>
/// <param name="AImplEnd">1-based last line of the implementation (its closing <c>end;</c>).</param>
/// <param name="AVar">The variable's name as written; case-insensitive, a <c>Self.</c> spelling counts.</param>
/// <param name="AFirstLine">1-based first line of the guarded block (the statement after <c>then</c>).</param>
/// <param name="ALastLine">1-based last line of the guarded block.</param>
/// <param name="ATriedFlag">True when the guard is <c>not AVar</c> (a tried flag): the block may then establish
/// companion values too (AssignedOnlyInRegion).</param>
/// <returns>True when ALL hold: exactly one <c>if</c> in the range tests the variable for its sentinel --
/// <c>V &lt; 0</c>, <c>V = -1</c>, <c>V &lt;= -1</c>, <c>V = C</c> with <c>C</c> an untyped constant of the unit, or
/// <c>not V</c>, optionally parenthesised; the statement after its <c>then</c> (one statement, where an inline if
/// keeps its own <c>else</c>, or a <c>begin</c>..<c>end</c> block, never followed by an <c>else</c>) holds every
/// assignment to the variable, at least one; a scalar's right-hand side never reads the variable, a tried flag is
/// only set to <c>True</c>; outside the guard condition the variable is never an argument, under <c>@</c>,
/// <c>with</c> or an index bracket; and no other statement shares a line with the block. False otherwise, and for a
/// range outside <c>ALines</c>. PURITYCACHE26: when no such guard exists, the sentinels <c>V = 0</c> and
/// <c>V &lt;&gt; N</c> (<c>N</c> a number: ask again until the answer is N) count too, under stricter conditions,
/// because a state variable is tested the same way: the routine is a function without parameters; outside the guard
/// and its block the variable is only read as the answer (<c>Result:= V</c>, <c>Result:= V = N</c>), at least once;
/// and the block stores a computed value or two different numbers, not one fixed number (a latch).</returns>
/// <remarks>Such a write establishes the variable's cached value once; every later call reads it. The purity stage
/// drops only that write: every other statement in the block (another field or global, a call on another object, a
/// heap write) keeps its effect, and so do the right-hand side's own calls. Incomplete, never unsound in the other
/// direction: a shape the scan does not recognise keeps the write.</remarks>
function MemoSentinelRegion(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AVar: string;
  out AFirstLine, ALastLine: Integer; out ATriedFlag: Boolean): Boolean;

/// <summary>2.5 PURITYMEMO25: whether every assignment to <c>AVar</c> in a routine lies on lines
/// <c>AFirstLine</c>..<c>ALastLine</c> (a tried-flag block, MemoSentinelRegion) and the variable never escapes.</summary>
/// <param name="ALines">The unit's lines.</param>
/// <param name="AImplStart">1-based first line of the routine's implementation.</param>
/// <param name="AImplEnd">1-based last line of the implementation.</param>
/// <param name="AVar">The variable's name as written; case-insensitive, a <c>Self.</c> spelling counts.</param>
/// <param name="AFirstLine">1-based first line of the block.</param>
/// <param name="ALastLine">1-based last line of the block.</param>
/// <returns>True when the variable is assigned at least once, only inside the block, and is never an argument,
/// under <c>@</c>, <c>with</c> or an index bracket anywhere in the routine.</returns>
/// <remarks>The companion of a tried flag (`FReader` beside `FReaderTried`) is computed once under the flag's guard:
/// the flag is its sentinel.</remarks>
function AssignedOnlyInRegion(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AVar: string;
  AFirstLine, ALastLine: Integer): Boolean;

/// <summary>2.6 PURITYFILEAGE26: whether a routine binds the unit-level procedural variable <c>AVar</c> to an
/// imported routine's address on first use -- `if not Assigned(V) then V:= GetProcAddress(GetModuleHandle('X.DLL'),
/// 'Name')`, as System.SysUtils does for NTQueryObject below FileAge.</summary>
/// <param name="ALines">The unit's lines.</param>
/// <param name="AImplStart">1-based first line of the routine's implementation (its header).</param>
/// <param name="AImplEnd">1-based last line of the implementation (its closing <c>end;</c>).</param>
/// <param name="AVar">The variable's name as written; case-insensitive.</param>
/// <returns>True when ALL hold: the routine assigns the variable exactly once; that assignment is the statement after
/// `if V = nil then` / `if not Assigned(V) then`, or the first one of its <c>begin</c>..<c>end</c> block; its whole
/// right-hand side is <c>GetProcAddress(M, 'literal')</c> with <c>M</c> an identifier or
/// <c>GetModuleHandle(..)</c> of one literal or identifier; and the variable is never an argument (but of
/// <c>Assigned</c>), under <c>@</c>, <c>with</c> or an index bracket. False otherwise, and for a range outside
/// <c>ALines</c>.</returns>
/// <remarks>The variable goes from nil to the address of one named export, which every later call reads: a memo. Only
/// that write is judged. The calls in it keep their effect, normally '?', and so does any other statement of the
/// block. An export name that is not a literal, and a module loaded on the spot (<c>LoadLibrary</c>), are
/// refused.</remarks>
function IsLazyImportBinding(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AVar: string): Boolean;

/// <summary>2.12: the column behind type arguments (`<A, B<C>>`) of a name.</summary>
/// <param name="ALine">The source line.</param>
/// <param name="AFrom">The column behind the name; blanks may follow.</param>
/// <param name="AText">Out: what stands between the brackets; empty when these are no type arguments.</param>
/// <returns>AFrom when these are no type arguments: `<` is a comparison, or the list does not close on this line.</returns>
function SkipTypeArgs(const ALine: string; AFrom: Integer; out AText: string): Integer;

/// <summary>Lexes the argument list that follows a callee name (spec 3.4
/// option 1): the FIRST parenthesised group after the name, split on
/// top-level commas.</summary>
/// <param name="ALines">The unit's lines.</param>
/// <param name="ALine">1-based line of the name in <c>ALines</c>.</param>
/// <param name="AColAfterName">1-based column just past the name
/// (<c>StartCol + Length(Name)</c>).</param>
/// <param name="AArgs">Each argument's text, trimmed; nil when the call has
/// no parenthesis.</param>
/// <returns>True when the list was lexed (a call with no parenthesis or with
/// <c>()</c> is lexed with zero arguments). False -- UNLEXABLE -- when a
/// <c>{$...}</c> directive sits inside the list, a string literal is left
/// open, or the closing parenthesis is not found within
/// <c>CMaxArgListLines</c> lines or before the end of <c>ALines</c>.</returns>
/// <remarks>
/// Commas inside nested parentheses, brackets, string literals and
/// comments do not split; comment text is dropped from the argument text; a
/// line break inside an argument becomes one space. The ( is looked for on
/// the name's OWN line with only blanks between; when it follows a comment or
/// a line break the call is lexed as zero arguments, and the stage treats that
/// conservatively. Within that contract the argument COUNT agrees with
/// <c>CountCallArgs</c> in DRagLint.Index.CallResolver (which additionally
/// skips comments and newlines before the parenthesis).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.IsPlainWordCall (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.OpensForReading (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.CallsIntrinsic (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.IsOwnBuilderUse (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.LexUse (DRagLint.Analysis.PurityStage.pas) (+4 more)</para>
/// <para>Calls: DRagLint.Analysis.Purity.CloseOfStringLiteral, DRagLint.Analysis.Purity.LexCallArguments.AdvanceLine, DRagLint.Analysis.Purity.LexCallArguments.CloseParen, DRagLint.Analysis.Purity.LexCallArguments.Flush, DRagLint.Analysis.Purity.OpensComment, DRagLint.Analysis.Purity.SkipOpenComment, DRagLint.Analysis.Purity.SkipTypeArgs, DRagLint.Analysis.Purity.StartsLineComment, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.CharInSet/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Append/3, System.SysUtils.TStringBuilder.Create/0, Trim</para>
/// <para>Returns: False; True</para>
/// <para>Complexity: 29 (cyclomatic, outer body), 135 lines (full implementation)</para>
/// <para>Mutates: AArgs (out)</para>
/// <seealso cref="DRagLint.Analysis.Purity.CloseOfStringLiteral"/>
/// <seealso cref="DRagLint.Analysis.Purity.LexCallArguments.AdvanceLine"/>
/// <seealso cref="DRagLint.Analysis.Purity.LexCallArguments.CloseParen"/>
/// <seealso cref="DRagLint.Analysis.Purity.LexCallArguments.Flush"/>
/// <seealso cref="DRagLint.Analysis.Purity.OpensComment"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LexCallArguments(const ALines: TArray<string>; ALine, AColAfterName: Integer;
  out AArgs: TArray<string>): Boolean;

/// <summary>Scans a routine's implementation lines for the body shapes of
/// spec 7.3 (see <see cref="TBodyScan"/>).</summary>
/// <param name="ALines">The unit's lines.</param>
/// <param name="AImplStart">1-based first line of the implementation, inclusive.</param>
/// <param name="AImplEnd">1-based last line, inclusive; both are clamped to the array.</param>
/// <returns>The flags found. Word tests are case-insensitive and run on lines
/// stripped by <see cref="StripCommentsAndStrings"/>.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ScanBody (DRagLint.Analysis.PurityStage.pas)</para>
/// <para>Calls: Default, DRagLint.Analysis.Purity.StripCommentsAndStrings, System.Math.Max/2, System.Math.Min/2, System.SysUtils.Trim</para>
/// <para>Returns: Default(TBodyScan)</para>
/// <seealso cref="DRagLint.Analysis.Purity.StripCommentsAndStrings"/>
/// <seealso cref="System.Math.Max"/>
/// <seealso cref="System.Math.Min"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ScanRoutineBody(const ALines: TArray<string>; AImplStart, AImplEnd: Integer): TBodyScan;

/// <summary>Returns <c>ALine</c> with every string literal replaced by
/// <c>''</c> and every comment (<c>{ }</c>, <c>(* *)</c>, <c>//</c>, and
/// <c>{$...}</c> directives alike) replaced by a single space.</summary>
/// <param name="ALine">One source line.</param>
/// <param name="AInBrace">Carries an open <c>{</c> comment across lines; pass
/// False for the first line and the same variable for each following line.</param>
/// <param name="AInParen">Carries an open <c>(*</c> comment likewise.</param>
/// <returns>The stripped line. Column positions are NOT preserved.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Purity.BodyEndsInRaise (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.Purity.LazyTokens (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.Purity.ScanRoutineBody (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.PurityStage.FileTouchIsReadOnly (DRagLint.Analysis.PurityStage.pas), DRagLint.Refactor.DocStub.CutLineComments (DRagLint.Refactor.DocStub.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Analysis.Purity.MaskLine</para>
/// <para>Returns: MaskLine(ALine, AInBrace, AInParen, False)</para>
/// <seealso cref="DRagLint.Analysis.Purity.MaskLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function StripCommentsAndStrings(const ALine: string; var AInBrace, AInParen: Boolean): string;

/// <summary><see cref="StripCommentsAndStrings"/> with blanks in place of what is removed, so that columns are
/// kept.</summary>
/// <param name="ALine">One source line.</param>
/// <param name="AInBrace">Carries an open <c>{</c> comment across lines.</param>
/// <param name="AInParen">Carries an open <c>(*</c> comment likewise.</param>
/// <returns>A line of the same length.</returns>
function MaskLineKeepingColumns(const ALine: string; var AInBrace, AInParen: Boolean): string;

/// <summary>Returns <c>ALine</c> with every comment and the CONTENTS of every
/// string literal replaced by blanks, column for column, so a column measured
/// on the raw line lands on the same character of the result. The quotes of a
/// literal are kept; a <c>{</c> or <c>(*</c> comment left open by an earlier
/// line is not known here (each line is masked on its own, as
/// <see cref="ReadEscapesOnLine"/> does).</summary>
/// <param name="ALine">One raw source line.</param>
/// <returns>A string of the same length as <c>ALine</c>.</returns>
/// <remarks>
/// The stage uses it to find the <c>(</c> that encloses a read at a
/// known column, where the compact form of <see cref="StripCommentsAndStrings"/>
/// would have shifted the columns.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.BuilderText.AppendChainRoot (DRagLint.Analysis.BuilderText.pas), DRagLint.Analysis.Purity.IsInstanceVarSection (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.Purity.IsRaiseStatementSite (DRagLint.Analysis.Purity.pas), DRagLint.Analysis.PurityStage.TPurityRun.AccessorOf (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.CollectMemoStatics (DRagLint.Analysis.PurityStage.pas) (+5 more)</para>
/// <para>Calls: DRagLint.Analysis.Purity.MaskLine</para>
/// <para>Returns: MaskLine(ALine, InBrace, InParen, True)</para>
/// <seealso cref="DRagLint.Analysis.Purity.MaskLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MaskLinePreservingColumns(const ALine: string): string;

/// <summary>Classifies one call argument against the caller's own names
/// (spec 3.5, plan ruling 8).</summary>
/// <param name="AArgText">The argument as lexed.</param>
/// <param name="ALocals">Lowercased names of the caller's locals.</param>
/// <param name="AParams">Lowercased parameter name -> 0-based ordinal.</param>
/// <param name="AFields">Lowercased names of the owning class's fields.</param>
/// <param name="AEscaping">Lowercased locals whose value escapes the routine
/// (see <see cref="ReadEscapesOnLine"/>); such a local is never
/// <c>acLocal</c>.</param>
/// <returns>Literal for a number, string, char, hex, <c>nil</c>, <c>True</c>
/// or <c>False</c>; unknown for an address-of. Otherwise the leading
/// identifier decides: <c>Self</c> and a field (with or without a member
/// suffix) are <c>acSelfOrField</c>; a parameter (with or without a suffix)
/// is <c>acParam</c>; a local is <c>acLocal</c> only when it is bare and
/// non-escaping; anything else is <c>acUnknown</c>.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ClassifyName (DRagLint.Analysis.PurityStage.pas)</para>
/// <para>Calls: Copy, Default, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <para>Returns: Default(TArgInfo)</para>
/// <para>Complexity: 21 (cyclomatic, outer body), 43 lines (full implementation)</para>
/// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ClassifyArgument(const AArgText: string; ALocals: TNameSet; AParams: TParamMap;
  AFields: TNameSet; AEscaping: TNameSet): TArgInfo;

/// <summary>Decides whether ONE read of a local at a given column lets its
/// value escape the routine (spec 3.5).</summary>
/// <param name="ALine">The raw source line; comments and string literals are
/// masked internally without moving columns.</param>
/// <param name="AStartCol">1-based column of the read.</param>
/// <param name="ANameLen">Length of the name at <c>AStartCol</c>.</param>
/// <param name="AInsideCallArgs">True when the read sits inside an open
/// parenthesis on this line, i.e. is an argument. Whether an argument of an
/// UNBOUND call escapes is decided by the stage, which knows the binding.</param>
/// <returns>True when the read is right of an <c>:=</c> or is taken by
/// <c>@</c>. A receiver position (the name is followed by <c>.</c>) never
/// escapes.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.CollectEscapes (DRagLint.Analysis.PurityStage.pas)</para>
/// <para>Calls: Copy, DRagLint.Analysis.Purity.MaskLine, System.SysUtils.TrimLeft, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: (I &gt; 0) and (Before[I] = '@')</para>
/// <para>Mutates: AInsideCallArgs (out)</para>
/// <seealso cref="DRagLint.Analysis.Purity.MaskLine"/>
/// <seealso cref="System.SysUtils.TrimLeft"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadEscapesOnLine(const ALine: string; AStartCol, ANameLen: Integer;
  out AInsideCallArgs: Boolean): Boolean;

/// <summary>Folds a callee's summary into its caller's (spec 3.3): global,
/// heap and unknown propagate as they are; self-field writes translate through
/// the receiver's class; each written callee parameter translates through the
/// class of the argument in that position.</summary>
/// <param name="ACallee">The callee's summary.</param>
/// <param name="ACalleeName">Callee name for witness text.</param>
/// <param name="AArgs">Classified arguments in call order; ignored when
/// <c>AArgsKnown</c> is False.</param>
/// <param name="AArgsKnown">False when the argument list was UNLEXABLE; any
/// written callee parameter then makes the caller unknown.</param>
/// <param name="AReceiver">Classified receiver (<c>acUnknown</c> when the call
/// has none or it could not be classified).</param>
/// <param name="ACaller">The caller's summary, joined in place.</param>
/// <param name="AChanged">Set True when <c>ACaller</c> changed.</param>
/// <remarks>
/// Every witness for an unbound or unclassified callee starts with
/// <c>calls </c>; the unbound form contains <c>(unbound</c>.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ApplyUse (DRagLint.Analysis.PurityStage.pas)</para>
/// <para>Calls: DRagLint.Analysis.Purity.TEffectSummary.AddFlag, DRagLint.Analysis.Purity.TEffectSummary.AddParam, DRagLint.Analysis.Purity.TranslateCallee.Calls, DRagLint.Analysis.Purity.TranslateCallee.Through, System.SysUtils.IntToStr/1</para>
/// <para>Complexity: 17 (cyclomatic, outer body), 59 lines (full implementation)</para>
/// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddFlag"/>
/// <seealso cref="DRagLint.Analysis.Purity.TEffectSummary.AddParam"/>
/// <seealso cref="DRagLint.Analysis.Purity.TranslateCallee.Calls"/>
/// <seealso cref="DRagLint.Analysis.Purity.TranslateCallee.Through"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure TranslateCallee(const ACallee: TEffectSummary; const ACalleeName: string;
  const AArgs: TArray<TArgInfo>; AArgsKnown: Boolean; const AReceiver: TArgInfo;
  var ACaller: TEffectSummary; var AChanged: Boolean);

/// <summary>Parses the display string of <c>symbol_facts.mutates_params</c>
/// (written by <c>JoinCappedDisplay</c>, e.g. <c>'AList (var), AReason (out)'</c>)
/// back into bare parameter names.</summary>
/// <param name="AMutatesParams">The stored display string.</param>
/// <param name="ACapped">True when the string carries the <c>(+N more)</c>
/// suffix, i.e. names were dropped by the cap and the list is incomplete.</param>
/// <returns>The names shown, in order, with the <c>(var)</c>/<c>(out)</c>
/// modifier stripped; empty for <c>''</c>.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ApplyFacts (DRagLint.Analysis.PurityStage.pas), DRagLint.V154.ParamModes.ApplyMutates (DRagLint.V154.ParamModes.pas)</para>
/// <para>Calls: Copy, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.StrUtils.EndsText, System.StrUtils.StartsStr, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Returns: Names.ToArray</para>
/// <para>Mutates: ACapped (out)</para>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <seealso cref="System.StrUtils.EndsText"/>
/// <seealso cref="System.StrUtils.StartsStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseMutatedParamNames(const AMutatesParams: string; out ACapped: Boolean): TArray<string>;

/// <summary>True when a routine's parameter is passed BY VALUE with a scalar or string type, so a
/// write to it changes the routine's own copy and the caller never sees it.</summary>
/// <param name="ASignature">The routine's stored signature, e.g. '(const S: string; AIdx: Integer): Boolean'.</param>
/// <param name="AOrdinal">0-based parameter ordinal, counting every name of a shared group.</param>
/// <returns>False for var, out, const, an attributed parameter, an untyped one, an ordinal past
/// the list, and any type not on the built-in list: an alias, class, pointer or array is not
/// judged, so its writes stay reported.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ApplyFacts (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.ClassifyName (DRagLint.Analysis.PurityStage.pas)</para>
/// <para>Calls: Copy, DRagLint.Analysis.Purity.SignatureGroups, Pos, System.StrUtils.MatchText, System.StrUtils.StartsText, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: False; MatchText(TypeName, SCALAR_TYPES)</para>
/// <seealso cref="DRagLint.Analysis.Purity.SignatureGroups"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsByValueScalarParam(const ASignature: string; AOrdinal: Integer): Boolean;

implementation

uses
  System.StrUtils,
  System.Math;


const
  TOKEN_GLOBAL  = 'g';
  TOKEN_HEAP    = 'h';
  TOKEN_SELF    = 's';
  TOKEN_OUTER   = 'o';
  TOKEN_UNKNOWN = '?';
  TOKEN_PARAM   = 'p';

  { Spec 5.3 "survives": intrinsics that never write, plus the cast type names. }
  PURITY_AXIOMS: array[0..58] of string = (
    'exit', 'break', 'continue', 'length', 'high', 'low', 'ord', 'chr', 'succ',
    'pred', 'sizeof', 'assigned', 'abs', 'sqr', 'sqrt', 'odd', 'trunc', 'round',
    'int', 'frac', 'typeinfo', 'default', 'concat', 'slice', 'copy', 'pos',
    'swap', 'addr',
    'integer', 'cardinal', 'byte', 'word', 'shortint', 'smallint', 'longint',
    'longword', 'int64', 'uint64', 'nativeint', 'nativeuint', 'boolean', 'char',
    'ansichar', 'widechar', 'string', 'ansistring', 'widestring',
    'unicodestring', 'shortstring', 'pchar', 'pansichar', 'pwidechar',
    'pointer', 'single', 'double', 'extended', 'currency', 'real', 'comp');

type
  TBuiltinRow = record
    Name: string;
    Code: string;
  end;

const
  { Spec 5.3, second table: intrinsics that WRITE, and what they write. }
  PURITY_BUILTINS: array[0..14] of TBuiltinRow = (
    (Name: 'Inc';       Code: 'p0'),
    (Name: 'Dec';       Code: 'p0'),
    (Name: 'SetLength'; Code: 'p0'),
    (Name: 'Include';   Code: 'p0'),
    (Name: 'Exclude';   Code: 'p0'),
    (Name: 'Delete';    Code: 'p0'),
    (Name: 'FillChar';  Code: 'p0'),
    (Name: 'New';       Code: 'p0'),
    (Name: 'GetMem';    Code: 'p0'),
    (Name: 'Insert';    Code: 'p1'),
    (Name: 'Str';       Code: 'p1'),
    (Name: 'Move';      Code: 'p1'),
    (Name: 'Val';       Code: 'p1,p2'),
    (Name: 'Dispose';   Code: 'h'),
    (Name: 'FreeMem';   Code: 'h'));

  { The writing intrinsics with one fixed argument count; same position in both. }
  FIXED_ARITY_NAMES : array[0..6] of string = ('Insert', 'Delete', 'Include', 'Exclude', 'Move', 'Val', 'FillChar');
  FIXED_ARITY_COUNTS: array[0..6] of Integer = (3, 3, 2, 2, 3, 3, 3);

  MODIFIER_VAR = ' (var)';
  MODIFIER_OUT = ' (out)';
  CAP_MARKER   = '(+';

var
  { Compiled once; TRegEx.IsMatch(Input, Pattern) would recompile per line. }
  RxBegin, RxVarBlock, RxInlineVar, RxWith, RxBareInherited, RxCappedTail: TRegEx;
  { IsInstanceVarSection }
  RxVarSection: TRegEx;
  RxMemberDecl: TRegEx;
  RxTypeHeader: TRegEx;

{ ---------------------------------------------------------------- TEffectSummary }

function TEffectSummary.IsEffectFree: Boolean;
begin
  Result:= (Flags = []) and (Length(Params) = 0);
end;

function TEffectSummary.WritesParam(AOrdinal: Integer): Boolean;
begin
  for var K in Params do
    if K = AOrdinal then Exit(True);
  Result:= False;
end;

function TEffectSummary.Encode: string;
  procedure Add(var AText: string; const AToken: string);
  begin
    if AText <> '' then AText:= AText + ',';
    AText:= AText + AToken;
  end;
begin
  Result:= '';
  if efGlobal in Flags then Add(Result, TOKEN_GLOBAL);
  if efHeap in Flags then Add(Result, TOKEN_HEAP);
  if efSelfFields in Flags then Add(Result, TOKEN_SELF);
  if efOuterFrame in Flags then Add(Result, TOKEN_OUTER);
  for var K in Params do Add(Result, TOKEN_PARAM + IntToStr(K));
  if efUnknown in Flags then Add(Result, TOKEN_UNKNOWN);
end;

class function TEffectSummary.Decode(const AText: string): TEffectSummary;
var
  Tok    : string;
  Ordinal: Integer;
  Changed: Boolean;
begin
  Result:= Default(TEffectSummary);
  Changed:= False;
  for var Raw in AText.Split([',']) do
  begin
    Tok:= LowerCase(Trim(Raw));
    if Tok = '' then Continue;
    if Tok = TOKEN_GLOBAL then Result.AddFlag(efGlobal, '', Changed)
    else if Tok = TOKEN_HEAP then Result.AddFlag(efHeap, '', Changed)
    else if Tok = TOKEN_SELF then Result.AddFlag(efSelfFields, '', Changed)
    else if Tok = TOKEN_OUTER then Result.AddFlag(efOuterFrame, '', Changed)
    else if Tok = TOKEN_UNKNOWN then Result.AddFlag(efUnknown, '', Changed)
    else if (Tok[1] = TOKEN_PARAM) and TryStrToInt(Copy(Tok, 2, MaxInt), Ordinal) and (Ordinal >= 0) then
      Result.AddParam(Ordinal, '', Changed)
    else
      Result.AddFlag(efUnknown, 'unrecognised effect token ' + Raw, Changed);
  end;
end;

procedure TEffectSummary.AddFlag(AFlag: TEffectFlag; const AWitness: string; var AChanged: Boolean);
begin
  if AFlag in Flags then Exit;
  Include(Flags, AFlag);
  if (Witness = '') or (WitnessIsGap and (AFlag in [efGlobal, efSelfFields])) then
  begin
    Witness:= AWitness;
    WitnessIsGap:= AFlag = efUnknown;
  end;
  AChanged:= True;
end;

procedure TEffectSummary.AddParam(AOrdinal: Integer; const AWitness: string; var AChanged: Boolean);
var
  I: Integer;
begin
  I:= 0;
  while (I < Length(Params)) and (Params[I] < AOrdinal) do Inc(I);
  if (I < Length(Params)) and (Params[I] = AOrdinal) then Exit;
  Insert(AOrdinal, Params, I);
  if (Witness = '') or WitnessIsGap then
  begin
    Witness:= AWitness;
    WitnessIsGap:= False;
  end;
  AChanged:= True;
end;

{ ---------------------------------------------------------- axioms / built-ins }

function IsPurityAxiom(const AName: string): Boolean;
begin
  for var Axiom in PURITY_AXIOMS do
    if SameText(AName, Axiom) then Exit(True);
  Result:= False;
end;

function IsIntrinsicReceiver(const AReceiver: string): Boolean;
begin
  Result:= MatchText(Trim(AReceiver), ['', 'System']);
end;

function IntrinsicTakes(const AName: string; ACount: Integer): Boolean;
begin
  var I: Integer:= IndexText(AName, FIXED_ARITY_NAMES);
  Result:= (I < 0) or (FIXED_ARITY_COUNTS[I] = ACount);
end;

function IsReadOnlyFactCall(const AName, AReceiver: string): Boolean;
const
  TS_READ_PREFIX = 'ts_node_';
  TS_READ_NAMES: array[0..6] of string = (
    'ts_tree_root_node', 'ts_tree_language', 'ts_parser_language',
    'ts_tree_cursor_current_node', 'ts_tree_cursor_current_field_name',
    'ts_tree_cursor_current_field_id', 'ts_tree_cursor_current_depth');
  MONITOR_TYPE = 'TMonitor';
begin
  if StartsText(TS_READ_PREFIX, AName) then Exit(True);
  for var N in TS_READ_NAMES do
    if SameText(AName, N) then Exit(True);
  var Rcv: string:= Trim(AReceiver);
  Result:= (SameText(AName, 'Enter') or SameText(AName, 'Exit'))
           and (SameText(Rcv, MONITOR_TYPE) or EndsText('.' + MONITOR_TYPE, Rcv));
end;

function BuiltinSummary(const AName: string; out ASummary: TEffectSummary): Boolean;
begin
  for var Row in PURITY_BUILTINS do
    if SameText(AName, Row.Name) then
    begin
      ASummary:= TEffectSummary.Decode(Row.Code);
      Exit(True);
    end;
  ASummary:= Default(TEffectSummary);
  Result:= False;
end;

{ ------------------------------------------------- raise path / runtime helpers }

const
  { IsRaiseStatementSite: a word that ends the statement before a raise could be met. }
  RAISE_STOP_WORDS: array[0..17] of string = ('begin', 'end', 'then', 'else', 'do', 'try', 'except',
    'finally', 'repeat', 'until', 'of', 'case', 'if', 'while', 'for', 'with', 'exit', 'goto');
  WORD_RAISE = 'raise';
  { IsRuntimeDataHelper: compiler-helper families of unit System that act on the caller's data. }
  RUNTIME_HELPER_PREFIXES: array[0..6] of string = ('_LStr', '_UStr', '_WStr', '_DynArray', '_AddRef',
    '_Intf', '_Var');
  RUNTIME_HELPER_NAMES: array[0..29] of string = ('_CopyArray', '_CopyRecord', '_CopyObject',
    '_FinalizeArray', '_FinalizeRecord', '_InitializeArray', '_InitializeRecord', '_NewAnsiString',
    '_NewUnicodeString', '_NewWideString', '_GetMem', '_FreeMem', '_ReallocMem', 'CopyArray', 'CopyRecord',
    'FinalizeArray', 'FinalizeRecord', 'InitializeArray', 'InitializeRecord', 'DynArraySetLength',
    'DynArrayClear', 'Move', 'MoveChars', 'FillChar', 'UniqueString', 'GetMem', 'FreeMem', 'ReallocMem',
    'AllocMem', 'Finalize');
  RESOURCE_CACHE_NAMES: array[0..2] of string = ('LoadResString', 'FindResourceHInstance',
    'DelayLoadResourceModule');
  RUNTIME_ERROR_NAMES: array[0..5] of string = ('Error', 'ErrorAt', 'RunError', 'RunErrorAt', '_RunError',
    '_Run0Error');
  { IsInstanceVarSection: the optional visibility words before a section keyword. }
  VISIBILITY_PREFIX = '^(strict\s+)?((private|protected|public|published)\s+)?';
  { IsInstanceVarSection: how far up the declaration's section header is looked for. }
  VAR_SECTION_LOOKBACK = 400;
  { LazyBackingRegion: the words its token scan reads. }
  NAME_SELF_LOWER = 'self';
  WORD_CREATE = 'create';
  WORD_BEGIN = 'begin';
  WORD_END = 'end';
  WORD_ELSE = 'else';
  WORD_IF = 'if';
  WORD_THEN = 'then';
  SELF_DOT_TOKENS = 2;   { `self` and `.` }

function IsIdentChar(AC: Char): Boolean;
begin
  Result:= CharInSet(AC, ['a'..'z', 'A'..'Z', '0'..'9', '_']);
end;

function InList(const AName: string; const AList: array of string): Boolean;
begin
  for var S: string in AList do
    if SameText(AName, S) then Exit(True);
  Result:= False;
end;

{ BodyEndsInRaise: a token that ends the statement before it (a ';', a case label's ':', or a keyword). }
function IsStatementBoundary(const AToken: string): Boolean;
begin
  Result:= (AToken = ';') or (AToken = ':') or InList(AToken, RAISE_STOP_WORDS);
end;

function IsRaiseStatementSite(const ALines: TArray<string>; ALine, ACol: Integer): Boolean;  // dl:ok data-clump@88b1 -- REVIEWED 2026-12-23 PURITYRAISE25: (lines, line, col) is the house signature of every per-site source reader here (LexCallArguments, PrecededByInherited ...); a record for it would be one more type for no reader
begin
  Result:= False;
  if (ALine < 1) or (ALine > Length(ALines)) then Exit;
  for var L: Integer:= ALine downto Max(1, ALine - CMaxArgListLines) do
  begin
    var M: string:= LowerCase(MaskLinePreservingColumns(ALines[L - 1]));
    if L = ALine then M:= Copy(M, 1, ACol - 1);
    var P: Integer:= Length(M);
    while P >= 1 do
    begin
      if M[P] = ';' then Exit(False);
      if (M[P] = '=') and (P > 1) and (M[P - 1] = ':') then Exit(False);
      if IsIdentChar(M[P]) then
      begin
        var E: Integer:= P;
        while (P >= 1) and IsIdentChar(M[P]) do Dec(P);
        var W: string:= Copy(M, P + 1, E - P);
        if W = WORD_RAISE then Exit(True);
        if InList(W, RAISE_STOP_WORDS) then Exit(False);
        Continue;
      end;
      Dec(P);
    end;
  end;
end;

function BodyEndsInRaise(const ALines: TArray<string>; AImplStart, AImplEnd: Integer): Boolean;
var
  Toks: TList<string>;
begin
  Result:= False;
  if (AImplStart < 1) or (AImplEnd > Length(ALines)) or (AImplEnd < AImplStart) then Exit;
  Toks:= TList<string>.Create;
  try
    var InBrace: Boolean:= False;
    var InParen: Boolean:= False;
    for var L: Integer:= AImplStart to AImplEnd do
    begin
      var M: string:= LowerCase(StripCommentsAndStrings(ALines[L - 1], InBrace, InParen));
      var P: Integer:= 1;
      while P <= Length(M) do
      begin
        if IsIdentChar(M[P]) then
        begin
          var S: Integer:= P;
          while (P <= Length(M)) and IsIdentChar(M[P]) do Inc(P);
          Toks.Add(Copy(M, S, P - S));
          Continue;
        end;
        if CharInSet(M[P], [';', ':']) then Toks.Add(M[P]);
        Inc(P);
      end;
    end;
    if Toks.Contains('exit') then Exit;
    var E: Integer:= Toks.LastIndexOf('end');
    if E < 1 then Exit;
    { The statement before the closing `end`: back to the last `;` or `begin`. }
    var Last: Integer:= E - 1;
    while (Last >= 0) and (Toks[Last] = ';') do Dec(Last);
    var B: Integer:= Last;
    while (B >= 0) and not IsStatementBoundary(Toks[B]) do Dec(B);
    Result:= (B >= 0) and (B < Last) and ((Toks[B] = ';') or (Toks[B] = 'begin')) and (Toks[B + 1] = WORD_RAISE);
  finally
    Toks.Free;
  end;
end;

function IsRuntimeDataHelper(const AName: string): Boolean;
begin
  for var Pre: string in RUNTIME_HELPER_PREFIXES do
    if StartsText(Pre, AName) then Exit(True);
  Result:= InList(AName, RUNTIME_HELPER_NAMES);
end;

function IsResourceCacheRoutine(const AName: string): Boolean;
begin
  Result:= InList(AName, RESOURCE_CACHE_NAMES);
end;

function IsPlainBoolToStr(const AQualifiedName: string; const AArgs: TArray<string>): Boolean;
begin
  Result:= SameText(AQualifiedName, 'System.SysUtils.BoolToStr') and
    ((Length(AArgs) = 1) or ((Length(AArgs) = 2) and SameText(Trim(AArgs[1]), 'False')));
end;

function IsRuntimeErrorRoutine(const AName: string): Boolean;
begin
  Result:= InList(AName, RUNTIME_ERROR_NAMES);
end;

function IsInstanceVarSection(const ALines: TArray<string>; ADeclLine: Integer): Boolean;
begin
  Result:= False;
  if (ADeclLine < 1) or (ADeclLine > Length(ALines)) then Exit;
  for var L: Integer:= ADeclLine downto Max(1, ADeclLine - VAR_SECTION_LOOKBACK) do
  begin
    var T: string:= Trim(LowerCase(MaskLinePreservingColumns(ALines[L - 1])));
    if T = '' then Continue;
    var M: TMatch:= RxVarSection.Match(T);
    if M.Success then Exit(M.Groups[4].Value = '');
    if RxMemberDecl.IsMatch(T) or RxTypeHeader.IsMatch(T) then
      Exit(False);
  end;
end;

type
  { LazyBackingRegion: one token of a masked routine body and its 1-based line. }
  TLazyTok = record
    Text: string;
    Line: Integer;
  end;

{ LazyBackingRegion: the tokens of lines AFrom..ATo, comments and strings masked. An identifier is lowercased,
  `:=` is one token, every other non-blank character is a token of its own. }
function LazyTokens(const ALines: TArray<string>; AFrom, ATo: Integer): TArray<TLazyTok>;
var
  Toks: TList<TLazyTok>;
  T   : TLazyTok;
begin
  Toks:= TList<TLazyTok>.Create;
  try
    var InBrace: Boolean:= False;
    var InParen: Boolean:= False;
    for var L: Integer:= AFrom to ATo do
    begin
      var M: string:= LowerCase(StripCommentsAndStrings(ALines[L - 1], InBrace, InParen));
      var P: Integer:= 1;
      while P <= Length(M) do
      begin
        T.Line:= L;
        var S: Integer:= P;
        if IsIdentChar(M[P]) then
        begin
          while (P <= Length(M)) and IsIdentChar(M[P]) do Inc(P);
        end
        else if (P < Length(M)) and (M[P] = ':') and (M[P + 1] = '=') then P:= P + Length(':=')
        else Inc(P);
        T.Text:= Copy(M, S, P - S);
        if T.Text > ' ' then Toks.Add(T);
      end;
    end;
    Result:= Toks.ToArray;
  finally
    Toks.Free;
  end;
end;

{ LazyBackingRegion: True when ATok[AI] is the field AKey itself -- bare, or as `Self.<field>` -- not a member of
  another object (`Other.FX`). }
function IsFieldTok(const ATok: TArray<TLazyTok>; AI: Integer; const AKey: string): Boolean;
begin
  if (AI < 0) or (AI > High(ATok)) or not SameText(ATok[AI].Text, AKey) then Exit(False);
  Result:= (AI = 0) or not SameText(ATok[AI - 1].Text, '.') or ((AI >= 2) and SameText(ATok[AI - 2].Text, NAME_SELF_LOWER));
end;

{ LazyBackingRegion: the condition tokens ATok[AFrom..ATo] test AKey for nil, `Self.` dropped. }
function IsNilTestOf(const ATok: TArray<TLazyTok>; AFrom, ATo: Integer; const AKey: string): Boolean;
begin
  var LastIdx: Integer:= Min(ATo, High(ATok));
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    var I: Integer:= Max(AFrom, 0);
    while I <= LastIdx do
    begin
      if SameText(ATok[I].Text, NAME_SELF_LOWER) and (I < LastIdx) and SameText(ATok[I + 1].Text, '.') then Inc(I)
      else Sb.Append(ATok[I].Text).Append(' ');
      Inc(I);
    end;
    Result:= MatchStr(Trim(Sb.ToString), [AKey + ' = nil', 'nil = ' + AKey, '( ' + AKey + ' = nil )',
      'not assigned ( ' + AKey + ' )', 'not ( assigned ( ' + AKey + ' ) )']);
  finally
    Sb.Free;
  end;
end;

{ IsCtorCall: the index just past the generic argument list that opens at ATok[AI] (`<` .. `>`, nested); AI itself
  when no list opens there; -1 when it does not close by AHi. }
function SkipGenericArgs(const ATok: TArray<TLazyTok>; AI, AHi: Integer): Integer;
begin
  if (AI > AHi) or not SameText(ATok[AI].Text, '<') then Exit(AI);
  var Depth: Integer:= 0;
  var I: Integer:= AI;
  repeat
    if SameText(ATok[I].Text, '<') then Inc(Depth)
    else if SameText(ATok[I].Text, '>') then Dec(Depth);
    Inc(I);
  until (Depth = 0) or (I > AHi);
  Result:= if Depth = 0 then I else -1;
end;

{ LazyBackingRegion: ATok[AFrom..ATo] is a constructor call -- an identifier chain (generic arguments allowed)
  that ends in `create`, then at most one balanced argument list. }
function IsCtorCall(const ATok: TArray<TLazyTok>; AFrom, ATo: Integer): Boolean;  // dl:ok data-clump@0cf4 -- REVIEWED 2026-12-23 INT25: (tokens, from, to) is the house shape of the token-range predicates here; a record would be one more type for no reader
begin
  Result:= False;
  var LastIdx: Integer:= Min(ATo, High(ATok));
  var I: Integer:= Max(AFrom, 0);
  var Idents: Integer:= 0;
  var Last: string:= '';
  var More: Boolean:= True;
  while More and (I <= LastIdx) and IsIdentChar(ATok[I].Text[1]) do
  begin
    Inc(Idents);
    Last:= ATok[I].Text;
    I:= SkipGenericArgs(ATok, I + 1, LastIdx);
    if I < 0 then Exit;
    More:= (I <= LastIdx) and SameText(ATok[I].Text, '.');
    if More then Inc(I);
  end;
  if (Idents < 2) or not SameText(Last, WORD_CREATE) then Exit;
  if I > LastIdx then Exit(True);
  if not SameText(ATok[I].Text, '(') then Exit;
  var Depth: Integer:= 0;
  while I <= LastIdx do
  begin
    if SameText(ATok[I].Text, '(') then Inc(Depth)
    else if SameText(ATok[I].Text, ')') then Dec(Depth);
    if Depth = 0 then Exit(I = LastIdx);
    Inc(I);
  end;
end;

{ GuardedStatementEnd: the index of the `end` that closes the `begin` at ATok[AStart] (nesting begin / case / try /
  asm); -1 when it does not close or an `else` follows it. }
function BlockEnd(const ATok: TArray<TLazyTok>; AStart: Integer): Integer;
begin
  Result:= -1;
  var Depth: Integer:= 0;
  for var I: Integer:= Max(AStart, 0) to High(ATok) do
  begin
    if MatchStr(ATok[I].Text, [WORD_BEGIN, 'case', 'try', 'asm']) then Inc(Depth)
    else if SameText(ATok[I].Text, WORD_END) then Dec(Depth);
    if Depth = 0 then
    begin
      if (I < High(ATok)) and SameText(ATok[I + 1].Text, WORD_ELSE) then Exit(-1);
      Exit(I);
    end;
  end;
end;

{ LazyBackingRegion: the index of the last token of the statement starting at ATok[AStart]: a `begin` .. `end` block
  (BlockEnd), or one statement up to its `;`, `else` or `end` at paren depth 0. -1 when the statement runs off the
  range or is followed by `else`. }
function GuardedStatementEnd(const ATok: TArray<TLazyTok>; AStart: Integer): Integer;
begin
  if (AStart < 0) or (AStart > High(ATok)) then Exit(-1);
  if SameText(ATok[AStart].Text, WORD_BEGIN) then Exit(BlockEnd(ATok, AStart));
  Result:= -1;
  var Paren: Integer:= 0;
  for var I: Integer:= AStart to High(ATok) do
  begin
    if SameText(ATok[I].Text, '(') then Inc(Paren)
    else if SameText(ATok[I].Text, ')') then Dec(Paren)
    else if (Paren = 0) and MatchStr(ATok[I].Text, [';', WORD_ELSE, WORD_END]) then
      Exit(if SameText(ATok[I].Text, WORD_ELSE) or (I = AStart) then -1 else I - 1);
  end;
end;

type
  { LazyBackingRegion: the token indexes of the nil guard (its `if`) and of the first and last token of the statement
    it guards. }
  TLazyGuard = record
    GuardAt: Integer;
    First  : Integer;
    Last   : Integer;
  end;

{ LazyBackingRegion: the one `if` that tests AKey for nil (IsNilTestOf) and the statement it guards. False when there
  is none, when there are two, or when the guarded statement is not closed. }
function FindLazyGuard(const ATok: TArray<TLazyTok>; const AKey: string; out AGuard: TLazyGuard): Boolean;
begin
  AGuard.GuardAt:= -1;
  AGuard.First:= -1;
  AGuard.Last:= -1;
  for var I: Integer:= 0 to High(ATok) do
  begin
    var J: Integer:= I + 1;
    if SameText(ATok[I].Text, WORD_IF) then
      while (J <= High(ATok)) and not SameText(ATok[J].Text, WORD_THEN) do Inc(J);
    if SameText(ATok[I].Text, WORD_IF) and (J <= High(ATok)) and IsNilTestOf(ATok, I + 1, J - 1, AKey) then
    begin
      if AGuard.GuardAt >= 0 then Exit(False);   { a second guard of the same field: not this shape }
      AGuard.GuardAt:= I;
      AGuard.First:= J + 1;
      AGuard.Last:= GuardedStatementEnd(ATok, AGuard.First);
      if AGuard.Last < 0 then Exit(False);
    end;
  end;
  Result:= AGuard.GuardAt >= 0;
end;

{ LazyBackingRegion: the lines of the guarded block hold the guard, the block and its closing `;` only. }
function BlockOwnsItsLines(const ATok: TArray<TLazyTok>; const AGuard: TLazyGuard): Boolean;
begin
  var FirstLine: Integer:= ATok[AGuard.First].Line;
  var LastLine: Integer:= ATok[AGuard.Last].Line;
  for var I: Integer:= 0 to High(ATok) do
  begin
    var Own: Boolean:= InRange(I, AGuard.GuardAt, AGuard.Last) or ((I = AGuard.Last + 1) and SameText(ATok[I].Text, ';'));
    if (not Own) and InRange(ATok[I].Line, FirstLine, LastLine) then Exit(False);
  end;
  Result:= True;
end;

{ LazyBackingRegion: the index just past the right-hand side of the assignment whose `:=` is ATok[AAssign] -- its
  `;` at paren depth 0, or the block's closing `end` when the last statement has no `;`. }
function RhsEnd(const ATok: TArray<TLazyTok>; AAssign: Integer; const AGuard: TLazyGuard): Integer;
begin
  Result:= AAssign + 1;
  var Last: Integer:= Min(AGuard.Last, High(ATok));
  var Paren: Integer:= 0;
  while (Result <= Last) and not ((Paren = 0) and SameText(ATok[Result].Text, ';')) do
  begin
    if SameText(ATok[Result].Text, '(') then Inc(Paren)
    else if SameText(ATok[Result].Text, ')') then Dec(Paren);
    Inc(Result);
  end;
  if (Last >= 0) and (Result - 1 = Last) and InRange(AGuard.First, 0, Last) and SameText(ATok[Last].Text, WORD_END) and
     SameText(ATok[AGuard.First].Text, WORD_BEGIN) then
    Dec(Result);
end;

{ LazyBackingRegion: every use of AKey fits the shape -- each assignment inside the guarded block assigns a
  constructor call, none outside it, and outside the block and its guard the field is never an argument, under @ or
  with. AWrites counts the assignments. }
function FieldUsesAreLazy(const ATok: TArray<TLazyTok>; const AKey: string; const AGuard: TLazyGuard;  // dl:ok data-clump@db79 -- REVIEWED 2026-12-23 INT25: (tokens, key, guard) is the house shape of the lazy / memo block predicates; a record would be one more type for no reader
  out AWrites: Integer): Boolean;
begin
  AWrites:= 0;
  for var I: Integer:= 0 to High(ATok) do
    if IsFieldTok(ATok, I, AKey) then
    begin
      var Inside: Boolean:= InRange(I, AGuard.First, AGuard.Last);
      if (I < High(ATok)) and SameText(ATok[I + 1].Text, ':=') then
      begin
        if not (Inside and IsCtorCall(ATok, I + 2, RhsEnd(ATok, I + 1, AGuard) - 1)) then Exit(False);
        Inc(AWrites);
      end
      else if not (Inside or InRange(I, AGuard.GuardAt + 1, AGuard.First - 1)) then
      begin
        var P: Integer:= I - 1;
        if (P >= 1) and SameText(ATok[P].Text, '.') then P:= P - SELF_DOT_TOKENS;   { the token before `Self.` }
        if (P >= 0) and MatchStr(ATok[P].Text, ['(', ',', '@', 'with', '[']) then Exit(False);
      end;
    end;
  Result:= True;
end;

{ MemoSentinelRegion: the index of the last token of the right-hand side whose `:=` is ATok[AAssign] -- before the
  `;`, `end` or statement `else` that ends it (an inline if owns its `else`), never past ALast. }
function MemoRhsLast(const ATok: TArray<TLazyTok>; AAssign, ALast: Integer): Integer;
begin
  var Paren: Integer:= 0;
  var OpenIfs: Integer:= 0;
  var Last: Integer:= Min(ALast, High(ATok));
  var I: Integer:= AAssign + 1;
  while I <= Last do
  begin
    var T: string:= ATok[I].Text;
    if T = '(' then Inc(Paren)
    else if T = ')' then Dec(Paren)
    else if T = WORD_IF then Inc(OpenIfs)
    else if (T = WORD_ELSE) and (OpenIfs > 0) then Dec(OpenIfs)
    else if (Paren = 0) and MatchStr(T, [';', WORD_ELSE, WORD_END]) then Break;
    Inc(I);
  end;
  Result:= I - 1;
end;

{ PURITYCACHE26: the texts of ATok[AFrom..ATo], each followed by a blank. }
function TokenText(const ATok: TArray<TLazyTok>; AFrom, ATo: Integer): string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= Max(AFrom, 0) to Min(ATo, High(ATok)) do Sb.Append(ATok[I].Text).Append(' ');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ PURITYCACHE26: the routine whose tokens start with its header is a function without parameters. }
function IsParameterlessFunction(const ATok: TArray<TLazyTok>): Boolean;
begin
  var I: Integer:= 0;
  while (I <= High(ATok)) and not MatchStr(ATok[I].Text, ['(', ':', ';']) do Inc(I);
  Result:= (I <= High(ATok)) and SameText(ATok[I].Text, ':') and
    MatchStr(ATok[if SameText(ATok[0].Text, 'class') then 1 else 0].Text, ['function']);
end;

{ LazyBackingRegion, early-exit spelling: the index of AKey's one creation behind the guard that ends at
  ATok[AGuardEnd]; -1 when AKey is used before it, assigned again, or not created by a constructor call in a plain
  statement of the body on a later line. }
function EarlyExitCreation(const ATok: TArray<TLazyTok>; AGuardEnd: Integer; const AKey: string): Integer;
begin
  Result:= -1;
  var Depth: Integer:= 1;
  for var I: Integer:= AGuardEnd + 1 to High(ATok) do
  begin
    if MatchStr(ATok[I].Text, [WORD_BEGIN, 'case', 'try', 'asm', 'repeat']) then Inc(Depth)
    else if MatchStr(ATok[I].Text, [WORD_END, 'until']) then Dec(Depth);
    if (Depth = 0) and (Result < 0) then Exit;   { the guard was a nested routine's }
    if not IsFieldTok(ATok, I, AKey) then Continue;
    var IsWrite: Boolean:= (I < High(ATok)) and SameText(ATok[I + 1].Text, ':=');
    if not (IsWrite xor (Result >= 0)) then Exit(-1);
    if IsWrite then
    begin
      var Before: Integer:= if SameText(ATok[I - 1].Text, '.') then I - SELF_DOT_TOKENS - 1 else I - 1;
      if (Depth <> 1) or not SameText(ATok[Before].Text, ';') or (ATok[I].Line <= ATok[AGuardEnd].Line) or
         not IsCtorCall(ATok, I + 2, MemoRhsLast(ATok, I + 1, High(ATok))) then Exit;
      Result:= I;
    end;
  end;
end;

{ LazyBackingRegion, early-exit spelling (PURITYCACHE26): `if FX <> nil then Exit(FX); FX:= TX.Create; ..` in a function
  without parameters. The index of the creation, -1 when the routine has another shape. }
function EarlyExitCreationAt(const ATok: TArray<TLazyTok>; const AKey: string): Integer;
begin
  if not IsParameterlessFunction(ATok) then Exit(-1);
  var Body: Integer:= 0;
  while (Body <= High(ATok)) and not SameText(ATok[Body].Text, WORD_BEGIN) do Inc(Body);
  var GuardEnd: Integer:= Body + 1;
  while (GuardEnd <= High(ATok)) and not SameText(ATok[GuardEnd].Text, ';') do Inc(GuardEnd);
  var Guard: string:= TokenText(ATok, Body + 1, GuardEnd).Replace(NAME_SELF_LOWER + ' . ', '');
  var Hit: string:= ' then exit ( ' + AKey + ' ) ; ';
  Result:= if MatchStr(Guard, ['if ' + AKey + ' < > nil' + Hit, 'if assigned ( ' + AKey + ' )' + Hit]) then
    EarlyExitCreation(ATok, GuardEnd, AKey) else -1;
end;
function LazyBackingRegion(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AField: string;
  out AFirstLine, ALastLine: Integer): Boolean;
begin
  Result:= False;
  AFirstLine:= 0;
  ALastLine:= 0;
  if (AImplStart < 1) or (AImplEnd > Length(ALines)) or (AImplEnd < AImplStart) or (AField = '') then Exit;
  var Key: string:= LowerCase(AField);
  if StartsStr(NAME_SELF_LOWER + '.', Key) then Key:= Copy(Key, Length(NAME_SELF_LOWER + '.') + 1, MaxInt);
  var Tok: TArray<TLazyTok>:= LazyTokens(ALines, AImplStart, AImplEnd);
  var Guard: TLazyGuard;
  var Writes: Integer;
  if not FindLazyGuard(Tok, Key, Guard) then
  begin
    var CreateAt: Integer:= EarlyExitCreationAt(Tok, Key);
    if CreateAt < 0 then Exit;
    AFirstLine:= Tok[CreateAt].Line;
    ALastLine:= AImplEnd;
    Exit(True);
  end;
  AFirstLine:= Tok[Guard.First].Line;
  ALastLine:= Tok[Guard.Last].Line;
  Result:= BlockOwnsItsLines(Tok, Guard) and FieldUsesAreLazy(Tok, Key, Guard, Writes) and (Writes > 0);
end;

type
  { MemoSentinelRegion: which sentinel the guard tests -- a scalar 'unknown' value (`< 0`, `= -1`, `= <constant>`)
    or a tried flag (`not V`). }
  { mskProbe (PURITYCACHE26): V = 0 or V <> N, judged by IsAnswerCache too. }
  TMemoSentinelKind = (mskNone, mskScalar, mskTried, mskProbe);
  TMemoSentinelKinds = set of TMemoSentinelKind;

{ MemoSentinelRegion: the unit declares AName as an untyped constant (a line `AName = ..`); a typed constant or a
  variable with an initial value (`AName: T = ..`) does not count. }
function IsUnitConstant(const ALines: TArray<string>; const AName: string): Boolean;
begin
  var Rx: TRegEx:= TRegEx.Create('^\s*' + AName + '\s*=', [roIgnoreCase]);
  for var L: string in ALines do
    if Rx.IsMatch(L) then Exit(True);
  Result:= False;
end;

{ MemoSentinelRegion: the condition tokens AParts read `AKey = C`, C an identifier (not AKey, not a number) the unit
  declares as an untyped constant. }
function IsConstantSentinel(const ALines: TArray<string>; const AParts: TArray<string>; const AKey: string): Boolean;
const
  CKeyEqConst = 3;   { `key`, `=`, `constant` }
begin
  if (Length(AParts) <> CKeyEqConst) or (AParts[0] <> AKey) or (AParts[1] <> '=') then Exit(False);
  var C: string:= AParts[2];
  Result:= (C <> AKey) and IsIdentChar(C[1]) and not CharInSet(C[1], ['0'..'9']) and IsUnitConstant(ALines, C);
end;

{ MemoSentinelRegion: the condition tokens ATok[AFrom..ATo] test AKey for its 'not yet computed' sentinel, `Self.`
  dropped: `K < 0`, `K = -1`, `K <= -1`, `K = <unit constant>` (scalar) or `not K` (tried flag), optionally
  parenthesised; or the weaker tests of PURITYCACHE26, `K = 0` and `K <> <number>` (probe). }
function SentinelTestOf(const ALines: TArray<string>; const ATok: TArray<TLazyTok>; AFrom, ATo: Integer;
  const AKey: string): TMemoSentinelKind;
begin
  Result:= mskNone;
  var Parts: TArray<string>:= nil;
  var LastIdx: Integer:= Min(ATo, High(ATok));
  var I: Integer:= Max(AFrom, 0);
  while I <= LastIdx do
  begin
    if SameText(ATok[I].Text, NAME_SELF_LOWER) and (I < LastIdx) and SameText(ATok[I + 1].Text, '.') then Inc(I)
    else Parts:= Parts + [ATok[I].Text];
    Inc(I);
  end;
  if (Length(Parts) >= 2) and (Parts[0] = '(') and (Parts[High(Parts)] = ')') then
    Parts:= Copy(Parts, 1, Length(Parts) - 2);
  var S: string:= string.Join(' ', Parts);
  if MatchStr(S, [AKey + ' < 0', AKey + ' = - 1', AKey + ' <= - 1']) then Exit(mskScalar);
  if MatchStr(S, ['not ' + AKey, 'not ( ' + AKey + ' )']) then Exit(mskTried);
  if TRegEx.IsMatch(S, '^' + AKey + ' (= 0|< > \d+)$') then Exit(mskProbe);
  if IsConstantSentinel(ALines, Parts, AKey) then Result:= mskScalar;
end;

{ MemoSentinelRegion: the index of the last token of the one statement starting at ATok[AStart] (a `begin` .. `end`
  block goes to BlockEnd). An `if` inside it (an inline if expression or a nested if statement) owns the next
  `else`; an `else` with no open `if` belongs to the guard and refuses (-1), as does a statement that runs off. }
function MemoStatementEnd(const ATok: TArray<TLazyTok>; AStart: Integer): Integer;
begin
  if (AStart < 0) or (AStart > High(ATok)) then Exit(-1);
  if SameText(ATok[AStart].Text, WORD_BEGIN) then Exit(BlockEnd(ATok, AStart));
  Result:= -1;
  var Paren: Integer:= 0;
  var OpenIfs: Integer:= 0;
  for var I: Integer:= AStart to High(ATok) do
  begin
    var T: string:= ATok[I].Text;
    if T = '(' then Inc(Paren)
    else if T = ')' then Dec(Paren)
    else if T = WORD_IF then Inc(OpenIfs)
    else if (T = WORD_ELSE) and (OpenIfs > 0) then Dec(OpenIfs)
    else if (Paren = 0) and MatchStr(T, [';', WORD_ELSE, WORD_END]) then
      Exit(if (T = WORD_ELSE) or (I = AStart) then -1 else I - 1);
  end;
end;

{ MemoSentinelRegion: the one `if` that tests AKey for a sentinel of the AWanted kinds and the statement it guards.
  mskNone when there is none, two, or the statement is not closed. }
function FindSentinelGuard(const ALines: TArray<string>; const ATok: TArray<TLazyTok>; const AKey: string;
  AWanted: TMemoSentinelKinds; out AGuard: TLazyGuard): TMemoSentinelKind;
begin
  Result:= mskNone;
  AGuard.GuardAt:= -1;
  AGuard.First:= -1;
  AGuard.Last:= -1;
  for var I: Integer:= 0 to High(ATok) do
  begin
    var J: Integer:= I + 1;
    if SameText(ATok[I].Text, WORD_IF) then
      while (J <= High(ATok)) and not SameText(ATok[J].Text, WORD_THEN) do Inc(J);
    var Kind: TMemoSentinelKind:= if SameText(ATok[I].Text, WORD_IF) and (J <= High(ATok)) then
      SentinelTestOf(ALines, ATok, I + 1, J - 1, AKey) else mskNone;
    if Kind not in AWanted then Continue;
    if AGuard.GuardAt >= 0 then Exit(mskNone);   { a second guard of the same variable: not this shape }
    AGuard.GuardAt:= I;
    AGuard.First:= J + 1;
    AGuard.Last:= MemoStatementEnd(ATok, AGuard.First);
    if AGuard.Last < 0 then Exit(mskNone);
    Result:= Kind;
  end;
end;

{ MemoSentinelRegion / AssignedOnlyInRegion: True when the use of AKey at ATok[AI] (not an assignment target) could
  write it behind the scan's back: an argument (a var parameter), under @, with or an index bracket. }
function IsEscapingUse(const ATok: TArray<TLazyTok>; AI: Integer): Boolean;
begin
  var P: Integer:= AI - 1;
  if (P < 0) or (P > High(ATok)) then Exit(False);
  if (P >= SELF_DOT_TOKENS) and SameText(ATok[P].Text, '.') then P:= P - SELF_DOT_TOKENS;   { the token before `Self.` }
  Result:= MatchStr(ATok[P].Text, ['(', ',', '@', 'with', '[']);
end;

{ MemoSentinelRegion: every use of AKey fits the memo -- each assignment lies inside the guarded statement, a scalar
  one's right-hand side never reads AKey, a tried flag is only ever set to True; AKey is never an argument, under @,
  with or an index bracket outside the guard condition. AWrites counts the assignments. }
function VarUsesAreMemo(const ATok: TArray<TLazyTok>; const AKey: string; const AGuard: TLazyGuard;
  AKind: TMemoSentinelKind; out AWrites: Integer): Boolean;
begin
  AWrites:= 0;
  for var I: Integer:= 0 to High(ATok) do
  begin
    if not IsFieldTok(ATok, I, AKey) then Continue;
    if InRange(I, AGuard.GuardAt + 1, AGuard.First - 1) then Continue;   { the guard condition itself }
    if (I < High(ATok)) and SameText(ATok[I + 1].Text, ':=') then
    begin
      if not InRange(I, AGuard.First, AGuard.Last) then Exit(False);
      var RLast: Integer:= MemoRhsLast(ATok, I + 1, AGuard.Last);
      if RLast < I + 2 then Exit(False);
      if AKind = mskTried then
      begin
        if (RLast <> I + 2) or not SameText(ATok[I + 2].Text, 'true') then Exit(False);
      end
      else
        for var R: Integer:= I + 2 to RLast do
          if IsFieldTok(ATok, R, AKey) then Exit(False);
      Inc(AWrites);
    end
    else if IsEscapingUse(ATok, I) then Exit(False);
  end;
  Result:= True;
end;

{ IsAnswerCache: the read of the cache variable at ATok[AI] is the routine's answer: `Result:= V` or `Result:= V`
  compared with a number. }
function IsAnswerRead(const ATok: TArray<TLazyTok>; AI: Integer): Boolean;
const
  CAnswer    = '^result := ((= |> |< |< > |> = |< = )\d+ )?(;|end )';
  CMaxTokens = 4;   { `>`, `=`, the number, `;` }
begin
  var S: Integer:= if (AI > 0) and SameText(ATok[AI - 1].Text, '.') then AI - SELF_DOT_TOKENS else AI;
  Result:= TRegEx.IsMatch(TokenText(ATok, S - 2, S - 1) + TokenText(ATok, AI + 1, AI + CMaxTokens), CAnswer);
end;

{ IsAnswerCache: the text is one number, a sign allowed. }
function IsNumberText(const AText: string): Boolean;
begin
  var N: Int64;
  Result:= TryStrToInt64(AText.Replace(' ', ''), N);
end;

{ MemoSentinelRegion, mskProbe: AKey caches the routine's own answer. The routine is a function without parameters (a
  value that depends on an argument is state, not a cache); outside the guard and its block every use of AKey is the
  answer (IsAnswerRead), at least one; and the block stores a computed value or two different numbers -- one fixed
  number is a latch (`if FOpen = 0 then FOpen:= 1`), a change of state. }
function IsAnswerCache(const ATok: TArray<TLazyTok>; const AKey: string; const AGuard: TLazyGuard): Boolean;
begin
  if not IsParameterlessFunction(ATok) then Exit(False);
  var Answers : Boolean:= False;
  var Computed: Boolean:= False;
  var Number  : string:= '';
  for var I: Integer:= 0 to High(ATok) do
  begin
    var Used: Boolean:= IsFieldTok(ATok, I, AKey) and not InRange(I, AGuard.GuardAt, AGuard.First - 1);
    if Used and not InRange(I, AGuard.First, AGuard.Last) then
    begin
      if not IsAnswerRead(ATok, I) then Exit(False);
      Answers:= True;
    end
    else if Used and (I < High(ATok)) and SameText(ATok[I + 1].Text, ':=') then
    begin
      var Rhs: string:= TokenText(ATok, I + 2, MemoRhsLast(ATok, I + 1, AGuard.Last));
      Computed:= Computed or not IsNumberText(Rhs) or ((Number <> '') and (Number <> Rhs));
      Number:= Rhs;
    end;
  end;
  Result:= Answers and Computed;
end;
function MemoSentinelRegion(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AVar: string;
  out AFirstLine, ALastLine: Integer; out ATriedFlag: Boolean): Boolean;
begin
  Result:= False;
  AFirstLine:= 0;
  ALastLine:= 0;
  ATriedFlag:= False;
  if (AImplStart < 1) or (AImplEnd > Length(ALines)) or (AImplEnd < AImplStart) or (AVar = '') then Exit;
  var Key: string:= LowerCase(AVar);
  if StartsStr(NAME_SELF_LOWER + '.', Key) then Key:= Copy(Key, Length(NAME_SELF_LOWER + '.') + 1, MaxInt);
  var Tok: TArray<TLazyTok>:= LazyTokens(ALines, AImplStart, AImplEnd);
  var Guard: TLazyGuard;
  var Kind: TMemoSentinelKind:= FindSentinelGuard(ALines, Tok, Key, [mskScalar, mskTried], Guard);
  if Kind = mskNone then Kind:= FindSentinelGuard(ALines, Tok, Key, [mskProbe], Guard);
  if (Kind = mskNone) or ((Kind = mskProbe) and not IsAnswerCache(Tok, Key, Guard)) then Exit;
  var Writes: Integer;
  if not (BlockOwnsItsLines(Tok, Guard) and VarUsesAreMemo(Tok, Key, Guard, Kind, Writes) and (Writes > 0)) then Exit;
  AFirstLine:= Tok[Guard.First].Line;
  ALastLine:= Tok[Guard.Last].Line;
  ATriedFlag:= Kind = mskTried;
  Result:= True;
end;

function AssignedOnlyInRegion(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AVar: string;  // dl:ok data-clump@d959 -- REVIEWED 2026-12-23 PURITYMEMO25: (lines, impl range) is the house signature of the body readers here (LazyBackingRegion, BodyEndsInRaise, ScanRoutineBody), deliberately
  AFirstLine, ALastLine: Integer): Boolean;
begin
  Result:= False;
  if (AImplStart < 1) or (AImplEnd > Length(ALines)) or (AImplEnd < AImplStart) or (AVar = '') then Exit;
  var Key: string:= LowerCase(AVar);
  if StartsStr(NAME_SELF_LOWER + '.', Key) then Key:= Copy(Key, Length(NAME_SELF_LOWER + '.') + 1, MaxInt);
  var Tok: TArray<TLazyTok>:= LazyTokens(ALines, AImplStart, AImplEnd);
  var Writes: Integer:= 0;
  for var I: Integer:= 0 to High(Tok) do
  begin
    if not IsFieldTok(Tok, I, Key) then Continue;
    if (I < High(Tok)) and SameText(Tok[I + 1].Text, ':=') then
    begin
      if not InRange(Tok[I].Line, AFirstLine, ALastLine) then Exit;
      Inc(Writes);
    end
    else if IsEscapingUse(Tok, I) then Exit;
  end;
  Result:= Writes > 0;
end;

{ IsLazyImportBinding: the right-hand side that starts at ATok[AFrom] is GetProcAddress(M, 'literal') and nothing more.
  A masked string literal leaves its two quotes, a token each. }
function IsProcAddressOfLiteral(const ATok: TArray<TLazyTok>; AFrom: Integer): Boolean;
const
  CRhs = '^getprocaddress \( (getmodulehandle[aw]? \( ('' ''|[a-z_]\w*) \)|[a-z_]\w*) , '' '' \) $';
begin
  var Last: Integer:= AFrom;
  while (Last <= High(ATok)) and not MatchStr(ATok[Last].Text, [';', WORD_ELSE, WORD_END]) do Inc(Last);
  Result:= TRegEx.IsMatch(TokenText(ATok, AFrom, Last - 1), CRhs);
end;

{ IsLazyImportBinding: the assignment at ATok[AAt] runs under `if <AKey is nil> then`, directly or as the first
  statement of its block. }
function IsUnderNilGuard(const ATok: TArray<TLazyTok>; AAt: Integer; const AKey: string): Boolean;
begin
  var ThenAt: Integer:= AAt - 1;
  if (ThenAt > 0) and SameText(ATok[ThenAt].Text, WORD_BEGIN) then Dec(ThenAt);
  if (ThenAt < 1) or not SameText(ATok[ThenAt].Text, WORD_THEN) then Exit(False);
  var IfAt: Integer:= ThenAt - 1;
  while (IfAt >= 0) and not SameText(ATok[IfAt].Text, WORD_IF) do Dec(IfAt);
  Result:= (IfAt >= 0) and IsNilTestOf(ATok, IfAt + 1, ThenAt - 1, AKey);
end;

function IsLazyImportBinding(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AVar: string): Boolean;
begin
  if (AImplStart < 1) or (AImplEnd > Length(ALines)) or (AImplEnd < AImplStart) or (AVar = '') then Exit(False);
  var Key: string:= LowerCase(AVar);
  var Tok: TArray<TLazyTok>:= LazyTokens(ALines, AImplStart, AImplEnd);
  var Bound: Boolean:= False;
  for var I: Integer:= 0 to High(Tok) do
  begin
    if not IsFieldTok(Tok, I, Key) then Continue;
    if (I < High(Tok)) and SameText(Tok[I + 1].Text, ':=') then
    begin
      if Bound or not (IsUnderNilGuard(Tok, I, Key) and IsProcAddressOfLiteral(Tok, I + 2)) then Exit(False);
      Bound:= True;
    end
    else if IsEscapingUse(Tok, I) and (TokenText(Tok, I - 2, I - 1) <> 'assigned ( ') then Exit(False);
  end;
  Result:= Bound;
end;

{ ------------------------------------------------------------------- masking }

{ Finds the closing quote of the string literal opening at ALine[AOpen]; a
  doubled quote is an escape. Returns the closing quote's index, or 0 when the
  literal runs off the end of the line. }
function CloseOfStringLiteral(const ALine: string; AOpen: Integer): Integer;
var
  J, N: Integer;
begin
  N:= Length(ALine);
  J:= AOpen + 1;
  while J <= N do
  begin
    if ALine[J] = '''' then
    begin
      if (J < N) and (ALine[J + 1] = '''') then Inc(J, 2)
      else Exit(J);
    end
    else Inc(J);
  end;
  Result:= 0;
end;

// While a brace or paren-star comment is open at ALine[AIdx]: consumes one
// step of it (clearing the flag on the closer) and returns the characters
// consumed. Returns 0 when no comment is open.
function SkipOpenComment(const ALine: string; AIdx: Integer; var AInBrace, AInParen: Boolean): Integer;
begin
  Result:= 0;
  if AInBrace then
  begin
    if ALine[AIdx] = '}' then AInBrace:= False;
    Result:= 1;
  end
  else if AInParen then
  begin
    if (ALine[AIdx] = '*') and (AIdx < Length(ALine)) and (ALine[AIdx + 1] = ')') then
    begin
      AInParen:= False;
      Result:= 2;
    end
    else Result:= 1;
  end;
end;

// When a brace or paren-star comment opens at ALine[AIdx]: sets the flag and
// returns the opener's length (1 or 2). Returns 0 otherwise.
function OpensComment(const ALine: string; AIdx: Integer; var AInBrace, AInParen: Boolean): Integer;
begin
  Result:= 0;
  if ALine[AIdx] = '{' then
  begin
    AInBrace:= True;
    Result:= 1;
  end
  else if (ALine[AIdx] = '(') and (AIdx < Length(ALine)) and (ALine[AIdx + 1] = '*') then
  begin
    AInParen:= True;
    Result:= 2;
  end;
end;

// True when ALine[AIdx] starts a double-slash comment.
function StartsLineComment(const ALine: string; AIdx: Integer): Boolean;
begin
  Result:= (ALine[AIdx] = '/') and (AIdx < Length(ALine)) and (ALine[AIdx + 1] = '/');
end;

{ The one masker behind StripCommentsAndStrings (compact form, spec-facing) and
  ReadEscapesOnLine (length-preserving form: comment and literal text become
  spaces so a column measured on the raw line still lands on the same
  character). A length-preserving mask is what keeps `Foo('a,b', L)` reporting
  L as an argument; the compact form would shift L left of its own `(`. }
function MaskLine(const ALine: string; var AInBrace, AInParen: Boolean;
  APreserveLength: Boolean): string;
var
  SB      : TStringBuilder;
  I, N    : Integer;
  Close   : Integer;
  Consumed: Integer;
  procedure Blank(ACount: Integer);
  begin
    if APreserveLength then SB.Append(' ', ACount);
  end;
begin
  SB:= TStringBuilder.Create(Length(ALine));
  try
    N:= Length(ALine);
    I:= 1;
    while I <= N do
    begin
      Consumed:= SkipOpenComment(ALine, I, AInBrace, AInParen);
      if Consumed = 0 then
      begin
        Consumed:= OpensComment(ALine, I, AInBrace, AInParen);
        if (Consumed > 0) and not APreserveLength then SB.Append(' ');
      end;
      if Consumed > 0 then
      begin
        Blank(Consumed);
        Inc(I, Consumed);
        Continue;
      end;
      if StartsLineComment(ALine, I) then
      begin
        Blank(N - I + 1);
        Break;
      end;
      if ALine[I] = '''' then
      begin
        Close:= CloseOfStringLiteral(ALine, I);
        if Close = 0 then Close:= N;
        SB.Append('''');
        Blank(Close - I - 1);
        if Close > I then SB.Append('''');
        I:= Close + 1;
        Continue;
      end;
      SB.Append(ALine[I]);
      Inc(I);
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function StripCommentsAndStrings(const ALine: string; var AInBrace, AInParen: Boolean): string;
begin
  Result:= MaskLine(ALine, AInBrace, AInParen, False);
end;

function MaskLineKeepingColumns(const ALine: string; var AInBrace, AInParen: Boolean): string;
begin
  Result:= MaskLine(ALine, AInBrace, AInParen, True);
end;

function MaskLinePreservingColumns(const ALine: string): string;
var
  InBrace, InParen: Boolean;
begin
  InBrace:= False;
  InParen:= False;
  Result:= MaskLine(ALine, InBrace, InParen, True);
end;

{ --------------------------------------------------------------------- lexer }

{ What may stand behind type arguments: no operand, so `A < B, C > D` stays two comparisons. }
function EndsTypeArgs(const ALine: string; AFrom: Integer): Boolean;
const
  WORDS_BEHIND: array[0..14] of string = ('do', 'then', 'of', 'else', 'end', 'to', 'downto', 'in', 'is', 'as', 'and', 'or', 'xor', 'div', 'mod');
begin
  while (AFrom <= Length(ALine)) and (ALine[AFrom] = ' ') do Inc(AFrom);
  if AFrom > Length(ALine) then Exit(True);
  if not CharInSet(ALine[AFrom], ['A'..'Z', 'a'..'z']) then Exit(CharInSet(ALine[AFrom], ['(', ';', '.', ')', ',', ']', '=', '<', ':', '+', '*', '/', '{']));
  var Past: Integer:= AFrom;
  while (Past <= Length(ALine)) and CharInSet(ALine[Past], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(Past);
  Result:= MatchText(Copy(ALine, AFrom, Past - AFrom), WORDS_BEHIND);
end;

function SkipTypeArgs(const ALine: string; AFrom: Integer; out AText: string): Integer;
begin
  AText := '';
  Result:= AFrom;
  var I: Integer:= AFrom;
  while (I <= Length(ALine)) and (ALine[I] = ' ') do Inc(I);
  if (I > Length(ALine)) or (ALine[I] <> '<') then Exit;
  var Open : Integer:= I;
  var Depth: Integer:= 0;
  repeat
    if ALine[I] = '<' then Inc(Depth)
    else if ALine[I] = '>' then Dec(Depth)
    else if not CharInSet(ALine[I], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', ',', ' ', '&']) then Exit;
    Inc(I);
  until (Depth = 0) or (I > Length(ALine));
  if (Depth <> 0) or (I - Open <= Length('<>')) or not EndsTypeArgs(ALine, I) then Exit;
  AText := Copy(ALine, Open + 1, I - Open - Length('<>'));
  Result:= I;
end;

function LexCallArguments(const ALines: TArray<string>; ALine, AColAfterName: Integer;
  out AArgs: TArray<string>): Boolean;
var
  Args              : TList<string>;
  Cur               : TStringBuilder;
  Line              : string;
  LineIdx, Col, N   : Integer;
  Depth, Brackets   : Integer;
  LinesSeen, Close  : Integer;
  Consumed          : Integer;
  InBrace, InParen  : Boolean;
  Done              : Boolean;
  procedure Flush(AFinal: Boolean);
  var
    T: string;
  begin
    T:= Trim(Cur.ToString);
    if (not AFinal) or (T <> '') or (Args.Count > 0) then Args.Add(T);
    Cur.Clear;
  end;
  { Moves to the next line; False when the array or the line budget is exhausted. }
  function AdvanceLine: Boolean;
  begin
    Inc(LineIdx);
    Inc(LinesSeen);
    Result:= (LineIdx <= High(ALines)) and (LinesSeen <= CMaxArgListLines);
    if not Result then Exit;
    Line:= ALines[LineIdx];
    N:= Length(Line);
    Col:= 1;
    if not (InBrace or InParen) then Cur.Append(' ');
  end;
  procedure CloseParen;
  begin
    Dec(Depth);
    if Depth = 0 then
    begin
      Flush(True);
      Done:= True;
    end
    else Cur.Append(')');
  end;
begin
  AArgs:= nil;
  Result:= False;
  if (ALine < 1) or (ALine > Length(ALines)) then Exit;
  Line:= ALines[ALine - 1];
  N:= Length(Line);
  Col:= AColAfterName;
  while (Col <= N) and CharInSet(Line[Col], [' ', #9]) do Inc(Col);
  if (Col > N) or (Line[Col] <> '(') then Exit(True);

  Args:= TList<string>.Create;
  Cur:= TStringBuilder.Create;
  try
    LineIdx:= ALine - 1;
    LinesSeen:= 1;
    Depth:= 0;
    Brackets:= 0;
    InBrace:= False;
    InParen:= False;
    Done:= False;
    while not Done do
    begin
      if Col > N then
      begin
        if not AdvanceLine then Break;
        Continue;
      end;
      if (Line[Col] = '{') and (Col < N) and (Line[Col + 1] = '$') then Break;   // a directive: UNLEXABLE
      Consumed:= SkipOpenComment(Line, Col, InBrace, InParen);
      if Consumed = 0 then Consumed:= OpensComment(Line, Col, InBrace, InParen);
      if Consumed > 0 then
      begin
        Inc(Col, Consumed);
        Continue;
      end;
      if StartsLineComment(Line, Col) then
      begin
        Col:= N + 1;
        Continue;
      end;
      case Line[Col] of
        '(':
          begin
            Inc(Depth);
            if Depth > 1 then Cur.Append('(');
            Inc(Col);
          end;
        ')':
          begin
            CloseParen;
            Inc(Col);
          end;
        '[', ']':
          begin
            if Line[Col] = '[' then Inc(Brackets) else Dec(Brackets);
            Cur.Append(Line[Col]);
            Inc(Col);
          end;
        '''':
          begin
            Close:= CloseOfStringLiteral(Line, Col);
            if Close = 0 then Break;                               // open literal: UNLEXABLE
            Cur.Append(Line, Col - 1, Close - Col + 1);
            Col:= Close + 1;
          end;
        ',':
          begin
            if (Depth = 1) and (Brackets = 0) then Flush(False)
            else Cur.Append(',');
            Inc(Col);
          end;
        '<':
          begin { 2.12: the comma of `Pair<A, B>.Create` separates no arguments }
            var TypeArgs: string;
            var Behind: Integer:= SkipTypeArgs(Line, Col, TypeArgs);
            if Behind = Col then Inc(Behind);
            Cur.Append(Line, Col - 1, Behind - Col);
            Col:= Behind;
          end;
      else
        Cur.Append(Line[Col]);
        Inc(Col);
      end;
    end;
    if Done then
    begin
      AArgs:= Args.ToArray;
      Result:= True;
    end;
  finally
    Cur.Free;
    Args.Free;
  end;
end;

{ ------------------------------------------------------------------- scanner }

function ScanRoutineBody(const ALines: TArray<string>; AImplStart, AImplEnd: Integer): TBodyScan;
var
  First, Last      : Integer;
  InBrace, InParen : Boolean;
  SeenBegin        : Boolean;
  Stripped, Trimmed: string;
begin
  Result:= Default(TBodyScan);
  First:= Max(AImplStart, 1);
  Last:= Min(AImplEnd, Length(ALines));
  InBrace:= False;
  InParen:= False;
  SeenBegin:= False;
  for var I:= First to Last do
  begin
    Stripped:= StripCommentsAndStrings(ALines[I - 1], InBrace, InParen);
    Trimmed:= Trim(Stripped);
    if not SeenBegin then
    begin
      if RxBegin.IsMatch(Trimmed) then SeenBegin:= True
      else if RxVarBlock.IsMatch(Trimmed) then Result.HasVarBlock:= True;
    end;
    if SeenBegin then
    begin
      if RxInlineVar.IsMatch(Stripped) then Result.HasInlineVar:= True;
      if RxWith.IsMatch(Stripped) then Result.HasWith:= True;
    end;
    if RxBareInherited.IsMatch(Stripped) then Result.HasBareInherited:= True;
  end;
end;

{ ---------------------------------------------------------------- classifier }

function ClassifyArgument(const AArgText: string; ALocals: TNameSet; AParams: TParamMap;
  AFields: TNameSet; AEscaping: TNameSet): TArgInfo;
var
  Text, Root, Suffix, Key: string;
  I, Ordinal             : Integer;
begin
  Result:= Default(TArgInfo);
  Result.Cls:= acUnknown;
  Result.ParamOrdinal:= -1;
  Text:= Trim(AArgText);
  Result.Text:= Text;
  if Text = '' then Exit;
  if CharInSet(Text[1], ['0'..'9', '''', '#', '$'])
    or SameText(Text, 'nil') or SameText(Text, 'True') or SameText(Text, 'False') then
  begin
    Result.Cls:= acLiteral;
    Exit;
  end;
  if Text[1] = '@' then Exit;
  I:= 1;
  if CharInSet(Text[1], ['A'..'Z', 'a'..'z', '_']) then
  begin
    I:= 2;
    while (I <= Length(Text)) and CharInSet(Text[I], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(I);
  end;
  Root:= Copy(Text, 1, I - 1);
  Suffix:= Copy(Text, I, MaxInt);
  Result.RootName:= Root;
  if Root = '' then Exit;
  Key:= LowerCase(Root);
  if Key = 'self' then Result.Cls:= acSelfOrField
  else if (ALocals <> nil) and ALocals.ContainsKey(Key) then
  begin
    if (Suffix = '') and not ((AEscaping <> nil) and AEscaping.ContainsKey(Key)) then
      Result.Cls:= acLocal;
  end
  else if (AParams <> nil) and AParams.TryGetValue(Key, Ordinal) then
  begin
    Result.Cls:= acParam;
    Result.ParamOrdinal:= Ordinal;
  end
  else if (AFields <> nil) and AFields.ContainsKey(Key) then
    Result.Cls:= acSelfOrField;
end;

function ReadEscapesOnLine(const ALine: string; AStartCol, ANameLen: Integer;
  out AInsideCallArgs: Boolean): Boolean;
var
  Masked, Before, After: string;
  InBrace, InParen     : Boolean;
  Opens, Closes, I     : Integer;
begin
  InBrace:= False;
  InParen:= False;
  Masked:= MaskLine(ALine, InBrace, InParen, True);
  Before:= Copy(Masked, 1, AStartCol - 1);
  After:= TrimLeft(Copy(Masked, AStartCol + ANameLen, MaxInt));
  Opens:= 0;
  Closes:= 0;
  for var C in Before do
    if C = '(' then Inc(Opens)
    else if C = ')' then Inc(Closes);
  AInsideCallArgs:= Opens > Closes;
  if (After <> '') and (After[1] = '.') then Exit(False);
  if Before.Contains(':=') then Exit(True);
  I:= Length(Before);
  while (I > 0) and (Before[I] = ' ') do Dec(I);
  Result:= (I > 0) and (Before[I] = '@');
end;

{ --------------------------------------------------------------- translation }

procedure TranslateCallee(const ACallee: TEffectSummary; const ACalleeName: string;
  const AArgs: TArray<TArgInfo>; AArgsKnown: Boolean; const AReceiver: TArgInfo;
  var ACaller: TEffectSummary; var AChanged: Boolean);
  function Calls(const AWhy: string): string;
  begin
    Result:= 'calls ' + ACalleeName + ' (' + AWhy + ')';
  end;
  function Through(AOrdinal: Integer; const AWhat, AWhy: string): string;
  begin
    Result:= 'writes through ' + ACalleeName + '(#' + IntToStr(AOrdinal) + ' = ' + AWhat + ', ' + AWhy + ')';
  end;
begin
  if efGlobal in ACallee.Flags then
    ACaller.AddFlag(efGlobal, Calls('writes global state'), AChanged);
  if efHeap in ACallee.Flags then
    ACaller.AddFlag(efHeap, Calls('frees storage'), AChanged);
  if efOuterFrame in ACallee.Flags then
    ACaller.AddFlag(efOuterFrame, Calls('writes a variable of an enclosing routine'), AChanged);
  if efUnknown in ACallee.Flags then
    ACaller.AddFlag(efUnknown, Calls('unbound callee inside'), AChanged);
  if efSelfFields in ACallee.Flags then
    case AReceiver.Cls of
      acSelfOrField:
        ACaller.AddFlag(efSelfFields, Calls('writes its own fields; receiver ' + AReceiver.RootName), AChanged);
      acParam:
        ACaller.AddParam(AReceiver.ParamOrdinal,
          Calls('writes its own fields; receiver ' + AReceiver.RootName + ' is a parameter'), AChanged);
      acLocal: { a non-escaping local receiver: the write stays inside the caller, or inside the routine around it }
        if AReceiver.IsOuter then
          ACaller.AddFlag(efOuterFrame, Calls('writes its own fields; receiver ' + AReceiver.RootName + ' of an enclosing routine'), AChanged);
    else
      ACaller.AddFlag(efUnknown, Calls('writes its own fields; receiver ' + AReceiver.RootName + ' not classified'), AChanged);
    end;
  for var K in ACallee.Params do
  begin
    if not AArgsKnown then
    begin
      ACaller.AddFlag(efUnknown, Calls('argument list not lexed'), AChanged);
      Break;
    end;
    if K > High(AArgs) then
    begin
      ACaller.AddFlag(efUnknown, Calls('argument #' + IntToStr(K) + ' missing'), AChanged);
      Continue;
    end;
    case AArgs[K].Cls of
      acLiteral: ;
      acLocal: { nothing of the caller's is reachable through its own local }
        if AArgs[K].IsOuter then
          ACaller.AddFlag(efOuterFrame, Through(K, AArgs[K].RootName, 'a variable of an enclosing routine'), AChanged);
      acParam:
        ACaller.AddParam(AArgs[K].ParamOrdinal,
          Through(K, AArgs[K].RootName, 'parameter #' + IntToStr(AArgs[K].ParamOrdinal)), AChanged);
      acSelfOrField:
        ACaller.AddFlag(efSelfFields, Through(K, AArgs[K].RootName, 'a field'), AChanged);
    else
      ACaller.AddFlag(efUnknown, Through(K, AArgs[K].Text, 'not classified'), AChanged);
    end;
  end;
end;

{ ----------------------------------------------------------- mutates_params }

{ The top-level parameter groups of a stored signature; '' list for no parameter list. }
function SignatureGroups(const ASignature: string): TArray<string>;
var
  Depth : Integer;
  Quoted: Boolean;
begin
  Result:= [];
  Depth := 0;
  Quoted:= False;
  var Open: Integer:= Pos('(', ASignature);
  if Open = 0 then Exit;
  var Start: Integer:= Open + 1;
  for var I:= Open + 1 to Length(ASignature) do
  begin
    var C: Char:= ASignature[I];
    if C = '''' then Quoted:= not Quoted;
    if not Quoted then
    begin
      if CharInSet(C, ['(', '<', '[']) then Inc(Depth)
      else if CharInSet(C, [')', '>', ']']) and (Depth > 0) then Dec(Depth)
      else if C = ')' then Exit(Result + [Copy(ASignature, Start, I - Start)])
      else if (C = ';') and (Depth = 0) then
      begin
        Result:= Result + [Copy(ASignature, Start, I - Start)];
        Start := I + 1;
      end;
    end;
  end;
  Result:= [];
end;

function IsByValueScalarParam(const ASignature: string; AOrdinal: Integer): Boolean;
const
  SCALAR_TYPES: array[0..24] of string = ('Integer', 'Cardinal', 'Int64', 'UInt64', 'NativeInt', 'NativeUInt',
    'SmallInt', 'ShortInt', 'Byte', 'Word', 'LongInt', 'LongWord', 'Boolean', 'Char', 'string', 'Double',
    'Single', 'Extended', 'Real', 'Currency', 'AnsiChar', 'WideChar', 'AnsiString', 'UnicodeString', 'WideString');
begin
  var First: Integer:= 0;
  for var G: string in SignatureGroups(ASignature) do
  begin
    var Colon: Integer:= Pos(':', G);
    if Colon = 0 then Exit(False);
    var Names: TArray<string>:= Trim(Copy(G, 1, Colon - 1)).Split([',']);
    if AOrdinal < First + Length(Names) then
    begin
      var Head: string:= Trim(Names[0]);
      if StartsText('var ', Head) or StartsText('out ', Head) or StartsText('const ', Head) or Head.StartsWith('[') then
        Exit(False);
      var TypeName: string:= Trim(Copy(G, Colon + 1, MaxInt));
      var Eq: Integer:= Pos('=', TypeName);
      if Eq > 0 then TypeName:= Trim(Copy(TypeName, 1, Eq - 1));
      Exit(MatchText(TypeName, SCALAR_TYPES));
    end;
    Inc(First, Length(Names));
  end;
  Result:= False;
end;

function IsVarOrOutParam(const ASignature: string; AOrdinal: Integer): Boolean;
begin
  var First: Integer:= 0;
  for var G: string in SignatureGroups(ASignature) do
  begin
    var Colon: Integer:= Pos(':', G);
    var NamePart: string:= if Colon = 0 then G else Copy(G, 1, Colon - 1);
    var Names: TArray<string>:= Trim(NamePart).Split([',']);
    if AOrdinal < First + Length(Names) then
    begin
      var Head: string:= Trim(Names[0]);
      Exit(StartsText('var ', Head) or StartsText('out ', Head) or Head.StartsWith('['));
    end;
    Inc(First, Length(Names));
  end;
  Result:= True;
end;

function IsConstParam(const ASignature: string; AOrdinal: Integer): Boolean;
begin
  var First: Integer:= 0;
  for var G: string in SignatureGroups(ASignature) do
  begin
    var Colon: Integer:= Pos(':', G);
    var Names: TArray<string>:= Trim(if Colon = 0 then G else Copy(G, 1, Colon - 1)).Split([',']);
    if AOrdinal < First + Length(Names) then Exit(StartsText('const ', Trim(Names[0])));
    Inc(First, Length(Names));
  end;
  Result:= False;
end;

function ParseMutatedParamNames(const AMutatesParams: string; out ACapped: Boolean): TArray<string>;
var
  Names: TList<string>;
  Text, Item: string;
begin
  ACapped:= False;
  { JoinCappedDisplay glues ' (+N more)' to the LAST item, so it is detected on
    the whole string before splitting; an item that is nothing but the marker
    is tolerated too. }
  Text:= RxCappedTail.Replace(AMutatesParams, '');
  if Text <> AMutatesParams then ACapped:= True;
  Names:= TList<string>.Create;
  try
    for var Raw in Text.Split([',']) do
    begin
      Item:= Trim(Raw);
      if Item = '' then Continue;
      if StartsStr(CAP_MARKER, Item) then
      begin
        ACapped:= True;
        Continue;
      end;
      if EndsText(MODIFIER_VAR, Item) then Item:= Trim(Copy(Item, 1, Length(Item) - Length(MODIFIER_VAR)))
      else if EndsText(MODIFIER_OUT, Item) then Item:= Trim(Copy(Item, 1, Length(Item) - Length(MODIFIER_OUT)));
      Names.Add(Item);
    end;
    Result:= Names.ToArray;
  finally
    Names.Free;
  end;
end;

initialization
  RxBegin:= TRegEx.Create('^begin\b', [roIgnoreCase]);
  RxVarBlock:= TRegEx.Create('^var(\s|$)', [roIgnoreCase]);
  RxInlineVar:= TRegEx.Create('\bvar\s+[A-Za-z_]', [roIgnoreCase]);
  RxWith:= TRegEx.Create('\bwith\b', [roIgnoreCase]);
  RxBareInherited:= TRegEx.Create('\binherited\s*;', [roIgnoreCase]);
  RxCappedTail:= TRegEx.Create('\s*\(\+\d+ more\)\s*$');
  RxVarSection:= TRegEx.Create(VISIBILITY_PREFIX + '(class\s+)?(var|threadvar)\b');
  RxMemberDecl:= TRegEx.Create(VISIBILITY_PREFIX + '(class\s+)?(procedure|function|constructor|destructor|property|operator)\b');
  RxTypeHeader:= TRegEx.Create('=\s*(packed\s+)?(class|record|object)\b');

end.
