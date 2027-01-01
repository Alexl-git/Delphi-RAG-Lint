unit DRagLint.Refactor.TextEdit;

{ Range insert/delete text edits for the non-rename refactors (find-unit,
  safe-delete). TRenameRefactoring.Apply is token-replace only; this applier
  does whole-line insert/delete + single-line character insert, keeping each
  file's encoding / BOM / line-break style (TTextFileFormat) and the .bak
  discipline. Builders (TFindUnitRefactoring, TSafeDelete-
  Refactoring) are added in later tasks. }

interface

uses
  System.SysUtils, System.Classes, System.IOUtils,
  System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Core.Interfaces;

const
  /// <summary>Text of a tekInsertLines edit that writes a new uses clause: this, the unit, a semicolon.</summary>
  /// <remarks>Several such edits below one line become one clause when they are applied, and a unit is named once.</remarks>
  NEW_USES_CLAUSE = #13#10'uses'#13#10'  ';

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.CycleFix.ToTextEdits.Make (DRagLint.CLI.CycleFix.pas), DRagLint.Fix.Decl.DcNewEdit (DRagLint.Fix.Decl.pas), DRagLint.Fix.Hygiene.NewEdit (DRagLint.Fix.Hygiene.pas), DRagLint.Fix.V166.AFA.NewEdit (DRagLint.Fix.V166.AFA.pas), DRagLint.Fix.V166.AFB.NewEdit (DRagLint.Fix.V166.AFB.pas) (+9 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTextEditKind = (tekInsertInLine, tekInsertLines, tekDeleteLines, tekReplaceInLine, tekReplaceLines);

  /// <summary>One text edit. tekInsertInLine: insert Text into line Line at
  /// 1-based column Col. tekInsertLines: insert Text (CRLF-joined) after line
  /// Line (0 = top). tekDeleteLines: delete lines Line..EndLine inclusive.
  /// tekReplaceInLine: on line Line, replace the characters in 1-based columns
  /// [Col, EndCol) (EndCol exclusive) with Text (Text may be '' to delete).
  /// tekReplaceLines: replace lines Line..EndLine inclusive with Text, which may
  /// span lines (CRLF- or LF-separated; '' leaves one empty line).</summary>
  /// <remarks>
  /// ExpectText is the OPTIONAL stale-position guard for
  /// tekReplaceInLine (ignored by every other kind). When it is non-empty the
  /// applier verifies -- case-insensitively, Delphi identifiers being
  /// case-insensitive -- that the file AS IT IS ON DISK really holds ExpectText
  /// at [Col, EndCol) of line Line, and DROPS the edit when it does not.
  /// Producers whose coordinates come from the SYMBOL STORE (a snapshot that
  /// goes stale the moment the file is edited) must set it; leaving it '' keeps
  /// the historical unguarded behaviour for every existing caller.
  /// v(PHASE A2): ExpectLine extends the SAME guard to the line kinds
  /// (tekInsertLines / tekDeleteLines), which had none at all -- see
  /// AnchorIsValid for what it verifies and why a substring test alone is not
  /// enough. Set BOTH fields to arm it; ExpectLine = 0 is unguarded.
  /// tekReplaceLines (autofix wave A0, 2026-10-27): a non-empty ExpectText must
  /// EQUAL (case-sensitively) the current full text of line Line, else the edit
  /// is dropped and counted skipped; the overlap check treats Line..EndLine as a
  /// delete range, so it can never interleave with a delete or another replace.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Ai.Remarks.pas) ?, [drag-lint]declaration (DRagLint.CLI.CreateOverload.pas) ?, [drag-lint]declaration (DRagLint.CLI.LintRun.pas) ?, [drag-lint]declaration (DRagLint.CLI.LooseFix.pas) ?, [drag-lint]declaration (DRagLint.CLI.MoveMember.pas) ?, [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.Convert.Apply.pas) ?, [drag-lint]declaration (DRagLint.Convert.UnitRules.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]declaration (DRagLint.Doc.Batch.pas) ?, [drag-lint]declaration (DRagLint.Doc.Document.pas) ?, [drag-lint]declaration (DRagLint.Doc.Strip.pas) ?, [drag-lint]declaration (DRagLint.FieldRepo.DfmReadCalc.pas) ?, [drag-lint]declaration (DRagLint.Fix.Expr.pas) ?, [drag-lint]declaration (DRagLint.Fix.ProjectWide.pas) ?, [drag-lint]declaration (DRagLint.Fix.Stmt.pas) ?, [drag-lint]declaration (DRagLint.Fix.Templates.pas) ?,
  /// [drag-lint]declaration (DRagLint.Lint.Autofix.pas) ?, [drag-lint]declaration (DRagLint.Lint.DocRules.pas) ?, [drag-lint]declaration (DRagLint.Refactor.ChangeSignature.pas) ?, [drag-lint]declaration (DRagLint.Refactor.CreateOverload.pas) ?, [drag-lint]declaration (DRagLint.Refactor.EnumHelper.pas) ?, [drag-lint]declaration (DRagLint.Refactor.ExtractMethod.pas) ?, [drag-lint]declaration (DRagLint.Refactor.ExtractSuperclass.pas) ?, [drag-lint]declaration (DRagLint.Refactor.MoveClassMember.pas) ?, [drag-lint]declaration (DRagLint.Refactor.MoveMember.pas) ?, [drag-lint]declaration (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]declaration (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]declaration (DRagLint.Refactor.NarrowParam.pas) ?, [drag-lint]declaration (DRagLint.Refactor.Preview.pas) ?, [drag-lint]declaration (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]declaration (DRagLint.V152.XCONST.Support.pas) ?,
  /// [drag-lint]DRagLint.Ai.Remarks.PlanAiRemarksEdit (DRagLint.Ai.Remarks.pas), [drag-lint]DRagLint.CLI.ConvertApply.DoConvertApply.PerformApplyWrites (DRagLint.CLI.ConvertApply.pas) ?, [drag-lint]DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas) ?, [drag-lint]DRagLint.CLI.ConvertApply.RaisedLetterReason (DRagLint.CLI.ConvertApply.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.EscapeInsertedText (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.NetLineChange (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.StageShadow (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.ToTextEdits (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.ToTextEdits.Make (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.DocVerbs.ApplyDocEditsGuarded (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentDescribeInRemarks (DRagLint.CLI.DocVerbs.pas),
  /// [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentStripQName (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.ReportStrip (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyEditsGatedRetry (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.BuildExceptionRewriteEdits (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.EmitFixDiff (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FilesOfEdits (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FixEditedKeys (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FixEditsUnderTestSeam (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FixTierSummaryLine (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.GateErrorFiles (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.MarkHeldFixes (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.ScopeWalkEditsToClosure (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LooseFix.CheckFile (DRagLint.CLI.LooseFix.pas) ?, [drag-lint]DRagLint.CLI.LooseFix.CheckLooseFiles (DRagLint.CLI.LooseFix.pas) ?, [drag-lint]DRagLint.CLI.LooseFix.TLooseFile.Create (DRagLint.CLI.LooseFix.pas) ?, [drag-lint]DRagLint.CLI.LooseFix.TLooseFile.EditsOf (DRagLint.CLI.LooseFix.pas) ?, [drag-lint]DRagLint.CLI.LooseFix.TLooseFile.OnlyHarmless (DRagLint.CLI.LooseFix.pas) ?, [drag-lint]DRagLint.CLI.LooseFix.TLooseFile.Owners (DRagLint.CLI.LooseFix.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ApplyCreateOverloadEdits (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoCreateOverload (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoExtractMethod (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoMoveMember (DRagLint.CLI.OtherVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoSafeDelete (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.EmitEditsPreview (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.Support.ApplyEditsGated (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.EditedFiles (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.RunEditsGate (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.WriteFixerEdits (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoFindUnit (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.BuildToTypeAdd (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.FoldGlyphOutcome (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.PlanAccessSites (DRagLint.Convert.Apply.pas),
  /// [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.PlanCreatorSites (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.PlanFieldRetype (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.PlanUsesAdditions (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.SpliceIntoParent (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.ToTypeLine (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.DistinctInLineEdits (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.PlanIdentifierMigrates (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.PlanIdentifierMigrates.Site (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.PlanMigrateSites (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.PlanMigrateSites.PlanSite (DRagLint.Convert.Apply.pas),
  /// [drag-lint]DRagLint.Convert.Apply.PlanValueCastSites (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.UnitHasIdentifierMigrateSites (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.UnitRules.TUnitRulePlanner.Create (DRagLint.Convert.UnitRules.pas) ?, [drag-lint]DRagLint.Convert.UnitRules.TUnitRulePlanner.PlanClause (DRagLint.Convert.UnitRules.pas), [drag-lint]DRagLint.Convert.UnitRules.TUnitText.EmitRegion (DRagLint.Convert.UnitRules.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.AddDeleteKeepingDlComment (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.HandleProc (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.SharedRowCut (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.FixCopyPasteAssignment (DRagLint.Diagnostics.BoundsNilChecks.pas), [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.FixIndexPossiblyOutOfRange (DRagLint.Diagnostics.BoundsNilChecks.pas), [drag-lint]DRagLint.Diagnostics.OwnershipChecks.FixBeginEndPair (DRagLint.Diagnostics.OwnershipChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.OwnershipChecks.FixFieldDestructor (DRagLint.Diagnostics.OwnershipChecks.pas), [drag-lint]DRagLint.Diagnostics.OwnershipChecks.FixMismatchedAlloc (DRagLint.Diagnostics.OwnershipChecks.pas), [drag-lint]DRagLint.Diagnostics.ParityExtChecks.FixEmptyThen (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ParityExtChecks.FixIdenticalBlockBranches (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ParityExtChecks.FixIdenticalBranches (DRagLint.Diagnostics.ParityExtChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.ParityExtChecks.ReplaceEdit (DRagLint.Diagnostics.ParityExtChecks.pas), [drag-lint]DRagLint.Doc.Batch.AggregateOverFiles (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.DocumentOneUnit (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.FenceOnlyEdits (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.HasManagedBlock (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Document.StampAnchor (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Strip.BuildDeleteEdits (DRagLint.Doc.Strip.pas), [drag-lint]DRagLint.FieldRepo.DfmReadCalc.THandler.AddEdit (DRagLint.FieldRepo.DfmReadCalc.pas) ?, [drag-lint]DRagLint.FieldRepo.DfmReadCalc.THandler.Create (DRagLint.FieldRepo.DfmReadCalc.pas) ?, [drag-lint]DRagLint.FieldRepo.DfmReadCalc.THandler.NodeEdited (DRagLint.FieldRepo.DfmReadCalc.pas) ?,
  /// [drag-lint]DRagLint.FieldRepo.DfmReadCalc.THandler.Render (DRagLint.FieldRepo.DfmReadCalc.pas) ?, [drag-lint]DRagLint.Fix.Decl.DcClassPrefixEdit (DRagLint.Fix.Decl.pas), [drag-lint]DRagLint.Fix.Decl.DcNewEdit (DRagLint.Fix.Decl.pas), [drag-lint]DRagLint.Fix.Decl.DcRemoveInline (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixDestructorWithoutOverride (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixInheritedBare (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixInlineOnLargeRoutine (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixMethodCouldBeStatic (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixMissingConstParam (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixMissingInheritedCtor (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixMissingInheritedDtor (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixPublicField (DRagLint.Fix.Decl.pas) ?,
  /// [drag-lint]DRagLint.Fix.DeclParity.FixNeedlessExit (DRagLint.Fix.DeclParity.pas) ?, [drag-lint]DRagLint.Fix.Expr.DeleteLineEdit (DRagLint.Fix.Expr.pas), [drag-lint]DRagLint.Fix.Expr.FixCaseSameBranches (DRagLint.Fix.Expr.pas), [drag-lint]DRagLint.Fix.Expr.FixDeprecatedRtl (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixDoubleDictionary (DRagLint.Fix.Expr.pas), [drag-lint]DRagLint.Fix.Expr.FixEmptyFinally (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixEnumBareRead (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixFireDacMismatch (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixFloatEqualityFile (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixFormatNotFormatted (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixFreeAndNilInterface (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixGetTickCount (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixIfThenBothBranches (DRagLint.Fix.Expr.pas) ?,
  /// [drag-lint]DRagLint.Fix.Expr.FixIfThenToIfExpr (DRagLint.Fix.Expr.pas), [drag-lint]DRagLint.Fix.Expr.FixLengthZero (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixLocaleConversion (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixMixedCaseHex (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixNonminimalBool (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixSharedMarkerLegacy (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixUnreadableLiteral (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixUnsafeTypecast (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixUselessFormat (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixWin64Cast (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FloatEqualityEdit (DRagLint.Fix.Expr.pas), [drag-lint]DRagLint.Fix.Expr.ReplaceEdit (DRagLint.Fix.Expr.pas), [drag-lint]DRagLint.Fix.Expr.TTickGroup.Build (DRagLint.Fix.Expr.pas) ?,
  /// [drag-lint]DRagLint.Fix.Expr.TTickGroup.Edit (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.TTickGroup.TypeEdits (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.DropTrailingComment (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixCommentedOutCode (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixDocParamNotInSignature (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixLineTooLong (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixMisleadingIndentation (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixMultipleStatementsPerLine (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixPlaceholderHash (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixUnusedMarker (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.NewEdit (DRagLint.Fix.Hygiene.pas), [drag-lint]DRagLint.Fix.ProjectWide.FixPasswordEdit (DRagLint.Fix.ProjectWide.pas),
  /// [drag-lint]DRagLint.Fix.ProjectWide.FixUsesMovable (DRagLint.Fix.ProjectWide.pas), [drag-lint]DRagLint.Fix.ProjectWide.FixVirtualDirective (DRagLint.Fix.ProjectWide.pas), [drag-lint]DRagLint.Fix.ProjectWide.RemoveUsesEntry (DRagLint.Fix.ProjectWide.pas) ?, [drag-lint]DRagLint.Fix.ProjectWide.RemoveUsesEntry.Fresh (DRagLint.Fix.ProjectWide.pas), [drag-lint]DRagLint.Fix.Shape.FixConstructorCallOnInstance (DRagLint.Fix.Shape.pas), [drag-lint]DRagLint.Fix.Shape.FixInterfaceWithoutGuid (DRagLint.Fix.Shape.pas), [drag-lint]DRagLint.Fix.Stmt.CutSpan (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.DropStmt (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.FixBareExcept (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixCaseFewBranches (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixCodeAfterExit (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixCreateInsideTry (DRagLint.Fix.Stmt.pas) ?,
  /// [drag-lint]DRagLint.Fix.Stmt.FixCriticalSection (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixDatasetOpen (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixDuplicateHandler (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixElseAfterExit (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixExceptionNotRaised (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.FixFieldByNameInLoop (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixIdenticalAssignmentBranches (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixIdentifierCase (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixIndexLoopToForIn (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixIsAlwaysTrue (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixOverwriteBeforeRead (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixRedundantContinueExit (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixRepeatedElseIf (DRagLint.Fix.Stmt.pas) ?,
  /// [drag-lint]DRagLint.Fix.Stmt.FixSwapWithoutTemp (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixUnprotectedFree (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixUnusedGlobal (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixWriteOnlyLocals (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.InlineVarDeclEdits (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.LoopVarDeclEdits (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.ReplaceRows (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.ReplaceSpan (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.WrapBetween (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.WriteOnlyEdits (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Store.DeleteLines (DRagLint.Fix.Store.pas), [drag-lint]DRagLint.Fix.Store.FixClassNameCompare (DRagLint.Fix.Store.pas), [drag-lint]DRagLint.Fix.Store.FixDiscardedEffectFree (DRagLint.Fix.Store.pas) ?,
  /// [drag-lint]DRagLint.Fix.Store.FixDocOrphanBlock (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixEmptyProcedureBody (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixUnusedPrivateMember (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixUnusedPublicSymbol (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixUnusedUnits (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.InsertAfter (DRagLint.Fix.Store.pas), [drag-lint]DRagLint.Fix.Templates.BuildSidecarFixEdits (DRagLint.Fix.Templates.pas), [drag-lint]DRagLint.Fix.Templates.FixCollapsibleIf (DRagLint.Fix.Templates.pas) ?, [drag-lint]DRagLint.Fix.V151.Legacy.DiffEdit (DRagLint.Fix.V151.Legacy.pas), [drag-lint]DRagLint.Fix.V151.Legacy.FixLocalShadowsField (DRagLint.Fix.V151.Legacy.pas), [drag-lint]DRagLint.Fix.V151.Legacy.FixWith (DRagLint.Fix.V151.Legacy.pas) ?, [drag-lint]DRagLint.Fix.V151.TYP.FixDtorNilSafe (DRagLint.Fix.V151.TYP.pas),
  /// [drag-lint]DRagLint.Fix.V151.TYP.FixFreeWithoutNil (DRagLint.Fix.V151.TYP.pas), [drag-lint]DRagLint.Fix.V152.PTW.FixParamTooWide (DRagLint.Fix.V152.PTW.pas) ?, [drag-lint]DRagLint.Fix.V152.XCONST.FixExtractConst (DRagLint.Fix.V152.XCONST.pas) ?, [drag-lint]DRagLint.Fix.V165.RCA.FixLoopVarTooNarrow (DRagLint.Fix.V165.RCA.pas), [drag-lint]DRagLint.Fix.V165.RCD.FixSetFocusInFormCreate (DRagLint.Fix.V165.RCD.pas), [drag-lint]DRagLint.Fix.V166.AFA.FixInheritedWithoutAncestor (DRagLint.Fix.V166.AFA.pas) ?, [drag-lint]DRagLint.Fix.V166.AFA.FixMissingBeginEnd (DRagLint.Fix.V166.AFA.pas) ?, [drag-lint]DRagLint.Fix.V166.AFA.FixRedundantBeginEnd (DRagLint.Fix.V166.AFA.pas) ?, [drag-lint]DRagLint.Fix.V166.AFA.FixRedundantFieldInit (DRagLint.Fix.V166.AFA.pas) ?, [drag-lint]DRagLint.Fix.V166.AFA.NewEdit (DRagLint.Fix.V166.AFA.pas), [drag-lint]DRagLint.Fix.V166.AFB.DeleteEdit (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixLoopOffByOne (DRagLint.Fix.V166.AFB.pas) ?,
  /// [drag-lint]DRagLint.Fix.V166.AFB.FixMissingBeginUpdate (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixMissingInherited (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixPosArgumentsSwapped (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixStreamPosition (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixTrivialAccessor (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixUnneededForward (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.NewEdit (DRagLint.Fix.V166.AFB.pas), [drag-lint]DRagLint.Fix.V166.AFB.ReplaceSpanEdit (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF1.FixExplicitTObject (DRagLint.Fix.V167.RCF1.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF1.FixFreeThenNil (DRagLint.Fix.V167.RCF1.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF1.FixPascalStyleResult (DRagLint.Fix.V167.RCF1.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF1.NewEdit (DRagLint.Fix.V167.RCF1.pas),
  /// [drag-lint]DRagLint.Fix.V167.RCF2.FixSemicolon (DRagLint.Fix.V167.RCF2.pas), [drag-lint]DRagLint.Fix.V167.RCF2.FixTabs (DRagLint.Fix.V167.RCF2.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF2.FixTrailing (DRagLint.Fix.V167.RCF2.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF2.LineEdit (DRagLint.Fix.V167.RCF2.pas), [drag-lint]DRagLint.Fix.V167.RCF3.DeleteLine (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.FixConsecutiveSection (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.FixEmptySection (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.FixLegacyInitialization (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.FixUsesNotAlphabetical (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.NewEdit (DRagLint.Fix.V167.RCF3.pas), [drag-lint]DRagLint.Fix.V168.SCA.FixParamNameMismatch (DRagLint.Fix.V168.SCA.pas), [drag-lint]DRagLint.Fix.V210.Modern.EditOf (DRagLint.Fix.V210.Modern.pas),
  /// [drag-lint]DRagLint.Fix.V210.Modern.FixRule (DRagLint.Fix.V210.Modern.pas) ?, [drag-lint]DRagLint.Fix.V210.Modern.RegisterRule (DRagLint.Fix.V210.Modern.pas) ?, [drag-lint]DRagLint.Fix.V312.Style.FixDefaultProperty (DRagLint.Fix.V312.Style.pas), [drag-lint]DRagLint.Fix.V312.Style.FixNegatedConditions (DRagLint.Fix.V312.Style.pas) ?, [drag-lint]DRagLint.Fix.V312.Style.SharedEdits (DRagLint.Fix.V312.Style.pas), [drag-lint]DRagLint.Lint.Autofix.BuildAutofixEdits (DRagLint.Lint.Autofix.pas), [drag-lint]DRagLint.Lint.Autofix.BuildAutofixEdits.AddReplaceEdit (DRagLint.Lint.Autofix.pas), [drag-lint]DRagLint.Lint.Autofix.BuildAutofixEdits.NamesGo (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.BuildBufferFixEdits (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.BuildImplUsesEdit (DRagLint.Lint.Autofix.pas), [drag-lint]DRagLint.Lint.Autofix.DeferConflictingFixes (DRagLint.Lint.Autofix.pas) ?,
  /// [drag-lint]DRagLint.Lint.Autofix.DeferConflictingFixes.KeptFor (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.DeleteStatement (DRagLint.Lint.Autofix.pas), [drag-lint]DRagLint.Lint.Autofix.EditsConflict (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.EditSpanFirst (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.EditSpanLast (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.EnsureImplUses (DRagLint.Lint.Autofix.pas), [drag-lint]DRagLint.Lint.Autofix.FixLosesText (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.MeetsOwnEdits (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.RefuseFix (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.TakesNameAway (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.TakesOneOf (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.WrapInTryFinally (DRagLint.Lint.Autofix.pas),
  /// [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForMissingDoc (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.FixMissingUses (DRagLint.Lint.MissingUses.pas), [drag-lint]DRagLint.LSP.Completion.EditsHoldOn (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildFixActions (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.UsesOnSave.TUsesOnSave.RemoveUnusedEntries (DRagLint.LSP.UsesOnSave.pas) ?, [drag-lint]DRagLint.Refactor.ChangeSignature.TSigPlanner.AddSpanEdit (DRagLint.Refactor.ChangeSignature.pas), [drag-lint]DRagLint.Refactor.ChangeSignature.TSigPlanner.Create (DRagLint.Refactor.ChangeSignature.pas) ?, [drag-lint]DRagLint.Refactor.ChangeSignature.TSigPlanner.Run (DRagLint.Refactor.ChangeSignature.pas) ?,
  /// [drag-lint]DRagLint.Refactor.CreateOverload.TOverloadPlanner.AddLineEdit (DRagLint.Refactor.CreateOverload.pas), [drag-lint]DRagLint.Refactor.CreateOverload.TOverloadPlanner.Create (DRagLint.Refactor.CreateOverload.pas) ?, [drag-lint]DRagLint.Refactor.CreateOverload.TOverloadPlanner.Run (DRagLint.Refactor.CreateOverload.pas) ?, [drag-lint]DRagLint.Refactor.EnumHelper.TEnumHelperRefactoring.Build (DRagLint.Refactor.EnumHelper.pas), [drag-lint]DRagLint.Refactor.ExtractMethod.EmitInternalDeletions (DRagLint.Refactor.ExtractMethod.pas), [drag-lint]DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.Build (DRagLint.Refactor.ExtractMethod.pas), [drag-lint]DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.RenderDryRun (DRagLint.Refactor.ExtractMethod.pas) ?, [drag-lint]DRagLint.Refactor.ExtractSuperclass.TXsPlanner.AddLineChange (DRagLint.Refactor.ExtractSuperclass.pas),
  /// [drag-lint]DRagLint.Refactor.ExtractSuperclass.TXsPlanner.Create (DRagLint.Refactor.ExtractSuperclass.pas) ?, [drag-lint]DRagLint.Refactor.ExtractSuperclass.TXsPlanner.NewEdit (DRagLint.Refactor.ExtractSuperclass.pas), [drag-lint]DRagLint.Refactor.ExtractSuperclass.TXsPlanner.Run (DRagLint.Refactor.ExtractSuperclass.pas) ?, [drag-lint]DRagLint.Refactor.MoveClassMember.TCmPlanner.AddEdit (DRagLint.Refactor.MoveClassMember.pas), [drag-lint]DRagLint.Refactor.MoveClassMember.TCmPlanner.Create (DRagLint.Refactor.MoveClassMember.pas) ?, [drag-lint]DRagLint.Refactor.MoveClassMember.TCmPlanner.Run (DRagLint.Refactor.MoveClassMember.pas) ?, [drag-lint]DRagLint.Refactor.MoveMember.TMovePlanner.AddInLineInsert (DRagLint.Refactor.MoveMember.pas), [drag-lint]DRagLint.Refactor.MoveMember.TMovePlanner.AddLineEdit (DRagLint.Refactor.MoveMember.pas), [drag-lint]DRagLint.Refactor.MoveMember.TMovePlanner.Create (DRagLint.Refactor.MoveMember.pas) ?,
  /// [drag-lint]DRagLint.Refactor.MoveMember.TMovePlanner.Run (DRagLint.Refactor.MoveMember.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.CandidateWhy (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.FindStaleEdit (DRagLint.Refactor.MultiProjectRename.pas), [drag-lint]DRagLint.Refactor.MultiProjectRename.GuardPlansAtWrite (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.MergeEdits (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.OwnerReports (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.PlanGlobal (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.ShadowReason (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.SpanHolds (DRagLint.Refactor.MultiProjectRename.pas) ?,
  /// [drag-lint]DRagLint.Refactor.MultiProjectRename.TryCandidate (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.BuildNamingFixEdits (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.BuildTargetEdits.EmitRenameEdits (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NarrowParam.BuildNarrowEdits (DRagLint.Refactor.NarrowParam.pas), [drag-lint]DRagLint.Refactor.NarrowParam.ReplaceLinesEdit (DRagLint.Refactor.NarrowParam.pas), [drag-lint]DRagLint.Refactor.Preview.PreviewAddEdits (DRagLint.Refactor.Preview.pas) ?, [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.Apply (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.RenameProof.RenameGateFiles (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.TextEdit.AnchorIsValid (DRagLint.Refactor.TextEdit.pas) ?,
  /// [drag-lint]DRagLint.Refactor.TextEdit.ApplyReplaceLines (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.CollectBrokenAtoms (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.DeletesOverlap (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.EditAtomKey (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.EditTopLine (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.EditWouldApply (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.JoinUsesEdits (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.KeepsForeignText (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.ReplaceEditIsValid (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.SeenHolds (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/5 (DRagLint.Refactor.TextEdit.pas) ?,
  /// [drag-lint]DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/7 (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/8 (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TouchedText (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TSafeDeleteRefactoring.Build (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.Apply/2 (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.Apply/3 (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyGroup (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyInMemory (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyOneEdit (DRagLint.Refactor.TextEdit.pas) ?,
  /// [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyToText (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.RefusalOf (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.RenderDryRun (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.WithdrawBrokenFixes (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.UntouchedLinesStay (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.V152.XCONST.Support.XcPlanEdits (DRagLint.V152.XCONST.Support.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.Ai.Remarks, [drag-lint]DRagLint.CLI.ConvertApply, [drag-lint]DRagLint.CLI.CreateOverload, [drag-lint]DRagLint.CLI.CycleFix, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.LooseFix, [drag-lint]DRagLint.CLI.MoveMember, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.Convert.Apply, [drag-lint]DRagLint.Convert.UnitRules, [drag-lint]DRagLint.Diagnostics.AstChecks, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks, [drag-lint]DRagLint.Diagnostics.OwnershipChecks, [drag-lint]DRagLint.Diagnostics.ParityExtChecks, [drag-lint]DRagLint.Doc.Batch, [drag-lint]DRagLint.Doc.Document, [drag-lint]DRagLint.Doc.Strip, [drag-lint]DRagLint.FieldRepo.DfmReadCalc, [drag-lint]DRagLint.Fix.Decl, [drag-lint]DRagLint.Fix.DeclParity, [drag-lint]DRagLint.Fix.Expr, [drag-lint]DRagLint.Fix.Hygiene, [drag-lint]DRagLint.Fix.ProjectWide,
  /// [drag-lint]DRagLint.Fix.Shape, [drag-lint]DRagLint.Fix.Stmt, [drag-lint]DRagLint.Fix.Store, [drag-lint]DRagLint.Fix.Templates, [drag-lint]DRagLint.Fix.V151.Legacy, [drag-lint]DRagLint.Fix.V151.TYP, [drag-lint]DRagLint.Fix.V152.PTW, [drag-lint]DRagLint.Fix.V152.XCONST, [drag-lint]DRagLint.Fix.V165.RCA, [drag-lint]DRagLint.Fix.V165.RCD, [drag-lint]DRagLint.Fix.V166.AFA, [drag-lint]DRagLint.Fix.V166.AFB, [drag-lint]DRagLint.Fix.V167.RCF1, [drag-lint]DRagLint.Fix.V167.RCF2, [drag-lint]DRagLint.Fix.V167.RCF3, [drag-lint]DRagLint.Fix.V168.SCA, [drag-lint]DRagLint.Fix.V210.Modern, [drag-lint]DRagLint.Fix.V312.Style, [drag-lint]DRagLint.Lint.Autofix, [drag-lint]DRagLint.Lint.DocRules, [drag-lint]DRagLint.Lint.MissingUses, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.LSP.UsesOnSave, [drag-lint]DRagLint.Refactor.ChangeSignature, [drag-lint]DRagLint.Refactor.CreateOverload, [drag-lint]DRagLint.Refactor.EnumHelper, [drag-lint]DRagLint.Refactor.ExtractMethod,
  /// [drag-lint]DRagLint.Refactor.ExtractSuperclass, [drag-lint]DRagLint.Refactor.MoveClassMember, [drag-lint]DRagLint.Refactor.MoveMember, [drag-lint]DRagLint.Refactor.MultiProjectRename, [drag-lint]DRagLint.Refactor.NamingFix, [drag-lint]DRagLint.Refactor.NarrowParam, [drag-lint]DRagLint.Refactor.Preview, [drag-lint]DRagLint.Refactor.Rename, [drag-lint]DRagLint.Refactor.RenameProof, [drag-lint]DRagLint.Refactor.TextEdit, [drag-lint]DRagLint.V152.XCONST.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTextEdit = record
    FilePath  : string;
    Kind      : TTextEditKind;
    Line      : Integer;
    Col       : Integer;
    EndCol    : Integer;      { tekReplaceInLine: 1-based exclusive end column }
    EndLine   : Integer;
    Text      : string;
    ExpectText: string;       { tekReplaceInLine: the span guard; with ExpectLine: the anchor guard }
    ExpectLine: Integer;      { 1-based ANCHOR line that must still hold ExpectText; 0 = unguarded }
    Owner     : string;       { the finding that produced it (FixOwnerKey); '' = unattributed }
    AtomGroup : string;       { edits sharing it apply all-or-nothing; '' = the Owner is the group (EditAtomKey) }
    SeenText  : string;       { lines Line..EndLine as the producer read them, each closed by LF; '' = not said (MarkSeen) }
    OwnWords  : string;       { where Text may hold characters above 7-bit that the file does not: the text of a user's rule }
    /// <summary>Notes the text the edit was planned on. The writer refuses the edit when the file holds another text there.</summary>
    /// <param name="ALines">The file as the producer of the edit read it.</param>
    /// <remarks>Independent of how the producer decoded the file: a wrong decoding shows as another text. An edit that already
    /// carries a note keeps it; one outside ALines gets none.</remarks>
    procedure MarkSeen(ALines: TStrings);
  end;

  /// <summary>How a text file was stored on disk -- its encoding, its BOM and
  /// its line-break style -- so a tool that rewrites the file writes it back
  /// the same way (deep review F8, 2026-10-25).</summary>
  /// <remarks>
  /// A UTF-8 or UTF-16 BOM selects that encoding and is kept. A file with no
  /// BOM whose bytes include a high byte AND are valid UTF-8 (IsValidUtf8, the
  /// indexer's own rule) is UTF-8 without a BOM, and is written back without
  /// one (W5-D, 2026-10-25). Any other BOM-less file -- pure ASCII, or high
  /// bytes that are not valid UTF-8 -- is ANSI (the system code page), exactly
  /// as before, so a plain ANSI file round-trips byte-identical. LineBreak is
  /// LF only when the text holds an LF and no CRLF; otherwise (CRLF, mixed, or
  /// no line break at all) it is CRLF, the historical output. Encoding is an
  /// RTL standard singleton -- never owned, never freed.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]declaration (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas), [drag-lint]DRagLint.CLI.ConvertApply.RaisedLetterReason (DRagLint.CLI.ConvertApply.pas), [drag-lint]DRagLint.CLI.ConvertApply.RaisePageError (DRagLint.CLI.ConvertApply.pas), [drag-lint]DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocForget (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentDescribeInRemarks (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSharedUnit (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.RepoParamArray.AnalyseUnit (DRagLint.CLI.RepoParamArray.pas),
  /// [drag-lint]DRagLint.CLI.RuleScope.RunLineScope (DRagLint.CLI.RuleScope.pas), [drag-lint]DRagLint.CLI.Support.EditedFiles (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix (DRagLint.CLI.UsesVerbs.pas), [drag-lint]DRagLint.CLI.VerifyEdit.DiskText (DRagLint.CLI.VerifyEdit.pas), [drag-lint]DRagLint.CLI.VerifyEdit.TVerifier.CheckWrite (DRagLint.CLI.VerifyEdit.pas), [drag-lint]DRagLint.Convert.Apply.DecodeUnitBytes (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.ReadUnitText (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Backup.PrependConvertComment (DRagLint.Convert.Backup.pas), [drag-lint]DRagLint.Convert.GlyphVacuum.HarvestFile (DRagLint.Convert.GlyphVacuum.pas), [drag-lint]DRagLint.Fix.ProjectWide.FixUsesMovable (DRagLint.Fix.ProjectWide.pas), [drag-lint]DRagLint.Fix.Store.FixClassNameCompare (DRagLint.Fix.Store.pas), [drag-lint]DRagLint.Fix.Store.FixUnusedUnits (DRagLint.Fix.Store.pas),
  /// [drag-lint]DRagLint.Index.Reconcile.EditDpr (DRagLint.Index.Reconcile.pas), [drag-lint]DRagLint.Index.Reconcile.EditDproj (DRagLint.Index.Reconcile.pas), [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.HostLines (DRagLint.Lint.UsesCertainty.pas), [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.ResourceOf (DRagLint.Lint.UsesCertainty.pas), [drag-lint]DRagLint.LSP.Feature.Rename.DiskLine (DRagLint.LSP.Feature.Rename.pas), [drag-lint]DRagLint.Refactor.FontReplace.TPlanner.ChangedCode (DRagLint.Refactor.FontReplace.pas), [drag-lint]DRagLint.Refactor.FontReplace.TPlanner.RefuseUtf16Forms (DRagLint.Refactor.FontReplace.pas), [drag-lint]DRagLint.Refactor.NamingFix.BuildTargetEdits.LinesFor (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.Preview.LineBreakName (DRagLint.Refactor.Preview.pas), [drag-lint]DRagLint.Refactor.Preview.PreviewTextOf (DRagLint.Refactor.Preview.pas), [drag-lint]DRagLint.Refactor.Rename.DecodedLines (DRagLint.Refactor.Rename.pas),
  /// [drag-lint]DRagLint.Refactor.Rename.DfmRootClassName (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.SkippedDfmNotes (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.RenameProof.RenameGateFiles (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.CheckDfmNames (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.CheckForInSites (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.CheckNameInStrings (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.OwnerInstances (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.ProcessDfmRefs (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.ScanFile (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.TextEdit.JoinKeepingLineBreaks (DRagLint.Refactor.TextEdit.pas),
  /// [drag-lint]DRagLint.Refactor.TextEdit.RaiseBytesToUtf8Bom (DRagLint.Refactor.TextEdit.pas), [drag-lint]DRagLint.Refactor.TextEdit.TextFileEncodingName (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyInMemory (DRagLint.Refactor.TextEdit.pas), [drag-lint]DRagLint.Refactor.TextEdit.TTextEditApplier.WithdrawBrokenFixes (DRagLint.Refactor.TextEdit.pas), [drag-lint]DRagLint.Refactor.TextEdit.UnfitCodePoints (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.Render (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.Run (DRagLint.Refactor.Unwith.pas), [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.CheckFile (DRagLint.V152.XCONST.pas), [drag-lint]DRagLint.V167.RCF2.TRcf2Checks.TextLines (DRagLint.V167.RCF2.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.ConvertApply, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.RepoParamArray, [drag-lint]DRagLint.CLI.RuleScope, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.CLI.VerifyEdit, [drag-lint]DRagLint.Convert.Apply, [drag-lint]DRagLint.Convert.Backup, [drag-lint]DRagLint.Convert.GlyphVacuum, [drag-lint]DRagLint.Fix.ProjectWide, [drag-lint]DRagLint.Fix.Store, [drag-lint]DRagLint.Index.Reconcile, [drag-lint]DRagLint.Lint.UsesCertainty, [drag-lint]DRagLint.LSP.Feature.Rename, [drag-lint]DRagLint.Refactor.FontReplace, [drag-lint]DRagLint.Refactor.NamingFix, [drag-lint]DRagLint.Refactor.Preview, [drag-lint]DRagLint.Refactor.Rename, [drag-lint]DRagLint.Refactor.RenameProof, [drag-lint]DRagLint.Refactor.TextEdit, [drag-lint]DRagLint.Refactor.Unwith, [drag-lint]DRagLint.V152.XCONST, [drag-lint]DRagLint.V167.RCF2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTextFileFormat = record
    Encoding : TEncoding;  { ANSI, UTF8, Unicode or BigEndianUnicode singleton }
    Preamble : TBytes;     { the BOM read from the file; empty when it had none }
    LineBreak: string;     { #13#10 or #10 }
    Loses    : Boolean;    { the text does not give the bytes back (a stray ANSI byte in a UTF-8 file): Encode refuses }
    Foreign  : string;     { 2.13: why the file is not written: bytes of it are none of its declared code page; Encode refuses }
    Old      : TBytes;     { 2.14: the bytes the file has now, for TSourceWrite; nil for a new file }
    LostLine : Integer;    { 2.14: the line of the first byte that does not come back, when Loses }
    /// <summary>Why Loses is set.</summary>
    /// <returns>A sentence with the line; '' when nothing is lost.</returns>
    function LossText: string;
    /// <summary>Decodes a file's bytes and records how they were stored.</summary>
    /// <param name="ABytes">The file's raw bytes (may be empty).</param>
    /// <param name="AText">Out: the text, without the BOM.</param>
    /// <param name="APath">The file the bytes come from; empty for text that belongs to no file.</param>
    /// <returns>The format to hand to Encode when the text is written back.</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.ConvertApply.RaisedLetterReason (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.ConvertApply.RaisePageError (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas) (+15 more)</para>
    /// <para>Calls: Copy, DRagLint.Core.Encoding.TSourceFile.DecodeText, DRagLint.Core.Encoding.TSourceFile.EncodingOf, DRagLint.Refactor.TextEdit.TTextFileFormat.LineBreakOf, Pointer, System.SysUtils.CompareMem, System.SysUtils.TEncoding.GetBytes/1</para>
    /// <para>Mutates: AText (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.DecodeText"/>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.EncodingOf"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.LineBreakOf"/>
    /// <seealso cref="System.SysUtils.CompareMem"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Decode(const ABytes: TBytes; out AText: string; const APath: string = ''): TTextFileFormat; static;
    /// <summary>Whether the file is stored in an ANSI page, or in ASCII, and not in UTF-8 or UTF-16.</summary>
    /// <returns>True for every page that does not hold all characters.</returns>
    function IsAnsi: Boolean;
    /// <summary>Reads a file and decodes it as Decode does -- the one reader
    /// every tool that edits a file in place uses, so a column it computes
    /// counts the same characters the writer will write.</summary>
    /// <param name="APath">The file to read.</param>
    /// <param name="AText">Out: the text, without the BOM; '' when the file is missing.</param>
    /// <returns>The file's format; ANSI + CRLF when the file is missing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.OtherVerbs.DoSharedUnit (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.RepoParamArray.AnalyseUnit (DRagLint.CLI.RepoParamArray.pas), DRagLint.CLI.Support.EditedFiles (DRagLint.CLI.Support.pas), DRagLint.CLI.UsesVerbs.DoUsesFix (DRagLint.CLI.UsesVerbs.pas) (+28 more)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Refactor.TextEdit.TTextFileFormat.Decode</para>
    /// <para>Returns: Decode(Bytes, AText)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.Decode"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.Encode"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.LineBreakOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ReadFile(const APath: string; out AText: string): TTextFileFormat; static;
    /// <summary>The line break a rewrite of AText should use: #10 when AText
    /// holds an LF and no CRLF, else #13#10.</summary>
    /// <param name="AText">Text as read from a file.</param>
    /// <returns>#10 or #13#10.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.ProjectWide.FixUsesMovable (DRagLint.Fix.ProjectWide.pas), DRagLint.Index.Reconcile.EditDpr (DRagLint.Index.Reconcile.pas), DRagLint.Index.Reconcile.EditDproj (DRagLint.Index.Reconcile.pas), DRagLint.Refactor.Preview.LineBreakName (DRagLint.Refactor.Preview.pas), DRagLint.Refactor.TextEdit.JoinKeepingLineBreaks (DRagLint.Refactor.TextEdit.pas) (+1 more)</para>
    /// <para>Calls: System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Returns: if AText.Contains(#10) and (not AText.Contains(#13#10)) then #10</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.Decode"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.Encode"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.ReadFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function LineBreakOf(const AText: string): string; static;
    /// <summary>The bytes to write for AText: the original BOM followed by
    /// AText in the original encoding.</summary>
    /// <param name="AText">The text to write; its line breaks are written as given.</param>
    /// <param name="APath">The file the bytes are for: the refusal names it.</param>
    /// <returns>Preamble + Encoding.GetBytes(AText).</returns>
    /// <exception cref="ETextNotWritten">TSourceWrite.Refusal has a reason: a character of AText that the encoding does not have, bytes that would be
    /// lost, a page nobody declared.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocForget (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.ExtractSuperclass.Apply (DRagLint.CLI.ExtractSuperclass.pas) (+14 more)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TUnfitText.Reason, System.SysUtils.Exception.Create/1, System.SysUtils.TEncoding.GetBytes/1</para>
    /// <para>Returns: Preamble + Encoding.GetBytes(AText)</para>
    /// <para>Reads: Loses, Encoding, Preamble</para>
    /// <seealso cref="DRagLint.Core.Encoding.TUnfitText.Reason"/>
    /// <seealso cref="System.SysUtils.Exception.Create"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.Decode"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.LineBreakOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Encode(const AText: string; const APath: string = ''): TBytes;
  end;

  /// <summary>One file of an edit set applied in memory (TTextEditApplier.ApplyInMemory, 2.1 F01).</summary>
  /// <remarks>
  /// Exists = False: the file is missing (Apply skips it; the edits for it are not counted as skipped).
  /// Applied = 0: no edit changed the file; Apply leaves it alone, NewText = OldText. Otherwise Fmt.Encode(NewText)
  /// are the exact bytes Apply writes. Value type; Fmt.Encoding is an RTL singleton, never freed.
  /// </remarks>
  TTextEditFileResult = record
    /// <summary>The path under its first spelling in the plan (Apply groups case-insensitively).</summary>
    Path: string;
    /// <summary>False when the file does not exist.</summary>
    Exists: Boolean;
    /// <summary>How the file is stored; the write keeps it.</summary>
    Fmt: TTextFileFormat;
    /// <summary>The file's bytes as read (the .bak content).</summary>
    OldBytes: TBytes;
    /// <summary>The decoded current text.</summary>
    OldText: string;
    /// <summary>The text Apply writes (OldText when Applied = 0).</summary>
    NewText: string;
    /// <summary>The number of edits that changed the file.</summary>
    Applied: Integer;
    /// <summary>Why the file as a whole cannot be written ('' = it can); Applied is 0 then.</summary>
    Refused: string;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.ConvertApply.DoConvertApply.PerformApplyWrites (DRagLint.CLI.ConvertApply.pas), [drag-lint]DRagLint.CLI.ConvertApply.DoConvertApply.RunUnit (DRagLint.CLI.ConvertApply.pas), [drag-lint]DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas), [drag-lint]DRagLint.CLI.ConvertApply.RefuseUnapplicablePlan (DRagLint.CLI.ConvertApply.pas), [drag-lint]DRagLint.CLI.CycleFix.StageShadow (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.DocVerbs.ApplyDocEditsGuarded (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocument (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentDescribeInRemarks (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentStripQName (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.ReportDocBatch (DRagLint.CLI.DocVerbs.pas),
  /// [drag-lint]DRagLint.CLI.DocVerbs.ReportStrip (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.ExtractSuperclass.Apply (DRagLint.CLI.ExtractSuperclass.pas), [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LooseFix.TLooseFile.Create (DRagLint.CLI.LooseFix.pas), [drag-lint]DRagLint.CLI.LooseFix.TLooseFile.OnlyHarmless (DRagLint.CLI.LooseFix.pas), [drag-lint]DRagLint.CLI.OtherVerbs.ApplyCreateOverloadEdits (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoCreateEnumHelper (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoExtractMethod (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoMoveMember (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSafeDelete (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.Support.EditedFiles (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.WriteFixerEdits (DRagLint.CLI.Support.pas),
  /// [drag-lint]DRagLint.CLI.UsesVerbs.DoFindUnit (DRagLint.CLI.UsesVerbs.pas), [drag-lint]DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.LSP.UsesOnSave.TUsesOnSave.RemoveUnusedEntries (DRagLint.LSP.UsesOnSave.pas), [drag-lint]DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.RenderDryRun (DRagLint.Refactor.ExtractMethod.pas), [drag-lint]DRagLint.Refactor.Preview.PreviewAddEdits (DRagLint.Refactor.Preview.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.Apply (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.RenameProof.RenameGateFiles (DRagLint.Refactor.RenameProof.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.ConvertApply, [drag-lint]DRagLint.CLI.CycleFix, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.ExtractSuperclass, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.LooseFix, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.Convert.Apply, [drag-lint]DRagLint.LSP.UsesOnSave, [drag-lint]DRagLint.Refactor.ExtractMethod, [drag-lint]DRagLint.Refactor.Preview, [drag-lint]DRagLint.Refactor.Rename, [drag-lint]DRagLint.Refactor.RenameProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTextEditApplier = class
  private
    /// <summary><!-- drag-lint:auto sum -->One kept edit applied to ALines (the per-kind
    /// half of ApplyGroup).</summary>
    /// <param name="ALines"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="AEdit"><!-- drag-lint:auto type -->const TTextEdit</param>
    /// <param name="AApplied"><!-- drag-lint:auto type -->var Integer</param>
    /// <param name="ASkippedEdits"><!-- drag-lint:auto type -->var Integer</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyGroup (DRagLint.Refactor.TextEdit.pas)</para>
    /// <para>Calls: Copy, DRagLint.Refactor.TextEdit.ApplyReplaceLines, DRagLint.Refactor.TextEdit.ReplaceEditIsValid, System.Classes.TStringList.Delete, System.Classes.TStringList.Insert, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Classes.TStrings.Put, System.Math.InRange/3, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Complexity: 23 (cyclomatic, outer body), 64 lines (full implementation)</para>
    /// <para>Mutates: AApplied (var), ASkippedEdits (var)</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.ApplyReplaceLines"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.ReplaceEditIsValid"/>
    /// <seealso cref="System.Classes.TStringList.Delete"/>
    /// <seealso cref="System.Classes.TStringList.Insert"/>
    /// <seealso cref="System.Classes.TStrings.Get"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure ApplyOneEdit(ALines: TStringList; const AEdit: TTextEdit; var AApplied, ASkippedEdits: Integer);
    /// <summary>1.27.0 (C9): ONE file's edits applied to its
    /// text -- the shared core of Apply and ApplyToText, so the in-memory preview
    /// convert-apply re-indexes is, by construction, the text Apply writes. AApplied is
    /// the number of edits that changed the lines (0 = Apply leaves the file alone).
    /// AQuiet suppresses the overlapping-delete note on stderr (a preview is not a
    /// refusal).</summary>
    /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AContent"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AGroup"><!-- drag-lint:auto type -->TList&lt;TTextEdit&gt;</param>
    /// <param name="AQuiet"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="ASkippedEdits"><!-- drag-lint:auto type -->var Integer</param>
    /// <param name="AApplied"><!-- drag-lint:auto type -->out Integer</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: AContent; SB.ToString.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyInMemory (DRagLint.Refactor.TextEdit.pas), DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyToText (DRagLint.Refactor.TextEdit.pas)</para>
    /// <para>Calls: DRagLint.Refactor.TextEdit.AnchorIsValid, DRagLint.Refactor.TextEdit.CollectBrokenAtoms, DRagLint.Refactor.TextEdit.DeletesOverlap, DRagLint.Refactor.TextEdit.DropEmptyVarHeaders, DRagLint.Refactor.TextEdit.EditAtomKey, DRagLint.Refactor.TextEdit.EditTopLine, DRagLint.Refactor.TextEdit.GiveLineEndsBack, DRagLint.Refactor.TextEdit.JoinKeepingLineBreaks, DRagLint.Refactor.TextEdit.JoinUsesEdits, DRagLint.Refactor.TextEdit.KeepsForeignText (+18 more)</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 131 lines (full implementation)</para>
    /// <para>Mutates: AApplied (out), ASkippedEdits (var)</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.AnchorIsValid"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.CollectBrokenAtoms"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.DeletesOverlap"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.DropEmptyVarHeaders"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.EditAtomKey"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ApplyGroup(const AFilePath, AContent: string; AGroup: TList<TTextEdit>;
      AQuiet: Boolean; var ASkippedEdits: Integer; out AApplied: Integer): string;
  public
    /// <summary>The text Apply would write for one file, computed in memory
    /// (1.27.0, C9): the same sort, stale-anchor and overlap checks and the
    /// same re-serialisation (in AContent's own line-break style, see
    /// TTextFileFormat.LineBreakOf), without touching the disk.</summary>
    /// <param name="AFilePath">The file the edits target; only edits whose
    /// FilePath equals it (case-insensitively) are applied.</param>
    /// <param name="AContent">The file's current text.</param>
    /// <param name="AEdits">The edit set; edits for other files are ignored.</param>
    /// <returns>The edited text, or AContent unchanged when no edit applies
    /// (Apply would then leave the file alone).</returns>
    /// <remarks>
    /// Pure. convert-apply re-indexes this text to reconcile the
    /// converted unit's uses clauses before anything is written.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.CycleFix.StageShadow (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.LooseFix.TLooseFile.OnlyHarmless (DRagLint.CLI.LooseFix.pas), DRagLint.CLI.Support.EditedFiles (DRagLint.CLI.Support.pas), DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas) (+2 more)</para>
    /// <para>Calls: DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyGroup, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
    /// <para>Returns: ApplyGroup(AFilePath, AContent, Group, True, Skipped, Applied)</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyGroup"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ApplyToText(const AFilePath, AContent: string; const AEdits: TArray<TTextEdit>): string;
    /// <summary>Applies edits per file, back-to-front by line, preserving the
    /// file's encoding, BOM and line-break style (TTextFileFormat) + (optional)
    /// .bak backup. Returns files touched.</summary>
    /// <param name="AEdits"><!-- drag-lint:auto type -->const TArray&lt;TTextEdit&gt;</param>
    /// <param name="AWriteBackups"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: Apply(AEdits, AWriteBackups,
    /// Skipped).</returns>
    /// <remarks>
    /// Edits are validated before they are written: a
    /// tekReplaceInLine whose Col lies past end-of-line is REJECTED (it would
    /// otherwise degrade into a silent append), and one carrying a non-empty
    /// ExpectText is rejected unless the current line really holds that text at
    /// [Col, EndCol) (compared case-insensitively). Use the overload with
    /// ASkippedEdits to learn how many were dropped.
    /// A file whose every edit was rejected is NOT rewritten and gets NO .bak --
    /// it is not counted as touched either. This matters beyond tidiness: the
    /// write path re-serializes through a TStringList (one line-break style for the whole file),
    /// so an unconditional rewrite would modify a file that no edit had changed.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ConvertApply.DoConvertApply.PerformApplyWrites (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.DocVerbs.DoDocumentDescribeInRemarks (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentStripQName (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.ExtractSuperclass.Apply (DRagLint.CLI.ExtractSuperclass.pas) (+7 more)</para>
    /// <para>Calls: DRagLint.Refactor.TextEdit.TTextEditApplier.Apply/3, DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyInMemory, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextEditApplier.Apply"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyInMemory"/>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyGroup"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Apply(const AEdits: TArray<TTextEdit>; AWriteBackups: Boolean): Integer; overload;
    /// <summary>Same as Apply(AEdits, AWriteBackups), additionally reporting how
    /// many edits the pre-write validation dropped.</summary>
    /// <param name="AEdits">The edit set.</param>
    /// <param name="AWriteBackups">True writes a .bak beside each touched file.</param>
    /// <param name="ASkippedEdits">Out: count of edits rejected before writing --
    /// a tekReplaceInLine whose Col is past end-of-line, or whose non-empty
    /// ExpectText does not match the current line at [Col, EndCol). Non-zero
    /// means the producer's coordinates are stale for that file and the caller
    /// should surface a "reindex and re-run" hint; those sites were NOT
    /// written.</param>
    /// <returns>Number of files ACTUALLY modified -- a file whose every edit was
    /// rejected is not rewritten, backed up, or counted.</returns>
    /// <exception cref="EInOutError"><!-- drag-lint:auto exc -->via DRagLint.Refactor.TextEdit.FailWriteForTests: %s=%d: simulated write failure on %s</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// Edits are grouped by FilePath CASE-INSENSITIVELY (Ruling 13): one file
    /// spelled two ways is one group -- read once, its .bak written once from
    /// the original bytes, written once under the first spelling seen.
    /// Pinned by DLTester DLT.T3s4.RenameOwnersHarness P3-P5.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.ApplyDocEditsGuarded (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.Refactor.TextEdit.TTextEditApplier.Apply/2 (DRagLint.Refactor.TextEdit.pas)</para>
    /// <para>Calls: DRagLint.Core.BackupFile.KeepBackup, DRagLint.Refactor.TextEdit.FailWriteForTests, DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyInMemory, DRagLint.Refactor.TextEdit.TTextFileFormat.Encode</para>
    /// <para>Returns: Touched</para>
    /// <para>Overload 2 of 2</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Core.BackupFile.KeepBackup"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.FailWriteForTests"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyInMemory"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.Encode"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextEditApplier.Apply"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Apply(const AEdits: TArray<TTextEdit>; AWriteBackups: Boolean;
      out ASkippedEdits: Integer): Integer; overload;
    /// <summary>The whole of Apply except the writes: every file of the edit set read, decoded and edited in memory
    /// (2.1 F01, the refactor-preview/1 source).</summary>
    /// <param name="AEdits">The edit set.</param>
    /// <param name="AQuiet">True suppresses the overlapping-delete note on stderr (a preview is not a refusal).</param>
    /// <param name="ASkippedEdits">Out: the edits the pre-write validation dropped, counted as Apply counts them.</param>
    /// <returns>One entry per distinct file (case-insensitive), in Apply's write order.</returns>
    /// <exception cref="EEncodingError">A file's bytes do not decode.</exception>
    /// <remarks>
    /// Apply writes Fmt.Encode(NewText) of every entry with Applied &gt; 0 and nothing else, so a preview built from
    /// this result is the apply byte for byte, by construction. Reads files; writes nothing.
    /// </remarks>
    class function ApplyInMemory(const AEdits: TArray<TTextEdit>; AQuiet: Boolean;
      out ASkippedEdits: Integer): TArray<TTextEditFileResult>;
    /// <summary>Human-readable preview of the edit set.</summary>
    /// <param name="AEdits"><!-- drag-lint:auto type -->const TArray&lt;TTextEdit&gt;</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: SB.ToString.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ConvertApply.DoConvertApply.RunUnit (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.DocVerbs.DoDocument (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentDescribeInRemarks (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.ReportDocBatch (DRagLint.CLI.DocVerbs.pas) (+6 more)</para>
    /// <para>Calls: System.SysUtils.Format/2, System.SysUtils.TStringBuilder.AppendLine/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Replace/2</para>
    /// <para>Pure</para>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.AppendLine"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RenderDryRun(const AEdits: TArray<TTextEdit>): string;
    /// <summary>Why Apply would refuse part of an edit set, or '' when it
    /// would apply every file's edits (1.25.1).</summary>
    /// <param name="AEdits">The whole plan, every file's edits.</param>
    /// <returns>'' or, for the first file whose edits Apply would refuse
    /// whole, 'refused N edit(s) to &lt;file&gt; -- overlapping delete ranges
    /// (an engine defect)'.</returns>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// The same overlap test Apply makes per file, without reading
    /// or writing anything, so a caller can refuse a multi-file plan BEFORE
    /// any file is written -- Apply works file by file and cannot undo a file
    /// it already wrote. Stale-anchor edits are not considered: they are
    /// skipped one by one by design. Files are grouped case-insensitively,
    /// as Apply groups them (Ruling 13; DLTester DLT.T3s4.RenameOwnersHarness P6). Pure.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ConvertApply.RefuseUnapplicablePlan (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.CycleFix.StageShadow (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.Preview.PreviewAddEdits (DRagLint.Refactor.Preview.pas)</para>
    /// <para>Calls: DRagLint.Refactor.TextEdit.DeletesOverlap, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TObjectDictionary.Create/2, System.SysUtils.Format/2</para>
    /// <para>Returns: ''; Format('refused %d edit(s) to %s -- overlapping delete ranges (an engine defect)', [FileMap[P].Count, P])</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.DeletesOverlap"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetItem"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RefusalOf(const AEdits: TArray<TTextEdit>): string;
    /// <summary>Withdraws, WHOLE, every fix one of whose edits would not apply
    /// to its file as it is on disk now (lane IATOM, 2026-10-27).</summary>
    /// <param name="AEdits">The plan; edits are tied into fixes by EditAtomKey.</param>
    /// <param name="AWithdrawnOwners">Out: the distinct non-empty Owner of every
    /// withdrawn edit, in plan order -- the findings to report as declined.</param>
    /// <returns>AEdits minus the withdrawn fixes' edits, order kept. Edits with
    /// no atom key (unattributed builders) always pass through.</returns>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// The check is the applier's own (EditWouldApply: the stale-anchor
    /// guard, the in-line span guard, the replace-lines whole-line guard, range
    /// checks), made against each file read once, before any edit -- so a fix
    /// whose interface removal no longer matches never lands its implementation
    /// insert alone (E2004, engine dogfood 2026-10-27). A fix spanning several
    /// files is withdrawn from all of them. Reads files; writes nothing.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Refactor.TextEdit.CollectBrokenAtoms, DRagLint.Refactor.TextEdit.EditAtomKey, DRagLint.Refactor.TextEdit.TTextFileFormat.ReadFile, System.Classes.TStringList.Clear, System.Classes.TStringList.Create/0, System.Classes.TStringList.Create/3, System.Classes.TStringList.IndexOf, System.Classes.TStrings.GetCount, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.Add (+8 more)</para>
    /// <para>Mutates: AWithdrawnOwners (out)</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.CollectBrokenAtoms"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.EditAtomKey"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.ReadFile"/>
    /// <seealso cref="System.Classes.TStringList.Clear"/>
    /// <seealso cref="System.Classes.TStringList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function WithdrawBrokenFixes(const AEdits: TArray<TTextEdit>;
      out AWithdrawnOwners: TArray<string>): TArray<TTextEdit>;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.UsesVerbs.DoFindUnit (DRagLint.CLI.UsesVerbs.pas), DRagLint.Convert.Apply.BuildApplyPlan.BuildToTypeAdd (DRagLint.Convert.Apply.pas)</para>
  /// <para>Used in units: DRagLint.CLI.UsesVerbs, DRagLint.Convert.Apply</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFindUnitRefactoring = class
  public
    /// <summary>Computes edits to add the unit declaring AName to AInFile's uses
    /// clause. AResolvedUnit = the chosen unit; AAlreadyUsed=True (empty result)
    /// when it is already imported. Empty result + AResolvedUnit='' when AName is
    /// unresolvable. Inserts into the implementation uses if present, else the
    /// interface uses, else a fresh implementation uses block.</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AInFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AResolvedUnit"><!-- drag-lint:auto type -->out string</param>
    /// <param name="AAlreadyUsed"><!-- drag-lint:auto type -->out Boolean</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TTextEdit&gt; -- Observed: Build(AStore,
    /// AStore, AName, AInFile, AResolvedUnit, AAlreadyUsed).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/7</para>
    /// <para>Overload 1 of 3</para>
    /// <para>Pure</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Build(const AStore: ISymbolStore; const AName, AInFile: string;
      out AResolvedUnit: string; out AAlreadyUsed: Boolean): TArray<TTextEdit>; overload;
    /// <summary>Same as the single-store overload, but resolves AName's
    /// declaring unit (FindSymbolsByExactName/GetFilePath) against ANameStore
    /// while AInFile's own uses-clause/insertion-point lookups (FindFileIdByPath/
    /// GetUnitUsesForFile) go against AUnitStore -- for callers whose target
    /// TYPE and target FILE are indexed in different --db stores (e.g.
    /// drag-lint convert-apply, where the To type may live in a different
    /// index than the form being converted).</summary>
    /// <param name="ANameStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="AUnitStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AInFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AResolvedUnit"><!-- drag-lint:auto type -->out string</param>
    /// <param name="AAlreadyUsed"><!-- drag-lint:auto type -->out Boolean</param>
    /// <param name="APreferInterface">False (default): the section rule above.
    /// True: target the INTERFACE uses -- appended after its last entry, or a
    /// fresh 'uses X;' after the 'interface' keyword when it has none. convert-
    /// apply passes True when the retyped field is declared in the interface
    /// section, where an implementation-only uses would not compile (E2003). A
    /// unit already used in EITHER section is still AAlreadyUsed.</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TTextEdit&gt; -- Observed:
    /// Build(ANameStore, AUnitStore, AName, AInFile, AResolvedUnit, AAlreadyUsed, Reason,
    /// APreferInterface).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.Apply.BuildApplyPlan.BuildToTypeAdd (DRagLint.Convert.Apply.pas), DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/5 (DRagLint.Refactor.TextEdit.pas)</para>
    /// <para>Calls: DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/8</para>
    /// <para>Overload 2 of 3</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Build(const ANameStore, AUnitStore: ISymbolStore; const AName, AInFile: string;
      out AResolvedUnit: string; out AAlreadyUsed: Boolean; APreferInterface: Boolean = False): TArray<TTextEdit>; overload;
    /// <summary>N-06: the two-store overload that also says WHY no edit was
    /// computed when the reason is the uses clause living in an include.</summary>
    /// <param name="ANameStore">As the two-store overload.</param>
    /// <param name="AUnitStore">As the two-store overload.</param>
    /// <param name="AName">As the two-store overload.</param>
    /// <param name="AInFile">As the two-store overload.</param>
    /// <param name="AResolvedUnit">As the two-store overload.</param>
    /// <param name="AAlreadyUsed">As the two-store overload; a unit used through
    /// an include counts as used.</param>
    /// <param name="AReason">'' when an edit was computed or the usual causes
    /// apply; the uses-in-include refusal text when the target section's only
    /// uses entries come from an include (never edited, and a fresh clause
    /// there would be a second uses clause).</param>
    /// <param name="APreferInterface">As the two-store overload.</param>
    /// <returns>The edits; empty with AReason set on the include refusal.</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// Include rows are never the insertion anchor: the edit goes after
    /// the last INLINE entry of the section.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.UsesVerbs.DoFindUnit (DRagLint.CLI.UsesVerbs.pas), DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/7 (DRagLint.Refactor.TextEdit.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Core.Model.IncludeUsesRefusal, DRagLint.Core.Model.TUnitUse.FromInclude, DRagLint.Refactor.TextEdit.PickUsesAnchor, System.Classes.TStringList.Create/0, System.Classes.TStrings.Get (+16 more)</para>
    /// <para>Returns: nil; [Edit]</para>
    /// <para>Overload 3 of 3</para>
    /// <para>Complexity: 26 (cyclomatic, outer body), 159 lines (full implementation)</para>
    /// <para>Mutates: AResolvedUnit (out), AAlreadyUsed (out), AReason (out)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Build(const ANameStore, AUnitStore: ISymbolStore; const AName, AInFile: string;
      out AResolvedUnit: string; out AAlreadyUsed: Boolean; out AReason: string;
      APreferInterface: Boolean = False): TArray<TTextEdit>; overload;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.OtherVerbs.DoSafeDelete (DRagLint.CLI.OtherVerbs.pas)</para>
  /// <para>Used in units: DRagLint.CLI.OtherVerbs</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSafeDeleteRefactoring = class
  public
    /// <summary>Edits to delete the declaration (and impl body, for a routine)
    /// of AQName, but ONLY when it has zero references. Reference check uses
    /// FindCallersByName(short name) -- FindReferencesTo is unreliable (refs.
    /// symbol_id is NULL in the index). Returns empty + ARefuseReason when the
    /// symbol is referenced or not found. Every delete is anchored (its first
    /// line must still name the symbol) and both share one atom group, so an
    /// index older than the file makes the applier refuse them together (2.1).</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ARefuseReason"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TTextEdit&gt; -- Observed: nil;
    /// Edits.ToArray.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoSafeDelete (DRagLint.CLI.OtherVerbs.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.ReadSourceFileText, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Refactor.TextEdit.LastSeg, DRagLint.Refactor.TextEdit.LinksAnObject, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.ToArray, System.SysUtils.ExtractFileName, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 17 (cyclomatic, outer body), 87 lines (full implementation)</para>
    /// <para>Mutates: ARefuseReason (out)</para>
    /// <seealso cref="DRagLint.Core.Encoding.ReadSourceFileText"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Refactor.TextEdit.LastSeg"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Build(const AStore: ISymbolStore; const AQName: string;
      out ARefuseReason: string): TArray<TTextEdit>;
  end;

  /// <summary>One character a write would lose in an ANSI file (convert-apply encoding guard).</summary>
  /// <remarks>
  /// Code is the Unicode code point, Text its string form, Line the 1-based line of its
  /// first occurrence in the text as it would be written.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.ConvertApplyJson.pas), DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.ConvertApplyJson.EmitApplyJson (DRagLint.CLI.ConvertApplyJson.pas)</para>
  /// <para>Used in units: DRagLint.CLI.ConvertApply, DRagLint.CLI.ConvertApplyJson</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEncodingMisfit = record
    Code: Integer;
    Text: string;
    Line: Integer;
  end;

/// <summary>The engine's name for how a text file is stored: ansi, utf8, utf8-bom or utf16-bom.</summary>
/// <param name="AFmt">A format from TTextFileFormat.Decode.</param>
/// <returns>One of ansi | utf8 | utf8-bom | utf16-bom.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas), DRagLint.Refactor.FontReplace.TPlanner.RefuseUtf16Forms (DRagLint.Refactor.FontReplace.pas), DRagLint.Refactor.Preview.PreviewAddEdits (DRagLint.Refactor.Preview.pas), DRagLint.Refactor.Preview.PreviewTextOf (DRagLint.Refactor.Preview.pas)</para>
/// <para>Calls: System.SysUtils.TEncoding.GetANSI, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: 'ansi'; if Length(AFmt.Preamble) &gt; 0 then 'utf8-bom'; 'utf16-bom'</para>
/// <seealso cref="System.SysUtils.TEncoding.GetANSI"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TextFileEncodingName(const AFmt: TTextFileFormat): string;

/// <summary>The distinct code points in AValues that an ANSI file cannot hold.</summary>
/// <param name="AFmt">The target file's format; only ansi can lose characters.</param>
/// <param name="AValues">The strings a write would put into the file.</param>
/// <returns>Code points in first-seen order; empty unless AFmt is ansi. "Fits" is a lossless
/// round trip through TEncoding.ANSI (the active code page).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas), DRagLint.Refactor.Preview.PreviewAddEdits (DRagLint.Refactor.Preview.pas)</para>
/// <para>Calls: Copy, DRagLint.Refactor.TextEdit.CodePointAt, DRagLint.Refactor.TextEdit.EncodingHolds, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.TEncoding.GetANSI</para>
/// <para>Returns: nil; Seen.ToArray</para>
/// <seealso cref="DRagLint.Refactor.TextEdit.CodePointAt"/>
/// <seealso cref="DRagLint.Refactor.TextEdit.EncodingHolds"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Contains"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UnfitCodePoints(const AFmt: TTextFileFormat; const AValues: TArray<string>): TArray<Integer>;

/// <summary>Splits a text into lines and remembers how each line ended.</summary>
/// <param name="AText">The text as decoded; any mix of CRLF, LF and CR.</param>
/// <param name="ALines">Cleared, then filled with the lines TStringList.Text gives; must not be nil, and must not own its
/// Objects: each line's own line end is kept there. A line added later has none.</param>
/// <remarks>The counterpart of JoinKeepingLineBreaks. Both exist because a file can hold mixed line ends, and an edit
/// of one line must not rewrite the others (2.9 WRITEPATH29).</remarks>
procedure SplitKeepingLineBreaks(const AText: string; ALines: TStringList);

/// <summary>Joins lines that SplitKeepingLineBreaks split, each with the line end it had in the file.</summary>
/// <param name="ALines">The lines after the edits; an added line takes the file's usual line end.</param>
/// <param name="AOriginal">The text the lines came from: gives the usual line end (TTextFileFormat.LineBreakOf) and
/// whether the text ends with a line end.</param>
/// <returns>The new text. With unchanged lines it equals AOriginal.</returns>
function JoinKeepingLineBreaks(ALines: TStrings; const AOriginal: string): string;

/// <summary>Gives the lines a rewrite did not touch their own line ends back.</summary>
/// <param name="AOriginal">The text before the rewrite.</param>
/// <param name="ANew">The rewritten text, its lines joined with one line end by a writer that works on whole lines.</param>
/// <returns>ANew; every line that AOriginal holds at the matching place ends as it did there, and the text ends with a
/// line end only when AOriginal does.</returns>
/// <remarks>For writers that build the whole text; TTextEditApplier keeps the line ends itself.</remarks>
function KeepLineBreaks(const AOriginal, ANew: string): string;

/// <summary>The 1-based line of the first occurrence of a code point in a text.</summary>
/// <param name="AText">The text as it would be written.</param>
/// <param name="ACode">The code point to find.</param>
/// <returns>The line, or 0 when the text does not hold it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas)</para>
/// <para>Calls: Pos</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FirstLineOfCodePoint(const AText: string; ACode: Integer): Integer;

/// <summary>Rewrites the string literals of AText so characters AEnc cannot hold become
/// Delphi numeric codes, as the IDE writes a .dfm ('Gr'#246'sse').</summary>
/// <param name="AText">DFM text (a block or a fragment).</param>
/// <param name="AEnc">The target file's encoding; a character that round-trips is left alone.</param>
/// <returns>AText with unfit characters inside quoted literals replaced by #codes (one per UTF-16
/// unit); AText unchanged when nothing needs it. Characters outside literals are never touched.</returns>
/// <exception cref="ERangeError"><!-- drag-lint:auto exc -->via System.SysUtils.TStringBuilder.SetLength; via System.SysUtils.TStringBuilder.SetLength: Value</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas), DRagLint.Refactor.TextEdit.EscapeUnfitForPascal.FlushCode (DRagLint.Refactor.TextEdit.pas)</para>
/// <para>Calls: Copy, DRagLint.Refactor.TextEdit.CodePointAt, DRagLint.Refactor.TextEdit.EncodingHolds, DRagLint.Refactor.TextEdit.EscapeUnfitForDfm.CloseOut, DRagLint.Refactor.TextEdit.EscapeUnfitForDfm.OpenOut, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.GetLength, System.SysUtils.TStringBuilder.SetLength, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 86 lines (full implementation)</para>
/// <seealso cref="DRagLint.Refactor.TextEdit.CodePointAt"/>
/// <seealso cref="DRagLint.Refactor.TextEdit.EncodingHolds"/>
/// <seealso cref="DRagLint.Refactor.TextEdit.EscapeUnfitForDfm.CloseOut"/>
/// <seealso cref="DRagLint.Refactor.TextEdit.EscapeUnfitForDfm.OpenOut"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EscapeUnfitForDfm(const AText: string; AEnc: TEncoding): string;

/// <summary>The Pascal-source form of EscapeUnfitForDfm: rewrites the string literals of AText so
/// characters AEnc cannot hold become numeric codes ('a'#20013'b'), leaving every comment
/// (<c>{ }</c>, <c>(* *)</c>, <c>//</c> to the line end) byte for byte.</summary>
/// <param name="AText">Pascal source text (a fragment; line breaks allowed).</param>
/// <param name="AEnc">The target file's encoding; a character that round-trips is left alone.</param>
/// <returns>AText with unfit characters inside literals replaced; AText UNCHANGED when it holds a
/// multi-line string (<c>'''</c>), which this does not rewrite. A character outside a literal (in a
/// comment or an identifier) is never touched, so the caller can still find and refuse it.</returns>
/// <remarks>
/// Lane 142-cyc (CYC-C residue): what lets `cycles --fix` insert a line whose literal holds
/// such a character into an ANSI file instead of refusing non-ascii-text. A quote inside a comment
/// never opens a literal. Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.CheckInsertedText (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.EscapeInsertedText (DRagLint.CLI.CycleFix.pas)</para>
/// <para>Calls: Copy, DRagLint.Refactor.TextEdit.EscapeUnfitForPascal.FlushCode, EscapeUnfitForDfm, System.StrUtils.PosEx, System.SysUtils.CharInSet/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: SB.ToString</para>
/// <para>Complexity: 21 (cyclomatic, outer body), 66 lines (full implementation)</para>
/// <seealso cref="DRagLint.Refactor.TextEdit.EscapeUnfitForPascal.FlushCode"/>
/// <seealso cref="System.StrUtils.PosEx"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EscapeUnfitForPascal(const AText: string; AEnc: TEncoding): string;

/// <summary>True when bytes are a compiled (binary, TPF0 or resource-header) .dfm.</summary>
/// <param name="ABytes">The file's raw bytes.</param>
/// <returns>True for a binary form file; such a file has no text encoding.</returns>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConvertApply.DoConvertApply.PerformApplyWrites (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.ConvertApply.RaisePageError (DRagLint.CLI.ConvertApply.pas)</para>
/// <para>Calls: System.SysUtils.TEncoding.GetANSI, System.SysUtils.TEncoding.GetString/3</para>
/// <seealso cref="System.SysUtils.TEncoding.GetANSI"/>
/// <seealso cref="System.SysUtils.TEncoding.GetString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsBinaryDfmFile(const ABytes: TBytes): Boolean;

/// <summary>The bytes of a text file re-stored as UTF-8 with a BOM.</summary>
/// <param name="ABytes">The file's raw bytes, decoded as TTextFileFormat.Decode does.</param>
/// <param name="ACodePage">The code page of an ANSI file; 0 = that of this PC. Not asked for a file in UTF-8 or UTF-16.</param>
/// <param name="APath">The file the bytes come from.</param>
/// <returns>BOM + the decoded text as UTF-8; the line breaks are kept as read.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConvertApply.DoConvertApply.PerformApplyWrites (DRagLint.CLI.ConvertApply.pas)</para>
/// <para>Calls: DRagLint.Refactor.TextEdit.TTextFileFormat.Decode, System.SysUtils.TEncoding.GetANSI, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetEncoding/1, System.SysUtils.TEncoding.GetPreamble, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Text)</para>
/// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.Decode"/>
/// <seealso cref="System.SysUtils.TEncoding.GetANSI"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <seealso cref="System.SysUtils.TEncoding.GetEncoding"/>
/// <seealso cref="System.SysUtils.TEncoding.GetPreamble"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RaiseBytesToUtf8Bom(const ABytes: TBytes; ACodePage: Integer = 0; const APath: string = ''): TBytes;

/// <summary>TEST SEAM for an atomic multi-file write: raises before the AWriteNo-th write of one
/// write transaction when DRAGLINT_TEST_FAIL_WRITE_AT names that number; inert otherwise.</summary>
/// <param name="AWriteNo">1-based number of the write about to happen in this transaction.</param>
/// <param name="APath">The file about to be written (named in the message).</param>
/// <exception cref="EInOutError">Raised when DRAGLINT_TEST_FAIL_WRITE_AT equals AWriteNo.</exception>
/// <remarks>
/// Called by TTextEditApplier.Apply (convert-apply) and by `cycles --fix --apply`
/// (DRagLint.CLI.CycleFix.WriteAll), so their rollback can be proven by a test.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.CompileGate.WriteStaged.WriteOne (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.TextEdit.TTextEditApplier.Apply/3 (DRagLint.Refactor.TextEdit.pas)</para>
/// <para>Calls: System.SysUtils.Exception.CreateFmt, System.SysUtils.GetEnvironmentVariable, System.SysUtils.IntToStr/1</para>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure FailWriteForTests(AWriteNo: Integer; const APath: string);

/// <summary>Writes several files, all of them or none: when a write fails, the files written before it get their old bytes back.</summary>
/// <param name="APaths">The files; each one exists.</param>
/// <param name="AOlds">Their bytes now, in the same order.</param>
/// <param name="ANews">The bytes to write.</param>
/// <param name="AWriteBackups">Keep the old bytes beside each file (KeepBackup). After a failed write that could be taken back, the
/// backups made here are deleted again.</param>
/// <exception cref="EWriteProtected">A file cannot be written; no byte was written.</exception>
/// <exception cref="EWriteStopped">A write failed. Restored says whether every file has its old bytes; if not, the message names the
/// files that do not.</exception>
procedure WriteFilesWhole(const APaths: TArray<string>; const AOlds, ANews: TArray<TBytes>; AWriteBackups: Boolean);  // dl:ok doc-drift@d2e6 -- the body raises it through a variable: Exception.RaiseOuterException(Stopped)

/// <summary>The key that ties edits into one all-or-nothing fix.</summary>
/// <param name="AEdit">An edit.</param>
/// <returns>AEdit.AtomGroup when set, else AEdit.Owner; '' = not tied to any
/// fix (applied, or skipped, edit by edit as before).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.Autofix.DeferConflictingFixes (DRagLint.Lint.Autofix.pas), DRagLint.Refactor.TextEdit.CollectBrokenAtoms (DRagLint.Refactor.TextEdit.pas), DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyGroup (DRagLint.Refactor.TextEdit.pas), DRagLint.Refactor.TextEdit.TTextEditApplier.WithdrawBrokenFixes (DRagLint.Refactor.TextEdit.pas)</para>
/// <para>Returns: if AEdit.AtomGroup &lt;&gt; '' then AEdit.AtomGroup</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EditAtomKey(const AEdit: TTextEdit): string;

/// <summary>Drops the comments AText starts with, reading on across lines inside one that is still open.</summary>
/// <param name="AText">One source line, or the rest of one after its attribute groups.</param>
/// <param name="AOpenCloser">In/out: the closer of a comment still open ('' = none), carried from line to line.</param>
/// <returns>The first text after the comments, trimmed; '' when the line holds nothing else.</returns>
/// <remarks>
/// Pure. A compiler directive counts as a comment. The text between a decorated declaration's
/// attribute and its heading: the stale-anchor guard here and Doc.Batch's tamper test read it alike.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Batch.DeclarationNames (DRagLint.Doc.Batch.pas), DRagLint.Refactor.TextEdit.TextAfterAttributes (DRagLint.Refactor.TextEdit.pas)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.Trim, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Mutates: AOpenCloser (var)</para>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SkipLeadingComments(const AText: string; var AOpenCloser: string): string;

implementation

uses
  System.Character, System.StrUtils, System.Math,
  DRagLint.Core.Model, DRagLint.Core.DelphiName, DRagLint.Core.Encoding, DRagLint.Core.BackupFile;

const
  MAX_ASCII = 127;
  OTHER_LINES_CHANGED = -1; { ApplyGroup's AApplied: the result was thrown away }
  LINE_OUTSIDE = 'a line outside the changed ones would change (an engine defect)';
  LOSES_BYTES = 'its characters cannot be written back as they are (a character that is not valid in the encoding of the file, line %d)';

{ The code point starting at S[I] and how many UTF-16 units it spans (2 for a valid surrogate pair). }
function CodePointAt(const S: string; I: Integer; out ALen: Integer): Integer;
const
  HighSurrogateLo = $D800;
  HighSurrogateHi = $DBFF;
  LowSurrogateLo  = $DC00;
  LowSurrogateHi  = $DFFF;
  SurrogateBase   = $10000;
  SurrogateBits   = $400;
begin
  ALen:= 1;
  Result:= Ord(S[I]);
  if InRange(Result, HighSurrogateLo, HighSurrogateHi) and (I < Length(S))
    and (Ord(S[I + 1]) >= LowSurrogateLo) and (Ord(S[I + 1]) <= LowSurrogateHi) then
  begin
    Result:= SurrogateBase + (Result - HighSurrogateLo) * SurrogateBits + (Ord(S[I + 1]) - LowSurrogateLo);
    ALen:= 2;
  end;
end;

function TextFileEncodingName(const AFmt: TTextFileFormat): string;
begin
  if AFmt.IsAnsi then Result:= 'ansi'
  else if AFmt.Encoding = TEncoding.UTF8 then Result:= if Length(AFmt.Preamble) > 0 then 'utf8-bom' else 'utf8'
  else Result:= 'utf16-bom';
end;

{ True when AEnc stores AUnit (one code point as UTF-16 units) and reads it back unchanged. }
function EncodingHolds(AEnc: TEncoding; const AUnit: string): Boolean;
begin
  Result:= AEnc.GetString(AEnc.GetBytes(AUnit)) = AUnit;
end;

function UnfitCodePoints(const AFmt: TTextFileFormat; const AValues: TArray<string>): TArray<Integer>;
const
  AsciiLimit = $80;
var
  Len, Cp: Integer;
  Seen   : TList<Integer>;
begin
  Result:= nil;
  if not AFmt.IsAnsi then Exit;
  Seen:= TList<Integer>.Create;
  try
    for var V: string in AValues do
    begin
      var I: Integer:= 1;
      while I <= Length(V) do
      begin
        Cp:= CodePointAt(V, I, Len);
        if (Cp >= AsciiLimit) and not Seen.Contains(Cp) and not EncodingHolds(AFmt.Encoding, Copy(V, I, Len)) then
          Seen.Add(Cp);
        Inc(I, Len);
      end;
    end;
    Result:= Seen.ToArray;
  finally
    Seen.Free;
  end;
end;

function FirstLineOfCodePoint(const AText: string; ACode: Integer): Integer;
var
  At: Integer;
begin
  Result:= 0;
  At:= Pos(TCharacter.ConvertFromUtf32(ACode), AText);
  if At = 0 then Exit;
  Result:= 1;
  for var I: Integer:= 1 to At - 1 do
    if AText[I] = #10 then Inc(Result);
end;

function EscapeUnfitForDfm(const AText: string; AEnc: TEncoding): string;
const
  FIRST_NON_ASCII = $80; { first code unit that may need a #code }
var
  SB      : TStringBuilder;
  SrcIn   : Boolean; { the source is inside a quoted literal }
  OutIn   : Boolean; { the output has an open quote }
  LitAny  : Boolean; { the current literal produced output }
  I, Len  : Integer;
  C       : Char;

  procedure CloseOut;
  begin
    if OutIn then
    begin
      SB.Append('''');
      OutIn:= False;
    end;
  end;

  procedure OpenOut;
  begin
    if not OutIn then
    begin
      SB.Append('''');
      OutIn:= True;
    end;
    LitAny:= True;
  end;

begin
  SB:= TStringBuilder.Create;
  try
    SrcIn := False;
    OutIn := False;
    LitAny:= False;
    I:= 1;
    while I <= Length(AText) do
    begin
      C:= AText[I];
      if not SrcIn then
      begin
        SB.Append(C);
        if C = '''' then
        begin
          SrcIn := True;
          SB.Length:= SB.Length - 1;
          OutIn := False;
          LitAny:= False;
        end;
        Inc(I);
        Continue;
      end;
      if C = '''' then
      begin
        if (I < Length(AText)) and (AText[I + 1] = '''') then
        begin
          OpenOut;
          SB.Append('''''');
          Inc(I, 2);
          Continue;
        end;
        if LitAny then CloseOut else SB.Append('''''');
        SrcIn:= False;
        Inc(I);
        Continue;
      end;
      CodePointAt(AText, I, Len);
      if (Ord(C) >= FIRST_NON_ASCII) and not EncodingHolds(AEnc, Copy(AText, I, Len)) then
      begin
        CloseOut;
        LitAny:= True;
        for var K: Integer:= 0 to Len - 1 do SB.Append('#').Append(Ord(AText[I + K]));
      end
      else
      begin
        OpenOut;
        SB.Append(Copy(AText, I, Len));
      end;
      Inc(I, Len);
    end;
    if SrcIn then CloseOut; { an unterminated literal: leave the output as balanced as the input was }
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function EscapeUnfitForPascal(const AText: string; AEnc: TEncoding): string;
var
  SB   : TStringBuilder;
  Code : Integer; { 1-based start of the code run not yet emitted }
  I, J : Integer;

  { the code run [Code, pUpTo) goes out escaped; its literals are balanced (a comment never starts inside one) }
  procedure FlushCode(pUpTo: Integer);
  begin
    if pUpTo > Code then SB.Append(EscapeUnfitForDfm(Copy(AText, Code, pUpTo - Code), AEnc));
  end;

begin
  if AText.Contains('''''''') then Exit(AText); { a multi-line string: not rewritten }
  SB:= TStringBuilder.Create;
  try
    Code:= 1;
    I:= 1;
    while I <= Length(AText) do
    begin
      J:= 0; { one past the comment that starts at I; 0 = no comment here }
      case AText[I] of
        '''':
          begin
            { skip the literal: up to its closing quote ('' is an escaped quote) or the line end }
            Inc(I);
            while (I <= Length(AText)) and not CharInSet(AText[I], [#13, #10]) do
              if AText[I] <> '''' then Inc(I)
              else if (I < Length(AText)) and (AText[I + 1] = '''') then Inc(I, 2)
              else Break;
            Inc(I);
            Continue;
          end;
        '{':
          begin
            J:= PosEx('}', AText, I + 1);
            J:= if J = 0 then Length(AText) + 1 else J + 1;
          end;
        '(':
          if (I < Length(AText)) and (AText[I + 1] = '*') then
          begin
            J:= PosEx('*)', AText, I + 2);
            J:= if J = 0 then Length(AText) + 1 else J + 2;
          end;
        '/':
          if (I < Length(AText)) and (AText[I + 1] = '/') then
          begin
            J:= I + 2;
            while (J <= Length(AText)) and not CharInSet(AText[J], [#13, #10]) do Inc(J);
          end;
      end;
      if J = 0 then
      begin
        Inc(I);
        Continue;
      end;
      FlushCode(I);
      SB.Append(Copy(AText, I, J - I)); { the comment, verbatim }
      Code:= J;
      I:= J;
    end;
    FlushCode(Length(AText) + 1);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function IsBinaryDfmFile(const ABytes: TBytes): Boolean;
const
  ResHeaderFirstByte = $FF;
  Signature          = 'TPF0';
begin
  Result:= ((Length(ABytes) > 0) and (ABytes[0] = ResHeaderFirstByte)) or
           ((Length(ABytes) >= Length(Signature)) and (TSourcePage.ByteText(ABytes, 0, Length(Signature)) = Signature));
end;

function RaiseBytesToUtf8Bom(const ABytes: TBytes; ACodePage: Integer = 0; const APath: string = ''): TBytes;
var
  Text: string;
begin
  if TTextFileFormat.Decode(ABytes, Text, APath).IsAnsi and (ACodePage > 0) then
    Text:= TSourcePage.Shared(ACodePage).GetString(ABytes);
  Result:= TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Text);
end;


function TTextFileFormat.IsAnsi: Boolean;
begin
  Result:= (Encoding <> TEncoding.UTF8) and (Encoding <> TEncoding.Unicode) and (Encoding <> TEncoding.BigEndianUnicode);
end;

class function TTextFileFormat.Decode(const ABytes: TBytes; out AText: string; const APath: string): TTextFileFormat;
var
  Skip: Integer;
begin
  Result.Encoding:= TSourceFile.EncodingOf(ABytes, Skip, APath);
  Result.Preamble:= Copy(ABytes, 0, Skip);
  AText:= TSourceFile.DecodeText(ABytes, APath);
  Result.Old    := ABytes;
  Result.Foreign:= TSourcePage.WriteRefusal(APath, ABytes);
  Result.Loses   := False;
  Result.LostLine:= 0;
  for var Ch: Char in AText do
    if Ord(Ch) > MAX_ASCII then
    begin
      var Back: TBytes:= Result.Preamble + Result.Encoding.GetBytes(AText);
      Result.Loses:= (Length(Back) <> Length(ABytes)) or not CompareMem(Pointer(Back), Pointer(ABytes), Length(ABytes));
      if Result.Loses then
      begin
        var At: Integer:= 0;
        while (At < Length(Back)) and (At < Length(ABytes)) and (Back[At] = ABytes[At]) do Inc(At);
        Result.LostLine:= TSourcePage.LineOfByte(ABytes, At);
      end;
      Break;
    end;
  Result.LineBreak:= LineBreakOf(AText);
end;

function TTextFileFormat.LossText: string;
begin
  Result:= if Loses then Format(LOSES_BYTES, [LostLine]) else '';
end;

class function TTextFileFormat.ReadFile(const APath: string; out AText: string): TTextFileFormat;
var
  Bytes: TBytes;
begin
  Bytes:= nil;
  if TFile.Exists(APath) then Bytes:= TSourceFile.ReadAllBytes(APath);
  Result:= Decode(Bytes, AText, APath);
end;

class function TTextFileFormat.LineBreakOf(const AText: string): string;
begin
  Result:= if AText.Contains(#10) and (not AText.Contains(#13#10)) then #10 else #13#10;
end;

function TTextFileFormat.Encode(const AText: string; const APath: string): TBytes;
begin
  var Why: string:= Foreign;
  if Why = '' then Why:= LossText;
  if Why = '' then Why:= TSourceWrite.Refusal(APath, Old, AText, Encoding);
  if Why <> '' then raise ETextNotWritten.Create((if APath <> '' then APath + ': ' else '') + Why);
  Result:= Preamble + Encoding.GetBytes(AText);
end;

type
  { How a line ended in the file; lbUnset (nil) = a line added since, or the last line of a text without a line end. }
  TLineEndKind = (lbUnset, lbCrLf, lbLf, lbCr);

procedure SplitKeepingLineBreaks(const AText: string; ALines: TStringList);
begin
  ALines.Text:= AText;
  var Pos_: Integer:= 1;
  for var I: Integer:= 0 to ALines.Count - 1 do
  begin
    Inc(Pos_, Length(ALines[I]));
    if Pos_ > Length(AText) then Exit;
    var Kind: TLineEndKind:= lbUnset;
    case AText[Pos_] of
      #10: Kind:= lbLf;
      #13: Kind:= if (Pos_ < Length(AText)) and (AText[Pos_ + 1] = #10) then lbCrLf else lbCr;
    end;
    if Kind = lbUnset then Exit; { the list split somewhere else (a #0 in the text): the rest keeps the usual line end }
    ALines.Objects[I]:= TObject(NativeInt(Ord(Kind)));
    Inc(Pos_, if Kind = lbCrLf then Length(#13#10) else 1);
  end;
end;

function JoinKeepingLineBreaks(ALines: TStrings; const AOriginal: string): string;
const
  LINE_ENDS: array[lbCrLf..lbCr] of string = (#13#10, #10, #13);
begin
  var Usual: string:= TTextFileFormat.LineBreakOf(AOriginal);
  var EndsWithBreak: Boolean:= (AOriginal <> '') and CharInSet(AOriginal[Length(AOriginal)], [#10, #13]);
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 0 to ALines.Count - 1 do
    begin
      SB.Append(ALines[I]);
      if (I = ALines.Count - 1) and not EndsWithBreak then Break;
      var Kind: TLineEndKind:= TLineEndKind(NativeInt(ALines.Objects[I]));
      SB.Append(if Kind = lbUnset then Usual else LINE_ENDS[Kind]);
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ The line of AOld that line AAt of ANew came from, at AFrom or later; -1 = an added line. Past the next line, two equal
  lines in a row are asked for: one `end;` alone also stands in the added text. }
function SourceLineOf(AOld, ANew: TStrings; AFrom, AAt: Integer): Integer;
begin
  if (AFrom < AOld.Count) and (AOld[AFrom] = ANew[AAt]) then Exit(AFrom);
  if AAt + 1 < ANew.Count then
    for var Q: Integer:= AFrom + 1 to AOld.Count - 2 do
      if (AOld[Q] = ANew[AAt]) and (AOld[Q + 1] = ANew[AAt + 1]) then Exit(Q);
  Result:= -1;
end;

{ An edit can take a block away and write it again with one more line. A line of the block that comes back gets the
  line end it had; only a file with mixed line ends can lose one. }
procedure GiveLineEndsBack(ALines: TStrings; const AOriginal: string);
begin
  var Old: TStringList:= TStringList.Create;
  try
    SplitKeepingLineBreaks(AOriginal, Old);
    var Mixed: Boolean:= False;
    for var I: Integer:= 1 to Old.Count - 2 do Mixed:= Mixed or (Old.Objects[I] <> Old.Objects[0]);
    if not Mixed then Exit;
    var From: Integer:= 0;
    for var I: Integer:= 0 to ALines.Count - 1 do
    begin
      var Src: Integer:= SourceLineOf(Old, ALines, From, I);
      if Src < 0 then Continue;
      if ALines.Objects[I] = nil then ALines.Objects[I]:= Old.Objects[Src];
      From:= Src + 1;
    end;
  finally
    Old.Free;
  end;
end;

function KeepLineBreaks(const AOriginal, ANew: string): string;
begin
  var Old: TStringList:= TStringList.Create;
  var Fresh: TStringList:= TStringList.Create;
  try
    SplitKeepingLineBreaks(AOriginal, Old);
    Fresh.Text:= ANew;
    var From: Integer:= 0;
    for var I: Integer:= 0 to Fresh.Count - 1 do
    begin
      var Src: Integer:= SourceLineOf(Old, Fresh, From, I);
      if Src < 0 then Continue;
      Fresh.Objects[I]:= Old.Objects[Src];
      From:= Src + 1;
    end;
    Result:= JoinKeepingLineBreaks(Fresh, AOriginal);
  finally
    Fresh.Free;
    Old.Free;
  end;
end;

{ Sort key for back-to-front application within a file: larger line first; for
  deletes use EndLine as the key so a delete is processed before any edit above
  it. tekInsertInLine/Lines use Line. }
function EditTopLine(const E: TTextEdit): Integer;
begin
  Result:= if E.Kind in [tekDeleteLines, tekReplaceLines] then E.EndLine else E.Line;
end;

{ THE STALE-POSITION GUARD for tekReplaceInLine. True when the edit may be
  written against ALine, the current on-disk content of its target line.
  Rejects two things the old unguarded path let through silently:
   * Col past end-of-line -- Copy(S, 1, C-1) + Text + Copy(S, EC, MaxInt) then
     degenerates into an APPEND, gluing the replacement onto whatever the line
     ends with (observed: `then` + `GlyActive` -> `thenGlyActive`, exit code 0);
   * a non-empty ExpectText that the line does not actually hold at
     [Col, EndCol) -- i.e. store coordinates that have drifted since indexing.
  An empty ExpectText leaves the second check off, which is exactly the historic
  behaviour every pre-existing caller relies on. }
function ReplaceEditIsValid(const E: TTextEdit; const ALine: string): Boolean;
var
  C, EC: Integer;
begin
  Result:= False;
  C:= E.Col;
  if C < 1 then C:= 1;
  if C > Length(ALine) + 1 then Exit;      { past end-of-line: reject, never append }
  if E.ExpectText = '' then Exit(True);    { unguarded (legacy) caller }
  EC:= E.EndCol;
  if EC <= C then Exit;
  if (EC - C) <> Length(E.ExpectText) then Exit;   { span width must match }
  if (EC - 1) > Length(ALine) then Exit;           { span runs past end-of-line }
  Result:= SameText(Copy(ALine, C, EC - C), E.ExpectText);
end;

{ THE STALE-ANCHOR GUARD, for edits whose Line came from the symbol store.

  ReplaceEditIsValid above answers "does this line still hold the text I am
  about to replace". It only ever applied to tekReplaceInLine, so the LINE kinds
  -- insert a block above a declaration, delete the block above it -- had no
  guard at all. That is the fourth instance of one root cause this repo has now
  hit: `unused-local`'s fixer destroyed 72 lines; the naming autofix wrote onto
  `then`/`else` and exited 0; `document --qname --apply` run twice on one class
  nested the second block inside the first and left the second symbol
  undocumented, because the store still held the PRE-EDIT start_line, which
  after the first insert pointed into the middle of the block just written.

  WHY "CONTAINS THE NAME" IS NOT ENOUGH, and the comment test is load-bearing:
  the stale coordinate in that defect landed on `/// Calls: Create` -- a line
  that DOES contain the identifier the guard is looking for. So the anchor must
  also still look like a DECLARATION: a line that starts a comment is never one.
  Together the two conditions are what makes this structural rather than a
  spelling check.

  Conservative in the only direction that matters: when the guard cannot
  confirm the anchor, the edit is DROPPED. Dropping a good edit costs a re-run;
  writing at a coordinate that has moved corrupts the user's source. }
function ContainsWholeWord(const AText, AWord: string): Boolean;
var
  L, W : string ;
  P, WL: Integer;

  function IsWordCh(const ACh: Char): Boolean;
  begin
    Result:= IsNameChar(ACh);
  end;

begin
  Result:= False;
  if AWord = '' then Exit;
  L := LowerCase(AText);
  W := LowerCase(AWord);
  WL:= Length(W);
  P := Pos(W, L);
  while P > 0 do
  begin
    if ((P = 1) or (not IsWordCh(L[P - 1]))) and
       ((P + WL > Length(L)) or (not IsWordCh(L[P + WL]))) then Exit(True);
    P:= Pos(W, L, P + 1);
  end;
end;

// 152b DOC/DF: the first non-empty text at or below line AIdx (0-based) once
// leading `[...]` attribute groups are dropped (quote- and nesting-aware), over at
// most MAX_ATTR_LINES lines; '' when a group does not close on its line. Same rule
// as Doc.Drift / Doc.Facts ReadDeclLine. Pinned by DLTester DLT.D2b2.DocAttrDeclApply152b.

// The 1-based index of the `]` that closes the `[` at S[1] (quote- and
// nesting-aware), or 0 when the group does not close in S.
function AttributeGroupEnd(const S: string): Integer;
var
  Depth: Integer;
  InStr: Boolean;
begin
  Depth:= 0;
  InStr:= False;
  for var K:= 1 to Length(S) do
  begin
    if S[K] = '''' then InStr:= not InStr
    else if InStr then Continue
    else if S[K] = '[' then Inc(Depth)
    else if S[K] = ']' then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(K);
    end;
  end;
  Result:= 0;
end;

function SkipLeadingComments(const AText: string; var AOpenCloser: string): string;
begin
  Result:= Trim(AText);
  while Result <> '' do
  begin
    if AOpenCloser = '' then
    begin
      if Result.StartsWith('//') then Exit('');
      if Result.StartsWith('{') then AOpenCloser:= '}'
      else if Result.StartsWith('(*') then AOpenCloser:= '*)'
      else Exit;
      Result:= Copy(Result, (if AOpenCloser = '}' then Length('{') else Length('(*')) + 1, MaxInt);
    end;
    var At: Integer:= Pos(AOpenCloser, Result);
    if At = 0 then Exit('');
    Result:= Trim(Copy(Result, At + Length(AOpenCloser), MaxInt));
    AOpenCloser:= '';
  end;
end;

function TextAfterAttributes(ALines: TStrings; AIdx: Integer): string;
const
  MAX_ATTR_LINES = 8;
var
  I, J: Integer;
  S   : string ;
  Open: string ;
begin
  Result:= '';
  Open:= '';
  for I:= AIdx to Min(AIdx + MAX_ATTR_LINES, ALines.Count) - 1 do
  begin
    { a comment between the attribute and its heading, or after the attribute, is not the heading }
    S:= SkipLeadingComments(ALines[I], Open);
    while (S <> '') and (S[1] = '[') do
    begin
      J:= AttributeGroupEnd(S);
      if J = 0 then Exit; // unbalanced (multi-line attribute)
      S:= SkipLeadingComments(Copy(S, J + 1, MaxInt), Open);
    end;
    if S <> '' then Exit(S);
  end;
end;

{ The lines an edit touches, each closed by LF; '' when they are not all in ALines. An insert after line 0 touches none. }
function TouchedText(const E: TTextEdit; ALines: TStrings): string;
begin
  Result:= '';
  var Last: Integer:= if E.Kind in [tekDeleteLines, tekReplaceLines] then E.EndLine else E.Line;
  if (E.Line < 1) or (Last > ALines.Count) then Exit;
  var Rows: TArray<string>;
  SetLength(Rows, Last - E.Line + 1);
  for var I: Integer:= 0 to High(Rows) do Rows[I]:= ALines[E.Line - 1 + I] + #10;
  Result:= string.Join('', Rows);
end;

procedure TTextEdit.MarkSeen(ALines: TStrings);
begin
  if SeenText = '' then SeenText:= TouchedText(Self, ALines);
end;

{ Is every run of characters above 7-bit in the new text a run of the file, or the edit's own? A fix moves such text and never
  makes it: a run the file does not hold was decoded wrongly on the way. Asked only of an edit that says what it was planned on. }
function KeepsForeignText(const E: TTextEdit; const AContent: string): Boolean;
begin
  Result:= True;
  if E.SeenText = '' then Exit;
  var At: Integer:= 1;
  while At <= Length(E.Text) do
  begin
    var Stop: Integer:= At;
    while (Stop <= Length(E.Text)) and (Ord(E.Text[Stop]) > MAX_ASCII) do Inc(Stop);
    if Stop > At then
    begin
      var Run: string:= Copy(E.Text, At, Stop - At);
      if not (AContent.Contains(Run) or E.OwnWords.Contains(Run)) then Exit(False);
    end;
    At:= Stop + 1;
  end;
end;

{ Is every line of AOld that no edit touches still in ANew, in its order? A lone `var` may go (DropEmptyVarHeaders). }
function UntouchedLinesStay(AOld, ANew: TStrings; AEdits: TEnumerable<TTextEdit>): Boolean;
begin
  var Touched: TBits:= TBits.Create;
  try
    Touched.Size:= AOld.Count + 1;
    for var E: TTextEdit in AEdits do
      if E.Kind <> tekInsertLines then
        for var L: Integer:= Max(E.Line, 1) to Min(if E.Kind in [tekDeleteLines, tekReplaceLines] then E.EndLine else E.Line, AOld.Count) do
          Touched[L]:= True;
    var At: Integer:= 0;
    for var L: Integer:= 1 to AOld.Count do
    begin
      if Touched[L] then Continue;
      var From: Integer:= At;
      while (At < ANew.Count) and (ANew[At] <> AOld[L - 1]) do Inc(At);
      if At < ANew.Count then Inc(At)
      else if SameText(Trim(AOld[L - 1]), 'var') then At:= From
      else Exit(False);
    end;
    Result:= True;
  finally
    Touched.Free;
  end;
end;

{ Repairs of different rules ask for a unit each for itself. Two new uses clauses below one line become one (a section takes only one
  clause), and the same entry at the same place is written once (E2004). }
procedure JoinUsesEdits(AEdits: TList<TTextEdit>);
const
  ENTRY_TEXT = '^\s*(,\s*[\w.]+|[\w.]+\s*,)\s*$';
begin
  var LineEntry: TNameRegEx:= TNameRegEx.Create(ENTRY_TEXT);
  for var N: Integer:= AEdits.Count - 1 downto 1 do
  begin
    var Late: TTextEdit:= AEdits[N];
    if Late.Kind not in [tekInsertLines, tekInsertInLine] then Continue;
    var IsClause: Boolean:= Late.Text.StartsWith(NEW_USES_CLAUSE);
    if not IsClause and not LineEntry.IsMatch(Late.Text) then Continue;
    for var K: Integer:= 0 to N - 1 do
    begin
      var Early: TTextEdit:= AEdits[K];
      if (Early.Kind <> Late.Kind) or (Early.Line <> Late.Line) or (Early.Col <> Late.Col) then Continue;
      if IsClause and Early.Text.StartsWith(NEW_USES_CLAUSE) then
      begin
        var Names: TArray<string>:= Early.Text.Substring(Length(NEW_USES_CLAUSE)).TrimRight([';']).Split([', ']);
        for var Name: string in Late.Text.Substring(Length(NEW_USES_CLAUSE)).TrimRight([';']).Split([', ']) do
          if IndexText(Name, Names) < 0 then Names:= Names + [Name];
        Early.Text:= NEW_USES_CLAUSE + string.Join(', ', Names) + ';';
        AEdits[K]:= Early;
      end
      else if not SameText(Early.Text, Late.Text) then Continue;
      AEdits.Delete(N);
      Break;
    end;
  end;
end;

{ Does the file still hold the text the edit was planned on? }
function SeenHolds(const E: TTextEdit; ALines: TStrings): Boolean;
begin
  Result:= (E.SeenText = '') or (E.SeenText = TouchedText(E, ALines));
end;

function AnchorIsValid(const E: TTextEdit; ALines: TStrings): Boolean;
var
  S: string;
begin
  if not SeenHolds(E, ALines) then Exit(False);
  if (E.ExpectLine <= 0) or (E.ExpectText = '') then Exit(True);  { unguarded }
  if (E.ExpectLine > ALines.Count) then Exit(False);              { file shrank past it }
  S:= TrimLeft(ALines[E.ExpectLine - 1]);
  { A comment line is never a declaration -- see the header above. }
  if S.StartsWith('//') or S.StartsWith('{') or S.StartsWith('(*') then Exit(False);
  // 152b DOC/DF: an attribute group `[Test] [Ignore('x')]` is the symbol's index
  // start line; the declaration is the first text after the leading [...] groups.
  if S.StartsWith('[') then S:= TextAfterAttributes(ALines, E.ExpectLine - 1);
  Result:= ContainsWholeWord(S, E.ExpectText);
end;

{ True when two tekDeleteLines edits in AEdits (one file's edits) cover a
  common line. Overlapping deletes are never a valid plan: applied back-to-front
  the second one lands on lines the first has already shifted into place, and
  deletes whatever sits BELOW its intended span. That is how a duplicated
  doc-repair pair removed nine declarations on 2026-09-29 (both overloads of a
  pair re-resolved by name to the first). Adjacent ranges do not overlap. }
function DeletesOverlap(AEdits: TList<TTextEdit>): Boolean;
var
  Ranges: TList<TTextEdit>;
  E     : TTextEdit       ;
  I     : Integer         ;
begin
  Result:= False;
  Ranges:= TList<TTextEdit>.Create;
  try
    for E in AEdits do
      if E.Kind in [tekDeleteLines, tekReplaceLines] then Ranges.Add(E);   { a replace-lines range overlaps like a delete }
    Ranges.Sort(TComparer<TTextEdit>.Construct(
      function(const A, B: TTextEdit): Integer
      begin
        Result:= A.Line - B.Line;
      end));
    for I:= 1 to Ranges.Count - 1 do
      if Ranges[I].Line <= Ranges[I - 1].EndLine then Exit(True);
  finally
    Ranges.Free;
  end;
end;

{ 1.25.1: TEST SEAM, inert unless the environment variable names it. With
  DRAGLINT_TEST_FAIL_WRITE_AT=N, the N-th file write of one Apply call raises
  EInOutError before a byte of it is written -- the only way a test can make a
  write fail AFTER convert-apply's writability pre-check, which is what its
  rollback exists for (DLTester DLT.T2c3.Atomic). }
procedure FailWriteForTests(AWriteNo: Integer; const APath: string);
const
  TEST_FAIL_WRITE_AT = 'DRAGLINT_TEST_FAIL_WRITE_AT';
begin
  if GetEnvironmentVariable(TEST_FAIL_WRITE_AT) = IntToStr(AWriteNo) then
    raise EInOutError.CreateFmt('%s=%d: simulated write failure on %s', [TEST_FAIL_WRITE_AT, AWriteNo, APath]);
end;

{ Gives the files 0..ALast their old bytes; the answer names the ones that do not have them now.
  TEST SEAM: DRAGLINT_TEST_FAIL_ROLLBACK=1 fails each one that has to be written. }
function PutBack(const APaths: TArray<string>; const AOlds: TArray<TBytes>; ALast: Integer): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to ALast do
    try
      if SameBytes(TSourceFile.ReadAllBytes(APaths[I]), AOlds[I]) then Continue; { not reached by the change }
      if GetEnvironmentVariable('DRAGLINT_TEST_FAIL_ROLLBACK') = '1' then Result:= Result + [APaths[I]]
      else TFile.WriteAllBytes(APaths[I], AOlds[I]);
    except
      on Exception do Result:= Result + [APaths[I]];
    end;
end;

procedure WriteFilesWhole(const APaths: TArray<string>; const AOlds, ANews: TArray<TBytes>; AWriteBackups: Boolean);
begin
  RequireWritable(APaths);
  var Made: TArray<string>:= nil;
  var At: Integer:= 0;
  try
    while At < Length(APaths) do
    begin
      if AWriteBackups then
      begin
        var IsNew: Boolean;
        var Backup: string:= KeepBackup(APaths[At], AOlds[At], IsNew);
        if IsNew then Made:= Made + [Backup];
      end;
      FailWriteForTests(At + 1, APaths[At]);
      TFile.WriteAllBytes(APaths[At], ANews[At]);
      Inc(At);
    end;
  except
    on E: Exception do
    begin
      var Text: string:= Format('cannot write %s: %s. ', [APaths[At], E.Message.Split([#13, #10])[0].TrimRight(['.'])]);
      var Lost: TArray<string>:= PutBack(APaths, AOlds, At);
      if Lost = nil then
      begin
        for var Backup: string in Made do System.SysUtils.DeleteFile(Backup);
        Text:= Text + 'Every file of this change has its old text again.';
      end
      else
      begin
        Text:= Text + 'These files could not be put back and have a new or an incomplete text: ' + string.Join(', ', Lost) + '.';
        if AWriteBackups then Text:= Text + ' Their old text is in the backup beside each of them.';
      end;
      var Stopped: EWriteStopped:= EWriteStopped.Create(Text, APaths[At]);
      Stopped.Restored:= Lost = nil;
      Exception.RaiseOuterException(Stopped);
    end;
  end;
end;

class function TTextEditApplier.RefusalOf(const AEdits: TArray<TTextEdit>): string;
var
  FileMap: TObjectDictionary<string, TList<TTextEdit>>;
  Group  : TList<TTextEdit>;
  Paths  : TArray<string>;
begin
  Result := '';
  { Ruling 13: one file under two spellings (BASICS.PAS / Basics.pas) is ONE
    group, or an overlap across the spellings goes unseen. }
  FileMap:= TObjectDictionary<string, TList<TTextEdit>>.Create([doOwnsValues], TIStringComparer.Ordinal);
  try
    Paths:= nil;
    for var E: TTextEdit in AEdits do
    begin
      if not FileMap.TryGetValue(E.FilePath, Group) then
      begin
        Group:= TList<TTextEdit>.Create;
        FileMap.Add(E.FilePath, Group);
        Paths:= Paths + [E.FilePath];
      end;
      Group.Add(E);
    end;
    for var P: string in Paths do
      if DeletesOverlap(FileMap[P]) then
        Exit(Format('refused %d edit(s) to %s -- overlapping delete ranges (an engine defect)', [FileMap[P].Count, P]));
  finally
    FileMap.Free;
  end;
end;

class function TTextEditApplier.Apply(const AEdits: TArray<TTextEdit>; AWriteBackups: Boolean): Integer;
var
  Skipped: Integer;
begin
  { a refactoring is one change: with one file left out the others must stay too. A lint fix stands alone (SeenText). }
  for var R: TTextEditFileResult in ApplyInMemory(AEdits, True, Skipped) do
    if R.Refused <> '' then
      for var E: TTextEdit in AEdits do
        if (E.SeenText = '') and SameText(E.FilePath, R.Path) then raise ETextNotWritten.CreateFmt('%s: %s; nothing was written', [R.Path, R.Refused]);
  Result:= Apply(AEdits, AWriteBackups, Skipped);
end;

{ tekReplaceLines (autofix wave A0): the whole range must exist, and the first
  line must still hold the text the producer saw (when it set ExpectText) --
  else the edit is stale and only counted. A range with as many lines as before keeps the line end of each. }
procedure ApplyReplaceLines(ALines: TStringList; const AEdit: TTextEdit; var AApplied, ASkippedEdits: Integer);
begin
  if (AEdit.Line < 1) or (AEdit.EndLine < AEdit.Line) or (AEdit.EndLine > ALines.Count)
     or ((AEdit.ExpectText <> '') and (ALines[AEdit.Line - 1] <> AEdit.ExpectText)) then
  begin
    Inc(ASkippedEdits);
    Exit;
  end;
  var Parts: TArray<string>:= AEdit.Text.Replace(#13#10, #10).Split([#10]);
  if Length(Parts) = 0 then Parts:= [''];
  if Length(Parts) = AEdit.EndLine - AEdit.Line + 1 then
    for var I: Integer:= 0 to High(Parts) do ALines[AEdit.Line - 1 + I]:= Parts[I]
  else
  begin
    for var L: Integer:= AEdit.EndLine downto AEdit.Line do ALines.Delete(L - 1);
    for var PIdx: Integer:= High(Parts) downto 0 do ALines.Insert(AEdit.Line - 1, Parts[PIdx]);
  end;
  Inc(AApplied);
end;

function EditAtomKey(const AEdit: TTextEdit): string;
begin
  Result:= if AEdit.AtomGroup <> '' then AEdit.AtomGroup else AEdit.Owner;
end;

{ lane IATOM: would ApplyOneEdit WRITE this edit against ALines (the file as
  found)? The same guards ApplyOneEdit and the anchor pre-pass apply, plus a
  delete range that must lie inside the file. Edits are applied back-to-front
  and never overlap, so the answer against the unmutated snapshot is the answer
  at write time. }
function EditWouldApply(const E: TTextEdit; ALines: TStrings): Boolean;
begin
  if not AnchorIsValid(E, ALines) or not KeepsForeignText(E, ALines.Text) then Exit(False);
  case E.Kind of
    tekDeleteLines  : Result:= (E.Line >= 1) and (E.EndLine >= E.Line) and (E.EndLine <= ALines.Count);
    tekInsertInLine : Result:= InRange(E.Line, 1, ALines.Count);
    tekReplaceInLine: Result:= InRange(E.Line, 1, ALines.Count) and ReplaceEditIsValid(E, ALines[E.Line - 1]);
    tekReplaceLines : Result:= (E.Line >= 1) and (E.EndLine >= E.Line) and (E.EndLine <= ALines.Count)
                               and ((E.ExpectText = '') or (ALines[E.Line - 1] = E.ExpectText));
  else
    Result:= True;  { tekInsertLines clamps its index and always writes }
  end;
end;

{ Adds to ABad the atom key of every keyed edit of AEdits that would not apply to ALines. }
procedure CollectBrokenAtoms(AEdits: TEnumerable<TTextEdit>; ALines: TStrings; ABad: TStringList);
begin
  for var E: TTextEdit in AEdits do
    if (EditAtomKey(E) <> '') and not EditWouldApply(E, ALines) then ABad.Add(EditAtomKey(E));
end;

class function TTextEditApplier.WithdrawBrokenFixes(const AEdits: TArray<TTextEdit>;
  out AWithdrawnOwners: TArray<string>): TArray<TTextEdit>;
var
  FileMap: TObjectDictionary<string, TList<TTextEdit>>;
  Group  : TList<TTextEdit>;
  Bad    : TStringList;
  Lines  : TStringList;
  Text   : string;
begin
  AWithdrawnOwners:= nil;
  FileMap:= TObjectDictionary<string, TList<TTextEdit>>.Create([doOwnsValues], TIStringComparer.Ordinal);
  Bad    := TStringList.Create(dupIgnore, True, False);
  Lines  := TStringList.Create;
  try
    for var E: TTextEdit in AEdits do
      if EditAtomKey(E) <> '' then
      begin
        if not FileMap.TryGetValue(E.FilePath, Group) then
        begin
          Group:= TList<TTextEdit>.Create;
          FileMap.Add(E.FilePath, Group);
        end;
        Group.Add(E);
      end;
    for var Pair: TPair<string, TList<TTextEdit>> in FileMap do
    begin
      if TTextFileFormat.ReadFile(Pair.Key, Text).Loses then Lines.Clear { no edit holds on it }
      else Lines.Text:= Text;
      CollectBrokenAtoms(Pair.Value, Lines, Bad);
    end;
    if Bad.Count = 0 then Exit(AEdits);
    Result:= nil;
    for var E: TTextEdit in AEdits do
      if (EditAtomKey(E) <> '') and (Bad.IndexOf(EditAtomKey(E)) >= 0) then
      begin
        if (E.Owner <> '') and (IndexText(E.Owner, AWithdrawnOwners) < 0) then AWithdrawnOwners:= AWithdrawnOwners + [E.Owner];
      end
      else Result:= Result + [E];
  finally
    Lines.Free;
    Bad.Free;
    FileMap.Free;
  end;
end;

{ One kept edit applied to ALines (the per-kind half of ApplyGroup). }
class procedure TTextEditApplier.ApplyOneEdit(ALines: TStringList; const AEdit: TTextEdit; var AApplied, ASkippedEdits: Integer);
begin
  case AEdit.Kind of
    tekDeleteLines:
      begin
        var LHi: Integer:= AEdit.EndLine;
        var LLo: Integer:= AEdit.Line;
        if LLo < 1 then LLo:= 1;
        if LHi > ALines.Count then LHi:= ALines.Count;
        for var L: Integer:= LHi downto LLo do
          if InRange(L, 1, ALines.Count) then
          begin
            ALines.Delete(L - 1);
            Inc(AApplied);
          end;
      end;
    tekInsertLines:
      begin
        var Idx: Integer:= AEdit.Line; { insert AFTER 1-based Line => 0-based index Line }
        if Idx < 0 then Idx:= 0;
        if Idx > ALines.Count then Idx:= ALines.Count;
        { split Text on CRLF/LF so multi-line inserts keep separate lines }
        var Parts: TArray<string>:= AEdit.Text.Replace(#13#10, #10).Split([#10]);
        for var PIdx: Integer:= High(Parts) downto 0 do
          ALines.Insert(Idx, Parts[PIdx]);
        Inc(AApplied);
      end;
    tekInsertInLine:
      begin
        if (AEdit.Line >= 1) and (AEdit.Line <= ALines.Count) then  // dl:ok manual-inrange@c653 -- fixer d8ebefa10 declines this site; a hand InRange rewrite (plus System.Math in uses) is deferred -- SLZ-S10 2026-11-22
        begin
          var S: string:= ALines[AEdit.Line - 1];
          var C: Integer:= AEdit.Col;
          if C < 1 then C:= 1;
          if C > Length(S) + 1 then C:= Length(S) + 1;
          ALines[AEdit.Line - 1]:= Copy(S, 1, C - 1) + AEdit.Text + Copy(S, C, MaxInt);
          Inc(AApplied);
        end
        else
          Inc(ASkippedEdits);   { line does not exist: silently dropped before }
      end;
    tekReplaceInLine:
      begin
        if (AEdit.Line >= 1) and (AEdit.Line <= ALines.Count) then  // dl:ok manual-inrange@c653 -- fixer d8ebefa10 declines this site; a hand InRange rewrite (plus System.Math in uses) is deferred -- SLZ-S10 2026-11-22
        begin
          var S: string:= ALines[AEdit.Line - 1];
          if ReplaceEditIsValid(AEdit, S) then
          begin
            var C: Integer:= AEdit.Col;
            if C < 1 then C:= 1;
            var EC: Integer:= AEdit.EndCol;
            if EC < C then EC:= C;
            if EC > Length(S) + 1 then EC:= Length(S) + 1;
            ALines[AEdit.Line - 1]:= Copy(S, 1, C - 1) + AEdit.Text + Copy(S, EC, MaxInt);
            Inc(AApplied);
          end
          else
            Inc(ASkippedEdits);
        end
        else
          Inc(ASkippedEdits);   { line does not exist: out of range, never written }
      end;
    tekReplaceLines: ApplyReplaceLines(ALines, AEdit, AApplied, ASkippedEdits);
  end;
end;

{ 1.27.0 (C9): ONE file's edits applied to its text -- the shared core of Apply
  and ApplyToText, so the in-memory preview convert-apply re-indexes is, by
  construction, the text Apply writes. AApplied is the number of edits that
  changed the lines (0 = Apply leaves the file alone). AQuiet suppresses the
  overlapping-delete note on stderr (a preview is not a refusal). }
{ v210 N30B (D1): the first word of a code line (letters and digits only), lower case; '' for a blank line }
function FirstWordOf(const ALine: string): string;
var
  Q: Integer;
  T: string ;
begin
  T:= TrimLeft(ALine);
  Q:= 1;
  while (Q <= Length(T)) and IsNameChar(T[Q]) do Inc(Q);
  Result:= LowerCase(Copy(T, 1, Q - 1));
end;

{ v210 N30B (D1): two separate fixes that each remove one declaration of one routine var section (a converted loop's
  counter, an unused local) leave a `var` header with nothing under it, which Delphi rejects (E2029). After the edits
  of a file are applied this drops every line that is only `var` and is followed, past blank lines, by `begin` or
  `asm`: a unit-level `var` is never followed by those, so no valid code is touched.
  v210 TAILS21E: the same holds before a nested routine or a const / type / var / label / resourcestring section
  (E2029 Identifier expected). Only a class body may hold a bare `var` there legally, so a bare `var` followed by one
  of those is dropped only when the file as found (AOriginal) did not already have it. }
const
  AFTER_EMPTY_VAR: array[0..1] of string = ('begin', 'asm');
  AFTER_EMPTY_VAR_SECTION: array[0..9] of string = ('procedure', 'function', 'constructor', 'destructor', 'const',
    'type', 'var', 'threadvar', 'label', 'resourcestring');

{ v210 TAILS21E: a bare `var` line's neighbourhood -- the previous and the next non-blank line, trimmed, lower case --
  which survives edits elsewhere in the file; '' when line AIndex is not a bare `var` }
function BareVarKey(ALines: TStrings; AIndex: Integer): string;
var
  P, N: Integer;
begin
  Result:= '';
  if not SameText(Trim(ALines[AIndex]), 'var') then Exit;
  P:= AIndex - 1;
  while (P >= 0) and (Trim(ALines[P]) = '') do Dec(P);
  N:= AIndex + 1;
  while (N < ALines.Count) and (Trim(ALines[N]) = '') do Inc(N);
  Result:= LowerCase((if P >= 0 then Trim(ALines[P]) else '') + #1 + (if N < ALines.Count then Trim(ALines[N]) else ''));
end;

procedure DropEmptyVarHeaders(ALines: TStringList; const AOriginal: string);
var
  I, J, K: Integer;
  Next: string;
  Orig, PreBare: TStringList;
begin
  PreBare:= TStringList.Create;
  try
    Orig:= TStringList.Create;
    try
      Orig.Text:= AOriginal;
      for I:= 0 to Orig.Count - 1 do
        if BareVarKey(Orig, I) <> '' then PreBare.Add(BareVarKey(Orig, I));
    finally
      Orig.Free;
    end;
    I:= ALines.Count - 2;
    while I >= 0 do
    begin
      if SameText(Trim(ALines[I]), 'var') then
      begin
        J:= I + 1;
        while (J < ALines.Count) and (Trim(ALines[J]) = '') do Inc(J);
        Next:= if J < ALines.Count then FirstWordOf(ALines[J]) else '';
        if MatchText(Next, AFTER_EMPTY_VAR) then ALines.Delete(I)
        else if MatchText(Next, AFTER_EMPTY_VAR_SECTION) then
        begin
          K:= PreBare.IndexOf(BareVarKey(ALines, I));
          if K >= 0 then PreBare.Delete(K)
          else ALines.Delete(I);
        end;
      end;
      Dec(I);
    end;
  finally
    PreBare.Free;
  end;
end;
class function TTextEditApplier.ApplyGroup(const AFilePath, AContent: string; AGroup: TList<TTextEdit>;
  AQuiet: Boolean; var ASkippedEdits: Integer; out AApplied: Integer): string;
var
  Group  : TList<TTextEdit>;
  E      : TTextEdit;
  Content: string;
  Lines  : TStringList;
  Cmp    : IComparer<TTextEdit>;
  Kept   : TList<TTextEdit>;
  AppliedInFile: Integer;
begin
  Group  := AGroup;
  Content:= AContent;
  Result := AContent;
  AppliedInFile:= 0;
  AApplied:= 0;
  { back-to-front: largest top-line first so indices stay valid }
  Cmp:= TComparer<TTextEdit>.Construct(
    function(const A, B: TTextEdit): Integer
    begin
      Result:= EditTopLine(B) - EditTopLine(A);
      { 1.25.2: an `insert after L` and a delete ENDING at L share the key L
        -- two ADJACENT re-emitted blocks: the second's insert after the
        first's last line. The insert must go first: run after the delete,
        its index L lands as many lines too low as were deleted, inside a
        later block (DMREADINGS: tables spliced into their neighbours, a
        .dfm Delphi refused). TList.Sort is not stable, so the order is
        stated, never left to the sort. }
      if Result = 0 then Result:= Ord(A.Kind <> tekInsertLines) - Ord(B.Kind <> tekInsertLines);
      { same line: larger column first (back-to-front) }
      if Result = 0 then Result:= B.Col - A.Col;
    end);
  { 1.25.2: STABLE. Edits the comparer ties (two inserts at one line and
    column) are applied in REVERSE planned order, so they land in the file
    in planned order: each later insert at the same index goes above the
    earlier one. TList.Sort alone left it to the sort. }
  var Planned: TArray<TTextEdit>:= Group.ToArray;
  var Order: TList<Integer>:= TList<Integer>.Create;
  try
    for var K: Integer:= 0 to High(Planned) do Order.Add(K);
    Order.Sort(TComparer<Integer>.Construct(
      function(const IA, IB: Integer): Integer
      begin
        Result:= Cmp.Compare(Planned[IA], Planned[IB]);
        if Result = 0 then Result:= IB - IA;
      end));
    Group.Clear;
    for var K: Integer in Order do Group.Add(Planned[K]);
  finally
    Order.Free;
  end;

  Lines:= TStringList.Create;
  try
    SplitKeepingLineBreaks(Content, Lines);

    { v(PHASE A2): STALE-ANCHOR PRE-PASS, over the file AS FOUND.

      It runs BEFORE any edit is applied, and that is not a stylistic
      choice. Edits are applied back-to-front, and the doc repair path emits
      a DELETE of the old comment span plus an INSERT of the merged one --
      the delete is processed first, which shifts every line below it. An
      anchor checked mid-loop would therefore be read at the wrong offset
      for the insert, and the pair could half-apply: the existing comment
      deleted, its replacement dropped. Validating everything against the
      unmutated snapshot makes a pair fail or survive TOGETHER, since both
      carry the same anchor.

      Only ExpectLine-bearing edits are affected; every historic caller
      leaves it 0 and reaches the loop below exactly as before. }
    { lane IATOM: a FIX is applied all-or-nothing. When any edit of one atom
      (EditAtomKey -- the finding, or the group a fixer set) would not apply
      to the file as found, every edit of that atom is dropped here, before a
      byte moves: an interface removal that no longer matches must not leave
      its implementation insert behind (E2004). Unkeyed edits keep the
      historical edit-by-edit behaviour. }
    var Broken: TStringList:= TStringList.Create(dupIgnore, True, False);
    Kept:= TList<TTextEdit>.Create;
    try
      CollectBrokenAtoms(Group, Lines, Broken);
      if not AQuiet then
        for E in Group do
          if not SeenHolds(E, Lines) then
            Writeln(ErrOutput, Format('drag-lint: %s:%d: not written: the text there is not the text the change was planned on', [AFilePath, E.Line]));
      for E in Group do
        if (EditAtomKey(E) <> '') and (Broken.IndexOf(EditAtomKey(E)) >= 0) then Inc(ASkippedEdits)
        else if AnchorIsValid(E, Lines) and KeepsForeignText(E, AContent) then Kept.Add(E)
        else Inc(ASkippedEdits);

      { 2026-09-29: an engine that plans overlapping deletes has a defect,
        and applying its plan destroys lines it never meant to touch. Refuse
        the file's edits WHOLE -- a partial application is how a repair
        becomes a loss -- and say so, since the file is left as found. }
      if DeletesOverlap(Kept) then
      begin
        if not AQuiet then Writeln(ErrOutput, Format('drag-lint: refused %d edit(s) to %s -- overlapping delete ranges ' +
          '(an engine defect; the file is left unchanged)', [Kept.Count, AFilePath]));
        Inc(ASkippedEdits, Kept.Count);
        Kept.Clear;
      end;

      JoinUsesEdits(Kept);
      for E in Kept do ApplyOneEdit(Lines, E, AppliedInFile, ASkippedEdits);
      if AppliedInFile > 0 then
      begin
        DropEmptyVarHeaders(Lines, Content);
        var Found: TStringList:= TStringList.Create;
        try
          Found.Text:= Content;
          if not UntouchedLinesStay(Found, Lines, Kept) then
          begin
            AApplied:= OTHER_LINES_CHANGED;
            Exit(AContent);
          end;
        finally
          Found.Free;
        end;
      end;
    finally
      Broken.Free;
      Kept.Free;
    end;
    AApplied:= AppliedInFile;
    if AppliedInFile = 0 then Exit;
    { 2.9 WRITEPATH29: every line keeps the line end it had; only a new line takes the file's usual one (F8: CRLF
      unless the file is LF-only). The trailing line end stays as found. }
    GiveLineEndsBack(Lines, Content);
    Result:= JoinKeepingLineBreaks(Lines, Content);
  finally
    Lines.Free;
  end;
end;

class function TTextEditApplier.ApplyToText(const AFilePath, AContent: string; const AEdits: TArray<TTextEdit>): string;
var
  Group  : TList<TTextEdit>;
  Skipped: Integer;
  Applied: Integer;
begin
  Group:= TList<TTextEdit>.Create;
  try
    for var E: TTextEdit in AEdits do
      if SameText(E.FilePath, AFilePath) then Group.Add(E);
    Skipped:= 0;
    Result := ApplyGroup(AFilePath, AContent, Group, True, Skipped, Applied);
    if Applied = OTHER_LINES_CHANGED then raise ETextNotWritten.CreateFmt('%s: %s', [AFilePath, LINE_OUTSIDE]);
  finally
    Group.Free;
  end;
end;

class function TTextEditApplier.Apply(const AEdits: TArray<TTextEdit>; AWriteBackups: Boolean;
  out ASkippedEdits: Integer): Integer;
begin
  { 2.1 F01: the edits are applied in memory by ApplyInMemory -- the very routine
    --preview-json reports from -- and only written here. }
  var Paths: TArray<string>:= nil;
  var Olds: TArray<TBytes>:= nil;
  var News: TArray<TBytes>:= nil;
  { written in the order of the names (Form.dfm before Form.pas): ApplyInMemory answers in the order of a hash table,
    which changes with the folder }
  var Files: TArray<TTextEditFileResult>:= ApplyInMemory(AEdits, False, ASkippedEdits);
  TArray.Sort<TTextEditFileResult>(Files, TComparer<TTextEditFileResult>.Construct(
    function(const pLeft, pRight: TTextEditFileResult): Integer
    begin
      Result:= CompareText(pLeft.Path, pRight.Path);
    end));
  for var R: TTextEditFileResult in Files do
  begin
    { Nothing survived validation for this file: leave it exactly as found --
      no backup, no rewrite, not counted. }
    if (not R.Exists) or (R.Applied = 0) then Continue;
    Paths:= Paths + [R.Path];
    Olds := Olds + [R.OldBytes];
    News := News + [R.Fmt.Encode(R.NewText, R.Path)];
  end;
  { 2.16: a text that a file cannot hold (Encode) refuses the change before its first byte }
  WriteFilesWhole(Paths, Olds, News, AWriteBackups);
  Result:= Length(Paths);
end;

class function TTextEditApplier.ApplyInMemory(const AEdits: TArray<TTextEdit>; AQuiet: Boolean;
  out ASkippedEdits: Integer): TArray<TTextEditFileResult>;
var
  FileMap : TDictionary<string, TList<TTextEdit>>;
  E       : TTextEdit;
  Group   : TList<TTextEdit>;
  Pair    : TPair<string, TList<TTextEdit>>;
  R       : TTextEditFileResult;
begin
  Result:= nil;
  ASkippedEdits:= 0;
  { Ruling 13: group by path CASE-INSENSITIVELY. Two owners of a shared unit
    store it as BASICS.PAS and Basics.pas; as two groups the second re-read the
    first's output and overwrote the .bak with it. One group = one read, one
    .bak from the ORIGINAL bytes, one write (under the first spelling seen). }
  FileMap:= TDictionary<string, TList<TTextEdit>>.Create(TIStringComparer.Ordinal);
  try
    for E in AEdits do
    begin
      if not FileMap.TryGetValue(E.FilePath, Group) then
      begin Group:= TList<TTextEdit>.Create;
      FileMap.Add(E.FilePath, Group); end;
      Group.Add(E);
    end;

    for Pair in FileMap do
    begin
      R:= Default(TTextEditFileResult);
      R.Path  := Pair.Key;
      R.Exists:= TFile.Exists(Pair.Key);
      if R.Exists then
      begin
        R.OldBytes:= TSourceFile.ReadAllBytes(Pair.Key);
        { F8: decode by the file's BOM (none = ANSI, as before); the writer
          encodes back in the same encoding, BOM included. }
        R.Fmt    := TTextFileFormat.Decode(R.OldBytes, R.OldText, R.Path);
        if R.Fmt.Loses or (R.Fmt.Foreign <> '') then
        begin
          R.Refused:= if R.Fmt.Foreign <> '' then R.Fmt.Foreign else R.Fmt.LossText;
          Inc(ASkippedEdits, Pair.Value.Count);
        end
        else
        begin
          R.NewText:= ApplyGroup(Pair.Key, R.OldText, Pair.Value, AQuiet, ASkippedEdits, R.Applied);
          if R.Applied = OTHER_LINES_CHANGED then
          begin
            R.Refused:= LINE_OUTSIDE;
            Inc(ASkippedEdits, Pair.Value.Count);
          end
          else if R.Applied > 0 then
          begin
            R.Refused:= TSourceWrite.Refusal(R.Path, R.OldBytes, R.NewText, R.Fmt.Encoding); { a '?' would be written in its place }
            if R.Refused <> '' then Inc(ASkippedEdits, R.Applied);
          end;
        end;
        if R.Refused <> '' then
        begin
          R.NewText:= R.OldText;
          R.Applied:= 0;
          if not AQuiet then Writeln(ErrOutput, Format('drag-lint: %s: not written: %s', [Pair.Key, R.Refused]));
        end;
      end;
      Result:= Result + [R];
    end;
  finally
    for Pair in FileMap do Pair.Value.Free;
    FileMap.Free;
  end;
end;

class function TTextEditApplier.RenderDryRun(const AEdits: TArray<TTextEdit>): string;
var SB: TStringBuilder; E: TTextEdit; Last: string;
begin
  SB:= TStringBuilder.Create;
  try
    Last:= '';
    for E in AEdits do
    begin
      if E.FilePath <> Last then begin SB.AppendLine('File: ' + E.FilePath);
      Last:= E.FilePath; end;
      case E.Kind of
        tekDeleteLines : SB.AppendLine(Format('  delete lines %d..%d', [E.Line, E.EndLine]));
        tekInsertLines : SB.AppendLine(Format('  insert after line %d: %s', [E.Line, E.Text]));
        tekInsertInLine: SB.AppendLine(Format('  insert at L%d:C%d: %s', [E.Line, E.Col, E.Text]));
        tekReplaceInLine: SB.AppendLine(Format('  replace L%d:C%d..%d -> "%s"', [E.Line, E.Col, E.EndCol, E.Text]));
        tekReplaceLines : SB.AppendLine(Format('  replace lines %d..%d -> "%s"', [E.Line, E.EndLine, E.Text.Replace(#13#10, '\n').Replace(#10, '\n')]));
      end;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ N-06: the anchor scan of TFindUnitRefactoring.Build. ALast = the textually last
  INLINE entry of ASection (an include row is never the anchor: its coordinates
  are in the .inc); AIncRow = the first include-sourced entry of ASection, or a
  default record (FromInclude = False) when there is none. }
procedure PickUsesAnchor(const AUses: TArray<TUnitUse>; ASection: TUnitUseSection;
  out ALast, AIncRow: TUnitUse; out AHaveLast: Boolean);
var
  U: TUnitUse;
begin
  ALast:= Default(TUnitUse);
  AIncRow:= Default(TUnitUse);
  AHaveLast:= False;
  for U in AUses do
    if (U.Section = ASection) and U.FromInclude and not AIncRow.FromInclude then
      AIncRow:= U;
  for U in AUses do
    if ((U.Section = ASection) and not U.FromInclude) and ((not AHaveLast) or (U.StartLine > ALast.StartLine)  // dl:ok boolean-expression-complexity@1df9 -- measured 5 operators (limit 4); one syntactic shape test, named sub-expressions deferred -- SLZ-S10 2026-11-22
         or ((U.StartLine = ALast.StartLine) and (U.StartCol > ALast.StartCol))) then begin
        ALast:= U;
        AHaveLast:= True;
      end;
end;

class function TFindUnitRefactoring.Build(const AStore: ISymbolStore;
  const AName, AInFile: string; out AResolvedUnit: string; out AAlreadyUsed: Boolean): TArray<TTextEdit>;
begin
  Result:= Build(AStore, AStore, AName, AInFile, AResolvedUnit, AAlreadyUsed);
end;

class function TFindUnitRefactoring.Build(const ANameStore, AUnitStore: ISymbolStore;
  const AName, AInFile: string; out AResolvedUnit: string; out AAlreadyUsed: Boolean;
  APreferInterface: Boolean): TArray<TTextEdit>;
var
  Reason: string;
begin
  Result:= Build(ANameStore, AUnitStore, AName, AInFile, AResolvedUnit, AAlreadyUsed, Reason, APreferInterface);
end;

class function TFindUnitRefactoring.Build(const ANameStore, AUnitStore: ISymbolStore;  // dl:ok too-many-parameters@65fc, too-many-exit-points@932c -- REVIEWED 2026-10-23: params = the 7-parameter overload plus the one N-06 out-reason (a record would only rename them); exits = six guard-clause exits (nothing found, self, already used, file not indexed, no keyword line) that predate N-06, whose own exit was folded into the else-if chain
  const AName, AInFile: string; out AResolvedUnit: string; out AAlreadyUsed: Boolean;
  out AReason: string; APreferInterface: Boolean): TArray<TTextEdit>;
var
  Syms : TArray<TSymbol>;
  S    : TSymbol;
  Cands: TDictionary<string, Integer>; { unit -> score }
  Best : string; BestScore: Integer;
  FullPath: string; InFileId: Int64;
  Uses_: TArray<TUnitUse>; U: TUnitUse;
  UsedSet: TDictionary<string, Boolean>;
  UnitName: string;
  TargetSection: TUnitUseSection;
  LastInSection: TUnitUse; HaveLast: Boolean;
  IncRow: TUnitUse;
  Edit: TTextEdit;
  Pair: TPair<string, Integer>;
begin
  Result:= nil;
  AResolvedUnit:= '';
  AAlreadyUsed:= False;
  AReason:= '';

  { 1. resolve the best declaring unit -- against ANameStore, which may be a
    DIFFERENT store than AUnitStore (the type being added to the uses clause
    may be indexed in a different --db than the file it's being added to). }
  Syms:= ANameStore.FindSymbolsByExactName(AName);
  if Length(Syms) = 0 then Exit;
  Cands:= TDictionary<string, Integer>.Create;
  try
    for S in Syms do
    begin
      UnitName:= ChangeFileExt(ExtractFileName(ANameStore.GetFilePath(S.FileId)), '');
      if UnitName = '' then Continue;
      var Sc: Integer:= 1;
      if not SameText(S.Section, 'implementation') then Inc(Sc, 10); { interface-visible }
      var Cur: Integer;
      if not Cands.TryGetValue(UnitName, Cur) then Cur:= 0;
      Cands.AddOrSetValue(UnitName, Cur + Sc);
    end;
    Best:= '';
    BestScore:= -1;
    for Pair in Cands do
      if Pair.Value > BestScore then begin BestScore:= Pair.Value;
      Best:= Pair.Key; end;
  finally
    Cands.Free;
  end;
  if Best = '' then Exit;
  AResolvedUnit:= Best;

  { do not add a unit to itself }
  if SameText(ChangeFileExt(ExtractFileName(AInFile), ''), Best) then Exit;

  { 2. load the target file's existing uses -- against AUnitStore, which
    actually has AInFile indexed. }
  FullPath:= TPath.GetFullPath(AInFile);
  InFileId:= AUnitStore.FindFileIdByPath(FullPath);
  if InFileId <= 0 then InFileId:= AUnitStore.FindFileIdByPath(AInFile);
  Uses_:= nil;
  if InFileId > 0 then Uses_:= AUnitStore.GetUnitUsesForFile(InFileId);

  UsedSet:= TDictionary<string, Boolean>.Create;
  try
    for U in Uses_ do UsedSet.AddOrSetValue(LowerCase(U.UnitName), True);
    if UsedSet.ContainsKey(LowerCase(Best)) then begin AAlreadyUsed:= True;
    Exit; end;

    { 3. choose target section: implementation uses if present, else interface }
    HaveLast:= False;
    var HasImpl: Boolean:= False;
    var HasIntf: Boolean:= False;
    for U in Uses_ do
    begin
      if U.Section = uusImplementation then HasImpl:= True;
      if U.Section = uusInterface then HasIntf:= True;
    end;
    { C13 a: a caller retyping an INTERFACE declaration needs the unit there }
    if APreferInterface then TargetSection:= uusInterface
    else if HasImpl then TargetSection:= uusImplementation
    else if HasIntf then TargetSection:= uusInterface
    else TargetSection:= uusImplementation; { fresh block goes to implementation }

    { last entry in the chosen section -> append ', Best' after it. N-06: an
      include row is never the anchor (its coordinates are in the .inc). }
    PickUsesAnchor(Uses_, TargetSection, LastInSection, IncRow, HaveLast);

    if HaveLast then
    begin
      { insert ', Best' at the end of the last unit entry (before the ';') }
      Edit.FilePath:= AInFile;
      Edit.Kind:= tekInsertInLine;
      Edit.Line:= LastInSection.EndLine;
      Edit.Col:= LastInSection.EndCol;
      Edit.EndLine:= 0;
      Edit.Text:= ', ' + Best;
      Result:= [Edit];
    end
    else if IncRow.FromInclude then
      { N-06: the section's uses clause lives in an include -- never edited, and
        a fresh clause here would be a second uses clause. }
      AReason:= IncludeUsesRefusal('find-unit', IncRow, AInFile)
    else
    begin
      { no uses clause in the file at all -> a fresh "uses Best;" block.
        Insert after the 'implementation' line if the file has one, else after
        'interface'. We locate the keyword by reading the file (cheap, single file). }

      { ...BUT ONLY IF WE ACTUALLY KNOW THAT. An empty Uses_ has TWO causes and
        they demand opposite actions:
          (a) the file genuinely declares no uses clause  -> a fresh block is right;
          (b) AUnitStore does not INDEX the file at all   -> we know nothing, and
              a fresh block is a guess.
        InFileId separates them, and until now nothing did. Measured: with a
        library-only --db, `find-unit --name TEdit --in uMainZeissCopy.pas`
        proposed `insert after line 2176: uses Vcl.StdCtrls;` -- line 2176 is
        `implementation`, and that unit ALREADY has an implementation uses clause
        at 2180-2200. Under --apply that writes a SECOND uses clause into the
        section, which does not compile. The keyword scan below cannot catch it:
        it looks for `implementation` and never asks whether a uses clause
        follows.
        Refusing here yields no edits, so the caller reports "No edit computed"
        and exits 1 -- the same shape as the KeywordLine=0 refusal just below.
        Pass a --db that indexes the target file (the PROJECT index) and the
        HaveLast branch above does the right thing instead. }
      if InFileId <= 0 then Exit;

      var KeywordLine: Integer:= 0;
      if TFile.Exists(AInFile) then
      begin
        var Raw: string:= TSourcePage.ByteText(TSourceFile.ReadAllBytes(AInFile));
        var SL: TStringList:= TStringList.Create;
        try
          SL.Text:= Raw;
          var WantImpl: Boolean:= (TargetSection = uusImplementation);
          for var I: Integer:= 0 to SL.Count - 1 do
          begin
            var T: string:= LowerCase(Trim(SL[I]));
            if WantImpl and (T = 'implementation') then begin KeywordLine:= I + 1;
            Break; end;
            if (not WantImpl) and (T = 'interface') then begin KeywordLine:= I + 1;
            Break; end;
          end;
        finally
          SL.Free;
        end;
      end;
      if KeywordLine = 0 then Exit; { cannot place safely }
      Edit.FilePath:= AInFile;
      Edit.Kind:= tekInsertLines;
      Edit.Line:= KeywordLine;
      Edit.Col:= 0;
      Edit.EndLine:= 0;
      Edit.Text:= ''#13#10'uses ' + Best + ';';
      Result:= [Edit];
    end;
  finally
    UsedSet.Free;
  end;
end;

function LastSeg(const S: string): string;
var P: Integer;
begin
  P:= LastDelimiter('.', S);
  Result:= if P > 0 then Copy(S, P + 1, MaxInt) else S;
end;

// Whether the text of a unit has a directive that links an object file.
function LinksAnObject(const AText: string): Boolean;
begin
  Result:= ContainsText(AText, '{$L ') or ContainsText(AText, '{$LINK ');
end;

class function TSafeDeleteRefactoring.Build(const AStore: ISymbolStore;
  const AQName: string; out ARefuseReason: string): TArray<TTextEdit>;
var
  Syms        : TArray<TSymbol>  ;
  Sym         : TSymbol          ;
  Refs        : TArray<TReference>;
  Short       : string           ;
  Path        : string           ;
  Edits       : TList<TTextEdit> ;
  E           : TTextEdit        ;
  R           : TReference       ;
  ExternalRefs: Integer          ;
begin
  Result:= nil;
  ARefuseReason:= '';
  Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  if Length(Syms) = 0 then begin ARefuseReason:= Format('symbol "%s" not found', [AQName]);
  Exit; end;
  Sym:= Syms[0];
  Short:= LastSeg(AQName);

  { Zero-reference check via name-text match (FindReferencesTo is unreliable:
    refs.symbol_id is NULL in the index, so it always returns empty). Any ref
    row returned by FindCallersByName that is NOT at exactly the declaration's
    (FileId, StartLine) is a real external usage. If ExternalRefs > 0, refuse. }
  Refs:= AStore.FindCallersByName(Short);
  ExternalRefs:= 0;
  for R in Refs do
    if not ((R.FileId = Sym.FileId) and (R.StartLine = Sym.StartLine)) then Inc(ExternalRefs);
  if ExternalRefs > 0 then
  begin
    ARefuseReason:= Format('"%s" has %d reference(s) -- refusing to delete', [AQName, ExternalRefs]);
    Exit;
  end;

  Path:= AStore.GetFilePath(Sym.FileId);
  if Path = '' then begin ARefuseReason:= 'declaration file path unknown';
  Exit; end;

  { 2.11: an object file calls routines of its unit by name (external ones and those with a body), and the index does not see it }
  if (Sym.Kind in [skProcedure, skFunction]) and LinksAnObject(ReadSourceFileText(Path)) then
  begin
    ARefuseReason:= Format('%s links an object file, which may call "%s" -- refusing to delete', [ExtractFileName(Path), AQName]);
    Exit;
  end;

  Edits:= TList<TTextEdit>.Create;
  try
    { impl body first (higher line numbers), then declaration.
      The applier sorts back-to-front anyway, but emit in logical order. }
    if (Sym.ImplStartLine > 0) and (Sym.ImplEndLine >= Sym.ImplStartLine) then
    begin
      { 1.69 INC-QNAME: the body lines count in impl_file_id when the body sits in an include }
      E.FilePath:= if Sym.ImplFileId > 0 then AStore.GetFilePath(Sym.ImplFileId) else Path;
      E.Kind:= tekDeleteLines;
      E.Line:= Sym.ImplStartLine;
      E.EndLine:= Sym.ImplEndLine;
      E.Col:= 0;
      E.Text:= '';
      { 2.1 TAILS21D: the indexed first line must still declare the symbol, or the index is older than the file
        and the delete would remove whatever moved onto these lines; one atom, so neither delete runs alone }
      E.ExpectLine:= Sym.ImplStartLine;
      E.ExpectText:= Short;
      E.AtomGroup := 'safe-delete:' + AQName;
      Edits.Add(E);
    end;
    { 2.1 F01B: a routine with no interface declaration has Sym.Start..End on its own implementation; a second
      delete over those lines overlaps the first and the applier refuses the whole file. }
    var DeclInsideImpl: Boolean:= (Edits.Count > 0) and SameText(Edits[0].FilePath, Path)
      and (Sym.StartLine <= Edits[0].EndLine) and (Sym.EndLine >= Edits[0].Line);
    if (Sym.StartLine > 0) and (Sym.EndLine >= Sym.StartLine) and not DeclInsideImpl then
    begin
      E.FilePath:= Path;
      E.Kind:= tekDeleteLines;
      E.Line:= Sym.StartLine;
      E.EndLine:= Sym.EndLine;
      E.Col:= 0;
      E.Text:= '';
      E.ExpectLine:= Sym.StartLine; { 2.1 TAILS21D: the same anchor guard as the body }
      E.ExpectText:= Short;
      E.AtomGroup := 'safe-delete:' + AQName;
      Edits.Add(E);
    end;
    Result:= Edits.ToArray;
  finally
    Edits.Free;
  end;
end;

end.
