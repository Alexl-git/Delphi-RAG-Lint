unit DRagLint.Lint.Autofix;

{ The autofix registry: which lint rules carry a fix, which of those fixes are
  opt-in, risky or single-fix-only, and the builder that turns findings into
  TTextEdit records. Moved verbatim out of DRagLint.CLI (autofix wave lane A0,
  2026-10-27) so a lane that adds a fix never edits CLI.pas: the CLI keeps only
  the call sites. }

interface

uses
  System.Classes
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Refactor.TextEdit
  ;

const
  /// <summary>Why a fix was declined whole (lane IATOM): `--fix --json`
  /// decline_reason and the text summary's "N declined (...)".</summary>
  DECLINE_STALE_REASON = 'an edit of the fix no longer matches the file';

type
  /// <summary>A per-FINDING fixer: the edits that fix AFinding.</summary>
  /// <param name="AFinding"><!-- drag-lint:auto type -->const TLintFinding</param>
  /// <param name="ALines"><!-- drag-lint:auto type -->TStringList</param>
  /// <returns><!-- drag-lint:auto type -->TArray&lt;TTextEdit&gt;</returns>
  /// <remarks>
  /// ALines is the finding's file as the builder read it (shared,
  /// cached per file -- never free or modify it). Return no edits to decline
  /// (the finding then counts as not fixed). Set ExpectText on every edit so a
  /// file that changed under the finding is skipped, not corrupted.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.Autofix.pas), DRagLint.Lint.Autofix.RegisterFixer (DRagLint.Lint.Autofix.pas), DRagLint.Lint.Autofix.RegisterSidecarFixer (DRagLint.Lint.Autofix.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFindingFixer = reference to function(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;

  /// <summary>A per-FILE fixer: the edits for every finding of its rule in APath
  /// (the unused-local shape -- several findings share one edit).</summary>
  /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
  /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
  /// <param name="AFixed"><!-- drag-lint:auto type -->out Integer</param>
  /// <returns><!-- drag-lint:auto type -->TArray&lt;TTextEdit&gt;</returns>
  /// <remarks>
  /// AFindings is the whole batch; the fixer picks its own rule's rows
  /// in APath. AFixed returns how many findings the edits fix.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.Autofix.pas), DRagLint.Lint.Autofix.RegisterFileFixer (DRagLint.Lint.Autofix.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFileFixer = reference to function(const APath: string; const AFindings: TArray<TLintFinding>; out AFixed: Integer): TArray<TTextEdit>;

/// <summary>Is ARuleId a rule with a registered autofix?</summary>
/// <param name="ARuleId">A lint rule id; compared case-insensitively.</param>
/// <returns>True for every id in FIXABLE_RULE_IDS.</returns>
/// <remarks>
/// The single source of truth for `rules --json`.fixable, the
/// `--fix --json` row's `fixable` and what the fix verbs attempt.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explain.GatherFacts (DRagLint.CLI.Explain.pas), DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FixEditedKeys (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ResolveFixTiers (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Lint.Autofix.Fixers, DRagLint.Lint.Autofix.IsLegacyFixRule, DRagLint.Lint.RuleCatalog.IsSidecarFixRule, System.Generics.Collections.TDictionary.ContainsKey</para>
/// <para>Returns: IsLegacyFixRule(ARuleId) or Fixers.ContainsKey(ARuleId) or IsSidecarFixRule(ARuleId, Risky)</para>
/// <seealso cref="DRagLint.Lint.Autofix.Fixers"/>
/// <seealso cref="DRagLint.Lint.Autofix.IsLegacyFixRule"/>
/// <seealso cref="DRagLint.Lint.RuleCatalog.IsSidecarFixRule"/>
/// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsFixableRule(const ARuleId: string): Boolean;

/// <summary>Is ARuleId one of the store-backed NAMING fixes (a rename of the
/// declaration and every use the index knows about)?</summary>
/// <param name="ARuleId">A lint rule id; compared case-insensitively.</param>
/// <returns>True for the ids in NAMING_FIX_RULE_IDS.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FixPossibleCommand (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.UnfixedReason (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: False</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsNamingFixRule(const ARuleId: string): Boolean;


/// <summary>True iff the rule's registered fix is behaviour-CHANGING (not merely
/// a redundant-code cleanup).</summary>
/// <param name="ARuleId">A lint rule id; compared case-insensitively.</param>
/// <returns>True for the ids in RISKY_FIX_RULE_IDS.</returns>
/// <remarks>
/// Such fixes are still applied, but callers surface a 'risky' flag so
/// a human/AI reviews before trusting a batch apply.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Lint.Autofix.Fixers, DRagLint.Lint.RuleCatalog.IsSidecarFixRule, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.SameText/2</para>
/// <para>Returns: IsSidecarFixRule(ARuleId, B) and B</para>
/// <seealso cref="DRagLint.Lint.Autofix.Fixers"/>
/// <seealso cref="DRagLint.Lint.RuleCatalog.IsSidecarFixRule"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRiskyFixRule(const ARuleId: string): Boolean;

/// <summary>True iff the rule's registered fix is SINGLE-FIX-ONLY: applied for a
/// single targeted finding but excluded from the blanket batch.</summary>
/// <param name="ARuleId">A lint rule id; compared case-insensitively.</param>
/// <returns>True for the ids in SINGLE_FIX_ONLY_RULE_IDS (today missing-doc).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: False</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsSingleFixOnlyRule(const ARuleId: string): Boolean;

/// <summary>Builds the pure-text quick-fix edits for the subset of AFindings whose
/// rule has a registered autofix.</summary>
/// <param name="AFindings">The findings to fix; rules without a fix are skipped.</param>
/// <param name="AFixableCount">Out: how many findings produced a fix.</param>
/// <returns>The edits, unordered; TTextEditApplier orders and applies them.</returns>
/// <remarks>
/// Store-backed fixes (doc-drift, missing-doc, the naming renames,
/// raise-bare-exception) are NOT built here -- see the implementation comment.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits, DRagLint.Lint.Autofix.BuildAutofixEdits.AddReplaceEdit, DRagLint.Lint.Autofix.BuildAutofixEdits.ColumnsHold, DRagLint.Lint.Autofix.BuildAutofixEdits.LinesFor, DRagLint.Lint.Autofix.BuildAutofixEdits.NamesGo, DRagLint.Lint.Autofix.DeclTypeOf, DRagLint.Lint.Autofix.DeleteStatement (+64 more)</para>
/// <para>Complexity: 166 (cyclomatic, outer body), 578 lines (full implementation)</para>
/// <para>Mutates: AFixableCount (out)</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
/// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits"/>
/// <seealso cref="DRagLint.Lint.Autofix.BuildAutofixEdits.AddReplaceEdit"/>
/// <seealso cref="DRagLint.Lint.Autofix.BuildAutofixEdits.ColumnsHold"/>
/// <seealso cref="DRagLint.Lint.Autofix.BuildAutofixEdits.LinesFor"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildAutofixEdits(const AFindings: TArray<TLintFinding>; out AFixableCount: Integer): TArray<TTextEdit>;

/// <summary>The edits of one finding's registered per-finding fixer, read against
/// ALines (an editor buffer) instead of the file on disk.</summary>
/// <param name="AFinding">The finding to fix.</param>
/// <param name="ALines">The text the fixer reads; stays the caller's.</param>
/// <returns>The edits; nil when the rule has no registered per-finding fixer (a
/// legacy-chain, per-file, store-backed or sidecar fix), the fix is risky or needs a
/// newer compiler than the run targets, or the fixer declines.</returns>
/// <remarks>
/// Only for a fixer that reads nothing but AFinding and ALines: one that
/// looks at the disk or the index (DeclTypeOf, AutofixStore) would mix two versions
/// of the file. The caller picks those by rule id.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildFixActions (DRagLint.LSP.Completion.pas)</para>
/// <para>Calls: DRagLint.Lint.Autofix.Fixers, DRagLint.Lint.Autofix.FixLosesText, DRagLint.Lint.Autofix.IsLegacyFixRule, DRagLint.Lint.Autofix.OtherBuildNeeds, DRagLint.Lint.TargetCompiler.ActiveTargetCompiler, DRagLint.Lint.TargetCompiler.IsGatedByTarget, DRagLint.V280.CompilerNeeds.TCompilerNeeds.FixIsGated, System.Generics.Collections.TDictionary.TryGetValue</para>
/// <para>Returns: nil; R.Finding(AFinding, ALines)</para>
/// <seealso cref="DRagLint.Lint.Autofix.Fixers"/>
/// <seealso cref="DRagLint.Lint.Autofix.FixLosesText"/>
/// <seealso cref="DRagLint.Lint.Autofix.IsLegacyFixRule"/>
/// <seealso cref="DRagLint.Lint.Autofix.OtherBuildNeeds"/>
/// <seealso cref="DRagLint.Lint.TargetCompiler.ActiveTargetCompiler"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildBufferFixEdits(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;

/// <summary>Drops every finding's edits that overlap an edit of an EARLIER
/// finding in the same file, so one --fix pass never writes mixed bytes.</summary>
/// <param name="AEdits">The pass's edits, in finding order (BuildAutofixEdits
/// order); owned edits carry TTextEdit.Owner.</param>
/// <param name="ADeferredOwners">Out: the FixOwnerKey of each finding whose edits
/// were withheld -- the next --fix pass, which re-lints, applies them.</param>
/// <returns>AEdits minus the deferred findings' edits, order kept.</returns>
/// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem; via System.Generics.Collections.TDictionary.SetItem</exception>
/// <remarks>
/// A finding is kept or deferred WHOLE -- with every finding a
/// TTextEdit.AtomGroup ties it to (EditAtomKey). Unowned, ungrouped edits (the store-backed
/// builders) are always kept and win any conflict. Overlap: two line ranges
/// (delete / replace-lines) sharing a line; an in-line replace on a line a range
/// covers; two in-line replaces on one line whose column spans intersect; an
/// insert strictly inside a range. Edits of the SAME finding never conflict here.
/// Pure; never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Lint.Autofix.DeferConflictingFixes.KeptFor, DRagLint.Lint.Autofix.EditsConflict, DRagLint.Refactor.TextEdit.EditAtomKey, System.Classes.TStringList.Add, System.Classes.TStringList.Create/3, System.Classes.TStrings.GetEnumerator, System.Classes.TStringsEnumerator.GetCurrent, System.Classes.TStringsEnumerator.MoveNext, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey (+9 more)</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 58 lines (full implementation)</para>
/// <para>Mutates: ADeferredOwners (out)</para>
/// <seealso cref="DRagLint.Lint.Autofix.DeferConflictingFixes.KeptFor"/>
/// <seealso cref="DRagLint.Lint.Autofix.EditsConflict"/>
/// <seealso cref="DRagLint.Refactor.TextEdit.EditAtomKey"/>
/// <seealso cref="System.Classes.TStringList.Add"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DeferConflictingFixes(const AEdits: TArray<TTextEdit>; out ADeferredOwners: TArray<string>): TArray<TTextEdit>;
/// <summary>The key that ties an edit to the finding that produced it.</summary>
/// <param name="AFinding">The finding.</param>
/// <returns>Lower-cased `file|StartLine|rule`; BuildAutofixEdits stores it in
/// TTextEdit.Owner of every edit the finding's fixer returned.</returns>
/// <remarks>
/// The `--fix --json` row of a finding is applied/preview when ANY edit
/// carries its key, wherever that edit sits in the file.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FixEditedKeys (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FixTierSummaryLine (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.MarkHeldFixes (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ResolveFixTiers (DRagLint.CLI.LintRun.pas) (+10 more)</para>
/// <para>Calls: System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1</para>
/// <para>Returns: LowerCase(AFinding.FilePath + '|' + IntToStr(AFinding.StartLine) + '|' + AFinding.RuleId)</para>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FixOwnerKey(const AFinding: TLintFinding): string;

/// <summary>Registers a per-finding fixer for ARuleId (autofix wave A0).</summary>
/// <param name="ARuleId">The rule id; compared case-insensitively.</param>
/// <param name="AFixer">Builds the edits for one finding; see TFindingFixer.</param>
/// <param name="ARisky">True for a behaviour-CHANGING fix (tagged risky, still applied).</param>
/// <param name="ANeedsCompiler">Oldest CompilerVersion that compiles the fix's OUTPUT
/// (1.38; e.g. 33 for an inline var); 0 = any. Under an older --target-compiler
/// the finding is still reported but no edit is built -- counted by
/// AutofixTargetSkipped.</param>
/// <remarks>
/// Makes IsFixableRule (and so `rules --json`.fixable) true for the id.
/// An id the legacy FIXABLE_RULE_IDS chain already fixes is never handed to a
/// registered fixer. Call it from a fixer unit's RegisterFixers, which this
/// unit's initialization runs; not thread-safe after start-up.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.BoundsNilChecks.initialization (DRagLint.Diagnostics.BoundsNilChecks.pas), DRagLint.Diagnostics.OwnershipChecks.initialization (DRagLint.Diagnostics.OwnershipChecks.pas), DRagLint.Diagnostics.ParityExtChecks.initialization (DRagLint.Diagnostics.ParityExtChecks.pas), DRagLint.Fix.Decl.initialization (DRagLint.Fix.Decl.pas), DRagLint.Fix.DeclParity.initialization (DRagLint.Fix.DeclParity.pas) (+19 more)</para>
/// <para>Calls: Default, DRagLint.Lint.Autofix.Fixers, System.Generics.Collections.TDictionary.AddOrSetValue</para>
/// <seealso cref="DRagLint.Lint.Autofix.Fixers"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterFixer(const ARuleId: string; const AFixer: TFindingFixer; ARisky: Boolean = False; ANeedsCompiler: Integer = 0);

/// <summary>Registers a per-file fixer for ARuleId (autofix wave A0).</summary>
/// <param name="ARuleId">The rule id; compared case-insensitively.</param>
/// <param name="AFixer">Builds the edits for every finding of the rule in one file.</param>
/// <param name="ARisky">True for a behaviour-CHANGING fix.</param>
/// <param name="ANeedsCompiler">As RegisterFixer's.</param>
/// <remarks>
/// Same contract as RegisterFixer; called once per file that has a
/// finding of the rule.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.BoundsNilChecks.initialization (DRagLint.Diagnostics.BoundsNilChecks.pas), DRagLint.Fix.Expr.initialization (DRagLint.Fix.Expr.pas), DRagLint.Fix.ProjectWide.initialization (DRagLint.Fix.ProjectWide.pas), DRagLint.Fix.Stmt.initialization (DRagLint.Fix.Stmt.pas), DRagLint.Fix.Store.initialization (DRagLint.Fix.Store.pas) (+4 more)</para>
/// <para>Calls: Default, DRagLint.Lint.Autofix.Fixers, System.Generics.Collections.TDictionary.AddOrSetValue</para>
/// <seealso cref="DRagLint.Lint.Autofix.Fixers"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterFileFixer(const ARuleId: string; const AFixer: TFileFixer; ARisky: Boolean = False; ANeedsCompiler: Integer = 0);

/// <summary>Marks ARuleId's fix as MANUAL ONLY (1.52 IDXRANGE2, owner C3 2026-11-17).</summary>
/// <param name="ARuleId">The rule id; compared case-insensitively.</param>
/// <remarks>
/// A manual-only fix runs only when the request names the rule (`--fix-rule <id>`, the
/// IDE's Fix it); a batch `--fix` without it (fix-all in a unit / project) withholds it
/// and says so. `rules --json` reports it as fix_manual_only. Call it from a fixer unit's
/// initialization; not thread-safe after start-up.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.BoundsNilChecks.initialization (DRagLint.Diagnostics.BoundsNilChecks.pas), DRagLint.Fix.V152.XCONST.RegisterXConstFixers (DRagLint.Fix.V152.XCONST.pas), DRagLint.Fix.V166.AFB.initialization (DRagLint.Fix.V166.AFB.pas), DRagLint.Fix.V167.RCF3.initialization (DRagLint.Fix.V167.RCF3.pas)</para>
/// <para>Calls: System.StrUtils.MatchText</para>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure MarkFixManualOnly(const ARuleId: string);

/// <summary>Records why a fixer declined to plan an edit, for a caller that must say it (the refactor-preview/1 of
/// lint --fix, 2.1 F01B); the last call wins.</summary>
/// <param name="AReason">One sentence.</param>
/// <remarks>Process-wide and not thread-safe: a CLI run plans fixes on one thread.</remarks>
procedure NoteFixRefusal(const AReason: string);

/// <summary>The reason of the last NoteFixRefusal of this process.</summary>
/// <returns>'' when no fixer declined.</returns>
function LastFixRefusal: string;

/// <summary>True when ARuleId's fix was marked with MarkFixManualOnly.</summary>
/// <param name="ARuleId">The rule id; compared case-insensitively.</param>
/// <returns>False for an unknown id.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explain.GatherFacts (DRagLint.CLI.Explain.pas), DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: System.StrUtils.MatchText</para>
/// <para>Returns: MatchText(ARuleId, GManualOnlyFixes)</para>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsFixManualOnly(const ARuleId: string): Boolean;

/// <summary>True when ARuleId's fix is OPT-IN: the rule keeps reporting by default, but its
/// fix runs only when the run names the rule.</summary>
/// <param name="ARuleId">The rule id; compared case-insensitively.</param>
/// <returns>True for param-name-prefix (owner ruling 2026-11-20, card D); False otherwise.</returns>
/// <remarks>
/// The CLI treats the rule as named when --rule, --enable or --fix-rule lists it. A blanket
/// lint --fix --apply or lint-all --fix --apply never runs an opt-in fix. The id list is fixed
/// here (no registration), so unit initialization order does not matter.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(ARuleId, 'param-name-prefix')</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsFixOptIn(const ARuleId: string): Boolean;

/// <summary>How many findings the LAST BuildAutofixEdits left unfixed because
/// their fixer's ANeedsCompiler is newer than ActiveTargetCompiler.</summary>
/// <returns>0 at the default target, and whenever no registered fixer is gated.</returns>
/// <remarks>
/// Process-wide, like the registry; read right after BuildAutofixEdits.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
/// <para>Returns: GTargetSkipped</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AutofixTargetSkipped: Integer;

/// <summary>The findings whose fixer refused them in the LAST BuildAutofixEdits, with the reason it gave.</summary>
/// <returns>nil when nothing was refused; a line per finding for the first 20, then one line per rule and reason with their
/// number.</returns>
/// <remarks>Process-wide; read right after BuildAutofixEdits.</remarks>
function AutofixRefusals: TArray<string>;

/// <summary>Did the fixer give a reason for leaving AFinding alone in the LAST BuildAutofixEdits?</summary>
/// <param name="AFinding">The finding.</param>
/// <returns>True when AutofixRefusals counts it.</returns>
function HasFixRefusal(const AFinding: TLintFinding): Boolean;

/// <summary>Whether the fix of AFinding was left out because another fix of its rule rewrites the same code in this pass.</summary>
/// <param name="AFinding">A finding of the pass; compared by file, line, column and rule.</param>
/// <returns>True when the next --fix run can write it.</returns>
function WaitsForNextPass(const AFinding: TLintFinding): Boolean;

/// <summary>Records why a fixer returned no edit for AFinding (see AutofixRefusals).</summary>
/// <param name="AFinding">The finding that stays.</param>
/// <param name="AReason">Why, as the end of a sentence.</param>
/// <remarks>Does nothing outside BuildAutofixEdits (the IDE's light bulb asks the fixers directly).</remarks>
procedure NoteFixRefused(const AFinding: TLintFinding; const AReason: string);

/// <summary>NoteFixRefused for a fixer that leaves at once.</summary>
/// <param name="AFinding">The finding that stays.</param>
/// <param name="AReason">Why, as the end of a sentence.</param>
/// <returns>nil, the edits of a fixer that refuses.</returns>
function RefuseFix(const AFinding: TLintFinding; const AReason: string): TArray<TTextEdit>;

/// <summary>The comments and directives of ASpan that ANew does not hold, in their order.</summary>
/// <param name="ASpan">The text an edit takes out, lines joined with #10.</param>
/// <param name="ANew">The text it puts in.</param>
/// <returns>Each lost one from its opener to its closer; a line comment to the end of its line.</returns>
/// <remarks>String literals are skipped; an unclosed comment or literal ends the scan. Pure.</remarks>
function LostComments(const ASpan, ANew: string): TArray<string>;

/// <summary>Whether the statement starting at (ALine, ACol) may be deleted without handing its place to the next
/// one: it must follow a `;` or a word that opens a statement list (begin, try, repeat, except, finally). After
/// then / else / do / a case label it is the ONE statement of that branch, and what follows it would move in.</summary>
/// <param name="ALines">The file, one string per line; read only.</param>
/// <param name="ALine">1-based line of the statement.</param>
/// <param name="ACol">1-based column of its first character.</param>
/// <param name="AReason">Out: why not, '' when it may.</param>
/// <returns>True when a deletion leaves the code around it as it was.</returns>
/// <remarks>Reads the text from the top of the file and skips comments and strings, so a comment between `then` and the
/// statement does not hide the `then`. An {$ELSE} between the two answers False: the other branch is not judged.</remarks>
function StatementCanGo(ALines: TStrings; ALine, ACol: Integer; out AReason: string): Boolean;

/// <summary>Installs THE generic sidecar fixer: the builder for every finding
/// whose rule's .json carries a "fix" key (TLintFinding.FixKind).</summary>
/// <param name="AFixer">The builder; DRagLint.Fix.Templates installs its own
/// from its initialization.</param>
/// <remarks>
/// A hook rather than a uses: the fixer units use this unit, never
/// the reverse, so no unit cycle forms (circular-uses).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Fix.Templates.initialization (DRagLint.Fix.Templates.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterSidecarFixer(const AFixer: TFindingFixer);

/// <summary>Hands the store this --fix run's findings came from to the registered fixers.</summary>
/// <param name="AStore">The open store, or nil to clear it (a run without --db).</param>
/// <remarks>
/// The CLI sets it around BuildAutofixEdits. A store-backed fixer reads it through
/// AutofixStore and declines when it is nil. The unit holds the reference only between the
/// two calls; not thread-safe -- one fix run at a time.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SetAutofixStore(const AStore: ISymbolStore);

/// <summary>The store SetAutofixStore handed over, or nil when none is open.</summary>
/// <returns>The current fix run's store; nil outside a --db run.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Fix.Expr.OperandSafety (DRagLint.Fix.Expr.pas), DRagLint.Fix.Expr.TypeSafety (DRagLint.Fix.Expr.pas), DRagLint.Fix.Stmt.SameSpelledUses (DRagLint.Fix.Stmt.pas), DRagLint.Fix.Store.FixClassNameCompare (DRagLint.Fix.Store.pas), DRagLint.Fix.Store.FixEmptyProcedureBody (DRagLint.Fix.Store.pas) (+7 more)</para>
/// <para>Returns: GFixStore</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AutofixStore: ISymbolStore;
/// <summary>Builds the ONE edit that wraps lines AFirstLine..ALastLine in
/// try / finally / end.</summary>
/// <param name="APath">The file the edit targets.</param>
/// <param name="ALines">The file's current lines.</param>
/// <param name="AFirstLine">1-based first line of the protected statements.</param>
/// <param name="ALastLine">1-based last line of the protected statements.</param>
/// <param name="AFinallyText">The finally body (may hold line breaks), unindented.</param>
/// <param name="AIndent">The indent of the try/finally/end keywords.</param>
/// <param name="AEdit">Out: a tekReplaceLines edit, guarded on line AFirstLine.</param>
/// <returns>False when the range is outside the file.</returns>
/// <remarks>
/// The protected lines are re-indented by two spaces; the finally
/// body is written at AIndent + two spaces, one line per input line.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.OwnershipChecks.FixBeginEndPair (DRagLint.Diagnostics.OwnershipChecks.pas), DRagLint.Fix.Stmt.WrapBetween (DRagLint.Fix.Stmt.pas)</para>
/// <para>Calls: Default, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.SysUtils.Trim, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Returns: (AFirstLine &gt;= 1) and (ALastLine &gt;= AFirstLine) and (ALastLine &lt;= ALines.Count)</para>
/// <para>Mutates: AEdit (out)</para>
/// <seealso cref="System.Classes.TStrings.Get"/>
/// <seealso cref="System.Classes.TStrings.GetCount"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WrapInTryFinally(const APath: string; ALines: TStrings; AFirstLine, ALastLine: Integer;
  const AFinallyText, AIndent: string; out AEdit: TTextEdit): Boolean;

/// <summary>Builds the edit that deletes the statement AFinding spans: the
/// span, the ';' after it, and the whole line when nothing else is left.</summary>
/// <param name="AFinding">The finding; its span is the statement.</param>
/// <param name="ALines">The finding's file.</param>
/// <param name="AEdit">Out: a tekDeleteLines or guarded tekReplaceInLine edit.</param>
/// <returns>False when the span is not a whole statement this helper can
/// remove safely: a multi-line span that shares a line with other code, the one statement of a branch
/// (StatementCanGo), or a line that carries a dl:ok review. The reason goes to NoteFixRefused.</returns>
/// <remarks>
/// A comment on the line stays, on a line of its own when nothing else is left.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Fix.DeclParity.FixNeedlessExit (DRagLint.Fix.DeclParity.pas), DRagLint.Fix.Templates.BuildSidecarFixEdits (DRagLint.Fix.Templates.pas), DRagLint.Lint.Autofix.BuildAutofixEdits (DRagLint.Lint.Autofix.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Lint.Autofix.NoteFixRefused, DRagLint.Lint.Autofix.StatementCanGo, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.SysUtils.CharInSet/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.EndsWith/1</para>
/// <para>Returns: False; True; AEdit.ExpectText &lt;&gt; ''</para>
/// <para>Complexity: 34 (cyclomatic, outer body), 77 lines (full implementation)</para>
/// <para>Mutates: AEdit (out)</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
/// <seealso cref="DRagLint.Lint.Autofix.NoteFixRefused"/>
/// <seealso cref="DRagLint.Lint.Autofix.StatementCanGo"/>
/// <seealso cref="System.Classes.TStrings.Get"/>
/// <seealso cref="System.Classes.TStrings.GetCount"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DeleteStatement(const AFinding: TLintFinding; ALines: TStrings; out AEdit: TTextEdit): Boolean;

/// <summary>Builds the edit that inserts AUnit into the implementation uses
/// clause (the interface one when the unit has no implementation uses), or a new
/// clause below `implementation` or the heading of a program when it has none.</summary>
/// <param name="APath">The file the edit targets.</param>
/// <param name="AUnit">The unit name to add.</param>
/// <param name="ALines">The file's current lines.</param>
/// <param name="AEdit">Out: the insert edit.</param>
/// <returns>False when the file has neither a uses clause nor a place for one (an include file,
/// a clause that comes from an include file). Does NOT check whether AUnit is
/// already listed -- EnsureImplUses does.</returns>
/// <remarks>
/// Also called by the raise-bare-exception rewrite of DRagLint.CLI.LintRun. Several new clauses at one
/// place are joined when the edits are applied (TTextEditApplier).
/// <!-- drag-lint:auto -->Lifted VERBATIM from
/// DRagLint.CLI.BuildExceptionRewriteEdits.BuildUsesEdit (autofix wave A0). Insert AUnit into the
/// implementation uses clause, as ONE edit. Returns False when no uses clause can be found.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.BuildExceptionRewriteEdits (DRagLint.CLI.LintRun.pas), DRagLint.Lint.Autofix.EnsureImplUses (DRagLint.Lint.Autofix.pas)</para>
/// <para>Calls: Default, DRagLint.Lint.Autofix.CodeLines, DRagLint.Lint.Autofix.CommaFirstLayout, DRagLint.Lint.Autofix.NewClauseBelow, DRagLint.Lint.Autofix.UsesClauseAt, Pos, System.Classes.TStrings.Get, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <para>Returns: True</para>
/// <para>Mutates: AEdit (out)</para>
/// <seealso cref="DRagLint.Lint.Autofix.CodeLines"/>
/// <seealso cref="DRagLint.Lint.Autofix.CommaFirstLayout"/>
/// <seealso cref="DRagLint.Lint.Autofix.NewClauseBelow"/>
/// <seealso cref="DRagLint.Lint.Autofix.UsesClauseAt"/>
/// <seealso cref="System.Classes.TStrings.Get"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildImplUsesEdit(const APath, AUnit: string; ALines: TStrings; out AEdit: TTextEdit): Boolean;

/// <summary>Like BuildImplUsesEdit, but returns False (no edit) when AUnit is
/// already named in any uses clause of the file.</summary>
/// <param name="APath">The file the edit targets.</param>
/// <param name="ALines">The file's current lines.</param>
/// <param name="AUnit">The unit name to add (RTL units only without a --db).</param>
/// <param name="AEdit">Out: the insert edit.</param>
/// <returns>True when an edit was built.</returns>
/// <remarks>
/// False has two meanings: the unit is there already, or HasPlaceForUses is False.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.BoundsNilChecks.FixIndexPossiblyOutOfRange (DRagLint.Diagnostics.BoundsNilChecks.pas), DRagLint.Diagnostics.OwnershipChecks.FixFieldDestructor (DRagLint.Diagnostics.OwnershipChecks.pas), DRagLint.Fix.Expr.FixFloatEqualityFile (DRagLint.Fix.Expr.pas), DRagLint.Fix.Store.FixClassNameCompare (DRagLint.Fix.Store.pas), DRagLint.Fix.V151.TYP.FixFreeWithoutNil (DRagLint.Fix.V151.TYP.pas) (+3 more)</para>
/// <para>Calls: Copy, Default, DRagLint.Core.DelphiName.TNameRegEx.Create, DRagLint.Core.DelphiName.TNameRegEx.Escape, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/1, DRagLint.Lint.Autofix.BuildImplUsesEdit, DRagLint.Lint.Autofix.CodeOfLine, DRagLint.Lint.Autofix.EnsureImplUses, DRagLint.V280.CompilerNeeds.TCompilerNeeds.UnitFor, System.Classes.TStrings.GetEnumerator (+6 more)</para>
/// <para>Returns: False; BuildImplUsesEdit(APath, AUnit, ALines, AEdit)</para>
/// <para>Recursive</para>
/// <para>Mutates: AEdit (out)</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Create"/>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Escape"/>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
/// <seealso cref="DRagLint.Lint.Autofix.BuildImplUsesEdit"/>
/// <seealso cref="DRagLint.Lint.Autofix.CodeOfLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EnsureImplUses(const APath: string; ALines: TStrings; const AUnit: string; out AEdit: TTextEdit): Boolean;

/// <summary>Does an expression end in the call of a routine: `NextThing`, `Other.Find(1)`? Assigned(..) takes no such expression (E2036).</summary>
/// <param name="APath">The source file, as the index names it.</param>
/// <param name="ALine">1-based line of the expression; it stands on one line.</param>
/// <param name="AColumn">1-based column of its first character.</param>
/// <param name="AText">The expression.</param>
/// <returns>False too when there is no index, or it does not know the name: only the index tells a function without brackets from a variable.</returns>
function EndsInCall(const APath: string; ALine, AColumn: Integer; const AText: string): Boolean;

/// <summary>The declared type of AName as seen from line ALine of APath: a
/// same-routine local, parameter or inline var, or a unit-level var.</summary>
/// <param name="APath">The source file (parsed through TAstParseCache).</param>
/// <param name="ALine">1-based line inside the routine that uses AName.</param>
/// <param name="AName">The identifier; case-insensitive.</param>
/// <returns>The type text with whitespace removed, or '' when the source does
/// not show one (a field, a with-member, an untyped inline var, a missing file).</returns>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
/// <remarks>
/// The same scope walk as the .scm predicate #declared-type?, so a code
/// fixer and a rule agree on what a local is.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Fix.Expr.FixGetTickCount (DRagLint.Fix.Expr.pas), DRagLint.Fix.Expr.FixUselessFormat (DRagLint.Fix.Expr.pas), DRagLint.Fix.Expr.IfExprArmsCompile (DRagLint.Fix.Expr.pas), DRagLint.Fix.Expr.IfExprArmsCompile.PlainArm (DRagLint.Fix.Expr.pas), DRagLint.Fix.Expr.IsArrayOperand (DRagLint.Fix.Expr.pas) (+6 more)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Escape, DRagLint.Core.DelphiName.TNameRegEx.Match/3, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.QueryRules.DeclaredTypeAt, System.SysUtils.TEncoding.GetANSI, System.SysUtils.TEncoding.GetString/3, TreeSitter.TTSTree.RootNode, UInt32</para>
/// <para>Returns: ''</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 36 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Escape"/>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
/// <seealso cref="DRagLint.Lint.QueryRules.DeclaredTypeAt"/>
/// <seealso cref="System.SysUtils.TEncoding.GetANSI"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DeclTypeOf(const APath: string; ALine: Integer; const AName: string): string;

/// <summary>The check in front of a fix that takes a named thing away (a variable, a unit): does the edit remove one of the
/// names, and not another one?</summary>
/// <param name="ANames">The names of the findings.</param>
/// <param name="AEdit">The planned edit.</param>
/// <param name="ALines">The lines of the file as the edit counts them.</param>
/// <returns>True also for an edit that removes no name at all. Comments, literals, `var` and `uses` are no names.</returns>
function TakesOneOf(const ANames: TArray<string>; const AEdit: TTextEdit; ALines: TStringList): Boolean;  // dl:ok unused-public-symbol@2bda -- REVIEWED 2026-12-26 W42: DLT.V290w42.Encodings.pas calls it, the check has no other door

/// <summary>The name a finding speaks of, without its qualifiers.</summary>
/// <param name="AFinding">The finding.</param>
/// <param name="ALines">The lines of its file.</param>
/// <returns>Its symbol, else the first quoted name of its message, else the name at its place when the message has that word; '' = none.</returns>
function NameOfFinding(const AFinding: TLintFinding; ALines: TStrings): string;

/// <summary>The lines of the innermost routine around a line.</summary>
/// <param name="AFile">The source file, parsed through the parse cache.</param>
/// <param name="ALine">1-based line.</param>
/// <param name="AFirst">First line of the routine; 0 outside one.</param>
/// <param name="ALast">Its last line; 0 outside one.</param>
/// <returns>False outside a routine.</returns>
function RoutineRows(const AFile: string; ALine: Integer; out AFirst, ALast: Integer): Boolean;

implementation

uses
  DRagLint.V280.CompilerNeeds,
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils
  , System.IOUtils
  , System.StrUtils
  , System.Math
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , System.Generics.Defaults
  , DRagLint.Diagnostics.AstChecks
  , DRagLint.Diagnostics.ParseCache
  , TreeSitter                   { TTSNode -- RoutineRows }
  , DRagLint.Lint.QueryRules     { DeclaredTypeAt -- DeclTypeOf }
  , DRagLint.Lint.DirectiveNames
  , DRagLint.Lint.FixProof       { SelfAssignmentIsPlain }  // dl:ok circular-uses@ef83 -- a repair asks its proof and a proof asks the repair for its edits; both uses are in the implementation
  , DRagLint.Lint.RuleCatalog    { IsSidecarFixRule -- a sidecar "fix" key makes a rule fixable }
  , DRagLint.Lint.TargetCompiler { RegisterFixer's ANeedsCompiler gate }
  ;

{ Is there a uses clause in the file, or a place for one? False for an include file, and when the clause comes from an include file. }
function HasPlaceForUses(ALines: TStrings): Boolean; forward;

{ The line span an edit occupies, for DeferConflictingFixes. In-line replaces
  and inserts occupy one line; an insert after line L sits between L and L+1. }
function EditSpanFirst(const E: TTextEdit): Integer;
begin
  Result:= E.Line;
end;

function EditSpanLast(const E: TTextEdit): Integer;
begin
  Result:= if (E.Kind in [tekDeleteLines, tekReplaceLines]) and (E.EndLine > E.Line) then E.EndLine else E.Line;
end;

const
  { the fixes that take a named thing away: a declaration, a unit, an assignment to a variable }
  NAMED_DELETE_RULES: array[0..9] of string = ('unused-local', 'write-only-local', 'overwrite-before-read', 'dead-store-before-out-arg',
    'unused-global', 'unused-private-member', 'unused-public-symbol', 'unused-unit-in-uses', 'unneeded-forward-declaration',
    'uses-movable-to-implementation');
  RULE_USES_MOVABLE = 'uses-movable-to-implementation';
  SAME_CODE  = 'another fix of the rule rewrites the same code; run --fix again';
  OTHER_NAME = 'the place holds another name than the finding; reindex and run --fix again';

function NameOfFinding(const AFinding: TLintFinding; ALines: TStrings): string;
const
  NAME_AT_PLACE = '^[A-Za-z_][\w.]*';
begin
  Result:= AFinding.SymbolName;
  if Result = '' then Result:= TRegEx.Match(AFinding.Message, '(?<=[''"`])[A-Za-z_][\w.]*(?=[''"`])').Value;
  if (Result = '') and InRange(AFinding.StartLine, 1, ALines.Count) then
  begin
    Result:= TRegEx.Match(Copy(ALines[AFinding.StartLine - 1], AFinding.StartCol, MaxInt), NAME_AT_PLACE).Value;
    if (Result <> '') and not TRegEx.IsMatch(AFinding.Message, '\b' + TRegEx.Escape(Result) + '\b', [roIgnoreCase]) then Result:= '';
  end;
  if (AFinding.RuleId <> '') and not (SameText(AFinding.RuleId, 'unused-unit-in-uses') or SameText(AFinding.RuleId, RULE_USES_MOVABLE)) then
    Result:= Result.Substring(Result.LastIndexOf('.') + 1);
end;

function CountName(const AText, AName: string): Integer;
begin
  Result:= TRegEx.Matches(AText, '(?<![\w.])(?:\w+\.)*' + TRegEx.Escape(AName) + '(?!\w)', [roIgnoreCase]).Count;
end;

function TakesOneOf(const ANames: TArray<string>; const AEdit: TTextEdit; ALines: TStringList): Boolean;
const
  NO_NAME = '''[^'']*''|\{[^}]*\}|\(\*.*?\*\)|//[^\n]*|\b(var|uses)\b';
begin
  var Old: string:= '';
  if AEdit.Kind = tekReplaceInLine then
  begin
    if InRange(AEdit.Line, 1, ALines.Count) then Old:= Copy(ALines[AEdit.Line - 1], AEdit.Col, AEdit.EndCol - AEdit.Col);
  end
  else if AEdit.Kind in [tekDeleteLines, tekReplaceLines] then
  begin
    var Rows: TArray<string>:= ALines.ToStringArray;
    var First: Integer:= Max(AEdit.Line, 1);
    Old:= string.Join(#10, Copy(Rows, First - 1, Min(AEdit.EndLine, ALines.Count) - First + 1));
  end;
  Old:= TRegEx.Replace(Old, NO_NAME, '', [roIgnoreCase]);
  for var Name: string in ANames do
    if CountName(Old, Name) > CountName(AEdit.Text, Name) then Exit(True);
  for var Word: TMatch in TRegEx.Matches(Old, '[A-Za-z_]\w*') do
    if CountName(Old, Word.Value) > CountName(AEdit.Text, Word.Value) then Exit(False);
  Result:= True;
end;

{ Do the edits that touch the finding's line, or carry its key, take the name of the finding away? True for a rule that takes no
  named thing away, a finding without a name and a finding without an edit. }
function TakesNameAway(const AFinding: TLintFinding; const AEdits: TArray<TTextEdit>; AFrom: Integer; ALines: TStringList): Boolean;
begin
  Result:= True;
  if not MatchText(AFinding.RuleId, NAMED_DELETE_RULES) then Exit;
  var Name: string:= NameOfFinding(AFinding, ALines);
  if Name = '' then Exit;
  var Touches: Boolean:= False;
  var Gone: Integer:= 0;
  var Come: Integer:= 0;
  for var N: Integer:= AFrom to High(AEdits) do
  begin
    var E: TTextEdit:= AEdits[N];
    if not SameText(E.FilePath, AFinding.FilePath) then Continue;
    if E.Owner <> '' then
    begin
      if E.Owner <> FixOwnerKey(AFinding) then Continue;
    end
    else if not InRange(AFinding.StartLine, EditSpanFirst(E), EditSpanLast(E)) then Continue;
    Touches:= True;
    Inc(Come, CountName(E.Text, Name));
    if E.Kind = tekReplaceInLine then
    begin
      if InRange(E.Line, 1, ALines.Count) then Inc(Gone, CountName(Copy(ALines[E.Line - 1], E.Col, E.EndCol - E.Col), Name));
    end
    else if E.Kind in [tekDeleteLines, tekReplaceLines] then
      for var L: Integer:= Max(E.Line, 1) to Min(E.EndLine, ALines.Count) do Inc(Gone, CountName(ALines[L - 1], Name));
  end;
  Result:= not Touches or (Gone > Come);
end;

{ Is every character of ALine 7-bit? }
function IsAsciiLine(const ALine: string): Boolean;
begin
  Result:= True;
  for var C: Char in ALine do
    if C > #127 then Exit(False);
end;

{ Do two readings of one line count the same columns: the same 7-bit characters at the same places? }
function SameColumns(const A, B: string): Boolean;
begin
  Result:= Length(A) = Length(B);
  if Result then
    for var I: Integer:= 1 to Length(A) do
      if ((A[I] <= #127) or (B[I] <= #127)) and (A[I] <> B[I]) then Exit(False);
end;

type
  { a finding a fixer left alone: whose, where, and <rule> not fixed: <why> }
  TFixRefusal = record
    Owner: string;
    Column: Integer;
    Place: string;
    Reason: string;
    What : string;
  end;

  TRegisteredFixer = record
    Finding: TFindingFixer;
    PerFile: TFileFixer   ;
    Risky  : Boolean      ;
    NeedsCompiler: Integer;   { 0 = any target; see RegisterFixer }
  end;

var
  { rule id -> fixer; case-insensitive. Filled at start-up from the fixer
    units' initialization sections, read-only after. }
  GFixers: TDictionary<string, TRegisteredFixer>;
  { the generic sidecar fixer (DRagLint.Fix.Templates installs it) }
  GSidecarFixer: TFindingFixer;
  { the open store of the current --fix run (SetAutofixStore); nil without --db }
  GFixStore: ISymbolStore;
  { findings the last BuildAutofixEdits skipped for the target compiler }
  GTargetSkipped: Integer;
  { why the last BuildAutofixEdits left findings alone; filled only while it runs }
  GRefusals: TArray<TFixRefusal>;
  GNoteRefusals: Boolean;

const
  REFUSALS_SHOWN = 20;
  NO_PLACE_FOR_USES = 'it needs the unit %s, and this file has no place for a uses clause';

function EditsConflict(const A, B: TTextEdit): Boolean;
const
  RANGE_KINDS = [tekDeleteLines, tekReplaceLines];
begin
  if not SameText(A.FilePath, B.FilePath) then Exit(False);
  if (A.Kind = tekInsertLines) and (B.Kind = tekInsertLines) then Exit(False);
  if A.Kind = tekInsertLines then
    Exit((B.Kind in RANGE_KINDS) and (EditSpanFirst(B) <= A.Line) and (A.Line < EditSpanLast(B)));
  if B.Kind = tekInsertLines then
    Exit((A.Kind in RANGE_KINDS) and (EditSpanFirst(A) <= B.Line) and (B.Line < EditSpanLast(A)));
  if (A.Kind = tekReplaceInLine) and (B.Kind = tekReplaceInLine) then
    Exit((A.Line = B.Line) and (A.Col < B.EndCol) and (B.Col < A.EndCol));
  Result:= (EditSpanFirst(A) <= EditSpanLast(B)) and (EditSpanFirst(B) <= EditSpanLast(A));
end;

{ Does an edit from AFrom on overlap an earlier one of the same owner? }
function MeetsOwnEdits(const AEdits: TArray<TTextEdit>; AFrom: Integer): Boolean;
begin
  for var N: Integer:= AFrom to High(AEdits) do
    for var K: Integer:= AFrom - 1 downto 0 do
      if (AEdits[K].Owner = AEdits[N].Owner) and EditsConflict(AEdits[K], AEdits[N]) then Exit(True);
  Result:= False;
end;

function DeferConflictingFixes(const AEdits: TArray<TTextEdit>; out ADeferredOwners: TArray<string>): TArray<TTextEdit>;
var
  Kept    : TObjectDictionary<string, TList<TTextEdit>>;  { file -> edits kept so far }
  Order   : TList<string>;                                  { atoms, first-appearance order }
  Atoms   : TObjectDictionary<string, TList<TTextEdit>>;  { atom -> its edits }
  Deferred: TDictionary<string, Boolean>;                   { the deferred atoms }

  function ListOf(AMap: TObjectDictionary<string, TList<TTextEdit>>; const AKey: string): TList<TTextEdit>;
  begin
    if not AMap.TryGetValue(AKey, Result) then
    begin
      Result:= TList<TTextEdit>.Create;
      AMap.Add(AKey, Result);
    end;
  end;

  function Clashes(AAtom: TList<TTextEdit>): Boolean;
  begin
    for var E: TTextEdit in AAtom do
      for var K: TTextEdit in ListOf(Kept, E.FilePath) do
        if EditsConflict(E, K) then Exit(True);
    Result:= False;
  end;

begin
  ADeferredOwners:= nil;
  Kept    := TObjectDictionary<string, TList<TTextEdit>>.Create([doOwnsValues], TIStringComparer.Ordinal);
  Atoms   := TObjectDictionary<string, TList<TTextEdit>>.Create([doOwnsValues]);
  Order   := TList<string>.Create;
  Deferred:= TDictionary<string, Boolean>.Create;
  try
    { lane IATOM: the unit kept or deferred is the ATOM (EditAtomKey: the
      finding, or the group a per-file fixer tied several findings into). }
    for var E: TTextEdit in AEdits do
      if EditAtomKey(E) = '' then ListOf(Kept, E.FilePath).Add(E)
      else
      begin
        if not Atoms.ContainsKey(EditAtomKey(E)) then Order.Add(EditAtomKey(E));
        ListOf(Atoms, EditAtomKey(E)).Add(E);
      end;
    for var Atom: string in Order do
      if Clashes(Atoms[Atom]) then Deferred.Add(Atom, True)
      else
        for var E: TTextEdit in Atoms[Atom] do ListOf(Kept, E.FilePath).Add(E);
    Result:= nil;
    for var E: TTextEdit in AEdits do
      if not Deferred.ContainsKey(EditAtomKey(E)) then Result:= Result + [E]
      else if (E.Owner <> '') and (IndexText(E.Owner, ADeferredOwners) < 0) then ADeferredOwners:= ADeferredOwners + [E.Owner];
  finally
    Kept.Free;
    Atoms.Free;
    Order.Free;
    Deferred.Free;
  end;
end;
function FixOwnerKey(const AFinding: TLintFinding): string;
begin
  Result:= LowerCase(AFinding.FilePath + '|' + IntToStr(AFinding.StartLine) + '|' + AFinding.RuleId);
end;

procedure RegisterSidecarFixer(const AFixer: TFindingFixer);
begin
  GSidecarFixer:= AFixer;
end;

procedure SetAutofixStore(const AStore: ISymbolStore);
begin
  GFixStore:= AStore;
end;

function AutofixStore: ISymbolStore;
begin
  Result:= GFixStore;
end;

function Fixers: TDictionary<string, TRegisteredFixer>;
begin
  if GFixers = nil then GFixers:= TDictionary<string, TRegisteredFixer>.Create(TIStringComparer.Ordinal);
  Result:= GFixers;
end;

function AutofixTargetSkipped: Integer;
begin
  Result:= GTargetSkipped;
end;

function AutofixRefusals: TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(GRefusals) do
    if I < REFUSALS_SHOWN then Result:= Result + [Format('%s %s', [GRefusals[I].Place, GRefusals[I].What])]
    else
    begin
      var First: Integer:= REFUSALS_SHOWN;
      while GRefusals[First].What <> GRefusals[I].What do Inc(First);
      if First < I then Continue;
      var Same: Integer:= 0;
      for var R: TFixRefusal in Copy(GRefusals, REFUSALS_SHOWN) do
        if R.What = GRefusals[I].What then Inc(Same);
      Result:= Result + [Format('... and %d more %s', [Same, GRefusals[I].What])];
    end;
end;

function HasFixRefusal(const AFinding: TLintFinding): Boolean;
begin
  var Owner: string:= FixOwnerKey(AFinding);
  Result:= False;
  for var R: TFixRefusal in GRefusals do
    if R.Owner = Owner then Exit(True);
end;

function WaitsForNextPass(const AFinding: TLintFinding): Boolean;
begin
  var Owner: string:= FixOwnerKey(AFinding);
  Result:= False;
  for var R: TFixRefusal in GRefusals do
    if (R.Reason = SAME_CODE) and (R.Column = AFinding.StartCol) and (R.Owner = Owner) then Exit(True);
end;

procedure NoteFixRefused(const AFinding: TLintFinding; const AReason: string);
var
  R: TFixRefusal;
begin
  if not GNoteRefusals then Exit;
  R.Owner:= FixOwnerKey(AFinding);
  R.Column:= AFinding.StartCol;
  R.Reason:= AReason;
  R.Place:= Format('%s:%d', [AFinding.FilePath, AFinding.StartLine]);
  R.What := Format('%s not fixed: %s', [AFinding.RuleId, AReason]);
  GRefusals:= GRefusals + [R];
end;

function RefuseFix(const AFinding: TLintFinding; const AReason: string): TArray<TTextEdit>;
begin
  NoteFixRefused(AFinding, AReason);
  Result:= nil;
end;

procedure RegisterFixer(const ARuleId: string; const AFixer: TFindingFixer; ARisky: Boolean; ANeedsCompiler: Integer);
var
  R: TRegisteredFixer;
begin
  R:= Default(TRegisteredFixer);
  R.Finding:= AFixer;
  R.Risky  := ARisky;
  R.NeedsCompiler:= ANeedsCompiler;
  Fixers.AddOrSetValue(ARuleId, R);
end;

procedure RegisterFileFixer(const ARuleId: string; const AFixer: TFileFixer; ARisky: Boolean; ANeedsCompiler: Integer);
var
  R: TRegisteredFixer;
begin
  R:= Default(TRegisteredFixer);
  R.PerFile:= AFixer;
  R.Risky  := ARisky;
  R.NeedsCompiler:= ANeedsCompiler;
  Fixers.AddOrSetValue(ARuleId, R);
end;

var
  GManualOnlyFixes: TArray<string>;  { rule ids whose fix runs only when --fix-rule names them }

procedure MarkFixManualOnly(const ARuleId: string);
begin
  if not MatchText(ARuleId, GManualOnlyFixes) then GManualOnlyFixes:= GManualOnlyFixes + [ARuleId];
end;

var
  GLastFixRefusal: string;

procedure NoteFixRefusal(const AReason: string);
begin
  GLastFixRefusal:= AReason;
end;

function LastFixRefusal: string;
begin
  Result:= GLastFixRefusal;
end;

function IsFixManualOnly(const ARuleId: string): Boolean;
begin
  Result:= MatchText(ARuleId, GManualOnlyFixes);
end;

function IsFixOptIn(const ARuleId: string): Boolean;
begin
  Result:= SameText(ARuleId, 'param-name-prefix');
end;
{ The set of rule-ids that have a registered, mechanical, side-effect-free
  quick-fix. Single source of truth for both the rules-catalog 'fixable' flag
  and the fix verbs. Widening AutoFix = add an id here AND a branch in
  BuildAutofixEdits (kept in lockstep; a guard test asserts they agree).
  EXCEPTION: store-backed fixes (doc-drift, missing-doc, method-pascalcase,
  local-var-casing, const-casing, field-name-prefix, param-name-prefix,
  type-name-prefix, raise-bare-exception) are fixable but have NO
  BuildAutofixEdits branch --
  doc-drift/missing-doc edits come from TDocumenter.BuildFor and the naming
  re-casing/prefix-adding edits come from DRagLint.Refactor.NamingFix.Build-
  NamingFixEdits (the rename engine), both via a store-backed append in
  FinalizeAndOutput, not from the pure-text edit builder.
  raise-bare-exception joins them: its replacement class NAME is read out of
  the exceptions unit's managed block, so a pure-text builder could not know
  it -- BuildExceptionRewriteEdits supplies those edits the same way. }
const
  FIXABLE_RULE_IDS: array[0..24] of string = (
    'self-assignment', 'redundant-parentheses', 'redundant-cast', 'redundant-not-not', 'redundant-as-tobject', 'boolean-comparison-true', 'reserved-word-casing',
    'redundant-assigned-free', 'off-by-one-count', 'doc-drift', 'doc-engine-refresh', 'missing-doc',
    'method-pascalcase', 'local-var-casing', 'const-casing',
    'field-name-prefix', 'param-name-prefix', 'type-name-prefix',
    'nil-comparison', 'uppercase-compare', 'uppercase-compare-always-false', 'unused-local',
    { local-field-prefix: strips an F prefix off a LOCAL. Safest rename in the
      family -- single-routine scope, so no call site can be affected. }
    'local-field-prefix',
    { raise-bare-exception: `raise Exception.Create('x')` -> the generated
      class for that message, plus the uses entry. Gated on exceptions-sync
      having run, and it SKIPS any file that tests the class exactly. }
    'raise-bare-exception',
    { property-accessor-name (lane A5B): the accessor is renamed to F<Prop> /
      Get<Prop> / Set<Prop> by the NamingFix rename engine -- opt-in below. }
    'property-accessor-name');

{ The LEGACY set: the ids the FIXABLE_RULE_IDS list (and the if-chain in
  BuildAutofixEdits / the store-backed appends in the CLI) owns. }
function IsLegacyFixRule(const ARuleId: string): Boolean;
var
  S: string;
begin
  for S in FIXABLE_RULE_IDS do
    if SameText(S, ARuleId) then Exit(True);
  Result:= False;
end;

{ autofix wave A0: legacy list OR a registered fixer OR a sidecar "fix" key. }
function IsFixableRule(const ARuleId: string): Boolean;
var
  Risky: Boolean;
begin
  Result:= IsLegacyFixRule(ARuleId) or Fixers.ContainsKey(ARuleId) or IsSidecarFixRule(ARuleId, Risky);
end;

// The comments (line, brace and paren-star) of ASpan that ANew does not hold: a template rebuilds
// the statement from its captures, so a comment between two captures is lost. String literals are
// skipped; an unclosed comment or literal ends the scan.
function LostComments(const ASpan, ANew: string): TArray<string>;
var
  I, J: Integer;
  C   : string ;
begin
  Result:= nil;
  I:= 1;
  while I <= Length(ASpan) do
  begin
    if ASpan[I] = '''' then
      J:= Pos('''', ASpan, I + 1)
    else if Copy(ASpan, I, 2) = '//' then
    begin
      J:= Pos(#10, ASpan, I);
      if J = 0 then J:= Length(ASpan) + 1;
      Dec(J);
    end
    else if ASpan[I] = '{' then
      J:= Pos('}', ASpan, I + 1)
    else if Copy(ASpan, I, 2) = '(*' then
    begin
      J:= Pos('*)', ASpan, I + 2);
      if J > 0 then Inc(J);
    end
    else
    begin
      Inc(I);
      Continue;
    end;
    if J = 0 then Exit;
    if ASpan[I] <> '''' then
    begin
      C:= TrimRight(Copy(ASpan, I, J - I + 1));
      if not ANew.Contains(C) then Result:= Result + [C];
    end;
    I:= J + 1;
  end;
end;

{ AText without the parts AParts. }
function TextWithout(const AText: string; const AParts: TArray<string>): string;
begin
  Result:= AText;
  for var P: string in AParts do Result:= Result.Replace(P, '');
end;

{ 2.7 CLAIMS27-B: does the fix take text along that nobody asked it to delete? A conditional directive always counts. A
  comment counts when the edits write code in the place of code; a fix that only deletes removes the comment of what it
  deletes, and one that only touches comments is about them. }
function FixLosesText(const AEdits: TArray<TTextEdit>; ALines: TStrings; out AReason: string): Boolean;
var
  Taken   : TArray<string>;
  Replaced: TArray<string>;
  Added   : TArray<string>;
  Old     : TArray<string>;
  Written : string        ;
  Line    : string        ;
begin
  Taken   := nil;
  Replaced:= nil;
  Added   := nil;
  AReason:= '';
  for var E: TTextEdit in AEdits do
  begin
    Added:= Added + [E.Text];
    Old  := nil;
    if (E.Line < 1) or (E.Line > ALines.Count) then Continue;
    if E.Kind = tekReplaceInLine then
      Old:= [Copy(ALines[E.Line - 1], E.Col, E.EndCol - E.Col)]
    else if E.Kind in [tekDeleteLines, tekReplaceLines] then
      for var L: Integer:= E.Line to Min(Max(E.Line, E.EndLine), ALines.Count) do Old:= Old + [ALines[L - 1]];
    Taken:= Taken + Old;
    if E.Text <> '' then Replaced:= Replaced + Old;
  end;
  Written:= string.Join(#10, Added);
  for Line in LostComments(string.Join(#10, Taken), Written) do
    if TRegEx.IsMatch(Line, '^(\{|\(\*)\$(if|else|end)', [roIgnoreCase]) then  // dl:ok regex-created-in-loop@3b86 -- REVIEWED 2026-12-25 CLAIMS27-B: runs per fix, not per line of a project
      AReason:= 'a conditional directive stands in the code it rewrites'
    else if (AReason = '') and string.Join(#10, Replaced).Contains(Line) and (Trim(TextWithout(Written, LostComments(Written, ''))) <> '') then
      AReason:= 'the comment `' + Trim(Line) + '` would vanish';
  Result:= AReason <> '';
end;

function RoutineRows(const AFile: string; ALine: Integer; out AFirst, ALast: Integer): Boolean;

  procedure Visit(const N: TTSNode);
  var
    I: Integer;
  begin
    if N.IsNull or (Integer(N.StartPoint.Row) + 1 > ALine) or (Integer(N.EndPoint.Row) + 1 < ALine) then Exit;
    if N.NodeType = 'defProc' then
    begin
      AFirst:= Integer(N.StartPoint.Row) + 1;
      ALast := Integer(N.EndPoint.Row) + 1;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end;

var
  PF: TParsedFile;
begin
  AFirst:= 0;
  ALast := 0;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree <> nil then Visit(PF.Tree.RootNode);
  Result:= AFirst > 0;
end;

{ 2.7 CLAIMS27-B: the lint sees one build. Does another build of the routine need what the fix of AFinding deletes?
  A name must not stand in a branch this build leaves out; an Exit / Continue must have no such branch behind it, and an
  overwritten value no conditional directive at all behind it (the overwrite itself may be conditional). 2.11: nor may a
  declaration go that an IF directive or an include file names. 2.13: nor is a claim about a variable proved in a routine that
  takes in an include file. }
function OtherBuildNeeds(const AFinding: TLintFinding; ALines: TStrings; out AReason: string): Boolean;
const
  NAME_RULES: array[0..2] of string = ('unused-local', 'write-only-local', 'index-loop-to-for-in');
  TAIL_RULES: array[0..3] of string = ('needless-exit', 'redundant-continue-exit', 'overwrite-before-read',
    'dead-store-before-out-arg');
  { the lint reads a routine without the text of its include files }
  INCLUDE_RULES: array[0..5] of string = ('unused-local', 'write-only-local', 'index-loop-to-for-in', 'overwrite-before-read',
    'dead-store-before-out-arg', 'missing-const-param');
  DECLARATION_RULES: array[0..5] of string = ('unused-local', 'write-only-local', 'index-loop-to-for-in', 'unused-private-member',
    'unused-global', 'unused-public-symbol');
var
  First, Last: Integer;
  M          : TMatch ;
begin
  AReason:= '';
  Result := False;
  if MatchText(AFinding.RuleId, DECLARATION_RULES) then
  begin
    var Name: string:= NameOfFinding(AFinding, ALines);
    if (Name <> '') and THiddenNames.OfFile(AFinding.FilePath).Has(Name, 1, MaxInt) then
    begin
      AReason:= Format('an IF directive or an include file names %s, and the compiler is silent when a name in a directive is gone', [Name]);
      Exit(True);
    end;
  end;
  if not (MatchText(AFinding.RuleId, NAME_RULES) or MatchText(AFinding.RuleId, TAIL_RULES) or MatchText(AFinding.RuleId, INCLUDE_RULES)) then Exit;
  if (AFinding.StartLine < 1) or (AFinding.StartLine > ALines.Count) then Exit;
  if not RoutineRows(AFinding.FilePath, AFinding.StartLine, First, Last) then Exit;
  if MatchText(AFinding.RuleId, INCLUDE_RULES) then
    for var L: Integer:= First to Min(Last, ALines.Count) do
      if TRegEx.IsMatch(ALines[L - 1], '(\{|\(\*)\$(i|include)\s+[^\s+-]', [roIgnoreCase]) then  // dl:ok regex-created-in-loop@f030 -- runs per fix, not per line of a project
      begin
        AReason:= Format('the routine takes in an include file at line %d, and the lint does not see what its code does', [L]);
        Exit(True);
      end;
  if MatchText(AFinding.RuleId, NAME_RULES) then
  begin
    M:= TRegEx.Match(Copy(ALines[AFinding.StartLine - 1], AFinding.StartCol, MaxInt), '^(?:for\s+(?:var\s+)?)?([A-Za-z_]\w*)', [roIgnoreCase]);
    if M.Success and TRegEx.IsMatch(TAstParseCache.InactiveText(AFinding.FilePath, First, Last),
      '\b' + M.Groups[1].Value + '\b', [roIgnoreCase]) then
      AReason:= Format('a conditional branch this build leaves out uses `%s`', [M.Groups[1].Value]);
  end
  else if TAstParseCache.InactiveText(AFinding.FilePath, AFinding.StartLine, Last) <> '' then
    AReason:= 'the routine goes on in a conditional branch this build leaves out'
  else if MatchText(AFinding.RuleId, ['overwrite-before-read', 'dead-store-before-out-arg']) then
    for var I: Integer:= AFinding.StartLine to Min(Last, ALines.Count) do
      if TRegEx.IsMatch(ALines[I - 1], '(\{|\(\*)\$(if|else)', [roIgnoreCase]) then  // dl:ok regex-created-in-loop@27a4 -- REVIEWED 2026-12-25 CLAIMS27-B: runs per fix, not per line of a project
        AReason:= 'a conditional directive follows; another build may read the value';
  Result:= AReason <> '';
end;

function BuildBufferFixEdits(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  R  : TRegisteredFixer;
  Why: string          ;
begin
  Result:= nil;
  if IsLegacyFixRule(AFinding.RuleId) or not Fixers.TryGetValue(AFinding.RuleId, R) then Exit;
  if (not Assigned(R.Finding)) or R.Risky or IsGatedByTarget(R.NeedsCompiler, ActiveTargetCompiler) or TCompilerNeeds.FixIsGated(AFinding.RuleId) then Exit;
  if OtherBuildNeeds(AFinding, ALines, Why) then Exit;
  Result:= R.Finding(AFinding, ALines);
  if FixLosesText(Result, ALines, Why) then Result:= nil;
end;

{ The NAMING fixes. Each rewrites a declaration and every use the index knows
  about -- project-wide -- and needs an open store. Until 1.37.0 a batch run
  applied one only when the config opted it in ("autofix": [...]); lane A7 made
  every fix default-ON (owner ruling), replacing the gate with per-finding
  SKIPs the fixer reports (dfm-referenced, with-block) and the one brake
  "autofix_off": [...]. One list, read by the fixer to route a finding to the
  rename engine. }
const
  NAMING_FIX_RULE_IDS: array[0..7] of string = (
    'method-pascalcase', 'local-var-casing', 'const-casing', 'field-name-prefix',
    'param-name-prefix', 'type-name-prefix', 'local-field-prefix', 'property-accessor-name');

function IsNamingFixRule(const ARuleId: string): Boolean;
var
  S: string;
begin
  for S in NAMING_FIX_RULE_IDS do
    if SameText(S, ARuleId) then Exit(True);
  Result:= False;
end;


{ Behaviour-CHANGING fixes: still applied by Fix-it/Fix-all, but tagged so a
  human/AI orchestrator is warned. off-by-one-count appends ' - 1' to a loop
  bound, which breaks an intentionally-inclusive loop.
  uppercase-compare-always-false recases the literal so a comparison that could
  NEVER be true becomes capable of being true -- that is the whole point of the
  fix, but it means a previously-dead branch starts executing, so a human has to
  confirm the branch was meant to run. }
const
  RISKY_FIX_RULE_IDS: array[0..1] of string = ('off-by-one-count', 'uppercase-compare-always-false');

  /// <summary>True iff the rule's registered fix is behaviour-CHANGING (not merely
  /// a redundant-code cleanup). Such fixes are still applied, but callers surface a
  /// 'risky' flag so a human/AI reviews before trusting a batch apply.</summary>
function IsRiskyFixRule(const ARuleId: string): Boolean;
var
  S: string;
  R: TRegisteredFixer;
  B: Boolean;
begin
  for S in RISKY_FIX_RULE_IDS do
    if SameText(S, ARuleId) then Exit(True);
  { autofix wave A0: a registered or sidecar fix declares its own risk }
  if Fixers.TryGetValue(ARuleId, R) and R.Risky then Exit(True);
  Result:= IsSidecarFixRule(ARuleId, B) and B;
end;

{ Fixable rules whose fix is offered ONLY for a single targeted finding (the IDE
  "Fix it" on one decl, or `lint-all --fix --fix-line/--fix-rule`), and DELIBERATELY
  EXCLUDED from the blanket batch (`lint-all --fix` / "Fix all"). Currently only
  missing-doc: batch-documenting every undocumented decl project-wide is what
  `document --project` is for (facts-only default + --stubs control); folding it
  into the blanket batch would inject TODO stubs across a whole project. }
const
  SINGLE_FIX_ONLY_RULE_IDS: array[0..0] of string = ('missing-doc');

  /// <summary>True iff the rule's registered fix is SINGLE-FIX-ONLY: applied for a
  /// single targeted finding (IDE "Fix it" / --fix-line + --fix-rule) but excluded
  /// from the blanket `lint-all --fix` batch so it does not mass-inject edits.</summary>
function IsSingleFixOnlyRule(const ARuleId: string): Boolean;
var
  S: string;
begin
  for S in SINGLE_FIX_ONLY_RULE_IDS do
    if SameText(S, ARuleId) then Exit(True);
  Result:= False;
end;

/// <summary>True iff S (trimmed) needs NO extra parentheses to be the operand of
/// a unary 'not'. That holds when S is either (a) a lone primary term -- an
/// identifier or dotted chain, optionally followed only by balanced call '(...)'
/// / index '[...]' groups and '.ident' segments, with NO top-level operator and
/// NO top-level whitespace -- OR (b) already a single fully-enclosing '(...)'
/// group (the opening paren balances exactly at the last character).
/// Errs toward False (compound): over-wrapping 'not (X)' is harmless, but
/// under-wrapping 'not a and b' silently changes meaning.</summary>
function IsSingleTokenAtom(const S: string): Boolean;  // dl:ok too-many-exit-points@5650 -- REVIEWED 2026-11-21 SLZ-S05: 6 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
var
  T    : string                           ;
  i    : Integer                          ;
  Depth: Integer                          ;
  C    : Char                             ;
  function IsIdentStart(Ch: Char): Boolean;  // dl:ok param-name-prefix@736a -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  begin Result:= IsNameStart(Ch); end;
  function IsIdentChar(Ch: Char): Boolean;  // dl:ok param-name-prefix@3a72 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  begin Result:= IsNameChar(Ch); end;
begin
  T:= Trim(S);
  if T = '' then Exit(False);

  { (b) already a single fully-enclosing '(...)' group: the leading '(' must
    balance to depth 0 only at the very last character (so '(a) and (b)' does
    NOT qualify -- its first '(' closes mid-string). }
  if T[1] = '(' then
  begin
    Depth:= 0;
    for i:= 1 to Length(T) do
    begin
      if T[i]      = '(' then Inc(Depth)
      else if T[i] = ')' then
      begin
        Dec(Depth);
        if (Depth = 0) then Exit(i = Length(T)); { balanced only at the end => atomic }
      end;
    end;
    Exit(False); { unbalanced }
  end;

  { (a) lone primary term. }
  if not IsIdentStart(T[1]) then Exit(False);
  Depth:= 0;
  i    := 1;
  while i <= Length(T) do
  begin
    C:= T[i];
    if (C = '(') or (C = '[') then Inc(Depth)
    else if (C = ')') or (C = ']') then begin
      Dec(Depth);
      if Depth < 0 then Exit(False);
    end
    else if Depth = 0 then
    begin
      { at top level, only identifier chars and a '.' between segments are allowed;
        anything else (whitespace, operator char, ',', ':', etc.) => compound. }
      if not (IsIdentChar(C) or (C = '.')) then Exit(False);
    end;
    Inc(i);
  end;
  Result:= (Depth = 0);
end; // begin

/// <summary>Builds the quick-fix text edits for the subset of AFindings whose
/// rule has a registered autofix (the FIXABLE_RULE_IDS set). Mechanical, no
/// type info:
///   self-assignment       -> delete the statement (DeleteStatement), never other code on its line;
///   redundant-parentheses -> strip the outer '(' ')' of the flagged span;
///   redundant-cast        -> no edit here: the gated path (DRagLint.Refactor.RedundantCast);
///   redundant-not-not     -> strip the two leading 'not' keywords;
///   redundant-as-tobject  -> strip the ' as TObject' suffix;
///   boolean-comparison-true -> X=True/X&lt;&gt;False->X; X=False/X&lt;&gt;True->not X;
///   reserved-word-casing  -> lowercase the keyword token;
///   redundant-assigned-free -> drop the 'if Assigned(X) then' guard;
///   off-by-one-count      -> append ' - 1' to the loop bound (RISKY);
///   unused-local          -> remove the dead declaration (AST-driven, grouped
///                            per file -- see below).
/// AFixableCount returns how many findings produced a fix. Rules without a fix
/// are silently skipped.</summary>
/// <remarks>Deliberately conservative: only rules whose fix is an exact,
/// side-effect-free text edit are wired. redundant-parentheses is fixed only
/// when the flagged span is single-line and literally starts with '(' and ends
/// with ')'. Best for non-overlapping findings; same-line multi-fixes are not
/// column-reconciled (the applier orders by line).
/// unused-local is the ONE rule here that is NOT per-finding: it is delegated,
/// once per file, to TAstChecker.BuildUnusedLocalFixEdits. Several dead names can
/// share one declaration, so whether that declaration may be deleted outright or
/// must have its name list spliced depends on every finding against it -- and the
/// emptied-'var'-block collapse depends on the whole section. Per-finding edits
/// here would delete still-used variables and stack overlapping deletes on one
/// line, so that grouping is load-bearing, not a tidiness choice.</remarks>
function BuildAutofixEdits(const AFindings: TArray<TLintFinding>; out AFixableCount: Integer): TArray<TTextEdit>;  // dl:ok method-too-long@6f09, deep-nesting@7b45, cyclomatic-complexity@1cba, cognitive-complexity@cbba -- REVIEWED 2026-12-27 INT29: now method-too-long 491, cyclomatic-complexity 161, cognitive-complexity 308, more branches of the same kind, the reason stands; SLZ-S05: measured 479 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain); REVIEWED 2026-12-25 INT28: one branch per fixable rule
var
  F    : TLintFinding                    ;
  E    : TTextEdit                       ;
  Cache: TDictionary<string, TStringList>;
  ParsedLines: TDictionary<string, TArray<string>>; { the lines as the parser reads them, of files with non-ASCII findings }
  SL   : TStringList                     ;
  Ln   : string                          ;
  Span : string                          ;
  Repl : string                          ;
  { autofix wave A0: (file=unit) pairs a sidecar fix needs in the uses clause }
  UsesWanted: TStringList                ;
  UsesDone  : TStringList                ;
  { AFindings without those another build of the routine still needs }
  Findings  : TArray<TLintFinding>       ;
  Why       : string                     ;

  { Records one in-line replacement of F's span [F.StartCol, AEndCol) with AText and counts it as fixable.
    The eleven single-line fixes below all ended in this same ten-line block (duplicate-code). }
  procedure AddReplaceEdit(const AF: TLintFinding; AEndCol: Integer; const AText: string);
  var
    Ed: TTextEdit;
  begin
    Ed:= Default(TTextEdit);
    Ed.FilePath:= AF.FilePath;
    Ed.Kind    := tekReplaceInLine;
    Ed.Line    := AF.StartLine;
    Ed.Col     := AF.StartCol;
    Ed.EndCol  := AEndCol;
    Ed.Text    := AText;
    Result:= Result + [Ed];
    Inc(AFixableCount);
  end; // procedure

  function LinesFor(const APath: string): TStringList;
  begin
    if not Cache.TryGetValue(APath, Result) then
    begin
      Result:= TStringList.Create;
      if TFile.Exists(APath) then TSourceFile.LoadLines(Result, APath);
      Cache.Add(APath, Result);
    end;
  end;

  { Does the parser, whose columns the finding carries, count the characters of the finding's lines as the text does? It reads a
    file without a mark as Windows-1252; a code page with two-byte characters gives other columns. }
  function ColumnsHold(const AFinding: TLintFinding): Boolean;
  begin
    Result:= True;
    var Text: TStringList:= LinesFor(AFinding.FilePath);
    for var L: Integer:= Max(AFinding.StartLine, 1) to Min(Max(AFinding.EndLine, AFinding.StartLine), Text.Count) do
      if not IsAsciiLine(Text[L - 1]) then
      begin
        var Parsed: TArray<string>;
        if not ParsedLines.TryGetValue(AFinding.FilePath, Parsed) then
        begin
          Parsed:= ReadSourceFileLines(AFinding.FilePath);
          ParsedLines.Add(AFinding.FilePath, Parsed);
        end;
        if (L > Length(Parsed)) or not SameColumns(Text[L - 1], Parsed[L - 1]) then Exit(False);
      end;
  end;

  { The name check for a fixer that answers for a whole file (it may pass over a finding): each edit that takes code away takes the
    name of one of the findings. One that fails spoils them all, for they may lean on each other. }
  function NamesGo(const ARule, APath: string; const AEdits: TArray<TTextEdit>): Boolean;
  begin
    Result:= True;
    if not MatchText(ARule, NAMED_DELETE_RULES) then Exit;
    var Names: TArray<string>:= [];
    for var One: TLintFinding in Findings do
      if SameText(One.RuleId, ARule) and SameText(One.FilePath, APath) then
      begin
        var Name: string:= NameOfFinding(One, LinesFor(APath));
        if Name = '' then Exit;
        Names:= Names + [Name];
      end;
    for var E: TTextEdit in AEdits do
      if not TakesOneOf(Names, E, LinesFor(APath)) then Result:= False;
    if Result then Exit;
    for var One: TLintFinding in Findings do
      if SameText(One.RuleId, ARule) and SameText(One.FilePath, APath) then NoteFixRefused(One, OTHER_NAME);
  end;
begin
  Result:= nil;
  AFixableCount:= 0;
  GTargetSkipped:= 0;
  GRefusals:= nil;
  GNoteRefusals:= True;
  Cache:= TDictionary<string, TStringList>.Create;
  ParsedLines:= TDictionary<string, TArray<string>>.Create;
  UsesWanted:= TStringList.Create;
  UsesDone  := TStringList.Create;
  try
    Findings:= nil;
    for F in AFindings do
      if TCompilerNeeds.FixIsGated(F.RuleId) then Inc(GTargetSkipped) { 2.8 D5FIX28 }
      else if not ColumnsHold(F) then NoteFixRefused(F, 'the code page of the file gives other columns than the parser; save the file as UTF-8')
      else if OtherBuildNeeds(F, LinesFor(F.FilePath), Why) then NoteFixRefused(F, Why)
      else Findings:= Findings + [F];
    for F in Findings do
    begin
      var OwnFrom: Integer:= Length(Result);   { this finding's edits start here -- stamped below }
      var FixesBefore: Integer:= AFixableCount;
      if SameText(F.RuleId, 'self-assignment') then
      begin
        { until 2.6.0 this deleted the whole line(s), with every other statement on them; RowCount:= RowCount on a property
          runs its setter, so only a target proved to be plain storage goes }
        var NotPlain: string;
        if not SelfAssignmentIsPlain(F, NotPlain) then NoteFixRefused(F, NotPlain)
        else if DeleteStatement(F, LinesFor(F.FilePath), E) then
        begin
          Result:= Result + [E];
          Inc(AFixableCount);
        end;
      end
      else if SameText(F.RuleId, 'redundant-parentheses') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          if (Length(Span) >= 2) and (Span[1] = '(') and (Span[Length(Span)] = ')') then
          begin
            Repl:= Copy(Span, 2, Length(Span) - 2); { strip the outer parens }
            { 2.12: `not(Up)` is `not Up`, never `notUp`; the same behind it: `if(Up)then` }
            if (F.StartCol > 1) and (Repl <> '') and IsNameChar(Ln[F.StartCol - 1]) and IsNameChar(Repl[1]) then Repl:= ' ' + Repl;
            if (F.EndCol <= Length(Ln)) and (Repl <> '') and IsNameChar(Ln[F.EndCol]) and IsNameChar(Repl[Length(Repl)]) then Repl:= Repl + ' ';
            AddReplaceEdit(F, F.EndCol, Repl);
          end;
        end; // if
      end // if
      { v(autofix-compare): `X = nil` -> `not Assigned(X)`, `X <> nil` -> `Assigned(X)`.
        The rule pins @warn to the whole exprBinary, so the span is the complete
        comparison. Note the polarity inversion: `= nil` means NOT assigned. }
      else if SameText(F.RuleId, 'nil-comparison') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          var NcOpAt : Integer:= Pos('<>', Span);
          var NcOpLen: Integer:= 2;
          var NcNeg  : Boolean:= False;   { True -> the fix needs a leading `not` }
          if NcOpAt <= 0 then
          begin
            NcOpAt := Pos('=', Span);
            NcOpLen:= 1;
            NcNeg  := True;               { `X = nil` is "not assigned" }
          end;
          if NcOpAt > 1 then
          begin
            var NcLhs: string:= Trim(Copy(Span, 1, NcOpAt - 1));
            var NcRhs: string:= Trim(Copy(Span, NcOpAt + NcOpLen, MaxInt));
            if SameText(NcRhs, 'nil') and (NcLhs <> '') and not EndsInCall(F.FilePath, F.StartLine, F.StartCol, NcLhs) then
            begin
              Repl:= 'Assigned(' + NcLhs + ')';
              if NcNeg then Repl:= 'not ' + Repl;
              AddReplaceEdit(F, F.EndCol, Repl);
            end;
          end;
        end; // if
      end
      { v(autofix-compare): `UpperCase(X) = 'ABC'` -> `SameText(X, 'ABC')` (and
        `<>` -> `not SameText(...)`). Only the STYLE variant of the rule reaches
        here -- the always-false variant is a separate rule id below, because
        rewriting THAT one to SameText would silently turn a never-matching test
        into a sometimes-matching one.
        The operator is located in the text BEFORE the first quote, so a literal
        containing '=' or '<>' ('a<>b') cannot be mistaken for the operator. }
      else if SameText(F.RuleId, 'uppercase-compare') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          var UcOpen: Integer:= Pos('(', Span);
          var UcClose: Integer:= 0;
          if UcOpen > 0 then
          begin
            var UcDepth: Integer:= 0;
            for var UcQ: Integer:= UcOpen to Length(Span) do
            begin
              if Span[UcQ] = '(' then Inc(UcDepth)
              else if Span[UcQ] = ')' then
              begin
                Dec(UcDepth);
                if UcDepth = 0 then
                begin
                  UcClose:= UcQ;
                  Break;
                end;
              end;
            end;
          end;
          if UcClose > UcOpen then
          begin
            var UcInner: string := Trim(Copy(Span, UcOpen + 1, UcClose - UcOpen - 1));
            var UcRest : string := Copy(Span, UcClose + 1, MaxInt);
            var UcQuote: Integer:= Pos('''', UcRest);
            if (UcInner <> '') and (UcQuote > 1) then
            begin
              var UcNeg: Boolean:= Copy(UcRest, 1, UcQuote - 1).Contains('<>');
              var UcLit: string := Trim(Copy(UcRest, UcQuote, MaxInt));
              if UcLit <> '' then
              begin
                Repl:= 'SameText(' + UcInner + ', ' + UcLit + ')';
                if UcNeg then Repl:= 'not ' + Repl;
                AddReplaceEdit(F, F.EndCol, Repl);
              end;
            end;
          end; // if
        end; // if
      end
      { v(autofix-compare): the always-false variant. The fix RECASES THE LITERAL
        to agree with the conversion (`UpperCase(X) = 'abc'` -> `... = 'ABC'`),
        which preserves the author's evident intent and makes the comparison
        capable of being true. Deliberately NOT a SameText rewrite: that also
        works, but it changes case-sensitivity as well as fixing the dead branch,
        and one behaviour change at a time is enough. Registered RISKY -- a test
        that could never pass can now pass, which is the point, but a human must
        confirm that was the intent. }
      else if SameText(F.RuleId, 'uppercase-compare-always-false') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          var AfOpen: Integer:= Pos('(', Span);
          if AfOpen > 1 then
          begin
            var AfFn   : string := Trim(Copy(Span, 1, AfOpen - 1));
            var AfClose: Integer:= 0;
            var AfDepth: Integer:= 0;
            for var AfQ: Integer:= AfOpen to Length(Span) do
            begin
              if Span[AfQ] = '(' then Inc(AfDepth)
              else if Span[AfQ] = ')' then
              begin
                Dec(AfDepth);
                if AfDepth = 0 then
                begin
                  AfClose:= AfQ;
                  Break;
                end;
              end;
            end;
            if AfClose > AfOpen then
            begin
              var AfRest : string := Copy(Span, AfClose + 1, MaxInt);
              var AfQuote: Integer:= Pos('''', AfRest);
              if AfQuote > 0 then
              begin
                var AfLit: string:= Trim(Copy(AfRest, AfQuote, MaxInt));
                var AfNew: string;
                { Recase toward the conversion the code already performs. }
                AfNew:= if ContainsText(AfFn, 'upper') then UpperCase(AfLit) else LowerCase(AfLit);
                if (AfLit <> '') and (AfNew <> AfLit) then
                  AddReplaceEdit(F, F.EndCol, Copy(Span, 1, AfClose + AfQuote - 1) + AfNew);
              end;
            end;
          end; // if
        end; // if
      end
      { redundant-cast has no text fix: DRagLint.Refactor.RedundantCast proves it from ref_types and writes through
        the compile gate (lint --fix --fix-rule redundant-cast --project). }
      else if SameText(F.RuleId, 'redundant-not-not') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        { span covers 'not not X' (the outer exprUnary). Strip the two leading
          'not' keywords + their trailing whitespace; the remainder is X. }
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          var Rest: string:= Span;
          var Ok: Boolean:= True ;
          { consume 'not' then >=1 whitespace, twice }
          for var Pass: Integer:= 1 to 2 do
          begin
            var LR: string:= TrimLeft(Rest);
            if (Length(LR) >= 3) and SameText(Copy(LR, 1, 3), 'not') and ((Length(LR) = 3) or (LR[4] <= ' ')) then Rest:= TrimLeft(Copy(LR, 4, MaxInt))  // dl:ok magic-literal@1139 -- REVIEWED 2026-10-28: Pascal keyword length (not) and its 1-based follow index
            else
            begin
              Ok:= False;
              Break;
            end;
          end;
          if Ok and (Rest <> '') then
          begin
            AddReplaceEdit(F, F.EndCol, Rest);
          end;
        end; // if
      end // if
      else if SameText(F.RuleId, 'redundant-as-tobject') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        { span covers 'X as TObject' (the exprBinary). Find the depth-0 whole-word
          'as' keyword; the lhs before it is X. }
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          { scan for ' as ' at bracket depth 0 (whole word, case-insensitive) }
          var Depth: Integer:= 0;
          var AsPos: Integer:= 0;
          for var K: Integer:= 2 to Length(Span) - 2 do
          begin
            var Ch: Char:= Span[K];
            if (Ch = '(') or (Ch = '[') then Inc(Depth)
            else if (Ch = ')') or (Ch = ']') then Dec(Depth)
            else if (Depth = 0) and (Span[K - 1] <= ' ') and SameText(Copy(Span, K, 2), 'as') and ((K + 2 > Length(Span)) or (Span[K + 2] <= ' ')) then
            begin
              AsPos:= K;
              Break;
            end;
          end;
          if AsPos > 1 then
          begin
            Repl:= TrimRight(Copy(Span, 1, AsPos - 1));
            { only a bare identifier whose declared type is known and is not interface-looking (I + capital):
              IFoo as TObject is the only way from an interface to its instance, never redundant. }
            if (Repl <> '') and TRegEx.IsMatch(Repl, '^[A-Za-z_]\w*$') and (DeclTypeOf(F.FilePath, F.StartLine, Repl) <> '') and
               not TRegEx.IsMatch(DeclTypeOf(F.FilePath, F.StartLine, Repl), '^I[A-Z]') then
            begin
              AddReplaceEdit(F, F.EndCol, Repl);
            end;
          end;
        end; // if
      end // if
      else if SameText(F.RuleId, 'boolean-comparison-true') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        { span covers 'X op bool', op is '=' or '<>', bool is True or False.
          Scan for the LAST depth-0 '=' or '<>' operator; split into lhs/op/rhs.
          positive (= True / <> False) -> lhs; negative (= False / <> True) ->
          'not ' + (lhs, parenthesized when not a single-token atom). }
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          var Depth: Integer:= 0;
          var OpPos: Integer:= 0;
          var OpLen: Integer:= 0;
          for var K: Integer:= 1 to Length(Span) do
          begin
            var Ch: Char:= Span[K];
            if (Ch = '(') or (Ch = '[') then Inc(Depth)
            else if (Ch = ')') or (Ch = ']') then Dec(Depth)
            else if Depth = 0 then
            begin
              if (K < Length(Span)) and (Ch = '<') and (Span[K + 1] = '>') then
              begin
                OpPos:= K;
                OpLen:= 2;
              end
              else if Ch = '=' then
              begin
                OpPos:= K;
                OpLen:= 1;
              end;
            end;
          end;
          if OpPos > 1 then
          begin
            var LhsText: string:= Trim(Copy(Span, 1, OpPos - 1))         ;
            var OpText : string:= Copy(Span, OpPos, OpLen)               ;
            var RhsText: string:= Trim(Copy(Span, OpPos + OpLen, MaxInt));
            var IsTrue : Boolean:= SameText(RhsText, 'True' );
            var IsFalse: Boolean:= SameText(RhsText, 'False');
            var Positive: Boolean                                        ;
            if (LhsText <> '') and (IsTrue or IsFalse) then
            begin
              { (= True) or (<> False) => positive; (= False) or (<> True) => negative }
              Positive:= if OpText = '=' then IsTrue else IsFalse;
              if Positive then Repl:= LhsText
              else if IsSingleTokenAtom(LhsText) then Repl:= 'not ' + LhsText
              else Repl:= 'not (' + LhsText + ')';
              AddReplaceEdit(F, F.EndCol, Repl);
            end; // if
          end; // if
        end; // if
      end // if
      else if SameText(F.RuleId, 'reserved-word-casing') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        { span covers the keyword token; keywords are case-insensitive and have no
          reference sites, so lowercasing the span is a safe local edit. }
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          if (Span <> '') and (Span <> LowerCase(Span)) then
          begin
            AddReplaceEdit(F, F.EndCol, LowerCase(Span));
          end;
        end; // if
      end // if
      else if SameText(F.RuleId, 'redundant-assigned-free') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        { span covers 'if Assigned(X) then <stmt>;'. Take the text after the
          delimited 'then' keyword (whole word, not a substring of an identifier)
          to end of span. The Assigned guard is redundant -- Free is nil-safe. }
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          var Depth  : Integer:= 0;
          var ThenEnd: Integer:= 0; { 1-based index one past the 'then' }
          var LS: string:= LowerCase(Span);
          for var K: Integer:= 1 to Length(Span) - 3 do  // dl:ok magic-literal@c578 -- REVIEWED 2026-10-28: length of keyword then, minus one
          begin
            var Ch: Char:= Span[K];
            if (Ch = '(') or (Ch = '[') then Inc(Depth)
            else if (Ch = ')') or (Ch = ']') then Dec(Depth)
            else if (Depth = 0) and (Copy(LS, K, 4) = 'then') and ((K = 1) or (Span[K - 1] <= ' ') or (Span[K - 1] = ')')) and ((K + 4 > Length(Span)) or (Span[K + 4] <= ' ')) then  // dl:ok magic-literal@66b2, boolean-expression-complexity@66b2 -- REVIEWED 2026-11-21 SLZ-S05: 6 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
            begin
              ThenEnd:= K + 4;  // dl:ok magic-literal@5223 -- REVIEWED 2026-10-28: length of keyword then
              Break;
            end;
          end;
          if ThenEnd > 0 then
          begin
            Repl:= TrimLeft(Copy(Span, ThenEnd, MaxInt));
            if Repl <> '' then
            begin
              AddReplaceEdit(F, F.EndCol, Repl);
            end;
          end;
        end; // if
      end // if
      else if SameText(F.RuleId, 'off-by-one-count') and (F.StartLine = F.EndLine) and (F.EndCol > F.StartCol) then
      begin
        { span covers the loop end-bound (X.Count / Length(X)). Append ' - 1'.
          BEHAVIOUR-CHANGING (tagged risky via IsRiskyFixRule). The bound is
          isolated by 'to .. do', so no precedence hazard. }
        SL:= LinesFor(F.FilePath);
        if InRange(F.StartLine, 1, SL.Count) then
        begin
          Ln:= SL[F.StartLine - 1];
          Span:= Copy(Ln, F.StartCol, F.EndCol - F.StartCol);
          if Trim(Span) <> '' then
            AddReplaceEdit(F, F.EndCol, Span + ' - 1');
        end; // if
      end; // if

      { autofix wave A0: a REGISTERED per-finding fixer, else a SIDECAR fix, for
        an id the legacy chain above does not own -- a registered id never
        doubles a legacy one. A sidecar "uses" unit is collected per file and
        added once, after the loop. }
      if not IsLegacyFixRule(F.RuleId) then
      begin
        var RegFx: TRegisteredFixer;
        var RegEdits: TArray<TTextEdit>:= nil;
        if Fixers.TryGetValue(F.RuleId, RegFx) and Assigned(RegFx.Finding) then
        begin
          { 1.38: the fix's output needs a newer compiler than the run targets }
          if IsGatedByTarget(RegFx.NeedsCompiler, ActiveTargetCompiler) then Inc(GTargetSkipped)
          else RegEdits:= RegFx.Finding(F, LinesFor(F.FilePath));
        end
        else if (F.FixKind <> lfkNone) and Assigned(GSidecarFixer) then
          RegEdits:= GSidecarFixer(F, LinesFor(F.FilePath));
        if (Length(RegEdits) > 0) and (F.FixKind <> lfkNone) and (F.FixUses <> '') and not HasPlaceForUses(LinesFor(F.FilePath)) then
        begin
          NoteFixRefused(F, Format(NO_PLACE_FOR_USES, [F.FixUses]));
          RegEdits:= nil;
        end;
        if FixLosesText(RegEdits, LinesFor(F.FilePath), Why) then
        begin
          NoteFixRefused(F, Why);
          RegEdits:= nil;
        end;
        if Length(RegEdits) > 0 then
        begin
          Insert(RegEdits, Result, Length(Result));   { append }
          Inc(AFixableCount);
          if (F.FixKind <> lfkNone) and (F.FixUses <> '') then UsesWanted.AddPair(F.FilePath, F.FixUses);
        end;
      end;
      { ATTRIBUTION: every edit this finding produced -- on its line or not (a uses
        entry, a FreeAndNil in the destructor, the doc lines above) -- names it. }
      for var OwnI: Integer:= OwnFrom to High(Result) do
      begin
        if Result[OwnI].Owner = '' then Result[OwnI].Owner:= FixOwnerKey(F);
        Result[OwnI].MarkSeen(LinesFor(Result[OwnI].FilePath));
        Result[OwnI].OwnWords:= Result[OwnI].OwnWords + #10 + F.FixText;
      end;
      { two findings of one rule on one line have one owner, so DeferConflictingFixes takes their edits for one fix:
        `((P)) and` was written twice and became `(P)nd` }
      var Meets: Boolean:= MeetsOwnEdits(Result, OwnFrom);
      if Meets or not TakesNameAway(F, Result, OwnFrom, LinesFor(F.FilePath)) then
      begin
        NoteFixRefused(F, if Meets then SAME_CODE else OTHER_NAME);
        SetLength(Result, OwnFrom);
        AFixableCount:= FixesBefore;
      end;
    end; // for

    { unused-local is handled per FILE, not per finding: several dead names can
      share one declaration, and whether a declaration may be deleted outright
      (vs. having its name list spliced) depends on ALL the findings against it.
      Emitting one edit per finding -- the obvious shape -- deletes live
      variables and stacks overlapping deletes on the same line. Grouping also
      keeps at most one edit per declaration, so the applier never sees an
      overlap. Driven off the AST in TAstChecker, next to the check itself. }
    var ULFiles: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for F in Findings do
        if SameText(F.RuleId, 'unused-local') and (F.FilePath <> '') then
          ULFiles.AddOrSetValue(F.FilePath, True);
      for var ULPath: string in ULFiles.Keys do
      begin
        var ULFixed: Integer:= 0;
        var ULEdits: TArray<TTextEdit>:=
          DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits(ULPath, Findings, ULFixed);
        if NamesGo('unused-local', ULPath, ULEdits) and (Length(ULEdits) > 0) then
        begin
          Result:= Result + ULEdits;
          Inc(AFixableCount, ULFixed);
        end;
      end;
    finally
      ULFiles.Free;
    end;

    { autofix wave A0: registered PER-FILE fixers, once per file that has a
      finding of the rule (the unused-local shape above, generalised). }
    for var FxPair: TPair<string, TRegisteredFixer> in Fixers do
    begin
      if (not Assigned(FxPair.Value.PerFile)) or IsLegacyFixRule(FxPair.Key) then Continue;
      if IsGatedByTarget(FxPair.Value.NeedsCompiler, ActiveTargetCompiler) then
      begin
        for F in AFindings do
          if SameText(F.RuleId, FxPair.Key) then Inc(GTargetSkipped);
        Continue;
      end;
      var FxFiles: TStringList:= TStringList.Create(dupIgnore, True, False);
      try
        for F in Findings do
          if SameText(F.RuleId, FxPair.Key) and (F.FilePath <> '') then FxFiles.Add(F.FilePath);
        for var FxPath: string in FxFiles do
        begin
          var FxFixed: Integer:= 0;
          var FxEdits: TArray<TTextEdit>:= FxPair.Value.PerFile(FxPath, Findings, FxFixed);
          if NamesGo(FxPair.Key, FxPath, FxEdits) and (Length(FxEdits) > 0) then
          begin
            Insert(FxEdits, Result, Length(Result));    { append }
            Inc(AFixableCount, FxFixed);
          end;
        end;
      finally
        FxFiles.Free;
      end;
    end;

    { the "uses" units sidecar fixes asked for, once per (file, unit) }
    for var UI: Integer:= 0 to UsesWanted.Count - 1 do
    begin
      var UE: TTextEdit;
      var UKey: string:= LowerCase(UsesWanted.Names[UI] + '|' + UsesWanted.ValueFromIndex[UI]);
      if UsesDone.IndexOf(UKey) >= 0 then Continue;
      UsesDone.Add(UKey);
      if EnsureImplUses(UsesWanted.Names[UI], LinesFor(UsesWanted.Names[UI]), UsesWanted.ValueFromIndex[UI], UE) then
      begin
        UE.MarkSeen(LinesFor(UE.FilePath));
        Result:= Result + [UE];
      end;
    end;
  finally
    GNoteRefusals:= False;
    for SL in Cache.Values do SL.Free;
    Cache.Free;
    ParsedLines.Free;
    UsesWanted.Free;
    UsesDone.Free;
  end; // try
end; // begin

function WrapInTryFinally(const APath: string; ALines: TStrings; AFirstLine, ALastLine: Integer;
  const AFinallyText, AIndent: string; out AEdit: TTextEdit): Boolean;
const
  STEP = '  ';
var
  SB: TStringBuilder;
  L : Integer       ;
begin
  AEdit:= Default(TTextEdit);
  Result:= (AFirstLine >= 1) and (ALastLine >= AFirstLine) and (ALastLine <= ALines.Count);
  if not Result then Exit;
  SB:= TStringBuilder.Create;
  try
    SB.Append(AIndent + 'try');
    for L:= AFirstLine to ALastLine do
      if Trim(ALines[L - 1]) = '' then SB.Append(sLineBreak)
      else SB.Append(sLineBreak + STEP + ALines[L - 1]);
    SB.Append(sLineBreak + AIndent + 'finally');
    for var FL: string in AFinallyText.Replace(#13#10, #10).Split([#10]) do
      SB.Append(sLineBreak + AIndent + STEP + FL);
    SB.Append(sLineBreak + AIndent + 'end;');
    AEdit.FilePath  := APath;
    AEdit.Kind      := tekReplaceLines;
    AEdit.Line      := AFirstLine;
    AEdit.EndLine   := ALastLine;
    AEdit.Text      := SB.ToString;
    AEdit.ExpectText:= ALines[AFirstLine - 1];
  finally
    SB.Free;
  end;
end;

{ The last code token before (ALine, ACol), lower-cased: a word, one character, ':=' for an assignment sign and a quote
  for a string; '' at the top of the file. AOtherBranch: an $ELSE directive stands between that token and the position. }
function CodeTokenBefore(ALines: TStrings; ALine, ACol: Integer; out AOtherBranch: Boolean): string;
type
  TInside = (inCode, inBrace, inParen, inText);
const
  BLANKS = [#0..' '];
  TEXT_QUOTE = '''''''';   { opens and closes a multi-line string }
var
  Inside : TInside;
  S, Tok : string ;
  L, P, Q: Integer;

  procedure Token(const AText: string);
  begin
    Tok:= AText;
    AOtherBranch:= False;
  end;

  { the comment body at P: the mark of an $ELSE / $ELSEIF }
  procedure SeeDirective(AFrom: Integer);
  begin
    if StartsText('$ELSE', Copy(S, AFrom, MaxInt)) then AOtherBranch:= True;
  end;

begin
  Tok:= '';
  AOtherBranch:= False;
  Inside:= inCode;
  for L:= 1 to Min(ALine, ALines.Count) do
  begin
    S:= ALines[L - 1];
    if L = ALine then S:= Copy(S, 1, ACol - 1);
    P:= 1;
    while P <= Length(S) do
      case Inside of
        inBrace, inParen:
          begin
            Q:= Pos(if Inside = inBrace then '}' else '*)', S, P);
            if Q = 0 then Break;
            P:= Q + (if Inside = inBrace then 1 else 2);
            Inside:= inCode;
          end;
        inText:
          begin
            if not TrimLeft(S).StartsWith(TEXT_QUOTE) then Break;
            P:= Pos(TEXT_QUOTE, S) + Length(TEXT_QUOTE);
            Inside:= inCode;
          end;
      else
        if CharInSet(S[P], BLANKS) then Inc(P)
        else if (S[P] = '/') and (Copy(S, P + 1, 1) = '/') then Break
        else if S[P] = '{' then
        begin
          SeeDirective(P + 1);
          Inside:= inBrace;
          Inc(P);
        end
        else if (S[P] = '(') and (Copy(S, P + 1, 1) = '*') then
        begin
          SeeDirective(P + 2);
          Inside:= inParen;
          Inc(P, 2);
        end
        else if S[P] = '''' then
        begin
          Token('''');
          if TrimRight(Copy(S, P, MaxInt)) = TEXT_QUOTE then
          begin
            Inside:= inText;
            Break;
          end;
          Q:= Pos('''', S, P + 1);
          if Q = 0 then Break;   { a doubled quote reads as two strings in a row: the same token }
          P:= Q + 1;
        end
        else if IsNameChar(S[P]) then
        begin
          Q:= P;
          while (Q <= Length(S)) and IsNameChar(S[Q]) do Inc(Q);
          { &begin is a name, not the word }
          Token((if Tok = '&' then '&' else '') + LowerCase(Copy(S, P, Q - P)));
          P:= Q;
        end
        else if (S[P] = ':') and (Copy(S, P + 1, 1) = '=') then
        begin
          Token(':=');
          Inc(P, 2);
        end
        else
        begin
          Token(S[P]);
          Inc(P);
        end;
      end;
  end;
  Result:= Tok;
end;

function StatementCanGo(ALines: TStrings; ALine, ACol: Integer; out AReason: string): Boolean;
var
  Before     : string ;
  OtherBranch: Boolean;
begin
  Before:= CodeTokenBefore(ALines, ALine, ACol, OtherBranch);
  AReason:= '';
  if not MatchStr(Before, [';', 'begin', 'try', 'repeat', 'except', 'finally', 'initialization', 'finalization']) then
    AReason:= Format('it is the one statement after `%s`; without it the next statement would take its place', [Before])
  else if OtherBranch then
    AReason:= 'an {$ELSE} stands before it';
  Result:= AReason = '';
end;

function DeleteStatement(const AFinding: TLintFinding; ALines: TStrings; out AEdit: TTextEdit): Boolean;
var
  Why        : string ;
  First, Last: string ;
  Tail       : Integer;
  Before     : string ;
  After      : string ;
  Span       : string ;
  Lead       : Integer;
begin
  AEdit:= Default(TTextEdit);
  Result:= False;
  if (AFinding.StartLine < 1) or (AFinding.EndLine < AFinding.StartLine) or (AFinding.EndLine > ALines.Count) then Exit;
  First:= ALines[AFinding.StartLine - 1];
  Last := ALines[AFinding.EndLine - 1];
  if (AFinding.StartCol < 1) or (AFinding.StartCol > Length(First) + 1) or (AFinding.EndCol < 1) or (AFinding.EndCol > Length(Last) + 1) then Exit;
  { the span, then blanks, then one optional ';' }
  Tail:= AFinding.EndCol;
  while (Tail <= Length(Last)) and CharInSet(Last[Tail], [' ', #9]) do Inc(Tail);
  if (Tail <= Length(Last)) and (Last[Tail] = ';') then Inc(Tail) else Tail:= AFinding.EndCol;
  Before:= Copy(First, 1, AFinding.StartCol - 1);
  After := Copy(Last, Tail, MaxInt);
  if not StatementCanGo(ALines, AFinding.StartLine, AFinding.StartCol, Why) then
  begin
    NoteFixRefused(AFinding, Why);
    Exit;
  end;
  // another build may complete the statement: `X:= X {$IFDEF A} + 1 {$ENDIF};`
  Span:= Copy(First, AFinding.StartCol, if AFinding.StartLine = AFinding.EndLine then Tail - AFinding.StartCol else MaxInt);
  for var I: Integer:= AFinding.StartLine + 1 to AFinding.EndLine do Span:= Span + ' ' + ALines[I - 1];  // dl:ok concat-in-loop@84a2 -- REVIEWED 2026-12-25 CLAIMS27-B: the few lines of one statement
  if not Copy(Last, 1, Tail - 1).EndsWith(';') then
  begin
    var Next: Integer:= AFinding.EndLine;
    while (Next < ALines.Count) and (Trim(ALines[Next]) = '') do Inc(Next);
    var Follow: string:= if (Trim(After) = '') and (Next < ALines.Count) then ALines[Next] else After;
    if TRegEx.IsMatch(Follow, '^\s*(\{|\(\*)\$if', [roIgnoreCase]) then Span:= Span + Follow;
  end;
  if Span.Contains('{$') or Span.Contains('(*$') then
  begin
    NoteFixRefused(AFinding, 'a conditional directive stands inside the statement');
    Exit;
  end;
  if TRegEx.IsMatch(Before + After, 'dl:ok\b', [roIgnoreCase]) then
  begin
    NoteFixRefused(AFinding, 'its line carries a dl:ok review, which would move to other code');
    Exit;
  end;
  AEdit.FilePath:= AFinding.FilePath;
  if (Trim(Before) = '') and (Trim(After) = '') then
  begin
    { nothing else on the line(s): drop them whole }
    AEdit.Kind      := tekDeleteLines;
    AEdit.Line      := AFinding.StartLine;
    AEdit.EndLine   := AFinding.EndLine;
    Exit(True);
  end;
  if AFinding.StartLine <> AFinding.EndLine then
  begin
    NoteFixRefused(AFinding, 'it spans lines and shares one of them with other code or a comment');
    Exit;
  end;
  { a statement that ENDS its line takes the blanks before it along, so
    `X := 1; Foo;` becomes `X := 1;`, not `X := 1; ` }
  Lead:= AFinding.StartCol;
  if Trim(After) = '' then
    while (Lead > 1) and CharInSet(First[Lead - 1], [' ', #9]) do Dec(Lead)
  { and one between two others takes the blanks after it, so what follows keeps the indent or the one blank }
  else if (Lead = 1) or CharInSet(First[Lead - 1], [' ', #9]) then
    while (Tail <= Length(First)) and CharInSet(First[Tail], [' ', #9]) do Inc(Tail);
  AEdit.Kind      := tekReplaceInLine;
  AEdit.Line      := AFinding.StartLine;
  AEdit.Col       := Lead;
  AEdit.EndCol    := Tail;
  AEdit.Text      := '';
  AEdit.ExpectText:= Copy(First, Lead, Tail - Lead);
  { an empty guard would make the edit unguarded }
  Result:= AEdit.ExpectText <> '';
end;

{ A comma-first uses clause (`  , Unit` per line, the lone `;` on its own last line): the line to insert
  BEFORE (0-based index of the terminator) and the exact `<indent>, ` prefix the clause already uses.
  False for any other layout, which keeps the plain insertion. }
function CommaFirstLayout(ALines: TStrings; AUsesAt: Integer; out ATermAt: Integer; out APrefix: string): Boolean;
var
  M, K: Integer;
  T   : string ;
begin
  Result:= False;
  ATermAt:= -1;
  APrefix:= '';
  for M:= AUsesAt + 1 to ALines.Count - 1 do
  begin
    T:= Trim(ALines[M]);
    if T = ';' then
    begin
      ATermAt:= M;
      Break;
    end;
    if T.Contains(';') then Exit;   { the terminator shares a line with an entry: not this layout }
    if (APrefix = '') and T.StartsWith(',') then
    begin
      K:= Length(ALines[M]) - Length(TrimLeft(ALines[M])) + 1;   { the comma's column }
      Inc(K);
      while (K <= Length(ALines[M])) and (ALines[M][K] = ' ') do Inc(K);
      APrefix:= Copy(ALines[M], 1, K - 1);
    end;
  end;
  Result:= (ATermAt > AUsesAt) and (APrefix <> '');
end;

// S with its comments (brace, paren-star, and double slash to the end) blanked out, column for column, carrying an
// unclosed brace / paren-star comment over to the next line through AInBrace / AInParen;
// a quoted string is kept as it is (a dpr's `in 'x.pas'`)
function CodeOfLine(const S: string; var AInBrace, AInParen: Boolean): string;
var
  I      : Integer;
  K      : Integer;
  InQuote: Boolean;
begin
  Result := S;
  InQuote:= False;
  I:= 1;
  while I <= Length(S) do
  begin
    K:= I;
    if AInBrace then
      AInBrace:= S[I] <> '}'
    else if AInParen then
    begin
      if (S[I] = '*') and (I < Length(S)) and (S[I + 1] = ')') then
      begin
        AInParen:= False;
        Inc(I);
      end;
    end
    else if InQuote or (S[I] = '''') then
    begin
      InQuote:= (not InQuote) or (S[I] <> '''');
      K:= 0;
    end
    else if S[I] = '{' then AInBrace:= True
    else if (S[I] = '(') and (I < Length(S)) and (S[I + 1] = '*') then
    begin
      AInParen:= True;
      Inc(I);
    end
    else if (S[I] = '/') and (I < Length(S)) and (S[I + 1] = '/') then
    begin
      Result:= Copy(Result, 1, I - 1);
      Exit;
    end
    else K:= 0;
    { K..I is comment text: blank it }
    if K > 0 then
      while K <= I do
      begin
        Result[K]:= ' ';
        Inc(K);
      end;
    Inc(I);
  end;
end;

{ ALines with every comment blanked out, line for line. The caller frees it. }
function CodeLines(ALines: TStrings): TStringList;
begin
  Result:= TStringList.Create;
  var InBrace: Boolean:= False;
  var InParen: Boolean:= False;
  for var Line: string in ALines do Result.Add(CodeOfLine(Line, InBrace, InParen));
end;

{ The 0-based line of the uses clause a name goes into: that of the implementation section, else the first of the file; -1 = none. }
function UsesClauseAt(ACode: TStrings): Integer;
begin
  Result:= -1;
  var InImplementation: Boolean:= False;
  for var M: Integer:= 0 to ACode.Count - 1 do
  begin
    var T: string:= LowerCase(Trim(ACode[M]));
    if T = 'implementation' then InImplementation:= True;
    if (T <> 'uses') and not T.StartsWith('uses ') then Continue;
    if InImplementation then Exit(M);
    if Result < 0 then Result:= M;
  end;
end;

{ A file without a uses clause for its code: the 0-based line a new one goes below, `implementation` or the heading of a program or a
  library. -1 = no such line, or code or an include directive comes first behind it: the clause may be in the include file. }
function NewClauseBelow(ALines, ACode: TStrings): Integer;
const
  INCLUDE_TEXT = '\{\$I(NCLUDE)?\s+[^\s+\-]|\(\*\$I(NCLUDE)?\s+[^\s+\-]';
begin
  Result:= -1;
  var IsProgram: Boolean:= False;
  for var M: Integer:= 0 to ACode.Count - 1 do
  begin
    var T: string:= LowerCase(Trim(ACode[M]));
    if T = '' then Continue;
    IsProgram:= TRegEx.IsMatch(T, '^(program|library)\s[^;]*;$');
    if IsProgram then Result:= M;
    Break;
  end;
  if not IsProgram then
    for var M: Integer:= 0 to ACode.Count - 1 do
      if SameText(Trim(ACode[M]), 'implementation') then
      begin
        Result:= M;
        Break;
      end;
  if Result < 0 then Exit;
  var IncludeRe: TRegEx:= TRegEx.Create(INCLUDE_TEXT, [roIgnoreCase]);
  for var M: Integer:= Result + 1 to ALines.Count - 1 do
  begin
    if IncludeRe.IsMatch(ALines[M]) then Exit(-1);
    if Trim(ACode[M]) <> '' then Break;
  end;
end;

function HasPlaceForUses(ALines: TStrings): Boolean;
begin
  var Code: TStringList:= CodeLines(ALines);
  try
    Result:= (UsesClauseAt(Code) >= 0) or (NewClauseBelow(ALines, Code) >= 0);
  finally
    Code.Free;
  end;
end;

function EndsInCall(const APath: string; ALine, AColumn: Integer; const AText: string): Boolean;
begin
  Result:= False;
  if AutofixStore = nil then Exit;
  var Last: Integer:= Length(AText.TrimRight);
  if (Last > 0) and (AText[Last] = ')') then
  begin
    var Depth: Integer:= 0;
    repeat
      if AText[Last] = ')' then Inc(Depth)
      else if AText[Last] = '(' then Dec(Depth);
      Dec(Last);
    until (Depth = 0) or (Last = 0);
    Last:= Length(Copy(AText, 1, Last).TrimRight);
  end;
  var First: Integer:= Last;
  while (First > 0) and IsNameChar(AText[First]) do Dec(First);
  if First = Last then Exit;
  var Own: TArray<TSymbol>:= AutofixStore.FindSymbolsByFile(APath);
  if Length(Own) = 0 then Exit;
  var Target: Int64:= AutofixStore.FindReferenceAt(Own[0].FileId, ALine, AColumn + First).SymbolId;
  Result:= (Target > 0) and CanBeCallTarget(AutofixStore.GetSymbolById(Target).Kind);
end;

{ Inserts AUnit into the uses clause of the implementation section, as ONE edit; see the declaration. }
function BuildImplUsesEdit(const APath, AUnit: string; ALines: TStrings; out AEdit: TTextEdit): Boolean;
var
  UsesAt: Integer;
  TermAt: Integer;
  Prefix: string ;
const
  USES_KW = 'uses';
begin
  AEdit:= Default(TTextEdit);
  AEdit.FilePath:= APath;
  var Code: TStringList:= CodeLines(ALines);
  try
    UsesAt:= UsesClauseAt(Code);
    if UsesAt < 0 then
    begin
      var Below: Integer:= NewClauseBelow(ALines, Code);
      if Below < 0 then Exit(False);
      AEdit.Kind:= tekInsertLines;
      AEdit.Line:= Below + 1;            { 1-based: insert AFTER the heading }
      AEdit.Text:= NEW_USES_CLAUSE + AUnit + ';';
      Exit(True);
    end;
  finally
    Code.Free;
  end;
  if SameText(Trim(ALines[UsesAt]), USES_KW) and CommaFirstLayout(ALines, UsesAt, TermAt, Prefix) then
  begin
    { follow the clause's own layout: , Unit on its own line before the lone ; }
    AEdit.Kind:= tekInsertLines;
    AEdit.Line:= TermAt;                 { 1-based line TermAt = the line above the terminator }
    AEdit.Text:= Prefix + AUnit;
  end
  else if SameText(Trim(ALines[UsesAt]), USES_KW) then
  begin
    AEdit.Kind   := tekInsertLines;
    AEdit.Line   := UsesAt + 1;          { 1-based: insert AFTER the 'uses' line }
    AEdit.Text   := '  ' + AUnit + ',';
  end
  else
  begin
    { 'uses A, B;' -- inject immediately after the keyword, which keeps the
      edit to one line and cannot disturb a continuation line below it }
    AEdit.Kind:= tekInsertInLine;
    AEdit.Line:= UsesAt + 1;
    AEdit.Col := Pos(USES_KW, LowerCase(ALines[UsesAt])) + Length(USES_KW);
    AEdit.Text:= ' ' + AUnit + ',';
  end;
  Result:= True;
end;
function EnsureImplUses(const APath: string; ALines: TStrings; const AUnit: string; out AEdit: TTextEdit): Boolean;
var
  UnitNameRe: string ;
  InUses    : Boolean;
  InBrace   : Boolean;
  InParen   : Boolean;
  Code      : string ;
  EntryRe   : TRegEx ;
  T         : string ;
begin
  AEdit:= Default(TTextEdit);
  Result:= False;
  if AUnit = '' then Exit;
  var ForTarget: string:= TCompilerNeeds.UnitFor(AUnit);
  if ForTarget <> AUnit then Exit(EnsureImplUses(APath, ALines, ForTarget, AEdit));
  { scan every uses clause (from the keyword to its ';') for AUnit as a whole name; the unit-scope alias counts too
    (System.Math is the same unit as Math: adding both is E2004). Comments are cut first (v210 N30, F1): a ';' or a
    unit name inside an entry's comment neither ends the clause nor counts as an entry. }
  UnitNameRe:= TRegEx.Escape(AUnit);
  if AUnit.StartsWith('System.', True) then UnitNameRe:= '(?:System\.)?' + TRegEx.Escape(Copy(AUnit, Length('System.') + 1, MaxInt));
  EntryRe:= TRegEx.Create('(^|[\s,])' + UnitNameRe + '\s*([,;]|$|\s+in\s)', [roIgnoreCase]);
  var UsesRe: TRegEx:= TRegEx.Create('^((interface|implementation)\s+)?uses\b');
  InUses := False;
  InBrace:= False;
  InParen:= False;
  for var Line in ALines do
  begin
    Code:= CodeOfLine(Line, InBrace, InParen);
    T:= LowerCase(Trim(Code));
    if UsesRe.IsMatch(T) then InUses:= True;
    if InUses then
    begin
      if EntryRe.IsMatch(Code) then Exit;
      if Code.Contains(';') then InUses:= False;
    end;
  end;
  Result:= BuildImplUsesEdit(APath, AUnit, ALines, AEdit);
end;

function DeclTypeOf(const APath: string; ALine: Integer; const AName: string): string;
const
  LF = 10;
var
  PF    : TParsedFile;
  Row   : Integer    ;
  B     : Integer    ;
  LineAt: Integer    ;
  Txt   : string     ;
  Col   : Integer    ;
begin
  Result:= '';
  if (AName = '') or (ALine < 1) or not TFile.Exists(APath) then Exit;
  PF:= TAstParseCache.Get(APath);
  if PF.Tree = nil then Exit;
  { byte offset of line ALine (the parsed source is offset-preserving) }
  Row:= 1;
  LineAt:= 0;
  B:= 0;
  while (B < Length(PF.Src)) and (Row < ALine) do
  begin
    if PF.Src[B] = LF then
    begin
      Inc(Row);
      LineAt:= B + 1;
    end;
    Inc(B);
  end;
  if Row <> ALine then Exit;
  { the name's own column on that line when it is there, else the line start }
  B:= LineAt;
  while (B < Length(PF.Src)) and (PF.Src[B] <> LF) do Inc(B);
  Txt:= TSourcePage.ByteText(PF.Src, LineAt, B - LineAt);
  Col:= TRegEx.Match(Txt, '\b' + TRegEx.Escape(AName) + '\b', [roIgnoreCase]).Index;
  if Col < 1 then Col:= 1;
  if not DeclaredTypeAt(PF.Tree.RootNode, PF.Src, UInt32(LineAt + Col - 1), AName, Result) then Result:= '';
end;

initialization
  Fixers;   { created first; a fixer unit initialized earlier would create it lazily anyway }

finalization
  GSidecarFixer:= nil;
  GFixStore:= nil;
  GFixers.Free;

end.
