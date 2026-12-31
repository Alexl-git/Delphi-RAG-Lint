unit DRagLint.Diagnostics.ParseCache;

interface

uses
  System.SysUtils, System.Generics.Collections, TreeSitter, TreeSitterLib,  // dl:ok uses-movable-to-implementation@14c9 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  DRagLint.Preprocess, DRagLint.Preprocess.Types;

type
  /// <summary>One parsed source file: raw bytes + the tree-sitter tree. The owning
  /// TAstParseCache frees Tree; consumers must not.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Q.ControlFlow.Emit (DRagLint.Charts.Q.ControlFlow.pas), DRagLint.CLI.TypeFacts.AddRuleSites (DRagLint.CLI.TypeFacts.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnbalancedBeginEnd (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUndeclared (DRagLint.Diagnostics.AstChecks.pas) (+200 more)</para>
  /// <para>Used in units: DRagLint.Charts.Q.ControlFlow, DRagLint.CLI.TypeFacts, DRagLint.Diagnostics.AstChecks, DRagLint.Diagnostics.BoundsNilChecks, DRagLint.Diagnostics.CloneChecks, DRagLint.Diagnostics.ConcurrencyChecks, DRagLint.Diagnostics.ControlFlowChecks, DRagLint.Diagnostics.DeadCodeChecks, DRagLint.Diagnostics.DeclChecks, DRagLint.Diagnostics.DeclParityChecks (+109 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TParsedFile = record
    { What the parser saw and what every AST rule slices. Since the lint walk
      started preprocessing, this is the PREPROCESSED text: dead branches and
      the directives themselves are blanked to spaces. }
    Src   : TBytes;
    { The bytes as they are ON DISK. Kept because blanking removes the
      DIRECTIVES, so any check that reads directive TEXT out of the source --
      CheckSyntaxErrors.BuildConditionalRanges is the one that does -- must read
      this and not Src, or it sees no conditionals at all. Offsets are identical
      between the two: the preprocessor is offset-preserving by construction. }
    RawSrc: TBytes;
    Tree  : TTSTree;
    { 1.52 BK-COLS2: the byte offset of every line start in RawSrc, filled only when RawSrc holds a
      byte >= $80 -- nil means pure ASCII, where a tree-sitter byte column IS the character column.
      TAstParseCache.CharCol reads it. }
    LineStarts: TArray<Integer>;
  end;

  /// <summary>Process-wide parse-once cache so the many TAstChecker rules reuse one
  /// TTSTree per file instead of each re-reading and re-parsing it.</summary>
  /// <remarks>
  /// Not thread-safe; the lint pipeline is single-threaded per process.
  /// Call Clear between files in a batch to bound memory.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.Charts.Q.ControlFlow.Emit (DRagLint.Charts.Q.ControlFlow.pas), [drag-lint]DRagLint.CLI.ConfigureLspLint (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.LintJobs.PassIsOver (DRagLint.CLI.LintJobs.pas), [drag-lint]DRagLint.CLI.LintJobs.TLintWorker.DoPhases (DRagLint.CLI.LintJobs.pas), [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers.LineIsPreprocessorInactive (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoUnwith (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.InstallFileProfileResolver (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.InstallLintIncludeContexts (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoLintTree (DRagLint.CLI.OtherVerbs.pas),
  /// [drag-lint]DRagLint.CLI.RunAndCleanUp (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.ScmFind.SetUpDefines (DRagLint.CLI.ScmFind.pas), [drag-lint]DRagLint.CLI.TypeFacts.AddRuleSites (DRagLint.CLI.TypeFacts.pas), [drag-lint]DRagLint.CLI.Unwith.RunUnwith (DRagLint.CLI.Unwith.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractMainBlock (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.ExtractFile (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.SetPreprocess (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.TExtractWorker.Execute (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.RoutineAtWritesOnlyMemo/3 (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.HandleProc (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.HidesDeclaration (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.NodeKey (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.SharedRowCut (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.TailIsFree (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.CheckList (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity/2 (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally.SearchFinally (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection.VisitProcs (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity/2 (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.VisitProcs (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFireDacSqlMismatch (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFireDacSqlMismatch.WalkBody (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall.CheckSpecValid (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars.CheckGlobalVarDecls (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.CalleeBody (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.ReportAt (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.ReportOrphanLiterals (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles.ExtractFile (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles.ExtractFile.AddClass (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckLoopAtMostOnce (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckLoopAtMostOnce.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMissingInherited (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMissingInherited.CheckProc (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.CheckGlobalVarDecls (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckPathTraversal (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckPathTraversal.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRaiseInFinally (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRaiseInFinally.SearchForRaise (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRoutineMetrics (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRoutineMetrics.CheckProc.Emit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSeparateQueryFromModifier (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSeparateQueryFromModifier.VisitProc (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckShellExec (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckShellExec.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckStatGatedDestructive (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckStatGatedDestructive.Emit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints/2 (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.CheckExpr (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.FactTypeOf (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.VisitDualHandle (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread.Flag (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnbalancedBeginEnd (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUndeclared (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree.WalkBody (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals.CheckProc (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.FlagCalls (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.CheckProc.Consider (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.CheckProc.ConsiderEnumRead (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.CheckProc.TypedEntityType (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.RefAt (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat.Walk (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.BuiltIndexLists.Ask (DRagLint.Diagnostics.BoundsNilChecks.pas), [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.CalleeSizes.StoreSpec (DRagLint.Diagnostics.BoundsNilChecks.pas), [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.EmitAt (DRagLint.Diagnostics.BoundsNilChecks.pas), [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBoundsNilChecker.Check (DRagLint.Diagnostics.BoundsNilChecks.pas), [drag-lint]DRagLint.Diagnostics.CloneChecks.RunEngine (DRagLint.Diagnostics.CloneChecks.pas), [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check (DRagLint.Diagnostics.ConcurrencyChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check.EmitAt (DRagLint.Diagnostics.ConcurrencyChecks.pas), [drag-lint]DRagLint.Diagnostics.ControlFlowChecks.TCfRun.CheckTail (DRagLint.Diagnostics.ControlFlowChecks.pas), [drag-lint]DRagLint.Diagnostics.ControlFlowChecks.TCfRun.EmitAt (DRagLint.Diagnostics.ControlFlowChecks.pas), [drag-lint]DRagLint.Diagnostics.ControlFlowChecks.TControlFlowChecker.Check (DRagLint.Diagnostics.ControlFlowChecks.pas), [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check (DRagLint.Diagnostics.DeadCodeChecks.pas), [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.EmitAt (DRagLint.Diagnostics.DeadCodeChecks.pas), [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.ReadInOtherBuild (DRagLint.Diagnostics.DeadCodeChecks.pas), [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.Visit (DRagLint.Diagnostics.DeadCodeChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.DeclChecks.TDeclChecker.Check (DRagLint.Diagnostics.DeclChecks.pas), [drag-lint]DRagLint.Diagnostics.DeclChecks.TDeclRun.EmitAt (DRagLint.Diagnostics.DeclChecks.pas), [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TDeclParityChecker.Check (DRagLint.Diagnostics.DeclParityChecks.pas), [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.EmitSpan (DRagLint.Diagnostics.DeclParityChecks.pas), [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.OverridesInAnotherBuild (DRagLint.Diagnostics.DeclParityChecks.pas), [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check (DRagLint.Diagnostics.EnumOrdinalCast.pas), [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check.EmitAt (DRagLint.Diagnostics.EnumOrdinalCast.pas), [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check (DRagLint.Diagnostics.ExceptionThreadChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.Emit (DRagLint.Diagnostics.ExceptionThreadChecks.pas), [drag-lint]DRagLint.Diagnostics.ExprChecks.TExprChecker.Check (DRagLint.Diagnostics.ExprChecks.pas), [drag-lint]DRagLint.Diagnostics.ExprChecks.TExprChecker.Check.EmitAt (DRagLint.Diagnostics.ExprChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.LineOfFile (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.ReadInInactiveCode (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.Emit (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.UsedInInactiveCode (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FreedUse.CheckFreedUses (DRagLint.Diagnostics.FreedUse.pas),
  /// [drag-lint]DRagLint.Diagnostics.FreedUse.TFreedWalk.Tell (DRagLint.Diagnostics.FreedUse.pas), [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks.TLifetimeShapeChecker.Check (DRagLint.Diagnostics.LifetimeShapeChecks.pas), [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks.TShapeRun.Emit (DRagLint.Diagnostics.LifetimeShapeChecks.pas), [drag-lint]DRagLint.Diagnostics.ModernizeChecks.TModernizeChecker.Check (DRagLint.Diagnostics.ModernizeChecks.pas), [drag-lint]DRagLint.Diagnostics.ModernizeChecks.TModernizeChecker.Check.CheckFor (DRagLint.Diagnostics.ModernizeChecks.pas), [drag-lint]DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check (DRagLint.Diagnostics.NamingChecks.pas), [drag-lint]DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check.EmitAt (DRagLint.Diagnostics.NamingChecks.pas), [drag-lint]DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check.NoteDecl (DRagLint.Diagnostics.NamingChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.OwnershipChecks.TOwnershipChecker.Check (DRagLint.Diagnostics.OwnershipChecks.pas), [drag-lint]DRagLint.Diagnostics.OwnershipChecks.TOwnershipScan.Emit (DRagLint.Diagnostics.OwnershipChecks.pas), [drag-lint]DRagLint.Diagnostics.ParityExtChecks.FixEmptyThen (DRagLint.Diagnostics.ParityExtChecks.pas), [drag-lint]DRagLint.Diagnostics.ParityExtChecks.FixIdenticalBlockBranches (DRagLint.Diagnostics.ParityExtChecks.pas), [drag-lint]DRagLint.Diagnostics.ParityExtChecks.TParityExtChecker.Check (DRagLint.Diagnostics.ParityExtChecks.pas), [drag-lint]DRagLint.Diagnostics.ParityExtChecks.TParityRun.Emit (DRagLint.Diagnostics.ParityExtChecks.pas), [drag-lint]DRagLint.Diagnostics.ParseCache.finalization (DRagLint.Diagnostics.ParseCache.pas), [drag-lint]DRagLint.Diagnostics.PpChecks.TPpChecker.Check (DRagLint.Diagnostics.PpChecks.pas), [drag-lint]DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check (DRagLint.Diagnostics.SizeChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check.EmitAt (DRagLint.Diagnostics.SizeChecks.pas), [drag-lint]DRagLint.Doc.Batch.ReleaseDocParseCaches (DRagLint.Doc.Batch.pas), [drag-lint]DRagLint.Doc.Facts.CatchSpansOf (DRagLint.Doc.Facts.pas), [drag-lint]DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze (DRagLint.Doc.SymbolFacts.pas), [drag-lint]DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.Parse (DRagLint.FieldRepo.DfmReadCalc.pas), [drag-lint]DRagLint.FieldRepo.EnumCandReport.TCollectRun.AddSubject (DRagLint.FieldRepo.EnumCandReport.pas), [drag-lint]DRagLint.FieldRepo.EnumCandReport.TCollectRun.DsIdentity (DRagLint.FieldRepo.EnumCandReport.pas), [drag-lint]DRagLint.FieldRepo.EnumCandReport.TCollectRun.RefIdentity (DRagLint.FieldRepo.EnumCandReport.pas), [drag-lint]DRagLint.FieldRepo.EnumCandReport.TCollectRun.Run (DRagLint.FieldRepo.EnumCandReport.pas), [drag-lint]DRagLint.FieldRepo.EnumCandReport.TCollectRun.ScanDb (DRagLint.FieldRepo.EnumCandReport.pas),
  /// [drag-lint]DRagLint.Fix.Expr.FixGetTickCount (DRagLint.Fix.Expr.pas), [drag-lint]DRagLint.Fix.Expr.TTickGroup.Edit (DRagLint.Fix.Expr.pas), [drag-lint]DRagLint.Fix.Stmt.Col (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.ECol (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.FixCaseFewBranches (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.OpenFx (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.TFx.NodeAt.EndsAfter (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.TFx.NodeAt.StartsBy (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.V151.Legacy.WithLineOf (DRagLint.Fix.V151.Legacy.pas), [drag-lint]DRagLint.Fix.V151.TYP.ReceiverIsOwnField (DRagLint.Fix.V151.TYP.pas), [drag-lint]DRagLint.Fix.V166.AFB.DeepestAt (DRagLint.Fix.V166.AFB.pas), [drag-lint]DRagLint.Fix.V166.AFB.DeepestAt.EndsAfter (DRagLint.Fix.V166.AFB.pas), [drag-lint]DRagLint.Fix.V166.AFB.DeepestAt.StartsBy (DRagLint.Fix.V166.AFB.pas),
  /// [drag-lint]DRagLint.Fix.V166.AFB.FixMissingBeginUpdate (DRagLint.Fix.V166.AFB.pas), [drag-lint]DRagLint.Fix.V167.RCF1.ReceiverIsVariable (DRagLint.Fix.V167.RCF1.pas), [drag-lint]DRagLint.Fix.V167.RCF3.FixConsecutiveSection (DRagLint.Fix.V167.RCF3.pas), [drag-lint]DRagLint.Fix.V167.RCF3.FixLegacyInitialization (DRagLint.Fix.V167.RCF3.pas), [drag-lint]DRagLint.Fix.V167.RCF3.FixUsesNotAlphabetical (DRagLint.Fix.V167.RCF3.pas), [drag-lint]DRagLint.Fix.V167.RCF3.ReadSlots (DRagLint.Fix.V167.RCF3.pas), [drag-lint]DRagLint.Fix.V168.SCA.FixParamNameMismatch (DRagLint.Fix.V168.SCA.pas), [drag-lint]DRagLint.Fix.V168.SCA.ParamAt (DRagLint.Fix.V168.SCA.pas), [drag-lint]DRagLint.Fix.V210.Modern.EditOf (DRagLint.Fix.V210.Modern.pas), [drag-lint]DRagLint.Fix.V312.Style.FixDefaultProperty (DRagLint.Fix.V312.Style.pas), [drag-lint]DRagLint.Lint.Autofix.DeclTypeOf (DRagLint.Lint.Autofix.pas), [drag-lint]DRagLint.Lint.Autofix.OtherBuildNeeds (DRagLint.Lint.Autofix.pas),
  /// [drag-lint]DRagLint.Lint.Autofix.RoutineRows (DRagLint.Lint.Autofix.pas), [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run (DRagLint.Lint.ClassMetrics.pas), [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeLCOM4 (DRagLint.Lint.ClassMetrics.pas), [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeMiddleMan (DRagLint.Lint.ClassMetrics.pas), [drag-lint]DRagLint.Lint.EffectRules.BodyAssignsOnlyResult (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.CalleeIsDeliberate (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.CollectEffectFreeInLoopInvariant (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.CollectPropertyGetterWithEffect (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.CollectSideEffectInShortCircuit (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive (DRagLint.Lint.EffectRules.pas),
  /// [drag-lint]DRagLint.Lint.EffectRules.EdgeMarshalled (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.EffectIsNear.HappensAlways (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.FetchBodyOf (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.IsLazyChainGetter (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.TLoopInvariantRun.CalleeReadsNoState (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.BodyIsMemo (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.CollectBodyNodes (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.WritesOnlyMemo (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.FixPlace.FileText (DRagLint.Lint.FixPlace.pas), [drag-lint]DRagLint.Lint.FixPlace.RoutineOf (DRagLint.Lint.FixPlace.pas), [drag-lint]DRagLint.Lint.FixProof.Declared (DRagLint.Lint.FixProof.pas),
  /// [drag-lint]DRagLint.Lint.FixProof.IsDefaultBefore (DRagLint.Lint.FixProof.pas), [drag-lint]DRagLint.Lint.FixProof.NodeOfFinding (DRagLint.Lint.FixProof.pas), [drag-lint]DRagLint.Lint.FixProof.OldValueUnread (DRagLint.Lint.FixProof.pas), [drag-lint]DRagLint.Lint.FixProof.SpanNode (DRagLint.Lint.FixProof.pas), [drag-lint]DRagLint.Lint.FixProof.TProof.Open (DRagLint.Lint.FixProof.pas), [drag-lint]DRagLint.Lint.FixProof.TProof.Symbol (DRagLint.Lint.FixProof.pas), [drag-lint]DRagLint.Lint.FormatSettingsWrites.FindArgument (DRagLint.Lint.FormatSettingsWrites.pas), [drag-lint]DRagLint.Lint.FormatSettingsWrites.PassedByReference (DRagLint.Lint.FormatSettingsWrites.pas), [drag-lint]DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.Lint.Linter.TLinter.HarvestFile (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.Lint.MissingUses.AddHiddenNames (DRagLint.Lint.MissingUses.pas),
  /// [drag-lint]DRagLint.Lint.ProjectRules.BuildPropertyAccessorSet (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.OtherBuildMayAct (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectQueryNameWithEffect (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectRepeatedTypeSwitch (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectRepeatedTypeSwitch.RecordSite (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.Lap (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.QueryRules.TStoreTypeOracle.ClassDescends (DRagLint.Lint.QueryRules.pas),
  /// [drag-lint]DRagLint.Lint.RefTypeRules.CollectRefTypeRules (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.Emit (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.RoutineFacts (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.ScanFile (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.SwitchToFile (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.TypedFallback (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.Create (DRagLint.Lint.ThreadGuard.pas), [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.IsPlainArray (DRagLint.Lint.ThreadGuard.pas), [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.QuietName (DRagLint.Lint.ThreadGuard.pas), [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.ViewOf (DRagLint.Lint.ThreadGuard.pas),
  /// [drag-lint]DRagLint.LSP.Server.TLSPServer.IdentTreeFor (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.LSP.SyntaxTree.ParseDelphiUtf8 (DRagLint.LSP.SyntaxTree.pas), [drag-lint]DRagLint.MenuTree.TWalkCore.LoadFile (DRagLint.MenuTree.pas), [drag-lint]DRagLint.Query.HappensBefore.Handlers.THbHandlerOrderer.ReadProgram (DRagLint.Query.HappensBefore.Handlers.pas), [drag-lint]DRagLint.Query.HappensBefore.Intra.LocateDefProc (DRagLint.Query.HappensBefore.Intra.pas), [drag-lint]DRagLint.Query.HappensBefore.TopLevelSolve (DRagLint.Query.HappensBefore.pas), [drag-lint]DRagLint.Query.Metrics.MeasureDuplication (DRagLint.Query.Metrics.pas), [drag-lint]DRagLint.Query.Metrics.TMetricsLoader.LoadHalstead (DRagLint.Query.Metrics.pas), [drag-lint]DRagLint.Query.ScmFind.FindScm (DRagLint.Query.ScmFind.pas), [drag-lint]DRagLint.Query.ScmFind.TScmRun.SearchFile (DRagLint.Query.ScmFind.pas), [drag-lint]DRagLint.Query.SyntaxCount.CountSyntaxFeatures (DRagLint.Query.SyntaxCount.pas),
  /// [drag-lint]DRagLint.Refactor.ExtractMethod.ResolveExtractSelection (DRagLint.Refactor.ExtractMethod.pas), [drag-lint]DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.Build (DRagLint.Refactor.ExtractMethod.pas), [drag-lint]DRagLint.Refactor.LazyInit.FindEntryPoints (DRagLint.Refactor.LazyInit.pas), [drag-lint]DRagLint.Refactor.NamingFix.LocalFieldPrefixReason (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.LocalFieldPrefixReason.FindIdent (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.LocalNameCollides (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.LocalNameCollides.NColOf (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.ParamContractReason (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.ParamContractReason.FindParam (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.ParamImplHeaderPos (DRagLint.Refactor.NamingFix.pas),
  /// [drag-lint]DRagLint.Refactor.NamingFix.ParamImplHeaderPos.FindAt (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.DecideBareInWith (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.InWith (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.IsDeclArgName (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.Run (DRagLint.Refactor.Unwith.pas), [drag-lint]DRagLint.Report.CodeLists.TCodeListReader.ReadVarParams (DRagLint.Report.CodeLists.pas), [drag-lint]DRagLint.V151.APP.Support.IsLeftOut (DRagLint.V151.APP.Support.pas), [drag-lint]DRagLint.V151.CMP.Support.CmpFinding (DRagLint.V151.CMP.Support.pas), [drag-lint]DRagLint.V151.CMP.TV151CMPRules.CheckFile (DRagLint.V151.CMP.pas),
  /// [drag-lint]DRagLint.V151.DFMA.Support.LoadPas (DRagLint.V151.DFMA.Support.pas), [drag-lint]DRagLint.V151.DFMA.Support.NodeCol (DRagLint.V151.DFMA.Support.pas), [drag-lint]DRagLint.V151.DFMA.Support.TPasBuilder.AddClass (DRagLint.V151.DFMA.Support.pas), [drag-lint]DRagLint.V151.DFMA.Support.TPasBuilder.AddClass.AddMember (DRagLint.V151.DFMA.Support.pas), [drag-lint]DRagLint.V151.DFMA.Support.TPasBuilder.AddRoutine (DRagLint.V151.DFMA.Support.pas), [drag-lint]DRagLint.V151.DS.Support.DsCheckFile (DRagLint.V151.DS.Support.pas), [drag-lint]DRagLint.V151.DS.Support.TDsAnalysis.Emit (DRagLint.V151.DS.Support.pas), [drag-lint]DRagLint.V151.EXC.Support.TExcRun.EmitAt (DRagLint.V151.EXC.Support.pas), [drag-lint]DRagLint.V151.EXC.TV151EXCRules.CheckFile (DRagLint.V151.EXC.pas), [drag-lint]DRagLint.V151.MEM.Support.TMemRun.EmitAt (DRagLint.V151.MEM.Support.pas), [drag-lint]DRagLint.V151.MEM.TV151MEMRules.CheckFile (DRagLint.V151.MEM.pas),
  /// [drag-lint]DRagLint.V151.OO.Support.OOCheckFile (DRagLint.V151.OO.Support.pas), [drag-lint]DRagLint.V151.OO.Support.TOOScan.Add (DRagLint.V151.OO.Support.pas), [drag-lint]DRagLint.V151.RTLCOLL.CheckTicks (DRagLint.V151.RTLCOLL.pas), [drag-lint]DRagLint.V151.THRB.Support.TThrbFile.Create (DRagLint.V151.THRB.Support.pas), [drag-lint]DRagLint.V151.THRB.Support.TThrbFile.Emit (DRagLint.V151.THRB.Support.pas), [drag-lint]DRagLint.V151.TXT.Support.TxtScanText (DRagLint.V151.TXT.Support.pas), [drag-lint]DRagLint.V151.TYP.Support.TTypScan.Emit (DRagLint.V151.TYP.Support.pas), [drag-lint]DRagLint.V151.TYP.Support.TypCheckFile (DRagLint.V151.TYP.Support.pas), [drag-lint]DRagLint.V152.ATLA.Support.CheckUnitAgainst (DRagLint.V152.ATLA.Support.pas), [drag-lint]DRagLint.V152.ATLA.Support.MakeFinding (DRagLint.V152.ATLA.Support.pas), [drag-lint]DRagLint.V152.ATLA.Support.ParseDpk (DRagLint.V152.ATLA.Support.pas),
  /// [drag-lint]DRagLint.V152.ATLA.Support.TAtlaChecks.ContractClasses (DRagLint.V152.ATLA.Support.pas), [drag-lint]DRagLint.V152.ATLA.Support.TAtlaChecks.ReservedIdentifiers (DRagLint.V152.ATLA.Support.pas), [drag-lint]DRagLint.V152.ATLB.Support.NamesInInactiveBranches (DRagLint.V152.ATLB.Support.pas), [drag-lint]DRagLint.V154.EXPR.Decided.CheckDecidedConditions (DRagLint.V154.EXPR.Decided.pas), [drag-lint]DRagLint.V154.EXPR.Support.CheckBooleanPrecedence (DRagLint.V154.EXPR.Support.pas), [drag-lint]DRagLint.V154.EXPR.Support.CheckFunctionNameReads (DRagLint.V154.EXPR.Support.pas), [drag-lint]DRagLint.V154.EXPR.Support.CheckLogicalChains (DRagLint.V154.EXPR.Support.pas), [drag-lint]DRagLint.V154.EXPR.Support.NodeFinding (DRagLint.V154.EXPR.Support.pas), [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.CalleeParams (DRagLint.V154.FLOW.Support.pas), [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.Create (DRagLint.V154.FLOW.Support.pas),
  /// [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.Emit (DRagLint.V154.FLOW.Support.pas), [drag-lint]DRagLint.V154.SCHEMA.Support.CheckFieldUse (DRagLint.V154.SCHEMA.Support.pas), [drag-lint]DRagLint.V154.SCHEMA.Support.CheckSites (DRagLint.V154.SCHEMA.Support.pas), [drag-lint]DRagLint.V154.SCHEMA.Support.MayUseFields (DRagLint.V154.SCHEMA.Support.pas), [drag-lint]DRagLint.V154.SQL.Support.CallsInLoop (DRagLint.V154.SQL.Support.pas), [drag-lint]DRagLint.V154.SQL.Support.CheckParamByNameInLoop (DRagLint.V154.SQL.Support.pas), [drag-lint]DRagLint.V154.SQL.Support.CheckQueryInLoop (DRagLint.V154.SQL.Support.pas), [drag-lint]DRagLint.V154.SQL.Support.HasEventSetters (DRagLint.V154.SQL.Support.pas), [drag-lint]DRagLint.V154.SQL.Support.MayUseSql (DRagLint.V154.SQL.Support.pas), [drag-lint]DRagLint.V154.SqlText.TSqlTextScan.AddSite (DRagLint.V154.SqlText.pas), [drag-lint]DRagLint.V154.SqlText.TSqlTextScan.Create (DRagLint.V154.SqlText.pas),
  /// [drag-lint]DRagLint.V154.SqlText.TSqlTextScan.EvalConst (DRagLint.V154.SqlText.pas), [drag-lint]DRagLint.V154.SqlText.TSqlTextScan.RefAt (DRagLint.V154.SqlText.pas), [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns (DRagLint.V156.FACTA.Support.pas), [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnFacts.DeclOnlyNoReturn (DRagLint.V156.FACTA.Support.pas), [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnFacts.ImplHeaderNoReturn (DRagLint.V156.FACTA.Support.pas), [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.Create (DRagLint.V156.FACTA.Support.pas), [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.Emit (DRagLint.V156.FACTA.Support.pas), [drag-lint]DRagLint.V156.MEMA.Support.TMemaRun.Emit (DRagLint.V156.MEMA.Support.pas), [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.CheckFile (DRagLint.V156.MEMA.pas), [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Callee (DRagLint.V156.MEMB.Support.pas),
  /// [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.CalleeOnlyReads (DRagLint.V156.MEMB.Support.pas), [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Create (DRagLint.V156.MEMB.Support.pas), [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Emit (DRagLint.V156.MEMB.Support.pas), [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.CheckAssign (DRagLint.V156.OOA1.Support.pas), [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.IsContainerCount (DRagLint.V156.OOA1.Support.pas), [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.NameType (DRagLint.V156.OOA1.Support.pas), [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.Run (DRagLint.V156.OOA1.Support.pas), [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.SourceIsPlainValue (DRagLint.V156.OOA1.Support.pas), [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.TypedIsPlainValue (DRagLint.V156.OOA1.Support.pas), [drag-lint]DRagLint.V156.OOB2.Support.TOob2VariantRun.Emit (DRagLint.V156.OOB2.Support.pas),
  /// [drag-lint]DRagLint.V156.OOB2.Support.TOob2VariantRun.Run (DRagLint.V156.OOB2.Support.pas), [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.CheckFile (DRagLint.V163.SMELL.pas), [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas), [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.CheckFile (DRagLint.V164.Sonar.pas), [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckFile (DRagLint.V165.DivZeroFlow.pas), [drag-lint]DRagLint.V165.EnumRules.TEnumRulesScan.Emit (DRagLint.V165.EnumRules.pas), [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.CheckFile (DRagLint.V165.EnumRules.pas), [drag-lint]DRagLint.V165.RCA.TRcaRun.Report (DRagLint.V165.RCA.pas), [drag-lint]DRagLint.V165.RCA.TV165RCARules.CheckFile (DRagLint.V165.RCA.pas), [drag-lint]DRagLint.V165.RCB.TV165RCBRules.CheckFile (DRagLint.V165.RCB.pas), [drag-lint]DRagLint.V165.RCC.TRccRun.Report (DRagLint.V165.RCC.pas),
  /// [drag-lint]DRagLint.V165.RCC.TV165RCCRules.CheckFile (DRagLint.V165.RCC.pas), [drag-lint]DRagLint.V165.RCD.TRcdRun.Report (DRagLint.V165.RCD.pas), [drag-lint]DRagLint.V165.RCD.TV165RCDRules.CheckFile (DRagLint.V165.RCD.pas), [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile (DRagLint.V165.Sonar2.pas), [drag-lint]DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas), [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile (DRagLint.V166.RCE1.pas), [drag-lint]DRagLint.V166.RCE2.TRce2Checks.EarlyCalcReads (DRagLint.V166.RCE2.pas), [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.CheckFile (DRagLint.V166.RCE2.pas), [drag-lint]DRagLint.V166.VariantPunning.OnLeftSide (DRagLint.V166.VariantPunning.pas), [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckFile (DRagLint.V166.VariantPunning.pas), [drag-lint]DRagLint.V166.VariantPunning.TVrpWalk.Place (DRagLint.V166.VariantPunning.pas),
  /// [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.CheckFile (DRagLint.V167.RCF1.pas), [drag-lint]DRagLint.V167.RCF2.TSemiRun.Examine (DRagLint.V167.RCF2.pas), [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckFile (DRagLint.V167.RCF2.pas), [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile (DRagLint.V167.RCF3.pas), [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile (DRagLint.V167.RCG1.pas), [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile (DRagLint.V167.RCG2.pas), [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile (DRagLint.V167.RCG3.pas), [drag-lint]DRagLint.V167.RCG4.TDefaultPropRun.Run (DRagLint.V167.RCG4.pas), [drag-lint]DRagLint.V167.RCG4.TGuardRun.Run (DRagLint.V167.RCG4.pas), [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.CheckFile (DRagLint.V167.RCG4.pas), [drag-lint]DRagLint.V168.SCA.TV168SCARules.CheckFile (DRagLint.V168.SCA.pas), [drag-lint]DRagLint.V169.AliasRules.TAliasRun.Create (DRagLint.V169.AliasRules.pas),
  /// [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.CheckFile (DRagLint.V169.ConstStr.pas), [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.CheckFile (DRagLint.V169.RcH1.pas), [drag-lint]DRagLint.V169.RcH2.TRcH2Checks.ThreadGlobals (DRagLint.V169.RcH2.pas), [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.CheckFile (DRagLint.V169.RcH2.pas), [drag-lint]DRagLint.V171.RuleRes.TResScan.ParamReplaced (DRagLint.V171.RuleRes.pas), [drag-lint]DRagLint.V171.RuleRes.TResScan.TargetOf (DRagLint.V171.RuleRes.pas), [drag-lint]DRagLint.V171.RuleRes.TV171RuleResRules.CheckFile (DRagLint.V171.RuleRes.pas), [drag-lint]DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckFile (DRagLint.V200.RuleSec2.pas), [drag-lint]DRagLint.V200.SqlSource.TPasSqlTexts.Append (DRagLint.V200.SqlSource.pas), [drag-lint]DRagLint.V200.SqlSource.TPasSqlTexts.Read (DRagLint.V200.SqlSource.pas), [drag-lint]DRagLint.V210.Ast.V210Implementation (DRagLint.V210.Ast.pas), [drag-lint]DRagLint.V210.Ast.V210Run (DRagLint.V210.Ast.pas),
  /// [drag-lint]DRagLint.V210.BugShape.Support.TBugShapeUnit.HasDirective (DRagLint.V210.BugShape.Support.pas), [drag-lint]DRagLint.V210.BugShapes.TV210BugShapeRules.CheckFile (DRagLint.V210.BugShapes.pas), [drag-lint]DRagLint.V210.DataShapes.TV210DataShapeRules.CheckFile (DRagLint.V210.DataShapes.pas), [drag-lint]DRagLint.V210.DroppedFresh.TFreshScan.Create (DRagLint.V210.DroppedFresh.pas), [drag-lint]DRagLint.V210.LockRules.TV210LockRules.CheckFile (DRagLint.V210.LockRules.pas), [drag-lint]DRagLint.V210.Modern.TV210ModernRules.CheckFile (DRagLint.V210.Modern.pas), [drag-lint]DRagLint.V210.Modern.TV210ModernRules.HitsOf (DRagLint.V210.Modern.pas), [drag-lint]DRagLint.V210.NumRules.TV210NumRules.CheckFile (DRagLint.V210.NumRules.pas), [drag-lint]DRagLint.V210.RecordFacts.TTypeFactReader.OpenScope (DRagLint.V210.RecordFacts.pas), [drag-lint]DRagLint.V210.SecretFiles.TV210SecretFilesRules.CheckFile (DRagLint.V210.SecretFiles.pas),
  /// [drag-lint]DRagLint.V210.ThreadCode.TThreadCode.Create (DRagLint.V210.ThreadCode.pas), [drag-lint]DRagLint.V210.ThreadRules.TV210ThreadRules.CheckFile (DRagLint.V210.ThreadRules.pas), [drag-lint]DRagLint.V220.TypedFacts.TCollector.Run (DRagLint.V220.TypedFacts.pas), [drag-lint]DRagLint.V220.TypedFacts.TCollector.Site (DRagLint.V220.TypedFacts.pas), [drag-lint]DRagLint.V220.TypedRules2.FactOfFile (DRagLint.V220.TypedRules2.pas), [drag-lint]DRagLint.V220.TypedRules2.TCollector2.Add (DRagLint.V220.TypedRules2.pas), [drag-lint]DRagLint.V220.TypedRules2.TCollector2.Run (DRagLint.V220.TypedRules2.pas), [drag-lint]DRagLint.V220.TypedRules2.TV220TypedRules2.CheckFile (DRagLint.V220.TypedRules2.pas), [drag-lint]DRagLint.V270.CallPaths.TCallPaths.AddLightLocks (DRagLint.V270.CallPaths.pas), [drag-lint]DRagLint.V270.CallPaths.TCallPaths.Body (DRagLint.V270.CallPaths.pas), [drag-lint]DRagLint.V270.CallPaths.TCallPaths.HasUnknownName (DRagLint.V270.CallPaths.pas),
  /// [drag-lint]DRagLint.V270.CallPaths.TCallPaths.NodeAt.Look (DRagLint.V270.CallPaths.pas), [drag-lint]DRagLint.V270.CallPaths.TCallPaths.NodesOf (DRagLint.V270.CallPaths.pas), [drag-lint]DRagLint.V270.CallPaths.TCallPaths.NodesOf.Walk (DRagLint.V270.CallPaths.pas), [drag-lint]DRagLint.V270.CallPaths.TCallPaths.SourceOf (DRagLint.V270.CallPaths.pas), [drag-lint]DRagLint.V270.LockOrders.TLockOrderRun.AddAssigned (DRagLint.V270.LockOrders.pas), [drag-lint]DRagLint.V270.LockPlaces.TLockPlaces.PlaceOf (DRagLint.V270.LockPlaces.pas), [drag-lint]DRagLint.V290.LocalOutParam.CheckVarCouldBeOut (DRagLint.V290.LocalOutParam.pas), [drag-lint]DRagLint.V290.LocalRules.TV290LocalRules.CheckFile (DRagLint.V290.LocalRules.pas), [drag-lint]DRagLint.V290.LocalWarnOff.CheckWarnLeftOff (DRagLint.V290.LocalWarnOff.pas), [drag-lint]DRagLint.V290.NewaCalls.TKnownCalls.Create (DRagLint.V290.NewaCalls.pas), [drag-lint]DRagLint.V290.NewaCalls.TKnownCalls.DoubtInactive (DRagLint.V290.NewaCalls.pas),
  /// [drag-lint]DRagLint.V290.NewaCalls.TKnownCalls.ReadFile (DRagLint.V290.NewaCalls.pas), [drag-lint]DRagLint.V290.NewaCalls.TKnownCalls.ReadFile.Walk (DRagLint.V290.NewaCalls.pas), [drag-lint]DRagLint.V290.OtherShapes.TV290OtherShapes.CheckFile (DRagLint.V290.OtherShapes.pas), [drag-lint]DRagLint.V290.ProofRules.TV290ProofRules.CheckFile (DRagLint.V290.ProofRules.pas), [drag-lint]DRagLint.V290.SilentShapes.TV290SilentShapes.CheckFile (DRagLint.V290.SilentShapes.pas), [drag-lint]DRagLint.V290.TickCount.TTickScan.Create (DRagLint.V290.TickCount.pas), [drag-lint]DRagLint.V300.RecordResult.TRecordResultRun.IsUsable (DRagLint.V300.RecordResult.pas), [drag-lint]DRagLint.V300.StyleCode.TV300StyleCodeRules.StatementsOf (DRagLint.V300.StyleCode.pas), [drag-lint]DRagLint.V311.FileAndRegistry.ScanReadLocksFile (DRagLint.V311.FileAndRegistry.pas), [drag-lint]DRagLint.V311.ResultTests.WithFacts (DRagLint.V311.ResultTests.pas),
  /// [drag-lint]DRagLint.V312.StyleProof.WantedAt (DRagLint.V312.StyleProof.pas), [drag-lint]DRagLint.V312.SwapBranches.TBranchSwap.PosOf (DRagLint.V312.SwapBranches.pas), [drag-lint]V164.DI.Ast.TV164DiAstRules.CheckFile (V164.DI.Ast.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.Charts.Q.ControlFlow, [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.CLI.LintJobs, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.ScmFind, [drag-lint]DRagLint.CLI.TypeFacts, [drag-lint]DRagLint.CLI.Unwith, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Diagnostics.AstChecks, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks, [drag-lint]DRagLint.Diagnostics.CloneChecks, [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks, [drag-lint]DRagLint.Diagnostics.ControlFlowChecks, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks, [drag-lint]DRagLint.Diagnostics.DeclChecks, [drag-lint]DRagLint.Diagnostics.DeclParityChecks, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast, [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks, [drag-lint]DRagLint.Diagnostics.ExprChecks, [drag-lint]DRagLint.Diagnostics.FlowChecks, [drag-lint]DRagLint.Diagnostics.FreedUse, [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks,
  /// [drag-lint]DRagLint.Diagnostics.ModernizeChecks, [drag-lint]DRagLint.Diagnostics.NamingChecks, [drag-lint]DRagLint.Diagnostics.OwnershipChecks, [drag-lint]DRagLint.Diagnostics.ParityExtChecks, [drag-lint]DRagLint.Diagnostics.ParseCache, [drag-lint]DRagLint.Diagnostics.PpChecks, [drag-lint]DRagLint.Diagnostics.SizeChecks, [drag-lint]DRagLint.Doc.Batch, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Doc.SymbolFacts, [drag-lint]DRagLint.FieldRepo.DfmReadCalc, [drag-lint]DRagLint.FieldRepo.EnumCandReport, [drag-lint]DRagLint.Fix.Expr, [drag-lint]DRagLint.Fix.Stmt, [drag-lint]DRagLint.Fix.V151.Legacy, [drag-lint]DRagLint.Fix.V151.TYP, [drag-lint]DRagLint.Fix.V166.AFB, [drag-lint]DRagLint.Fix.V167.RCF1, [drag-lint]DRagLint.Fix.V167.RCF3, [drag-lint]DRagLint.Fix.V168.SCA, [drag-lint]DRagLint.Fix.V210.Modern, [drag-lint]DRagLint.Fix.V312.Style, [drag-lint]DRagLint.Lint.Autofix, [drag-lint]DRagLint.Lint.ClassMetrics, [drag-lint]DRagLint.Lint.EffectRules,
  /// [drag-lint]DRagLint.Lint.FixPlace, [drag-lint]DRagLint.Lint.FixProof, [drag-lint]DRagLint.Lint.FormatSettingsWrites, [drag-lint]DRagLint.Lint.Linter, [drag-lint]DRagLint.Lint.MissingUses, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Lint.QueryRules, [drag-lint]DRagLint.Lint.RefTypeRules, [drag-lint]DRagLint.Lint.ThreadGuard, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.LSP.SyntaxTree, [drag-lint]DRagLint.MenuTree, [drag-lint]DRagLint.Query.HappensBefore, [drag-lint]DRagLint.Query.HappensBefore.Handlers, [drag-lint]DRagLint.Query.HappensBefore.Intra, [drag-lint]DRagLint.Query.Metrics, [drag-lint]DRagLint.Query.ScmFind, [drag-lint]DRagLint.Query.SyntaxCount, [drag-lint]DRagLint.Refactor.ExtractMethod, [drag-lint]DRagLint.Refactor.LazyInit, [drag-lint]DRagLint.Refactor.NamingFix, [drag-lint]DRagLint.Refactor.Rename, [drag-lint]DRagLint.Refactor.RenameProof, [drag-lint]DRagLint.Refactor.Unwith, [drag-lint]DRagLint.Report.CodeLists,
  /// [drag-lint]DRagLint.V151.APP.Support, [drag-lint]DRagLint.V151.CMP, [drag-lint]DRagLint.V151.CMP.Support, [drag-lint]DRagLint.V151.DFMA.Support, [drag-lint]DRagLint.V151.DS.Support, [drag-lint]DRagLint.V151.EXC, [drag-lint]DRagLint.V151.EXC.Support, [drag-lint]DRagLint.V151.MEM, [drag-lint]DRagLint.V151.MEM.Support, [drag-lint]DRagLint.V151.OO.Support, [drag-lint]DRagLint.V151.RTLCOLL, [drag-lint]DRagLint.V151.THRB.Support, [drag-lint]DRagLint.V151.TXT.Support, [drag-lint]DRagLint.V151.TYP.Support, [drag-lint]DRagLint.V152.ATLA.Support, [drag-lint]DRagLint.V152.ATLB.Support, [drag-lint]DRagLint.V154.EXPR.Decided, [drag-lint]DRagLint.V154.EXPR.Support, [drag-lint]DRagLint.V154.FLOW.Support, [drag-lint]DRagLint.V154.SCHEMA.Support, [drag-lint]DRagLint.V154.SQL.Support, [drag-lint]DRagLint.V154.SqlText, [drag-lint]DRagLint.V156.FACTA.Support, [drag-lint]DRagLint.V156.MEMA, [drag-lint]DRagLint.V156.MEMA.Support, [drag-lint]DRagLint.V156.MEMB.Support,
  /// [drag-lint]DRagLint.V156.OOA1.Support, [drag-lint]DRagLint.V156.OOB2.Support, [drag-lint]DRagLint.V163.SMELL, [drag-lint]DRagLint.V164.EnumCand, [drag-lint]DRagLint.V164.Sonar, [drag-lint]DRagLint.V165.DivZeroFlow, [drag-lint]DRagLint.V165.EnumRules, [drag-lint]DRagLint.V165.RCA, [drag-lint]DRagLint.V165.RCB, [drag-lint]DRagLint.V165.RCC, [drag-lint]DRagLint.V165.RCD, [drag-lint]DRagLint.V165.Sonar2, [drag-lint]DRagLint.V166.R4, [drag-lint]DRagLint.V166.RCE1, [drag-lint]DRagLint.V166.RCE2, [drag-lint]DRagLint.V166.VariantPunning, [drag-lint]DRagLint.V167.RCF1, [drag-lint]DRagLint.V167.RCF2, [drag-lint]DRagLint.V167.RCF3, [drag-lint]DRagLint.V167.RCG1, [drag-lint]DRagLint.V167.RCG2, [drag-lint]DRagLint.V167.RCG3, [drag-lint]DRagLint.V167.RCG4, [drag-lint]DRagLint.V168.SCA, [drag-lint]DRagLint.V169.AliasRules, [drag-lint]DRagLint.V169.ConstStr, [drag-lint]DRagLint.V169.RcH1, [drag-lint]DRagLint.V169.RcH2, [drag-lint]DRagLint.V171.RuleRes, [drag-lint]DRagLint.V200.RuleSec2,
  /// [drag-lint]DRagLint.V200.SqlSource, [drag-lint]DRagLint.V210.Ast, [drag-lint]DRagLint.V210.BugShape.Support, [drag-lint]DRagLint.V210.BugShapes, [drag-lint]DRagLint.V210.DataShapes, [drag-lint]DRagLint.V210.DroppedFresh, [drag-lint]DRagLint.V210.LockRules, [drag-lint]DRagLint.V210.Modern, [drag-lint]DRagLint.V210.NumRules, [drag-lint]DRagLint.V210.RecordFacts, [drag-lint]DRagLint.V210.SecretFiles, [drag-lint]DRagLint.V210.ThreadCode, [drag-lint]DRagLint.V210.ThreadRules, [drag-lint]DRagLint.V220.TypedFacts, [drag-lint]DRagLint.V220.TypedRules2, [drag-lint]DRagLint.V270.CallPaths, [drag-lint]DRagLint.V270.LockOrders, [drag-lint]DRagLint.V270.LockPlaces, [drag-lint]DRagLint.V290.LocalOutParam, [drag-lint]DRagLint.V290.LocalRules, [drag-lint]DRagLint.V290.LocalWarnOff, [drag-lint]DRagLint.V290.NewaCalls, [drag-lint]DRagLint.V290.OtherShapes, [drag-lint]DRagLint.V290.ProofRules, [drag-lint]DRagLint.V290.SilentShapes, [drag-lint]DRagLint.V290.TickCount,
  /// [drag-lint]DRagLint.V300.RecordResult, [drag-lint]DRagLint.V300.StyleCode, [drag-lint]DRagLint.V311.FileAndRegistry, [drag-lint]DRagLint.V311.ResultTests, [drag-lint]DRagLint.V312.StyleProof, [drag-lint]DRagLint.V312.SwapBranches, [drag-lint]V164.DI.Ast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TAstParseCache = class
  strict private
    class var FPreprocess: Boolean;
    class var FProfile   : TDefineProfile;
    class var FProfileSet: Boolean;
    class var FResolver  : TFunc<string, TDefineProfile>;
    class var FIncCtx    : TDictionary<string, TBytes>; { lane INC2: lowercase full .inc path -> includer-context bytes }
    /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TDefineProfile -- Observed: FProfile; FileProfile.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.HostIncludeSites (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.UnresolvedIfs (DRagLint.Diagnostics.ParseCache.pas)</para>
    /// <para>Calls: FResolver</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearAbove"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ProfileFor(const AFile: string): TDefineProfile;
  public
    /// <summary>Lane INC2: makes ApplyPreprocess return ABytes -- the bytes the
    /// preprocessor produced for this include file UNDER ITS INCLUDER'S live defines
    /// (a TPPIncludeSite.Resolved) -- instead of preprocessing the file standalone,
    /// exactly as the indexer parses an .inc in a project run.</summary>
    /// <param name="AIncFile">The include file.</param>
    /// <param name="ABytes">Its includer-context bytes (same length as the file).</param>
    /// <remarks>
    /// Survives Clear (it is not a parse); ClearIncludeContexts drops it. Used
    /// only while preprocessing is enabled. A context whose transcoded length differs
    /// from the file's is ignored (offset identity would break).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.InstallLintIncludeContexts (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.SysUtils.LowerCase/1</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetIncludeContext(const AIncFile: string; const ABytes: TBytes);
    /// <summary>Lane INC2: drops every include context SetIncludeContext registered.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.InstallLintIncludeContexts (DRagLint.CLI.LintRun.pas), DRagLint.CLI.RunAndCleanUp (DRagLint.CLI.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Clear</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure ClearIncludeContexts;
    /// <summary>Lane INC2: the active, resolved include sites of one host unit,
    /// preprocessed with the profile ApplyPreprocess would use for it, the host's
    /// folder, and ASearchPaths -- the 'defines-only' run the indexer makes.</summary>
    /// <param name="AHostFile">A .pas / .dpr / .dpk file.</param>
    /// <param name="ASearchPaths">The build's absolute search path (may be empty).</param>
    /// <returns>The sites in source order, nested ones included; empty when
    /// preprocessing is off, the file is unreadable or the preprocess raised.</returns>
    /// <remarks>
    /// Never raises (fail-open: no context, the include is linted standalone).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.InstallLintIncludeContexts (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor, DRagLint.Preprocess.Preprocess/3, DRagLint.Preprocess.Types.NormalizeLoneCR, DRagLint.Preprocess.Types.TPPOptionsDefault</para>
    /// <para>Returns: nil</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor"/>
    /// <seealso cref="DRagLint.Preprocess.Preprocess"/>
    /// <seealso cref="DRagLint.Preprocess.Types.NormalizeLoneCR"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function HostIncludeSites(const AHostFile: string; const ASearchPaths: TArray<string>): TArray<TPPIncludeSite>;
    /// <summary>Lane INC3: the IF / ELSEIF directives of AFile, evaluated in
    /// active code under the profile ApplyPreprocess would use, whose
    /// expression names something the symbol table could not resolve.</summary>
    /// <param name="AFile">A .pas / .dpr / .dpk / .inc file.</param>
    /// <returns>The directives in source order; empty when preprocessing is
    /// off, the file is unreadable or the preprocess raised.</returns>
    /// <remarks>
    /// Never raises. Re-reads and re-preprocesses the file (only the
    /// pp-unresolved-if rule asks).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.PpChecks.TPpChecker.Check (DRagLint.Diagnostics.PpChecks.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor, DRagLint.Preprocess.PreprocessReport, DRagLint.Preprocess.Types.NormalizeLoneCR, DRagLint.Preprocess.Types.TPPOptionsDefault</para>
    /// <para>Returns: nil; Report.Unresolved</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor"/>
    /// <seealso cref="DRagLint.Preprocess.PreprocessReport"/>
    /// <seealso cref="DRagLint.Preprocess.Types.NormalizeLoneCR"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function UnresolvedIfs(const AFile: string): TArray<TPPUnresolvedIf>;
    /// <summary>Installs the per-file profile source ApplyPreprocess consults BEFORE the
    /// process-wide profile from SetPreprocess. nil restores the single profile.</summary>
    /// <param name="AResolver">Returns the profile for a path; an empty Defines array or an
    /// exception means "use the process-wide profile" (fail-open: the fault is swallowed and the
    /// file keeps the pre-C10 treatment).</param>
    /// <remarks>
    /// Does not clear memoised entries (same contract as SetPreprocess). The CLI
    /// installs it once per verb, before the first Get; the LSP installs it at start-up and the
    /// resolver's own cache handles .dproj/.delphilsp.json changes per lookup.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.InstallFileProfileResolver (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearAbove"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetProfileResolver(const AResolver: TFunc<string, TDefineProfile>);
    /// <summary>Enables the same preprocessing the INDEX side already does, so the
    /// lint walk stops reporting findings inside branches the compiler never sees.</summary>
    /// <param name="AEnabled">False restores raw-byte parsing (what --no-preprocess asks for).</param>
    /// <param name="AProfile">The define profile; resolve it the way the indexer does.</param>
    /// <remarks>
    /// Mirrors TIndexer.SetPreprocess. Call BEFORE the first Get for a file --
    /// entries are memoized, so flipping this mid-run leaves earlier files parsed
    /// the old way. The CLI sets it once per verb, before any walking starts.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ConfigureLspLint (DRagLint.CLI.pas), DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoUnwith (DRagLint.CLI.LintRun.pas), DRagLint.CLI.ScmFind.SetUpDefines (DRagLint.CLI.ScmFind.pas) (+1 more)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearAbove"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetPreprocess(AEnabled: Boolean; const AProfile: TDefineProfile);
    /// <summary>Applies the configured preprocessing to AUtf8, or returns it unchanged.</summary>
    /// <param name="AUtf8"><!-- drag-lint:auto type -->const TBytes</param>
    /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TBytes -- Observed: NormalizeLoneCR(AUtf8);
    /// Preprocess(Normalised, PpOpts, Sites).</returns>
    /// <remarks>
    /// ONE transform and ONE fail-open path, shared by this cache and by
    /// TLinter -- which deliberately builds its own parser and would otherwise
    /// need a second copy of the same logic. Two copies is how the two lint
    /// entry points would drift into disagreeing about which branches are live,
    /// which is the defect this whole change exists to close.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers.LineIsPreprocessorInactive (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoLintTree (DRagLint.CLI.OtherVerbs.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (DRagLint.Diagnostics.ParseCache.pas), DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.Parse (DRagLint.FieldRepo.DfmReadCalc.pas), DRagLint.LSP.Server.TLSPServer.IdentTreeFor (DRagLint.LSP.Server.pas) (+4 more)</para>
    /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor, DRagLint.Index.IncludeUses.MarkBodyExprIncludes, DRagLint.Index.IncludeUses.MarkUsesListIncludes, DRagLint.Preprocess.Preprocess/3, DRagLint.Preprocess.Types.NormalizeLoneCR, DRagLint.Preprocess.Types.TPPOptionsDefault, System.Generics.Collections.TDictionary.TryGetValue, System.StrUtils.MatchText, System.SysUtils.ExtractFileExt, System.SysUtils.LowerCase/1</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor"/>
    /// <seealso cref="DRagLint.Index.IncludeUses.MarkBodyExprIncludes"/>
    /// <seealso cref="DRagLint.Index.IncludeUses.MarkUsesListIncludes"/>
    /// <seealso cref="DRagLint.Preprocess.Preprocess"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ApplyPreprocess(const AUtf8: TBytes; const AFile: string): TBytes;
    /// <summary>Returns the parse-once result for AFile: its raw bytes and tree-sitter tree,
    /// parsing and memoizing on the first call and returning the cached entry thereafter.</summary>
    /// <param name="AFile">Path to the source file; resolved to a normalized full path used as the cache key.</param>
    /// <returns>A TParsedFile whose Tree is nil when AFile is missing or unreadable. The cache owns Tree;
    /// callers must NOT free it (call Clear to release all trees).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <exception cref="ETreeSitterException"><!-- drag-lint:auto exc -->via TreeSitter.TTSParser.SetLanguage: Failed to set parser language to 0x%p</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.ControlFlow.Emit (DRagLint.Charts.Q.ControlFlow.pas), DRagLint.CLI.TypeFacts.AddRuleSites (DRagLint.CLI.TypeFacts.pas), DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractMainBlock (DRagLint.Core.Indexer.pas), DRagLint.Diagnostics.AstChecks.RoutineAtWritesOnlyMemo/3 (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits (DRagLint.Diagnostics.AstChecks.pas) (+221 more)</para>
    /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Core.Encoding.TryReadSourceBytes, DRagLint.Core.Encoding.TSourceFile.Report, DRagLint.Diagnostics.ParseCache.LineStartsIfNonAscii, DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess, DRagLint.Diagnostics.ParseCache.tree_sitter_delphi13, Integer, Move, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, TreeSitter.TTSParser.Create, TreeSitter.TTSParser.Parse, TreeSitter.TTSParser.SetLanguage</para>
    /// <para>Catches: ETreeTooDeep (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Core.Encoding.TryReadSourceBytes"/>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.Report"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.LineStartsIfNonAscii"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Get(const AFile: string): TParsedFile;
    /// <summary>Get for the file of a called routine: Clear keeps its tree while the byte budget of
    /// KeepCallees allows, so the next caller of the same unit does not parse it again.</summary>
    /// <param name="AFile">The source file.</param>
    /// <returns>As Get.</returns>
    class function GetCallee(const AFile: string): TParsedFile;
    /// <summary>Sets how much source of callee files Clear may keep in the calling thread; drops what is kept.</summary>
    /// <param name="AMostBytes">Bytes of source; 0 (the start value) keeps nothing.</param>
    /// <remarks>Only for a phase that does not change sources: a kept tree is not compared with its file.</remarks>
    class procedure KeepCallees(AMostBytes: Int64);
    /// <returns>How many files the calling thread has parsed.</returns>
    class function Parses: Int64;
    /// <summary>The 1-based CHARACTER (UTF-16) column of a tree-sitter point in AFile -- the column a
    /// lint finding reports and every fixer, the LSP and the IDE count in.</summary>
    /// <param name="AFile">The file the point's tree was parsed from (Get's key).</param>
    /// <param name="APoint">A node's StartPoint or EndPoint: 0-based row, 0-based UTF-8 BYTE column.</param>
    /// <returns>APoint.column + 1 on a pure-ASCII file (or one Get cannot read); fewer on a line whose
    /// prefix holds a multi-byte character.</returns>
    /// <remarks>
    /// 1.52 BK-COLS2: tree-sitter reports byte columns, so every AST rule that copied
    /// StartPoint.column into a finding moved its column right by one per extra byte of every non-ASCII
    /// character earlier on the line. Counts on RawSrc (the bytes on disk, transcoded), so a directive the
    /// preprocessor blanked still counts its real characters. Not thread-safe (the cache is not).
    /// Pinned by tests\autotest\run_v152_BK-COLS2.ps1.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.HandleProc (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.NodeKey (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.SharedRowCut (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.TailIsFree (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.CheckList (DRagLint.Diagnostics.AstChecks.pas) (+147 more)</para>
    /// <para>Calls: Cardinal, DRagLint.Core.Encoding.Utf8ByteColToCharCol, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Integer</para>
    /// <para>Returns: Integer(APoint.column) + 1; Utf8ByteColToCharCol(PF.RawSrc, Cardinal(PF.LineStarts[Row]) + APoint.column, APoint.column) + 1</para>
    /// <seealso cref="DRagLint.Core.Encoding.Utf8ByteColToCharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CharCol(const AFile: string; const APoint: TTSPoint): Integer;
    /// <summary>The inverse of CharCol: the 1-based UTF-8 BYTE column of the 1-based CHARACTER column ACharCol on
    /// 1-based line ALine of AFile -- for code that walks the tree from a finding's position.</summary>
    /// <param name="AFile">The file (Get's key).</param>
    /// <param name="ALine">1-based line.</param>
    /// <param name="ACharCol">1-based character column (a finding's StartCol).</param>
    /// <returns>ACharCol on a pure-ASCII file or line prefix; larger past a multi-byte character.</returns>
    /// <remarks>
    /// 1.52 BK-COLS2. Not thread-safe (the cache is not).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.ParityExtChecks.FixEmptyThen (DRagLint.Diagnostics.ParityExtChecks.pas), DRagLint.Diagnostics.ParityExtChecks.FixIdenticalBlockBranches (DRagLint.Diagnostics.ParityExtChecks.pas), DRagLint.Fix.V151.Legacy.WithLineOf (DRagLint.Fix.V151.Legacy.pas), DRagLint.Fix.V167.RCF1.ReceiverIsVariable (DRagLint.Fix.V167.RCF1.pas), DRagLint.Lint.FixProof.NodeOfFinding (DRagLint.Lint.FixProof.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.Utf8CharColToByteCol, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get</para>
    /// <para>Returns: ACharCol; Utf8CharColToByteCol(PF.RawSrc, PF.LineStarts[ALine - 1], ACharCol)</para>
    /// <seealso cref="DRagLint.Core.Encoding.Utf8CharColToByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ByteCol(const AFile: string; ALine, ACharCol: Integer): Integer;
    /// <summary>What the parse did NOT see in the lines ALine1..ALine2 of AFile: the code between conditional directives that this
    /// build leaves out.</summary>
    /// <param name="AFile">The file (Get's key).</param>
    /// <param name="ALine1">First 1-based line.</param>
    /// <param name="ALine2">Last 1-based line.</param>
    /// <returns>The text of the inactive branches without the directives, trimmed; empty when there is none. The line ends of the range stay,
    /// so a // comment ends where it ends in the file.</returns>
    /// <remarks>2.7 CLAIMS27-B: a fix that deletes "unused" code asks this first, because another build may use it. Not
    /// thread-safe (the cache is not).</remarks>
    class function InactiveText(const AFile: string; ALine1, ALine2: Integer): string;
    /// <summary>Frees every cached tree and empties the cache. Call between files in a batch to bound
    /// memory, and once at the end of a single-file lint.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintJobs.TLintWorker.DoPhases (DRagLint.CLI.LintJobs.pas), DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.RunAndCleanUp (DRagLint.CLI.pas) (+18 more)</para>
    /// <para>Pure</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator, System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Clear;
    /// <summary>2.11: Clear when the kept files hold more than AMostMB of source, else nothing. For a rule that walks a whole index: it calls
    /// this where it holds no tree and no node. The trees of all files of a large library take 2 GB.</summary>
    /// <param name="AMostMB">Megabytes of source. The usual 128 keep the RTL (116 MB): with 64 its files were read again and again.</param>
    class procedure ClearAbove(AMostMB: Integer = 128);
    /// <summary>1.71 PARWALK: Clear, then frees the calling thread's map. A worker thread calls it as it ends.</summary>
    /// <remarks>The map is per thread (the indexer's extraction workers each parse their own file); the
    /// other settings of this class are process-wide and read only while workers run.</remarks>
    class procedure ReleaseThread;
  end;

/// <summary>How many conditional directives ($IF, $IFDEF, $IFNDEF, $IFOPT) opened in a stretch of source are still open at its end.</summary>
/// <param name="ARaw">The bytes as they are on disk (TParsedFile.RawSrc); Src holds no directives.</param>
/// <param name="AFrom">Byte offset where the stretch starts, counted from 0.</param>
/// <param name="ATo">Byte offset behind its last byte.</param>
/// <returns>Openings minus endings; 0 or less when the end of the stretch stands under no directive opened in it.</returns>
function OpenDirectives(const ARaw: TBytes; AFrom, ATo: Integer): Integer;

implementation

uses
  System.IOUtils, System.StrUtils, System.RegularExpressions, DRagLint.Core.NameRegEx, DRagLint.Core.Encoding,
  DRagLint.Index.IncludeUses; { 150 EX3: MarkUsesListIncludes in ApplyPreprocess }

threadvar
  { 1.71 PARWALK: the cache of the calling thread (was a class var). An object reference: a threadvar of a
    managed type is not finalized, this one is freed by ReleaseThread / the unit's finalization. }
  GMap: TDictionary<string, TParsedFile>;
  GSourceBytes: Int64; { 2.11: of the files in GMap, see ClearAbove }
  GParses     : Int64;
  { 2.17: callee files (see GetCallee). Marked keys move from GMap to GKept in Clear -- never inside a check, which
    holds nodes of the trees in GMap. GKeptOrder: the least recently used first. Freed like GMap, by ReleaseThread. }
  GCallees  : TDictionary<string, Boolean>;
  GKept     : TDictionary<string, TParsedFile>;
  GKeptOrder: TList<string>;
  GKeptBytes: Int64;
  GKeepMost : Int64;

procedure DropKept(ADownTo: Int64);
begin
  if GKept = nil then Exit;
  while (GKeptOrder.Count > 0) and (GKeptBytes > ADownTo) do
  begin
    var Old: TParsedFile:= GKept[GKeptOrder[0]];
    Dec(GKeptBytes, Length(Old.RawSrc));
    Old.Tree.Free;
    GKept.Remove(GKeptOrder[0]);
    GKeptOrder.Delete(0);
  end;
end;

{ DECLARED HERE, NOT IN THE INTERFACE, and that is the point rather than a
  tidiness preference. DRagLint.Parser.Delphi13 already exports this same
  external import from ITS interface, so exporting it here too meant any unit
  that used both got whichever came last in its uses clause -- the exact
  uses-order hazard duplicate-global-decl exists to report, in our own tree.
  Surfaced 2026-08-31 when that rule was widened past ('const','var').
  DRagLint.Diagnostics.AstChecks already declares it in its implementation for
  the same reason; this now matches. Only TAstParseCache.Get uses it. }
function tree_sitter_delphi13: PTSLanguage; cdecl; external 'tree-sitter-delphi13' delayed;

{ 1.52 BK-COLS2: nil for pure-ASCII bytes (no column needs mapping), else the byte offset of each line start. }
function LineStartsIfNonAscii(const ABytes: TBytes): TArray<Integer>;
const
  LF = 10;
  HIGH_BIT = $80;
begin
  Result:= nil;
  var HasHigh: Boolean:= False;
  for var B: Byte in ABytes do
    if B >= HIGH_BIT then
    begin
      HasHigh:= True;
      Break;
    end;
  if not HasHigh then Exit;
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    L.Add(0);
    for var I: Integer:= 0 to High(ABytes) do
      if ABytes[I] = LF then L.Add(I + 1);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function OpenDirectives(const ARaw: TBytes; AFrom, ATo: Integer): Integer;
const
  DIRECTIVE_RE = '\{\$(IF|IFDEF|IFNDEF|IFOPT|ENDIF|IFEND)\b';
begin
  Result:= 0;
  for var M: TMatch in TRegEx.Matches(TSourcePage.ByteText(ARaw, AFrom, ATo - AFrom), DIRECTIVE_RE, [roIgnoreCase]) do
    if MatchText(M.Groups[1].Value, ['ENDIF', 'IFEND']) then Dec(Result)
    else Inc(Result);
end;

class function TAstParseCache.CharCol(const AFile: string; const APoint: TTSPoint): Integer;
begin
  Result:= Integer(APoint.column) + 1;
  var PF: TParsedFile:= Get(AFile);
  var Row: Integer:= Integer(APoint.row);
  if (PF.LineStarts = nil) or (Row >= Length(PF.LineStarts)) then Exit;
  Result:= Utf8ByteColToCharCol(PF.RawSrc, Cardinal(PF.LineStarts[Row]) + APoint.column, APoint.column) + 1;
end;

class function TAstParseCache.ByteCol(const AFile: string; ALine, ACharCol: Integer): Integer;
begin
  Result:= ACharCol;
  var PF: TParsedFile:= Get(AFile);
  if (PF.LineStarts = nil) or (ALine < 1) or (ALine > Length(PF.LineStarts)) then Exit;
  Result:= Utf8CharColToByteCol(PF.RawSrc, PF.LineStarts[ALine - 1], ACharCol);
end;

class function TAstParseCache.InactiveText(const AFile: string; ALine1, ALine2: Integer): string;
const
  LF_BYTE = 10;
  BLANK   = 32;
var
  PF     : TParsedFile;
  Hidden : TBytes     ;
  Used   : Integer    ;
  Line, I: Integer    ;
begin
  Result:= '';
  PF:= Get(AFile);
  if Length(PF.RawSrc) <> Length(PF.Src) then Exit;
  SetLength(Hidden, Length(PF.RawSrc));
  Used:= 0;
  Line:= 1;
  for I:= 0 to High(PF.RawSrc) do
  begin
    if Line >= ALine1 then
    begin
      Hidden[Used]:= if (PF.RawSrc[I] <> PF.Src[I]) or (PF.RawSrc[I] = LF_BYTE) then PF.RawSrc[I] else Byte(BLANK); { a line end stays: it ends a // comment }
      Inc(Used);
    end;
    if PF.RawSrc[I] = LF_BYTE then Inc(Line);
    if Line > ALine2 then Break;
  end;
  { the directives are hidden from the parse too: they are no code }
  Result:= Trim(TRegEx.Replace(TEncoding.UTF8.GetString(Hidden, 0, Used), '\{\$[^}]*\}|\(\*\$.*?\*\)', ' ', [roSingleLine]));
end;

class function TAstParseCache.Get(const AFile: string): TParsedFile;
var
  Key   : string;
  Parser: TTSParser;
  PF    : TParsedFile;
begin
  Key:= LowerCase(TPath.GetFullPath(AFile));
  if GMap = nil then GMap:= TDictionary<string, TParsedFile>.Create;
  if GMap.TryGetValue(Key, Result) then Exit;
  if (GKept <> nil) and GKept.TryGetValue(Key, Result) then
  begin
    { back to GMap, which owns it until the next Clear }
    GKept.Remove(Key);
    GKeptOrder.Remove(Key);
    Dec(GKeptBytes, Length(Result.RawSrc));
    GMap.Add(Key, Result);
    Inc(GSourceBytes, Length(Result.RawSrc));
    Exit;
  end;

  PF.Src := nil;
  PF.Tree:= nil;
  if TFile.Exists(AFile) then
  begin
    // v0.86 (Task 3): transcode ANSI/UTF-16 sources to valid UTF-8 up front.
    // PF.Src is fed to tree-sitter below AND sliced by every AST rule
    // downstream (all assume UTF-8), so transcoding here fixes them all.
    var LBytes: TBytes;
    if not TryReadSourceBytes(AFile, LBytes) then { 2.6 LOCKENABLE26: a lint run sees an unreadable file as it sees a missing one (nil Tree) }
    begin
      GMap.Add(Key, PF);
      Exit(PF);
    end;
    PF.RawSrc:= EnsureUtf8Bytes(LBytes, AFile);
    PF.Src   := PF.RawSrc;
    PF.LineStarts:= LineStartsIfNonAscii(PF.RawSrc);
    { THE LINT WALK NOW PREPROCESSES, and before this it never did -- not "with
      the wrong defines", but not at all: Preprocess had three production
      callers and every one was on the index side. So `lint` parsed raw bytes
      and reported code the compiler never compiles. Measured: 592 findings,
      3.7% of ORM3 SERVER's entire lint-all, from ONE file whose 7,074-line body
      sits inside a never-defined IFDEF.

      It also fixes the OPPOSITE and more dangerous direction. The grammar
      handles IFDEF/ELSE itself and unconditionally keeps the FIRST
      branch, so a TAKEN ELSE branch was never linted at all -- silently, with no
      count anywhere going up to say so.

      FAIL-OPEN, matching the indexer (Indexer.pas:948): if preprocessing
      throws, parse the RAW bytes. Findings are kept. The safe direction here is
      noise, never silent suppression.

      Offsets are preserved by construction -- the preprocessor blanks to spaces
      rather than deleting -- so every finding's line/col stays valid and no
      caller needs remapping. }
    PF.Src:= ApplyPreprocess(PF.RawSrc, AFile);
    Parser:= TTSParser.Create;
    try
    try
      Inc(GParses);
      Parser.Language:= tree_sitter_delphi13;
      PF.Tree:= Parser.Parse(
        function (AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
        var Remaining: Integer;
        begin
          Remaining:= Length(PF.Src) - Integer(AByteIndex);
          if Remaining <= 0 then begin ABytesRead:= 0;
          SetLength(Result, 0);
          Exit; end;
          SetLength(Result, Remaining);
          Move(PF.Src[AByteIndex], Result[0], Remaining);
          ABytesRead:= Remaining;
        end, TTSInputEncoding.TSInputEncodingUTF8);
    except
      on E: ETreeTooDeep do TSourceFile.Report(AFile, E.Message); { 2.10: named once, then as an unreadable file: no tree }  // the file has no tree whether or not a hook took the report
    end;
    finally
      Parser.Free; { the tree outlives the parser }
    end;
  end;
  GMap.Add(Key, PF);
  Inc(GSourceBytes, Length(PF.RawSrc));
  Result:= PF;
end;

class function TAstParseCache.ApplyPreprocess(const AUtf8: TBytes; const AFile: string): TBytes;
begin
  { LINE-ENDING NORMALISATION FIRST, and BEFORE the early exit below, because it
    must happen whether or not preprocessing is enabled.

    tree-sitter advances its row counter on LF only, so a CR that is not part of
    a CRLF does not start a new line for it -- while Delphi, the RAD Studio IDE,
    VS Code and .NET all treat it as a terminator. Every line reported after such
    a byte is then one lower than the editor shows, which is what makes
    `allow --fix-line N` write its review marker to the WRONG line: the user
    reads N off the report and the marker lands one line off. Gutter icons and
    the Problems panel point at the wrong line for the same reason, and
    review-marker-stale then hashes the wrong line, so markers in such a file can
    never verify.

    THIS IS THE CHOKE POINT FOR BOTH LINT ENTRY POINTS. TLinter builds its own
    TTSParser and does not share this cache, but both call HERE, which is exactly
    why the transform belongs in this function and not in either caller.

    NO EXTRACTOR BUMP. src\diagnostics is outside the hash surface
    (DLT.T4fs1.ExtractorVersionGuard: src\parser, src\preprocess, src\index), so this
    half ships without a reindex. The indexer's own copy lives in
    DRagLint.Parser.Delphi13.Parse and DOES bill the bump.

    Length-preserving, so every finding's line/col offset stays valid -- the same
    property the preprocessor's blank-to-spaces rule relies on. }
  Result:= NormalizeLoneCR(AUtf8);
  if not (FPreprocess and FProfileSet) then Exit;
  { Lane INC2: an include registered with its includer's context is linted from
    THOSE bytes -- the ones the indexer parsed -- not preprocessed standalone. }
  var Ctx: TBytes;
  if (FIncCtx <> nil) and (AFile <> '') and FIncCtx.TryGetValue(LowerCase(TPath.GetFullPath(AFile)), Ctx) then
  begin
    Ctx:= NormalizeLoneCR(EnsureUtf8Bytes(Ctx, AFile));
    if Length(Ctx) = Length(Result) then Exit(Ctx);
  end;
  try
    var PpOpts: TPPOptions:= TPPOptionsDefault;
    PpOpts.Profile    := ProfileFor(AFile);
    PpOpts.IncludeMode:= 'defines-only';
    PpOpts.BaseDir    := TPath.GetDirectoryName(AFile);
    { Preprocess the NORMALISED bytes (Result), never the raw AUtf8 -- passing
      AUtf8 here silently discards the line-ending normalisation above whenever
      preprocessing is enabled, which is the default. Both are the same length,
      so this is not a behaviour change for any file without a lone CR. }
    var Sites: TArray<TPPIncludeSite>;
    var Normalised:= Result;
    Result:= Preprocess(Normalised, PpOpts, Sites);
    { 150 EX3 (EX2 150 row): the indexer's uses-list include patch, applied to the lint / LSP
      parse too. A uses list that is an include directive, with the entries and the `;` in the .inc leaves the host a
      uses clause with no entries once the directive is blanked; the clause then swallows the
      next section and every rule saw a parser-error the indexer never had. Same call, same
      guard as TIndexer.IndexFileBody: Delphi hosts only, same-length patch (offsets kept). }
    if (Length(Sites) > 0) and MatchText(ExtractFileExt(AFile), ['.pas', '.dpr', '.dpk']) then
    begin
      MarkUsesListIncludes(Sites, Normalised, Result);
      MarkBodyExprIncludes(Sites, Normalised, Result); { 1.63 X2: same patch as the indexer }
    end;
  except
    { FAIL-OPEN, matching the indexer (Indexer.pas:948). If preprocessing throws,
      lint the RAW bytes: findings are KEPT. The safe direction here is noise,
      never silent suppression -- a swallowed exception that dropped a file's
      findings would be invisible, and no count anywhere would move. }
    { NORMALISED, not raw: the fallback drops the PREPROCESSING, which is what
      threw, and must not also drop the line-ending normalisation, which cannot
      throw and is what keeps reported lines pointing where the editor does. }
    on E: Exception do Result:= NormalizeLoneCR(AUtf8);
  end;
end;

class function TAstParseCache.ProfileFor(const AFile: string): TDefineProfile;
begin
  Result:= FProfile;
  { LSP C10: the file's own project profile, when a resolver is installed and has one.
    An empty answer or a fault keeps the process-wide profile (the pre-C10 treatment). }
  if Assigned(FResolver) and (AFile <> '') then
    try
      var FileProfile: TDefineProfile:= FResolver(AFile);
      if Length(FileProfile.Defines) > 0 then Result:= FileProfile;
    except
      on E: Exception do Result:= FProfile;
    end;
end;

class procedure TAstParseCache.SetIncludeContext(const AIncFile: string; const ABytes: TBytes);
begin
  DropKept(0);
  if FIncCtx = nil then FIncCtx:= TDictionary<string, TBytes>.Create;
  FIncCtx.AddOrSetValue(LowerCase(TPath.GetFullPath(AIncFile)), ABytes);
end;

class procedure TAstParseCache.ClearIncludeContexts;
begin
  if FIncCtx <> nil then FIncCtx.Clear;
end;

class function TAstParseCache.HostIncludeSites(const AHostFile: string; const ASearchPaths: TArray<string>): TArray<TPPIncludeSite>;
begin
  Result:= nil;
  if not (FPreprocess and FProfileSet) then Exit;
  try
    var PpOpts: TPPOptions:= TPPOptionsDefault;
    PpOpts.Profile    := ProfileFor(AHostFile);
    PpOpts.IncludeMode:= 'defines-only';
    PpOpts.BaseDir    := TPath.GetDirectoryName(AHostFile);
    PpOpts.SearchPaths:= ASearchPaths;
    Preprocess(NormalizeLoneCR(EnsureUtf8Bytes(TSourceFile.ReadAllBytes(AHostFile), AHostFile)), PpOpts, Result);
  except
    on E: Exception do Result:= nil;
  end;
end;

class function TAstParseCache.UnresolvedIfs(const AFile: string): TArray<TPPUnresolvedIf>;
var
  Report: TPPReport;
begin
  Result:= nil;
  if not (FPreprocess and FProfileSet) then Exit;
  try
    var PpOpts: TPPOptions:= TPPOptionsDefault;
    PpOpts.Profile    := ProfileFor(AFile);
    PpOpts.IncludeMode:= 'defines-only';
    PpOpts.BaseDir    := TPath.GetDirectoryName(AFile);
    PreprocessReport(NormalizeLoneCR(EnsureUtf8Bytes(TSourceFile.ReadAllBytes(AFile), AFile)), PpOpts, Report);
    Result:= Report.Unresolved;
  except // fail-open by contract: an unreadable file reports no directive
    on E: Exception do Result:= nil;
  end;
end;

class procedure TAstParseCache.SetProfileResolver(const AResolver: TFunc<string, TDefineProfile>);
begin
  DropKept(0); { a kept tree was parsed under the defines of before }
  FResolver:= AResolver;
end;

class procedure TAstParseCache.SetPreprocess(AEnabled: Boolean; const AProfile: TDefineProfile);
begin
  DropKept(0);
  FPreprocess:= AEnabled;
  FProfile   := AProfile;
  FProfileSet:= True;
  { Entries already parsed keep the treatment they were parsed under, so a
    caller that flips this mid-walk gets a mixture. Clearing here would be worse
    -- it would silently discard trees other rules still hold. The contract is
    "set it before the first Get", and the CLI does. }
end;

class procedure TAstParseCache.Clear;
begin
  if GMap = nil then Exit;
  for var Entry in GMap do
  begin
    var PF: TParsedFile:= Entry.Value;
    if PF.Tree = nil then Continue;
    if (GCallees <> nil) and GCallees.ContainsKey(Entry.Key) and (Length(PF.RawSrc) <= GKeepMost) then
    begin
      if GKept = nil then
      begin
        GKept     := TDictionary<string, TParsedFile>.Create;
        GKeptOrder:= TList<string>.Create;
      end;
      GKept.Add(Entry.Key, PF);
      GKeptOrder.Add(Entry.Key);
      Inc(GKeptBytes, Length(PF.RawSrc));
    end
    else PF.Tree.Free;
  end;
  GMap.Clear;
  GSourceBytes:= 0;
  DropKept(GKeepMost);
end;

class function TAstParseCache.GetCallee(const AFile: string): TParsedFile;
begin
  Result:= Get(AFile);
  if GKeepMost <= 0 then Exit;
  if GCallees = nil then GCallees:= TDictionary<string, Boolean>.Create;
  GCallees.AddOrSetValue(LowerCase(TPath.GetFullPath(AFile)), True);
end;

class procedure TAstParseCache.KeepCallees(AMostBytes: Int64);
begin
  GKeepMost:= AMostBytes;
  DropKept(0);
  if GCallees <> nil then GCallees.Clear;
end;

class function TAstParseCache.Parses: Int64;
begin
  Result:= GParses;
end;

class procedure TAstParseCache.ClearAbove(AMostMB: Integer);
const
  BYTES_PER_MB = 1024 * 1024;
begin
  if GSourceBytes > Int64(AMostMB) * BYTES_PER_MB then Clear;
end;

class procedure TAstParseCache.ReleaseThread;
begin
  KeepCallees(0);
  Clear;
  FreeAndNil(GMap);
  FreeAndNil(GCallees);
  FreeAndNil(GKept);
  FreeAndNil(GKeptOrder);
end;

initialization

finalization
  TAstParseCache.ReleaseThread; { the main thread's map }

end.
