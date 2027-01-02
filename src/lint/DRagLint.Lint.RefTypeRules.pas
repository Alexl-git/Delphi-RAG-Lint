unit DRagLint.Lint.RefTypeRules;  // dl:ok unit-too-large@cf10 -- REVIEWED 2026-11-21 SLZ-S05: 2178 lines; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

{ The project lint rules that stand on index fact F1, table ref_types: the static
  type of a reference (1.44, lane rulesf1; spec lanes\143\fabcyc\REPORT.md section 5).

  One walk over each unit's tree. An expression's static type comes ONLY from
  ref_types and from a type name written in the source, never from a guess:

    * x, a.b.c, F(y) -- the ref_types row of the last name;
    * TFoo(x), x as TFoo -- the written type.

  Anything else (a dereference, an arithmetic expression) has no static type
  here and the rules stay silent. A subscript is typed ONLY from its own fact
  (1.63 F6, ref_subscript_types on the name it follows): the row of `List` in
  `List[i]` is the type of the list, not of the element.

  A class's ancestry is the transitive closure of type_ancestors in the project,
  continued by name in the library index. Homonyms are intersected: an ancestor
  counts only when EVERY class of that name has it, so a homonym can only make a
  rule silent, never make it fire. No library index and an unresolved ancestor
  leave the closure incomplete, which is also silence. A type name with homonyms
  is first resolved at its site as the compiler does (2.4 CASTFN24): a written
  unit qualifier, else the file's own unit, else the LAST uses entry that declares
  it, back to System; only a name the scope cannot pick stays intersected.

  Inside a `with` body a bare name may bind to a member of the with-expression,
  and that binding is the part of the index a rule cannot check, so an operand
  there has no static type.

  An index older than 1.44 has no ref_types table: every rule answers nothing.

  ui-access-in-thread-typed (1.45) adds call edges to the same walk: thread code is walked
  like any other tree, and a resolved call into a routine parses that routine's unit and
  swaps the per-file state for the time of that one routine (RoutineFacts). The rule's
  contract is on the constant below; the guard is
  tests\lint-project\ui-thread-typed\run_ui_thread_typed.ps1. }

interface

uses
  System.SysUtils
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , TreeSitter
  ;

const
  /// <summary>Rule id: `x is T` where the static type of x already descends from T.</summary>
  IS_ALWAYS_TRUE_RULE = 'is-always-true';
  /// <summary>Rule id: `x is T` that no object can answer yes to.</summary>
  /// <remarks>Fires on proof only, both ancestries followed to the end and no homonym: two classes
  /// where neither descends from the other (one parent chain cannot hold both); a sealed class
  /// against an interface it does not implement, either way round, because no descendant can add
  /// it. A class that is not sealed against an interface is silent: a descendant may implement it.
  /// An interface against an interface is silent: QueryInterface decides at run time. Silent
  /// without a library index when the ancestry leaves the project, and silent on a sealed library
  /// class in a library index older than the fact.</remarks>
  IS_NEVER_TRUE_RULE = 'is-never-true';
  /// <summary>Rule id, shared with the lexical check in AstChecks: this unit answers every
  /// hard cast whose operand has a ref_types row, and that check only the others.</summary>
  UNSAFE_TYPECAST_RULE = 'unsafe-typecast-without-is';
  /// <summary>Rule id, shared with the lexical check in AstChecks: this unit answers the
  /// shapes that check cannot type, a member chain or a call result, and `x as T`.</summary>
  REDUNDANT_CAST_RULE = 'redundant-cast';
  /// <summary>Rule id: an argument wider than the parameter it is passed to.</summary>
  ARGUMENT_NARROWS_RULE = 'argument-narrows';
  /// <summary>Rule id: an interface variable assigned an object that is not reference counted.</summary>
  INTERFACE_HOLDER_RULE = 'interface-holder-of-non-refcounted';
  /// <summary>Rule id: `with TFoo.Create do` that nobody frees.</summary>
  WITH_ON_TEMPORARY_RULE = 'with-on-temporary';
  /// <summary>Rule id: a cast to an ancestor and straight back down, TLeaf(TBase(x)).</summary>
  UPCAST_THEN_DOWNCAST_RULE = 'upcast-then-downcast';
  /// <summary>Every project rule this unit emits, as `--rule` and dl:ok markers spell them.</summary>
  /// <summary>Rule id: thread code touches a reference whose receiver's static type is a UI
  /// class, directly or over resolved calls.</summary>
  /// <remarks>
  /// A UI class descends from TControl, TCustomForm, TApplication, TScreen or TFmxObject in the
  /// indexed ancestry; `Application` and `Screen` count as globals when unbound in the project
  /// and the unit names a Forms unit. TStrings, TBitmap, TCanvas and a menu are not UI classes
  /// here: `Lst.Add` and `Bmp.Canvas` stay silent, `Memo1.Lines.Add` fires because of Memo1.
  /// Thread code is Execute of a TThread descendant and a lambda or routine passed to
  /// TThread.CreateAnonymousThread, TTask.Run, TTask.Create, TTask.Future or TParallel.For. Not
  /// thread code: the arguments of Synchronize, Queue and ForceQueue, a routine body that names
  /// a main-thread check, and a lambda nobody is proven to start on a thread. Silent: an untyped
  /// receiver, a member the project declares (a plain field of a form; its methods are followed
  /// as calls instead), the TObject and TComponent data members. A called routine that names
  /// Synchronize or Queue is taken to marshal itself, as ui-access-in-thread-transitive does.
  /// </remarks>
  UI_ACCESS_IN_THREAD_TYPED_RULE = 'ui-access-in-thread-typed';
  /// <summary>Rule id: thread code ends the process or posts WM_QUIT: PostQuitMessage, Application.Terminate, Halt or ExitProcess.</summary>
  /// <remarks>
  /// Thread code is the same set as ui-access-in-thread-typed (Execute of a TThread descendant, a lambda passed to
  /// TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For). A quit reached over a called routine is not followed;
  /// a quit inside the argument of Synchronize, Queue or ForceQueue is on the main thread and stays silent. A class
  /// nothing constructs is labelled (class never constructed) and reported as a hint. Ships OFF.
  /// </remarks>
  QUIT_FROM_THREAD_RULE = 'quit-from-thread';
  REF_TYPE_RULES: array[0..9] of string = (IS_ALWAYS_TRUE_RULE, IS_NEVER_TRUE_RULE, UPCAST_THEN_DOWNCAST_RULE, WITH_ON_TEMPORARY_RULE, INTERFACE_HOLDER_RULE, ARGUMENT_NARROWS_RULE, REDUNDANT_CAST_RULE, UNSAFE_TYPECAST_RULE, UI_ACCESS_IN_THREAD_TYPED_RULE, QUIT_FROM_THREAD_RULE);
  /// <summary>The ones that ship OFF; each names why in the catalog.</summary>
  REF_TYPE_RULES_OFF: array of string = [UNSAFE_TYPECAST_RULE, IS_NEVER_TRUE_RULE, QUIT_FROM_THREAD_RULE];

/// <summary>True when the rule ships OFF by default (see the catalog).</summary>
/// <param name="ARuleId">One of REF_TYPE_RULES.</param>
/// <returns>The value to hand TLintConfig.ShouldKeep as ADefaultDisabled.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ProjectRulesOptIn (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: False</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RefTypeRuleDefaultOff(const ARuleId: string): Boolean;

/// <summary>The static type ref_types records for the reference at a position.</summary>
/// <param name="AStore">The index; nil or a store that is not SQLite answers False.</param>
/// <param name="AFileId">The file's id in AStore; 0 answers False.</param>
/// <param name="ALine">1-based line.</param>
/// <param name="ACol">1-based column.</param>
/// <param name="AName">The name written there: a ref of another name is no answer.</param>
/// <param name="ATypeLeaf">Out: the type's leaf name.</param>
/// <returns>False with no table (an index older than 1.44) or no row: the caller
/// keeps what it knew without the fact.</returns>
/// <remarks>
/// Two queries per call, for rule candidates and not for every expression.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.FactTypeOf (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.DisallowedChecks.TypedReceiverHit (DRagLint.Diagnostics.DisallowedChecks.pas), DRagLint.LSP.Feature.TypeDefinition.TLspTypeDefinitionFeature.Handle (DRagLint.LSP.Feature.TypeDefinition.pas), DRagLint.V156.G32.Support.ClassifyArg (DRagLint.V156.G32.Support.pas), DRagLint.V156.G32.Support.FeedsWideVariable (DRagLint.V156.G32.Support.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Lint.RefTypeRules.LeafOf, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, System.Classes.TStrings.SetTextStr</para>
/// <para>Returns: False; True</para>
/// <para>SQL: reads REF_TYPES, REFS, SQLITE_MASTER</para>
/// <para>Mutates: ATypeLeaf (out)</para>
/// <seealso cref="DRagLint.Lint.RefTypeRules.LeafOf"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RefStaticTypeAt(const AStore: ISymbolStore; AFileId: Int64; ALine, ACol: Integer; const AName: string;
  out ATypeLeaf: string): Boolean;

type
  /// <summary>The answer to "does type A descend from type B" over the indexed ancestry.</summary>
  /// <remarks>
  /// Three values on purpose: a rule that wants to SUPPRESS on proof uses tdYes, a rule
  /// that wants to FIRE on proof of absence uses tdNo, and tdUnknown never changes what a rule
  /// does today.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.RefTypeRules.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.VisitDualHandle.IsNonRefCounted (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.VisitDualHandle.IsNonRefCounted.Verdict (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.DescentOf (DRagLint.Diagnostics.ExceptionThreadChecks.pas), DRagLint.Diagnostics.FlowChecks.TMethodArgModes.MethodMode (DRagLint.Diagnostics.FlowChecks.pas) (+18 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDescent = (
    /// <summary>Not decidable: no such type, a homonym that disagrees, an unresolved or generic
    /// ancestor with no library index, or not a class or interface. Also an ancestor that is
    /// absent only because the ancestry passes through a library homonym (two TFrame classes):
    /// one of them may still descend from it.</summary>
    tdUnknown,
    /// <summary>The whole ancestry was followed and the ancestor is not in it.</summary>
    tdNo,
    /// <summary>The ancestor is in the ancestry of every class of that name.</summary>
    tdYes);

/// <summary>Whether a class or interface descends from an ancestor (index fact type_ancestors).</summary>
/// <param name="AStore">The project index; nil or a store that is not SQLite answers tdUnknown.</param>
/// <param name="ALibStore">The platform library index, or nil. Without it an ancestor outside the
/// project is not followed: a positive answer still stands, a negative one becomes tdUnknown.</param>
/// <param name="ATypeLeaf">The type's name; a qualified name is cut to its leaf. Case-insensitive.</param>
/// <param name="AAncestorLeaf">The ancestor's name, leaf only. Case-insensitive. The type itself counts.</param>
/// <returns>tdYes, tdNo or tdUnknown; see TDescent. Needs no ref_types table, only type_ancestors.</returns>
/// <remarks>
/// Homonyms are intersected as in the unit comment: they can turn tdYes into tdUnknown,
/// never create one. A homonym anywhere in the ancestry (the type itself or a library base it
/// passes through) answers tdYes only when EVERY candidate declaration descends from the ancestor,
/// and never tdNo. One call builds its own caches; use TExprTypeReader.Descends in a loop.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.WriteMayReach (DRagLint.Lint.ReadNeverAssigned.pas), DRagLint.V290.NewaActiveData.IsA (DRagLint.V290.NewaActiveData.pas)</para>
/// <para>Calls: DRagLint.Lint.RefTypeRules.TExprTypeReader.Create, DRagLint.Lint.RefTypeRules.TExprTypeReader.Descends</para>
/// <para>Returns: R.Descends(ATypeLeaf, AAncestorLeaf)</para>
/// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Create"/>
/// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Descends"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TypeDescendsFrom(const AStore, ALibStore: ISymbolStore; const ATypeLeaf, AAncestorLeaf: string): TDescent;

type
  /// <summary>Static types of expressions in ONE unit, from ref_types (index fact F1).</summary>
  /// <remarks>
  /// Not thread-safe. Owns its caches and a query on AStore's connection, so it must not
  /// outlive the store. Creating it costs one query for the file's refs; ask many nodes of the same
  /// file from one reader. Safe inside a `with`, no caller has to guard: there a name may bind to
  /// a member of the with-subject, so the reader answers only when the resolver decided the name
  /// (see TypeLeafOf). The first with-subject is outside its own scope; a later one is inside.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]declaration (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]declaration (DRagLint.V151.CMP.pas) ?, [drag-lint]declaration (DRagLint.V151.THRB.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.TYP.Support.pas) ?, [drag-lint]declaration (DRagLint.V165.RCB.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG4.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG4.Support.pas) ?, [drag-lint]declaration (DRagLint.V169.AliasRules.pas) ?, [drag-lint]declaration (DRagLint.V171.LocalTime.pas) ?, [drag-lint]declaration (DRagLint.V171.RuleRes.pas) ?, [drag-lint]declaration (DRagLint.V210.BugShape.Support.pas) ?, [drag-lint]declaration (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]declaration (DRagLint.V210.LockRules.pas) ?, [drag-lint]declaration (DRagLint.V210.ThreadCode.pas) ?,
  /// [drag-lint]declaration (DRagLint.V290.ThreadReach.pas) ?, [drag-lint]DRagLint.CLI.LintRun.BeginLintMemory (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.EndLintMemory (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check (DRagLint.Diagnostics.ConcurrencyChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check.ReceiverMayBeLock (DRagLint.Diagnostics.ConcurrencyChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check (DRagLint.Diagnostics.DeadCodeChecks.pas), [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check (DRagLint.Diagnostics.ExceptionThreadChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.DescentOf (DRagLint.Diagnostics.ExceptionThreadChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.Create (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Lint.QueryRules.TStoreTypeOracle.ClassDescends (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.RefTypeRules.StaticTypeLeafOfExpr (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.RefTypeRules.TypeDescendsFrom (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.InputControlVerdict (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.Create (DRagLint.Lint.ThreadGuard.pas) ?,
  /// [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.ReaderOf (DRagLint.Lint.ThreadGuard.pas), [drag-lint]DRagLint.V151.CMP.TCmpRun.Reader (DRagLint.V151.CMP.pas), [drag-lint]DRagLint.V151.THRB.Support.TThrbFile.IsFormClass (DRagLint.V151.THRB.Support.pas), [drag-lint]DRagLint.V151.THRB.Support.TThrbFile.IsThreadClass (DRagLint.V151.THRB.Support.pas), [drag-lint]DRagLint.V151.TYP.Support.TTypScan.Create (DRagLint.V151.TYP.Support.pas), [drag-lint]DRagLint.V165.RCB.TRcbRun.Create (DRagLint.V165.RCB.pas), [drag-lint]DRagLint.V167.RCG4.Support.TFormClassWalker.Create (DRagLint.V167.RCG4.Support.pas), [drag-lint]DRagLint.V167.RCG4.TGuardRun.Create (DRagLint.V167.RCG4.pas), [drag-lint]DRagLint.V169.AliasRules.TAliasRun.Create (DRagLint.V169.AliasRules.pas), [drag-lint]DRagLint.V169.RcH2.TRcH2Checks.ThreadGlobals (DRagLint.V169.RcH2.pas), [drag-lint]DRagLint.V171.LocalTime.TLocalTimeScan.Create (DRagLint.V171.LocalTime.pas),
  /// [drag-lint]DRagLint.V171.RuleRes.TResScan.Create (DRagLint.V171.RuleRes.pas), [drag-lint]DRagLint.V210.BugShape.Support.TBugShapeUnit.Reader (DRagLint.V210.BugShape.Support.pas), [drag-lint]DRagLint.V210.DroppedFresh.TFreshScan.Create (DRagLint.V210.DroppedFresh.pas), [drag-lint]DRagLint.V210.LockRules.TLockScan.Create (DRagLint.V210.LockRules.pas), [drag-lint]DRagLint.V210.ThreadCode.TThreadCode.Create (DRagLint.V210.ThreadCode.pas), [drag-lint]DRagLint.V290.ThreadReach.TThreadCodeReach.Create (DRagLint.V290.ThreadReach.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.Diagnostics.AstChecks, [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks, [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks, [drag-lint]DRagLint.Diagnostics.FlowChecks, [drag-lint]DRagLint.Lint.QueryRules, [drag-lint]DRagLint.Lint.RefTypeRules, [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.Lint.ThreadGuard, [drag-lint]DRagLint.V151.CMP, [drag-lint]DRagLint.V151.THRB.Support, [drag-lint]DRagLint.V151.TYP.Support, [drag-lint]DRagLint.V165.RCB, [drag-lint]DRagLint.V167.RCG4, [drag-lint]DRagLint.V167.RCG4.Support, [drag-lint]DRagLint.V169.AliasRules, [drag-lint]DRagLint.V169.RcH2, [drag-lint]DRagLint.V171.LocalTime, [drag-lint]DRagLint.V171.RuleRes, [drag-lint]DRagLint.V210.BugShape.Support, [drag-lint]DRagLint.V210.DroppedFresh, [drag-lint]DRagLint.V210.LockRules, [drag-lint]DRagLint.V210.ThreadCode, [drag-lint]DRagLint.V290.ThreadReach</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExprTypeReader = class
    strict private
      FScan : TObject;
      FReady: Boolean;
    public
      /// <summary>Opens the unit's refs for reading.</summary>
      /// <param name="AStore">The project index; nil or not SQLite makes every answer false/unknown.</param>
      /// <param name="ALibStore">The platform library index, or nil (see TypeDescendsFrom).</param>
      /// <param name="AFileId">The unit's id in AStore.</param>
      /// <param name="ASrc">The unit's source bytes exactly as the node was parsed from (UTF-8).</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check.ReceiverMayBeLock (DRagLint.Diagnostics.ConcurrencyChecks.pas) (+23 more)</para>
      /// <para>Calls: DRagLint.Lint.RefTypeRules.TRefTypeScan.Attach, DRagLint.Lint.RefTypeRules.TRefTypeScan.Create, DRagLint.Lint.RefTypeRules.TRefTypeScan.HasFact, TRefTypeScan</para>
      /// <para>constructor</para>
      /// <para>Reads: FScan, FReady   Writes: FScan, FReady</para>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TRefTypeScan.Attach"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TRefTypeScan.Create"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TRefTypeScan.HasFact"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Descends"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ASrc: TBytes);
      /// <summary>Starts a run over many files (lint-all): every reader of one file created on this thread then
      /// shares one load of the file's refs (2.0 LINTSPEED). About thirty checks of the per-file scan open
      /// their own reader. The answers are the same with and without it.</summary>
      /// <remarks>Pair with EndRunMemo in a finally. Only while the index does not change: a kept load is not
      /// checked again. The load of the file read last is kept, so memory does not grow with the run.</remarks>
      class procedure BeginRunMemo; static;
      /// <summary>Ends the run BeginRunMemo opened and drops what it kept; does nothing without one.</summary>
      class procedure EndRunMemo; static;      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Reads: FScan</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Create"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Descends"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.TypeLeafOf"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <summary>False when the index has no ref_types table (older than 1.44) or the store is unusable.</summary>
      property Ready: Boolean read FReady;
      /// <summary>The static type leaf of an expression node.</summary>
      /// <param name="ANode">An identifier, a dotted chain (`A.B.C`: the type of C), a call (`F(x)`,
      /// `A.B(x)`: the result type), a parenthesised expression, `x as T` or `T(x)`.</param>
      /// <param name="ALeaf">Out: the type's leaf name as written in the index; '' when false.</param>
      /// <returns>False with no table, no row, a conflicting row, or an expression shape that has
      /// no static type (a subscript, a dereference, arithmetic): the caller keeps what it knew.
      /// Inside a `with` scope also False unless a ref_types row proves it: the expression's own row
      /// and the row of its leftmost name (or an explicit Self), neither of them a cast. The written
      /// type of `x as T` or `T(x)` is no proof there, and neither is a chain rooted in a subscript or
      /// parentheses. Never a wrong type: unknown instead.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection.ReceiverIsLock (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.IsInMemoryReceiver (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.ReceiverKnownNotDataset (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.OperandType (DRagLint.Diagnostics.AstChecks.pas) (+22 more)</para>
      /// <para>Calls: DRagLint.Lint.RefTypeRules.TRefTypeScan.ExprTypeLeaf, TRefTypeScan</para>
      /// <para>Returns: FReady and TRefTypeScan(FScan).ExprTypeLeaf(ANode, ALeaf)</para>
      /// <para>Reads: FReady, FScan</para>
      /// <para>Mutates: ALeaf (out)</para>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TRefTypeScan.ExprTypeLeaf"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Create"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Descends"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function TypeLeafOf(const ANode: TTSNode; out ALeaf: string): Boolean;
      /// <summary>TypeDescendsFrom on this reader's caches.</summary>
      /// <param name="ATypeLeaf">See TypeDescendsFrom.</param>
      /// <param name="AAncestorLeaf">See TypeDescendsFrom.</param>
      /// <returns>See TypeDescendsFrom.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection.IsLockType (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.DeclaredNoDataset (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.IsInMemoryReceiver (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.ReceiverKnownNotDataset (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.VisitDualHandle.IsNonRefCounted.Verdict (DRagLint.Diagnostics.AstChecks.pas) (+35 more)</para>
      /// <para>Calls: DRagLint.Lint.RefTypeRules.TRefTypeScan.DescentOf, TRefTypeScan</para>
      /// <para>Returns: tdUnknown; TRefTypeScan(FScan).DescentOf(ATypeLeaf, AAncestorLeaf)</para>
      /// <para>Reads: FScan</para>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TRefTypeScan.DescentOf"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Create"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Destroy"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.EndRunMemo"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Descends(const ATypeLeaf, AAncestorLeaf: string): TDescent;
  end;

/// <summary>One-shot TExprTypeReader.TypeLeafOf: the static type leaf of one expression node.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="AFileId">The unit's id in AStore.</param>
/// <param name="ANode">The expression node (see TExprTypeReader.TypeLeafOf).</param>
/// <param name="ASrc">The unit's source bytes the node came from.</param>
/// <param name="ALeaf">Out: the type's leaf name.</param>
/// <returns>False when no fact answers; see TExprTypeReader.TypeLeafOf.</returns>
/// <remarks>
/// Loads the unit's refs on every call: for more than a few nodes of one unit make a
/// TExprTypeReader.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.Lint.RefTypeRules.TExprTypeReader.Create, DRagLint.Lint.RefTypeRules.TExprTypeReader.TypeLeafOf</para>
/// <para>Returns: R.TypeLeafOf(ANode, ALeaf)</para>
/// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Create"/>
/// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.TypeLeafOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function StaticTypeLeafOfExpr(const AStore: ISymbolStore; AFileId: Int64; const ANode: TTSNode; const ASrc: TBytes;  // dl:ok unused-public-symbol@1e97 -- REVIEWED 2026-11-06: public for tests\lint-project\ref-type-helpers, the harness that pins it (H4/O1); the rules reach it through the type reader
  out ALeaf: string): Boolean;
/// <summary>Runs the rules on index fact F1 over a project index.</summary>
/// <param name="AStore">The project index; nil, a store that is not SQLite, or an
/// index with no ref_types table yields no findings.</param>
/// <param name="ALibStore">The platform library index, or nil. Without it a class
/// on a library base has an incomplete ancestry and the rules that need the
/// ancestor stay silent.</param>
/// <param name="ARules">The rule ids to evaluate; empty yields no findings.</param>
/// <param name="AOnlyFileId">One file's id, or 0 for every file of the index.</param>
/// <returns>One finding per offending expression, anchored at it.</returns>
/// <remarks>
/// Reads one file's refs per file (one query) and parses through
/// TAstParseCache. A ref whose name no longer matches the source at its position
/// answers nothing, so a stale index errs towards silence.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear, DRagLint.Lint.RefTypeRules.TRefTypeScan.Create, DRagLint.Lint.RefTypeRules.TRefTypeScan.Findings, DRagLint.Lint.RefTypeRules.TRefTypeScan.HasFact, DRagLint.Lint.RefTypeRules.TRefTypeScan.ScanFile</para>
/// <para>Returns: nil; Scan.Findings</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
/// <seealso cref="DRagLint.Lint.RefTypeRules.TRefTypeScan.Create"/>
/// <seealso cref="DRagLint.Lint.RefTypeRules.TRefTypeScan.Findings"/>
/// <seealso cref="DRagLint.Lint.RefTypeRules.TRefTypeScan.HasFact"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectRefTypeRules(const AStore, ALibStore: ISymbolStore; const ARules: TArray<string>;
  AOnlyFileId: Int64): TArray<TLintFinding>;

/// <summary>How many times a ref-type scan has read one file's refs from the store since the last
/// ResetRefTypeRefLoads (2.1 lane N27).</summary>
/// <returns>The count over every scan of the process.</returns>
/// <remarks>Diagnostic only: DLTester area v210lintspeed3c pins the per-scan ref-map cache with it
/// (one store read per distinct file, however often a thread reach switches files). Counted with
/// AtomicIncrement, so parallel scans add up without a lock.</remarks>
function RefTypeRefLoads: Integer;

/// <summary>Sets RefTypeRefLoads back to 0.</summary>
procedure ResetRefTypeRefLoads;

/// <summary>How many times a ref-type scan's ref query was prepared since the last ResetRefTypeRefLoads
/// (2.2 lane PERF22A): one per scan, however many files it reads, because the query's text is set once.</summary>
/// <returns>The count over every scan of the process.</returns>
/// <remarks>Diagnostic only, as RefTypeRefLoads (DLTester area v220perf22a); AtomicIncrement.</remarks>
function RefTypeRefPrepares: Integer;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Lint.OutArgument,
  DRagLint.Lint.InReach,
  System.Generics.Collections
  , System.StrUtils
  , System.Classes { TThread -- the thread an open run belongs to }
  , DRagLint.Core.Encoding { 1.52 EXTGAPS2: Utf8ByteColToCharCol }
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , DRagLint.Diagnostics.LeakProof { TKnownClasses }
  , DRagLint.Diagnostics.ClassTests
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Storage.SQLite
  , DRagLint.V220.TypeOnlyFacts { 2.2 LSPS4: DelphiLSP types for operands the index cannot type }
  ;

const
  { 2.1 N27: TRefTypeScan.FRefCache holds at most this many files' ref maps }
  REF_CACHE_FILES  = 16;
  TYPE_NODE_ID     = 'identifier';
  NODE_DOT         = 'exprDot';
  { Grammar v1.4.5 (Paul McGee, edb0d50): the right of `is` is a TYPE, so a
    dotted name there is a typerefDot (lhs / rhs fields, as exprDot), never an
    exprDot. Lane 149-GA grammar-shape audit, shape (b). }
  NODE_TYPEREF_DOT = 'typerefDot';
  NODE_CALL        = 'exprCall';
  NODE_PARENS      = 'exprParens';
  NODE_SUBSCRIPT   = 'exprSubscript';
  { The grammar aliases exprAs to exprBinary: `x as T` is told apart by its operator node. }
  OP_NODE_AS       = 'kAs';
  NODE_BINARY      = 'exprBinary';
  NODE_WITH        = 'with';
  FIELD_LHS        = 'lhs';
  FIELD_RHS        = 'rhs';
  FIELD_OP         = 'operator';
  FIELD_ENTITY     = 'entity';
  FIELD_ARGS       = 'args';
  OP_IS            = 'is';
  CRACKER_SUFFIXES: array[0..2] of string = ('access', 'cracker', 'hack'); { FP-18: protected-access idiom class names }
  ROOT_CLASS       = 'tobject';
  OVERLOAD_WORD    = 'overload';
  { How many aliases of an alias are followed. }
  MAX_ALIAS_HOPS   = 4;
  { Storage of the signed and unsigned integer types and the floats: a rank, not a promise of sizeof. }
  WIDTH_FLOAT_BASE = 100;
  NODE_ASSIGN      = 'assignment';
  OP_NODE_ASSIGN   = 'kAssign';
  SELF_WORD        = 'Self';
  ADDREF_NAME      = '_AddRef';
  { Bases whose _AddRef / _Release do nothing. }
  XML_DOCUMENT  = 'txmldocument'; { a TComponent that counts its references while it has no owner }
  NON_REFCOUNTED: array[0..2] of string = ('tcomponent', 'tnorefcountobject', 'tsingletonimplementation');
  { How far a nested routine's parents are climbed to reach its class. }
  MAX_PARENT_HOPS  = 8;
  CLASS_COMPONENT  = 'tcomponent';
  CLASS_THREAD     = 'tthread';
  FIELD_BODY       = 'body';
  VIA_CTOR         = 'ctor';
  VIA_RESULT       = 'result';
  VIA_CAST         = 'cast';
  KEYWORD_NODE_PREFIX = 'k';
  NIL_WORD         = 'nil';
  { A call that ends the object's life, or hands the job to the object. }
  FREE_WORDS_RX    = '\b(free|destroy|release|disposeof|freeandnil|freeonterminate)\b';
  CLASS_INTERFACED = 'tinterfacedobject';
  { PREC28-B: a cast to an interface inside the with block hands the new object to a counted reference }
  INTERFACE_CAST_RX = '\bI[A-Z]\w*\s*\(';
  SEV_WARNING      = 'warning';
  SEV_HINT         = 'hint';
  { Bits of the line in a position key; a column stays far below 2^20. }
  POS_LINE_SHIFT   = 20;
  NODE_LAMBDA      = 'lambda';
  NODE_DEFPROC     = 'defProc';
  DOT_SEP    = '.';
  { 2.4 CASTFN24: the symbol kinds that name a type, and the unit every file sees first. }
  TYPE_SYMBOL_KINDS = [skClass, skInterface, skRecord, skEnum, skTypeAlias];
  SYSTEM_UNIT      = 'system';
  FIELD_HEADER     = 'header';
  FIELD_NAME       = 'name';
  { The classes whose members are not thread-safe, by leaf name. TCustomForm is listed beside
    TControl because the FMX and VCL TForm homonyms intersect above TControl. Parallel arrays. }
  UI_ROOTS: array[0..4] of string = ('tcontrol', 'tcustomform', 'tapplication', 'tscreen', 'tfmxobject');
  UI_ROOT_NAMES: array[0..4] of string = ('TControl', 'TCustomForm', 'TApplication', 'TScreen', 'TFmxObject');
  { A bare member of a form may be declared on these, above the homonym intersection. }
  UI_FORM_BASES: array[0..2] of string = ('tcontrol', 'twincontrol', 'tscrollingwincontrol');
  ROOT_APPLICATION = 'tapplication';
  ROOT_SCREEN      = 'tscreen';
  ROOT_APPLICATION_NAME = 'TApplication';
  { Data of TObject and TComponent: no window, no message, no paint. }
  UI_SAFE_MEMBERS: array[0..13] of string = ('classname', 'classtype', 'classinfo', 'classparent', 'inheritsfrom',
    'unitname', 'qualifiedclassname', 'tag', 'name', 'gethashcode', 'tostring', 'equals', 'fieldaddress', 'instancesize');
  UI_SAFE_APP_MEMBERS: array[0..2] of string = ('terminated', 'exename', 'handle');
  LF_BYTE = 10;
  HALT_REVIEW_LINES = 2; { the call's own line and the one above it }
  MARSHAL_CALLS: array[0..2] of string = ('synchronize', 'queue', 'forcequeue');
  THREAD_STARTS: array[0..4] of string = ('tthread.createanonymousthread', 'ttask.run', 'ttask.create', 'ttask.future', 'tparallel.for');
  { Upper case: a body that names a main-thread check took care of itself. }
  GUARD_WORDS: array[0..1] of string = ('MAINTHREAD', 'CURRENTTHREAD');
  SELF_MARSHAL_WORDS: array[0..1] of string = ('SYNCHRONIZE', 'QUEUE');
  THREAD_ROOT      = 'tthread';
  EXECUTE_NAME     = 'Execute';
  CREATE_NAME      = 'Create';
  APPLICATION_NAME = 'Application';
  SCREEN_NAME      = 'Screen';
  FORMS_UNIT_RX    = '\bforms\b';
  { Units whose own `Application` shadows the one of Forms. }
  OTHER_APP_UNIT_RX = '\b(svcmgr|webbroker)\b';
  GENERIC_ARGS_RX  = '<[^>]*>';
  { As ui-access-in-thread-transitive walks. }
  MAX_THREAD_HOPS  = 5;
  { How much of an expression a message quotes. }
  MAX_QUOTED_EXPR  = 60;
  { Appended to a finding whose thread class nothing in the project constructs (1.47 U1). }
  NEVER_BUILT_LABEL = ' (class never constructed)';
  { quit-from-thread: routines that end the process or post WM_QUIT (lower case); Terminate counts only on Application. }
  QUIT_ROUTINES: array[0..2] of string = ('postquitmessage', 'halt', 'exitprocess');
  QUIT_TERMINATE   = 'terminate';
  QUIT_APPLICATION = 'application';
  QUIT_QUALIFIERS: array[0..2] of string = ('windows', 'winapi.windows', 'system');

type
  /// <summary>The ref_types row of one reference, as read for one file.</summary>
  TRefFact = record
    Name        : string;
    SymbolId    : Int64 ;
    TypeSymbolId: Int64 ;
    TypeQName   : string;
    Via         : string;
    Enclosing   : Int64 ;
    { Two refs at one position disagree on the type: no answer. }
    Conflict    : Boolean;
    /// <summary>The project symbol ANY row at this position binds to; 0 when none does.</summary>
    MemberSym   : Int64;
    /// <summary>The certain call_edges target of any row at this position; 0 when none.</summary>
    CallTarget  : Int64;
    /// <summary>1.63 F6: ref_subscript_types -- the type of `Name[..]` this ref heads; '' none.</summary>
    SubQName    : string;
    /// <summary>1.63 F6: the project type id of SubQName; 0 a type the project does not declare.</summary>
    SubTypeId   : Int64;
  end;

  /// <summary>One thing thread code does: a UI access, or a resolved call.</summary>
  TThreadTouch = record
    IsCall   : Boolean;
    StartLine: Integer;
    StartCol : Integer;
    EndLine  : Integer;
    EndCol   : Integer;
    /// <summary>The access as a message quotes it; for a call, the callee as written.</summary>
    Text     : string;
    Target   : Int64;
  end;

  /// <summary>What a routine does when a thread runs it.</summary>
  TRoutineThreadFacts = record
    /// <summary>Its first UI access and where; '' when it has none or protects itself.</summary>
    Witness: string;
    /// <summary>Its first process-ending call (Halt, PostQuitMessage, ...) and where; '' when it has none.</summary>
    QuitWitness: string;
    Callees: TArray<Int64>;
  end;

  /// <summary>The nearest UI access over resolved calls from one routine.</summary>
  TThreadReach = record
    Path   : string;
    Witness: string;
  end;

  /// <summary>What the rules need to know about one type.</summary>
  TTypeFacts = record
    Known     : Boolean;
    IsClass   : Boolean;
    IsIntf    : Boolean;
    /// <summary>The written or declared name, for messages.</summary>
    Name      : string;
    /// <summary>Lower-case leaf names of the type and of every ancestor.</summary>
    Closure   : TArray<string>;
    /// <summary>Like Closure, but with the ancestors of EVERY declaration a homonym stands for: a name missing here is no ancestor.</summary>
    Possible  : TArray<string>;
    /// <summary>False when some ancestor could not be followed.</summary>
    Complete  : Boolean;
    /// <summary>The type's symbol in the project index; 0 for a library type or a homonym.</summary>
    SymbolId  : Int64;
    /// <summary>The name stands for several types, so it identifies none of them.</summary>
    Homonym   : Boolean;
    /// <summary>Some ancestor was followed through a library homonym, so Closure is the
    /// intersection of several ancestries: an ancestor missing from it may still be an ancestor
    /// of the declaration the compiler picks. Proves presence, never absence (v152 FPS).</summary>
    HomonymBase: Boolean;
    /// <summary>Declared `class sealed`; of a homonym, every one of them.</summary>
    Sealed    : Boolean;
    /// <summary>The names of Closure that are the project's own class of an RTL, VCL or FMX root's name.</summary>
    OwnRoots  : TArray<string>;
    /// <summary>True when the type or an ancestor of it has this lower-case leaf name.</summary>
    function HasAncestor(const ALeaf: string): Boolean;
    /// <summary>True when some declaration of the type or of an ancestor leads to this lower-case leaf name.</summary>
    function MayHaveAncestor(const ALeaf: string): Boolean;
    /// <summary>Adds a class to OwnRoots when it has a root's name and is not the root itself.</summary>
    procedure NoteOwnRoot(const AClass: TSymbol);
  end;

  /// <summary>The static type of one expression.</summary>
  TExprType = record
    Known: Boolean;
    Facts: TTypeFacts;
  end;

  { 2.0 LINTSPEED: one file's refs by position, shared by the readers of a run (TExprTypeReader.BeginRunMemo). }
  IRefMap = interface
    ['{6E0B2F4A-9C1D-4E57-B3A8-2D7F51C0E964}']
    function Map: TDictionary<Int64, TRefFact>;
  end;

  TRefMap = class(TInterfacedObject, IRefMap)
  strict private
    FMap: TDictionary<Int64, TRefFact>;
  public
    constructor Create;
    destructor Destroy; override;
    function Map: TDictionary<Int64, TRefFact>;
  end;

  /// <summary>One event of a form file.</summary>
  TFormEvent = record
    Event : string; { the property, Properties.OnChange for a part of the component }
    Sender: string; { the class of the component }
    Form  : string; { the class of the form }
    FileId: Int64;
  end;

  /// <summary>Which components call a method through a form file, and whether anything else can.</summary>
  /// <remarks>Reads the form files of the index on the first question. The query belongs to the caller.</remarks>
  TFormEvents = class
  strict private
    FQuery: TFDQuery;
    FNamed: TDictionary<string, TArray<TFormEvent>>; { method name -> the events that name it; nil = not read yet }
    procedure Load;
  public
    constructor Create(const AQuery: TFDQuery);
    destructor Destroy; override;
    /// <summary>The events that call the method whose body starts at a line, when only form files name it.</summary>
    /// <param name="AFileId">The unit.</param>
    /// <param name="ALine">First line of the body.</param>
    /// <param name="AClass">The class the method belongs to.</param>
    /// <param name="AFormId">The form file of the unit, 0 without one.</param>
    /// <returns>Every event with the method's name, also those of other forms; nil when the code names the method too.</returns>
    function EventsOf(AFileId: Int64; ALine: Integer; out AClass: string; out AFormId: Int64): TArray<TFormEvent>;
  end;

  /// <summary>One run over a project index.</summary>
  TRefTypeScan = class  // dl:ok god-class@9eb0, high-response@9eb0 -- REVIEWED 2026-11-05: one scan and its caches; the rules share the type closure and the per-file ref map, and splitting them would only pass that state around
    strict private
      FStore   : ISymbolStore;
      FLib     : ISymbolStore;
      FRules   : TArray<string>;
      FFindings: TList<TLintFinding>;
      FRefs    : TDictionary<Int64, TRefFact>; { the map of FRefMap; never changed once loaded }
      FRefMap  : IRefMap;
      { 2.1 N27: the ref maps this scan has loaded, by file id, at most REF_CACHE_FILES of them. A thread
        reach (RoutineFacts) switches to a callee's file and back; each switch re-read both files' refs. }
      FRefCache: TDictionary<Int64, IRefMap>;
      FByName  : TDictionary<string, TTypeFacts>;
      FById    : TDictionary<Int64, TTypeFacts>;
      FLibName : TDictionary<string, TTypeFacts>;
      { 2.4 CASTFN24: a homonym type name resolved through the scanned file's scope. FTypeRows = the
        type rows of one name ('p|' project, 'l|' library + leaf); FScoped = the facts of the one unit
        the scope picked ('p|'/'l|' + unit + '|' + leaf); FUsesOf = per file, 'system' then its uses
        (interface, then implementation, as written). FFileUnit / FFileUses = the file now scanned. }
      FTypeRows: TDictionary<string, TArray<TSymbol>>;
      FScoped  : TDictionary<string, TTypeFacts>;
      FUsesOf  : TDictionary<Int64, TArray<string>>;
      FFileUnit: string;
      FFileUses: TArray<string>;
      FQuery   : TFDQuery;
      FPath    : string;
      FFileId  : Int64;
      FSrc     : TBytes;
      FSymbols : TDictionary<Int64, TSymbol>;
      FAliasOf : TDictionary<string, string>; { type name -> what ResolveAlias answers; the lookup was per ARGUMENT }
      FFormEvents: TFormEvents;
      FTests   : TClassTests; { the class tests of the current file, for unsafe-typecast-without-is; nil = the rule is off }
      FWithDepth: Integer;
      FTyped    : Boolean; { 2.2 LSPS4: inside unsafe-typecast-without-is, StaticType may fall back to a DelphiLSP fact }
      { 1.63 F6: 0 not probed yet, 1 the index has ref_subscript_types, 2 it has not }
      FSubProbe: Integer;
      { 2.2 PERF22A: LoadRefs' own query, its SQL set once per scan so the statement stays prepared
        (FQuery's SQL changes between the probes and ClassNeverConstructed) }
      FRefQuery: TFDQuery;
      FOwnRefCount: TArray<string>;
      FOwnRefCountRead: Boolean;
      { ui-access-in-thread-typed }
      FTouches : TList<TThreadTouch>;
      FSelfFacts: TTypeFacts;
      FRoutineFacts: TDictionary<Int64, TRoutineThreadFacts>;
      FReach   : TDictionary<Int64, TThreadReach>;
      FQuitReach: TDictionary<Int64, TThreadReach>;
      FUiOwners: TDictionary<string, TArray<string>>;
      FEmitted : TDictionary<Int64, Boolean>;
      FHidden  : TDictionary<string, Boolean>; { file unit + name -> IsOutOfSight }
      { True while the Execute being checked belongs to a class nothing constructs (1.47 U1). }
      FNeverBuilt: Boolean;
      function SeesOwnClass(const ALeaf: string): Boolean;
      function IsOutOfSight(const ALeaf: string): Boolean;
      function DescendsFromRoot(const AFacts: TTypeFacts; const ARoot: string): Boolean;
      function ClassNeverConstructed(const ALeaf: string): Boolean;
      function UiRootOf(const AFacts: TTypeFacts): string;
      function SourceNames(const APattern: string): Boolean;
      function UiGlobalRoot(const ANode: TTSNode): string;
      function IsUiMember(const AName: string; const AFacts: TTypeFacts): Boolean;
      function RoutineClassFacts(const ANode: TTSNode): TTypeFacts;
      function BodyNames(const ABody: TTSNode; const AWords: array of string): Boolean;
      procedure AddTouch(const ANode: TTSNode; AIsCall: Boolean; const AText: string; ATarget: Int64);
      procedure AddAccess(const ANode: TTSNode; const ATypeName, ARoot: string);
      procedure CollectDot(const ANode: TTSNode);
      function IsPostMessageHandle(const ANode: TTSNode; const AMember: string): Boolean;
      procedure CollectBare(const ANode: TTSNode);
      procedure CollectThreadCode(const ANode: TTSNode);
      procedure CollectBody(const ABody: TTSNode);
      function FindDefProc(const ANode: TTSNode; ALine: Integer): TTSNode;
      function SwitchToFile(AFileId: Int64): Boolean;
      function RoutineFacts(AId: Int64): TRoutineThreadFacts;
      function ReachOf(ATarget: Int64; out AReach: TThreadReach; AQuit: Boolean = False): Boolean;
      function QuitHitOf(const ANode: TTSNode): string;
      function FirstQuit(const ANode: TTSNode; out ALine: Integer): string;
      procedure EmitThreadFinding(const ATouch: TThreadTouch; const AMessage: string; const ARuleId: string = UI_ACCESS_IN_THREAD_TYPED_RULE);
      procedure EmitReach(const ATouch: TThreadTouch; const AEntry: string);
      procedure CheckThreadBody(const ABody: TTSNode; const AEntry: string);
    procedure CheckQuits(const ANode: TTSNode; const AEntry: string);
    function IsReviewedHalt(const ANode: TTSNode): Boolean;
      procedure CheckExecuteEntry(const ANode: TTSNode);
      procedure CheckThreadStart(const ANode: TTSNode);
      function Wants(const ARuleId: string): Boolean;
      function Text(const ANode: TTSNode): string;
      function FactAt(const ANode: TTSNode; out AFact: TRefFact): Boolean;
      procedure LoadRefs(AFileId: Int64);
      procedure Emit(const ARuleId: string; const ANode: TTSNode; const AMessage: string; const ASeverity: string = SEV_WARNING);
      function ClosureFromStore(const AStore: ISymbolStore; const ASym: TSymbol; AOutermost: Boolean;
        var AFacts: TTypeFacts): Boolean;
      function FactsOfSymbol(const AStore: ISymbolStore; const ASym: TSymbol; AOutermost: Boolean): TTypeFacts;
      function MergeSymbols(const AStore: ISymbolStore; const ASyms: TArray<TSymbol>; const AName: string;
        AOutermost: Boolean): TTypeFacts;
      function LibraryFacts(const ALeaf: string): TTypeFacts;
      procedure LoadFileScope(AFileId: Int64; const APath: string);
      function TypeRows(AFromLib: Boolean; const ALeaf: string): TArray<TSymbol>;
      function VisibleFacts(const ALeaf, AQualifier: string; const AMerged: TTypeFacts): TTypeFacts;
      function FactsOfName(const AName: string): TTypeFacts;
      function FactsOfId(AId: Int64): TTypeFacts;
      function WrittenType(const ANode: TTSNode): TTypeFacts;
      function CastTarget(const ANode: TTSNode; out AFacts: TTypeFacts; out AOperand: TTSNode): Boolean;
      function StaticType(const ANode: TTSNode): TExprType;
      function TypedFallback(const AName: TTSNode): TExprType;
      { 1.63 F6: `A[i]` / `a.B[i]` / `M[i][j]` typed from the ref_subscript_types row of the name the
        subscripts follow; unknown without that row, inside a with body for a bare head, or on another shape. }
      function SubscriptType(const ANode: TTSNode): TExprType;
      function CastParts(const ANode: TTSNode; out ATarget: TTypeFacts; out AOperand: TTSNode): Boolean;
      procedure CheckUpcastThenDowncast(const ANode: TTSNode; const AOuter: TTypeFacts; const AOperand: TTSNode);
      procedure CheckRedundantCast(const ANode: TTSNode; const AOuter: TTypeFacts; const AOperand: TTSNode);
      function IsOwnCracker(const AOuter: TTypeFacts): Boolean;
      function IsSenderOfForm(const ANode: TTSNode; const AOperand: string; const ATarget: TTypeFacts): Boolean;
      procedure CheckUnsafeCast(const ANode: TTSNode; const AOuter: TTypeFacts; const AOperand: TTSNode);
    /// <summary>The paired-variable guard of unsafe-typecast-without-is (2.5 FPFIX25-7B): `Y:= X; if X is T then T(Y)`.</summary>
    /// <param name="ANode">The cast; its enclosing routine is searched.</param>
    /// <param name="AY">The cast operand, a plain identifier.</param>
    /// <param name="AClass">The cast's target class.</param>
    /// <returns>True when every assignment to AY in the routine is `AY:= X` from the SAME plain identifier X, the first one ends before the cast, X is not assigned at or after it, and an `X is AClass` guard exists in the file; anything else is False (fail-closed).</returns>
    function IsPairedGuarded(const ANode: TTSNode; const AY, AClass: string): Boolean;
      procedure CheckCast(const ANode: TTSNode);
      function MayBeTheOwner(const AArg: TTSNode): Boolean;
    procedure CheckWith(const ANode: TTSNode);
      function OwnRefCountClasses: TArray<string>;
    function CountsReferences(const AClass: TTypeFacts): Boolean;
      function SelfType(const AAssignLhs: TTSNode): TExprType;
      procedure CheckAssign(const ANode: TTSNode);
      function SymbolOf(AId: Int64): TSymbol;
      function ResolveAlias(const ATypeName: string): string;
      function NumericName(const ANode: TTSNode; out AFact: TRefFact): Boolean;
      procedure CheckArguments(const ANode: TTSNode);
      function InAssert(const ANode: TTSNode): Boolean;
    procedure CheckIs(const ANode: TTSNode);
      procedure Walk(const ANode: TTSNode);
    public
      constructor Create(const AStore, ALibStore: ISymbolStore; const ARules: TArray<string>);
      destructor Destroy; override;
      /// <summary>Scans one file of the index.</summary>
      procedure ScanFile(AFileId: Int64);
      /// <summary>True when the index carries the ref_types table.</summary>
      function HasFact: Boolean;
      /// <summary>Points the scan at one file's refs and source, for ExprTypeLeaf.</summary>
      procedure Attach(AFileId: Int64; const ASrc: TBytes);
      /// <summary>The static type leaf of an expression; False when no fact answers.</summary>
      function ExprTypeLeaf(const ANode: TTSNode; out ALeaf: string): Boolean;
      { True when a name in ANode may bind to a member of an enclosing with-subject. }
      class function InWithScope(const ANode: TTSNode): Boolean; static;
      { The identifier whose ref carries the type of the (parens-free) expression; null when none. }
      class function LastHopName(const AInner: TTSNode): TTSNode; static;
      { ExprTypeLeaf inside a with scope: answers only on proof, see TExprTypeReader.TypeLeafOf. }
      function WithProofLeaf(const AInner: TTSNode; out ALeaf: string): Boolean;
      /// <summary>Descent of a type name from an ancestor leaf over the closure.</summary>
      function DescentOf(const ATypeLeaf, AAncestorLeaf: string): TDescent;
      /// <summary>The findings so far, in scan order.</summary>
      function Findings: TArray<TLintFinding>;
  end;

/// <summary>Bytes of a numeric type name, plus WIDTH_FLOAT_BASE for a float; 0 for any other type.</summary>
function NumericWidth(const ALowerType: string): Integer;  // dl:ok too-many-exit-points@84aa -- REVIEWED 2026-11-05: guard clauses, each declining a shape the rule cannot prove
const
  WIDTH_1: array[0..1] of string = ('shortint', 'byte');
  WIDTH_2: array[0..1] of string = ('smallint', 'word');
  WIDTH_4: array[0..5] of string = ('integer', 'longint', 'cardinal', 'longword', 'fixedint', 'fixeduint');
  WIDTH_8: array[0..5] of string = ('int64', 'uint64', 'nativeint', 'nativeuint', 'intptr', 'uintptr');
  BYTES_1 = 1; BYTES_2 = 2; BYTES_4 = 4; BYTES_8 = 8;
begin
  Result:= 0;
  for var S: string in WIDTH_1 do if S = ALowerType then Exit(BYTES_1);
  for var S: string in WIDTH_2 do if S = ALowerType then Exit(BYTES_2);
  for var S: string in WIDTH_4 do if S = ALowerType then Exit(BYTES_4);
  for var S: string in WIDTH_8 do if S = ALowerType then Exit(BYTES_8);
  if ALowerType = 'single' then Exit(WIDTH_FLOAT_BASE + BYTES_4);
  if (ALowerType = 'double') or (ALowerType = 'real') then Exit(WIDTH_FLOAT_BASE + BYTES_8);
end;

/// <summary>The by-value parameter types of a routine signature in order; '' for a
/// var / out / untyped / array parameter, which never narrows.</summary>
function ParamTypes(const ASignature: string): TArray<string>;
begin
  Result:= nil;
  var Open: Integer:= ASignature.IndexOf('(');
  if Open < 0 then Exit;
  var Depth: Integer:= 0;
  var Close: Integer:= -1;
  for var I: Integer:= Open to ASignature.Length - 1 do
  begin
    if ASignature.Chars[I] = '(' then Inc(Depth)
    else if ASignature.Chars[I] = ')' then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        Close:= I;
        Break;
      end;
    end;
  end;
  if Close < 0 then Exit;
  for var Part: string in ASignature.Substring(Open + 1, Close - Open - 1).Split([';']) do
  begin
    var P: string:= Part.Trim;
    var Colon: Integer:= P.IndexOf(':');
    var Names: string:= if Colon >= 0 then P.Substring(0, Colon) else P;
    var TypeText: string:= '';
    if Colon >= 0 then TypeText:= P.Substring(Colon + 1).Split(['='])[0].Trim;
    var Low: string:= Names.Trim.ToLower;
    if Low.StartsWith('var ') or Low.StartsWith('out ') then TypeText:= '';
    for var N: string in Names.Split([',']) do
      Result:= Result + [TypeText];
  end;
end;

function IsAsNode(const ANode: TTSNode): Boolean;
begin
  Result:= (ANode.NodeType = NODE_BINARY) and (not ANode.ChildByField(FIELD_OP).IsNull)
    and (ANode.ChildByField(FIELD_OP).NodeType = OP_NODE_AS);
end;

function LeafOf(const AName: string): string;
var
  Dot: Integer;
begin
  Result:= AName.Trim;
  Dot   := Result.LastDelimiter('.');
  if Dot >= 0 then Result:= Result.Substring(Dot + 1);
end;

function TTypeFacts.HasAncestor(const ALeaf: string): Boolean;
begin
  Result:= False;
  for var S: string in Closure do
    if S = ALeaf then Exit(True);
end;

function TTypeFacts.MayHaveAncestor(const ALeaf: string): Boolean;
begin
  Result:= HasAncestor(ALeaf) or MatchStr(ALeaf, Possible);
end;

{ True for a class of the project, not one that comes with Delphi. }
function IsOwnClass(const ASym: TSymbol): Boolean;
begin
  Result:= (ASym.Kind = skClass) and not (ASym.QualifiedName.StartsWith('Vcl.', True) or ASym.QualifiedName.StartsWith('FMX.', True)
    or ASym.QualifiedName.StartsWith('System.', True));
end;

procedure TTypeFacts.NoteOwnRoot(const AClass: TSymbol);
begin
  var LName: string:= AClass.Name.ToLower;
  if (MatchStr(LName, UI_ROOTS) or (LName = THREAD_ROOT)) and IsOwnClass(AClass) then OwnRoots:= OwnRoots + [LName];
end;

function PosKey(ALine, ACol: Integer): Int64;
begin
  Result:= (Int64(ALine) shl POS_LINE_SHIFT) or Int64(ACol);
end;

constructor TRefMap.Create;
begin
  inherited Create;
  FMap:= TDictionary<Int64, TRefFact>.Create;
end;

destructor TRefMap.Destroy;
begin
  FMap.Free;
  inherited Destroy;
end;

function TRefMap.Map: TDictionary<Int64, TRefFact>;
begin
  Result:= FMap;
end;

{ The open run (TExprTypeReader.BeginRunMemo): the last file's loaded refs and whether the store has the
  ref_types table. Belongs to the thread that opened it; a scan on any other thread loads for itself. }
type
  TRefRun = record
    Thread  : TThreadID   ; { 0 = no run open }
    Store   : ISymbolStore; { the store Refs and HasFact are about }
    FileId  : Int64       ;
    Refs    : IRefMap     ;
    FactSeen: Boolean     ; { HasFact was asked of Store }
    HasFact : Boolean     ;
  end;

var
  GRefRun: TRefRun;
  GRefLoads: Integer; { RefTypeRefLoads }
  GRefPrepares: Integer; { RefTypeRefPrepares }

function RefTypeRefLoads: Integer;
begin
  Result:= GRefLoads;
end;

procedure ResetRefTypeRefLoads;
begin
  GRefLoads:= 0;
  GRefPrepares:= 0;
end;

function RefTypeRefPrepares: Integer;
begin
  Result:= GRefPrepares;
end;

{ True while a run is open on this thread; what it kept about another store is dropped. }
function RefRunFor(const AStore: ISymbolStore): Boolean;
begin
  Result:= (GRefRun.Thread <> 0) and (GRefRun.Thread = TThread.CurrentThread.ThreadID);
  if not Result or (GRefRun.Store = AStore) then Exit;
  GRefRun.Store   := AStore;
  GRefRun.FileId  := 0;
  GRefRun.Refs    := nil;
  GRefRun.FactSeen:= False;
end;

class procedure TExprTypeReader.BeginRunMemo;
begin
  EndRunMemo;
  GRefRun.Thread:= TThread.CurrentThread.ThreadID;
end;

class procedure TExprTypeReader.EndRunMemo;
begin
  GRefRun:= Default(TRefRun);
end;

constructor TFormEvents.Create(const AQuery: TFDQuery);
begin
  inherited Create;
  FQuery:= AQuery;
end;

destructor TFormEvents.Destroy;
begin
  FNamed.Free;
  inherited;
end;

{ A component without a name has its class as the name of its symbol. An index without the table of the form properties has no events. }
procedure TFormEvents.Load;
const
  TABLE_SQL = 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''dfm_properties''';
  EVENTS_SQL = 'SELECT lower(p.value_text), p.name, p.file_id, ' +
    '(SELECT COALESCE(c.signature, c.name) FROM symbols c WHERE c.file_id = p.file_id AND c.kind IN (''form'', ''component'') ' +
    'AND c.start_line <= p.start_line AND c.end_line >= p.start_line ORDER BY c.start_line DESC LIMIT 1), ' +
    '(SELECT r.signature FROM symbols r WHERE r.file_id = p.file_id AND r.kind = ''form'' LIMIT 1) ' +
    'FROM refs b JOIN dfm_properties p ON p.file_id = b.file_id AND p.start_line = b.start_line AND p.value_text = b.name_text ' +
    'WHERE b.kind = ''event-binding''';
var
  Known: TArray<TFormEvent>;
begin
  FNamed:= TDictionary<string, TArray<TFormEvent>>.Create;
  FQuery.SQL.Text:= TABLE_SQL;
  FQuery.Open;
  var IsThere: Boolean:= not FQuery.Eof;
  FQuery.Close;
  if not IsThere then Exit;
  FQuery.SQL.Text:= EVENTS_SQL;
  FQuery.Open;
  try
    while not FQuery.Eof do
    begin
      var One: TFormEvent;
      var Method: string:= FQuery.Fields[0].AsString;
      One.Event := FQuery.Fields[1].AsString;
      One.FileId:= FQuery.Fields[2].AsLargeInt;
      One.Sender:= FQuery.Fields[3].AsString;
      One.Form  := FQuery.Fields[4].AsString;
      if not FNamed.TryGetValue(Method, Known) then Known:= nil;
      FNamed.AddOrSetValue(Method, Known + [One]);
      FQuery.Next;
    end;
  finally
    FQuery.Close;
  end;
end;

function TFormEvents.EventsOf(AFileId: Int64; ALine: Integer; out AClass: string; out AFormId: Int64): TArray<TFormEvent>;
const
  METHOD_SQL = 'SELECT m.id, lower(m.name), c.name, COALESCE(f.form_file_id, 0) FROM symbols m JOIN symbols c ON c.id = m.parent_id ' +
    'JOIN files f ON f.id = m.file_id WHERE m.file_id = :f AND m.impl_start_line = :l AND c.kind = ''class''';
  USE_SQL = 'SELECT 1 FROM refs WHERE name_text = :n COLLATE NOCASE AND kind <> ''event-binding'' AND COALESCE(symbol_id, :s) = :s LIMIT 1';
begin
  Result := nil;
  AClass := '';
  AFormId:= 0;
  if FNamed = nil then Load;
  if FNamed.Count = 0 then Exit;
  FQuery.SQL.Text:= METHOD_SQL;
  FQuery.ParamByName('f').AsLargeInt:= AFileId;
  FQuery.ParamByName('l').AsInteger:= ALine;
  FQuery.Open;
  if FQuery.Eof then
  begin
    FQuery.Close;
    Exit;
  end;
  var Id: Int64:= FQuery.Fields[0].AsLargeInt;
  var Name: string:= FQuery.Fields[1].AsString;
  AClass := FQuery.Fields[2].AsString;
  AFormId:= FQuery.Fields[3].AsLargeInt;
  FQuery.Close;
  if not FNamed.TryGetValue(Name, Result) then Exit;
  FQuery.SQL.Text:= USE_SQL;
  BindText(FQuery.ParamByName('n'), Name);
  FQuery.ParamByName('s').AsLargeInt:= Id;
  FQuery.Open;
  if not FQuery.Eof then Result:= nil;
  FQuery.Close;
end;

constructor TRefTypeScan.Create(const AStore, ALibStore: ISymbolStore; const ARules: TArray<string>);
begin
  inherited Create;
  FStore   := AStore;
  FLib     := ALibStore;
  FRules   := ARules;
  FFindings:= TList<TLintFinding>.Create;
  FRefMap  := TRefMap.Create;
  FRefs    := FRefMap.Map;
  FRefCache:= TDictionary<Int64, IRefMap>.Create;
  FByName  := TDictionary<string, TTypeFacts>.Create;
  FById    := TDictionary<Int64, TTypeFacts>.Create;
  FLibName := TDictionary<string, TTypeFacts>.Create;
  FTypeRows:= TDictionary<string, TArray<TSymbol>>.Create;
  FScoped  := TDictionary<string, TTypeFacts>.Create;
  FUsesOf  := TDictionary<Int64, TArray<string>>.Create;
  FSymbols := TDictionary<Int64, TSymbol>.Create;
  FAliasOf := TDictionary<string, string>.Create;
  FTouches := TList<TThreadTouch>.Create;
  FRoutineFacts:= TDictionary<Int64, TRoutineThreadFacts>.Create;
  FReach   := TDictionary<Int64, TThreadReach>.Create;
  FQuitReach:= TDictionary<Int64, TThreadReach>.Create;
  FUiOwners:= TDictionary<string, TArray<string>>.Create;
  FEmitted := TDictionary<Int64, Boolean>.Create;
  FHidden  := TDictionary<string, Boolean>.Create;
  FQuery   := TFDQuery.Create(nil);
  FQuery.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
  { 2.1 N27: every read here is Open, a forward walk and Close -- no row is kept in the dataset }
  FQuery.FetchOptions.Unidirectional:= True;
  AttachQueryReuse(FQuery); { 1.70 FIXR1: long-lived; see DRagLint.Storage.SQLite.QUERY_REPREPARE_AT }
  FFormEvents:= TFormEvents.Create(FQuery);
  FRefQuery:= TFDQuery.Create(nil);
  FRefQuery.Connection:= FQuery.Connection;
  FRefQuery.FetchOptions.Unidirectional:= True;
  AttachQueryReuse(FRefQuery);
end;

destructor TRefTypeScan.Destroy;
begin
  FRefQuery.Free;
  FFormEvents.Free;
  FQuery.Free;
  FEmitted.Free;
  FHidden.Free;
  FUiOwners.Free;
  FQuitReach.Free;
  FReach.Free;
  FRoutineFacts.Free;
  FTouches.Free;
  FAliasOf.Free;
  FSymbols.Free;
  FTests.Free;
  FUsesOf.Free;
  FScoped.Free;
  FTypeRows.Free;
  FLibName.Free;
  FById.Free;
  FByName.Free;
  FRefCache.Free;
  FFindings.Free;
  inherited Destroy;
end;

function TRefTypeScan.HasFact: Boolean;
begin
  var InRun: Boolean:= RefRunFor(FStore);
  if InRun and GRefRun.FactSeen then Exit(GRefRun.HasFact);
  FQuery.SQL.Text:= 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''ref_types''';
  FQuery.Open;
  try
    Result:= not FQuery.Eof;
  finally
    FQuery.Close;
  end;
  if not InRun then Exit;
  GRefRun.HasFact := Result;
  GRefRun.FactSeen:= True;
end;

function TRefTypeScan.Findings: TArray<TLintFinding>;
begin
  Result:= FFindings.ToArray;
end;

function TRefTypeScan.Wants(const ARuleId: string): Boolean;
begin
  Result:= False;
  for var S: string in FRules do
    if SameText(S, ARuleId) then Exit(True);
end;

function TRefTypeScan.Text(const ANode: TTSNode): string;
var
  StartIdx: Integer;
  Len     : Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  StartIdx:= Integer(ANode.StartByte);
  Len     := Integer(ANode.EndByte) - StartIdx;
  if (Len <= 0) or (StartIdx < 0) or (StartIdx + Len > Length(FSrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(FSrc, StartIdx, Len);
end;

procedure TRefTypeScan.LoadRefs(AFileId: Int64);
const
  COL_LINE = 0; COL_COL = 1; COL_NAME = 2; COL_SYM = 3; COL_ENCL = 4; COL_TID = 5; COL_QNAME = 6; COL_VIA = 7;
  COL_CALL = 8; COL_CONF = 9; COL_SUB_TID = 10; COL_SUB_QNAME = 11;
  CONFIDENCE_CERTAIN = 'certain';
  PROBE_YES = 1;
  PROBE_NO = 2;
begin
  var InRun: Boolean:= RefRunFor(FStore);
  if InRun and (GRefRun.Refs <> nil) and (GRefRun.FileId = AFileId) then
  begin
    FRefMap:= GRefRun.Refs;
    FRefs  := FRefMap.Map;
    Exit;
  end;
  { 2.1 N27: a file this scan loaded already. A map never changes once loaded, so sharing it is safe. }
  var Kept: IRefMap;
  if FRefCache.TryGetValue(AFileId, Kept) then
  begin
    FRefMap:= Kept;
    FRefs  := FRefMap.Map;
    if not InRun then Exit;
    GRefRun.Refs  := FRefMap;
    GRefRun.FileId:= AFileId;
    Exit;
  end;
  FRefMap:= TRefMap.Create; { a new one, not Clear: another reader may hold the old map }
  FRefs  := FRefMap.Map;
  AtomicIncrement(GRefLoads);
  if FSubProbe = 0 then
  begin
    FQuery.SQL.Text:= 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''ref_subscript_types''';
    FQuery.Open;
    try
      FSubProbe:= if FQuery.Eof then PROBE_NO else PROBE_YES;
    finally
      FQuery.Close;
    end;
  end;
  { 1.63 F6: an index older than 1.63 has no ref_subscript_types: two NULL columns keep one reader }
  { 2.2 PERF22A: built once per scan, so the statement stays prepared across files (the text never changes) }
  if FRefQuery.SQL.Count = 0 then
    FRefQuery.SQL.Text:= 'SELECT r.start_line, r.start_col, r.name_text, r.symbol_id, r.enclosing_symbol_id, ' +
                      '  t.type_symbol_id, t.type_qname, t.via, e.target_symbol_id, e.confidence, ' +
                      (if FSubProbe = PROBE_YES then '  s.type_symbol_id, s.type_qname ' else '  NULL, NULL ') +
                      'FROM refs r LEFT JOIN ref_types t ON t.ref_id = r.id ' +
                      { 1.68 READ168: CallTarget is read as "a CALL at this position" (AddTouch AIsCall) -- an ADDRESS
                        edge (FOnDone := HandleUI) runs nothing there, so only call rows join }
                      'LEFT JOIN call_edges e ON e.ref_id = r.id AND ' + CallsOnlyEdgeSql('e', CallEdgeKindExists(FRefQuery.Connection)) + ' ' +
                      (if FSubProbe = PROBE_YES then 'LEFT JOIN ref_subscript_types s ON s.ref_id = r.id ' else '') +
                      'WHERE r.file_id = :f';
  if not FRefQuery.Prepared then AtomicIncrement(GRefPrepares);
  FRefQuery.ParamByName('f').AsLargeInt:= AFileId;
  FRefQuery.Open;
  try
    while not FRefQuery.Eof do
    begin
      var Key: Int64:= PosKey(FRefQuery.Fields[COL_LINE].AsInteger, FRefQuery.Fields[COL_COL].AsInteger);
      var F: TRefFact:= Default(TRefFact);
      F.Name        := FRefQuery.Fields[COL_NAME].AsString;
      F.SymbolId    := FRefQuery.Fields[COL_SYM].AsLargeInt;
      F.Enclosing   := FRefQuery.Fields[COL_ENCL].AsLargeInt;
      F.TypeSymbolId:= FRefQuery.Fields[COL_TID].AsLargeInt;
      F.TypeQName   := FRefQuery.Fields[COL_QNAME].AsString;
      F.Via         := FRefQuery.Fields[COL_VIA].AsString;
      F.MemberSym   := F.SymbolId;
      if FRefQuery.Fields[COL_CONF].AsString = CONFIDENCE_CERTAIN then F.CallTarget:= FRefQuery.Fields[COL_CALL].AsLargeInt;
      { a pre-1.63 index selects bare NULLs here: FireDAC types them as strings, so AsLargeInt
        would raise EConvertError on '' -- read them only when the row carries a value }
      if not FRefQuery.Fields[COL_SUB_TID].IsNull then F.SubTypeId:= FRefQuery.Fields[COL_SUB_TID].AsLargeInt;
      F.SubQName    := FRefQuery.Fields[COL_SUB_QNAME].AsString;
      var Old: TRefFact;
      if FRefs.TryGetValue(Key, Old) then
      begin
        var NewSub: TRefFact:= F;
        var AnySym : Int64:= if F.MemberSym > 0 then F.MemberSym else Old.MemberSym;
        var AnyCall: Int64:= if F.CallTarget > 0 then F.CallTarget else Old.CallTarget;
        { A second ref at one position: an untyped one adds nothing; a typed one
          that disagrees leaves no answer. }
        if F.TypeQName = '' then F:= Old
        else if (Old.TypeQName <> '') and not SameText(Old.TypeQName, F.TypeQName) then F.Conflict:= True;
        F.MemberSym := AnySym;
        F.CallTarget:= AnyCall;
        { the subscript row follows the same rule: a disagreeing second one leaves no answer }
        if NewSub.SubQName = '' then NewSub:= Old;
        if (Old.SubQName <> '') and not SameText(Old.SubQName, NewSub.SubQName) then NewSub.SubQName:= '';
        F.SubQName := NewSub.SubQName;
        F.SubTypeId:= if F.SubQName = '' then 0 else NewSub.SubTypeId;
      end;
      FRefs.AddOrSetValue(Key, F);
      FRefQuery.Next;
    end;
  finally
    FRefQuery.Close;
  end;
  if FRefCache.Count >= REF_CACHE_FILES then FRefCache.Clear; { bounded: memory stays flat on a big project }
  FRefCache.Add(AFileId, FRefMap);
  if not InRun then Exit;
  GRefRun.Refs  := FRefMap;
  GRefRun.FileId:= AFileId;
end;

function TRefTypeScan.FactAt(const ANode: TTSNode; out AFact: TRefFact): Boolean;
begin
  AFact:= Default(TRefFact);
  Result:= (not ANode.IsNull)
    and FRefs.TryGetValue(PosKey(Integer(ANode.StartPoint.Row) + 1, Utf8ByteColToCharCol(FSrc, ANode.StartByte, ANode.StartPoint.Column) + 1), AFact)
    and (not AFact.Conflict)
    and SameText(AFact.Name, Text(ANode));
end;

procedure TRefTypeScan.Emit(const ARuleId: string; const ANode: TTSNode; const AMessage: string; const ASeverity: string);
var
  F: TLintFinding;
begin
  F:= Default(TLintFinding);
  F.RuleId   := ARuleId;
  F.Severity := ASeverity;
  F.Message  := AMessage;
  F.FileId   := FFileId;
  F.FilePath := FPath;
  F.StartLine:= Integer(ANode.StartPoint.Row) + 1;
  F.StartCol := TAstParseCache.CharCol(F.FilePath, ANode.StartPoint); { 1.52 BK-COLS2: character column }
  F.EndLine  := Integer(ANode.EndPoint.Row) + 1;
  F.EndCol   := TAstParseCache.CharCol(F.FilePath, ANode.EndPoint); { 1.52 BK-COLS2: character column }
  FFindings.Add(F);
end;

function TRefTypeScan.ClosureFromStore(const AStore: ISymbolStore; const ASym: TSymbol; AOutermost: Boolean;
  var AFacts: TTypeFacts): Boolean;
var
  Names: TList<string>;
begin
  Result:= True;
  Names := TList<string>.Create;
  try
    Names.Add(ASym.Name.ToLower);
    for var A: TTypeAncestor in AStore.GetTransitiveAncestors(ASym.Id) do
    begin
      var Leaf: string:= LeafOf(A.Name).ToLower;
      if Leaf.Contains('<') then
      begin
        { A generic base: its instantiation is a different class from a plain
          homonym, so it is kept verbatim and not followed. }
        Names.Add(Leaf);
        Result:= False;
        Continue;
      end;
      if not Names.Contains(Leaf) then Names.Add(Leaf);
      { An alias in a heritage list: the class it landed on counts too, or is-never-true calls it unrelated. }
      if (A.ResolvedName <> '') and not Names.Contains(LeafOf(A.ResolvedName).ToLower) then Names.Add(LeafOf(A.ResolvedName).ToLower);
      if A.Resolved then
      begin
        var Root: string:= LeafOf(if A.ResolvedName <> '' then A.ResolvedName else A.Name).ToLower;
        if (AStore = FStore) and (A.SymbolId > 0) and (MatchStr(Root, UI_ROOTS) or (Root = THREAD_ROOT)) then AFacts.NoteOwnRoot(AStore.GetSymbolById(A.SymbolId));
        Continue;
      end;
      if not AOutermost then
      begin
        Result:= False;
        Continue;
      end;
      var Lib: TTypeFacts:= LibraryFacts(Leaf);
      if not Lib.Known then
      begin
        Result:= False;
        Continue;
      end;
      if not Lib.Complete then Result:= False;
      if Lib.Homonym or Lib.HomonymBase then AFacts.HomonymBase:= True;
      for var N: string in Lib.Closure do
        if not Names.Contains(N) then Names.Add(N);
      AFacts.Possible:= AFacts.Possible + Lib.Possible;
    end;
    if (ASym.Kind = skClass) and not Names.Contains(ROOT_CLASS) then Names.Add(ROOT_CLASS);
    AFacts.Closure:= Names.ToArray;
  finally
    Names.Free;
  end;
end;

function TRefTypeScan.FactsOfSymbol(const AStore: ISymbolStore; const ASym: TSymbol; AOutermost: Boolean): TTypeFacts;
begin
  Result        := Default(TTypeFacts);
  Result.Known  := True;
  Result.Name   := ASym.Name;
  if AOutermost then Result.SymbolId:= ASym.Id;
  Result.IsClass:= ASym.Kind = skClass;
  Result.IsIntf := ASym.Kind = skInterface;
  Result.Sealed := Result.IsClass and SameText(ASym.Directives, CLASS_DIRECTIVE_SEALED);
  if not (Result.IsClass or Result.IsIntf) then Exit;
  if AStore = FStore then Result.NoteOwnRoot(ASym); { a class of the library is not the project's own, whatever its unit is called }
  Result.Complete:= ClosureFromStore(AStore, ASym, AOutermost, Result);
end;

function TRefTypeScan.MergeSymbols(const AStore: ISymbolStore; const ASyms: TArray<TSymbol>; const AName: string;
  AOutermost: Boolean): TTypeFacts;
begin
  Result:= Default(TTypeFacts);
  var First: Boolean:= True;
  for var S: TSymbol in ASyms do
  begin
    if S.Kind not in TYPE_SYMBOL_KINDS then Continue;
    var One: TTypeFacts:= FactsOfSymbol(AStore, S, AOutermost);
    if First then
    begin
      Result:= One;
      First := False;
      Continue;
    end;
    { A homonym: only what ALL of them agree on survives. }
    Result.Homonym := True;
    Result.SymbolId:= 0;
    Result.IsClass := Result.IsClass and One.IsClass;
    Result.IsIntf  := Result.IsIntf and One.IsIntf;
    Result.Sealed  := Result.Sealed and One.Sealed;
    Result.Complete:= Result.Complete and One.Complete;
    Result.HomonymBase:= Result.HomonymBase or One.HomonymBase;
    Result.OwnRoots:= Result.OwnRoots + One.OwnRoots;
    Result.Possible:= Result.Possible + Result.Closure + One.Possible + One.Closure;
    var Keep: TArray<string>:= nil;
    for var N: string in Result.Closure do
      if One.HasAncestor(N) then Keep:= Keep + [N];
    Result.Closure:= Keep;
  end;
  { 2.9 LINTSPEED29: the declared spelling. The answer is kept for the run, so the spelling of whoever asked first made a
    message depend on the rules that ran. A row named otherwise (TList<T>) answers with the asked name. }
  if Result.Known and not SameText(Result.Name, AName) then Result.Name:= AName;
end;

function TRefTypeScan.LibraryFacts(const ALeaf: string): TTypeFacts;
begin
  Result:= Default(TTypeFacts);
  if FLib = nil then Exit;
  var Key: string:= ALeaf.ToLower;
  if FLibName.TryGetValue(Key, Result) then Exit;
  Result:= MergeSymbols(FLib, FLib.FindSymbolsByExactName(ALeaf), ALeaf, {AOutermost=}False);
  FLibName.Add(Key, Result);
end;

{ The unit a top-level type row is declared in, lower case: its qualified name minus '.' + its name.
  A nested type yields 'unit.touter', which no uses entry names. }
function UnitOfRow(const ASym: TSymbol): string;
begin
  Result:= '';
  var Q: string:= ASym.QualifiedName;
  if Q.Length > ASym.Name.Length + 1 then
    Result:= Q.Substring(0, Q.Length - ASym.Name.Length - 1).ToLower;
end;

{ A uses entry (or a written qualifier) names a unit when it is that unit or its unit-scope-free tail
  (`StdCtrls` for Vcl.StdCtrls). }
function UnitNamed(const ARowUnit, AName: string): Boolean;
begin
  Result:= (not ARowUnit.IsEmpty) and (SameText(ARowUnit, AName) or ARowUnit.EndsWith(DOT_SEP + AName, {IgnoreCase=}True));
end;

procedure TRefTypeScan.LoadFileScope(AFileId: Int64; const APath: string);
begin
  FFileUnit:= ChangeFileExt(ExtractFileName(APath), '').ToLower;
  if FUsesOf.TryGetValue(AFileId, FFileUses) then Exit;
  var Intf: TArray<string>:= [SYSTEM_UNIT];
  var Impl: TArray<string>:= nil;
  for var U: TUnitUse in FStore.GetUnitUsesForFile(AFileId) do
  begin
    if U.Section = uusImplementation then
      Impl:= Impl + [U.UnitName.ToLower]
    else
      Intf:= Intf + [U.UnitName.ToLower];
  end;
  FFileUses:= Intf + Impl;
  FUsesOf.Add(AFileId, FFileUses);
end;

function TRefTypeScan.TypeRows(AFromLib: Boolean; const ALeaf: string): TArray<TSymbol>;
begin
  var Key: string:= (if AFromLib then 'l|' else 'p|') + ALeaf.ToLower;
  if FTypeRows.TryGetValue(Key, Result) then Exit;
  Result:= nil;
  var Store: ISymbolStore:= if AFromLib then FLib else FStore;
  for var S: TSymbol in Store.FindSymbolsByExactName(ALeaf) do
  begin
    if S.Kind in TYPE_SYMBOL_KINDS then
      Result:= Result + [S];
  end;
  FTypeRows.Add(Key, Result);
end;

{ The unit of ARows the first of ANames (search order) declares; '' when none does or when two units
  answer one entry by their tail. }
function VisibleUnit(const ARows: TArray<TSymbol>; const ANames: TArray<string>): string;
begin
  Result:= '';
  for var N: string in ANames do
  begin
    for var S: TSymbol in ARows do
      if SameText(UnitOfRow(S), N) then Exit(N);
    var Hit: string:= '';
    for var S: TSymbol in ARows do
    begin
      var U: string:= UnitOfRow(S);
      if not UnitNamed(U, N) or SameText(U, Hit) then Continue;
      { Two units answer one entry by their tail (Vcl.StdCtrls, FMX.StdCtrls for `StdCtrls`): the
        project's unit scope names decide, and the index does not hold them -- decline. }
      if not Hit.IsEmpty then Exit('');
      Hit:= U;
    end;
    if not Hit.IsEmpty then Exit(Hit);
  end;
end;

function TRefTypeScan.VisibleFacts(const ALeaf, AQualifier: string; const AMerged: TTypeFacts): TTypeFacts;
begin
  Result:= AMerged;
  var FromLib: Boolean:= False;
  var Rows: TArray<TSymbol>:= TypeRows(False, ALeaf);
  if (Length(Rows) = 0) or IsOutOfSight(ALeaf) then
  begin
    if not Assigned(FLib) then Exit;
    FromLib:= True;
    Rows   := TypeRows(True, ALeaf);
  end;
  var Open: TArray<TSymbol>:= nil;
  for var S: TSymbol in Rows do
    if not IsHiddenFrom(S, if FromLib then IN_LIBRARY else FFileId) then Open:= Open + [S];
  Rows:= Open;
  { Delphi's order: a written qualifier; else the unit itself (a project row only), then the uses
    entry listed LAST, back to System. }
  var Names: TArray<string>:= nil;
  if AQualifier.IsEmpty then
  begin
    if not FromLib then
      Names:= [FFileUnit];
    for var I: Integer:= High(FFileUses) downto 0 do
      Names:= Names + [FFileUses[I]];
  end
  else
  begin
    Names:= [AQualifier.ToLower];
  end;
  var UnitName: string:= VisibleUnit(Rows, Names);
  if UnitName.IsEmpty then Exit;
  var Key: string:= (if FromLib then 'l|' else 'p|') + UnitName + '|' + ALeaf.ToLower;
  if FScoped.TryGetValue(Key, Result) then Exit;
  Result:= Default(TTypeFacts);
  var Store: ISymbolStore:= if FromLib then FLib else FStore;
  { One unit may hold a forward and a full declaration: the full one carries the ancestry. }
  for var S: TSymbol in Rows do
  begin
    if not SameText(UnitOfRow(S), UnitName) then Continue;
    var One: TTypeFacts:= FactsOfSymbol(Store, S, {AOutermost=}not FromLib);
    if (not Result.Known) or (Length(One.Closure) > Length(Result.Closure)) then
      Result:= One;
  end;
  Result:= if Result.Known then Result else AMerged;
  Result.Name:= ALeaf;
  FScoped.Add(Key, Result);
end;

function TRefTypeScan.FactsOfName(const AName: string): TTypeFacts;
begin
  var Leaf: string:= LeafOf(AName);
  var Key : string:= Leaf.ToLower;
  if not FByName.TryGetValue(Key, Result) then
  begin
    if Leaf.Contains('<') or Leaf.Contains(' ') then
    begin
      Result:= Default(TTypeFacts);
    end
    else
    begin
      Result:= MergeSymbols(FStore, FStore.FindSymbolsByExactName(Leaf), Leaf, {AOutermost=}True);
      if not Result.Known then
        Result:= LibraryFacts(Leaf);
    end;
    FByName.Add(Key, Result);
  end;
  { 2.8: the file writes the name, and none of the project's types of that name is in its reach: a type of a library }
  if ((Result.SymbolId > 0) or Result.Homonym) and IsOutOfSight(Leaf) then Result:= LibraryFacts(Leaf); { it can have the name twice, so the choice below follows }
  if not Result.Homonym then Exit;
  { 2.4 CASTFN24 (owner ruling A): a homonym binds, at THIS site, to the one class the file's scope
    names -- the written qualifier, else the unit itself, else the last uses entry that declares it. }
  var Trimmed: string:= AName.Trim;
  var Qualifier: string:= if Trimmed.Length > Leaf.Length + 1 then Trimmed.Substring(0, Trimmed.Length - Leaf.Length - 1) else '';
  Result:= VisibleFacts(Leaf, Qualifier, Result);
end;

function TRefTypeScan.FactsOfId(AId: Int64): TTypeFacts;
begin
  if FById.TryGetValue(AId, Result) then Exit;
  Result:= FactsOfSymbol(FStore, FStore.GetSymbolById(AId), {AOutermost=}True);
  FById.Add(AId, Result);
end;

function TRefTypeScan.WrittenType(const ANode: TTSNode): TTypeFacts;
begin
  Result:= Default(TTypeFacts);
  if ANode.IsNull then Exit;
  if (ANode.NodeType <> TYPE_NODE_ID) and (ANode.NodeType <> NODE_DOT) and (ANode.NodeType <> NODE_TYPEREF_DOT) then Exit;
  { `X is Unit.TFoo` arrives as a typerefDot (v1.4.5); a cast entity or an `as`
    operand stays an exprDot. Both carry the leaf in 'rhs'. }
  var Name: TTSNode:= if ANode.NodeType = TYPE_NODE_ID then ANode else ANode.ChildByField(FIELD_RHS);
  var Fact: TRefFact;
  if FactAt(Name, Fact) and (Fact.SymbolId > 0) then
  begin
    Result:= FactsOfId(Fact.SymbolId);
    if Result.IsClass or Result.IsIntf then Exit;
    { A bound name that is not a type (a variable, a routine) is not a type name. }
    Exit(Default(TTypeFacts));
  end;
  { 2.4 CASTFN24: `Vcl.StdCtrls.TButton(X)` keeps its written qualifier, which picks one homonym. }
  Result:= FactsOfName(if ANode.NodeType = TYPE_NODE_ID then Text(Name)
    else Text(ANode.ChildByField(FIELD_LHS)).Trim + DOT_SEP + Text(Name).Trim);
end;

function TRefTypeScan.CastTarget(const ANode: TTSNode; out AFacts: TTypeFacts; out AOperand: TTSNode): Boolean;
begin
  Result:= False;
  AFacts:= Default(TTypeFacts);
  AOperand:= Default(TTSNode);
  if ANode.NodeType <> NODE_CALL then Exit;
  var Ent: TTSNode:= ANode.ChildByField(FIELD_ENTITY);
  var Args: TTSNode:= ANode.ChildByField(FIELD_ARGS);
  if Ent.IsNull or Args.IsNull or (Args.NamedChildCount <> 1) then Exit;
  AFacts:= WrittenType(Ent);
  if not (AFacts.IsClass or AFacts.IsIntf) then Exit;
  AOperand:= Args.NamedChild(0);
  Result:= True;
end;

function TRefTypeScan.StaticType(const ANode: TTSNode): TExprType;  // dl:ok too-many-exit-points@8609 -- REVIEWED 2026-12-02 (v163 INT2, after FOLD-RES F6 subscript exit): guard clauses, each declining a shape the rule cannot prove
var
  Fact: TRefFact;
begin
  Result:= Default(TExprType);
  if ANode.IsNull then Exit;
  var NT: string:= ANode.NodeType;
  if NT = NODE_PARENS then Exit(StaticType(ANode.NamedChild(0)));
  if IsAsNode(ANode) then
  begin
    Result.Facts:= WrittenType(ANode.ChildByField(FIELD_RHS));
    Result.Known:= Result.Facts.IsClass or Result.Facts.IsIntf;
    Exit;
  end;
  var Name: TTSNode:= Default(TTSNode);
  if NT = NODE_SUBSCRIPT then Exit(SubscriptType(ANode));
  if NT = TYPE_NODE_ID then Name:= ANode
  else if NT = NODE_DOT then Name:= ANode.ChildByField(FIELD_RHS)
  else if NT = NODE_CALL then
  begin
    var Operand: TTSNode;
    var Target : TTypeFacts;
    if CastTarget(ANode, Target, Operand) then
    begin
      Result.Facts:= Target;
      Result.Known:= True;
      Exit;
    end;
    var Ent: TTSNode:= ANode.ChildByField(FIELD_ENTITY);
    if Ent.IsNull then Exit;
    if Ent.NodeType = TYPE_NODE_ID then Name:= Ent
    else if Ent.NodeType = NODE_DOT then Name:= Ent.ChildByField(FIELD_RHS);
  end;
  if Name.IsNull or (Name.NodeType <> TYPE_NODE_ID) then Exit;
  if (FWithDepth > 0) and ((NT = TYPE_NODE_ID) or (ANode.ChildByField(FIELD_LHS).IsNull)) then Exit;
  if not FactAt(Name, Fact) or (Fact.TypeQName = '') then Exit(TypedFallback(Name));
  Result.Facts:= if Fact.TypeSymbolId > 0 then FactsOfId(Fact.TypeSymbolId) else FactsOfName(Fact.TypeQName);
  Result.Known:= Result.Facts.Known;
end;

{ 2.2 LSPS4: the index cannot type this name, so a FRESH DelphiLSP fact of its position (typefacts sidecar) may. Silent when there is none;
  a stale fact is as good as none. The type must still resolve to a class in the project or library index. }
function TRefTypeScan.TypedFallback(const AName: TTSNode): TExprType;
begin
  Result:= Default(TExprType);
  var TypeText: string;
  if (not FTyped) or not TypedTypeAt(FStore, FPath, Integer(AName.StartPoint.Row) + 1, TAstParseCache.CharCol(FPath, AName.StartPoint), TypeText) then Exit;
  Result.Facts:= FactsOfName(TypeText);
  Result.Known:= Result.Facts.Known;
end;

function TRefTypeScan.SubscriptType(const ANode: TTSNode): TExprType;
var
  Fact: TRefFact;
begin
  Result:= Default(TExprType);
  var Head: TTSNode:= ANode;
  while (not Head.IsNull) and (Head.NodeType = NODE_SUBSCRIPT) do Head:= Head.ChildByField(FIELD_ENTITY);
  if Head.IsNull then Exit;
  var Name: TTSNode:= Default(TTSNode);
  if Head.NodeType = TYPE_NODE_ID then
  begin
    if FWithDepth > 0 then Exit; { a bare head may be a member of the with-expression }
    Name:= Head;
  end
  else if Head.NodeType = NODE_DOT then Name:= Head.ChildByField(FIELD_RHS);
  if Name.IsNull or (Name.NodeType <> TYPE_NODE_ID) then Exit;
  if not FactAt(Name, Fact) or (Fact.SubQName = '') then Exit(TypedFallback(Name));
  Result.Facts:= if Fact.SubTypeId > 0 then FactsOfId(Fact.SubTypeId) else FactsOfName(Fact.SubQName);
  Result.Known:= Result.Facts.Known;
end;

{ The proof IS_NEVER_TRUE_RULE's contract states: see the constant. }
function IsNeverTrue(const ALhs, ATarget: TTypeFacts): Boolean;
begin
  Result:= False;
  if ALhs.Homonym or ATarget.Homonym or not (ALhs.Complete and ATarget.Complete) then Exit;
  if ALhs.IsClass and ATarget.IsClass then
    Result:= not ALhs.MayHaveAncestor(ATarget.Name.ToLower) and not ATarget.MayHaveAncestor(ALhs.Name.ToLower)
  else if ALhs.IsClass and ATarget.IsIntf then
    Result:= ALhs.Sealed and not ALhs.MayHaveAncestor(ATarget.Name.ToLower)
  else if ALhs.IsIntf and ATarget.IsClass then
    Result:= ATarget.Sealed and not ATarget.MayHaveAncestor(ALhs.Name.ToLower);
end;

{ 2.8: ANode is part of the argument of Assert(..): it states what the author holds for true, on purpose. }
function TRefTypeScan.InAssert(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var Up: TTSNode:= ANode.Parent;
  while (not Up.IsNull) and (Up.NodeType.StartsWith('expr')) do
  begin
    if (Up.NodeType = NODE_CALL) and SameText(Text(Up.ChildByField(FIELD_ENTITY)), 'Assert') then Exit(True);
    Up:= Up.Parent;
  end;
end;

procedure TRefTypeScan.CheckIs(const ANode: TTSNode);
begin
  var Op: TTSNode:= ANode.ChildByField(FIELD_OP);
  if Op.IsNull or not SameText(Text(Op).Trim, OP_IS) then Exit;
  var LhsN: TTSNode:= ANode.ChildByField(FIELD_LHS);
  var Lhs: TExprType:= StaticType(LhsN);
  if not Lhs.Known then Exit;
  var Target: TTypeFacts:= WrittenType(ANode.ChildByField(FIELD_RHS));
  if Wants(IS_NEVER_TRUE_RULE) and IsNeverTrue(Lhs.Facts, Target) then
    Emit(IS_NEVER_TRUE_RULE, ANode,
      Format('''%s'' is declared %s, and no %s can be a %s: this test is always False, so the branch it guards is dead.',
        [Text(LhsN), Lhs.Facts.Name, Lhs.Facts.Name, Target.Name]));
  if (not Lhs.Facts.IsClass) or (not Target.IsClass) or Target.Homonym then Exit;
  if Wants(IS_ALWAYS_TRUE_RULE) and Lhs.Facts.HasAncestor(Target.Name.ToLower) and not InAssert(ANode) then
    Emit(IS_ALWAYS_TRUE_RULE, ANode,
      Format('''%s'' is declared %s, which is already a %s: this test only asks whether it is nil. Write Assigned(%s), or the declared type is wrong.',
        [Text(LhsN), Lhs.Facts.Name, Target.Name, Text(LhsN)]));
end;

function TRefTypeScan.CastParts(const ANode: TTSNode; out ATarget: TTypeFacts; out AOperand: TTSNode): Boolean;
begin
  Result  := False;
  ATarget := Default(TTypeFacts);
  AOperand:= Default(TTSNode);
  if ANode.IsNull then Exit;
  if ANode.NodeType = NODE_CALL then Exit(CastTarget(ANode, ATarget, AOperand));
  if ANode.NodeType = NODE_PARENS then Exit(CastParts(ANode.NamedChild(0), ATarget, AOperand));
  if not IsAsNode(ANode) then Exit;
  ATarget := WrittenType(ANode.ChildByField(FIELD_RHS));
  AOperand:= ANode.ChildByField(FIELD_LHS);
  Result  := ATarget.IsClass or ATarget.IsIntf;
end;

procedure TRefTypeScan.CheckUpcastThenDowncast(const ANode: TTSNode; const AOuter: TTypeFacts; const AOperand: TTSNode);
var
  Inner  : TTypeFacts;
  InnerOp: TTSNode;
begin
  if not CastParts(AOperand, Inner, InnerOp) then Exit;
  if (not Inner.IsClass) or Inner.Homonym then Exit;
  var Source: TExprType:= StaticType(InnerOp);
  if (not Source.Known) or not Source.Facts.IsClass then Exit;
  var InnerLeaf: string:= Inner.Name.ToLower;
  if not (Source.Facts.HasAncestor(InnerLeaf) and AOuter.HasAncestor(InnerLeaf)) then Exit;
  if SameText(AOuter.Name, Inner.Name) then Exit;
  Emit(UPCAST_THEN_DOWNCAST_RULE, ANode,
    Format('''%s'' is declared %s: the cast to %s adds nothing and the cast on to %s narrows it unchecked. Cast once, with ''as'' or behind an ''is'' test, or fix the declared type.',
      [Text(InnerOp), Source.Facts.Name, Inner.Name, AOuter.Name]));
end;

procedure TRefTypeScan.CheckRedundantCast(const ANode: TTSNode; const AOuter: TTypeFacts; const AOperand: TTSNode);
begin
  { A hard cast of a single variable is AstChecks' shape (it finds it without an index);
    a bare function call, which its type map cannot type, is this one's. }
  var Fact: TRefFact;
  if (ANode.NodeType = NODE_CALL) and (AOperand.NodeType = TYPE_NODE_ID)
     and not (FactAt(AOperand, Fact) and (Fact.Via = VIA_RESULT)) then Exit;
  var Source: TExprType:= StaticType(AOperand);
  if (not Source.Known) or (not Source.Facts.IsClass) or Source.Facts.Homonym then Exit;
  if not SameText(Source.Facts.Name, AOuter.Name) then Exit;
  if (Source.Facts.SymbolId <> AOuter.SymbolId) and (Source.Facts.SymbolId > 0) and (AOuter.SymbolId > 0) then Exit;
  Emit(REDUNDANT_CAST_RULE, ANode, Format('Redundant cast: %s is already of type %s', [Text(AOperand), AOuter.Name]), SEV_HINT);
end;

{ FP-18 (2.3): `TEditAccess(Sender).SelLength` is the protected-member access idiom, not a type test: a cast to a class
  named *Access / *Cracker / *Hack that this very unit declares is deliberate. A foreign class of that name still fires. }
function TRefTypeScan.IsOwnCracker(const AOuter: TTypeFacts): Boolean;
begin
  Result:= False;
  if AOuter.SymbolId = 0 then Exit;
  var Lower: string:= AOuter.Name.ToLower;
  for var Suffix: string in CRACKER_SUFFIXES do
    if Lower.EndsWith(Suffix) then
      Exit(FStore.GetSymbolById(AOuter.SymbolId).FileId = FFileId);
end;

function TRefTypeScan.IsPairedGuarded(const ANode: TTSNode; const AY, AClass: string): Boolean;
var
  Proc  : TTSNode;
  SrcX  : string;
  FirstY: Cardinal;
  Ok    : Boolean;
  Seen  : Boolean;

  procedure Walk(const N: TTSNode; APass: Integer);
  begin
    if N.IsNull or not Ok then Exit;
    if N.NodeType = NODE_ASSIGN then
    begin
      var Lhs: string:= Text(N.ChildByField(FIELD_LHS)).Trim;
      var Rhs: TTSNode:= N.ChildByField('rhs');
      if APass = 1 then
      begin
        if SameText(Lhs, AY) then
        begin
          var RhsText: string:= if Rhs.IsNull then '' else Text(Rhs).Trim;
          if (Rhs.IsNull) or (Rhs.NodeType <> 'identifier') or SameText(RhsText, AY) or (N.EndByte > ANode.StartByte) then Ok:= False
          else if not Seen then
          begin
            Seen  := True;
            SrcX  := RhsText;
            FirstY:= N.StartByte;
          end
          else if not SameText(SrcX, RhsText) then Ok:= False;
        end;
      end
      else if SameText(Lhs, SrcX) and (N.StartByte >= FirstY) then Ok:= False;
    end;
    for var K: Integer:= 0 to Integer(N.NamedChildCount) - 1 do Walk(N.NamedChild(K), APass);
  end;

begin
  Result:= False;
  Proc:= ANode.Parent;
  while (not Proc.IsNull) and (Proc.NodeType <> NODE_DEFPROC) do Proc:= Proc.Parent;
  if Proc.IsNull then Exit;
  Ok    := True;
  Seen  := False;
  SrcX  := '';
  FirstY:= 0;
  Walk(Proc, 1);
  if (not Ok) or (not Seen) then Exit;
  Walk(Proc, 2);
  Result:= Ok and FTests.Protects(ANode, SrcX, AClass);
end;

{ 2.20: TComboBox(Sender) in an event handler that only the form file names, each time for an event of a TComboBox. A form that inherits
  the handler counts too. An event of a part (Columns.OnChange) has another sender, but an editor of DevExpress calls the events of its
  Properties with itself. }
function TRefTypeScan.IsSenderOfForm(const ANode: TTSNode; const AOperand: string; const ATarget: TTypeFacts): Boolean;
const
  CX_EDITOR   = 'tcxcustomedit';
  EDITOR_PART = 'Properties.';
var
  OwnClass: string;
  FormId  : Int64;

  { ANode's text has AOperand as a word; AAhead = what stands before it, ABehind = what stands behind it }
  function HasOperand(const APart: TTSNode; const AAhead, ABehind: string): Boolean;
  begin
    Result:= not APart.IsNull and TRegEx.IsMatch(Text(APart), AAhead + '\b' + AOperand + '\b' + ABehind, [roIgnoreCase]);
  end;

begin
  Result:= False;
  if not TRegEx.IsMatch(AOperand, '^\w+$') then Exit;
  var Routine: TTSNode:= Default(TTSNode);
  var Up: TTSNode:= ANode.Parent;
  while not Up.IsNull do
  begin
    { an anonymous method or a nested routine may have a parameter of the same name }
    if (Up.NodeType = NODE_LAMBDA) and HasOperand(Up.ChildByField(FIELD_ARGS), '', '') then Exit;
    if Up.NodeType = NODE_DEFPROC then
    begin
      if not Routine.IsNull and HasOperand(Routine.ChildByField(FIELD_HEADER), '', '') then Exit;
      Routine:= Up;
    end;
    Up:= Up.Parent;
  end;
  if Routine.IsNull or not HasOperand(Routine.ChildByField(FIELD_HEADER), '\(\s*(const\s+)?', '\s*:\s*(System\.)?TObject\b')
    or HasOperand(Routine.ChildByField(FIELD_BODY), '', '\s*:=') then Exit;
  for var One: TFormEvent in FFormEvents.EventsOf(FFileId, Integer(Routine.StartPoint.Row) + 1, OwnClass, FormId) do
  begin
    var IsOwnForm: Boolean:= SameText(One.Form, OwnClass);
    if IsOwnForm and (One.FileId <> FormId) or not IsOwnForm and not FactsOfName(One.Form).MayHaveAncestor(OwnClass.ToLower) then Continue;
    var Sender: TTypeFacts:= FactsOfName(One.Sender);
    var PartEnd: Integer:= LastDelimiter('.[', One.Event);
    var IsOwnEvent: Boolean:= (PartEnd = 0)
      or (PartEnd = Length(EDITOR_PART)) and StartsText(EDITOR_PART, One.Event) and Sender.HasAncestor(CX_EDITOR);
    if not IsOwnEvent or not Sender.HasAncestor(ATarget.Name.ToLower) then Exit(False);
    Result:= True;
  end;
end;

procedure TRefTypeScan.CheckUnsafeCast(const ANode: TTSNode; const AOuter: TTypeFacts; const AOperand: TTSNode);  // dl:ok too-many-exit-points@0a44 -- REVIEWED 2027-01-01 RULES320: 11 now, two more guard clauses of the same kind; REVIEWED 2026-12-26 SELFLZ29: grown to too-many-exit-points 9, the reason stands; REVIEWED 2026-12-23 FPFIX25-7B (first 2026-11-05): guard clauses, each declining a shape the rule cannot prove; the paired-variable guard is one more
var
  Inner  : TTypeFacts;
  InnerOp: TTSNode;

  { asked for while the types of names count: a local variable has the type it is declared with }
  function TypeOf(const AExpression: TTSNode): TExprType;
  begin
    FTyped:= True;
    try
      Result:= StaticType(AExpression);
    finally
      FTyped:= False;
    end;
  end;

  { X:= Document.NewArray, whose result is a TArray: the cast to TArray behind it cannot fail }
  function WasSetToTarget(const AWritten: string): Boolean;
  begin
    var Value: TTSNode:= FTests.LastValue(ANode, AWritten);
    if Value.IsNull then Exit(False);
    var Known: TExprType:= TypeOf(Value);
    Result:= Known.Known and Known.Facts.IsClass and Known.Facts.HasAncestor(AOuter.Name.ToLower);
  end;

begin
  if ANode.NodeType <> NODE_CALL then Exit;
  if SameText(AOuter.Name, ROOT_CLASS) then Exit;
  { A cast of a cast is upcast-then-downcast's. }
  if CastParts(AOperand, Inner, InnerOp) then Exit;
  var Source: TExprType:= TypeOf(AOperand);
  if (not Source.Known) or (not Source.Facts.IsClass) then Exit;
  if Source.Facts.HasAncestor(AOuter.Name.ToLower) then Exit; { an upcast cannot fail }
  { 2.18 FALSE318B: an ancestor no index knows. The target may be above it, so only a known narrowing is a finding. }
  if not Source.Facts.Complete and not AOuter.HasAncestor(Source.Facts.Name.ToLower) then Exit;
  if IsOwnCracker(AOuter) then Exit;
  var OperandText: string:= Text(AOperand).Trim;
  var IsKindOf: TClassIsKindOf:=
    function(const AClass, AAncestor: string): Boolean
    begin
      Result:= FactsOfName(AClass).HasAncestor(AAncestor);
    end;
  if FTests.Protects(ANode, OperandText, AOuter.Name, IsKindOf) or WasSetToTarget(OperandText) then Exit;
  if IsPairedGuarded(ANode, OperandText, AOuter.Name) then Exit; { 2.5 FPFIX25-7B: Y:= X; if X is T then T(Y) }
  if IsOutArgument(ANode, FSrc, FStore, FLib, FFileId) then Exit; { 2.9: the call overwrites the operand unread }
  if IsSenderOfForm(ANode, OperandText, AOuter) then Exit;
  Emit(UNSAFE_TYPECAST_RULE, ANode,
    Format('Unchecked hard cast %s(%s): its static type is %s, with no ''is %s'' guard; a wrong run-time type crashes or corrupts. Guard with ''is'' or use the ''as'' operator.',
      [AOuter.Name, OperandText, Source.Facts.Name, AOuter.Name]));
end;

procedure TRefTypeScan.CheckCast(const ANode: TTSNode);
var
  Outer  : TTypeFacts;
  Operand: TTSNode;
begin
  if not CastParts(ANode, Outer, Operand) then Exit;
  if (not Outer.IsClass) or Outer.Homonym then Exit;
  if Wants(UPCAST_THEN_DOWNCAST_RULE) then CheckUpcastThenDowncast(ANode, Outer, Operand);
  if Wants(REDUNDANT_CAST_RULE) then CheckRedundantCast(ANode, Outer, Operand);
  if Wants(UNSAFE_TYPECAST_RULE) then CheckUnsafeCast(ANode, Outer, Operand);
end;

{ True for a TComponent descendant; without a library the ancestors end at TForm or TWinControl, which are known components. }
function IsComponentType(const AType: TTypeFacts): Boolean;
begin
  Result:= AType.HasAncestor(CLASS_COMPONENT);
  if not Result then
    for var Name: string in AType.Closure do
      if TKnownClasses.IsComponent(Name) then Exit(True);
end;

{ 2.12, with-on-temporary: the first argument is an object that can keep and free the new one: a layer collection, a metadata tree,
  Self. A stream and a string list keep nothing. An argument whose type nobody knows is given the benefit when it is a name. }
function TRefTypeScan.MayBeTheOwner(const AArg: TTSNode): Boolean;
begin
  if SameText(Text(AArg).Trim, SELF_WORD) then Exit(True);
  if SameText(Text(AArg).Trim, NIL_WORD) then Exit(False);
  FTyped:= True;
  var Known: TExprType;
  try
    Known:= StaticType(AArg);
  finally
    FTyped:= False;
  end;
  if not Known.Known then Exit(MatchStr(AArg.NodeType, [TYPE_NODE_ID, NODE_DOT]) and not TRegEx.IsMatch(Text(AArg), 'name|path|file|text|str', [roIgnoreCase]));
  Result:= Known.Facts.IsClass and not Known.Facts.HasAncestor('tstream') and not Known.Facts.HasAncestor('tstrings');
end;

procedure TRefTypeScan.CheckWith(const ANode: TTSNode);
var
  Fact: TRefFact;
begin
  var Body: TTSNode:= ANode.ChildByField(FIELD_BODY);
  if Body.IsNull then Exit;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
  begin
    var Ent: TTSNode:= ANode.NamedChild(I);
    if Ent.StartByte >= Body.StartByte then Break;
    var Callee: TTSNode:= Ent;
    var Args  : TTSNode:= Default(TTSNode);
    if Ent.NodeType = NODE_CALL then
    begin
      Callee:= Ent.ChildByField(FIELD_ENTITY);
      Args  := Ent.ChildByField(FIELD_ARGS);
    end;
    if Callee.IsNull or (Callee.NodeType <> NODE_DOT) then Continue;
    if (not FactAt(Callee.ChildByField(FIELD_RHS), Fact)) or (Fact.Via <> VIA_CTOR) then Continue;
    { The written class, not the row's: `TFoo.Create` may bind to a constructor TFoo inherits. }
    var Cls: TTypeFacts:= WrittenType(Callee.ChildByField(FIELD_LHS));
    if not Cls.IsClass then Continue;
    if Cls.HasAncestor(CLASS_THREAD) then Continue; { may free itself (FreeOnTerminate) }
    if IsComponentType(Cls) and (not Args.IsNull) and (Args.NamedChildCount > 0)
       and not SameText(Text(Args.NamedChild(0)).Trim, NIL_WORD) then Continue; { an owner takes it }
    if (not Args.IsNull) and (Args.NamedChildCount > 0) and MayBeTheOwner(Args.NamedChild(0)) then Continue;
    if TRegEx.IsMatch(Text(Body), FREE_WORDS_RX, [roIgnoreCase]) then Continue;
    if CountsReferences(Cls) and TRegEx.IsMatch(Text(Body), INTERFACE_CAST_RX) then Continue;  // dl:ok regex-created-in-loop@cca4 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
    Emit(WITH_ON_TEMPORARY_RULE, Ent,
      Format('with on a new %s that nothing frees: the object has no name once the block ends, so it leaks. Hold it in a variable, or free it in the block.', [Cls.Name]));
  end;
end;

function TRefTypeScan.OwnRefCountClasses: TArray<string>;
begin
  if not FOwnRefCountRead then
  begin
    FOwnRefCountRead:= True;
    for var S: TSymbol in FStore.FindSymbolsByExactName(ADDREF_NAME) do
      if S.ParentId > 0 then FOwnRefCount:= FOwnRefCount + [FStore.GetSymbolById(S.ParentId).Name.ToLower];
  end;
  Result:= FOwnRefCount;
end;

{ PREC28-B: a TInterfacedObject, or a descendant of a class with a counter of its own. }
function TRefTypeScan.CountsReferences(const AClass: TTypeFacts): Boolean;
begin
  if AClass.HasAncestor(CLASS_INTERFACED) then Exit(True);
  for var S: string in OwnRefCountClasses do
    if AClass.HasAncestor(S) then Exit(True);
  Result:= False;
end;

function TRefTypeScan.SelfType(const AAssignLhs: TTSNode): TExprType;
var
  Fact: TRefFact;
begin
  Result:= Default(TExprType);
  var Name: TTSNode:= if AAssignLhs.NodeType = NODE_DOT then AAssignLhs.ChildByField(FIELD_RHS) else AAssignLhs;
  if (not FactAt(Name, Fact)) or (Fact.Enclosing <= 0) then Exit;
  var Id: Int64:= Fact.Enclosing;
  for var Hop: Integer:= 1 to MAX_PARENT_HOPS do
  begin
    if Id <= 0 then Exit;
    var Sym: TSymbol:= FStore.GetSymbolById(Id);
    if Sym.Kind = skClass then
    begin
      Result.Facts:= FactsOfId(Id);
      Result.Known:= True;
      Exit;
    end;
    Id:= Sym.ParentId;
  end;
end;

procedure TRefTypeScan.CheckAssign(const ANode: TTSNode);  // dl:ok too-many-exit-points@c5ab -- REVIEWED 2026-12-26 SELFLZ29: grown to too-many-exit-points 7, the reason stands; REVIEWED 2026-11-05: guard clauses, each declining a shape the rule cannot prove
begin
  var Op: TTSNode:= ANode.ChildByField(FIELD_OP);
  if Op.IsNull or (Op.NodeType <> OP_NODE_ASSIGN) then Exit;
  var LhsN: TTSNode:= ANode.ChildByField(FIELD_LHS);
  var Holder: TExprType:= StaticType(LhsN);
  if (not Holder.Known) or not Holder.Facts.IsIntf then Exit;
  var RhsN: TTSNode:= ANode.ChildByField(FIELD_RHS);
  while (not RhsN.IsNull) and (RhsN.NodeType = NODE_PARENS) do RhsN:= RhsN.NamedChild(0);
  if RhsN.IsNull then Exit;
  if IsAsNode(RhsN) then RhsN:= RhsN.ChildByField(FIELD_LHS);
  var Source: TExprType:= if SameText(Text(RhsN), SELF_WORD) then SelfType(LhsN) else StaticType(RhsN);
  if (not Source.Known) or not Source.Facts.IsClass then Exit;
  var Base: string:= '';
  for var S: string in NON_REFCOUNTED do
    if Source.Facts.HasAncestor(S) then Base:= S;
  if Base = '' then Exit;
  if Source.Facts.HasAncestor(XML_DOCUMENT) then Exit; { 2.8: TXMLDocument has its own _AddRef; the store of a project does not hold it }
  for var S: string in OwnRefCountClasses do
    if Source.Facts.HasAncestor(S) then Exit; { its class counts references itself }
  Emit(INTERFACE_HOLDER_RULE, ANode,
    Format('Interface variable %s of type %s holds a %s, whose %s does not count references: the variable keeps nothing alive and dangles once the object is freed.',
      [Text(LhsN), Holder.Facts.Name, Source.Facts.Name, Base]));
end;

function TRefTypeScan.SymbolOf(AId: Int64): TSymbol;
begin
  if FSymbols.TryGetValue(AId, Result) then Exit;
  Result:= FStore.GetSymbolById(AId);
  FSymbols.Add(AId, Result);
end;

function TRefTypeScan.ResolveAlias(const ATypeName: string): string;

  function Resolved: string;
  begin
    Result:= LeafOf(ATypeName);
    var From: Int64:= FFileId;
    var Name: string:= ATypeName;
    for var Hop: Integer:= 1 to MAX_ALIAS_HOPS do
    begin
      if NumericWidth(Result.ToLower) > 0 then Exit;
      var Target: string:= '';
      var Count : Integer:= 0;
      for var S: TSymbol in TypesMeant(FStore, From, Name) do
        if S.Kind = skTypeAlias then
        begin
          Inc(Count);
          Target:= S.Signature;
          From:= S.FileId;
        end;
      { A homonym names no one type. }
      if (Count <> 1) or (Target = '') then Exit;
      Result:= LeafOf(Target);
      Name:= Target;
    end;
  end;

begin
  var Key: string:= FFileId.ToString + '|' + ATypeName;
  if FAliasOf.TryGetValue(Key, Result) then Exit;
  Result:= Resolved;
  FAliasOf.Add(Key, Result);
end;

function TRefTypeScan.NumericName(const ANode: TTSNode; out AFact: TRefFact): Boolean;
begin
  Result:= False;
  AFact := Default(TRefFact);
  var Name: TTSNode:= Default(TTSNode);
  if ANode.NodeType = TYPE_NODE_ID then
  begin
    if FWithDepth > 0 then Exit;
    Name:= ANode;
  end
  else if ANode.NodeType = NODE_DOT then Name:= ANode.ChildByField(FIELD_RHS)
  else if ANode.NodeType = NODE_CALL then
  begin
    var Ent: TTSNode:= ANode.ChildByField(FIELD_ENTITY);
    if Ent.IsNull then Exit;
    if Ent.NodeType = TYPE_NODE_ID then
    begin
      if FWithDepth > 0 then Exit;
      Name:= Ent;
    end
    else if Ent.NodeType = NODE_DOT then Name:= Ent.ChildByField(FIELD_RHS);
  end;
  if Name.IsNull or (Name.NodeType <> TYPE_NODE_ID) then Exit;
  if (not FactAt(Name, AFact)) or (AFact.TypeQName = '') or (AFact.SymbolId <= 0) then Exit;
  { A constant's value is known to fit, or the compiler said so. }
  Result:= SymbolOf(AFact.SymbolId).Kind <> skConstDecl;
end;

procedure TRefTypeScan.CheckArguments(const ANode: TTSNode);  // dl:ok too-many-exit-points@561a -- REVIEWED 2026-11-05: guard clauses, each declining a shape the rule cannot prove
var
  Callee: TRefFact;
  Arg   : TRefFact;
begin
  var Ent: TTSNode:= ANode.ChildByField(FIELD_ENTITY);
  var Args: TTSNode:= ANode.ChildByField(FIELD_ARGS);
  if Ent.IsNull or Args.IsNull then Exit;
  var Name: TTSNode:= if Ent.NodeType = NODE_DOT then Ent.ChildByField(FIELD_RHS) else Ent;
  if Name.IsNull or (Name.NodeType <> TYPE_NODE_ID) then Exit;
  if (Ent.NodeType = TYPE_NODE_ID) and (FWithDepth > 0) then Exit;
  if (not FactAt(Name, Callee)) or (Callee.SymbolId <= 0) then Exit;
  var Sym: TSymbol:= SymbolOf(Callee.SymbolId);
  if Sym.Kind not in [skProcedure, skFunction, skMethod, skConstructor] then Exit;
  { The resolver's overload choice is the part a width argument cannot rest on. }
  if Sym.Directives.ToLower.Contains(OVERLOAD_WORD) or Sym.Modifiers.ToLower.Contains(OVERLOAD_WORD) then Exit;
  var Params: TArray<string>:= ParamTypes(Sym.Signature);
  if Integer(Args.NamedChildCount) > Length(Params) then Exit;
  for var I: Integer:= 0 to Integer(Args.NamedChildCount) - 1 do
  begin
    if Params[I] = '' then Continue;
    var ArgN: TTSNode:= Args.NamedChild(I);
    if not NumericName(ArgN, Arg) then Continue;
    var ArgType  : string:= ResolveAlias(Arg.TypeQName);
    var ParamType: string:= ResolveAlias(Params[I]);
    var ArgW  : Integer:= NumericWidth(ArgType.ToLower);
    var ParamW: Integer:= NumericWidth(ParamType.ToLower);
    if (ArgW = 0) or (ParamW = 0) then Continue;
    if (ArgW > WIDTH_FLOAT_BASE) <> (ParamW > WIDTH_FLOAT_BASE) then Continue;
    if ArgW <= ParamW then Continue;
    { 2.11: Double handed to a Single parameter loses digits, no value is cut off: how drawing code calls GDI+ and FMX }
    if ArgW > WIDTH_FLOAT_BASE then Continue;
    { FPFIX25-7: TComponent.Tag is a NativeInt only so a pointer fits (4 bytes on Win32); a Tag handed to an Integer
      parameter carries a small index in practice and does not narrow there. }
    if SameText(Arg.TypeQName, 'NativeInt') and SameText(LeafOf(Text(ArgN)), 'Tag') then Continue;
    { 2.8: the element count of a container is a NativeInt since Delphi 12 and stays far below 2^31 elements }
    if SameText(Arg.TypeQName, 'NativeInt') and (SameText(LeafOf(Text(ArgN)), 'Count') or StartsText('Length(', Text(ArgN))) then Continue;
    Emit(ARGUMENT_NARROWS_RULE, ArgN,
      Format('%s is %s but parameter %d of %s is %s: the value is truncated silently. Widen the parameter, or narrow it explicitly after a range check.',
        [Text(ArgN), ArgType, I + 1, Sym.Name, ParamType]));
  end;
end;

{ True when the file can see a class ALeaf of the project: its own, or one of a unit it uses. One elsewhere in the project
  says nothing about this file. }
function TRefTypeScan.SeesOwnClass(const ALeaf: string): Boolean;
begin
  Result:= False;
  for var S: TSymbol in TypeRows(False, ALeaf) do
  begin
    if not IsOwnClass(S) then Continue;
    if S.QualifiedName.StartsWith(FFileUnit + DOT_SEP, {IgnoreCase=}True) then Exit(True);
    if IsHiddenFrom(S, FFileId) then Continue;
    for var U: string in FFileUses do
      if UnitNamed(UnitOfRow(S), U) then Exit(True);
  end;
end;

{ True when the file itself writes ALeaf although it can see none of the project's types of that name. False when the file is
  not known, when it has no uses clause (an include file), or when one of the types is nested in another: such a type can come
  from an ancestor. A name the file does not write came with an expression, from a unit it need not use. }
function TRefTypeScan.IsOutOfSight(const ALeaf: string): Boolean;
begin
  if FFileUnit.IsEmpty or (Length(FFileUses) < 2) then Exit(False);
  var Key: string:= FFileUnit + '|' + ALeaf.ToLower;
  if FHidden.TryGetValue(Key, Result) then Exit;
  var Rows: TArray<TSymbol>:= TypeRows(False, ALeaf);
  Result:= Rows <> nil; { without a project type of that name the facts came from the library already }
  for var S: TSymbol in Rows do
  begin
    var RowUnit: string:= UnitOfRow(S);
    if (S.FileId = FFileId) or not SameText(RowUnit, ChangeFileExt(ExtractFileName(FStore.GetFilePath(S.FileId)), '')) then Result:= False;
    for var U: string in FFileUses do
      Result:= Result and (IsHiddenFrom(S, FFileId) or not UnitNamed(RowUnit, U));
    if not Result then Break;
  end;
  Result:= Result and SourceNames('\b' + TRegEx.Escape(ALeaf) + '\b');
  FHidden.Add(Key, Result);
end;

{ True for a descendant of the RTL, VCL or FMX class ARoot, not of a project class of that name. }
function TRefTypeScan.DescendsFromRoot(const AFacts: TTypeFacts; const ARoot: string): Boolean;
begin
  Result:= AFacts.HasAncestor(ARoot) and not MatchStr(ARoot, AFacts.OwnRoots) and not SeesOwnClass(ARoot);
end;
{ True when no reference in the project names the class except the headers of its own method
  implementations (`procedure TExit.Execute`). Any other mention -- `TExit.Create`, a variable
  of the type, a descendant's heritage, a `class of` -- counts as a possible construction, as
  does a by-name reference the resolver left unbound, so the answer errs towards False. }
function TRefTypeScan.ClassNeverConstructed(const ALeaf: string): Boolean;
begin
  FQuery.SQL.Text:= 'SELECT 1 FROM refs r LEFT JOIN symbols m ON m.id = r.enclosing_symbol_id ' +
                    'LEFT JOIN symbols c ON c.id = m.parent_id ' +
                    'WHERE r.name_text = :n COLLATE NOCASE AND NOT COALESCE(c.name = :n COLLATE NOCASE ' +
                    'AND r.file_id = m.file_id AND r.start_line = m.impl_start_line, 0) LIMIT 1';
  BindText(FQuery.ParamByName('n'), ALeaf);
  FQuery.Open;
  try
    Result:= FQuery.Eof;
  finally
    FQuery.Close;
  end;
end;

function TRefTypeScan.UiRootOf(const AFacts: TTypeFacts): string;
begin
  Result:= '';
  if not AFacts.IsClass then Exit;
  for var I: Integer:= Low(UI_ROOTS) to High(UI_ROOTS) do
    if DescendsFromRoot(AFacts, UI_ROOTS[I]) then Exit(UI_ROOT_NAMES[I]);
end;

function TRefTypeScan.SourceNames(const APattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(TEncoding.UTF8.GetString(FSrc), APattern, [roIgnoreCase]);
end;

function TRefTypeScan.UiGlobalRoot(const ANode: TTSNode): string;
var
  Fact: TRefFact;
begin
  Result:= '';
  if ANode.NodeType <> TYPE_NODE_ID then Exit;
  var Name: string:= Text(ANode);
  if not (SameText(Name, APPLICATION_NAME) or SameText(Name, SCREEN_NAME)) then Exit;
  if (FWithDepth > 0) or (not FactAt(ANode, Fact)) or (Fact.MemberSym > 0) or
     (not SourceNames(FORMS_UNIT_RX)) or SourceNames(OTHER_APP_UNIT_RX) then Exit;
  var Leaf: string:= if SameText(Name, APPLICATION_NAME) then ROOT_APPLICATION else ROOT_SCREEN;
  if SeesOwnClass(Leaf) then Exit;
  for var I: Integer:= Low(UI_ROOTS) to High(UI_ROOTS) do
    if UI_ROOTS[I] = Leaf then Exit(UI_ROOT_NAMES[I]);
end;

function TRefTypeScan.IsUiMember(const AName: string; const AFacts: TTypeFacts): Boolean;
const
  MEMBER_KINDS = [skMethod, skFunction, skProcedure, skProperty, skField];
var
  Owners: TArray<string>;
begin
  Result:= False;
  if FLib = nil then Exit;
  var Key: string:= AName.ToLower;
  if not FUiOwners.TryGetValue(Key, Owners) then
  begin
    Owners:= nil;
    for var S: TSymbol in FLib.FindSymbolsByExactName(AName) do
    begin
      if S.Kind not in MEMBER_KINDS then Continue;
      var Parts: TArray<string>:= S.QualifiedName.Split([DOT_SEP]);
      if Length(Parts) < 2 then Continue;
      var Owner: string:= Parts[High(Parts) - 1].ToLower;
      if UiRootOf(LibraryFacts(Owner)) <> '' then Owners:= Owners + [Owner];
    end;
    FUiOwners.Add(Key, Owners);
  end;
  var IsForm: Boolean:= AFacts.HasAncestor('tcustomform');
  for var O: string in Owners do
  begin
    if AFacts.HasAncestor(O) then Exit(True);
    if IsForm then
      for var B: string in UI_FORM_BASES do
        if B = O then Exit(True);
  end;
end;

function TRefTypeScan.RoutineClassFacts(const ANode: TTSNode): TTypeFacts;
begin
  Result:= Default(TTypeFacts);
  var Outer: TTSNode:= Default(TTSNode);
  var P: TTSNode:= ANode;
  while not P.IsNull do
  begin
    if P.NodeType = NODE_DEFPROC then Outer:= P;
    P:= P.Parent;
  end;
  if Outer.IsNull or Outer.ChildByField(FIELD_HEADER).IsNull then Exit;
  var Name: TTSNode:= Outer.ChildByField(FIELD_HEADER).ChildByField(FIELD_NAME);
  if Name.IsNull or Name.ChildByField(FIELD_LHS).IsNull then Exit;
  Result:= FactsOfName(Text(Name.ChildByField(FIELD_LHS)));
end;

function TRefTypeScan.BodyNames(const ABody: TTSNode; const AWords: array of string): Boolean;
begin
  Result:= False;
  var Up: string:= Text(ABody).ToUpper;
  for var W: string in AWords do
    if Up.Contains(W) then Exit(True);
end;

procedure TRefTypeScan.AddTouch(const ANode: TTSNode; AIsCall: Boolean; const AText: string; ATarget: Int64);
begin
  var T: TThreadTouch:= Default(TThreadTouch);
  T.IsCall   := AIsCall;
  T.StartLine:= Integer(ANode.StartPoint.Row) + 1;
  T.StartCol := Utf8ByteColToCharCol(FSrc, ANode.StartByte, ANode.StartPoint.Column) + 1; { 1.52 BK-COLS2: character column }
  T.EndLine  := Integer(ANode.EndPoint.Row) + 1;
  T.EndCol   := Utf8ByteColToCharCol(FSrc, ANode.EndByte, ANode.EndPoint.Column) + 1;
  T.Text     := AText;
  T.Target   := ATarget;
  FTouches.Add(T);
end;

procedure TRefTypeScan.AddAccess(const ANode: TTSNode; const ATypeName, ARoot: string);
begin
  var Quoted: string:= TRegEx.Replace(Text(ANode), '\s+', ' ');
  if Quoted.Length > MAX_QUOTED_EXPR then Quoted:= Quoted.Substring(0, MAX_QUOTED_EXPR) + '...';
  if SameText(ATypeName, ARoot) then AddTouch(ANode, False, Format('%s (%s)', [Quoted, ARoot]), 0)
  else AddTouch(ANode, False, Format('%s (%s, a %s)', [Quoted, ATypeName, ARoot]), 0);
end;

{ FPFIX25-7: the window handle handed to PostMessage as its first argument -- PostMessage(MainFrm.Handle, ..) -- is the sanctioned
  way for a worker thread to reach the UI thread; reading Handle there touches no control state. }
function TRefTypeScan.IsPostMessageHandle(const ANode: TTSNode; const AMember: string): Boolean;
begin
  Result:= False;
  if AMember <> 'handle' then Exit;
  var Args: TTSNode:= ANode.Parent;
  if Args.IsNull or Args.Parent.IsNull or (Args.Parent.NodeType <> NODE_CALL) then Exit;
  if (Args.NamedChildCount = 0) or (Args.NamedChild(0).StartByte <> ANode.StartByte) then Exit;
  var Ent: TTSNode:= Args.Parent.ChildByField(FIELD_ENTITY);
  Result:= (not Ent.IsNull) and Text(Ent).ToLower.EndsWith('postmessage');
end;

procedure TRefTypeScan.CollectDot(const ANode: TTSNode);
var
  Fact: TRefFact;
begin
  var Lhs: TTSNode:= ANode.ChildByField(FIELD_LHS);
  var Rhs: TTSNode:= ANode.ChildByField(FIELD_RHS);
  if (not Rhs.IsNull) and FactAt(Rhs, Fact) then
  begin
    if Fact.CallTarget > 0 then AddTouch(Rhs, True, Text(Rhs), Fact.CallTarget);
    { A member the project declares is project code: a plain field is no UI access and a
      method is followed as a call. Only an inherited, library member is the UI's own. }
    if Fact.MemberSym = 0 then
    begin
      var Member: string:= Text(Rhs).ToLower;
      var IsClassRef: Boolean:= (not Lhs.IsNull) and SameText(Member, CREATE_NAME) and (FWithDepth = 0);
      var TypeName: string:= '';
      var Root: string;
      if SameText(Text(Lhs), SELF_WORD) then
      begin
        Root    := UiRootOf(FSelfFacts);
        TypeName:= FSelfFacts.Name;
      end
      else
      begin
        Root:= UiGlobalRoot(Lhs);
        if Root <> '' then TypeName:= Root
        else
        begin
          var Recv: TExprType:= StaticType(Lhs);
          if Recv.Known then
          begin
            Root    := UiRootOf(Recv.Facts);
            TypeName:= Recv.Facts.Name;
          end
          else if IsClassRef then
          begin
            var Written: TTypeFacts:= WrittenType(Lhs);
            Root    := UiRootOf(Written);
            TypeName:= Written.Name;
          end;
        end;
      end;
      var Safe: Boolean:= False;
      for var S: string in UI_SAFE_MEMBERS do
        if S = Member then Safe:= True;
      if (not Safe) and IsPostMessageHandle(ANode, Member) then Safe:= True;
      if Root = ROOT_APPLICATION_NAME then
        for var S: string in UI_SAFE_APP_MEMBERS do
          if S = Member then Safe:= True;
      if (Root <> '') and not Safe then
      begin
        AddAccess(ANode, TypeName, Root);
        Exit;
      end;
    end;
  end;
  CollectThreadCode(Lhs);
end;

procedure TRefTypeScan.CollectBare(const ANode: TTSNode);
var
  Fact: TRefFact;
begin
  if not FactAt(ANode, Fact) then Exit;
  if Fact.CallTarget > 0 then
  begin
    AddTouch(ANode, True, Text(ANode), Fact.CallTarget);
    Exit;
  end;
  if (Fact.MemberSym > 0) or (FWithDepth > 0) then Exit;
  var Root: string:= UiRootOf(FSelfFacts);
  if (Root <> '') and IsUiMember(Text(ANode), FSelfFacts) then AddAccess(ANode, FSelfFacts.Name, Root);
end;

procedure TRefTypeScan.CollectThreadCode(const ANode: TTSNode);
begin
  if ANode.IsNull then Exit;
  var NT: string:= ANode.NodeType;
  { A nested routine runs when called: the call edge says so. A lambda nobody is proven to
    start on a thread stays out, and one passed to a thread start is an entry of its own. }
  if (NT = NODE_LAMBDA) or (NT = NODE_DEFPROC) then Exit;
  if NT = NODE_DOT then
  begin
    CollectDot(ANode);
    Exit;
  end;
  if NT = TYPE_NODE_ID then
  begin
    CollectBare(ANode);
    Exit;
  end;
  if NT = NODE_CALL then
  begin
    var Ent: TTSNode:= ANode.ChildByField(FIELD_ENTITY);
    var Callee: string:= '';
    if (not Ent.IsNull) and (Ent.NodeType = TYPE_NODE_ID) then Callee:= Text(Ent)
    else if (not Ent.IsNull) and (Ent.NodeType = NODE_DOT) then Callee:= Text(Ent.ChildByField(FIELD_RHS));
    for var M: string in MARSHAL_CALLS do
      if SameText(M, Callee) then Exit;
  end;
  var IsWith: Boolean:= NT = NODE_WITH;
  if IsWith then Inc(FWithDepth);
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    CollectThreadCode(ANode.NamedChild(I));
  if IsWith then Dec(FWithDepth);
end;

procedure TRefTypeScan.CollectBody(const ABody: TTSNode);
begin
  FTouches.Clear;
  FSelfFacts:= RoutineClassFacts(ABody);
  for var I: Integer:= 0 to Integer(ABody.NamedChildCount) - 1 do
    CollectThreadCode(ABody.NamedChild(I));
end;

function TRefTypeScan.FindDefProc(const ANode: TTSNode; ALine: Integer): TTSNode;
begin
  Result:= Default(TTSNode);
  if ANode.IsNull or (Integer(ANode.StartPoint.Row) + 1 > ALine) or (Integer(ANode.EndPoint.Row) + 1 < ALine) then Exit;
  if ANode.NodeType = NODE_DEFPROC then Result:= ANode;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
  begin
    var Inner: TTSNode:= FindDefProc(ANode.NamedChild(I), ALine);
    if not Inner.IsNull then Exit(Inner);
  end;
end;

function TRefTypeScan.SwitchToFile(AFileId: Int64): Boolean;
begin
  Result:= False;
  var Path: string:= FStore.GetFilePath(AFileId);
  if Path = '' then Exit;
  var PF: TParsedFile:= TAstParseCache.Get(Path);
  if PF.Tree = nil then Exit;
  FFileId:= AFileId;
  FPath  := Path;
  FSrc   := PF.Src;
  LoadFileScope(AFileId, Path);
  LoadRefs(AFileId);
  Result:= True;
end;

function TRefTypeScan.RoutineFacts(AId: Int64): TRoutineThreadFacts;
begin
  if FRoutineFacts.TryGetValue(AId, Result) then Exit;
  Result:= Default(TRoutineThreadFacts);
  var Sym: TSymbol:= SymbolOf(AId);
  if (Sym.FileId > 0) and (Sym.ImplStartLine > 0) then
  begin
    var SavedFile : Int64     := FFileId;
    var SavedPath : string    := FPath;
    var SavedSrc  : TBytes    := FSrc;
    var SavedSelf : TTypeFacts:= FSelfFacts;
    var SavedWith : Integer   := FWithDepth;
    var SavedTouch: TArray<TThreadTouch>:= FTouches.ToArray;
    try
      var Same: Boolean:= Sym.FileId = FFileId;
      if Same or SwitchToFile(Sym.FileId) then
      begin
        FWithDepth:= 0;
        var Def : TTSNode:= FindDefProc(TAstParseCache.Get(FPath).Tree.RootNode, Sym.ImplStartLine);
        var Body: TTSNode:= if Def.IsNull then Default(TTSNode) else Def.ChildByField(FIELD_BODY);
        if (not Body.IsNull) and not (BodyNames(Body, GUARD_WORDS) or BodyNames(Body, SELF_MARSHAL_WORDS)) then
        begin
          CollectBody(Body);
          for var T: TThreadTouch in FTouches do
            if T.IsCall then Result.Callees:= Result.Callees + [T.Target]
            else if Result.Witness = '' then
              Result.Witness:= Format('%s at %s:%d', [T.Text, ExtractFileName(FPath), T.StartLine]);
          var QLine: Integer;
          var QHit : string:= FirstQuit(Body, QLine);
          if QHit <> '' then Result.QuitWitness:= Format('%s at %s:%d', [QHit, ExtractFileName(FPath), QLine]);
        end;
      end;
    finally
      if FFileId <> SavedFile then
      begin
        LoadRefs(SavedFile);
        FFileId:= SavedFile;
      end;
      FPath:= SavedPath;
      LoadFileScope(SavedFile, SavedPath);
      FSrc := SavedSrc;
      FSelfFacts:= SavedSelf;
      FWithDepth:= SavedWith;
      FTouches.Clear;
      FTouches.AddRange(SavedTouch);
    end;
  end;
  FRoutineFacts.Add(AId, Result);
end;

function TRefTypeScan.ReachOf(ATarget: Int64; out AReach: TThreadReach; AQuit: Boolean): Boolean;
type
  TStep = record
    Id  : Int64;
    Path: string;
  end;

  function ShortName(const AQName: string): string;
  begin
    var Parts: TArray<string>:= AQName.Split([DOT_SEP]);
    Result:= if Length(Parts) >= 2 then Parts[High(Parts) - 1] + DOT_SEP + Parts[High(Parts)] else AQName;
  end;

begin
  var Cache: TDictionary<Int64, TThreadReach>:= if AQuit then FQuitReach else FReach;
  if Cache.TryGetValue(ATarget, AReach) then Exit(AReach.Witness <> '');
  AReach:= Default(TThreadReach);
  var Visited: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    var Step: TStep;
    Step.Id  := ATarget;
    Step.Path:= ShortName(SymbolOf(ATarget).QualifiedName);
    var Frontier: TArray<TStep>:= [Step];
    Visited.Add(ATarget, True);
    for var Hop: Integer:= 1 to MAX_THREAD_HOPS do
    begin
      var Next: TArray<TStep>:= nil;
      for var St: TStep in Frontier do
      begin
        var Facts: TRoutineThreadFacts:= RoutineFacts(St.Id);
        var Wit: string:= if AQuit then Facts.QuitWitness else Facts.Witness;
        if Wit <> '' then
        begin
          AReach.Path   := St.Path;
          AReach.Witness:= Wit;
          Cache.Add(ATarget, AReach);
          Exit(True);
        end;
        for var C: Int64 in Facts.Callees do
        begin
          if Visited.ContainsKey(C) then Continue;
          Visited.Add(C, True);
          var N: TStep;
          N.Id  := C;
          N.Path:= St.Path + ' -> ' + ShortName(SymbolOf(C).QualifiedName);
          Next:= Next + [N];
        end;
      end;
      Frontier:= Next;
    end;
  finally
    Visited.Free;
  end;
  Cache.Add(ATarget, AReach);
  Result:= False;
end;

procedure TRefTypeScan.EmitThreadFinding(const ATouch: TThreadTouch; const AMessage: string; const ARuleId: string);
begin
  var Key: Int64:= PosKey(ATouch.StartLine, ATouch.StartCol);
  if FEmitted.ContainsKey(Key) then Exit;
  FEmitted.Add(Key, True);
  var F: TLintFinding:= Default(TLintFinding);
  F.RuleId   := ARuleId;
  { A class nothing constructs never runs its Execute: still reported, labelled and down-ranked. }
  F.Severity := if FNeverBuilt then SEV_HINT else SEV_WARNING;
  F.Message  := if FNeverBuilt then AMessage + NEVER_BUILT_LABEL else AMessage;
  F.FileId   := FFileId;
  F.FilePath := FPath;
  F.StartLine:= ATouch.StartLine;
  F.StartCol := ATouch.StartCol;
  F.EndLine  := ATouch.EndLine;
  F.EndCol   := ATouch.EndCol;
  FFindings.Add(F);
end;

procedure TRefTypeScan.EmitReach(const ATouch: TThreadTouch; const AEntry: string);
var
  Reach: TThreadReach;
begin
  if ReachOf(ATouch.Target, Reach) then
    EmitThreadFinding(ATouch, Format('%s runs on a worker thread and reaches UI code: %s -> %s, which touches %s ' +
      '-- marshal the call through Synchronize or Queue', [AEntry, AEntry, Reach.Path, Reach.Witness]));
end;

{ The written text of a process-ending call at this node, '' when the node is not one. }
function TRefTypeScan.QuitHitOf(const ANode: TTSNode): string;
begin
  Result:= '';
  var NT: string:= ANode.NodeType;
  if NT = NODE_DOT then
  begin
    var Qual: string:= Text(ANode.ChildByField(FIELD_LHS)).Replace(' ', '').ToLower;
    var Member: string:= Text(ANode.ChildByField(FIELD_RHS)).Replace(' ', '').ToLower;
    if (Qual = QUIT_APPLICATION) and (Member = QUIT_TERMINATE) then Result:= 'Application.Terminate'
    else if MatchStr(Member, QUIT_ROUTINES) and MatchStr(Qual, QUIT_QUALIFIERS) then Result:= Text(ANode);
  end
  else if (NT = TYPE_NODE_ID) and MatchStr(Text(ANode).ToLower, QUIT_ROUTINES) then Result:= Text(ANode);
end;

{ The first process-ending call in a routine body, under the same skips as CheckQuits (marshal arguments, lambdas,
  nested routines). RN 149: lets a quit reached through a called routine be reported at the call site. }
function TRefTypeScan.FirstQuit(const ANode: TTSNode; out ALine: Integer): string;  // dl:ok too-many-exit-points@8efa -- guard-clause ladder of one decision (149 RT), each exit a named refusal
begin
  Result:= '';
  ALine:= 0;
  if ANode.IsNull then Exit;
  var NT: string:= ANode.NodeType;
  if (NT = NODE_LAMBDA) or (NT = NODE_DEFPROC) then Exit;
  Result:= QuitHitOf(ANode);
  if Result <> '' then
  begin
    ALine:= Integer(ANode.StartPoint.Row) + 1;
    Exit;
  end;
  if NT = NODE_CALL then
  begin
    var Ent: TTSNode:= ANode.ChildByField(FIELD_ENTITY);
    var Callee: string:= '';
    if (not Ent.IsNull) and (Ent.NodeType = TYPE_NODE_ID) then Callee:= Text(Ent)
    else if (not Ent.IsNull) and (Ent.NodeType = NODE_DOT) then Callee:= Text(Ent.ChildByField(FIELD_RHS));
    if MatchStr(Callee.ToLower, MARSHAL_CALLS) then Exit;
  end;
  if NT = NODE_DOT then
    Exit(FirstQuit(ANode.ChildByField(FIELD_LHS), ALine));
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
  begin
    Result:= FirstQuit(ANode.NamedChild(I), ALine);
    if Result <> '' then Exit;
  end;
end;

{ FPFIX25-7: True when the line of ANode, or the line above it, carries a `dl:ok halt-in-library` review: the author has
  already judged this process exit deliberate (a watcher thread's ExitProcess), and halt-in-library and quit-from-thread
  ask the same question of the same call, so one marker answers both. }
function TRefTypeScan.IsReviewedHalt(const ANode: TTSNode): Boolean;
begin
  var First: Integer:= Integer(ANode.StartByte);
  var Last : Integer:= First;
  var Lines: Integer:= 0;
  while (First > 0) and (First <= Length(FSrc)) and (Lines < HALT_REVIEW_LINES) do
  begin
    if FSrc[First - 1] = LF_BYTE then Inc(Lines);
    if Lines < HALT_REVIEW_LINES then Dec(First);
  end;
  while (Last >= 0) and (Last < Length(FSrc)) and (FSrc[Last] <> LF_BYTE) do Inc(Last);
  Result:= (Last > First) and TEncoding.UTF8.GetString(FSrc, First, Last - First).ToLower.Contains('dl:ok halt-in-library');
end;

{ quit-from-thread: a call that ends the process or posts WM_QUIT, found anywhere in the thread body outside
  Synchronize/Queue arguments, nested routines and lambdas (those are entries of their own or not thread code). }
procedure TRefTypeScan.CheckQuits(const ANode: TTSNode; const AEntry: string);
var
  Hit: string;
begin
  if ANode.IsNull then Exit;
  var NT: string:= ANode.NodeType;
  if (NT = NODE_LAMBDA) or (NT = NODE_DEFPROC) then Exit;
  Hit:= QuitHitOf(ANode);
  if (NT = NODE_DOT) and (Hit = '') then CheckQuits(ANode.ChildByField(FIELD_LHS), AEntry);
  if NT = NODE_CALL then
  begin
    var Ent: TTSNode:= ANode.ChildByField(FIELD_ENTITY);
    var Callee: string:= '';
    if (not Ent.IsNull) and (Ent.NodeType = TYPE_NODE_ID) then Callee:= Text(Ent)
    else if (not Ent.IsNull) and (Ent.NodeType = NODE_DOT) then Callee:= Text(Ent.ChildByField(FIELD_RHS));
    if MatchStr(Callee.ToLower, MARSHAL_CALLS) then Exit;
  end;
  if (Hit <> '') and IsReviewedHalt(ANode) then Exit;
  if Hit <> '' then
  begin
    var T: TThreadTouch:= Default(TThreadTouch);
    T.StartLine:= Integer(ANode.StartPoint.Row) + 1;
    T.StartCol := Utf8ByteColToCharCol(FSrc, ANode.StartByte, ANode.StartPoint.Column) + 1; { 1.52 BK-COLS2: character column }
    T.EndLine  := Integer(ANode.EndPoint.Row) + 1;
    T.EndCol   := Utf8ByteColToCharCol(FSrc, ANode.EndByte, ANode.EndPoint.Column) + 1;
    EmitThreadFinding(T, Format('%s runs on a worker thread and calls %s -- that ends the whole process (or posts WM_QUIT to this ' +
      'thread''s queue) from the wrong thread; signal the main thread through Synchronize or Queue instead', [AEntry, Hit]), QUIT_FROM_THREAD_RULE);
    Exit;
  end;
  if NT = NODE_DOT then Exit;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    CheckQuits(ANode.NamedChild(I), AEntry);
end;

procedure TRefTypeScan.CheckThreadBody(const ABody: TTSNode; const AEntry: string);
begin
  if ABody.IsNull then Exit;
  if Wants(QUIT_FROM_THREAD_RULE) then
  begin
    CheckQuits(ABody, AEntry);
    { RN 149: a quit reached through a routine the body calls (ReachOf over the resolved calls). }
    var QSelf: TTypeFacts:= FSelfFacts;
    CollectBody(ABody);
    var QTouches: TArray<TThreadTouch>:= FTouches.ToArray;
    for var T: TThreadTouch in QTouches do
    begin
      var QReach: TThreadReach;
      if T.IsCall and ReachOf(T.Target, QReach, True) then
        EmitThreadFinding(T, Format('%s runs on a worker thread and reaches a call that ends the whole process: %s -> %s, which calls %s ' +
          '-- signal the main thread through Synchronize or Queue instead', [AEntry, AEntry, QReach.Path, QReach.Witness]), QUIT_FROM_THREAD_RULE);
    end;
    FSelfFacts:= QSelf;
  end;
  if (not Wants(UI_ACCESS_IN_THREAD_TYPED_RULE)) or BodyNames(ABody, GUARD_WORDS) then Exit;
  var SavedSelf: TTypeFacts:= FSelfFacts;
  CollectBody(ABody);
  var Touches: TArray<TThreadTouch>:= FTouches.ToArray;
  for var T: TThreadTouch in Touches do
    if T.IsCall then EmitReach(T, AEntry)
    else EmitThreadFinding(T, Format('%s runs on a worker thread and touches %s -- VCL/FMX is not thread-safe; ' +
      'marshal it through Synchronize or Queue', [AEntry, T.Text]));
  FSelfFacts:= SavedSelf;
end;

procedure TRefTypeScan.CheckExecuteEntry(const ANode: TTSNode);
begin
  var Hdr: TTSNode:= ANode.ChildByField(FIELD_HEADER);
  if Hdr.IsNull then Exit;
  var Name: TTSNode:= Hdr.ChildByField(FIELD_NAME);
  if Name.IsNull or (not SameText(Text(Name.ChildByField(FIELD_RHS)), EXECUTE_NAME)) then Exit;
  var Cls: string:= Text(Name.ChildByField(FIELD_LHS));
  if not DescendsFromRoot(FactsOfName(Cls), THREAD_ROOT) then Exit;
  FNeverBuilt:= ClassNeverConstructed(LeafOf(Cls));
  try
    CheckThreadBody(ANode.ChildByField(FIELD_BODY), LeafOf(Cls) + DOT_SEP + EXECUTE_NAME);
  finally
    FNeverBuilt:= False;
  end;
end;

procedure TRefTypeScan.CheckThreadStart(const ANode: TTSNode);
const
  ROUTINE_KINDS = [skMethod, skFunction, skProcedure];
var
  Fact: TRefFact;
begin
  var Ent : TTSNode:= ANode.ChildByField(FIELD_ENTITY);
  var Args: TTSNode:= ANode.ChildByField(FIELD_ARGS);
  { A generic call, TTask.Future<T>(..), has no exprDot at its head: the written name decides. }
  if Ent.IsNull or Args.IsNull or (Ent.NodeType = TYPE_NODE_ID) then Exit;
  var Written: string:= TRegEx.Replace(Text(Ent), GENERIC_ARGS_RX, '');
  Written:= Written.Replace('&', '').Replace(' ', '').ToLower;
  var Parts: TArray<string>:= Written.Split([DOT_SEP]);
  if Length(Parts) < 2 then Exit;
  var Start: string:= Parts[High(Parts) - 1] + DOT_SEP + Parts[High(Parts)];
  var Known: Boolean:= False;
  for var S: string in THREAD_STARTS do
    if S = Start then Known:= True;
  { A project class of that name is not the RTL's, where the file can see it. }
  if (not Known) or SeesOwnClass(Parts[High(Parts) - 1]) then Exit;
  var Entry: string:= TRegEx.Replace(Text(Ent), '\s+', '') + ' body';
  for var I: Integer:= 0 to Integer(Args.NamedChildCount) - 1 do
  begin
    var Arg: TTSNode:= Args.NamedChild(I);
    if Arg.NodeType = NODE_LAMBDA then
    begin
      var Body: TTSNode:= Arg.ChildByField(FIELD_BODY);
      CheckThreadBody(if Body.IsNull then Arg else Body, Entry);
      Continue;
    end;
    var Last: TTSNode:= if Arg.NodeType = NODE_DOT then Arg.ChildByField(FIELD_RHS) else Arg;
    if Last.IsNull or (Last.NodeType <> TYPE_NODE_ID) or (not FactAt(Last, Fact)) or (Fact.MemberSym <= 0) then Continue;
    if SymbolOf(Fact.MemberSym).Kind in ROUTINE_KINDS then
    begin
      var T: TThreadTouch:= Default(TThreadTouch);
      T.IsCall   := True;
      T.StartLine:= Integer(Arg.StartPoint.Row) + 1;
      T.StartCol := Utf8ByteColToCharCol(FSrc, Arg.StartByte, Arg.StartPoint.Column) + 1; { 1.52 BK-COLS2: character column }
      T.EndLine  := Integer(Arg.EndPoint.Row) + 1;
      T.EndCol   := Utf8ByteColToCharCol(FSrc, Arg.EndByte, Arg.EndPoint.Column) + 1;
      T.Target   := Fact.MemberSym;
      EmitReach(T, Entry);
    end;
  end;
end;

procedure TRefTypeScan.Walk(const ANode: TTSNode);
begin
  if ANode.IsNull then Exit;
  var NT: string:= ANode.NodeType;
  if NT = NODE_CALL then
  begin
    CheckCast(ANode);
    if Wants(ARGUMENT_NARROWS_RULE) then CheckArguments(ANode);
  end
  else if IsAsNode(ANode) then CheckCast(ANode)
  else if NT = NODE_BINARY then CheckIs(ANode)
  else if (NT = NODE_ASSIGN) and Wants(INTERFACE_HOLDER_RULE) then CheckAssign(ANode);
  if Wants(UI_ACCESS_IN_THREAD_TYPED_RULE) or Wants(QUIT_FROM_THREAD_RULE) then
  begin
    if NT = NODE_DEFPROC then CheckExecuteEntry(ANode)
    else if NT = NODE_CALL then CheckThreadStart(ANode);
  end;
  var IsWith: Boolean:= NT = NODE_WITH;
  if IsWith and Wants(WITH_ON_TEMPORARY_RULE) then CheckWith(ANode);
  if IsWith then Inc(FWithDepth);
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    Walk(ANode.NamedChild(I));
  if IsWith then Dec(FWithDepth);
end;

procedure TRefTypeScan.ScanFile(AFileId: Int64);
begin
  FFileId:= AFileId;
  FPath  := FStore.GetFilePath(AFileId);
  if FPath = '' then Exit;
  var PF: TParsedFile:= TAstParseCache.Get(FPath);
  if PF.Tree = nil then Exit;
  FSrc:= PF.Src;
  LoadFileScope(AFileId, FPath);
  LoadRefs(AFileId);
  if FRefs.Count = 0 then Exit;
  FWithDepth:= 0;
  FEmitted.Clear;
  FreeAndNil(FTests);
  if Wants(UNSAFE_TYPECAST_RULE) then FTests:= TClassTests.Create(PF.Tree.RootNode, FSrc);
  Walk(PF.Tree.RootNode);
end;

function RefStaticTypeAt(const AStore: ISymbolStore; AFileId: Int64; ALine, ACol: Integer; const AName: string;
  out ATypeLeaf: string): Boolean;
var
  Q: TFDQuery;
begin
  Result   := False;
  ATypeLeaf:= '';
  if (AStore = nil) or (AFileId <= 0) or (AStore is not TSQLiteSymbolStore) then Exit;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
    Q.SQL.Text  := 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''ref_types''';
    Q.Open;
    if Q.Eof then Exit;
    Q.Close;
    Q.SQL.Text:= 'SELECT t.type_qname FROM refs r JOIN ref_types t ON t.ref_id = r.id ' +
                 'WHERE r.file_id = :f AND r.start_line = :l AND r.start_col = :c AND r.name_text = :n COLLATE NOCASE LIMIT 1';
    Q.ParamByName('f').AsLargeInt  := AFileId;
    Q.ParamByName('l').AsInteger   := ALine;
    Q.ParamByName('c').AsInteger   := ACol;
    Q.ParamByName('n').AsWideString:= AName;
    Q.Open;
    if Q.Eof then Exit;
    ATypeLeaf:= LeafOf(Q.Fields[0].AsString);
    Result   := True;
  finally
    Q.Free;
  end;
end;

procedure TRefTypeScan.Attach(AFileId: Int64; const ASrc: TBytes);
begin
  FFileId   := AFileId;
  FSrc      := ASrc;
  FWithDepth:= 0;
  LoadFileScope(AFileId, FStore.GetFilePath(AFileId));
  LoadRefs(AFileId);
end;

function TRefTypeScan.ExprTypeLeaf(const ANode: TTSNode; out ALeaf: string): Boolean;
begin
  ALeaf := '';
  Result:= False;
  if ANode.IsNull then Exit;
  var Inner: TTSNode:= ANode;
  while (not Inner.IsNull) and (Inner.NodeType = NODE_PARENS) do Inner:= Inner.NamedChild(0);
  if Inner.IsNull then Exit;
  if InWithScope(ANode) then Exit(WithProofLeaf(Inner, ALeaf));
  var T: TExprType:= StaticType(ANode);
  if T.Known and (T.Facts.Name <> '') then
  begin
    ALeaf := LeafOf(T.Facts.Name);
    Exit(True);
  end;
  { A type the store has no class for (a record, a simple type) still has its recorded name. }
  var Fact: TRefFact;
  var Name: TTSNode:= LastHopName(Inner);
  if Name.IsNull or (Name.NodeType <> TYPE_NODE_ID) or not FactAt(Name, Fact) or (Fact.TypeQName = '') then Exit;
  ALeaf := LeafOf(Fact.TypeQName);
  Result:= ALeaf <> '';
end;

class function TRefTypeScan.InWithScope(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var P: TTSNode:= ANode.Parent;
  while not P.IsNull do
  begin
    if P.NodeType = NODE_WITH then
    begin
      { The first subject is evaluated outside its own with; every other child is inside. The
        grammar's keywords are named children (kWith first). A comment before the subject reads as
        the first child: that errs towards unknown. }
      var First: TTSNode:= Default(TTSNode);
      for var I: Integer:= 0 to Integer(P.NamedChildCount) - 1 do
      begin
        First:= P.NamedChild(I);
        if not First.NodeType.StartsWith(KEYWORD_NODE_PREFIX) then Break;
      end;
      if First.IsNull or (ANode.StartByte < First.StartByte) or (ANode.EndByte > First.EndByte) then Exit(True);
    end;
    P:= P.Parent;
  end;
end;

class function TRefTypeScan.LastHopName(const AInner: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if AInner.NodeType = TYPE_NODE_ID then Result:= AInner
  else if AInner.NodeType = NODE_DOT then Result:= AInner.ChildByField(FIELD_RHS)
  else if AInner.NodeType = NODE_CALL then
  begin
    var Ent: TTSNode:= AInner.ChildByField(FIELD_ENTITY);
    if Ent.IsNull then Exit;
    if Ent.NodeType = TYPE_NODE_ID then Result:= Ent
    else if Ent.NodeType = NODE_DOT then Result:= Ent.ChildByField(FIELD_RHS);
  end;
end;

function TRefTypeScan.WithProofLeaf(const AInner: TTSNode; out ALeaf: string): Boolean;
var
  Fact: TRefFact;
begin
  ALeaf := '';
  Result:= False;
  var Name: TTSNode:= LastHopName(AInner);
  if Name.IsNull or (Name.NodeType <> TYPE_NODE_ID) or not FactAt(Name, Fact) then Exit;
  if (Fact.TypeQName = '') or (Fact.Via = VIA_CAST) then Exit;
  { The resolver's with verdict decided the chain's leftmost name, unless that name is a cast head:
    the cast rung takes any call whose name is a type, without asking the with scope. }
  var Root: TTSNode:= AInner;
  while not Root.IsNull do
    if Root.NodeType = NODE_DOT then Root:= Root.ChildByField(FIELD_LHS)
    else if Root.NodeType = NODE_CALL then Root:= Root.ChildByField(FIELD_ENTITY)
    else Break;
  if Root.IsNull or (Root.NodeType <> TYPE_NODE_ID) then Exit;
  if not SameText(Text(Root), SELF_WORD) then
  begin
    var RootFact: TRefFact;
    if (not FactAt(Root, RootFact)) or (RootFact.TypeQName = '') or (RootFact.Via = VIA_CAST) then Exit;
  end;
  ALeaf := LeafOf(Fact.TypeQName);
  Result:= ALeaf <> '';
end;

function TRefTypeScan.DescentOf(const ATypeLeaf, AAncestorLeaf: string): TDescent;
begin
  Result:= tdUnknown;
  var F: TTypeFacts:= FactsOfName(ATypeLeaf);
  if (not F.Known) or not (F.IsClass or F.IsIntf) then Exit;
  if F.HasAncestor(LeafOf(AAncestorLeaf).ToLower) then Exit(tdYes);
  { v152 FPS: an intersected closure (a homonym here or below) proves presence only; absence of the
    ancestor from it says nothing about the declaration the compiler picks. }
  if F.Complete and not F.Homonym and not F.HomonymBase then Result:= tdNo;
end;

constructor TExprTypeReader.Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ASrc: TBytes);
begin
  inherited Create;
  if (AStore = nil) or (AStore is not TSQLiteSymbolStore) then Exit;
  FScan := TRefTypeScan.Create(AStore, ALibStore, nil);
  FReady:= TRefTypeScan(FScan).HasFact;
  if FReady and (AFileId > 0) then TRefTypeScan(FScan).Attach(AFileId, ASrc);
end;

destructor TExprTypeReader.Destroy;
begin
  FScan.Free;
  inherited Destroy;
end;

function TExprTypeReader.TypeLeafOf(const ANode: TTSNode; out ALeaf: string): Boolean;
begin
  ALeaf := '';
  Result:= FReady and TRefTypeScan(FScan).ExprTypeLeaf(ANode, ALeaf);
end;

function TExprTypeReader.Descends(const ATypeLeaf, AAncestorLeaf: string): TDescent;
begin
  Result:= tdUnknown;
  if FScan <> nil then Result:= TRefTypeScan(FScan).DescentOf(ATypeLeaf, AAncestorLeaf);
end;

function TypeDescendsFrom(const AStore, ALibStore: ISymbolStore; const ATypeLeaf, AAncestorLeaf: string): TDescent;
begin
  var R: TExprTypeReader:= TExprTypeReader.Create(AStore, ALibStore, 0, nil);
  try
    Result:= R.Descends(ATypeLeaf, AAncestorLeaf);
  finally
    R.Free;
  end;
end;

function StaticTypeLeafOfExpr(const AStore: ISymbolStore; AFileId: Int64; const ANode: TTSNode; const ASrc: TBytes;
  out ALeaf: string): Boolean;
begin
  var R: TExprTypeReader:= TExprTypeReader.Create(AStore, nil, AFileId, ASrc);
  try
    Result:= R.TypeLeafOf(ANode, ALeaf);
  finally
    R.Free;
  end;
end;
function RefTypeRuleDefaultOff(const ARuleId: string): Boolean;
begin
  Result:= False;
  for var S: string in REF_TYPE_RULES_OFF do
    if SameText(S, ARuleId) then Exit(True);
end;

function CollectRefTypeRules(const AStore, ALibStore: ISymbolStore; const ARules: TArray<string>;
  AOnlyFileId: Int64): TArray<TLintFinding>;
begin
  Result:= nil;
  if (AStore = nil) or (Length(ARules) = 0) or (AStore is not TSQLiteSymbolStore) then Exit;
  var Scan: TRefTypeScan:= TRefTypeScan.Create(AStore, ALibStore, ARules);
  try
    if not Scan.HasFact then Exit;
    if AOnlyFileId > 0 then Scan.ScanFile(AOnlyFileId)
    else
      for var Id: Int64 in AStore.GetAllFileIds do
      begin
        Scan.ScanFile(Id);
        TAstParseCache.Clear; { a whole-project walk: one tree at a time }
      end;
    Result:= Scan.Findings;
  finally
    Scan.Free;
  end;
end;

end.
