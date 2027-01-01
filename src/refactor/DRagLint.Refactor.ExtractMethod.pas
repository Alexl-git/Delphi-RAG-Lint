unit DRagLint.Refactor.ExtractMethod;  // dl:ok unit-too-large@d21c -- measured 2089 lines (limit 2000); a unit split changes the uses graph, outside the mechanical SLZ batch -- SLZ-S10 2026-11-22

{ Extract Method (refactoring-APPLY v1): pull a contiguous run of complete
  statements out of a routine body into a new method (class method) or a new
  implementation-section procedure (free routine), replacing the selection
  with a call. Single-file, driven by a line range. Reuses the M2 CFG
  (DRagLint.Analysis.Cfg) to detect unsafe shapes and REFUSES rather than
  emit anything uncertain -- see TExtractMethodRefactoring.Build.

  This unit (Task 2 of the implementation plan) provides selection resolution
  and the refuse guards only: mapping a line range to a single enclosing
  routine's contiguous statement run, and rejecting every unsafe shape (two
  routines, cut statement, goto/asm, Exit, escaping Break/Continue, nesting
  cross, ambiguous same-line sibling statements). Variable classification
  (Task 3) and method synthesis (Task 4) are layered on top of
  TExtractSelection in later tasks; until then every otherwise-valid
  selection refuses with 'not-yet-implemented'. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Analysis.Cfg
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Core.Interfaces { ISymbolStore }
  , DRagLint.Refactor.TextEdit
  ;

type
  /// <summary>Result discriminant for selection resolution. eoOK: the
  /// selection was resolved to a safe, contiguous statement run. eoRefused:
  /// resolution failed or the shape is unsafe; see the accompanying reason
  /// string returned alongside.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.ExtractMethod.pas), DRagLint.Refactor.ExtractMethod.ResolveExtractSelection (DRagLint.Refactor.ExtractMethod.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExtractOutcome = (eoOK, eoRefused);

  /// <summary>A resolved, validated selection: a contiguous run of complete
  /// statements at one nesting level, inside exactly one enclosing routine,
  /// free of escaping control flow.</summary>
  /// <remarks>
  /// FirstItem/LastItem index into the flattened statement list of
  /// the single statement-list node that directly contains the run (i.e. the
  /// named children of that 'block'/'statements' node) -- NOT a global index
  /// across the whole routine. StartLine/StartCol/EndLine/EndCol are the
  /// 1-based line/column span from the first statement's start to the last
  /// statement's end, as reported by tree-sitter's StartPoint/EndPoint.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.ExtractMethod.pas) ?, DRagLint.Refactor.ExtractMethod.CollectLoopVars (DRagLint.Refactor.ExtractMethod.pas) ?, DRagLint.Refactor.ExtractMethod.ItemInRunSpan (DRagLint.Refactor.ExtractMethod.pas) ?, DRagLint.Refactor.ExtractMethod.LiveOutOfRun (DRagLint.Refactor.ExtractMethod.pas) ?, DRagLint.Refactor.ExtractMethod.ResolveExtractSelection (DRagLint.Refactor.ExtractMethod.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.Refactor.ExtractMethod</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExtractSelection = record
    Proc      : TTSNode;
    IsMethod  : Boolean;
    OwnerClass: string;
    FirstItem : Integer;
    LastItem  : Integer;
    StartLine : Integer;
    StartCol  : Integer;
    EndLine   : Integer;
    EndCol    : Integer;
  end;

  /// <summary>Classification of a resolved TExtractSelection's variables into
  /// the roles Extract Method's synthesis step (Task 4) needs: which routine
  /// vars become value parameters of the new method (Inputs), which single
  /// var (if any) becomes its return value (OutputIdx), and which vars stay
  /// purely local to the new method's body (Internals).</summary>
  /// <remarks>
  /// See TExtractMethodRefactoring.ClassifyVars for the algorithm.
  /// Refuse is set (non-empty) rather than guessing whenever the run needs
  /// more than one escaping value (Extract Method supports a single Result
  /// only) or an Input/Output's declared type is unknown (empty TypeText,
  /// e.g. an inline `var x := ...` local with no recorded type text) -- a
  /// new method parameter or return type cannot be synthesized without it.
  /// All fields are undefined when Refuse &lt;> ''.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.ExtractMethod.pas) ?, DRagLint.Refactor.ExtractMethod.EmitInternalDeletions (DRagLint.Refactor.ExtractMethod.pas) ?, DRagLint.Refactor.ExtractMethod.HeadingFault (DRagLint.Refactor.ExtractMethod.pas) ?, DRagLint.Refactor.ExtractMethod.RoutineScopeFault (DRagLint.Refactor.ExtractMethod.pas) ?, DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.ClassifyVars (DRagLint.Refactor.ExtractMethod.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Refactor.ExtractMethod</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExtractVars = record
    /// <summary>Var-table indices that become value parameters of the new
    /// method, in the order each was first used (read) within the run.</summary>
    Inputs: TArray<Integer>;
    /// <summary>Var-table index of the single var the new method returns as
    /// its Result, or -1 if the run escapes no value.</summary>
    OutputIdx: Integer;
    /// <summary>Var-table indices defined within the run that are neither an
    /// Input nor the Output -- declared as locals inside the new method.</summary>
    Internals: TArray<Integer>;
    /// <summary>True when OutputIdx's var is ALSO in Inputs (e.g. `x := x + d`
    /// with x live both before and after the run) -- the new method both
    /// receives and returns the same logical value.</summary>
    OutputIsInput: Boolean;
    /// <summary>'' when classification succeeded; otherwise a specific reason
    /// (">=2 values escape", "conditionally assigned variable escapes",
    /// "used outside the selection", or "unknown type") and every other
    /// field is undefined.</summary>
    Refuse: string;
  end;

  /// <summary>Orchestrator for the Extract Method refactoring: resolves a
  /// line-range selection, validates it is safe to extract, and (in later
  /// tasks) synthesizes the new method and emits the edit set. Every
  /// uncertain precondition refuses with a specific reason rather than
  /// guessing -- see the module comment.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.OtherVerbs.DoExtractMethod (DRagLint.CLI.OtherVerbs.pas)</para>
  /// <para>Used in units: DRagLint.CLI.OtherVerbs</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExtractMethodRefactoring = class
  public
    /// <summary>Classifies ASel's variables into Inputs/Output/Internals for
    /// the new method's signature (see TExtractVars).</summary>
    /// <param name="ASel">A resolved, safe selection (see
    /// ResolveExtractSelection); ASel.Proc/FirstItem/LastItem drive the
    /// analysis.</param>
    /// <param name="ACfg">ASel.Proc's control-flow graph (M2), used to locate
    /// the run's live-out boundary via LiveAfterItem/LiveBeforeItem.</param>
    /// <param name="AVars">ASel.Proc's variable table (locals/params/Result).</param>
    /// <param name="ASrc">The unit's source bytes, matching ACfg's own Src.</param>
    /// <returns>A TExtractVars with Refuse = '' on success, or a specific
    /// non-empty Refuse reason (see TExtractVars remarks) with every other
    /// field undefined.</returns>
    /// <remarks>
    /// Algorithm: `defs` = every whole-var assignment target
    /// (AssignmentTargetIndex) anywhere in the run, including inside
    /// compound statements (if/case/loop/try bodies are walked recursively
    /// with per-branch MUST-defined state; see ProcessStmt); upward-exposed
    /// uses (a var read before being must-defined within the run) become
    /// Inputs, in first-use order; live-out = the union over the run's
    /// control-flow exit edges via LiveAfterItem/LiveBeforeItem (see the
    /// CFG-coordinate mapping note on LiveOutOfRun); Outputs = defs
    /// INTERSECT live-out. Refuses when >=2 values escape, when the single
    /// escaping var is not assigned on EVERY path through the run
    /// (conditionally assigned -- pass-through in/out semantics v1 does not
    /// synthesize), when an Internal candidate is still used elsewhere in
    /// the routine, or when an Input/Output has empty TypeText. Internals =
    /// defs minus Inputs minus the Output. Identifiers not in AVars (Self,
    /// fields, globals) are skipped entirely -- they need no
    /// parameter.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.Build (DRagLint.Refactor.ExtractMethod.pas)</para>
    /// <para>Calls: AssignmentTargetIndex, CollectExprUses, CollectReadsAndCallDefs, Copy, Default, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get, DRagLint.Refactor.ExtractMethod.CollectLoopVars, DRagLint.Refactor.ExtractMethod.LiveOutOfRun, DRagLint.Refactor.ExtractMethod.LocateStatementList (+17 more)</para>
    /// <para>Returns: Default(TExtractVars)</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 341 lines (full implementation)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get"/>
    /// <seealso cref="DRagLint.Refactor.ExtractMethod.CollectLoopVars"/>
    /// <seealso cref="DRagLint.Refactor.ExtractMethod.LiveOutOfRun"/>
    /// <seealso cref="DRagLint.Refactor.ExtractMethod.LocateStatementList"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ClassifyVars(const ASel: TExtractSelection; ACfg: TCfg;
      AVars: TRoutineVarTable; const ASrc: TBytes): TExtractVars;

    /// <summary>Computes the text edits that extract lines
    /// [AFromLine..AToLine] of AFile into a new method/procedure named
    /// ANewName, replacing the selection with a call.</summary>
    /// <param name="AFile">Path to the single Delphi source file to edit.</param>
    /// <param name="AFromLine">1-based first line of the selection.</param>
    /// <param name="AToLine">1-based last line of the selection (inclusive).</param>
    /// <param name="ANewName">Name for the new method/procedure.</param>
    /// <param name="ARefuse">Set to a non-empty, specific reason when the
    /// extraction is refused; '' on success.</param>
    /// <param name="AStore">The index, when there is one: it tells which unit declares a type of the new heading.</param>
    /// <returns>nil when refused (ARefuse non-empty); a non-empty edit array
    /// when the extraction succeeds (ARefuse = '').</returns>
    /// <remarks>
    /// Task 2 implements selection resolution and the refuse guards
    /// only: every selection that passes all safety checks still refuses
    /// with 'not-yet-implemented' (Tasks 3-4 add classification + synthesis).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoExtractMethod (DRagLint.CLI.OtherVerbs.pas)</para>
    /// <para>Calls: Default, DRagLint.Analysis.Cfg.TCfg.ComputePreds, DRagLint.Analysis.Cfg.TCfgBuilder.Build, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get, DRagLint.Core.DelphiName.DelphiNameFault, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Refactor.ExtractMethod.ArgListText, DRagLint.Refactor.ExtractMethod.ByteOfLineEnd, DRagLint.Refactor.ExtractMethod.ByteOfLineStart (+36 more)</para>
    /// <para>Returns: nil; ' + OutName + '; Edits.ToArray</para>
    /// <para>Complexity: 39 (cyclomatic, outer body), 254 lines (full implementation)</para>
    /// <para>Mutates: ARefuse (out)</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.ComputePreds"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBuilder.Build"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get"/>
    /// <seealso cref="DRagLint.Core.DelphiName.DelphiNameFault"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Build(const AFile: string; AFromLine, AToLine: Integer;
      const ANewName: string; out ARefuse: string; const AStore: ISymbolStore = nil): TArray<TTextEdit>;

    /// <summary>Human-readable preview of the edit set, matching the other
    /// refactorings' dry-run rendering (delegates to TTextEditApplier).</summary>
    /// <param name="AEdits"><!-- drag-lint:auto type -->const TArray&lt;TTextEdit&gt;</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed:
    /// TTextEditApplier.RenderDryRun(AEdits).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoExtractMethod (DRagLint.CLI.OtherVerbs.pas)</para>
    /// <para>Calls: DRagLint.Refactor.TextEdit.TTextEditApplier.RenderDryRun</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextEditApplier.RenderDryRun"/>
    /// <seealso cref="DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.Build"/>
    /// <seealso cref="DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.ClassifyVars"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RenderDryRun(const AEdits: TArray<TTextEdit>): string;
  end;

  /// <summary>Resolves [AFromLine..AToLine] in AFile to a validated
  /// TExtractSelection, or a refuse reason. Exposed at unit scope (not just
  /// via Build) so Task 2's tests can assert on resolution alone.</summary>
  /// <param name="AFile">Path to the source file.</param>
  /// <param name="AFromLine">1-based first line of the selection.</param>
  /// <param name="AToLine">1-based last line of the selection (inclusive).</param>
  /// <param name="ASel">The resolved selection on eoOK; undefined on eoRefused.</param>
  /// <param name="ARefuse">Specific reason on eoRefused; '' on eoOK.</param>
  /// <returns>eoOK if a safe, contiguous single-routine statement run was
  /// found; eoRefused otherwise.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.Build (DRagLint.Refactor.ExtractMethod.pas)</para>
  /// <para>Calls: Default, DRagLint.Analysis.Cfg.TCfg.ComputePreds, DRagLint.Analysis.Cfg.TCfgBuilder.Build, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Refactor.ExtractMethod.ByteOfLineEnd, DRagLint.Refactor.ExtractMethod.ByteOfLineStart, DRagLint.Refactor.ExtractMethod.CollectEnclosingProcs, DRagLint.Refactor.ExtractMethod.ContainsGotoOrLabel, DRagLint.Refactor.ExtractMethod.FindEscapingControlFlow, DRagLint.Refactor.ExtractMethod.InnermostProc (+16 more)</para>
  /// <para>Returns: eoRefused; eoOK</para>
  /// <para>Complexity: 43 (cyclomatic, outer body), 230 lines (full implementation)</para>
  /// <para>Mutates: ASel (out), ARefuse (out)</para>
  /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.ComputePreds"/>
  /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBuilder.Build"/>
  /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
  /// <seealso cref="DRagLint.Refactor.ExtractMethod.ByteOfLineEnd"/>
  /// <seealso cref="DRagLint.Refactor.ExtractMethod.ByteOfLineStart"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function ResolveExtractSelection(const AFile: string; AFromLine, AToLine: Integer;
    out ASel: TExtractSelection; out ARefuse: string): TExtractOutcome;

const
  /// <summary>Refusal name (REFUSED (no-project)) of a gated fixer's --apply when no project builds the unit.</summary>
  CFixerGateNoProject = 'no-project';

type
  /// <summary>How a gated fixer (extract-method, create-enum-helper) writes on --apply: fgvGated through the
  /// compile gate of a project, fgvUnbuilt without a build (the explicit --no-compile-gate opt-out), fgvRefused
  /// not at all (no project builds the edited unit).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.ExtractMethod.pas), DRagLint.Refactor.ExtractMethod.ResolveFixerGate (DRagLint.Refactor.ExtractMethod.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFixerGateVerdict = (fgvGated, fgvUnbuilt, fgvRefused);

  /// <summary>Picks the project the compile gate of a gated fixer builds (E-COMPILEGATE-ADOPT-FIXERS, 1.52 GATE2):
  /// extract-method and create-enum-helper write through the gate BY DEFAULT, not only when --project is typed.</summary>
  /// <param name="pVerb">The verb, for the messages (extract-method, create-enum-helper).</param>
  /// <param name="pProject">--project as given (or from the project config); '' when absent.</param>
  /// <param name="pDbPath">--db as given; '' when absent.</param>
  /// <param name="pFile">The unit the fix edits; '' skips the walk.</param>
  /// <param name="pNoCompileGate">--no-compile-gate: write unbuilt.</param>
  /// <param name="pGateProject">The .dproj to build; '' unless the result is fgvGated.</param>
  /// <param name="pMessage">One stderr line: the note naming the project and how it was found (fgvGated), the
  /// unbuilt note (fgvUnbuilt), or the refusal, starting "REFUSED (no-project)" and naming --project and
  /// --no-compile-gate (fgvRefused).</param>
  /// <returns>fgvUnbuilt when pNoCompileGate. Else fgvGated with the first of: pProject; the database's own project
  /// (a DB at &lt;dir&gt;\_D-RAG\&lt;base&gt;.sqlite belongs to an existing &lt;dir&gt;\&lt;base&gt;.dproj); the
  /// nearest project of the unit (walking up from its folder, the one .dproj whose text, or whose .dpr / .dpk, names
  /// the unit's file). fgvRefused when none is found, or when the nearest folder with a match holds two or more.</returns>
  /// <remarks>
  /// Never builds or writes; reads only project files. The unit is matched by FILE NAME in the project text
  /// (DCCReference / "in '...'"), so a same-named unit of another folder can match: the gate then builds a project the
  /// edit does not reach, which still refuses a project that does not build. Runner:
  /// tests\autotest\run_v152_GATE2_fixers.ps1.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.ApplyCreateOverloadEdits (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoCreateEnumHelper (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoExtractMethod (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoMoveMember (DRagLint.CLI.OtherVerbs.pas) (+2 more)</para>
  /// <para>Calls: DRagLint.Refactor.ExtractMethod.DbOwnProject, DRagLint.Refactor.ExtractMethod.NearestProjectOf, System.SysUtils.ExtractFileName, System.SysUtils.Format/2</para>
  /// <para>Returns: fgvUnbuilt; fgvRefused; fgvGated</para>
  /// <para>Mutates: pGateProject (out), pMessage (out)</para>
  /// <seealso cref="DRagLint.Refactor.ExtractMethod.DbOwnProject"/>
  /// <seealso cref="DRagLint.Refactor.ExtractMethod.NearestProjectOf"/>
  /// <seealso cref="System.SysUtils.ExtractFileName"/>
  /// <seealso cref="System.SysUtils.Format"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function ResolveFixerGate(const pVerb, pProject, pDbPath, pFile: string; pNoCompileGate: Boolean;
    out pGateProject, pMessage: string): TFixerGateVerdict;

implementation

uses
  DRagLint.Core.DelphiName,
  DRagLint.Core.Encoding, { TSourceFile }
  System.Math,
  DRagLint.Core.DirWalk,
  DRagLint.Analysis.Liveness,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Refactor.Rename,
  DRagLint.Refactor.UnitDirectives,
  DRagLint.Refactor.ChangeSignature.Family,
  System.RegularExpressions,
  System.Classes,
  System.StrUtils,
  System.IOUtils
  ;

const
  RESULT_NAME = 'Result';
  CComment = 'comment';

{ ---------------------------------------------------------------------------
  Helpers
  --------------------------------------------------------------------------- }

/// <summary>Every 'defProc' node anywhere under N whose body span
/// [StartByte..EndByte] contains ATargetByte. Mirrors
/// TRenameRefactoring.BuildLocal's EnclosingProc byte-containment test, but
/// collects ALL matches (nested procs both contain an inner target byte) so
/// the caller can detect "more than one candidate" ambiguity explicitly
/// rather than silently picking the outermost or innermost.</summary>
procedure CollectEnclosingProcs(const ATargetByte: Integer; const N: TTSNode; AAcc: TList<TTSNode>);
var I: Integer;
begin
  if N.IsNull then Exit;
  if (N.NodeType = 'defProc')
    and (Integer(N.StartByte) <= ATargetByte) and (Integer(N.EndByte) >= ATargetByte) then
    AAcc.Add(N);
  for I:= 0 to N.NamedChildCount - 1 do
    CollectEnclosingProcs(ATargetByte, N.NamedChild(I), AAcc);
end;

/// <summary>The innermost (smallest-span) defProc among AProcs. Assumes every
/// entry in AProcs actually contains the target byte (as CollectEnclosingProcs
/// guarantees); "innermost" is then just "smallest byte span".</summary>
function InnermostProc(const AProcs: TList<TTSNode>): TTSNode;
var I: Integer; BestLen, Len: Int64;
begin
  Result:= Default(TTSNode);
  if AProcs.Count = 0 then Exit;
  Result:= AProcs[0];
  BestLen:= Int64(AProcs[0].EndByte) - Int64(AProcs[0].StartByte);
  for I:= 1 to AProcs.Count - 1 do
  begin
    Len:= Int64(AProcs[I].EndByte) - Int64(AProcs[I].StartByte);
    if Len < BestLen then begin BestLen:= Len;
    Result:= AProcs[I]; end;
  end;
end;

/// <summary>1-based source line of a tree-sitter node's start point.</summary>
function NLine(const N: TTSNode): Integer;
begin Result:= Integer(N.StartPoint.Row) + 1; end;

/// <summary>1-based source line of a tree-sitter node's end point.</summary>
function NEndLine(const N: TTSNode): Integer;
begin Result:= Integer(N.EndPoint.Row) + 1; end;

/// <summary>1-based source column of a tree-sitter node's start point.</summary>
function NCol(const N: TTSNode): Integer;
begin Result:= Integer(N.StartPoint.Column) + 1; end;

/// <summary>1-based source column of a tree-sitter node's end point.</summary>
function NEndCol(const N: TTSNode): Integer;
begin Result:= Integer(N.EndPoint.Column) + 1; end;

/// <summary>Text of a node, decoded UTF-8 (tree-sitter's own encoding of the
/// byte buffer), mirroring TRenameRefactoring.BuildLocal's NStr helper.</summary>
function NStr(const N: TTSNode; const ASrc: TBytes): string;
var S, E, L: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  L:= E - S;
  if (L <= 0) or (S < 0) or (E > Length(ASrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASrc, S, L);
end;

/// <summary>The single statement-list node ('block' or 'statements') whose
/// DIRECT named children include AProc's routine body top level, found by
/// walking down from AProc's 'body' field. Mirrors how TCfgBuilder.Build
/// feeds AProc.ChildByField('body') straight into EmitStmt, which special-
/// cases K = 'block' or K = 'statements' as the list container.</summary>
function RoutineBodyList(const AProc: TTSNode): TTSNode;
var Body: TTSNode;
begin
  Result:= Default(TTSNode);
  if AProc.IsNull then Exit;
  Body:= AProc.ChildByField('body');
  if Body.IsNull then Exit;
  if (Body.NodeType = 'block') or (Body.NodeType = 'statements') then Exit(Body);
  Result:= Body; { defensive: some grammars may already hand back the list itself }
end;

/// <summary>True when ALine falls strictly between ANode's start and end
/// lines (exclusive of both) -- i.e. ALine is a CONTINUATION line of a
/// multi-line statement, not its first or last line. Used to detect a
/// selection boundary that cuts a statement in half. A selection whose
/// AFromLine/AToLine equals the statement's own StartLine/EndLine does NOT
/// cut it (whole-statement selections may legitimately start/end on the
/// statement's own first/last source line).</summary>
function LineStrictlyInside(const ANode: TTSNode; ALine: Integer): Boolean;
begin
  Result:= (ALine > NLine(ANode)) and (ALine < NEndLine(ANode));
end;

/// <summary>True when K is a COMPOUND statement node kind -- one of the
/// branch/loop/try/with constructs TCfgBuilder.EmitStmt decomposes in
/// DRagLint.Analysis.Cfg ('if'/'ifElse'/'case'/'while'/'for'/'foreach'/
/// 'repeat'/'try'/'with'). A selection line landing strictly inside one of
/// these (with no deeper resolvable statement list) crosses a NESTING level;
/// landing strictly inside a simple statement merely cuts it.</summary>
function IsCompoundStatementKind(const K: string): Boolean;
begin
  Result:= (K = 'if') or (K = 'ifElse') or (K = 'case') or (K = 'while')
    or (K = 'for') or (K = 'foreach') or (K = 'repeat') or (K = 'try') or (K = 'with');
end;

/// <summary>Finds the statement-list node ('block'/'statements') that
/// directly holds the run covering source line ATargetLine, at the DEEPEST
/// nesting level reachable without cutting a statement. Walks AList's own
/// named children by LINE span (not byte span, since a selection line may
/// start in leading whitespace before a statement's first token); if
/// ATargetLine falls strictly between a child's start/end lines (cutting a
/// multi-line statement) but that child itself wraps a nested
/// 'block'/'statements' (if/while/for/case/try/with bodies), descends into
/// every such nested list looking for one whose own child span covers
/// ATargetLine at a deeper level. Returns a null node when ATargetLine is
/// not covered by any child of AList at any depth.</summary>
/// <param name="ACutCompound">Set to True (never reset back -- the caller
/// initializes it to False) when resolution failed because ATargetLine lands
/// strictly inside a COMPOUND statement (see IsCompoundStatementKind) with
/// no deeper list resolving it -- i.e. the line lives at a different nesting
/// level than any reachable statement list. Lets the caller refuse with
/// 'selection crosses nesting levels' instead of the generic cut-statement
/// reason.</param>
function LocateStatementList(const AList: TTSNode; ATargetLine: Integer;
  var ACutCompound: Boolean): TTSNode;
var J, K: Integer; C, Nested, Found: TTSNode;
begin
  Result:= Default(TTSNode);
  if AList.IsNull then Exit;
  for J:= 0 to AList.NamedChildCount - 1 do
  begin
    C:= AList.NamedChild(J);
    if (NLine(C) <= ATargetLine) and (NEndLine(C) >= ATargetLine) then
    begin
      if not LineStrictlyInside(C, ATargetLine) then
        Exit(AList); { boundary lands on this statement's own first/last line: AList is the level }
      { ATargetLine cuts into a continuation line of C -- look for a nested
        statement list under C whose own children cover ATargetLine deeper. }
      for K:= 0 to C.NamedChildCount - 1 do
      begin
        Nested:= C.NamedChild(K);
        if (Nested.NodeType = 'block') or (Nested.NodeType = 'statements') then
        begin
          Found:= LocateStatementList(Nested, ATargetLine, ACutCompound);
          if not Found.IsNull then Exit(Found);
        end;
      end;
      { cuts C and no deeper list resolves it: unresolvable at this level.
        A compound C means the line lives at a nested level inside it (a
        nesting cross); a simple C means the selection cuts a multi-line
        statement in half. }
      if IsCompoundStatementKind(C.NodeType) then ACutCompound:= True;
      Exit;
    end;
  end;
end;

/// <summary>Byte offset of the first character of line ALine (1-based) in
/// ASrc, i.e. the byte offset AFromLine's selection start actually means:
/// the beginning of that source line. Returns -1 if ALine is out of range.
/// Used only to build a target byte for defProc containment / cut-statement
/// checks; line-based (not column-based) since AFromLine/AToLine are whole
/// lines from the caller.</summary>
function ByteOfLineStart(const ASrc: TBytes; ALine: Integer): Integer;
var Line, I: Integer;
begin
  Result:= -1;
  if ALine < 1 then Exit;
  Line:= 1;
  if Line = ALine then Exit(0);
  for I:= 0 to Length(ASrc) - 1 do
  begin
    if ASrc[I] = Ord(#10) then
    begin
      Inc(Line);
      if Line = ALine then Exit(I + 1);
    end;
  end;
  Result:= -1;
end;

/// <summary>Byte offset one past the last character of line ALine (1-based)
/// in ASrc, i.e. the offset of that line's terminating CR/LF (or EOF).
/// Returns Length(ASrc) if ALine is the last line or out of range high.</summary>
function ByteOfLineEnd(const ASrc: TBytes; ALine: Integer): Integer;
var NextStart: Integer;
begin
  NextStart:= ByteOfLineStart(ASrc, ALine + 1);
  if NextStart < 0 then Exit(Length(ASrc));
  Result:= NextStart;
  { back off the line's own CR/LF so the "end" byte sits at end-of-content }
  while (Result > 0) and ((ASrc[Result - 1] = Ord(#13)) or (ASrc[Result - 1] = Ord(#10))) do
    Dec(Result);
end;

/// <summary>True when AProc's header name contains a '.' (e.g. 'TFoo.Bar'),
/// meaning it is a class-method implementation. Mirrors
/// DRagLint.Parser.Delphi13's WalkDeclProc, which strips everything up to
/// the LAST '.' to get the bare method name -- the header name node's text
/// carries the qualifier directly (no genericDot subtree to walk).</summary>
function TryGetOwnerClass(const AProc: TTSNode; const ASrc: TBytes; out AOwnerClass: string): Boolean;
var Hdr, NameN: TTSNode; FullName: string; DotPos: Integer;
begin
  Result:= False;
  AOwnerClass:= '';
  if AProc.IsNull then Exit;
  Hdr:= AProc.ChildByField('header');
  if Hdr.IsNull then Exit;
  NameN:= Hdr.ChildByField('name');
  if NameN.IsNull then Exit;
  FullName:= Trim(NStr(NameN, ASrc));
  if FullName = '' then Exit;
  DotPos:= LastDelimiter('.', FullName);
  if DotPos <= 0 then Exit; { free routine: bare name, no qualifier }
  AOwnerClass:= Copy(FullName, 1, DotPos - 1);
  Result:= True;
end;

/// <summary>The `begin` or the `end` of a statement block.</summary>
function IsBlockWord(const ANode: TTSNode): Boolean;
begin
  Result:= (ANode.NodeType = 'kBegin') or (ANode.NodeType = 'kEnd');
end;

/// <summary>True if ANode's own subtree (not descending into a nested
/// defProc) contains a 'goto', 'label', or 'declLabels' node. Extract
/// Method refuses on any such shape even when TCfg.Skipped already covers
/// most of them, because it gives a more specific reason string.</summary>
function ContainsGotoOrLabel(const N: TTSNode): Boolean;
var I: Integer; K: string;
begin
  Result:= False;
  if N.IsNull then Exit;
  K:= N.NodeType;
  if N.NodeType = 'defProc' then Exit; { nested routine: own scope }
  if (K = 'goto') or (K = 'label') or (K = 'declLabels') then Exit(True);
  for I:= 0 to N.NamedChildCount - 1 do
    if ContainsGotoOrLabel(N.NamedChild(I)) then Exit(True);
end;

/// <summary>Lower-cased text of a bare identifier/statement node, mirroring
/// TCfgBuilder's LowerText helper (used to recognise Exit/Break/Continue by
/// name, since the grammar has no dedicated node kind for them).</summary>
function LowerNodeText(const N: TTSNode; const ASrc: TBytes): string;
begin
  Result:= LowerCase(Trim(NStr(N, ASrc)));
end;

/// <summary>Scans ANode's subtree (stopping at nested defProc boundaries) for
/// escaping control flow that would break if the enclosing statements were
/// moved into a new method: a bare 'Exit' call/identifier, any goto/label,
/// or a 'Break'/'Continue' whose innermost enclosing loop (while/for/foreach/
/// repeat) is NOT itself fully inside ANode (i.e. the loop started before
/// ANode, or ANode ends before the loop does -- either way the break/continue
/// would no longer have a loop to target once extracted). Mirrors
/// TCfgBuilder.EmitStmt's own recognition of 'exit'/'break'/'continue' by
/// lower-cased node text and its loop-context tracking (Loops stack).</summary>
function FindEscapingControlFlow(const ANode: TTSNode; const ASrc: TBytes;  // dl:ok too-many-exit-points@2a64 -- measured 9 Exits (max 5); guard clauses, each refusal exits with its own result -- SLZ-S10 2026-11-22
  ALoopDepthInsideRun: Integer): string;
var I: Integer; K, Txt: string; Ch: TTSNode; InnerDepth: Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  K:= ANode.NodeType;
  if K = 'defProc' then Exit; { nested routine: own scope, not our concern }

  if (K = 'goto') or (K = 'label') or (K = 'declLabels') then
    Exit('selection contains goto/label');

  if (K = 'while') or (K = 'for') or (K = 'foreach') or (K = 'repeat') then
  begin
    { Everything at/under this loop node is now "inside a loop that is fully
      inside the run" -- Break/Continue targeting THIS loop are safe. }
    for I:= 0 to ANode.NamedChildCount - 1 do
    begin
      Result:= FindEscapingControlFlow(ANode.NamedChild(I), ASrc, ALoopDepthInsideRun + 1);
      if Result <> '' then Exit;
    end;
    Exit;
  end;

  if (K = 'statement') or (K = 'exprCall') or (K = 'exprDot') or (K = 'identifier') then
  begin
    Txt:= if K = 'exprCall' then LowerNodeText(ANode.ChildByField('entity'), ASrc) else LowerNodeText(ANode, ASrc);
    if Txt = 'exit' then Exit('selection contains Exit');
    if (Txt = 'break') or (Txt = 'continue') then
    begin
      if ALoopDepthInsideRun <= 0 then
        Exit(Format('selection contains %s that escapes the selection (no enclosing loop inside the selection)', [Txt]));
      Exit; { break/continue targets a loop fully inside the run: safe }
    end;
  end;

  for I:= 0 to ANode.NamedChildCount - 1 do
  begin
    Ch:= ANode.NamedChild(I);
    InnerDepth:= ALoopDepthInsideRun;
    Result:= FindEscapingControlFlow(Ch, ASrc, InnerDepth);
    if Result <> '' then Exit;
  end;
end;

/// <summary>True when any item in AList[AFirst..ALast] (inclusive) is a
/// 'with' node (an Opaque-producing construct per DRagLint.Analysis.Cfg) --
/// Extract Method refuses rather than reason about with-bound names crossing
/// the extraction boundary.</summary>
function RunContainsWith(const AList: TTSNode; AFirst, ALast: Integer): Boolean;
var I: Integer;
begin
  Result:= False;
  for I:= AFirst to ALast do
    if AList.NamedChild(I).NodeType = 'with' then Exit(True);
end;

{ ---------------------------------------------------------------------------
  ResolveExtractSelection
  --------------------------------------------------------------------------- }

function ResolveExtractSelection(const AFile: string; AFromLine, AToLine: Integer;  // dl:ok too-many-exit-points@aad2, cyclomatic-complexity@2976 -- too-many-exit-points: measured 16 Exits (max 5), cyclomatic-complexity: measured 37 (max 30); one walker routine, a split is outside the mechanical SLZ batch -- SLZ-S10 2026-11-22
  out ASel: TExtractSelection; out ARefuse: string): TExtractOutcome;
var
  PF        : TParsedFile;
  Src       : TBytes;
  Procs     : TList<TTSNode>;
  Proc      : TTSNode;
  Cfg       : TCfg;
  StmtList  : TTSNode;
  TargetList: TTSNode;
  TargetListTo: TTSNode;
  CutCompound : Boolean;
  FromByte  : Integer;
  ToByte    : Integer;
  FromLine, ToLine: Integer;
  I         : Integer;
  FirstIdx, LastIdx: Integer;
  CountFrom, CountTo: Integer;
  Ch        : TTSNode;
  Reason    : string;
  OwnerClass: string;
begin
  ASel:= Default(TExtractSelection);
  ARefuse:= '';
  Result:= eoRefused;

  if AFromLine > AToLine then
  begin
    ARefuse:= 'selection range is empty (from-line is after to-line)';
    Exit;
  end;

  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then
  begin
    ARefuse:= 'could not parse file';
    Exit;
  end;
  Src:= PF.Src;

  FromLine:= AFromLine;
  ToLine  := AToLine;
  FromByte:= ByteOfLineStart(Src, FromLine);
  ToByte  := ByteOfLineEnd(Src, ToLine);
  if (FromByte < 0) or (ToByte < 0) then
  begin
    ARefuse:= 'selection range is outside the file';
    Exit;
  end;

  { 1. Find the unique enclosing defProc whose body span contains the WHOLE
    selection (both endpoints); more than one match, at this point, only
    happens for a nested defProc containing both bytes -- pick innermost --
    but if the two endpoints resolve to DIFFERENT innermost procs, the
    selection spans two routines and we refuse. }
  Procs:= TList<TTSNode>.Create;
  try
    CollectEnclosingProcs(FromByte, PF.Tree.RootNode, Procs);
    if Procs.Count = 0 then
    begin
      ARefuse:= 'selection is not inside a single routine';
      Exit;
    end;
    Proc:= InnermostProc(Procs);

    { Verify the END of the selection resolves to the SAME innermost proc;
      otherwise the range spans two (sibling or parent/child) routines. }
    Procs.Clear;
    CollectEnclosingProcs(ToByte, PF.Tree.RootNode, Procs);
    if (Procs.Count = 0) or (not (InnermostProc(Procs) = Proc)) then  // dl:ok nonminimal-bool@e09b -- TTSNode defines = but no <>; the rewritten form fails dcc E2015 -- fixer d8ebefa10 declines -- SLZ-S10 2026-11-22
    begin
      ARefuse:= 'selection is not inside a single routine';
      Exit;
    end;
  finally
    Procs.Free;
  end;

  { 2. Build the CFG; refuse on goto/asm (TCfg.Skipped). }
  Cfg:= TCfgBuilder.Build(Proc, Src);
  try
    Cfg.ComputePreds;
    if Cfg.Skipped then
    begin
      ARefuse:= 'routine uses goto/asm';
      Exit;
    end;
  finally
    Cfg.Free;
  end;
  { Belt-and-braces: TCfgBuilder only inspects the routine body; a goto/label
    anywhere in the routine already sets Skipped, but check explicitly too
    so the reason string is stable even if that invariant ever changes. }
  if ContainsGotoOrLabel(Proc) then
  begin
    ARefuse:= 'routine uses goto/asm';
    Exit;
  end;

  { 3. Flatten the enclosing statement list at the selection's nesting level
    and map [FromLine..ToLine] to a contiguous run of complete statements.
    Line-based (not byte-based): AFromLine/AToLine are whole source lines,
    which typically include leading indentation BEFORE a statement's first
    token, so matching must compare against the statement's line span
    (NLine/NEndLine), not do byte-offset containment against the line's own
    first byte. }
  StmtList:= RoutineBodyList(Proc);
  if StmtList.IsNull or ((StmtList.NodeType <> 'block') and (StmtList.NodeType <> 'statements')) then
  begin
    ARefuse:= 'selection must be whole statements (routine body has no statement list)';
    Exit;
  end;

  { The statement list directly containing the selection is the run's
    nesting level: resolve BOTH endpoints independently (descend from the
    routine's top-level statement list to the deepest list whose own child
    span covers the line -- see LocateStatementList). Refuse when either
    endpoint is unresolvable (a compound statement in the way = the line
    lives at a different nesting level; a simple statement = the selection
    cuts it) or when the two endpoints resolve to DIFFERENT lists (the
    selection starts and ends at different nesting levels). }
  FirstIdx:= -1;
  LastIdx:= -1;
  CutCompound:= False;
  TargetList  := LocateStatementList(StmtList, FromLine, CutCompound);
  TargetListTo:= LocateStatementList(StmtList, ToLine, CutCompound);
  if TargetList.IsNull or TargetListTo.IsNull then
  begin
    ARefuse:= if CutCompound then 'selection crosses nesting levels' else 'selection must be whole statements';
    Exit;
  end;
  if not (TargetList = TargetListTo) then  // dl:ok nonminimal-bool@d7ec -- TTSNode defines = but no <>; the rewritten form fails dcc E2015 -- fixer d8ebefa10 declines -- SLZ-S10 2026-11-22
  begin
    ARefuse:= 'selection crosses nesting levels';
    Exit;
  end;

  { Find FirstIdx/LastIdx within TargetList by line span; the run must be a
    contiguous sub-sequence [FirstIdx..LastIdx] whose combined span covers
    [FromLine..ToLine] (each statement whole, none cut, none skipped outside
    the run's own span). }
  for I:= 0 to TargetList.NamedChildCount - 1 do
  begin
    Ch:= TargetList.NamedChild(I);
    { a comment is a child too, and the statement beside it is the one that counts }
    if ((FirstIdx < 0) or (TargetList.NamedChild(FirstIdx).NodeType = CComment)) and (NLine(Ch) <= FromLine) and (NEndLine(Ch) >= FromLine) then
      FirstIdx:= I;
    if ((LastIdx < 0) or (TargetList.NamedChild(LastIdx).NodeType = CComment)) and (NLine(Ch) <= ToLine) and (NEndLine(Ch) >= ToLine) then
      LastIdx:= I;
  end;

  if (FirstIdx < 0) or (LastIdx < 0) then
  begin
    ARefuse:= 'selection must be whole statements';
    Exit;
  end;
  { `begin` and `end` are children of their block too: a selection from the `begin` line on takes half of the block }
  if IsBlockWord(TargetList.NamedChild(FirstIdx)) or IsBlockWord(TargetList.NamedChild(LastIdx)) then
  begin
    ARefuse:= 'selection must be whole statements (it has the begin or the end of the block they stand in)';
    Exit;
  end;

  { Ambiguity guard: the line-to-statement mapping must be UNIQUE at both
    selection boundaries. With two statements on one line ('a := 1; b := 2;')
    a line-based selection cannot say which of them it means -- the naive
    first-match pick would silently DROP the trailing sibling(s) from the
    run, violating the prime directive (refuse rather than guess). Refuse
    whenever more than one statement in the run's list touches the start
    line or the end line. }
  CountFrom:= 0;
  CountTo:= 0;
  for I:= 0 to TargetList.NamedChildCount - 1 do
  begin
    Ch:= TargetList.NamedChild(I);
    if Ch.NodeType = CComment then Continue;
    if (NLine(Ch) <= FromLine) and (NEndLine(Ch) >= FromLine) then Inc(CountFrom);
    if (NLine(Ch) <= ToLine) and (NEndLine(Ch) >= ToLine) then Inc(CountTo);
  end;
  if (CountFrom > 1) or (CountTo > 1) then
  begin
    ARefuse:= 'multiple statements share a line in the selection';
    Exit;
  end;

  { Verify neither boundary statement is CUT by the selection: the selection
    must start EXACTLY on the first statement's own first line (not a
    continuation line of a multi-line statement) and end EXACTLY on the last
    statement's own last line -- otherwise part of a statement sits outside
    the selected line range even though its span overlaps it. }
  if FromLine <> NLine(TargetList.NamedChild(FirstIdx)) then
  begin
    ARefuse:= 'selection must be whole statements';
    Exit;
  end;
  if ToLine <> NEndLine(TargetList.NamedChild(LastIdx)) then
  begin
    ARefuse:= 'selection must be whole statements';
    Exit;
  end;

  { 4. Scan the run for escaping control flow and with-bound (Opaque) items. }
  if RunContainsWith(TargetList, FirstIdx, LastIdx) then
  begin
    ARefuse:= 'selection references a with-bound name';
    Exit;
  end;
  for I:= FirstIdx to LastIdx do
  begin
    Reason:= FindEscapingControlFlow(TargetList.NamedChild(I), Src, 0);
    if Reason <> '' then
    begin
      ARefuse:= Reason;
      Exit;
    end;
  end;

  { 5. Fill out the selection record. }
  ASel.Proc:= Proc;
  ASel.IsMethod:= TryGetOwnerClass(Proc, Src, OwnerClass);
  ASel.OwnerClass:= OwnerClass;
  ASel.FirstItem:= FirstIdx;
  ASel.LastItem := LastIdx;
  ASel.StartLine:= NLine(TargetList.NamedChild(FirstIdx));
  ASel.StartCol := NCol(TargetList.NamedChild(FirstIdx));
  ASel.EndLine  := NEndLine(TargetList.NamedChild(LastIdx));
  ASel.EndCol   := NEndCol(TargetList.NamedChild(LastIdx));

  ARefuse:= '';
  Result:= eoOK;
end;

{ ---------------------------------------------------------------------------
  ClassifyVars
  --------------------------------------------------------------------------- }

/// <summary>True when ANode's (line, col) span falls within [ASel.StartLine,
/// ASel.StartCol .. ASel.EndLine, ASel.EndCol] (inclusive) -- used to test
/// whether a CFG item "belongs to" the run's AST span. Point-based (not
/// byte-based) to match TExtractSelection's own StartLine/StartCol/EndLine/
/// EndCol fields, which are already the run's authoritative span regardless
/// of how deeply the run's own statement list is nested inside ASel.Proc
/// (see TExtractSelection's remarks on FirstItem/LastItem being local to
/// the run's own list, not a global index).</summary>
function ItemInRunSpan(const N: TTSNode; const ASel: TExtractSelection): Boolean;
var SLine, SCol, ELine, ECol: Integer;
begin
  if N.IsNull then Exit(False);
  SLine:= NLine(N);
  SCol:= NCol(N);
  ELine:= NEndLine(N);
  ECol:= NEndCol(N);
  if (SLine < ASel.StartLine) or ((SLine = ASel.StartLine) and (SCol < ASel.StartCol)) then Exit(False);
  if (ELine > ASel.EndLine) or ((ELine = ASel.EndLine) and (ECol > ASel.EndCol)) then Exit(False);
  Result:= True;
end;

/// <summary>Live-variable bitset at the boundary immediately AFTER the run
/// [ASel.FirstItem..ASel.LastItem] of ASel's enclosing statement list.</summary>
/// <remarks><para><b>CFG-coordinate mapping.</b> ASel.FirstItem/LastItem index
/// the AST statement-list node, not the CFG's (block, item) coordinates that
/// LiveAfterItem/LiveBeforeItem need (see TExtractSelection's remarks), so run
/// items are located by span containment (ItemInRunSpan) instead: a compound
/// tail statement (if/case/loop/try) is never stored as one TCfgItem -- the
/// builder decomposes it into condition/body items spread over several blocks,
/// but all of those sub-items sit inside the compound statement's own span.</para>
/// <para>The run's live-out is the union of liveness over every CONTROL-FLOW
/// EXIT of the run -- each place control passes from a run item to a non-run
/// item: (1) fall-through within one block (the last run item of a block is
/// followed by a non-run item in the same block) -> LiveAfterItem at that
/// coordinate; (2) a block-final run item -> control leaves via the block's
/// successor edges, and each successor that does not lead straight back into
/// the run (its first item is not a run item) contributes its entry liveness:
/// LiveBeforeItem(succ, 0) for non-empty successors, transitive recursion
/// through empty join/follow/header blocks, and the caller-observed boundary
/// (out/var params + Result, mirroring TLiveness.Boundary) at the routine
/// exit. Successors whose first item IS a run item are interior edges (e.g. a
/// condition block feeding its own then/else branches, or a loop back-edge)
/// and contribute nothing -- their own blocks' run tails are separate frontier
/// entries.</para>
/// <para>This is exact for simple tails (one fall-through or one join edge)
/// and for compound tails: every path out of the run crosses exactly one
/// counted exit edge, and INTERIOR liveness (values only used between run
/// items, e.g. branch-local temporaries) is never conflated into the
/// result.</para></remarks>
function LiveOutOfRun(const ASel: TExtractSelection; ACfg: TCfg; AVars: TRoutineVarTable;
  const ASrc: TBytes): TArray<Boolean>;
var
  B, I, J, LastRun: Integer;
  Block: TCfgBlock;
  Visited: TList<Integer>;

  procedure UnionInto(const ABits: TArray<Boolean>);
  var J: Integer;
  begin
    for J:= 0 to High(ABits) do
      if ABits[J] then Result[J]:= True;
  end;

  { Contribution of one run exit edge landing on block AIdx: skip edges that
    lead straight back into the run (first item is a run item -- interior);
    non-empty out-of-run blocks contribute their entry liveness
    (LiveBeforeItem at item 0); empty join/follow/header blocks are traversed
    transitively; the routine exit contributes the caller-observed boundary
    (out/var params + Result), mirroring TLiveness.Boundary. Visited guards
    against cycles and duplicate (idempotent) contributions. }
  procedure AddExitEdge(AIdx: Integer);
  var J: Integer; Blk: TCfgBlock;
  begin
    if (AIdx < 0) or (AIdx >= ACfg.BlockCount) then Exit;
    if Visited.IndexOf(AIdx) >= 0 then Exit;
    Visited.Add(AIdx);
    Blk:= ACfg.Blocks[AIdx];
    if Blk.Items.Count > 0 then
    begin
      if not ItemInRunSpan(Blk.Items[0].Node, ASel) then
        UnionInto(LiveBeforeItem(ACfg, AVars, ASrc, AIdx, 0));
      { else: an interior edge back into the run -- that block's own last
        run item produces its own frontier entry; contribute nothing here }
      Exit;
    end;
    if (AIdx = ACfg.ExitIdx) or (Blk.Succ.Count = 0) then
    begin
      for J:= 0 to AVars.Count - 1 do
        if AVars.Get(J).Kind in [vkParamOut, vkParamVar, vkResult] then
          Result[J]:= True;
      Exit;
    end;
    for var LItem in Blk.Succ do AddExitEdge(LItem);
  end;

begin
  SetLength(Result, AVars.Count);
  for J:= 0 to AVars.Count - 1 do Result[J]:= False;

  Visited:= TList<Integer>.Create;
  try
    for B:= 0 to ACfg.BlockCount - 1 do
    begin
      Block:= ACfg.Blocks[B];
      LastRun:= -1;
      for I:= 0 to Block.Items.Count - 1 do
        if ItemInRunSpan(Block.Items[I].Node, ASel) then LastRun:= I;
      if LastRun < 0 then Continue;
      if LastRun < Block.Items.Count - 1 then
        { fall-through exit within the block: the item after the run's last
          item in this block is outside the run (run items are contiguous) }
        UnionInto(LiveAfterItem(ACfg, AVars, ASrc, B, LastRun))
      else
        { the run item ends its block: control leaves via successor edges }
        for var LItem in Block.Succ do AddExitEdge(LItem);
    end;
  finally
    Visited.Free;
  end;
end;

/// <summary>The control variables, in small letters, of the `for` loops around the run.</summary>
procedure CollectLoopVars(const ANode: TTSNode; const ASel: TExtractSelection; const ASrc: TBytes; AVarNames: TStringList);
begin
  if ANode.IsNull or (NLine(ANode) > ASel.StartLine) or (NEndLine(ANode) < ASel.EndLine) then Exit;
  if (ANode.NodeType = 'for') or (ANode.NodeType = 'foreach') then
  begin
    var Head: TTSNode:= ANode.ChildByField(if ANode.NodeType = 'for' then 'start' else 'iterator');
    var Name: TMatch:= TNameRegEx.Match(NStr(Head, ASrc), '^\s*(?:var\s+)?&?(\w+)', [roIgnoreCase]);
    if Name.Success then AVarNames.Add(LowerCase(Name.Groups[1].Value));
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do CollectLoopVars(ANode.NamedChild(I), ASel, ASrc, AVarNames);
end;

/// <summary>Whether the run stands inside ANode, an `if` or a loop around it: a probe of the whole statement would read the run too.</summary>
function HoldsRun(const ANode: TTSNode; const ASel: TExtractSelection): Boolean;
begin
  Result:= (NLine(ANode) < ASel.StartLine) and (NEndLine(ANode) >= ASel.EndLine);
end;

/// <summary>True when AIdx (a var-table index) is referenced -- read OR
/// written, whole-var or partial -- anywhere in ANode's subtree OUTSIDE the
/// run's own span (ASel). Used to verify an Internal candidate is genuinely
/// local to the extracted run before declaring it a new-method local (and,
/// in Task 4 synthesis, before DELETING its declaration from the enclosing
/// routine): if the routine still uses it elsewhere, it cannot be dropped
/// from the enclosing routine's scope.</summary>
/// <remarks>Call with ANode = ASel.Proc (the whole enclosing routine).
/// Declaration-site identifiers are NOT counted as reads: the routine's
/// header (declProc/declArgs) and var sections (declVars) are skipped
/// entirely, so a var's own `var t: Integer;` / parameter declaration does
/// not register as a "use outside the run" -- only executable statement
/// occurrences do. Nested defProc subtrees are also skipped (their own
/// scope). The recursion therefore descends only into the routine body.</remarks>
function VarUsedOutsideRun(const ANode: TTSNode; const ASel: TExtractSelection;  // dl:ok too-many-exit-points@8e59 -- measured 6 Exits (max 5); guard clauses, each refusal exits with its own result -- SLZ-S10 2026-11-22
  const ASrc: TBytes; AVars: TRoutineVarTable; AIdx: Integer): Boolean;
var
  I: Integer;
  Reads, CallDefs: TList<Integer>;
  Tgt: Integer;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  { Skip a NESTED routine (own scope) -- but NOT the root ASel.Proc itself,
    which is a defProc we must scan. Skip declaration sections entirely so a
    var's own declaration identifier never counts as a read (see remarks). }
  if (ANode.NodeType = 'defProc') and (not (ANode = ASel.Proc)) then Exit;  // dl:ok nonminimal-bool@5ab6 -- TTSNode defines = but no <>; the rewritten form fails dcc E2015 -- fixer d8ebefa10 declines -- SLZ-S10 2026-11-22
  if (ANode.NodeType = 'declProc') or (ANode.NodeType = 'declVars')
    or (ANode.NodeType = 'declArgs') then Exit;

  { NOTE: the node-kind list below is a "test this node directly" filter (which
    nodes get their own AssignmentTargetIndex/CollectReadsAndCallDefs probe) --
    it does NOT restrict the recursion: children of EVERY node are still walked
    at the bottom of this function, so nothing is skipped, some subtrees are
    merely probed redundantly (idempotent for a boolean any-use test). }
  if (ANode.NodeType = 'assignment') or (ANode.NodeType = 'statement')
    or (ANode.NodeType = 'exprCall') or (ANode.NodeType = 'exprDot')
    or (ANode.NodeType = 'identifier') or (ANode.NodeType = 'if') or (ANode.NodeType = 'ifElse')
    or (ANode.NodeType = 'case') or (ANode.NodeType = 'while') or (ANode.NodeType = 'for')
    or (ANode.NodeType = 'foreach') or (ANode.NodeType = 'repeat') or (ANode.NodeType = 'try')
    or (ANode.NodeType = 'with') or (ANode.NodeType = 'raise') then
  begin
    if not (ItemInRunSpan(ANode, ASel) or HoldsRun(ANode, ASel)) then
    begin
      Reads:= TList<Integer>.Create;
      CallDefs:= TList<Integer>.Create;
      try
        if ANode.NodeType = 'assignment' then
        begin
          Tgt:= AssignmentTargetIndex(ANode, ASrc, AVars);
          if Tgt = AIdx then Exit(True);
          CollectReadsAndCallDefs(ANode.ChildByField('rhs'), ASrc, AVars, Reads, CallDefs);
          if Tgt < 0 then
            CollectReadsAndCallDefs(ANode.ChildByField('lhs'), ASrc, AVars, Reads, CallDefs);
        end
        else
          CollectReadsAndCallDefs(ANode, ASrc, AVars, Reads, CallDefs);
        if (Reads.IndexOf(AIdx) >= 0) or (CallDefs.IndexOf(AIdx) >= 0) then Exit(True);
      finally
        Reads.Free;
        CallDefs.Free;
      end;
      { fall through to recurse into children below for compound statements,
        whose own condition/entity was just checked above but whose nested
        body statements are separate items not covered by CollectReadsAndCallDefs
        (which does not descend into nested 'block'/'statements' bodies -- it
        is only ever called on a single item's own node in the rest of the
        codebase). }
    end;
  end;

  for I:= 0 to ANode.NamedChildCount - 1 do
    if VarUsedOutsideRun(ANode.NamedChild(I), ASel, ASrc, AVars, AIdx) then Exit(True);
end;

class function TExtractMethodRefactoring.ClassifyVars(const ASel: TExtractSelection; ACfg: TCfg;  // dl:ok too-many-exit-points@05fc -- measured 6 Exits (max 5); guard clauses, each refusal exits with its own result -- SLZ-S10 2026-11-22
  AVars: TRoutineVarTable; const ASrc: TBytes): TExtractVars;
var
  StmtList: TTSNode;
  CutCompound: Boolean;
  I, Idx: Integer;
  Defs, Inputs, Internals, Outputs: TList<Integer>;
  LoopVars: TStringList;
  MustDef: TArray<Boolean>;
  LiveOut: TArray<Boolean>;
  V: TRoutineVar;

  { Collect AExpr's reads + call-defs against the current MUST-defined state:
    a read of a var not must-defined yet within the run is upward-exposed ->
    Inputs (first-use order). A call-def (var/out-capable argument) is both a
    possible read of the current value (the callee may only partially update
    it) and a def. Mirrors TLiveness / ApplyItemBackward's use of
    CollectReadsAndCallDefs. }
  procedure CollectExprUses(const AExpr: TTSNode; var AMust: TArray<Boolean>);
  var R, C: TList<Integer>; Ix: Integer;
  begin
    if AExpr.IsNull then Exit;
    R:= TList<Integer>.Create;
    C:= TList<Integer>.Create;
    try
      CollectReadsAndCallDefs(AExpr, ASrc, AVars, R, C);
      for var Elem in R do
      begin
        Ix:= Elem;
        if (not AMust[Ix]) and (Inputs.IndexOf(Ix) < 0) then Inputs.Add(Ix);
      end;
      for var LItem in C do
      begin
        Ix:= LItem;  // dl:ok index-possibly-out-of-range@b5d6 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: Ix is a routine-variable index returned by CollectReadsAndCallDefs and AMust is the MustDef array sized to the same variable table (SetLength(MustDef, AVars.Count)), so every Ix is in range
        if (not AMust[Ix]) and (Inputs.IndexOf(Ix) < 0) then Inputs.Add(Ix);
        if (AVars.Get(Ix).Kind = vkParamConst) or LoopVars.Contains(AVars.Get(Ix).Name) then Continue; { the compiler lets no call change these }
        if Defs.IndexOf(Ix) < 0 then Defs.Add(Ix);
        AMust[Ix]:= True;
      end;
    finally
      R.Free;
      C.Free;
    end;
  end;

  { Process one run statement in execution order, tracking MUST-defined vars
    (assigned on every path so far within the run). Branch bodies evolve
    COPIES of the state; ifElse merges by intersection; a loop body may run
    zero times so its defs never become must-defs. MAY-defs (every whole-var
    assignment target + call-def anywhere in the run) always accumulate into
    Defs -- they are the Output/Internal candidates. Node kinds and child
    fields mirror TCfgBuilder.EmitStmt exactly (grounding rule). Under-
    approximating must-defs is always SAFE here: it can only add spurious
    Inputs (an extra value param never changes behaviour) or trigger the
    conditionally-assigned refuse (refuse rather than guess). }
  procedure ProcessStmt(const AStmt: TTSNode; var AMust: TArray<Boolean>);  // dl:ok too-many-exit-points@d66e, cyclomatic-complexity@a426, cognitive-complexity@1e56 -- too-many-exit-points: measured 10 Exits (max 5), cyclomatic-complexity: measured 43 (max 30), cognitive-complexity: measured 76 (max 65); one walker routine, a split is outside the mechanical SLZ batch -- SLZ-S10 2026-11-22
  var
    K: string;
    J, IterIdx: Integer;
    Tgt: Integer;
    MThen, MElse, MBranch: TArray<Boolean>;
    StartN, BodyN, TryN, FinN, IterN: TTSNode;
    SeenFinally: Boolean;
  begin
    if AStmt.IsNull then Exit;
    K:= AStmt.NodeType;

    if (K = 'block') or (K = 'statements') then
    begin
      for J:= 0 to AStmt.NamedChildCount - 1 do
        ProcessStmt(AStmt.NamedChild(J), AMust);
      Exit;
    end;

    if K = 'assignment' then
    begin
      Tgt:= AssignmentTargetIndex(AStmt, ASrc, AVars);
      CollectExprUses(AStmt.ChildByField('rhs'), AMust);
      if Tgt < 0 then
        CollectExprUses(AStmt.ChildByField('lhs'), AMust) { partial write reads its base }
      else
      begin
        if Defs.IndexOf(Tgt) < 0 then Defs.Add(Tgt);
        AMust[Tgt]:= True;
      end;
      Exit;
    end;

    if (K = 'if') or (K = 'ifElse') then
    begin
      CollectExprUses(AStmt.ChildByField('condition'), AMust);
      MThen:= Copy(AMust);
      ProcessStmt(AStmt.ChildByField('then'), MThen);
      if K = 'ifElse' then
      begin
        MElse:= Copy(AMust);
        ProcessStmt(AStmt.ChildByField('else'), MElse);
        if not IsElseOfCase(AStmt) then
          for J:= 0 to High(AMust) do AMust[J]:= MThen[J] and MElse[J];
      end;
      { plain if: the skip path leaves AMust unchanged }
      Exit;
    end;

    if K = 'case' then
    begin
      { selector = first named child that is not a caseCase (mirrors EmitStmt) }
      for J:= 0 to AStmt.NamedChildCount - 1 do
        if AStmt.NamedChild(J).NodeType <> 'caseCase' then
        begin
          CollectExprUses(AStmt.NamedChild(J), AMust);
          Break;
        end;
      for J:= 0 to AStmt.NamedChildCount - 1 do
        if AStmt.NamedChild(J).NodeType = 'caseCase' then
        begin
          MBranch:= Copy(AMust);
          ProcessStmt(AStmt.NamedChild(J).ChildByField('body'), MBranch);
        end;
      { the no-match fall-through path leaves AMust unchanged }
      Exit;
    end;

    if K = 'while' then
    begin
      CollectExprUses(AStmt.ChildByField('condition'), AMust);
      MBranch:= Copy(AMust);
      ProcessStmt(AStmt.ChildByField('body'), MBranch); { may run zero times }
      Exit;
    end;

    if K = 'for' then
    begin
      { the start assignment always executes; the remaining non-start,
        non-body named children are the bound expression(s) -> reads }
      StartN:= AStmt.ChildByField('start');
      BodyN := AStmt.ChildByField('body');
      ProcessStmt(StartN, AMust);
      for J:= 0 to AStmt.NamedChildCount - 1 do
        if (not (AStmt.NamedChild(J) = StartN)) and (not (AStmt.NamedChild(J) = BodyN)) then  // dl:ok nonminimal-bool@7f5b -- TTSNode defines = but no <>; the rewritten form fails dcc E2015 -- fixer d8ebefa10 declines -- SLZ-S10 2026-11-22
          CollectExprUses(AStmt.NamedChild(J), AMust);
      MBranch:= Copy(AMust);
      ProcessStmt(BodyN, MBranch); { may run zero times }
      Exit;
    end;

    if K = 'foreach' then
    begin
      CollectExprUses(AStmt.ChildByField('iterable'), AMust);
      { `for var X in` -> the iterator is a varAssignDef; use its identifier
        child (mirrors EmitStmt) }
      IterN:= AStmt.ChildByField('iterator');
      if (not IterN.IsNull) and (IterN.NodeType = 'varAssignDef') then
        for J:= 0 to IterN.NamedChildCount - 1 do
          if IterN.NamedChild(J).NodeType = 'identifier' then
          begin
            IterN:= IterN.NamedChild(J);
            Break;
          end;
      IterIdx:= -1;
      if not IterN.IsNull then IterIdx:= AVars.IndexOf(LowerNodeText(IterN, ASrc));
      if (IterIdx >= 0) and (Defs.IndexOf(IterIdx) < 0) then
        Defs.Add(IterIdx); { may-def only: the loop may not run at all }
      MBranch:= Copy(AMust);
      if IterIdx >= 0 then MBranch[IterIdx]:= True; { defined on entry to each iteration }
      ProcessStmt(AStmt.ChildByField('body'), MBranch);
      Exit;
    end;

    if K = 'repeat' then
    begin
      { the body always runs at least once, but may contain Break/Continue
        (allowed when the loop is fully inside the run), so conservatively
        treat its defs as may-only; the until-condition is evaluated against
        the PRE-loop state for upward-exposure (over-approximates Inputs --
        a spurious extra value param never changes behaviour) }
      MBranch:= Copy(AMust);
      ProcessStmt(AStmt.ChildByField('body'), MBranch);
      MBranch:= Copy(AMust);
      CollectExprUses(AStmt.ChildByField('condition'), MBranch);
      Exit;
    end;

    if K = 'try' then
    begin
      TryN:= AStmt.ChildByField('try');
      { the grammar labels the kFinally token itself with the 'finally'
        field; scan for the first non-kEnd child after kFinally to get the
        finally body -- mirrors TCfgBuilder.EmitStmt }
      FinN:= Default(TTSNode);
      SeenFinally:= False;
      for J:= 0 to AStmt.NamedChildCount - 1 do
        if AStmt.NamedChild(J).NodeType = 'kFinally' then SeenFinally:= True
        else if SeenFinally and (AStmt.NamedChild(J).NodeType <> 'kEnd') then
        begin
          FinN:= AStmt.NamedChild(J);
          Break;
        end;
      if FinN.IsNull then
      begin
        { try-except: downstream code runs after EITHER the body or a
          handler; conservative merge = keep only the pre-try must-state }
        MBranch:= Copy(AMust);
        ProcessStmt(TryN, MBranch);
        for J:= 0 to AStmt.NamedChildCount - 1 do
          if AStmt.NamedChild(J).NodeType = 'exceptionHandler' then
          begin
            MBranch:= Copy(AMust);
            ProcessStmt(AStmt.NamedChild(J).ChildByField('body'), MBranch);
          end
          else if (AStmt.NamedChild(J).NodeType = 'statements') and (J > 0) then
          begin
            MBranch:= Copy(AMust);
            ProcessStmt(AStmt.NamedChild(J), MBranch);
          end;
      end
      else
      begin
        { try-finally: code after the try only runs when the try body
          completed normally (an exception propagates out of the routine),
          so the body's must-defs hold downstream, and the finally always
          runs -- mirrors the CFG builder's normal-completion-only edge }
        ProcessStmt(TryN, AMust);
        ProcessStmt(FinN, AMust);
      end;
      Exit;
    end;

    { default: simple statement / expression statement / raise / call --
      exactly what TLiveness's non-assignment transfer sees ('with' cannot
      reach here: Task 2 refuses any run containing one) }
    CollectExprUses(AStmt, AMust);
  end;

begin
  Result:= Default(TExtractVars);
  Result.OutputIdx:= -1;

  { ASel.FirstItem/LastItem index the run's own containing statement list --
    NOT necessarily ASel.Proc's top-level body list, since the run may be
    nested inside if/while/etc. Re-derive the same list ResolveExtractSelection
    found, by re-running its own descent (LocateStatementList) from the
    routine's top-level body down to ASel.StartLine; CutCompound is unused
    here (Task 2 already proved this line resolves cleanly). }
  CutCompound:= False;
  StmtList:= LocateStatementList(RoutineBodyList(ASel.Proc), ASel.StartLine, CutCompound);
  if StmtList.IsNull then
  begin
    Result.Refuse:= 'internal error: could not re-locate run statement list';
    Exit;
  end;

  Defs:= TList<Integer>.Create;
  Inputs:= TList<Integer>.Create;
  Internals:= TList<Integer>.Create;
  Outputs:= TList<Integer>.Create;
  LoopVars:= TStringList.Create;
  try
    CollectLoopVars(RoutineBodyList(ASel.Proc), ASel, ASrc, LoopVars);
    SetLength(MustDef, AVars.Count);
    for I:= 0 to AVars.Count - 1 do MustDef[I]:= False;

    { ----- pass 1: MAY-defs + upward-exposed uses (a read of a var not
      MUST-defined yet within the run -> Inputs, in first-use order),
      recursing through compound statements with per-branch must-def state
      (see ProcessStmt). Read-then-define per-statement order mirrors
      ApplyItemBackward / the split-variable forward sweep. }
    for I:= ASel.FirstItem to ASel.LastItem do
      ProcessStmt(StmtList.NamedChild(I), MustDef);

    { ----- pass 2: live-out + Outputs = Defs INTERSECT live-out ----- }
    LiveOut:= LiveOutOfRun(ASel, ACfg, AVars, ASrc);
    for var Item in Defs do
      if LiveOut[Item] then Outputs.Add(Item);

    if Outputs.Count >= 2 then
    begin
      Result.Refuse:= Format('%d values escape the selection (only a single Result is supported)', [Outputs.Count]);
      Exit;
    end;

    if Outputs.Count = 1 then
    begin
      { the single escaping var must be assigned on EVERY path through the
        run: a conditionally-assigned escape needs pass-through in/out
        semantics (on the unassigned path the caller's old value survives)
        that v1's single-Result synthesis does not express -- refuse rather
        than guess }
      if not MustDef[Outputs[0]] then
      begin
        Result.Refuse:= Format('conditionally assigned variable "%s" escapes the selection (assigned on only some paths)',
          [AVars.Get(Outputs[0]).Display]);
        Exit;
      end;
      Result.OutputIdx:= Outputs[0];
      Result.OutputIsInput:= Inputs.IndexOf(Outputs[0]) >= 0;
    end;

    { ----- Internals = Defs minus Inputs minus the Output var, verified
      unused outside the run ----- }
    for Idx in Defs do
    begin
      if Idx = Result.OutputIdx then Continue;
      if Inputs.IndexOf(Idx) >= 0 then Continue;
      if VarUsedOutsideRun(ASel.Proc, ASel, ASrc, AVars, Idx) then
      begin
        Result.Refuse:= Format('local "%s" is used outside the selection', [AVars.Get(Idx).Display]);
        Exit;
      end;
      Internals.Add(Idx);
    end;

    { ----- type check: every Input and the Output must have a known type ----- }
    for var LItem in Inputs do
    begin
      V:= AVars.Get(LItem);
      if Trim(V.TypeText) = '' then
      begin
        Result.Refuse:= Format('unknown type for "%s" (cannot synthesize a parameter)', [V.Display]);
        Exit;
      end;
    end;
    if Result.OutputIdx >= 0 then
    begin
      V:= AVars.Get(Result.OutputIdx);
      if Trim(V.TypeText) = '' then
      begin
        Result.Refuse:= Format('unknown type for "%s" (cannot synthesize a return type)', [V.Display]);
        Exit;
      end;
    end;

    Result.Inputs:= Inputs.ToArray;
    Result.Internals:= Internals.ToArray;
    Result.Refuse:= '';
  finally
    Defs.Free;
    Inputs.Free;
    Internals.Free;
    Outputs.Free;
    LoopVars.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  Task 4 synthesis helpers
  --------------------------------------------------------------------------- }

/// <summary>The class, record or helper that AOwner names, or a null node when none is declared here.</summary>
/// <param name="AOwner">The owner as an implementation header writes it: `TOuter.TInner`, `TBag&lt;T&gt;`.</param>
/// <remarks>A part of the path is looked for inside the type before it only, so two nested types of one name are told apart;
/// type parameters are not compared.</remarks>
function FindDeclClass(const ARoot: TTSNode; const AOwner: string; const ASrc: TBytes): TTSNode;

  { `<...>` taken out, also a nested one. }
  function WithoutTypeParams(const AText: string): string;
  const
    CInnerTypeParams = '<[^<>]*>';
  begin
    Result:= AText;
    while TNameRegEx.IsMatch(Result, CInnerTypeParams) do Result:= TNameRegEx.Replace(Result, CInnerTypeParams, '');
    Result:= Trim(Result);
  end;

  function BodyIn(const N: TTSNode): TTSNode;
  begin
    Result:= Default(TTSNode);
    if N.IsNull or (N.NodeType = 'declClass') or (N.NodeType = 'declHelper') then Exit(N);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      Result:= BodyIn(N.NamedChild(I));
      if not Result.IsNull then Exit;
    end;
  end;

  { The body of the type AName declared under N; a type of another name is not entered. }
  function TypeIn(const N: TTSNode; const AName: string): TTSNode;
  begin
    Result:= Default(TTSNode);
    if N.IsNull then Exit;
    if N.NodeType = 'declType' then
    begin
      var NameN: TTSNode:= N.ChildByField('name');
      if (not NameN.IsNull) and SameText(WithoutTypeParams(NStr(NameN, ASrc)), AName) then Result:= BodyIn(N.ChildByField('type'));
      Exit;
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      Result:= TypeIn(N.NamedChild(I), AName);
      if not Result.IsNull then Exit;
    end;
  end;

begin
  Result:= ARoot;
  for var Part: string in WithoutTypeParams(AOwner).Split(['.']) do Result:= TypeIn(Result, Trim(Part));
end;

/// <summary>Line of the `end` of ADeclClass when a private section can be put before it, or -1: the `end` shares its line,
/// or the record has a variant part, which has to stay last.</summary>
function EndLineForNewSection(const ADeclClass: TTSNode; const ASrc: TBytes): Integer;

  function HasVariantPart(const N: TTSNode): Boolean;
  begin
    if N.NodeType = 'declVariant' then Exit(True);
    Result:= False;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if HasVariantPart(N.NamedChild(I)) then Exit(True);
  end;

begin
  Result:= -1;
  if ADeclClass.IsNull or HasVariantPart(ADeclClass) then Exit;
  var Text: TArray<string>:= NStr(ADeclClass, ASrc).Split([#10]);
  if (Length(Text) > 1) and SameText(Trim(Text[High(Text)]), 'end') then Result:= NEndLine(ADeclClass);
end;
/// <summary>1-based end line of the FIRST `private` (or `strict private`)
/// `declSection` of ADeclClass -- the line after which a new method
/// declaration should be inserted -- or -1 when the class has no private
/// section. A `declSection`'s visibility is carried by a leading kPrivate
/// token child (optionally preceded by kStrict), exactly as
/// DRagLint.Parser.Delphi13's VisibilityOfSection reads it.</summary>
function PrivateSectionEndLine(const ADeclClass: TTSNode): Integer;
var I, J: Integer; Sec, Kw: TTSNode; IsPrivate: Boolean;
begin
  Result:= -1;
  if ADeclClass.IsNull then Exit;
  for I:= 0 to ADeclClass.NamedChildCount - 1 do
  begin
    Sec:= ADeclClass.NamedChild(I);
    if Sec.NodeType <> 'declSection' then Continue;
    IsPrivate:= False;
    for J:= 0 to Sec.NamedChildCount - 1 do
    begin
      Kw:= Sec.NamedChild(J);
      if Kw.NodeType = 'kPrivate' then IsPrivate:= True
      else if Kw.NodeType = 'kStrict' then { keep scanning; strict private still counts }
      else Break; { past the visibility keyword(s), into members }
    end;
    if IsPrivate then Result:= NEndLine(Sec); { the last one: the types and constants of the class stand above it }
  end;
end;

/// <summary>True when ADeclClass already declares a member (field, method, or
/// property identifier) whose bare name equals AName (case-insensitive) --
/// used to refuse an Extract Method whose new name would collide with an
/// existing class member. Scans direct `declProc`/`declField`/`declProp`
/// members and those inside every `declSection`, taking each member's leading
/// identifier as its name (mirrors the parser's member walk).</summary>
function ClassHasMemberNamed(const ADeclClass: TTSNode; const AName: string; const ASrc: TBytes): Boolean;

  function MemberName(const AMember: TTSNode): string;
  var I: Integer; C: TTSNode;
  begin
    Result:= '';
    for I:= 0 to AMember.NamedChildCount - 1 do
    begin
      C:= AMember.NamedChild(I);
      if C.NodeType = 'identifier' then Exit(Trim(NStr(C, ASrc)));
    end;
  end;

  function ScanMembers(const AContainer: TTSNode): Boolean;
  var I: Integer; M: TTSNode;
  begin
    Result:= False;
    for I:= 0 to AContainer.NamedChildCount - 1 do
    begin
      M:= AContainer.NamedChild(I);
      if (M.NodeType = 'declProc') or (M.NodeType = 'declField') or (M.NodeType = 'declProp') then
      begin
        if SameText(MemberName(M), AName) then Exit(True);
      end
      else if (M.NodeType = 'declSection') and (ScanMembers(M)) then Exit(True);
    end;
  end;

begin
  Result:= False;
  if ADeclClass.IsNull then Exit;
  Result:= ScanMembers(ADeclClass);
end;

/// <summary>True when the implementation section already declares a free
/// routine (defProc/declProc) whose bare name equals AName (case-insensitive),
/// so a new free procedure of that name would collide. Bare name = the
/// identifier header child (a qualified genericDot header is a method, never a
/// free routine, so it is ignored here).</summary>
function UnitHasFreeRoutineNamed(const ARoot: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  Hit: Boolean;

  procedure Walk(const N: TTSNode);
  var I: Integer; Hdr, NameN: TTSNode;
  begin
    if N.IsNull or Hit then Exit;
    if (N.NodeType = 'defProc') or (N.NodeType = 'declProc') then
    begin
      Hdr:= if N.NodeType = 'defProc' then N.ChildByField('header') else N;
      if not Hdr.IsNull then
      begin
        NameN:= Hdr.ChildByField('name');
        if (not NameN.IsNull) and (NameN.NodeType = 'identifier')
          and SameText(Trim(NStr(NameN, ASrc)), AName) then
        begin
          Hit:= True;
          Exit;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      Walk(N.NamedChild(I));
      if Hit then Exit;
    end;
  end;

begin
  Hit:= False;
  Walk(ARoot);
  Result:= Hit;
end;

/// <summary>Semicolon-separated parameter list from AVars for the given
/// var-table AIndices, in order, COALESCING consecutive parameters that share
/// an identical declared type into one `n1, n2: Type` group (idiomatic Delphi,
/// e.g. `a, b: Integer`). Names are the var-table Display spellings (the
/// caller's own case, so a variable `Total` stays `Total` in the new parameter list). Types come from TRoutineVar.TypeText (already
/// validated non-empty by ClassifyVars).</summary>
function ParamListText(AVars: TRoutineVarTable; const AIndices: TArray<Integer>): string;
var
  V: TRoutineVar;
  Names, GroupType: string;
begin
  Result:= '';
  Names:= '';
  GroupType:= '';
  for var LItem in AIndices do
  begin
    V:= AVars.Get(LItem);
    if (Names <> '') and (not SameText(V.TypeText, GroupType)) then
    begin
      if Result <> '' then Result:= Result + '; ';  // dl:ok concat-in-loop@eae2 -- loop runs over one routine's params/lines (tens of items); O(n^2) is immaterial -- SLZ-S10 2026-11-22
      Result:= Result + Names + ': ' + GroupType;
      Names:= '';
    end;
    if Names = '' then GroupType:= V.TypeText
    else Names:= Names + ', ';  // dl:ok concat-in-loop@7285 -- loop runs over one routine's params/lines (tens of items); O(n^2) is immaterial -- SLZ-S10 2026-11-22
    Names:= Names + V.Display;  // dl:ok concat-in-loop@ff8c -- loop runs over one routine's params/lines (tens of items); O(n^2) is immaterial -- SLZ-S10 2026-11-22
  end;
  if Names <> '' then
  begin
    if Result <> '' then Result:= Result + '; ';
    Result:= Result + Names + ': ' + GroupType;
  end;
end;

/// <summary>Comma-joined argument list (bare var names) from AVars for the
/// given var-table AIndices, in order -- the call site's actual arguments.</summary>
function ArgListText(AVars: TRoutineVarTable; const AIndices: TArray<Integer>): string;
var I: Integer;
begin
  Result:= '';
  for I:= 0 to High(AIndices) do
  begin
    if I > 0 then Result:= Result + ', ';  // dl:ok concat-in-loop@5a3c -- loop runs over one routine's params/lines (tens of items); O(n^2) is immaterial -- SLZ-S10 2026-11-22
    Result:= Result + AVars.Get(AIndices[I]).Display;  // dl:ok concat-in-loop@8a0a -- loop runs over one routine's params/lines (tens of items); O(n^2) is immaterial -- SLZ-S10 2026-11-22
  end;
end;

/// <summary>The sole identifier-name of a `declVar` node, or '' when the
/// declaration lists more than one name (`x, y: T`). A `declVar` is a run of
/// identifier children terminated by the ':' before the 'type' field; the
/// declaration is single-name iff exactly one identifier child precedes the
/// type. Extract Method only deletes single-name declarations (splitting a
/// shared `x, y: T` line safely is out of v1 scope).</summary>
function SoleDeclVarName(const ADeclVar: TTSNode; const ASrc: TBytes): string;
var
  I, IdCount, TypeStart: Integer;
  C, TypeN: TTSNode;
  LastId: TTSNode;
begin
  Result:= '';
  if ADeclVar.IsNull then Exit;
  TypeN:= ADeclVar.ChildByField('type');
  TypeStart:= if TypeN.IsNull then MaxInt else Integer(TypeN.StartByte);
  IdCount:= 0;
  LastId:= Default(TTSNode);
  for I:= 0 to ADeclVar.NamedChildCount - 1 do
  begin
    C:= ADeclVar.NamedChild(I);
    if (C.NodeType = 'identifier') and (Integer(C.StartByte) < TypeStart) then
    begin
      Inc(IdCount);
      LastId:= C;
    end;
  end;
  if IdCount = 1 then Result:= LowerCase(Trim(NStr(LastId, ASrc)));
end;

/// <summary>Emits tekDeleteLines edits removing every moved Internal var's
/// declaration from ASel.Proc's `var` section(s), and (when a `declVars` node
/// is left with no surviving `declVar`) its now-orphaned `var` keyword line
/// too. Refuses (returns False, sets ARefuse) when an Internal to move shares
/// a multi-name `declVar` line (`x, y: T`) that cannot be split without
/// rewriting the line -- never corrupt a shared declaration. Returns True with
/// no error when there is nothing to delete.</summary>
function EmitInternalDeletions(const ASel: TExtractSelection; AVars: TRoutineVarTable;
  const ACV: TExtractVars; const ASrc: TBytes; const AFile: string;
  AEdits: TList<TTextEdit>; out ARefuse: string): Boolean;
var
  J, K: Integer;
  ToMove: TList<Integer>;
  DeclVarsList: TList<TTSNode>;
  DV, KwVar, Child, Member: TTSNode;
  MemberName: string;
  E: TTextEdit;
  AnyKept, AnyDeleted: Boolean;
  KwLine: Integer;

  procedure CollectDeclVars(const N: TTSNode);
  var X: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then
    begin
      { only the routine's OWN var sections -- do not descend into nested
        routines (they carry their own defProc, skip after the root) }
      if not (N = ASel.Proc) then Exit;  // dl:ok nonminimal-bool@d15e -- TTSNode defines = but no <>; the rewritten form fails dcc E2015 -- fixer d8ebefa10 declines -- SLZ-S10 2026-11-22
    end;
    if N.NodeType = 'declVars' then DeclVarsList.Add(N);
    for X:= 0 to N.NamedChildCount - 1 do CollectDeclVars(N.NamedChild(X));
  end;

begin
  Result:= True;
  ARefuse:= '';
  if Length(ACV.Internals) = 0 then Exit;

  ToMove:= TList<Integer>.Create;
  DeclVarsList:= TList<TTSNode>.Create;
  try
    for var Item in ACV.Internals do ToMove.Add(Item);
    CollectDeclVars(ASel.Proc);

    for DV in DeclVarsList do
    begin
      KwVar:= Default(TTSNode);
      AnyKept:= False;
      AnyDeleted:= False;
      for J:= 0 to DV.NamedChildCount - 1 do
      begin
        Member:= DV.NamedChild(J);
        if Member.NodeType = 'kVar' then begin KwVar:= Member;
        Continue; end;
        if Member.NodeType <> 'declVar' then Continue;
        MemberName:= SoleDeclVarName(Member, ASrc);
        { is this declVar one of the internals we must move? }
        K:= -1;
        if MemberName <> '' then K:= ToMove.IndexOf(AVars.IndexOf(MemberName));
        { A multi-name declVar (MemberName='') that contains an internal to
          move cannot be split safely -> refuse. Detect by checking whether any
          to-move var's declaration line equals this declVar's line. }
        if MemberName = '' then
        begin
          for var M: Integer:= 0 to ToMove.Count - 1 do
          begin
            var VV: TRoutineVar:= AVars.Get(ToMove[M]);
            if (VV.DeclLine >= NLine(Member)) and (VV.DeclLine <= NEndLine(Member)) then  // dl:ok manual-inrange@144c -- fixer d8ebefa10 declines this site; a hand InRange rewrite (plus System.Math in uses) is deferred -- SLZ-S10 2026-11-22
            begin
              ARefuse:= Format('local "%s" shares a multi-variable declaration line that cannot be split', [VV.Display]);
              Exit(False);
            end;
          end;
          AnyKept:= True;
          Continue;
        end;
        if K >= 0 then
        begin
          E:= Default(TTextEdit);
          E.FilePath:= AFile;
          E.Kind:= tekDeleteLines;
          E.Line:= NLine(Member);
          E.EndLine:= NEndLine(Member);
          AEdits.Add(E);
          AnyDeleted:= True;
        end
        else
          AnyKept:= True;
      end;

      { orphaned `var` keyword: no surviving declVar in this section. Delete the
        kVar line ONLY when it is on its own line (not already removed as part
        of a deleted declVar that shared its line, e.g. `var t: Integer;`). }
      if AnyDeleted and (not AnyKept) and (not KwVar.IsNull) then
      begin
        KwLine:= NLine(KwVar);
        { was the kVar line already covered by a deleted declVar on the same line? }
        var Covered: Boolean:= False;
        for J:= 0 to DV.NamedChildCount - 1 do
        begin
          Child:= DV.NamedChild(J);
          if (Child.NodeType = 'declVar') and (NLine(Child) = KwLine) then
          begin Covered:= True;
          Break; end;
        end;
        if not Covered then
        begin
          E:= Default(TTextEdit);
          E.FilePath:= AFile;
          E.Kind:= tekDeleteLines;
          E.Line:= KwLine;
          E.EndLine:= KwLine;
          AEdits.Add(E);
        end;
      end;
    end;
  finally
    ToMove.Free;
    DeclVarsList.Free;
  end;
end;

/// <summary>The lower-case names in ANode; the member after a dot is left out.</summary>
procedure CollectNames(const ANode: TTSNode; const ASrc: TBytes; AFromByte, AToByte: Integer; ANames: TDictionary<string, Boolean>);
begin
  if ANode.IsNull or (Integer(ANode.EndByte) <= AFromByte) or (Integer(ANode.StartByte) >= AToByte) then Exit;
  if (ANode.NodeType = 'identifier') and (Integer(ANode.StartByte) >= AFromByte) then
    ANames.AddOrSetValue(LowerCase(WithoutNameEscape(NStr(ANode, ASrc))), True);
  var Last: Integer:= ANode.NamedChildCount - 1;
  if (ANode.NodeType = 'exprDot') or (ANode.NodeType = 'genericDot') then Dec(Last);
  for var I: Integer:= 0 to Last do CollectNames(ANode.NamedChild(I), ASrc, AFromByte, AToByte, ANames);
end;

/// <summary>Whether the bytes AFromByte..AToByte hold an `inherited`.</summary>
function HoldsInherited(const ANode: TTSNode; AFromByte, AToByte: Integer): Boolean;
begin
  if ANode.IsNull or (Integer(ANode.EndByte) <= AFromByte) or (Integer(ANode.StartByte) >= AToByte) then Exit(False);
  if (ANode.NodeType = 'kInherited') or ((ANode.NodeType = 'inherited') and (Integer(ANode.StartByte) >= AFromByte)) then Exit(True);
  for var I: Integer:= 0 to ANode.ChildCount - 1 do
    if HoldsInherited(ANode.Child(I), AFromByte, AToByte) then Exit(True);
  Result:= False;
end;

/// <summary>Whether the bytes AFromByte..AToByte hold a `raise;` whose exception handler stands outside them.</summary>
function HoldsBareRaise(const ANode: TTSNode; AFromByte, AToByte: Integer): Boolean;
begin
  if ANode.IsNull or (Integer(ANode.EndByte) <= AFromByte) or (Integer(ANode.StartByte) >= AToByte) then Exit(False);
  var Whole: Boolean:= Integer(ANode.StartByte) >= AFromByte;
  if Whole and (ANode.NodeType = 'raise') then Exit(ANode.NamedChildCount <= 1); { the word itself is a child }
  var HasHandler: Boolean:= False;
  for var I: Integer:= 0 to ANode.ChildCount - 1 do HasHandler:= HasHandler or (Whole and (ANode.Child(I).NodeType = 'kExcept'));
  if HasHandler then Exit(False);
  for var I: Integer:= 0 to ANode.ChildCount - 1 do
    if HoldsBareRaise(ANode.Child(I), AFromByte, AToByte) then Exit(True);
  Result:= False;
end;

/// <summary>The names of the constants, types and routines that AProc declares for itself.</summary>
procedure CollectOwnNames(const AProc: TTSNode; const ASrc: TBytes; ANames: TDictionary<string, Boolean>);
begin
  for var I: Integer:= 0 to AProc.NamedChildCount - 1 do
  begin
    var Part: TTSNode:= AProc.NamedChild(I);
    if Part.NodeType = 'defProc' then
      ANames.AddOrSetValue(LowerCase(NStr(Part.ChildByField('header').ChildByField('name'), ASrc)), True)
    else if (Part.NodeType = 'declConsts') or (Part.NodeType = 'declTypes') then
      for var J: Integer:= 0 to Part.NamedChildCount - 1 do
      begin
        var NameN: TTSNode:= Part.NamedChild(J).ChildByField('name');
        if not NameN.IsNull then ANames.AddOrSetValue(LowerCase(NStr(NameN, ASrc)), True);
      end;
  end;
end;

/// <summary>The inline variables that ANode declares outside a nested routine or an anonymous method: name and place.</summary>
procedure CollectInlineNames(const ANode: TTSNode; const ASrc: TBytes; ANames: TList<TPair<string, Integer>>);
begin
  if ANode.IsNull or (ANode.NodeType = 'lambda') then Exit;
  if (ANode.NodeType = 'varDef') or (ANode.NodeType = 'varAssignDef') then
    for var J: Integer:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(J).NodeType = 'identifier' then
      begin
        ANames.Add(TPair<string, Integer>.Create(LowerCase(NStr(ANode.NamedChild(J), ASrc)), Integer(ANode.NamedChild(J).StartByte)));
        Break;
      end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if ANode.NamedChild(I).NodeType <> 'defProc' then CollectInlineNames(ANode.NamedChild(I), ASrc, ANames);
end;

/// <summary>Whether the type class or record ADeclClass declares AProc `static`; a class method of a record or a helper always is.</summary>
function IsStaticMethod(const AProc, ADeclClass: TTSNode; const ASrc: TBytes): Boolean;
const
  DIRECTIVE = '(?:\s*(?:overload|inline|cdecl|stdcall|register|pascal|safecall|winapi)\s*;)*';
begin
  var Text: string:= NStr(ADeclClass, ASrc);
  if TNameRegEx.IsMatch(Text, '^\s*(?:packed\s+)?(?:record\b|class\s+helper\b)', [roIgnoreCase]) then Exit(True);
  var FullName: string:= NStr(AProc.ChildByField('header').ChildByField('name'), ASrc);
  var Name: string:= FullName.Substring(FullName.LastIndexOf('.') + 1).Trim;
  Result:= TNameRegEx.IsMatch(Text, '\bclass\s+(?:function|procedure)\s+' + TNameRegEx.Escape(Name) + '\b\s*(?:\([^)]*\))?[^;]*;' +
    DIRECTIVE + '\s*static\b', [roIgnoreCase]);
end;

/// <summary>Whether the text opens a conditional that it does not close, or has a branch of one that is open above it.</summary>
function CutsConditional(const AText: string): Boolean;
begin
  var Depth: Integer:= 0;
  for var Hit: TMatch in TNameRegEx.Matches(AText, '(?:\{|\(\*)\$(IF|IFDEF|IFNDEF|IFOPT|ELSE|ELSEIF|ENDIF|IFEND)\b', [roIgnoreCase]) do
    if MatchText(Hit.Groups[1].Value, ['ENDIF', 'IFEND']) then
    begin
      Dec(Depth);
      if Depth < 0 then Exit(True);
    end
    else if not StartsText('ELSE', Hit.Groups[1].Value) then Inc(Depth)
    else if Depth = 0 then Exit(True);
  Result:= Depth <> 0;
end;

/// <summary>What of the enclosing routine the selection needs and a new routine cannot have; '' when nothing.</summary>
function RoutineScopeFault(const ASel: TExtractSelection; const ADeclClass: TTSNode; AVars: TRoutineVarTable; const ACV: TExtractVars; const ASrc: TBytes): string;  // dl:ok too-many-exit-points@9fd0 -- guard clauses, each refusal exits with its own text
const
  NO_NAME = '^\s*(?:packed\b|array\s*(?:\[|of\b)|set\s+of\b|record\b|class\b|file\b|reference\s+to\b|procedure\b|function\b|\^|\(|string\s*\[|[^<(]*\.\.)';
  OPEN_ARRAY = '^\s*array\s+of\b';
begin
  Result:= '';
  if TNameRegEx.IsMatch(NStr(ASel.Proc.ChildByField('header'), ASrc), '^[^(:;]*>\s*(?:[(:;]|$)') then
    Exit('the routine has type parameters of its own, and a new routine would not know them');
  var FirstByte: Integer:= ByteOfLineStart(ASrc, ASel.StartLine);
  var LastByte: Integer:= ByteOfLineEnd(ASrc, ASel.EndLine);
  if CutsConditional(TEncoding.UTF8.GetString(ASrc, FirstByte, LastByte - FirstByte)) then
    Exit('the selection has one part of a conditional ({$IFDEF} .. {$ENDIF}) and not the other');
  if OpenConditionals(TEncoding.UTF8.GetString(ASrc, ASel.Proc.StartByte, FirstByte - Integer(ASel.Proc.StartByte))) > 0 then
    Exit('the selection stands inside a conditional ({$IFDEF} .. {$ENDIF}), and the new routine would stand outside it');
  var Values: TArray<Integer>:= ACV.Inputs;
  if ACV.OutputIdx >= 0 then Values:= Values + [ACV.OutputIdx];
  for var Idx: Integer in Values do
  begin
    var V: TRoutineVar:= AVars.Get(Idx);
    if SameText(V.Display, RESULT_NAME) and ((Idx <> ACV.OutputIdx) or ACV.OutputIsInput) then
      Exit('the selection reads Result, and a new routine has a Result of its own');
    var OpenParam: Boolean:= (V.Kind <> vkLocal) and (Idx <> ACV.OutputIdx) and TNameRegEx.IsMatch(V.TypeText, OPEN_ARRAY, [roIgnoreCase]);
    if not OpenParam and TNameRegEx.IsMatch(V.TypeText, NO_NAME, [roIgnoreCase]) then
      Exit(Format('the type of "%s" has no name (%s), so no parameter or result can have it', [V.Display, V.TypeText]));
  end;
  var Used: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Later: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Own: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Inlines: TList<TPair<string, Integer>>:= TList<TPair<string, Integer>>.Create;
  try
    CollectNames(ASel.Proc, ASrc, FirstByte, LastByte, Used);
    if HoldsBareRaise(ASel.Proc, FirstByte, LastByte) then
      Exit('the selection has a "raise;" of the exception handler around it');
    if HoldsInherited(ASel.Proc, FirstByte, LastByte) then
      Exit('the selection calls inherited, and in a new method that is another call');
    if NStr(ASel.Proc.ChildByField('header'), ASrc).TrimLeft.StartsWith('constructor', True) then
      for var Hit: TMatch in TNameRegEx.Matches(NStr(ADeclClass, ASrc) + ' constructor Create', '\bconstructor\s+(\w+)', [roIgnoreCase]) do
        if Used.ContainsKey(LowerCase(Hit.Groups[1].Value)) then
          Exit(Format('the selection calls the constructor %s on the object itself, which only a constructor can do', [Hit.Groups[1].Value]));
    for var Idx: Integer in Values + ACV.Internals do
      for var Word: TMatch in TNameRegEx.Matches(AVars.Get(Idx).TypeText, '\w+', []) do Used.AddOrSetValue(LowerCase(Word.Value), True);
    CollectOwnNames(ASel.Proc, ASrc, Own);
    for var Name: string in Own.Keys do
      if Used.ContainsKey(Name) then
        Exit(Format('the selection uses "%s", which the routine declares for itself', [Name]));
    var CutCompound: Boolean:= False;
    var List: TTSNode:= LocateStatementList(RoutineBodyList(ASel.Proc), ASel.StartLine, CutCompound);
    CollectNames(List, ASrc, LastByte, Integer(List.EndByte), Later);
    CollectInlineNames(RoutineBodyList(ASel.Proc), ASrc, Inlines);
    for var Item: TPair<string, Integer> in Inlines do
      if InRange(Item.Value, FirstByte, LastByte) then
      begin
        if Later.ContainsKey(Item.Key) then
          Exit(Format('the selection declares the variable "%s", and the lines below it use it', [Item.Key]));
      end
      else if (Item.Value < FirstByte) and Used.ContainsKey(Item.Key) and (AVars.IndexOf(Item.Key) < 0) then
        Exit(Format('the selection uses the inline variable "%s" of the routine', [Item.Key]));
  finally
    Inlines.Free;
    Own.Free;
    Later.Free;
    Used.Free;
  end;
end;

{ 2.13: the include files that the routine takes in. The tree has only the directive, so the text of each is read here: one that names
  a variable of the selection could set it before, or need it after, the lines that move. A variable that goes in and comes back is safe. }
function IncludeFault(const ASel: TExtractSelection; AVars: TRoutineVarTable; const ACV: TExtractVars; const ASrc: TBytes; const AFolder: string): string;
const
  UNKNOWN = 'the routine takes in the include file %s, and what that text does with its variables is not known';
begin
  Result:= '';
  var FirstByte: Integer:= ByteOfLineStart(ASrc, ASel.StartLine);
  var LastByte: Integer:= ByteOfLineEnd(ASrc, ASel.EndLine);
  var ProcByte: Integer:= Integer(ASel.Proc.StartByte);
  var ProcLine: Integer:= TEncoding.UTF8.GetString(ASrc, 0, ProcByte).CountChar(#10) + 1;
  var BodyLine: Integer:= TEncoding.UTF8.GetString(ASrc, 0, Integer(RoutineBodyList(ASel.Proc).StartByte)).CountChar(#10) + 1;
  var Used: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    CollectNames(ASel.Proc, ASrc, FirstByte, LastByte, Used);
    for var Taken: TPair<Integer, string> in IncludesIn(TEncoding.UTF8.GetString(ASrc, ProcByte, Integer(ASel.Proc.EndByte) - ProcByte)) do
    begin
      var Line: Integer:= ProcLine + Taken.Key - 1;
      if InRange(Line, ASel.StartLine, ASel.EndLine) then Exit(Format('the selection takes in the include file %s', [Taken.Value]));
      var Path: string:= AFolder + Taken.Value;
      if (Line < BodyLine) or Taken.Value.Contains('*') or not TFile.Exists(Path) then Exit(Format(UNKNOWN, [Taken.Value]));
      var Text: string:= ReadSourceFileText(Path);
      if (FirstIncludeIn(Text) > 0) or TNameRegEx.IsMatch(BlankedCode(Text), '\b(?:var|const)\b', [roIgnoreCase]) then
        Exit(Format(UNKNOWN, [Taken.Value]));
      for var Word: TMatch in TNameRegEx.Matches(BlankedCode(Text), '\w+', []) do
      begin
        var Name: string:= LowerCase(Word.Value);
        var Idx: Integer:= AVars.IndexOf(Name);
        if (Idx >= 0) and Used.ContainsKey(Name) and not (ACV.OutputIsInput and (Idx = ACV.OutputIdx)) then
          Exit(Format('the include file %s of the routine uses "%s", which the selection uses too', [Taken.Value, AVars.Get(Idx).Display]));
      end;
    end;
  finally
    Used.Free;
  end;
end;

{ A type in the heading of the new method that the interface section does not see; '' when there is none. }
function HeadingFault(const AStore: ISymbolStore; const ADeclClass: TTSNode; AVars: TRoutineVarTable; const ACV: TExtractVars; const ASrc: TBytes): string;
begin
  var Source: string:= TEncoding.UTF8.GetString(ASrc);
  if TNameRegEx.IsMatch(BlankedCode(TEncoding.UTF8.GetString(ASrc, 0, ADeclClass.StartByte)), '^\s*implementation\b', [roIgnoreCase, roMultiLine]) then Exit('');
  var Types: TArray<string>:= nil;
  for var Idx: Integer in ACV.Inputs do Types:= Types + [AVars.Get(Idx).TypeText];
  if ACV.OutputIdx >= 0 then Types:= Types + [AVars.Get(ACV.OutputIdx).TypeText];
  Result:= HiddenInInterface(AStore, Source, Types);
end;

class function TExtractMethodRefactoring.Build(const AFile: string; AFromLine, AToLine: Integer;  // dl:ok too-many-locals@a387, too-many-exit-points@53ce -- REVIEWED 2026-12-27 INT29: now too-many-locals 27, more branches of the same kind, the reason stands; too-many-locals: measured 26 locals (max 25), too-many-exit-points: measured 9 Exits (max 5); one walker routine, a split is outside the mechanical SLZ batch -- SLZ-S10 2026-11-22
  const ANewName: string; out ARefuse: string; const AStore: ISymbolStore): TArray<TTextEdit>;
var
  Sel     : TExtractSelection;
  PF      : TParsedFile;
  Src     : TBytes;
  Vars    : TRoutineVarTable;
  Cfg     : TCfg;
  CV      : TExtractVars;
  Edits   : TList<TTextEdit>;
  E       : TTextEdit;
  SrcText : string;
  Lines   : TArray<string>;
  Indent  : string;
  CallText: string;
  SigBody : string;   { unqualified `name(params): type;` -- class declaration }
  SigHead : string;   { implementation header (SigBody, qualified for a method) }
  ProcText: string;
  Locals  : TList<Integer>;
  IsFunc  : Boolean;
  OutName : string;
  OutType : string;
  CRLF    : string;
  DeclClass  : TTSNode;
  PrivEndLine: Integer;
  NewSection : Boolean;
  ImplInsertLine: Integer;
  BodyLine : Integer;
  V        : TRoutineVar;

  { Append one internal/local var decl line to ProcText's var block. }
  procedure AddLocalDecl(AIdx: Integer);
  var LV: TRoutineVar;
  begin
    LV:= Vars.Get(AIdx);
    ProcText:= ProcText + '  ' + LV.Display + ': ' + LV.TypeText + ';' + CRLF;
  end;

begin
  Result:= nil;
  CRLF:= #13#10;

  if ResolveExtractSelection(AFile, AFromLine, AToLine, Sel, ARefuse) = eoRefused then Exit;

  { Name-safety: a reserved word can never be a routine name; a collision with
    an existing member (method path) or free routine (free-routine path) would
    shadow/redeclare. Reuse TRenameRefactoring.IsReservedWord (pure, store-free)
    for the reserved-word half of ConflictReason's logic, and an AST scan of
    the target scope for the sibling-collision half. Refuse rather than guess. }
  if TRenameRefactoring.IsReservedWord(ANewName) then
  begin
    ARefuse:= Format('"%s" is a reserved word', [ANewName]);
    Exit;
  end;
  ARefuse:= DelphiNameFault(ANewName);
  if ARefuse <> '' then Exit;

  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then begin ARefuse:= 'could not parse file';
  Exit; end;
  Src:= PF.Src;

  Vars:= TRoutineVarTable.Build(Sel.Proc, Src);
  Cfg := TCfgBuilder.Build(Sel.Proc, Src);
  Edits := TList<TTextEdit>.Create;
  Locals:= TList<Integer>.Create;
  try
    Cfg.ComputePreds;

    CV:= ClassifyVars(Sel, Cfg, Vars, Src);
    if CV.Refuse <> '' then begin ARefuse:= CV.Refuse;
    Result:= nil;
    Exit; end;

    { ----- collision check in the target scope ----- }
    if Sel.IsMethod then
    begin
      DeclClass:= FindDeclClass(PF.Tree.RootNode, Sel.OwnerClass, Src);
      if DeclClass.IsNull then
      begin
        ARefuse:= Format('could not find the declaration of class "%s"', [Sel.OwnerClass]);
        Exit;
      end;
      if ClassHasMemberNamed(DeclClass, ANewName, Src) then
      begin
        ARefuse:= Format('a symbol named "%s" already exists in the same scope', [ANewName]);
        Exit;
      end;
      PrivEndLine:= PrivateSectionEndLine(DeclClass);
      NewSection := PrivEndLine < 0;
      if NewSection then PrivEndLine:= EndLineForNewSection(DeclClass, Src) - 1;
      if PrivEndLine < 0 then
      begin
        ARefuse:= Format('"%s" has no private section, and none can be added at its end, to hold the new method declaration', [Sel.OwnerClass]);
        Exit;
      end;
    end
    else
    begin
      DeclClass:= Default(TTSNode);
      PrivEndLine:= -1;
      NewSection := False;
      if UnitHasFreeRoutineNamed(PF.Tree.RootNode, ANewName, Src) then
      begin
        ARefuse:= Format('a symbol named "%s" already exists in the same scope', [ANewName]);
        Exit;
      end;
    end;

    var FirstByte: Integer:= ByteOfLineStart(Src, Sel.StartLine);
    var LastByte: Integer:= ByteOfLineEnd(Src, Sel.EndLine);
    ARefuse:= RoutineScopeFault(Sel, DeclClass, Vars, CV, Src);
    if ARefuse = '' then ARefuse:= IncludeFault(Sel, Vars, CV, Src, ExtractFilePath(AFile));
    if (ARefuse = '') and Sel.IsMethod then ARefuse:= HeadingFault(AStore, DeclClass, Vars, CV, Src);
    if ARefuse <> '' then Exit;
    var ClassWord: string:= '';
    var StaticWord: string:= '';
    if Sel.IsMethod and NStr(Sel.Proc.ChildByField('header'), Src).TrimLeft.StartsWith('class', True) then
    begin
      ClassWord:= 'class ';
      if IsStaticMethod(Sel.Proc, DeclClass, Src) then StaticWord:= ' static;';
    end;

    { ----- signature shape ----- }
    IsFunc := CV.OutputIdx >= 0;
    OutName:= '';
    OutType:= '';
    if IsFunc then
    begin
      V:= Vars.Get(CV.OutputIdx);
      OutName:= V.Display;
      OutType:= V.TypeText;
    end;

    { The new method's locals = the classified Internals, PLUS the output var
      when it is a local (not also an input): an in+out var is a value
      parameter (assignable in Delphi), so it needs no local declaration. }
    for var Internal: Integer in CV.Internals do
      if not InRange(Vars.Get(Internal).ScopeStart, FirstByte, LastByte) then Locals.Add(Internal); { an inline one brings its declaration along }
    if IsFunc and (not CV.OutputIsInput) and not SameText(OutName, RESULT_NAME) then Locals.Add(CV.OutputIdx);

    { ----- signature header text ----- SigBody is the unqualified declaration
      (used verbatim in the class private section); SigHead is the
      implementation header, which for a method prepends the `Owner.` qualifier
      after the procedure/function keyword. }
    SigBody:= ANewName;
    if Length(CV.Inputs) > 0 then
      SigBody:= SigBody + '(' + ParamListText(Vars, CV.Inputs) + ')';
    if IsFunc then SigBody:= SigBody + ': ' + OutType;
    SigBody:= SigBody + ';';

    SigHead:= ClassWord + (if IsFunc then 'function ' else 'procedure ');
    if Sel.IsMethod then SigHead:= SigHead + Sel.OwnerClass + '.';
    SigHead:= SigHead + SigBody;

    SigBody:= ClassWord + (if IsFunc then 'function ' else 'procedure ') + SigBody + StaticWord;

    { ----- body lines (verbatim source of the run) ----- }
    SrcText:= TEncoding.UTF8.GetString(Src); { the parsed bytes are UTF-8 whatever the file is }
    Lines  := SrcText.Replace(#13#10, #10).Split([#10]);

    { ----- full new-method text ----- }
    ProcText:= SigHead + CRLF;
    if Locals.Count > 0 then
    begin
      ProcText:= ProcText + 'var' + CRLF;
      for var LItem in Locals do AddLocalDecl(LItem);
    end;
    ProcText:= ProcText + 'begin' + CRLF;
    for BodyLine:= Sel.StartLine to Sel.EndLine do
      if InRange(BodyLine, 1, Length(Lines)) then
        ProcText:= ProcText + Lines[BodyLine - 1] + CRLF;
    if IsFunc and not SameText(OutName, RESULT_NAME) then ProcText:= ProcText + '  Result := ' + OutName + ';' + CRLF;
    ProcText:= ProcText + 'end;';

    { ----- call site text (replaces the run) ----- }
    Indent:= StringOfChar(' ', Sel.StartCol - 1);
    CallText:= Indent + ANewName;
    if Length(CV.Inputs) > 0 then CallText:= CallText + '(' + ArgListText(Vars, CV.Inputs) + ')';
    CallText:= CallText + ';';
    if IsFunc then CallText:= Indent + OutName + ' := ' + ANewName +
      '(' + ArgListText(Vars, CV.Inputs) + ');';

    { ===== emit edits ===== }

    { (1) replace the run with the call: delete the run's lines, insert the
      call line where the run began (after the line before it). }
    E:= Default(TTextEdit);
    E.FilePath:= AFile;
    E.Kind:= tekInsertLines;
    E.Line:= Sel.StartLine - 1;
    E.Text:= CallText;
    Edits.Add(E);

    E:= Default(TTextEdit);
    E.FilePath:= AFile;
    E.Kind:= tekDeleteLines;
    E.Line:= Sel.StartLine;
    E.EndLine:= Sel.EndLine;
    Edits.Add(E);

    { (2) insert the new method implementation. Method: after the enclosing
      routine's end; (a leading blank line separates it). Free routine:
      immediately before the enclosing routine (a trailing blank line
      separates it), so the new proc is genuinely declared BEFORE its
      caller. }
    E:= Default(TTextEdit);
    E.FilePath:= AFile;
    E.Kind:= tekInsertLines;
    if Sel.IsMethod then
    begin
      ImplInsertLine:= NEndLine(Sel.Proc);
      E.Line:= ImplInsertLine;
      E.Text:= CRLF + ProcText;
    end
    else
    begin
      ImplInsertLine:= NLine(Sel.Proc) - 1;
      E.Line:= ImplInsertLine;
      E.Text:= ProcText + CRLF;
    end;
    Edits.Add(E);

    { (3) method path: insert the new method's declaration into the class
      private section (after its last member line). }
    if Sel.IsMethod then
    begin
      E:= Default(TTextEdit);
      E.FilePath:= AFile;
      E.Kind:= tekInsertLines;
      E.Line:= PrivEndLine;
      E.Text:= (if NewSection then '  private' + CRLF else '') + '    ' + SigBody;
      Edits.Add(E);
    end;

    { (4) delete each moved Internal's declaration from the enclosing routine.
      Only whole single-var `declVar` lines are removed; a var sharing a
      `declVar` line with other names is refused earlier only if it is an
      Internal we must move -- guard here and refuse rather than corrupt a
      shared declaration line. If deleting the sole declaration empties the
      `var` section, delete the `var` keyword line too. }
    if not EmitInternalDeletions(Sel, Vars, CV, Src, AFile, Edits, ARefuse) then
    begin
      Result:= nil;
      Exit;
    end;

    Result:= Edits.ToArray;
    ARefuse:= '';
  finally
    Edits.Free;
    Locals.Free;
    Cfg.Free;
    Vars.Free;
  end;
end;

class function TExtractMethodRefactoring.RenderDryRun(const AEdits: TArray<TTextEdit>): string;
begin
  Result:= TTextEditApplier.RenderDryRun(AEdits);
end;

{ ---------------------------------------------------------------------------
  Compile-gate project of a gated fixer (1.52 GATE2)
  --------------------------------------------------------------------------- }

{ True when pText (a .dproj / .dpr / .dpk) names the unit file pFileName after a path separator or a quote. }
function ProjectTextNamesUnit(const pText, pFileName: string): Boolean;
begin
  var T:= pText.ToLower;
  var N:= pFileName.ToLower;
  Result:= T.Contains('\' + N) or T.Contains('/' + N) or T.Contains('''' + N) or T.Contains('"' + N);
end;

{ True when the .dproj pDproj, or its .dpr / .dpk, names pFileName. An unreadable project file raises (the verb
  then ends before anything is written). }
function ProjectNamesUnit(const pDproj, pFileName: string): Boolean;
begin
  Result:= False;
  for var F in [pDproj, ChangeFileExt(pDproj, '.dpr'), ChangeFileExt(pDproj, '.dpk')] do
    if TFile.Exists(F) and ProjectTextNamesUnit(TSourceFile.ReadAllText(F), pFileName) then Exit(True);
end;

{ The nearest .dproj naming pFile, walking up from its folder to the root. '' when none; pAmbiguousDir = the first
  folder holding two or more. }
function NearestProjectOf(const pFile: string; out pAmbiguousDir: string): string;
begin
  Result:= '';
  pAmbiguousDir:= '';
  var Name:= ExtractFileName(pFile);
  var Dir:= ExtractFilePath(ExpandFileName(pFile));
  while Dir <> '' do
  begin
    var Hits: TArray<string>:= [];
    if TDirectory.Exists(Dir) then
      for var P in TDirectory.GetFiles(Dir, '*.dproj') do
        if ProjectNamesUnit(P, Name) then Hits:= Hits + [P];
    if Length(Hits) = 1 then Exit(Hits[0]);
    if Length(Hits) > 1 then
    begin
      pAmbiguousDir:= Dir;
      Exit;
    end;
    { 2.4 LINTCFGCWD24: one root rule for every walk (a UNC share root used to step on to '\\server\' and '\') }
    Dir:= ParentDirOrEmpty(Dir);
  end;
end;

{ The project a DB at its proper place belongs to: <dir>\_D-RAG\<base>.sqlite -> an existing <dir>\<base>.dproj. }
function DbOwnProject(const pDbPath: string): string;
begin
  Result:= '';
  if pDbPath = '' then Exit;
  var DbDir:= ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(pDbPath)));
  if not SameText(ExtractFileName(DbDir), '_D-RAG') then Exit;
  var Sibling:= TPath.Combine(ExtractFilePath(DbDir), ChangeFileExt(ExtractFileName(pDbPath), '.dproj'));
  if TFile.Exists(Sibling) then Result:= Sibling;
end;

function ResolveFixerGate(const pVerb, pProject, pDbPath, pFile: string; pNoCompileGate: Boolean;
  out pGateProject, pMessage: string): TFixerGateVerdict;
begin
  pGateProject:= '';
  if pNoCompileGate then
  begin
    pMessage:= pVerb + ': note: --no-compile-gate: written without a build';
    Exit(fgvUnbuilt);
  end;
  var How:= '--project';
  var Ambiguous:= '';
  pGateProject:= pProject;
  if pGateProject = '' then
  begin
    pGateProject:= DbOwnProject(pDbPath);
    How:= 'the database''s project';
  end;
  if (pGateProject = '') and (pFile <> '') then
  begin
    pGateProject:= NearestProjectOf(pFile, Ambiguous);
    How:= 'the project that names ' + ExtractFileName(pFile);
  end;
  if pGateProject = '' then
  begin
    var Why:= if Ambiguous <> '' then 'more than one project in ' + Ambiguous + ' names ' + ExtractFileName(pFile)
      else 'no project builds ' + pFile;
    pMessage:= Format('REFUSED (%s): %s --apply: %s -- pass --project <X.dproj>, or --no-compile-gate to write unbuilt; nothing written',
      [CFixerGateNoProject, pVerb, Why]);
    Exit(fgvRefused);
  end;
  pMessage:= Format('%s: note: --apply writes through the compile gate of %s (%s; --no-compile-gate writes unbuilt)',
    [pVerb, ExtractFileName(pGateProject), How]);
  Result:= fgvGated;
end;

end.
