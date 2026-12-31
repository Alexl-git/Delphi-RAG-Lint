unit DRagLint.Refactor.RedundantCast;

// ---------------------------------------------------------------------------
// `lint --fix --fix-rule redundant-cast`: removes hard casts whose operand already has exactly the target type (lane 144,
// item 1 of docs\wiki\redundant-cast-fix.md). The static proof reads ref_types (F1) and refuses by name whatever it
// cannot prove; every applied rewrite then passes the compile gate (DRagLint.Refactor.CompileGate).
// Identity only: an upcast can change which hidden non-virtual member binds, so it is never touched.
// ---------------------------------------------------------------------------

interface

uses
  System.SysUtils, DRagLint.Core.Interfaces;

type
  /// <summary>The flags of one `lint --fix --fix-rule redundant-cast` run.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.RedundantCast.pas) ?, DRagLint.CLI.LintRun.DoRedundantCastFix (DRagLint.CLI.LintRun.pas), DRagLint.Refactor.RedundantCast.PlanRedundantCasts (DRagLint.Refactor.RedundantCast.pas) ?, DRagLint.Refactor.RedundantCast.RunRedundantCastFix (DRagLint.Refactor.RedundantCast.pas) ?, DRagLint.Refactor.RedundantCast.TCastPlanner.Create (DRagLint.Refactor.RedundantCast.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.Refactor.RedundantCast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRedundantCastOptions = record
    /// <summary>--project: required with --apply; bounds the edit to the project's own roots.</summary>
    Project: string;
    /// <summary>--platform, '' = win64.</summary>
    Platform: string;
    /// <summary>--rsvars, '' = the Studio the registry / BDS names.</summary>
    RsVars: string;
    /// <summary>--build-timeout in whole seconds, as typed; '' or '0' = no limit.</summary>
    BuildTimeout: string;
    /// <summary>The file or the folder named on the command line; '' = every file of the index. A file the index does not hold is an
    /// error, not an empty plan.</summary>
    Target: string;
    /// <summary>--fix-line: only the casts on this line; 0 = all.</summary>
    Line: Integer;
    /// <summary>--apply: write through the compile gate.</summary>
    Apply: Boolean;
    /// <summary>--no-backup (apply only).</summary>
    NoBackup: Boolean;
    /// <summary>--no-compile: legal on the dry run only (which builds nothing anyway); refused with --apply.</summary>
    NoCompile: Boolean;
    /// <summary>--format json.</summary>
    Json: Boolean;
  end;

  /// <summary>One cast the planner looked at.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.RedundantCast.pas) ?, DRagLint.Refactor.RedundantCast.TCastPlanner.CountConversion (DRagLint.Refactor.RedundantCast.pas) ?, DRagLint.Refactor.RedundantCast.TCastPlanner.Create (DRagLint.Refactor.RedundantCast.pas) ?, DRagLint.Refactor.RedundantCast.TCastPlanner.Decide (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.Refuse (DRagLint.Refactor.RedundantCast.pas) ? (+2 more)</para>
  /// <para>Used in units: DRagLint.Refactor.RedundantCast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCastSite = record
    /// <summary>The file.</summary>
    FilePath: string;
    /// <summary>1-based line of the cast's type name.</summary>
    Line: Integer;
    /// <summary>1-based column of the cast's type name.</summary>
    Col: Integer;
    /// <summary>1-based column one past the closing parenthesis; 0 when the shape was not read.</summary>
    EndCol: Integer;
    /// <summary>The cast as written, or the type name alone when the parenthesis was not read.</summary>
    CastText: string;
    /// <summary>The text that replaces the cast; '' on a refusal.</summary>
    OperandText: string;
    /// <summary>'' for a fix; else the refusal's name.</summary>
    Kind: string;
    /// <summary>Why, in words; '' for a fix.</summary>
    Reason: string;
  end;

  /// <summary>How many real conversions fell in one class, with one of them to read.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.RedundantCast.pas) ?, DRagLint.Refactor.RedundantCast.TCastPlanner.CountConversion (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.Create (DRagLint.Refactor.RedundantCast.pas) ?, DRagLint.Refactor.RedundantCast.TCastPlanner.Run (DRagLint.Refactor.RedundantCast.pas) ?</para>
  /// <para>Used in units: DRagLint.Refactor.RedundantCast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TConversionClass = record
    /// <summary>enum-target, other-target (a record or the like), downcast, upcast, unrelated, chain-unknown (an ancestor
    /// no index holds), or same-name (two symbols of one name: the one class a later proof could still remove).</summary>
    Name: string;
    /// <summary>How many casts.</summary>
    Count: Integer;
    /// <summary>The first one met: file:line and the type names.</summary>
    Example: string;
  end;

  /// <summary>The verdict over one index.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.BuildGateFiles (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.PlanRedundantCasts (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.RefusalCounts (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.Run (DRagLint.Refactor.RedundantCast.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Refactor.RedundantCast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCastPlan = record
    /// <summary>The casts proved identity, in file and line order.</summary>
    Fixes: TArray<TCastSite>;
    /// <summary>Every cast that could be one and could not be proved, each with its named reason.</summary>
    Refused: TArray<TCastSite>;
    /// <summary>The casts between two different types: real conversions, in neither list.</summary>
    NotIdentity: Integer;
    /// <summary>NotIdentity split by why the two types differ; the counts add up to NotIdentity.</summary>
    NotIdentityBy: TArray<TConversionClass>;
  end;

  /// <summary>A source file read once: its text, the same text with comments and strings blanked, and its lines.</summary>
  /// <remarks>
  /// Masked has the length of Text, so an offset means the same in both. Comments become spaces, string
  /// literals #1; line breaks stay. Line numbers are 1-based, as in the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Refactor.ChangeSignature.ParamsOfSignature (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.ChangeSignature.TSigPlanner.BuildNew (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.ChangeSignature.TSigPlanner.Source (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.CreateOverload.ParamsOfText (DRagLint.Refactor.CreateOverload.pas), DRagLint.Refactor.CreateOverload.ResultOfSignature (DRagLint.Refactor.CreateOverload.pas) (+63 more)</para>
  /// <para>Used in units: DRagLint.Refactor.ChangeSignature, DRagLint.Refactor.CreateOverload, DRagLint.Refactor.DmSplitApply, DRagLint.Refactor.ExtractInterface, DRagLint.Refactor.ExtractInterface.Units, DRagLint.Refactor.ExtractSuperclass, DRagLint.Refactor.LazyInit, DRagLint.Refactor.NarrowParam, DRagLint.Refactor.RedundantCast, DRagLint.Refactor.TextScan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMaskedSource = class
  strict private
    /// <summary><!-- drag-lint:auto sum -->Blanks comments with spaces and string
    /// literals with CMaskString, keeping every offset, and notes per line where the
    /// directives and the conditional regions are.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.RedundantCast.TMaskedSource.Create (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.TMaskedSource.CreateFromText (DRagLint.Refactor.RedundantCast.pas)</para>
    /// <para>Calls: Copy, Directive, DRagLint.Refactor.RedundantCast.TMaskedSource.Scan.Blank, DRagLint.Refactor.RedundantCast.TMaskedSource.Scan.NewLine, DRagLint.Refactor.RedundantCast.TMaskedSource.Scan.SkipComment, MatchStr, NamePattern, PosEx, System.SysUtils.CharInSet/2, UniqueString, UpperCase</para>
    /// <para>Complexity: 17 (cyclomatic, outer body), 81 lines (full implementation)</para>
    /// <para>Reads: Text, Masked   Writes: Masked</para>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Scan.Blank"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Scan.NewLine"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Scan.SkipComment"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Scan;
  public
    /// <summary>The file; '' for CreateFromText.</summary>
    Path: string;  // dl:ok public-field@4449 -- a read-only view of one file, read in tight scan loops; the class owns no invariant to guard
    /// <summary>The decoded text.</summary>
    Text: string;  // dl:ok public-field@c27a -- a read-only view of one file, read in tight scan loops; the class owns no invariant to guard
    /// <summary>The file's encoding; nil for CreateFromText.</summary>
    Enc: TEncoding;  // dl:ok public-field@df5f -- a read-only view of one file, read in tight scan loops; the class owns no invariant to guard
    /// <summary>Text with comments and strings blanked.</summary>
    Masked: string;  // dl:ok public-field@4fd5 -- a read-only view of one file, read in tight scan loops; the class owns no invariant to guard
    /// <summary>The 1-based offset of each line; index 0 is unused.</summary>
    Starts: TArray<Integer>;  // dl:ok public-field@1872 -- a read-only view of one file, read in tight scan loops; the class owns no invariant to guard
    /// <summary>Per line: inside, or holding an edge of, a conditional region.</summary>
    CondAt: TArray<Boolean>;  // dl:ok public-field@c356 -- a read-only view of one file, read in tight scan loops; the class owns no invariant to guard
    /// <summary>Per line: holds a compiler directive.</summary>
    DirAt: TArray<Boolean>;  // dl:ok public-field@b487 -- a read-only view of one file, read in tight scan loops; the class owns no invariant to guard
    /// <summary>Reads and scans a file.</summary>
    /// <param name="pPath">The file.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.ChangeSignature.TSigPlanner.Source (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.CreateOverload.TOverloadPlanner.Source (DRagLint.Refactor.CreateOverload.pas), DRagLint.Refactor.ExtractInterface.TIfacePlanner.MapsInterface (DRagLint.Refactor.ExtractInterface.pas), DRagLint.Refactor.ExtractInterface.TIfacePlanner.PlaceOwnUnit (DRagLint.Refactor.ExtractInterface.pas), DRagLint.Refactor.ExtractInterface.TIfacePlanner.PlanRetype (DRagLint.Refactor.ExtractInterface.pas) (+7 more)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TryReadSourceBytes, DRagLint.Refactor.RedundantCast.TMaskedSource.Scan, DRagLint.Report.CyclePlan.DecodeSource</para>
    /// <para>constructor</para>
    /// <para>Reads: Enc   Writes: Path, Text</para>
    /// <seealso cref="DRagLint.Core.Encoding.TryReadSourceBytes"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Scan"/>
    /// <seealso cref="DRagLint.Report.CyclePlan.DecodeSource"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.CreateFromText"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.LineEnd"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pPath: string);
    /// <summary>Scans text already in memory.</summary>
    /// <param name="pText">The text.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.ChangeSignature.ParamsOfSignature (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.ChangeSignature.TSigPlanner.BuildNew (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.CreateOverload.ParamsOfText (DRagLint.Refactor.CreateOverload.pas), DRagLint.Refactor.CreateOverload.ResultOfSignature (DRagLint.Refactor.CreateOverload.pas), DRagLint.Refactor.CreateOverload.TOverloadPlanner.BodyArg (DRagLint.Refactor.CreateOverload.pas) (+12 more)</para>
    /// <para>Calls: DRagLint.Refactor.RedundantCast.TMaskedSource.Scan</para>
    /// <para>constructor</para>
    /// <para>Writes: Text</para>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Scan"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Create"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.LineEnd"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.LineOf"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.OffsetOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor CreateFromText(const pText: string);
    /// <summary>The offset of a line and column.</summary>
    /// <param name="pLine">1-based line.</param>
    /// <param name="pCol">1-based column.</param>
    /// <returns>The 1-based offset; 0 when there is no such line.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.ChangeSignature.TSigPlanner.ArgCountAt (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.ChangeSignature.TSigPlanner.PlanSite (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.ChangeSignature.TSigPlanner.ReadHeader (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.CreateOverload.TOverloadPlanner.CheckSite (DRagLint.Refactor.CreateOverload.pas), DRagLint.Refactor.CreateOverload.TOverloadPlanner.ReadHeader (DRagLint.Refactor.CreateOverload.pas) (+24 more)</para>
    /// <para>Returns: Starts[pLine] + pCol - 1</para>
    /// <para>Reads: Starts</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Create"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.CreateFromText"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.LineEnd"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.LineOf"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Scan"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OffsetOf(pLine, pCol: Integer): Integer;
    /// <summary>The offset one past a line's last character, its line break excluded.</summary>
    /// <param name="pLine">1-based line; must exist.</param>
    /// <returns>The offset.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.ChangeSignature.TSigPlanner.AddSpanEdit (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.CreateOverload.LineText (DRagLint.Refactor.CreateOverload.pas), DRagLint.Refactor.CreateOverload.TOverloadPlanner.PlanEdits (DRagLint.Refactor.CreateOverload.pas), DRagLint.Refactor.DmSplitApply.TSplitBuilder.LoadMembers (DRagLint.Refactor.DmSplitApply.pas), DRagLint.Refactor.DmSplitApply.TSplitBuilder.SplitUnit (DRagLint.Refactor.DmSplitApply.pas) (+12 more)</para>
    /// <para>Calls: System.SysUtils.CharInSet/2</para>
    /// <para>Reads: Starts, Text</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Create"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.CreateFromText"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.LineOf"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.OffsetOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LineEnd(pLine: Integer): Integer;
    /// <summary>The line holding an offset.</summary>
    /// <param name="pOffset">1-based offset.</param>
    /// <returns>The 1-based line.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.ChangeSignature.KeyAt (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.ChangeSignature.TSigPlanner.AddSpanEdit (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.ChangeSignature.TSigPlanner.PlanHeader (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.CreateOverload.TOverloadPlanner.ArgStays (DRagLint.Refactor.CreateOverload.pas), DRagLint.Refactor.CreateOverload.TOverloadPlanner.PlanEdits (DRagLint.Refactor.CreateOverload.pas) (+12 more)</para>
    /// <para>Returns: Lo</para>
    /// <para>Reads: Starts</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Create"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.CreateFromText"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.LineEnd"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.OffsetOf"/>
    /// <seealso cref="DRagLint.Refactor.RedundantCast.TMaskedSource.Scan"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LineOf(pOffset: Integer): Integer;
  end;

  /// <summary>Raised when the index predates ref_types: there is no fact to prove anything with.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Refactor.RedundantCast.RunRedundantCastFix (DRagLint.Refactor.RedundantCast.pas) ?, DRagLint.Refactor.RedundantCast.TCastPlanner.Create (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.Run (DRagLint.Refactor.RedundantCast.pas)</para>
  /// <para>Used in units: DRagLint.Refactor.RedundantCast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ENoRefTypes = class(Exception);

/// <summary>Decides every hard cast of an index: fix, named refusal, or a real conversion.</summary>
/// <param name="pStore">The project's index; must be a SQLite store with ref_types.</param>
/// <param name="pLibraries">The platform library indexes, or none; they prove ancestors and name clashes.</param>
/// <param name="pOpts">Project, Target and Line bound the run.</param>
/// <returns>The plan. Reads the source files; writes nothing.</returns>
/// <exception cref="ENoRefTypes">The index has no ref_types table.</exception>
/// <remarks>
/// A cast is fixed only when ALL of these hold; the first that fails names the refusal: the file is what the
/// index read (stale-file), a source unit (include-file) and inside the project (outside-roots); the callee is a bare
/// name with its parenthesis on the same line, no comment and no directive (not-a-plain-cast, multi-line, comment-in-cast,
/// ifdef-line); the operand is a plain identifier chain, calls allowed, no index, dereference or operator (operand-shape),
/// holds no other cast (nested-cast: inner first, the outer one after a re-index), and its last name has a typed ref_types
/// row (operand-untyped, operand-type-unresolved, type-not-indexed); that type IS the target type by symbol id (else a
/// conversion, or alias-not-identical when an alias is involved); the name means one type and nothing else in the project
/// and the libraries (ambiguous-type-name), a non-generic (generic-type), non-procedural one, since a procedural value
/// without a cast may be CALLED (procedural-type); the operand does not name an overloaded routine (overloaded-operand);
/// neither the type nor the operand is declared under a conditional (conditional-decl); no `with` precedes it in its
/// routine (with-body); every ancestor of the enclosing class is indexed (unresolved-ancestor); and no include file and no
/// left-out branch in reach declares the type or the first name of the operand again (unread-code).
/// <para>A target the project does not declare is an identity by NAME only when the operand's type text is that very
/// name and the name is `string`, a class, record, interface, enum or non-procedural alias the indexes declare under
/// one qualified name, or (v162) an intrinsic scalar such as Integer or PChar that no index declares as a type or a
/// routine and a library index is loaded; a procedural library alias is procedural-type, anything else
/// type-not-indexed.</para>
/// <para>(1.63 T6) An operand whose last name is a LIBRARY member (`TStrings(Memo.Lines)`, an inherited `Owner`) has no
/// ref_types row: its type is the declared type of the one library property or field its ref is bound to
/// (refs.external_target), read from the library indexes; a routine, a type or two different types under that name
/// leave it untyped. Such a site is decided only when that type is the cast's very name; any other is no identity.
/// Without a library index nothing changes.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.RedundantCast.RunRedundantCastFix (DRagLint.Refactor.RedundantCast.pas)</para>
/// <para>Calls: DRagLint.Refactor.RedundantCast.TCastPlanner.Create, DRagLint.Refactor.RedundantCast.TCastPlanner.Run</para>
/// <para>Returns: Planner.Run</para>
/// <seealso cref="DRagLint.Refactor.RedundantCast.TCastPlanner.Create"/>
/// <seealso cref="DRagLint.Refactor.RedundantCast.TCastPlanner.Run"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanRedundantCasts(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>;  // dl:ok unused-public-symbol@8fa5 -- public API for the next gated rewrites (items 3 and 4) and the owed report rule
  const pOpts: TRedundantCastOptions): TCastPlan;

/// <summary>Runs the verb: prints the plan and, with --apply, writes the fixes through ApplyGated.</summary>
/// <param name="pStore">The project's index.</param>
/// <param name="pLibraries">The platform library indexes, or none.</param>
/// <param name="pOpts">The flags.</param>
/// <returns>0: dry run, or applied and built (or nothing to do). 1: the gate refused and the project is unchanged.
/// 2: bad flags, an index without ref_types, or a rollback that failed.</returns>
/// <exception cref="EInOutError"><!-- drag-lint:auto exc -->via DRagLint.Refactor.CompileGate.ApplyGated: nothing staged for %s</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoRedundantCastFix (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: Cardinal, Default, DRagLint.Core.JsonFile.JsonDocText, DRagLint.Refactor.CompileGate.ApplyGated, DRagLint.Refactor.CompileGate.FreshScratchName, DRagLint.Refactor.RedundantCast.BuildGateFiles, DRagLint.Refactor.RedundantCast.IndexHolds, DRagLint.Refactor.RedundantCast.PlanRedundantCasts, DRagLint.Refactor.RedundantCast.PrintPlanText, DRagLint.Refactor.RedundantCast.RunRedundantCastFix.SayError (+14 more)</para>
/// <para>Returns: CExitOk; CExitError; CExitRefused; if Gate.RollbackFailed then CExitError</para>
/// <para>Complexity: 20 (cyclomatic, outer body), 128 lines (full implementation)</para>
/// <para>Catches: ECompileGateCancelled (swallowed); EInOutError (swallowed); ENoRefTypes (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.JsonFile.JsonDocText"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.ApplyGated"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.FreshScratchName"/>
/// <seealso cref="DRagLint.Refactor.RedundantCast.BuildGateFiles"/>
/// <seealso cref="DRagLint.Refactor.RedundantCast.IndexHolds"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRedundantCastFix(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>;
  const pOpts: TRedundantCastOptions): Integer;

/// <summary>True when the file on disk is what the index read (mtime and sha, the basis of CycleFix's stale gate).</summary>
/// <param name="pStore">The index.</param>
/// <param name="pPath">The file; must exist.</param>
/// <returns>False when it changed since it was indexed.</returns>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
/// <exception cref="EFileNotFoundException"><!-- drag-lint:auto exc -->via DRagLint.Core.FileTime.FileMTimeUnix: Cannot read the last-write time of %s</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.ChangeSignature.TSigPlanner.CheckFresh (DRagLint.Refactor.ChangeSignature.pas), DRagLint.Refactor.CreateOverload.TOverloadPlanner.CheckFresh (DRagLint.Refactor.CreateOverload.pas), DRagLint.Refactor.ExtractInterface.TIfacePlanner.PlanRetype (DRagLint.Refactor.ExtractInterface.pas), DRagLint.Refactor.ExtractInterface.TIfacePlanner.RefuseClass (DRagLint.Refactor.ExtractInterface.pas), DRagLint.Refactor.ExtractSuperclass.TXsPlanner.CheckBaseUnit (DRagLint.Refactor.ExtractSuperclass.pas) (+6 more)</para>
/// <para>Calls: DRagLint.Core.Encoding.TryReadSourceBytes, DRagLint.Core.FileTime.FileMTimeUnix, DRagLint.Core.Interfaces.ISymbolStore.FileIsUpToDate, System.SysUtils.TEncoding.GetANSI, System.SysUtils.TEncoding.GetString/1</para>
/// <para>Returns: pStore.FileIsUpToDate(pPath, FileMTimeUnix(pPath), THashSHA2.GetHashString(TEncoding.ANSI.GetString(LBytes)))</para>
/// <seealso cref="DRagLint.Core.Encoding.TryReadSourceBytes"/>
/// <seealso cref="DRagLint.Core.FileTime.FileMTimeUnix"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FileIsUpToDate"/>
/// <seealso cref="System.SysUtils.TEncoding.GetANSI"/>
/// <seealso cref="System.SysUtils.TEncoding.GetString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsFileCurrent(const pStore: ISymbolStore; const pPath: string): Boolean;

/// <summary>The last code character before an offset.</summary>
/// <param name="pMasked">The masked text.</param>
/// <param name="pAt">The offset.</param>
/// <param name="pOffset">Receives that character's offset; 0 when there is none.</param>
/// <returns>The character, #0 when there is none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.NarrowParam.TNarrowPlanner.Decide (DRagLint.Refactor.NarrowParam.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.Decide (DRagLint.Refactor.RedundantCast.pas)</para>
/// <para>Calls: System.SysUtils.CharInSet/2</para>
/// <para>Returns: if pOffset &gt;= 1 then pMasked[pOffset]</para>
/// <para>Mutates: pOffset (out)</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LastCodeChar(const pMasked: string; pAt: Integer; out pOffset: Integer): Char;

implementation

uses
  DRagLint.Core.DelphiName,
  DRagLint.Core.Encoding, { TryReadSourceBytes }
  DRagLint.Core.JsonFile, { JsonDocText }
  System.IOUtils, System.JSON, System.StrUtils, System.RegularExpressions, System.Hash, System.Math, Winapi.Windows,
  System.Generics.Collections, System.Generics.Defaults,
  FireDAC.Comp.Client, FireDAC.Phys.SQLiteWrapper,
  DRagLint.Core.FileTime, DRagLint.Project.OwnRoots, DRagLint.Report.CyclePlan, DRagLint.Refactor.CompileGate, DRagLint.Refactor.ChangeSignature.Family, DRagLint.Refactor.UnreadText,
  DRagLint.Storage.SQLite;

const
  CMaskString  = #1;     // a string literal's characters in the masked text
  CLongQuotes  = 3;      // a literal of several lines opens with at least so many quotes
  CMaxChain    = 64;     // an ancestor chain longer than this is a cycle, and unproved
  CExitOk      = 0;
  CExitRefused = 1;
  CExitError   = 2;
  CMsPerSec    = 1000;
  CFixRule     = 'lint --fix --fix-rule redundant-cast';
  CSchema      = 'redundant-cast/1';
  CRootClass   = 'TObject';
  CViaLibMember = 'library-member'; // OperandVia of an operand typed from the library index (T6, 1.63)

type
  TNameRow = record
    Kind, QName, GenericParams, Signature: string;
  end;

  TSymRow = record
    Found: Boolean;
    Kind, QName, Signature, Heritage, GenericParams, Path: string;
    ParentId: Int64;
    StartLine, EndLine, ImplStart: Integer;
  end;

  /// <summary>One planning run; owns the file and symbol caches.</summary>
  TCastPlanner = class  // dl:ok high-response@2693, god-class@2693 -- one planner class holds one proof and its caches (v163 T6: +library-member reader and its two caches)
  strict private
    FStore     : ISymbolStore;
    FConn      : TFDConnection;
    FLibConns  : TArray<TFDConnection>;
    FOpts      : TRedundantCastOptions;
    FOwn       : TOwnRoots;
    FFiles     : TObjectDictionary<string, TMaskedSource>;
    FStamp     : TDictionary<string, Boolean>;
    FNames     : TDictionary<string, TArray<TNameRow>>;
    FSyms      : TDictionary<Int64, TSymRow>;
    FChains    : TDictionary<string, string>;
    FCastSpans : TDictionary<string, TList<Integer>>;
    FFixes     : TList<TCastSite>;
    FRefused   : TList<TCastSite>;
    FNotIdent  : Integer;
    FNotIdentBy: TDictionary<string, TConversionClass>;
    FLibMemberTypes: TDictionary<string, string>;
    FDecided   : TDictionary<string, Boolean>;
    FUnread    : TUnreadText;
    FSubProbe  : Integer; { v164: 0 not probed, 1 the index has ref_subscript_types, 2 it has not }
    function HasSubscriptTypes: Boolean;
    function FileOf(const pPath: string): TMaskedSource;
    function LibMemberType(const pQName: string): string;
    function LibraryMemberOperand(pFileId: Int64; pLine, pCol: Integer; const pName: string; out pTypeText, pVia: string): Boolean;
    function OperandEndCol(const pPath: string; pLine, pCol: Integer; const pName: string): Integer;
    procedure ReadLibraryMemberCalls;
    function StampOk(const pPath: string): Boolean;
    function NamesOf(const pName: string): TArray<TNameRow>;
    function SymOf(pId: Int64): TSymRow;
    function InScope(const pPath: string; pLine: Integer): Boolean;
    function HasOverloads(const pSym: TSymRow; const pName: string): Boolean;
    function HeritageOf(const pName: string; out pFound: Boolean): string;
    function ChainHolds(const pFrom, pAncestor: string; out pWhole: Boolean): Boolean;
    function ClassOfConversion(const pTarget: TSymRow; const pOperandName: string): string;
    procedure CountConversion(const pSite: TCastSite; const pTarget: TSymRow; const pOperandName: string);
    function UnresolvedAncestorOf(pEnclosing: Int64): string;
    function RoutineStartLine(pEnclosing: Int64): Integer;
    function CastColsOf(pFileId: Int64; pLine: Integer): TList<Integer>;
    function DeclIsConditional(const pSym: TSymRow): Boolean;
    function UnreadDoubt(pFileId: Int64; const pPath: string; pLine: Integer; pEnclosing: Int64; const pType, pOperand: string): string;
    function IdentityByName(const pName: string; out pRefusal: string): Boolean;
    procedure Decide(pFileId: Int64; const pPath: string; pLine, pCol: Integer; const pName: string;
      pTypeId, pEnclosing: Int64);
    procedure ReadCastRows;
    procedure ReadUntypedCalls;
    procedure ReadAllRows;
    procedure StandDownProbe(pDb: TSQLiteDatabase; var pCancel: Boolean);
    procedure Refuse(const pSite: TCastSite; const pKind, pReason: string);
  public
    constructor Create(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>; const pOpts: TRedundantCastOptions);
    destructor Destroy; override;
    function Run: TCastPlan;
  end;

{ ---- the masked text ------------------------------------------------------------------------------- }

constructor TMaskedSource.Create(const pPath: string);
begin
  inherited Create;
  Path:= pPath;
  var LBytes: TBytes;
  TryReadSourceBytes(pPath, LBytes); { 2.6 LOCKENABLE26: unreadable in a lint run = empty, already reported }
  Text:= DecodeSource(LBytes, Enc, pPath);
  Scan;
end;

constructor TMaskedSource.CreateFromText(const pText: string);
begin
  inherited Create;
  Text:= pText;
  Scan;
end;

// Blanks comments with spaces and string literals with CMaskString, keeping every offset, and notes per line where
// the directives and the conditional regions are.
procedure TMaskedSource.Scan;
var
  Depth, I, LineNo: Integer;

  procedure NewLine(pAt: Integer);
  begin
    Inc(LineNo);
    SetLength(Starts, LineNo + 1);
    SetLength(CondAt, LineNo + 1);
    SetLength(DirAt, LineNo + 1);
    Starts[LineNo]:= pAt;
    CondAt[LineNo]:= Depth > 0;
  end;

  procedure Directive(pFrom, pTo: Integer);
  begin
    DirAt[LineNo]:= True;
    // a directive comment with no word (an empty or sign-only one) does not match, and Groups[1] of a failed match raises
    var WordMatch: TMatch:= TRegEx.Match(Copy(Text, pFrom, pTo - pFrom), NamePattern('^\s*\$\s*(\w+)'));
    var DirWord: string:= if WordMatch.Success then UpperCase(WordMatch.Groups[1].Value) else '';
    if MatchStr(DirWord, ['IF', 'IFDEF', 'IFNDEF', 'IFOPT']) then
    begin
      Inc(Depth);
      CondAt[LineNo]:= True;
    end
    else if MatchStr(DirWord, ['ENDIF', 'IFEND']) then
    begin
      CondAt[LineNo]:= True;
      if Depth > 0 then Dec(Depth);
    end
    else if MatchStr(DirWord, ['ELSE', 'ELSEIF']) then CondAt[LineNo]:= True;
  end;

  procedure Blank(pFrom, pTo: Integer; pWith: Char);
  begin
    for var K:= pFrom to pTo do
      if not CharInSet(Masked[K], [#13, #10]) then Masked[K]:= pWith;
  end;

  // pFrom is the comment's first character; returns the offset of its last.
  function SkipComment(pFrom, pOpenLen: Integer; const pClose: string): Integer;
  begin
    var Stop:= PosEx(pClose, Text, pFrom + pOpenLen);
    Result:= if Stop = 0 then Length(Text) else Stop + Length(pClose) - 1;
    if (pFrom + pOpenLen <= Length(Text)) and (Text[pFrom + pOpenLen] = '$') then
      Directive(pFrom + pOpenLen, if Stop = 0 then Result else Stop);
    Blank(pFrom, Result, ' ');
    for var K:= pFrom to Result do
      if Text[K] = #10 then NewLine(K + 1);
  end;

  // The last quote of a literal of several lines (three or more quotes, an odd number, at the end of a line) that starts at pFrom; 0 = none starts here.
  function LongLiteralEnd(pFrom: Integer): Integer;
  begin
    var Quotes:= 0;
    while (pFrom + Quotes <= Length(Text)) and (Text[pFrom + Quotes] = '''') do Inc(Quotes);
    if (Quotes < CLongQuotes) or not Odd(Quotes) or (pFrom + Quotes > Length(Text)) or not CharInSet(Text[pFrom + Quotes], [#13, #10]) then Exit(0);
    var Fence:= StringOfChar('''', Quotes);
    Result:= pFrom + Quotes;
    repeat
      Result:= PosEx(#10, Text, Result);
      if Result = 0 then Exit;
      Inc(Result);
      while (Result <= Length(Text)) and CharInSet(Text[Result], [' ', #9]) do Inc(Result);
    until Copy(Text, Result, Quotes) = Fence;
    Inc(Result, Quotes - 1);
  end;

begin
  Masked:= Text;
  UniqueString(Masked);
  Depth := 0;
  LineNo:= 0;
  NewLine(1);
  I:= 1;
  while I <= Length(Text) do
  begin
    var C:= Text[I];
    if C = #10 then NewLine(I + 1)
    else if C = '{' then I:= SkipComment(I, 1, '}')
    else if (C = '(') and (I < Length(Text)) and (Text[I + 1] = '*') then I:= SkipComment(I, 2, '*)')
    else if (C = '/') and (I < Length(Text)) and (Text[I + 1] = '/') then
    begin
      var Stop:= I;
      while (Stop < Length(Text)) and not CharInSet(Text[Stop + 1], [#13, #10]) do Inc(Stop);
      Blank(I, Stop, ' ');
      I:= Stop;
    end
    else if (C = '''') and (LongLiteralEnd(I) > 0) then
    begin
      var Stop:= LongLiteralEnd(I);
      Blank(I, Stop, CMaskString);
      for var K:= I to Stop do
        if Text[K] = #10 then NewLine(K + 1);
      I:= Stop;
    end
    else if C = '''' then
    begin
      var Stop:= I;
      while (Stop < Length(Text)) and not CharInSet(Text[Stop + 1], ['''', #13, #10]) do Inc(Stop);
      if (Stop < Length(Text)) and (Text[Stop + 1] = '''') then Inc(Stop);
      Blank(I, Stop, CMaskString);
      I:= Stop;
    end;
    Inc(I);
  end;
end;

function TMaskedSource.OffsetOf(pLine, pCol: Integer): Integer;
begin
  if (pLine < 1) or (pLine > High(Starts)) then Exit(0);
  Result:= Starts[pLine] + pCol - 1;
end;

function TMaskedSource.LineOf(pOffset: Integer): Integer;
begin
  var Lo:= 1;
  var Hi:= High(Starts);
  while Lo < Hi do
  begin
    var Mid:= (Lo + Hi + 1) div 2;
    if Starts[Mid] <= pOffset then Lo:= Mid else Hi:= Mid - 1;
  end;
  Result:= Lo;
end;

function TMaskedSource.LineEnd(pLine: Integer): Integer;
begin
  Result:= if pLine < High(Starts) then Starts[pLine + 1] else Length(Text) + 1;
  while (Result > Starts[pLine]) and CharInSet(Text[Result - 1], [#13, #10]) do Dec(Result);
end;

{ ---- the operand's shape ------------------------------------------------------------------------- }

function IsIdentStart(pC: Char): Boolean;
begin
  Result:= IsNameStart(pC);
end;

function IsIdentPart(pC: Char): Boolean;
begin
  Result:= IsNameChar(pC);
end;

// The offset of the closing delimiter pClose matching the pOpenCh at pOpen, within [pOpen, pEnd); 0 when the line ends first.
function MatchingDelim(const pMasked: string; pOpen, pEnd: Integer; pOpenCh, pCloseCh: Char): Integer;
begin
  var Depth:= 0;
  for var I:= pOpen to pEnd - 1 do
    if pMasked[I] = pOpenCh then Inc(Depth)
    else if pMasked[I] = pCloseCh then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(I);
    end;
  Result:= 0;
end;

// The offset of the parenthesis closing the one at pOpen, within [pOpen, pEnd); 0 when the line ends first.
function MatchingParen(const pMasked: string; pOpen, pEnd: Integer): Integer;
begin
  Result:= MatchingDelim(pMasked, pOpen, pEnd, '(', ')');
end;

// Reads `a.b(args).c` from pFrom up to pClose (exclusive). True when the operand is exactly such a chain; pLast is the
// offset of its last identifier, pLen that identifier's length. pWhy names what stopped it otherwise.
// v164 CLI-TAILS: a chain may END in ONE subscript on a name that is not a call (`FArr[0]`, `a.B[i]`): pIndexed is then True and
// pLast / pLen name the indexed identifier -- the row that types the operand is its ref_subscript_types row (the element type).
function ChainEnd(const pMasked: string; pFrom, pClose: Integer; out pLast, pLen: Integer; out pIndexed: Boolean; out pWhy: string): Boolean;  // dl:ok too-many-exit-points@a84c -- REVIEWED 2026-12-02 v164 CLI-TAILS: guard clauses, each declining one operand shape and naming it in pWhy; the subscript arm adds the same kind
var
  I: Integer;
begin
  Result:= False;
  pLast := 0;
  pLen  := 0;
  pIndexed:= False;
  pWhy  := 'the operand is not an identifier chain';
  I:= pFrom;
  while True do
  begin
    while (I < pClose) and (pMasked[I] = ' ') do Inc(I);
    if (I >= pClose) or not IsIdentStart(pMasked[I]) then
    begin
      if (I < pClose) and (pMasked[I] = CMaskString) then pWhy:= 'the operand is a literal';
      Exit;
    end;
    pLast:= I;
    while (I < pClose) and IsIdentPart(pMasked[I]) do Inc(I);
    pLen:= I - pLast;
    if MatchText(Copy(pMasked, pLast, pLen), ['nil', 'not', 'inherited', 'True', 'False']) then
    begin
      pWhy:= 'the operand is the keyword or constant ' + Copy(pMasked, pLast, pLen);
      Exit;
    end;
    while (I < pClose) and (pMasked[I] = ' ') do Inc(I);
    var IsCall:= False;
    if (I < pClose) and (pMasked[I] = '(') then
    begin
      var Close:= MatchingParen(pMasked, I, pClose);
      if Close = 0 then Exit;
      I:= Close + 1;
      IsCall:= True;
      while (I < pClose) and (pMasked[I] = ' ') do Inc(I);
    end;
    if I >= pClose then Exit(True);
    if (pMasked[I] = '[') and not IsCall then
    begin
      var CloseBr:= MatchingDelim(pMasked, I, pClose, '[', ']');
      if CloseBr = 0 then Exit;
      I:= CloseBr + 1;
      while (I < pClose) and (pMasked[I] = ' ') do Inc(I);
      if I >= pClose then
      begin
        pIndexed:= True;
        Exit(True);
      end;
      pWhy:= 'the operand is indexed more than once, or continues after its subscript';
      Exit;
    end;
    if pMasked[I] = '.' then
    begin
      Inc(I);
      Continue;
    end;
    case pMasked[I] of
      '[': pWhy:= 'the operand is indexed: its ref types the array or list, not the element';
      '^': pWhy:= 'the operand is dereferenced: its ref types the pointer, not the target';
    else pWhy:= 'the operand is an expression, not an identifier chain';
    end;
    Exit;
  end;
end;

{ ---- the planner ------------------------------------------------------------------------------------ }

function LastCodeChar(const pMasked: string; pAt: Integer; out pOffset: Integer): Char;
begin
  pOffset:= pAt - 1;
  while (pOffset >= 1) and CharInSet(pMasked[pOffset], [' ', #9, #13, #10]) do Dec(pOffset);
  Result:= if pOffset >= 1 then pMasked[pOffset] else #0;
end;

constructor TCastPlanner.Create(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>; const pOpts: TRedundantCastOptions);
begin
  inherited Create;
  FStore:= pStore;
  FOpts := pOpts;
  if pStore is not TSQLiteSymbolStore then raise ENoRefTypes.Create('the index is not a SQLite index');
  FConn:= (pStore as TSQLiteSymbolStore).GetConnection;
  for var L in pLibraries do
    if L is TSQLiteSymbolStore then FLibConns:= FLibConns + [(L as TSQLiteSymbolStore).GetConnection];
  if pOpts.Project <> '' then FOwn:= TOwnRoots.Load(ExtractFilePath(ExpandFileName(pOpts.Project)));
  FFiles    := TObjectDictionary<string, TMaskedSource>.Create([doOwnsValues]);
  FStamp    := TDictionary<string, Boolean>.Create;
  FNames    := TDictionary<string, TArray<TNameRow>>.Create;
  FSyms     := TDictionary<Int64, TSymRow>.Create;
  FChains   := TDictionary<string, string>.Create;
  FCastSpans:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  FFixes    := TList<TCastSite>.Create;
  FRefused  := TList<TCastSite>.Create;
  FNotIdentBy:= TDictionary<string, TConversionClass>.Create;
  FLibMemberTypes:= TDictionary<string, string>.Create;
  FDecided  := TDictionary<string, Boolean>.Create;
  FUnread   := TUnreadText.Create(FConn);
end;

destructor TCastPlanner.Destroy;
begin
  FUnread.Free;
  FDecided.Free;
  FLibMemberTypes.Free;
  FNotIdentBy.Free;
  FRefused.Free;
  FFixes.Free;
  FCastSpans.Free;
  FChains.Free;
  FSyms.Free;
  FNames.Free;
  FStamp.Free;
  FFiles.Free;
  inherited Destroy;
end;

function TCastPlanner.FileOf(const pPath: string): TMaskedSource;
begin
  var Key:= LowerCase(pPath);
  if not FFiles.TryGetValue(Key, Result) then
  begin
    Result:= TMaskedSource.Create(pPath);
    FFiles.Add(Key, Result);
  end;
end;

function IsFileCurrent(const pStore: ISymbolStore; const pPath: string): Boolean;
begin
  var LBytes: TBytes;
  if not TryReadSourceBytes(pPath, LBytes) then Exit(False); { 2.6 LOCKENABLE26: unreadable in a lint run = not current, nothing is planned from it }
  Result:= pStore.FileIsUpToDate(pPath, FileMTimeUnix(pPath), TSourcePage.Stamp(LBytes));
end;

function TCastPlanner.StampOk(const pPath: string): Boolean;
begin
  var Key:= LowerCase(pPath);
  if FStamp.TryGetValue(Key, Result) then Exit;
  Result:= TFile.Exists(pPath) and IsFileCurrent(FStore, pPath);
  FStamp.Add(Key, Result);
end;

// Every symbol of that name, of any kind, in the project and the libraries.
function TCastPlanner.NamesOf(const pName: string): TArray<TNameRow>;
var
  Rows: TList<TNameRow>;

  procedure ReadFrom(pConn: TFDConnection);
  begin
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= pConn;
      Q.SQL.Text:= 'SELECT kind, qualified_name, generic_params, signature FROM symbols WHERE name = :n COLLATE NOCASE';
      Q.ParamByName('n').AsWideString:= pName;
      Q.Open;
      while not Q.Eof do
      begin
        var R: TNameRow;
        R.Kind         := Q.FieldByName('kind').AsString;  // dl:ok field-by-name-in-loop@bdc2 -- a few thousand rows at most; column names beat positions (magic-literal) here
        R.QName        := Q.FieldByName('qualified_name').AsString;
        R.GenericParams:= Q.FieldByName('generic_params').AsString;
        R.Signature    := Q.FieldByName('signature').AsString;
        Rows.Add(R);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;

begin
  var Key:= LowerCase(pName);
  if FNames.TryGetValue(Key, Result) then Exit;
  Rows:= TList<TNameRow>.Create;
  try
    ReadFrom(FConn);
    for var C in FLibConns do ReadFrom(C);
    Result:= Rows.ToArray;
  finally
    Rows.Free;
  end;
  FNames.Add(Key, Result);
end;

function TCastPlanner.SymOf(pId: Int64): TSymRow;
begin
  if FSyms.TryGetValue(pId, Result) then Exit;
  Result:= Default(TSymRow);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT s.kind, s.qualified_name, s.signature, s.heritage, s.generic_params, s.parent_id, s.start_line, ' +
                 's.end_line, s.impl_start_line, f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.id = :i';
    Q.ParamByName('i').AsLargeInt:= pId;
    Q.Open;
    if not Q.Eof then
    begin
      Result.Found        := True;
      Result.Kind         := Q.FieldByName('kind').AsString;
      Result.QName        := Q.FieldByName('qualified_name').AsString;
      Result.Signature    := Q.FieldByName('signature').AsString;
      Result.Heritage     := Q.FieldByName('heritage').AsString;
      Result.GenericParams:= Q.FieldByName('generic_params').AsString;
      Result.ParentId     := Q.FieldByName('parent_id').AsLargeInt;
      Result.StartLine    := Q.FieldByName('start_line').AsInteger;
      Result.EndLine      := Q.FieldByName('end_line').AsInteger;
      Result.ImplStart    := Q.FieldByName('impl_start_line').AsInteger;
      Result.Path         := Q.FieldByName('path').AsString;
    end;
  finally
    Q.Free;
  end;
  FSyms.Add(pId, Result);
end;

{ pPath is pPlace itself, or lies in the folder pPlace. }
function IsAtOrBelow(const pPath, pPlace: string): Boolean;
begin
  var Place: string:= ExpandFileName(pPlace);
  var Full : string:= ExpandFileName(pPath);
  Result:= SameText(Full, Place) or StartsText(IncludeTrailingPathDelimiter(Place), Full);
end;

function TCastPlanner.InScope(const pPath: string; pLine: Integer): Boolean;
begin
  Result:= (FOpts.Target = '') or IsAtOrBelow(pPath, FOpts.Target);
  Result:= Result and ((FOpts.Line = 0) or (FOpts.Line = pLine));
end;

// True when the operand names one of several routines of that name in one scope: the index picks an overload by
// heuristics, and a wrong pick is a wrong type.
function TCastPlanner.HasOverloads(const pSym: TSymRow; const pName: string): Boolean;
begin
  if not MatchText(pSym.Kind, ['function', 'method', 'procedure']) then Exit(False);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    if pSym.ParentId > 0 then
    begin
      Q.SQL.Text:= 'SELECT COUNT(*) FROM symbols WHERE parent_id = :p AND name = :n COLLATE NOCASE';
      Q.ParamByName('p').AsLargeInt:= pSym.ParentId;
    end
    else Q.SQL.Text:= 'SELECT COUNT(*) FROM symbols WHERE parent_id IS NULL AND name = :n COLLATE NOCASE';
    Q.ParamByName('n').AsWideString:= pName;
    Q.Open;
    Result:= Q.Fields[0].AsInteger > 1;
  finally
    Q.Free;
  end;
end;

// The heritage text of the class of that name, project first, then the libraries; pFound False when no index holds it.
function TCastPlanner.HeritageOf(const pName: string; out pFound: Boolean): string;

  function ReadFrom(pConn: TFDConnection; out pHit: Boolean): string;
  begin
    Result:= '';
    pHit:= False;
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= pConn;
      Q.SQL.Text:= 'SELECT heritage FROM symbols WHERE name = :n COLLATE NOCASE AND kind = ''class'' ORDER BY (heritage IS NULL) LIMIT 1';
      Q.ParamByName('n').AsWideString:= pName;
      Q.Open;
      pHit:= not Q.Eof;
      if pHit then Result:= Q.FieldByName('heritage').AsString;
    finally
      Q.Free;
    end;
  end;

begin
  Result:= ReadFrom(FConn, pFound);
  if pFound then Exit;
  for var C in FLibConns do
  begin
    Result:= ReadFrom(C, pFound);
    if pFound then Exit;
  end;
end;

// The class part of a heritage list: its first entry, without the generic arguments and the unit qualifier.
function ParentOf(const pHeritage: string): string;
begin
  Result:= Trim(pHeritage);
  if Result.Contains(',') then Result:= Trim(Copy(Result, 1, Pos(',', Result) - 1));
  if Result.Contains('<') then Result:= Copy(Result, 1, Pos('<', Result) - 1);
  Result:= Trim(Result);
  while Result.Contains('.') do Result:= Copy(Result, Pos('.', Result) + 1, MaxInt);
end;

// True when pAncestor is pFrom or above it. pWhole: the climb reached TObject, so a False is a proof, not a gap.
function TCastPlanner.ChainHolds(const pFrom, pAncestor: string; out pWhole: Boolean): Boolean;
begin
  pWhole:= False;
  var Name:= pFrom;
  var Depth:= 0;
  while (Name <> '') and (Depth < CMaxChain) do
  begin
    if SameText(Name, pAncestor) then Exit(True);
    if SameText(Name, CRootClass) then
    begin
      pWhole:= True;
      Exit(False);
    end;
    var Found: Boolean;
    var Up:= HeritageOf(Name, Found);
    if not Found then Exit(False);
    Name:= ParentOf(Up);
    if Name = '' then Name:= CRootClass;
    Inc(Depth);
  end;
  Result:= False;
end;

// Why a target and an operand type of another name are a real conversion. Reads the indexes; decides nothing.
function TCastPlanner.ClassOfConversion(const pTarget: TSymRow; const pOperandName: string): string;
begin
  var TargetLeaf:= pTarget.QName.Substring(pTarget.QName.LastIndexOf('.') + 1);
  if SameText(TargetLeaf, pOperandName) then Exit('same-name');
  if SameText(pTarget.Kind, 'enum') then Exit('enum-target');
  if not SameText(pTarget.Kind, 'class') then Exit('other-target');
  var UpWhole, DownWhole: Boolean;
  if ChainHolds(TargetLeaf, pOperandName, DownWhole) then Exit('downcast');
  if ChainHolds(pOperandName, TargetLeaf, UpWhole) then Exit('upcast');
  Result:= if DownWhole and UpWhole then 'unrelated' else 'chain-unknown';
end;

procedure TCastPlanner.CountConversion(const pSite: TCastSite; const pTarget: TSymRow; const pOperandName: string);
begin
  Inc(FNotIdent);
  var Name:= ClassOfConversion(pTarget, pOperandName);
  var Item: TConversionClass;
  if not FNotIdentBy.TryGetValue(Name, Item) then
  begin
    Item:= Default(TConversionClass);
    Item.Name:= Name;
    Item.Example:= Format('%s:%d %s of %s', [pSite.FilePath, pSite.Line, pSite.CastText, pOperandName]);
  end;
  Inc(Item.Count);
  FNotIdentBy.AddOrSetValue(Name, Item);
end;

// The first ancestor of the class enclosing pEnclosing no index holds; '' when the chain is whole or there is no class.
function TCastPlanner.UnresolvedAncestorOf(pEnclosing: Int64): string;
begin
  Result:= '';
  var Sym:= SymOf(pEnclosing);
  var Guard:= 0;
  while Sym.Found and (Sym.Kind <> 'class') and (Sym.Kind <> 'record') and (Sym.ParentId > 0) and (Guard < CMaxChain) do
  begin
    Sym:= SymOf(Sym.ParentId);
    Inc(Guard);
  end;
  if not Sym.Found or (Sym.Kind <> 'class') then Exit;
  if FChains.TryGetValue(Sym.QName, Result) then Exit;
  var Name:= ParentOf(Sym.Heritage);
  var Depth:= 0;
  while (Name <> '') and not SameText(Name, 'TObject') do
  begin
    if Depth >= CMaxChain then
    begin
      Result:= Name;
      Break;
    end;
    var Found: Boolean;
    var Up:= HeritageOf(Name, Found);
    if not Found then
    begin
      Result:= Name;
      Break;
    end;
    Name:= ParentOf(Up);
    Inc(Depth);
  end;
  FChains.Add(Sym.QName, Result);
end;

// Where the routine holding the site starts, climbing out of nested routines: an outer `with` reaches an anonymous
// method. 1 when the index names no routine (a program block).
function TCastPlanner.RoutineStartLine(pEnclosing: Int64): Integer;
begin
  Result:= 1;
  if pEnclosing <= 0 then Exit;
  var Sym:= SymOf(pEnclosing);
  var Guard:= 0;
  while Sym.Found and (Sym.ParentId > 0) and (Guard < CMaxChain) do
  begin
    var Up:= SymOf(Sym.ParentId);
    if not MatchText(Up.Kind, ['function', 'procedure', 'method', 'constructor', 'destructor']) then Break;
    Sym:= Up;
    Inc(Guard);
  end;
  if Sym.Found then Result:= if Sym.ImplStart > 0 then Sym.ImplStart else Sym.StartLine;
end;

function TCastPlanner.CastColsOf(pFileId: Int64; pLine: Integer): TList<Integer>;
begin
  var Key:= IntToStr(pFileId) + ':' + IntToStr(pLine);
  if not FCastSpans.TryGetValue(Key, Result) then
  begin
    Result:= TList<Integer>.Create;
    FCastSpans.Add(Key, Result);
  end;
end;

// v164 CLI-TAILS: an index older than 1.63 has no ref_subscript_types table; probed once.
function TCastPlanner.HasSubscriptTypes: Boolean;
begin
  if FSubProbe = 0 then
  begin
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= FConn;
      Q.SQL.Text:= 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''ref_subscript_types''';
      Q.Open;
      FSubProbe:= if Q.Eof then 2 else 1;
    finally
      Q.Free;
    end;
  end;
  Result:= FSubProbe = 1;
end;

function TCastPlanner.DeclIsConditional(const pSym: TSymRow): Boolean;
begin
  Result:= False;
  if not pSym.Found or (pSym.Path = '') or not TFile.Exists(pSym.Path) then Exit;
  var F:= FileOf(pSym.Path);
  Result:= InRange(pSym.StartLine, 1, High(F.CondAt)) and F.CondAt[pSym.StartLine];
  { 2.16: the conditional can stand around the directive that takes in the file of the declaration }
  if not Result and SameText(ExtractFileExt(pSym.Path), INCLUDE_EXT) then Result:= FUnread.BranchThatTakes(pSym.Path) <> '';
end;

{ 2.16: a declaration in text that the index did not read and that would hide the type or the first name of the operand: in the unit in front of
  the cast for the type, in the routine and in its class for the operand. '' when there is none. }
function TCastPlanner.UnreadDoubt(pFileId: Int64; const pPath: string; pLine: Integer; pEnclosing: Int64; const pType, pOperand: string): string;
begin
  Result:= FUnread.InRange(FConn, pFileId, pPath, 1, pLine, pType, umDeclared);
  var First: TMatch:= TRegEx.Match(pOperand, NamePattern('^\s*(\w+)'));
  if (Result <> '') or not First.Success then Exit;
  Result:= FUnread.InRange(FConn, pFileId, pPath, RoutineStartLine(pEnclosing), pLine, First.Groups[1].Value, umDeclared);
  if Result <> '' then Exit;
  var Owner: Int64:= pEnclosing;
  for var Step: Integer:= 0 to CMaxChain do
  begin
    var Sym: TSymRow:= SymOf(Owner);
    if not Sym.Found then Exit;
    if MatchText(Sym.Kind, ['class', 'record']) then
      Exit(FUnread.InRange(FConn, FStore.FindFileIdByPath(Sym.Path), Sym.Path, Sym.StartLine, Sym.EndLine, First.Groups[1].Value, umDeclared));
    Owner:= Sym.ParentId;
  end;
end;

procedure TCastPlanner.Refuse(const pSite: TCastSite; const pKind, pReason: string);
begin
  var S:= pSite;
  S.Kind       := pKind;
  S.Reason     := pReason;
  S.OperandText:= '';
  FRefused.Add(S);
end;

// True when a cast to pName the project does not declare is still an identity by name alone (the caller matched the
// operand's type text to pName): the scalar `string`; a class, record, interface, enum or non-procedural alias that
// the indexes declare under exactly ONE distinct qualified name (the library keeps a forward stub beside the body:
// same qualified name, one type), not generic; or (v162 CASTLIB) an intrinsic type name (Integer, PChar, ...) that no
// index declares as a type or a routine -- proved only when a library index is loaded, since only it rules out a
// library shadow. Rows of a member or value kind (field, param, enum value, const, ...) are skipped: in code that
// compiles they do not shadow a type name in a cast; --apply's compile gate checks the rest.
// pRefusal: 'procedural-type' when that one type is a procedural (or unread) alias, else ''.
function TCastPlanner.IdentityByName(const pName: string; out pRefusal: string): Boolean;
const
  CTypeKinds : array[0..4] of string = ('class', 'record', 'interface', 'enum', 'type');
  CValueKinds: array[0..8] of string = ('enum_value', 'field', 'property', 'param', 'local_var', 'const', 'unit',
    'program', 'library');
  CIntrinsics: array[0..39] of string = ('Integer', 'Cardinal', 'ShortInt', 'SmallInt', 'LongInt', 'Int64', 'Byte',
    'Word', 'LongWord', 'UInt64', 'Int8', 'Int16', 'Int32', 'UInt8', 'UInt16', 'UInt32', 'NativeInt', 'NativeUInt',
    'Boolean', 'ByteBool', 'WordBool', 'LongBool', 'Char', 'AnsiChar', 'WideChar', 'Single', 'Double', 'Extended',
    'Real', 'Currency', 'Comp', 'Pointer', 'PChar', 'PAnsiChar', 'PWideChar', 'AnsiString', 'WideString',
    'UnicodeString', 'RawByteString', 'ShortString');
begin
  pRefusal:= '';
  if SameText(pName, 'string') then Exit(True);
  var One:= '';
  var Procedural:= False;
  for var R in NamesOf(pName) do
  begin
    if MatchText(R.Kind, CValueKinds) then Continue;
    if (R.GenericParams <> '') or not MatchText(R.Kind, CTypeKinds) then Exit(False);
    if One = '' then One:= R.QName
    else if not SameText(One, R.QName) then Exit(False);
    if SameText(R.Kind, 'type') and ((R.Signature = '') or
      TRegEx.IsMatch(R.Signature, NamePattern('^\s*(procedure|function|reference)\b'), [roIgnoreCase])) then Procedural:= True;
  end;
  if Procedural then
  begin
    pRefusal:= 'procedural-type';
    Exit(False);
  end;
  Result:= (One <> '') or ((Length(FLibConns) > 0) and MatchText(pName, CIntrinsics));
end;

procedure TCastPlanner.Decide(pFileId: Int64; const pPath: string; pLine, pCol: Integer; const pName: string;  // dl:ok cyclomatic-complexity@2f79, too-many-exit-points@cecf, cognitive-complexity@2629 -- one branch per named refusal, documented on the public function (REVIEWED 2026-12-01 v162 CASTLIB: +1 refusal branch, by-name procedural-type; v163 T6: library-member operand typing + its no-identity exit; REVIEWED 2026-12-02 v164 BATTFIX: CLI-TAILS A[i] operand adds one operand-untyped refusal (no ref_subscript_types); shape and reason unchanged)
  pTypeId, pEnclosing: Int64);
const
  CTypeKinds: array[0..4] of string = ('class', 'record', 'interface', 'enum', 'type');
begin
  if TakeStandDown then raise ECompileGateCancelled.Create('cancelled'); // B25: shutdown / Cancel stops the plan
  { one verdict per site: ReadLibraryMemberCalls skips a site another reader already decided }
  FDecided.AddOrSetValue(Format('%d:%d:%d', [pFileId, pLine, pCol]), True);
  var Site:= Default(TCastSite);
  Site.FilePath:= pPath;
  Site.Line    := pLine;
  Site.Col     := pCol;
  Site.CastText:= pName;
  if not StampOk(pPath) then
  begin
    Refuse(Site, 'stale-file', 'the file changed since it was indexed; re-index');
    Exit;
  end;
  if not MatchText(ExtractFileExt(pPath), ['.pas', '.dpr', '.dpk']) then
  begin
    Refuse(Site, 'include-file', 'an include file compiles in every unit that includes it');
    Exit;
  end;
  if (FOpts.Project <> '') and not FOwn.IsOurs(pPath) then
  begin
    Refuse(Site, 'outside-roots', 'the file lies outside the project''s own roots');
    Exit;
  end;
  var F:= FileOf(pPath);
  var At:= F.OffsetOf(pLine, pCol);
  if (At < 1) or not SameText(Copy(F.Text, At, Length(pName)), pName) then
  begin
    Refuse(Site, 'stale-file', Format('the file does not hold %s at %d:%d; re-index', [pName, pLine, pCol]));
    Exit;
  end;
  var Before: Integer;
  var Prev:= LastCodeChar(F.Masked, At, Before);
  if CharInSet(Prev, ['.', '&']) or SameText(Copy(F.Masked, Before - Length('inherited') + 1, Length('inherited')), 'inherited') then
  begin
    Refuse(Site, 'not-a-plain-cast', 'the type name is qualified, or follows inherited');
    Exit;
  end;
  var Stop:= F.LineEnd(pLine);
  var Open:= At + Length(pName);
  while (Open < Stop) and (F.Masked[Open] = ' ') do Inc(Open);
  if (Open >= Stop) or (F.Masked[Open] <> '(') then
  begin
    Refuse(Site, if Open >= Stop then 'multi-line' else 'not-a-plain-cast', 'no opening parenthesis follows the type name on its line');
    Exit;
  end;
  var Close:= MatchingParen(F.Masked, Open, Stop);
  if Close = 0 then
  begin
    Refuse(Site, 'multi-line', 'the cast does not close on its line');
    Exit;
  end;
  Site.CastText:= Copy(F.Text, At, Close - At + 1);
  Site.EndCol  := Close - F.Starts[pLine] + 2;
  if F.DirAt[pLine] then
  begin
    Refuse(Site, 'ifdef-line', 'a compiler directive on the line: the other branch cannot be seen');
    Exit;
  end;
  for var I:= Open to Close do
    if (F.Masked[I] = ' ') and (F.Text[I] <> ' ') then
    begin
      Refuse(Site, 'comment-in-cast', 'a comment inside the cast would go with it');
      Exit;
    end;
  for var C in CastColsOf(pFileId, pLine) do
    if (C <> pCol) and (F.Starts[pLine] + C - 1 > Open) and (F.Starts[pLine] + C - 1 < Close) then
    begin
      Refuse(Site, 'nested-cast', 'another cast inside it goes first; run again after a re-index');
      Exit;
    end;
  var Last, Len: Integer;
  var Indexed: Boolean;
  var Why: string;
  if not ChainEnd(F.Masked, Open + 1, Close, Last, Len, Indexed, Why) then
  begin
    Refuse(Site, 'operand-shape', Why);
    Exit;
  end;
  { the operand's last name: the row that types it }
  var OperandName:= Copy(F.Text, Last, Len);
  var OperandCol := Last - F.Starts[pLine] + 1;
  var HasRow: Boolean;
  var OperandType: Int64:= 0;
  var OperandQName, OperandVia: string;
  var OperandSym : Int64:= 0;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    { v164: `FArr[0]` -- the row is ref_subscript_types (1.63 F6) on the name the subscript follows, never ref_types (the container) }
    if Indexed and not HasSubscriptTypes then
    begin
      Refuse(Site, 'operand-untyped', Format('the index has no ref_subscript_types (re-index with 1.63 or later): the element type of %s is not known', [OperandName]));
      Exit;
    end;
    Q.SQL.Text:= (if Indexed then 'SELECT r.symbol_id, t.type_symbol_id, t.type_qname, ''subscript'' AS via FROM refs r JOIN ref_subscript_types t ON t.ref_id = r.id '
                  else 'SELECT r.symbol_id, t.type_symbol_id, t.type_qname, t.via FROM refs r JOIN ref_types t ON t.ref_id = r.id ') +
                 'WHERE r.file_id = :f AND r.start_line = :l AND r.start_col = :c AND r.name_text = :n COLLATE NOCASE ORDER BY r.id LIMIT 1';
    Q.ParamByName('f').AsLargeInt  := pFileId;
    Q.ParamByName('l').AsInteger   := pLine;
    Q.ParamByName('c').AsInteger   := OperandCol;
    Q.ParamByName('n').AsWideString:= OperandName;
    Q.Open;
    HasRow:= not Q.Eof;
    if HasRow then
    begin
      OperandSym  := Q.FieldByName('symbol_id').AsLargeInt;
      OperandType := Q.FieldByName('type_symbol_id').AsLargeInt;
      OperandQName:= Q.FieldByName('type_qname').AsString;
      OperandVia  := Q.FieldByName('via').AsString;
    end;
  finally
    Q.Free;
  end;
  { T6 (1.63): a library member (`Memo.Lines`, an inherited `Owner`) has no ref_types row; its declared type is read
    from the library index through the ref's external_target }
  HasRow:= HasRow or (not Indexed and LibraryMemberOperand(pFileId, pLine, OperandCol, OperandName, OperandQName, OperandVia));
  if not HasRow then
  begin
    Refuse(Site, 'operand-untyped', Format('the index has no static type for %s', [OperandName]));
    Exit;
  end;
  { a library member of another type than the target: no identity, so nothing for this fix (as for a project operand) }
  if (OperandVia = CViaLibMember) and (pTypeId <= 0) and
    not SameText(OperandQName.Substring(OperandQName.LastIndexOf('.') + 1), pName) then Exit;
  var ByName:= False;
  var NameRefusal:= '';
  { a target the project does not declare: identity by NAME when the operand's type text IS that name and the name
    is the scalar `string`, a library type the indexes hold exactly once, or an unshadowed intrinsic (IdentityByName) }
  if (OperandType <= 0) and (pTypeId <= 0) and
    SameText(OperandQName.Substring(OperandQName.LastIndexOf('.') + 1), pName) then
    ByName:= IdentityByName(pName, NameRefusal);
  if NameRefusal <> '' then
  begin
    Refuse(Site, NameRefusal, 'a procedural value without its cast may be called instead of read');
    Exit;
  end;
  if (OperandType <= 0) and not ByName then
  begin
    { a name the project does not declare: `Integer(N)` has no cast row at all, so this is its only proof }
    if pTypeId <= 0 then Refuse(Site, 'type-not-indexed', Format('%s is not a type this index holds', [pName]))
    { TCommandID(Hdr.CommandID): the operand's type has another name than a target that is its own type (enum, class,
      record, not an alias): not the identity this fix removes, whatever the bare text means. No write either way;
      a conversion is counted, not refused. A plain alias target stays refused: it could be the operand's very type. }
    else if not SameText(SymOf(pTypeId).Kind, 'type') and
      not SameText(OperandQName.Substring(OperandQName.LastIndexOf('.') + 1), pName) then
      CountConversion(Site, SymOf(pTypeId), OperandQName.Substring(OperandQName.LastIndexOf('.') + 1))
    else Refuse(Site, 'operand-type-unresolved', Format('the type of %s is the bare text %s', [OperandName, OperandQName]));
    Exit;
  end;
  if (pTypeId <= 0) and not ByName then
  begin
    if not SameText(OperandQName.Substring(OperandQName.LastIndexOf('.') + 1), pName) then Exit;
    Refuse(Site, 'type-not-indexed', Format('%s is not a type this index holds', [pName]));
    Exit;
  end;
  var TypeSym:= if ByName then Default(TSymRow) else SymOf(pTypeId);
  if not ByName and (OperandType <> pTypeId) then
  begin
    var OperandTypeSym:= SymOf(OperandType);
    if SameText(TypeSym.Kind, 'type') or SameText(OperandTypeSym.Kind, 'type') then
      Refuse(Site, 'alias-not-identical', Format('%s and %s are different symbols; an alias declared with `type` is a distinct type', [TypeSym.QName, OperandTypeSym.QName]))
    else CountConversion(Site, TypeSym, OperandTypeSym.QName.Substring(OperandTypeSym.QName.LastIndexOf('.') + 1));
    Exit;
  end;
  var Rows: TArray<TNameRow>;
  if not ByName then Rows:= NamesOf(pName);
  for var R in Rows do
    if R.GenericParams <> '' then
    begin
      Refuse(Site, 'generic-type', Format('%s has a generic form; the symbol id does not carry the type arguments', [pName]));
      Exit;
    end;
  if not ByName and TypeSym.QName.Contains('<') then
  begin
    Refuse(Site, 'generic-type', Format('%s has a generic form; the symbol id does not carry the type arguments', [pName]));
    Exit;
  end;
  for var R in Rows do
    if not MatchText(R.Kind, CTypeKinds) or not SameText(R.QName, TypeSym.QName) then
    begin
      Refuse(Site, 'ambiguous-type-name', Format('%s also names %s (%s): the call cannot be proved a cast', [pName, R.QName, R.Kind]));
      Exit;
    end;
  if not ByName and SameText(TypeSym.Kind, 'type') and ((TypeSym.Signature = '') or
    TRegEx.IsMatch(TypeSym.Signature, NamePattern('^\s*(procedure|function|reference)\b'), [roIgnoreCase])) then
  begin
    Refuse(Site, 'procedural-type', 'a procedural value without its cast may be called instead of read');
    Exit;
  end;
  var OpSym:= if OperandSym > 0 then SymOf(OperandSym) else Default(TSymRow);
  if HasOverloads(OpSym, OperandName) then
  begin
    Refuse(Site, 'overloaded-operand', Format('%s is overloaded: the index picks an overload by heuristics', [OperandName]));
    Exit;
  end;
  if (not ByName and DeclIsConditional(TypeSym)) or DeclIsConditional(OpSym) then
  begin
    Refuse(Site, 'conditional-decl', 'the type or the operand is declared under a conditional: another configuration may differ');
    Exit;
  end;
  var From:= F.OffsetOf(RoutineStartLine(pEnclosing), 1);
  if TRegEx.IsMatch(Copy(F.Masked, From, At - From), NamePattern('\bwith\b'), [roIgnoreCase]) then
  begin
    Refuse(Site, 'with-body', 'a with precedes it in the routine: its names may bind to the with subject');
    Exit;
  end;
  var Missing:= UnresolvedAncestorOf(pEnclosing);
  if Missing <> '' then
  begin
    Refuse(Site, 'unresolved-ancestor', Format('the enclosing class descends from %s, which no index holds: a member there could hide these names', [Missing]));
    Exit;
  end;
  Site.OperandText:= Trim(Copy(F.Text, Open + 1, Close - Open - 1));
  var Doubt: string:= UnreadDoubt(pFileId, pPath, pLine, pEnclosing, pName, Site.OperandText);
  if Doubt <> '' then
  begin
    Refuse(Site, 'unread-code', Doubt + '; it could hide the declaration the cast was compared with');
    Exit;
  end;
  FFixes.Add(Site);
end;

procedure TCastPlanner.ReadCastRows;
type
  TCastRow = record
    FileId, TypeId, Enclosing: Int64;
    Path, Name: string;
    Line, Col: Integer;
  end;
var
  Rows: TList<TCastRow>;
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.FetchOptions.Unidirectional:= True;
    Q.SQL.Text:= 'SELECT r.file_id, f.path, r.start_line, r.start_col, r.name_text, t.type_symbol_id, r.enclosing_symbol_id ' +
                 'FROM refs r JOIN ref_types t ON t.ref_id = r.id JOIN files f ON f.id = r.file_id ' +
                 'WHERE t.via = ''cast'' ORDER BY f.path, r.start_line, r.start_col';
    Q.Open;
    Rows:= TList<TCastRow>.Create;
    try
      while not Q.Eof do
      begin
        var R: TCastRow;
        R.FileId   := Q.FieldByName('file_id').AsLargeInt;  // dl:ok field-by-name-in-loop@48e6 -- a few thousand rows at most; column names beat positions (magic-literal) here
        R.Path     := Q.FieldByName('path').AsString;
        R.Line     := Q.FieldByName('start_line').AsInteger;
        R.Col      := Q.FieldByName('start_col').AsInteger;
        R.Name     := Q.FieldByName('name_text').AsString;
        R.TypeId   := Q.FieldByName('type_symbol_id').AsLargeInt;
        R.Enclosing:= Q.FieldByName('enclosing_symbol_id').AsLargeInt;
        Rows.Add(R);
        Q.Next;
      end;
      Q.Close;
      for var R in Rows do CastColsOf(R.FileId, R.Line).Add(R.Col);
      for var R in Rows do
        if InScope(R.Path, R.Line) then Decide(R.FileId, R.Path, R.Line, R.Col, R.Name, R.TypeId, R.Enclosing);
    finally
      Rows.Free;
    end;
  finally
    Q.Free;
  end;
end;

// `Integer(N)`: a call with no cast row whose single-name operand is typed by the very name: the identity the F1 rows
// cannot prove, since the project does not declare that type. Decided here so it is a named refusal, not silence.
procedure TCastPlanner.ReadUntypedCalls;
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT c.file_id, f.path, c.start_line, c.start_col, c.name_text, c.enclosing_symbol_id ' +
                 'FROM refs c JOIN files f ON f.id = c.file_id ' +
                 'JOIN refs o ON o.file_id = c.file_id AND o.start_line = c.start_line AND o.start_col = c.end_col + 1 ' +
                 'JOIN ref_types ot ON ot.ref_id = o.id ' +
                 'LEFT JOIN ref_types ct ON ct.ref_id = c.id ' +
                 'WHERE c.kind = ''call'' AND c.symbol_id IS NULL AND ct.ref_id IS NULL AND (c.receiver_text IS NULL OR c.receiver_text = '''') ' +
                 'AND ot.type_qname = c.name_text COLLATE NOCASE ORDER BY f.path, c.start_line, c.start_col';
    Q.Open;
    while not Q.Eof do
    begin
      if InScope(Q.FieldByName('path').AsString, Q.FieldByName('start_line').AsInteger) then  // dl:ok field-by-name-in-loop@656f -- a few thousand rows at most; column names beat positions (magic-literal) here
        Decide(Q.FieldByName('file_id').AsLargeInt, Q.FieldByName('path').AsString, Q.FieldByName('start_line').AsInteger, Q.FieldByName('start_col').AsInteger,
          Q.FieldByName('name_text').AsString, 0, Q.FieldByName('enclosing_symbol_id').AsLargeInt);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

// T6 (1.63): the declared type of a library property or field, by qualified name, from the library indexes: '' unless
// every row of that name in every library is a property or field and all of them name ONE plain type (a redeclared
// published property reads `: TStrings`). A routine, a type or a disagreement under that name is a doubt.
function TCastPlanner.LibMemberType(const pQName: string): string;
begin
  var Key:= LowerCase(pQName);
  if FLibMemberTypes.TryGetValue(Key, Result) then Exit;
  Result:= '';
  var One:= '';
  var Sound:= True;
  for var Conn in FLibConns do
  begin
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= Conn;
      Q.SQL.Text:= 'SELECT kind, signature FROM symbols WHERE qualified_name = :q COLLATE NOCASE';
      Q.ParamByName('q').AsWideString:= pQName;
      Q.Open;
      while Sound and not Q.Eof do
      begin
        var Txt:= Trim(Q.Fields[1].AsString);
        if Txt.StartsWith(':') then Txt:= Trim(Txt.Substring(1));
        if not MatchText(Q.Fields[0].AsString, ['property', 'field']) or not IsDelphiName(Txt, True) then Sound:= False
        else if One = '' then One:= Txt
        else if not SameText(One, Txt) then Sound:= False;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
  if Sound then Result:= One;
  FLibMemberTypes.Add(Key, Result);
end;

// T6 (1.63): the operand's last name is a ref the resolver bound to ONE library member (refs.external_target, no
// project symbol) and that member has one declared type in the library indexes; pTypeText is that type and pVia is
// CViaLibMember then (both '' otherwise).
function TCastPlanner.LibraryMemberOperand(pFileId: Int64; pLine, pCol: Integer; const pName: string; out pTypeText, pVia: string): Boolean;
begin
  pTypeText:= '';
  pVia     := '';
  if Length(FLibConns) = 0 then Exit(False);
  var Target: string;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT DISTINCT r.external_target FROM refs r WHERE r.file_id = :f AND r.start_line = :l AND r.start_col = :c ' +
                 'AND r.name_text = :n COLLATE NOCASE AND r.symbol_id IS NULL AND r.external_target IS NOT NULL AND r.external_target <> ''''';
    Q.ParamByName('f').AsLargeInt  := pFileId;
    Q.ParamByName('l').AsInteger   := pLine;
    Q.ParamByName('c').AsInteger   := pCol;
    Q.ParamByName('n').AsWideString:= pName;
    Q.Open;
    if Q.Eof then Exit(False);
    Target:= Q.Fields[0].AsString;
    Q.Next;
    if not Q.Eof then Exit(False); { two different bindings at one spot: a doubt }
  finally
    Q.Free;
  end;
  pTypeText:= LibMemberType(Target);
  Result:= pTypeText <> '';
  if Result then pVia:= CViaLibMember;
end;

// T6 (1.63): the column of the last name of a one-line cast's operand chain `T(a.b.c)` at pLine:pCol; 0 for anything
// Decide would not read as a plain cast. A pre-filter only: Decide checks the site again and names its refusals.
function TCastPlanner.OperandEndCol(const pPath: string; pLine, pCol: Integer; const pName: string): Integer;
begin
  Result:= 0;
  if not StampOk(pPath) or not MatchText(ExtractFileExt(pPath), ['.pas', '.dpr', '.dpk']) then Exit;
  var F:= FileOf(pPath);
  var At:= F.OffsetOf(pLine, pCol);
  if (At < 1) or not SameText(Copy(F.Text, At, Length(pName)), pName) then Exit;
  var Stop:= F.LineEnd(pLine);
  var Open:= At + Length(pName);
  while (Open < Stop) and (F.Masked[Open] = ' ') do Inc(Open);
  if (Open >= Stop) or (F.Masked[Open] <> '(') then Exit;
  var Close:= MatchingParen(F.Masked, Open, Stop);
  if Close = 0 then Exit;
  var Last, Len: Integer;
  var Indexed: Boolean;
  var Why: string;
  if ChainEnd(F.Masked, Open + 1, Close, Last, Len, Indexed, Why) and not Indexed then Result:= Last - F.Starts[pLine] + 1;
end;

// T6 (1.63): `TStrings(Memo.Lines)`, `TComponent(Owner)` -- a call with no cast row and no binding whose operand ends in
// a LIBRARY member: the resolver writes no ref_types row for it, so ReadUntypedCalls never sees the site. Decided when
// that member's declared type (LibMemberType) is the call's very name; any other site stays outside this fix.
procedure TCastPlanner.ReadLibraryMemberCalls;
begin
  if Length(FLibConns) = 0 then Exit;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT c.file_id, f.path, c.start_line, c.start_col, c.name_text, c.enclosing_symbol_id, o.start_col AS o_col, o.external_target ' +
                 'FROM refs c JOIN files f ON f.id = c.file_id ' +
                 'JOIN refs o ON o.file_id = c.file_id AND o.start_line = c.start_line AND o.start_col > c.end_col ' +
                 'LEFT JOIN ref_types ct ON ct.ref_id = c.id ' +
                 'WHERE c.kind = ''call'' AND c.symbol_id IS NULL AND ct.ref_id IS NULL AND (c.receiver_text IS NULL OR c.receiver_text = '''') ' +
                 'AND (c.external_target IS NULL OR c.external_target = '''') ' +
                 'AND o.symbol_id IS NULL AND o.external_target IS NOT NULL AND o.external_target <> '''' ' +
                 'AND NOT EXISTS (SELECT 1 FROM ref_types ot WHERE ot.ref_id = o.id) ' +
                 'ORDER BY f.path, c.start_line, c.start_col';
    Q.Open;
    var FFile  := Q.FieldByName('file_id');
    var FPath  := Q.FieldByName('path');
    var FLine  := Q.FieldByName('start_line');
    var FCol   := Q.FieldByName('start_col');
    var FName  := Q.FieldByName('name_text');
    var FEncl  := Q.FieldByName('enclosing_symbol_id');
    var FOpCol := Q.FieldByName('o_col');
    var FTarget:= Q.FieldByName('external_target');
    while not Q.Eof do
    begin
      var Path:= FPath.AsString;
      var Line:= FLine.AsInteger;
      var Col := FCol.AsInteger;
      var Name:= FName.AsString;
      var TypeText:= LibMemberType(FTarget.AsString);
      if InScope(Path, Line) and SameText(TypeText.Substring(TypeText.LastIndexOf('.') + 1), Name) and
        not FDecided.ContainsKey(Format('%d:%d:%d', [FFile.AsLargeInt, Line, Col])) and
        (OperandEndCol(Path, Line, Col, Name) = FOpCol.AsInteger) then
        Decide(FFile.AsLargeInt, Path, Line, Col, Name, 0, FEncl.AsLargeInt);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

// SQLite's progress callback, on the main thread inside a running SELECT: a pending stand-down is taken and interrupts it.
procedure TCastPlanner.StandDownProbe(pDb: TSQLiteDatabase; var pCancel: Boolean);
begin
  pCancel:= TakeStandDown;
end;

// CAST2 (1.51.1): Decide alone polls too rarely. ReadUntypedCalls' self-join runs ~2 min on a 300 MB index, longer
// than `stop-now --wait`, and the listener withdraws a request nobody took; so every SELECT here polls through
// SQLite's progress callback and an interrupted one surfaces as the cancel, never as an SQL error.
procedure TCastPlanner.ReadAllRows;
const
  CProbeOps = 1000; // SQLite VM steps between two polls: microseconds, as in DRagLint.Sql.Guarded
begin
  var Native: TSQLiteDatabase:= nil;
  var Obj: TObject:= TObject(FConn.CliObj);
  if Obj is TSQLiteDatabase then Native:= TSQLiteDatabase(Obj);
  var PrevProbe: TSQLiteDatabaseProgressEvent:= nil;
  var PrevOps:= 0;
  if Native <> nil then
  begin
    PrevProbe:= Native.OnProgress;
    PrevOps  := Native.ProgressNOpers;
    Native.ProgressNOpers:= CProbeOps;
    Native.OnProgress    := StandDownProbe;
  end;
  try
    try
      ReadCastRows;
      ReadUntypedCalls;
      ReadLibraryMemberCalls;
    except
      on E: Exception do
        if (E is not ECompileGateCancelled) and TakeStandDown then raise ECompileGateCancelled.Create('cancelled')
        else raise;
    end;
  finally
    if Native <> nil then
    begin
      Native.OnProgress    := PrevProbe;
      Native.ProgressNOpers:= PrevOps;
    end;
  end;
end;

function TCastPlanner.Run: TCastPlan;
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''ref_types''';
    Q.Open;
    if Q.Eof then raise ENoRefTypes.Create('this index has no ref_types table (it predates 1.44): re-index with this engine');
  finally
    Q.Free;
  end;
  ReadAllRows;
  Result.Fixes      := FFixes.ToArray;
  Result.Refused    := FRefused.ToArray;
  Result.NotIdentity:= FNotIdent;
  Result.NotIdentityBy:= FNotIdentBy.Values.ToArray;
  TArray.Sort<TConversionClass>(Result.NotIdentityBy, TComparer<TConversionClass>.Construct(
    function(const pA, pB: TConversionClass): Integer
    begin
      Result:= CompareText(pA.Name, pB.Name);
    end));
  var ByPlace:= TComparer<TCastSite>.Construct(
    function(const pA, pB: TCastSite): Integer
    begin
      Result:= CompareText(pA.FilePath, pB.FilePath);
      if Result = 0 then Result:= pA.Line - pB.Line;
      if Result = 0 then Result:= pA.Col - pB.Col;
    end);
  TArray.Sort<TCastSite>(Result.Refused, ByPlace);
  TArray.Sort<TCastSite>(Result.Fixes, ByPlace);
end;

function PlanRedundantCasts(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>;
  const pOpts: TRedundantCastOptions): TCastPlan;
begin
  var Planner:= TCastPlanner.Create(pStore, pLibraries, pOpts);
  try
    Result:= Planner.Run;
  finally
    Planner.Free;
  end;
end;

{ ---- the verb ----------------------------------------------------------------------------------------- }

function SiteToJson(const pS: TCastSite): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('file', pS.FilePath);
  Result.AddPair('line', TJSONNumber.Create(pS.Line));
  Result.AddPair('col', TJSONNumber.Create(pS.Col));
  Result.AddPair('cast', pS.CastText);
  if pS.Kind = '' then Result.AddPair('operand', pS.OperandText)
  else
  begin
    Result.AddPair('kind', pS.Kind);
    Result.AddPair('reason', pS.Reason);
  end;
end;

// The refusal kinds with their counts, most frequent first.
function RefusalCounts(const pPlan: TCastPlan): TArray<TPair<string, Integer>>;
begin
  var Counts:= TDictionary<string, Integer>.Create;
  try
    for var S in pPlan.Refused do
    begin
      var N: Integer;
      if not Counts.TryGetValue(S.Kind, N) then N:= 0;
      Counts.AddOrSetValue(S.Kind, N + 1);
    end;
    Result:= Counts.ToArray;
    TArray.Sort<TPair<string, Integer>>(Result, TComparer<TPair<string, Integer>>.Construct(
      function(const pA, pB: TPair<string, Integer>): Integer
      begin
        Result:= pB.Value - pA.Value;
        if Result = 0 then Result:= CompareStr(pA.Key, pB.Key);
      end));
  finally
    Counts.Free;
  end;
end;

// The rewrite's new bytes per file: each fix replaced right to left, so the earlier offsets hold.
function BuildGateFiles(const pPlan: TCastPlan): TArray<TGateFile>;
begin
  Result:= nil;
  var Paths: TList<string>:= TList<string>.Create;
  try
    for var S in pPlan.Fixes do
      if not Paths.Contains(S.FilePath) then Paths.Add(S.FilePath);
    for var P in Paths do
    begin
      var Enc: TEncoding;
      var Text:= DecodeSource(TSourceFile.ReadAllBytes(P), Enc, P);
      var Offs: TArray<Integer>:= [1];
      for var I:= 1 to Length(Text) do
        if Text[I] = #10 then Offs:= Offs + [I + 1];
      for var K:= High(pPlan.Fixes) downto 0 do
      begin
        var S:= pPlan.Fixes[K];
        if not SameText(S.FilePath, P) then Continue;
        var At:= Offs[S.Line - 1] + S.Col - 1;
        Text:= Copy(Text, 1, At - 1) + S.OperandText + Copy(Text, At + (S.EndCol - S.Col), MaxInt);
      end;
      var G: TGateFile;
      G.Path := P;
      G.Bytes:= EncodeSource(Text, Enc, P);
      Result:= Result + [G];
    end;
  finally
    Paths.Free;
  end;
end;

procedure PrintPlanText(const pPlan: TCastPlan; pApply: Boolean);
begin
  Writeln(Format('redundant-cast: %d identity cast(s) to remove, %d refused, %d real conversion(s) left alone%s',
    [Length(pPlan.Fixes), Length(pPlan.Refused), pPlan.NotIdentity, if pApply then '' else ' (dry run; add --apply --project <X.dproj> to write)']));
  for var C in RefusalCounts(pPlan) do Writeln(Format('  refused %-24s %d', [C.Key, C.Value]));
  for var S in pPlan.Fixes do
    Writeln(Format('fix      %s:%d:%d  %s -> %s', [S.FilePath, S.Line, S.Col, S.CastText, S.OperandText]));
  for var S in pPlan.Refused do
    Writeln(Format('refused  %s:%d:%d  %s  %s -- %s', [S.FilePath, S.Line, S.Col, S.CastText, S.Kind, S.Reason]));
end;

{ True when the index holds pPlace, or a file below it. }
function IndexHolds(const pStore: ISymbolStore; const pPlace: string): Boolean;
begin
  Result:= False;
  for var Id: Int64 in pStore.GetAllFileIds do
    if IsAtOrBelow(pStore.GetFilePath(Id), pPlace) then Exit(True);
end;

function RunRedundantCastFix(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>;
  const pOpts: TRedundantCastOptions): Integer;
var
  Gate: TGateOutcome;
  Ran : Boolean;

  procedure SayError(const pMessage: string);
  begin
    if pOpts.Json then
    begin
      var J:= TJSONObject.Create;
      try
        J.AddPair('schema', CSchema);
        J.AddPair('error', pMessage);
        J.AddPair('exit_code', TJSONNumber.Create(CExitError));
        Writeln(JsonDocText(J));
      finally
        J.Free;
      end;
    end
    else Writeln('ERROR: ', pMessage);
  end;

begin
  Result:= CExitOk;
  Gate:= Default(TGateOutcome);
  Ran := False;
  if pOpts.Apply and pOpts.NoCompile then
  begin
    SayError(CFixRule + ' --apply cannot take --no-compile: every applied rewrite passes the compile gate');
    Exit(CExitError);
  end;
  if pOpts.Apply and (pOpts.Project = '') then
  begin
    SayError(CFixRule + ' --apply needs --project <X.dproj>: the compile gate builds it before and after the rewrite');
    Exit(CExitError);
  end;
  { lint reads the file itself, this fix reads the types in the index: without this answer the casts lint reports would just be absent here }
  if (pOpts.Target <> '') and not IndexHolds(pStore, pOpts.Target) then
  begin
    SayError(Format('%s: %s is not in the index, so the types of its casts are not known. Index the project it belongs to, or name that index with --db',
      [CFixRule, ExpandFileName(pOpts.Target)]));
    Exit(CExitError);
  end;
  var Plan: TCastPlan;
  try
    Plan:= PlanRedundantCasts(pStore, pLibraries, pOpts);
  except
    on E: ENoRefTypes do
    begin
      SayError(E.Message);
      Exit(CExitError);
    end;
    on ECompileGateCancelled do
    begin
      SayError('cancelled: a stand-down request stopped the plan; nothing written');
      Exit(CExitRefused);
    end;
  end;
  if pOpts.Apply and (Length(Plan.Fixes) > 0) then
  begin
    var Secs:= StrToIntDef(pOpts.BuildTimeout, 0);
    GBuildTimeoutMs:= if Secs <= 0 then INFINITE else Cardinal(Secs) * CMsPerSec;
    var Req:= Default(TGateRequest);
    Req.Project := ExpandFileName(pOpts.Project);
    Req.Platform:= pOpts.Platform;
    Req.Verb    := CFixRule;
    Req.RsVars  := if pOpts.RsVars <> '' then ExpandFileName(pOpts.RsVars) else '';
    Req.NoBackup:= pOpts.NoBackup;
    Req.Header  := Format('[%s] %s --apply: %d cast(s) removed', [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now), CFixRule, Length(Plan.Fixes)]);
    Req.LogDir  := FreshScratchName('_build');
    Req.Files   := BuildGateFiles(Plan);
    Gate:= ApplyGated(Req);
    Ran := True;
    if not GScratchCited and TDirectory.Exists(Req.LogDir) then
    try
      TDirectory.Delete(Req.LogDir, True);
    except
      on EInOutError do Writeln(ErrOutput, 'drag-lint: note: scratch not deleted: ', Req.LogDir); // best effort: a locked log must not change the result
    end;
    if not Gate.Applied then Result:= if Gate.RollbackFailed then CExitError else CExitRefused;
  end;
  if pOpts.Json then
  begin
    var J:= TJSONObject.Create;
    try
      J.AddPair('schema', CSchema);
      J.AddPair('applied', TJSONBool.Create(Ran and Gate.Applied));
      J.AddPair('not_identity', TJSONNumber.Create(Plan.NotIdentity));
      var ByClass:= TJSONArray.Create;
      J.AddPair('not_identity_by', ByClass);
      for var C in Plan.NotIdentityBy do
      begin
        var One:= TJSONObject.Create;
        ByClass.AddElement(One);
        One.AddPair('class', C.Name);
        One.AddPair('count', TJSONNumber.Create(C.Count));
        One.AddPair('example', C.Example);
      end;
      var Fixes:= TJSONArray.Create;
      J.AddPair('fixes', Fixes);
      for var S in Plan.Fixes do Fixes.AddElement(SiteToJson(S));
      var Refused:= TJSONArray.Create;
      J.AddPair('refused', Refused);
      for var S in Plan.Refused do Refused.AddElement(SiteToJson(S));
      if Ran then
      begin
        var G:= TJSONObject.Create;
        J.AddPair('gate', G);
        G.AddPair('refusal', Gate.Refusal);
        G.AddPair('detail', Gate.Detail);
        G.AddPair('rolled_back', TJSONBool.Create(Gate.RolledBack));
        var Written:= TJSONArray.Create;
        G.AddPair('written', Written);
        for var W in Gate.Tx.Written do Written.Add(W);
      end;
      J.AddPair('exit_code', TJSONNumber.Create(Result));
      Writeln(JsonDocText(J));
    finally
      J.Free;
    end;
    Exit;
  end;
  PrintPlanText(Plan, pOpts.Apply);
  if Ran then
    if Gate.Applied then
      Writeln(Format('applied: %d file(s) written, the project builds; re-index, then run again: a nested cast''s outer half is decided on the new text', [Length(Gate.Tx.Written)]))
    else Writeln(Format('NOT applied: %s -- %s', [Gate.Refusal, Gate.Detail]));
end;

end.
