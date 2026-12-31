unit DRagLint.CLI.Common;  // dl:ok unit-too-large@890d -- REVIEWED 2026-11-22 SLZ-S02: unit-too-large measured 2127 lines (limit 2000), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)

// ---------------------------------------------------------------------------
// What every verb unit of the CLI shares (lane v1511 SPLIT, T07): the parsed command line (TArgs), the
// read-only store opener with its once-per-process freshness notes, the one-index-run-per-database lock,
// the database checks every verb makes first (NoDbResolved, ExplicitDbsExist, StaleDbRefusesRun) and the stdout
// document writer. Moved verbatim out of DRagLint.CLI so verb families can live in their own units;
// DRagLint.CLI keeps the argument parsing and the dispatch.
// ---------------------------------------------------------------------------

interface

uses
  System.SysUtils, System.Generics.Collections, System.JSON,
  DRagLint.Core.Model, DRagLint.Core.Interfaces, DRagLint.Core.OutputEncoding, DRagLint.Index.Manifest, DRagLint.Index.Plan, // dl:unit DRagLint.Core.Model accepted -- the product / resolver version and the home dir are single-source consts of Core.Model
  DRagLint.CLI.TeamExport;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]declaration (DRagLint.CLI.Common.pas) ?, [drag-lint]declaration (DRagLint.CLI.Compare.pas) ?, [drag-lint]declaration (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]declaration (DRagLint.CLI.Convert.pas) ?, [drag-lint]declaration (DRagLint.CLI.ConvertApply.pas) ?, [drag-lint]declaration (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]declaration (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]declaration (DRagLint.CLI.EdgeMode.pas) ?, [drag-lint]declaration (DRagLint.CLI.Export.pas) ?, [drag-lint]declaration (DRagLint.CLI.Flow.pas) ?, [drag-lint]declaration (DRagLint.CLI.Format.pas) ?, [drag-lint]declaration (DRagLint.CLI.Graph.pas) ?, [drag-lint]declaration (DRagLint.CLI.GraphInteractive.pas) ?, [drag-lint]declaration (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]declaration (DRagLint.CLI.Hover.pas) ?, [drag-lint]declaration (DRagLint.CLI.IndexRules.pas) ?, [drag-lint]declaration (DRagLint.CLI.IndexRun.pas) ?,
  /// [drag-lint]declaration (DRagLint.CLI.IndexRunMark.pas) ?, [drag-lint]declaration (DRagLint.CLI.JsonAnswers.pas) ?, [drag-lint]declaration (DRagLint.CLI.LibraryFresh.pas) ?, [drag-lint]declaration (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]declaration (DRagLint.CLI.LintRun.pas) ?, [drag-lint]declaration (DRagLint.CLI.LspStats.pas) ?, [drag-lint]declaration (DRagLint.CLI.MigrateDbs.pas) ?, [drag-lint]declaration (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]declaration (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]declaration (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]declaration (DRagLint.CLI.RuleWatch.pas) ?, [drag-lint]declaration (DRagLint.CLI.ScaffoldUsed.pas) ?, [drag-lint]declaration (DRagLint.CLI.Schema.pas) ?, [drag-lint]declaration (DRagLint.CLI.ScmFind.pas) ?, [drag-lint]declaration (DRagLint.CLI.Shutdown.pas) ?, [drag-lint]declaration (DRagLint.CLI.Sql.pas) ?, [drag-lint]declaration (DRagLint.CLI.StaleReindex.pas) ?, [drag-lint]declaration (DRagLint.CLI.Support.pas) ?,
  /// [drag-lint]declaration (DRagLint.CLI.TypeFacts.pas) ?, [drag-lint]declaration (DRagLint.CLI.Unreadable.pas) ?, [drag-lint]declaration (DRagLint.CLI.UsesReport.pas) ?, [drag-lint]declaration (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]declaration (DRagLint.CLI.VerifyEdit.pas) ?, [drag-lint]declaration (DRagLint.CLI.VerifyIndex.pas) ?, [drag-lint]declaration (DRagLint.CLI.Wiki.pas) ?, [drag-lint]declaration (DRagLint.CLI.Wiring.pas) ?, [drag-lint]declaration (DRagLint.CLI.Workspace.pas) ?, [drag-lint]declaration (DRagLint.CLI.WriteFlags.pas) ?, [drag-lint]DRagLint.CLI.ApplyPositionalProjectPrecedence (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.ApplyPreprocessCompilerVersion (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoAmbiguousCalls (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoButterfly (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoCallGraph (DRagLint.CLI.CallGraph.pas) ?,
  /// [drag-lint]DRagLint.CLI.CallGraph.DoCallPath (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoDumpCallEdges (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoReverseCallTree (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoUsesPath (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.FindCalleesLibraryDb (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CheckConvertIgnoredDefaults (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.Common.ConfigDbRedirectsWrite (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.Common.ExplicitDbsExist (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.Common.FirstProjectDb (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.Common.ReportNotFound (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.Common.SplitConsumerDbs (DRagLint.CLI.Common.pas) ?,
  /// [drag-lint]DRagLint.CLI.Common.StaleDbRefusesRun (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareBuildCommand (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareChooseSource (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareEmit (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareHtmlPath (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareIsSnapshotOnly (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareOpenOrReport (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareProduceOptions (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareRefuse (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareShowHasOtherSource (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareShowPage (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.CompareTakeSnapshot (DRagLint.CLI.Compare.pas) ?,
  /// [drag-lint]DRagLint.CLI.Compare.CompareUsageProblem (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.Compare.DoCompare (DRagLint.CLI.Compare.pas) ?, [drag-lint]DRagLint.CLI.ComponentReport.FindIndexes (DRagLint.CLI.ComponentReport.pas), [drag-lint]DRagLint.CLI.ConfigureLspLint (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.AutoCreateMissingProjectDb (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.ChooseLibrarySections (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.CompilerOfRun (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.IndexOfRun (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.LibrariesOfRun (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.ManifestNoteDbs (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.MissingLibraryHint (DRagLint.CLI.ConsumerDbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.ConsumerDbs.PlatformIsDefault (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.ProjectFileOfRun (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.Convert.ConvertClassIn (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.DoConvertReemit (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.DoConvertScaffold (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.DoConvertValidate (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.DoGlyphVacuum (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.DoPropTree (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.LowerDepthToFit (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.MissingClassText (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.PropTreeReadOnly (DRagLint.CLI.Convert.pas) ?,
  /// [drag-lint]DRagLint.CLI.Convert.ResolveProgressInterval (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.ResolveTreeDepth (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.ConvertApply.DoConvertApply (DRagLint.CLI.ConvertApply.pas) ?, [drag-lint]DRagLint.CLI.ConvertApply.EncodingGuardReason (DRagLint.CLI.ConvertApply.pas) ?, [drag-lint]DRagLint.CLI.ConvertApply.ReindexPreview (DRagLint.CLI.ConvertApply.pas) ?, [drag-lint]DRagLint.CLI.DocExamples.CheckScope (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]DRagLint.CLI.DocExamples.DocExampleFindings (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]DRagLint.CLI.DocExamples.DoCheckExamples (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]DRagLint.CLI.DocExamples.TExampleRun.Create (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]DRagLint.CLI.DocExamples.WritingFlag (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]DRagLint.CLI.DocExamples.WrongUse (DRagLint.CLI.DocExamples.pas) ?,
  /// [drag-lint]DRagLint.CLI.DocVerbs.AllowInFormUnit (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.CheckDocStripStubsConflict (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoAllow (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocDrift (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocFactsSelfTest (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocForget (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocument (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentAll (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentDescribeInRemarks (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentProject (DRagLint.CLI.DocVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentStripQName (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.KeepStoredBuild (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.LineJudgeFor (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.MissingFindingText (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.NoFindingReason (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.OpenExtraStores (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.RefusedWithoutFinding (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.ReindexAfterStaleAnchor (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.ReportDocBatch (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.ReportOnlyStaleWithheld (DRagLint.CLI.DocVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.DocVerbs.ReportStrip (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.RescanTamperedFacts (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.UnitNameToPath (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.EdgeMode.RunWithLspAttribution (DRagLint.CLI.EdgeMode.pas) ?, [drag-lint]DRagLint.CLI.Export.DoExport (DRagLint.CLI.Export.pas) ?, [drag-lint]DRagLint.CLI.Export.DoExportEnums (DRagLint.CLI.Export.pas) ?, [drag-lint]DRagLint.CLI.Export.DoExportObsidian (DRagLint.CLI.Export.pas) ?, [drag-lint]DRagLint.CLI.Export.DoImportLog (DRagLint.CLI.Export.pas) ?, [drag-lint]DRagLint.CLI.Export.DoQueryHints (DRagLint.CLI.Export.pas) ?, [drag-lint]DRagLint.CLI.Export.DoTop (DRagLint.CLI.Export.pas) ?, [drag-lint]DRagLint.CLI.Flow.Answer (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.Flow.DoDeadlocks (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.Flow.DoFlow (DRagLint.CLI.Flow.pas) ?,
  /// [drag-lint]DRagLint.CLI.Flow.DoFlowPath (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.Flow.HasDb (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.Flow.Named (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.Flow.ReadLowest (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.Flow.RunFlow (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.Flow.RunSearch (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.FontReplace.LibraryOf (DRagLint.CLI.FontReplace.pas), [drag-lint]DRagLint.CLI.Format.DoFormat (DRagLint.CLI.Format.pas) ?, [drag-lint]DRagLint.CLI.Format.DoPurgeLocals (DRagLint.CLI.Format.pas) ?, [drag-lint]DRagLint.CLI.FormCheck.FindIndex (DRagLint.CLI.FormCheck.pas) ?, [drag-lint]DRagLint.CLI.FormCheck.OptionsOf (DRagLint.CLI.FormCheck.pas) ?, [drag-lint]DRagLint.CLI.FormCheck.SharedArgs (DRagLint.CLI.FormCheck.pas), [drag-lint]DRagLint.CLI.FormProject.TFormProject.OpenLibrary (DRagLint.CLI.FormProject.pas),
  /// [drag-lint]DRagLint.CLI.Graph.CommunityMapFor (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.DoArchDiagram (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.DoDiff (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.DoGraph (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.DotNodeLimit (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.DoTodos (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.LoadDocLinks (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.RationaleMaskOn (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.RationaleMaxFault (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.RationaleMaxOf (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.WriteGraphify (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.Graph.WriteObsidianVault (DRagLint.CLI.Graph.pas) ?, [drag-lint]DRagLint.CLI.GraphInteractive.UsageFault (DRagLint.CLI.GraphInteractive.pas) ?,
  /// [drag-lint]DRagLint.CLI.GraphInteractive.WriteInteractiveGraph (DRagLint.CLI.GraphInteractive.pas) ?, [drag-lint]DRagLint.CLI.GroupQuery.DoBorderLinks (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]DRagLint.CLI.GroupQuery.DoImpactInGroup (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]DRagLint.CLI.GroupQuery.DoQueryInGroup (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]DRagLint.CLI.GroupQuery.GroupOfArgs (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]DRagLint.CLI.GroupQuery.ListCandidates (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]DRagLint.CLI.GroupQuery.QuestionOf (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]DRagLint.CLI.GroupQuery.TryStatesOf (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]DRagLint.CLI.Hover.DoHover (DRagLint.CLI.Hover.pas) ?, [drag-lint]DRagLint.CLI.Hover.PickHoverOverload (DRagLint.CLI.Hover.pas) ?, [drag-lint]DRagLint.CLI.IndexRules.DoRuleAllow (DRagLint.CLI.IndexRules.pas) ?, [drag-lint]DRagLint.CLI.IndexRules.DoRuleCheck (DRagLint.CLI.IndexRules.pas) ?,
  /// [drag-lint]DRagLint.CLI.IndexRules.RulesFolder (DRagLint.CLI.IndexRules.pas) ?, [drag-lint]DRagLint.CLI.IndexRules.UseIndexRules (DRagLint.CLI.IndexRules.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ApplyReconcileToLibrary (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ApplySectionCompilerVersion (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.CondSeedKeyBase (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.CondSelectLibraryDbs (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndexForDoc (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.EvaluateLibraryGate (DRagLint.CLI.IndexRun.pas),
  /// [drag-lint]DRagLint.CLI.IndexRun.KeepStoredCompiler (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ManifestLibraryStores (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.OpenLibraryStores (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.PartialRebuildRefused (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.PlanLibraryResolve (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.PlanOneFileIndex (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ResolveIndexDb (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.RuleCacheLibraryDb (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRunMark.BeginTargetRunMark (DRagLint.CLI.IndexRunMark.pas) ?, [drag-lint]DRagLint.CLI.JsonAnswers.CyclesArgs (DRagLint.CLI.JsonAnswers.pas) ?, [drag-lint]DRagLint.CLI.JsonAnswers.JsonAliasArgs (DRagLint.CLI.JsonAnswers.pas) ?,
  /// [drag-lint]DRagLint.CLI.JsonAnswers.WriteCyclePlan (DRagLint.CLI.JsonAnswers.pas) ?, [drag-lint]DRagLint.CLI.JsonAnswers.WriteCycles (DRagLint.CLI.JsonAnswers.pas) ?, [drag-lint]DRagLint.CLI.JsonAnswers.WriteResolveRefusal (DRagLint.CLI.JsonAnswers.pas) ?, [drag-lint]DRagLint.CLI.LibraryFresh.FreshOptionsOf (DRagLint.CLI.LibraryFresh.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.LintJobsFor (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.LintJobsRefusal (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.RunIsLintAllItself (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyEditsGatedRetry (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyRunTargetCompiler (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.AskedRuleIds (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.AsksNoOtherProject (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.BuildExceptionRewriteEdits (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.BuildProjectFileScope (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DeriveSharedPeers (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DocRenderOptionsFor (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoRedundantCastFix (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoUnwith (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoUnwithFix (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.EmitFindingsDoc (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.EmitFindingsPieces (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FindingsOfRule (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FindingsTextEmitter (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FingerprintRoot (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FixRuleRefused (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FormFindingsOfUnit (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.GuardRenameWrites (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.IfdefProjectFile (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.InstallFileProfileResolver (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LayeringAsked (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LayeringFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LibraryRulesNotRun (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.LintAllRefusesFile (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LintFileRunsDocRules (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LintRuleArgAnswered (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LintUnjudgedMarkerRules (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LoadManifestNameToDb (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LoadSiblingNameToDb (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LooseOptionsOf (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.MakeSiblingProjectLister (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.MakeSiblingStoreResolver (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.NamingFixGateProject (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.NamingReindexHint (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.OpenCompanionStores (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.OpenCounterpartStore (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.OtherIndexesRow (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.PlanMultiOwnerNaming (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.PrimaryDbRegistered (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProgramFileRulesNotRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRuleFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRulesNotAsked (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRulesNotRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRulesOptIn (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRulesWanted (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectsHiddenByConfig (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.QueryOracleForFile (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.QueryRulesLeftOff (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.RefactorLibraries (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.RefuseCompileGateWithoutFix (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.RuleKeptByRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.RunMarkerPeers (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ScopeWalkEditsToClosure (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ScopeWalkFindingsToClosure (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.SharedChecksWithheld (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.UnitNotInDprRootsOf (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.UsedUnitLibraryDb (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.WalkClosure (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LoadConfigDefaults (DRagLint.CLI.pas) ?,
  /// [drag-lint]DRagLint.CLI.LspStats.RunLspStatsVerb (DRagLint.CLI.LspStats.pas) ?, [drag-lint]DRagLint.CLI.MakeConsumerDbResolver (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.MakeLspContextDbResolver (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.MakeLspLintSetup (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.MakeLspLintUnitScope (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.MakeProxyLintUnitScope (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas) ?, [drag-lint]DRagLint.CLI.OldPrograms.ManyFindingsAdvice (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]DRagLint.CLI.OldPrograms.ScopeOldProgram (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]DRagLint.CLI.OldPrograms.StyleRules (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ApplyCreateOverloadEdits (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ChangeSignatureRequestOf (DRagLint.CLI.OtherVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.OtherVerbs.ContextDefaultLibraryDb (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.CreateOverloadUsageError (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoBenchContext (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoBookmarks (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoChangeSignature (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoCompileCheck (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoContext (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoCreateEnumHelper (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoCreateOverload (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpParseUses (DRagLint.CLI.OtherVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpPpEval (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpPpLex (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpRefs (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoExceptionFacts (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoExtractInterface (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoExtractMethod (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoExtractSuperclass (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoFbSnapshot (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoFindDeadCode (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoGain (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoGenerateDocs (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoGenerateTest (DRagLint.CLI.OtherVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoGhostRecover (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoHealthReport (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoHelpersOf (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoInfo (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoLazyInit (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoLibraryDrift (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoLinkOrm (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoLintAttributed (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoLintTree (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoManifestMigrate (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoMoveMember (DRagLint.CLI.OtherVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoNarrowParam (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoOutline (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoPpProfile (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoPreprocessFile (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoProjectContext (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoProjectFacts (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoPrReport (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoRefreshFindings (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoRegisterProject (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas),
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoSafeDelete (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTest (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestClosure (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestCoverage (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestDbSelect (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestDrift (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestFiles (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestHarvest (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestIgnoreFiles (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestOwnRoots (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSharedUnit (DRagLint.CLI.OtherVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoSlice (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoTeamExport (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoTestStoreFreshness (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.HintLibraryDb (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.PlannerSearchPath (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.RenameGateProject (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.RenameLibraries (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.RenameReach (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.RenameRefusal (DRagLint.CLI.OtherVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.OtherVerbs.ResolveCompileCheckDb (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ResolveReadDbsForFile (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ResolveReadDbsForFileWith (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.RunLintAll (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.RunLintAllOnce (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.ParseArgs (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.QueryVerbs.CollectNearHops (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryConcept (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryFind (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryNameLike (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryText (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryTypeUsage (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryUnitUsage (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryUnitUsageProjectWide (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoResolveUses (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoTypeAt (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsagesReadersWriters (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.FindCallersQNameAsName (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.QueryFindByDecl (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.ResolveFrameworkContextDb (DRagLint.CLI.QueryVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.QueryVerbs.UsagesDbForFile (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.UsagesLibraryDb (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.RepoMigrateFromDefaultsRefused (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.RuleWatch.WatchRules (DRagLint.CLI.RuleWatch.pas) ?, [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.ScaffoldUsed.RunUsedScaffold (DRagLint.CLI.ScaffoldUsed.pas) ?, [drag-lint]DRagLint.CLI.Schema.DoSchema (DRagLint.CLI.Schema.pas) ?, [drag-lint]DRagLint.CLI.ScmFind.DbsOf (DRagLint.CLI.ScmFind.pas) ?, [drag-lint]DRagLint.CLI.ScmFind.DoQueryScm (DRagLint.CLI.ScmFind.pas) ?, [drag-lint]DRagLint.CLI.ScmFind.FilesOf (DRagLint.CLI.ScmFind.pas) ?, [drag-lint]DRagLint.CLI.ScmFind.FilesOfIndexes (DRagLint.CLI.ScmFind.pas) ?, [drag-lint]DRagLint.CLI.ScmFind.SearchOf (DRagLint.CLI.ScmFind.pas) ?, [drag-lint]DRagLint.CLI.ScmFind.SetUpDefines (DRagLint.CLI.ScmFind.pas) ?,
  /// [drag-lint]DRagLint.CLI.ScmFind.WriteJson (DRagLint.CLI.ScmFind.pas) ?, [drag-lint]DRagLint.CLI.Shutdown.DoIdeRelease (DRagLint.CLI.Shutdown.pas) ?, [drag-lint]DRagLint.CLI.Shutdown.DoShutdown (DRagLint.CLI.Shutdown.pas) ?, [drag-lint]DRagLint.CLI.Site.LinkLibraries (DRagLint.CLI.Site.pas), [drag-lint]DRagLint.CLI.Sql.DoSql (DRagLint.CLI.Sql.pas) ?, [drag-lint]DRagLint.CLI.Sql.WriteSqlUsage (DRagLint.CLI.Sql.pas) ?, [drag-lint]DRagLint.CLI.StaleReindex.ProjectIndexOf (DRagLint.CLI.StaleReindex.pas) ?, [drag-lint]DRagLint.CLI.StaleReindex.RefreshStaleIndex (DRagLint.CLI.StaleReindex.pas) ?, [drag-lint]DRagLint.CLI.StaleReindex.RunRefresh (DRagLint.CLI.StaleReindex.pas) ?, [drag-lint]DRagLint.CLI.StaleReindex.RunWithStaleReindex (DRagLint.CLI.StaleReindex.pas) ?, [drag-lint]DRagLint.CLI.Support.ApplyEditsGated (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.AttachDocDriftLibrary (DRagLint.CLI.Support.pas) ?,
  /// [drag-lint]DRagLint.CLI.Support.DocExcludePredicate (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.DocForgetOptions (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.DocIndexUnfinished (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.DoFindCallersByReceiverType (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.EmitNoteLine (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.EmitStatusLine (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.HouseProfilesPath (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.IsMachineReadableOutput (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.LintAnchorDir (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.LintLibraryDb (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.OpenExtraStoresExcept (DRagLint.CLI.Support.pas) ?,
  /// [drag-lint]DRagLint.CLI.Support.ProjectTagFor (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.ResolveLibraryDb (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.RunEditsGate (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.WriteFixerEdits (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.TypeFacts.MakeTypeFactsOnSave (DRagLint.CLI.TypeFacts.pas) ?, [drag-lint]DRagLint.CLI.TypeFacts.RunTypeFactsVerb (DRagLint.CLI.TypeFacts.pas) ?, [drag-lint]DRagLint.CLI.Unreadable.BeginReadWatch (DRagLint.CLI.Unreadable.pas) ?, [drag-lint]DRagLint.CLI.UsesReport.DoDepsReport (DRagLint.CLI.UsesReport.pas) ?, [drag-lint]DRagLint.CLI.UsesReport.DoUsesReport (DRagLint.CLI.UsesReport.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoCheckUnit (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.UsesVerbs.DoFindUnit (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoGhostCheck (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesAudit (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFixSweep (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.LibraryDbArgRefused (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.VerifyEdit.CheckBeforeWrite (DRagLint.CLI.VerifyEdit.pas) ?, [drag-lint]DRagLint.CLI.VerifyEdit.ReadOptions (DRagLint.CLI.VerifyEdit.pas) ?, [drag-lint]DRagLint.CLI.VerifyEdit.RunVerifyEditVerb (DRagLint.CLI.VerifyEdit.pas) ?, [drag-lint]DRagLint.CLI.VerifyIndex.RunVerifyIndexVerb (DRagLint.CLI.VerifyIndex.pas) ?, [drag-lint]DRagLint.CLI.Wiki.CollectWikiTopics (DRagLint.CLI.Wiki.pas) ?, [drag-lint]DRagLint.CLI.Wiki.DoWiki (DRagLint.CLI.Wiki.pas) ?,
  /// [drag-lint]DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoImpactAllProjects (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoImplementors (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoSurface (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoWiring (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.CLI.Workspace.DoFormsCsv (DRagLint.CLI.Workspace.pas) ?, [drag-lint]DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas) ?, [drag-lint]DRagLint.CLI.Workspace.DoMenuTree (DRagLint.CLI.Workspace.pas) ?, [drag-lint]DRagLint.CLI.Workspace.DoWorkspace (DRagLint.CLI.Workspace.pas) ?, [drag-lint]DRagLint.CLI.WriteFlags.GivenFlags (DRagLint.CLI.WriteFlags.pas) ?, [drag-lint]DRagLint.CLI.WriteFlags.IgnoredWriteFlag (DRagLint.CLI.WriteFlags.pas) ?, [drag-lint]DRagLint.CLI.WriteFlags.RunWrites (DRagLint.CLI.WriteFlags.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.CLI.CallGraph, [drag-lint]DRagLint.CLI.Common, [drag-lint]DRagLint.CLI.Compare, [drag-lint]DRagLint.CLI.ComponentReport, [drag-lint]DRagLint.CLI.ConsumerDbs, [drag-lint]DRagLint.CLI.Convert, [drag-lint]DRagLint.CLI.ConvertApply, [drag-lint]DRagLint.CLI.DocExamples, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.EdgeMode, [drag-lint]DRagLint.CLI.Export, [drag-lint]DRagLint.CLI.Flow, [drag-lint]DRagLint.CLI.FontReplace, [drag-lint]DRagLint.CLI.Format, [drag-lint]DRagLint.CLI.FormCheck, [drag-lint]DRagLint.CLI.FormProject, [drag-lint]DRagLint.CLI.Graph, [drag-lint]DRagLint.CLI.GraphInteractive, [drag-lint]DRagLint.CLI.GroupQuery, [drag-lint]DRagLint.CLI.Hover, [drag-lint]DRagLint.CLI.IndexRules, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.IndexRunMark, [drag-lint]DRagLint.CLI.JsonAnswers, [drag-lint]DRagLint.CLI.LibraryFresh, [drag-lint]DRagLint.CLI.LintJobs, [drag-lint]DRagLint.CLI.LintRun,
  /// [drag-lint]DRagLint.CLI.LspStats, [drag-lint]DRagLint.CLI.MigrateDbs, [drag-lint]DRagLint.CLI.OldPrograms, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.CLI.RuleWatch, [drag-lint]DRagLint.CLI.ScaffoldUsed, [drag-lint]DRagLint.CLI.Schema, [drag-lint]DRagLint.CLI.ScmFind, [drag-lint]DRagLint.CLI.Shutdown, [drag-lint]DRagLint.CLI.Site, [drag-lint]DRagLint.CLI.Sql, [drag-lint]DRagLint.CLI.StaleReindex, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.TypeFacts, [drag-lint]DRagLint.CLI.Unreadable, [drag-lint]DRagLint.CLI.UsesReport, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.CLI.VerifyEdit, [drag-lint]DRagLint.CLI.VerifyIndex, [drag-lint]DRagLint.CLI.Wiki, [drag-lint]DRagLint.CLI.Wiring, [drag-lint]DRagLint.CLI.Workspace, [drag-lint]DRagLint.CLI.WriteFlags</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TArgs = record
    Command         : string        ;
    SubCommand      : string        ;
    Path            : string        ;
    DbPath          : string        ;
    DbPaths         : TArray<string>;
    { True while DbPaths holds ONLY a "db" key from a .drag-lint.json. That key
      is an explicit --db (owner ruling 2026-08-13, recorded in Run), so it is
      put in DbPaths; the first command-line --db then REPLACES it rather than
      appending, because the command line beats the config file. }
    DbFromConfig    : Boolean       ;
    { The .drag-lint.json whose "db" key DbPaths holds, while DbFromConfig is
      True; '' otherwise. Named wherever that db decides a write or a refusal,
      because the user typed no --db (INBOX 2026-09-29 items 4b/5). }
    DbConfigFile    : string        ;
    { 2.2 ISOGUARD: the .drag-lint.json LoadConfigDefaults applied (a "db" or "project" key); '' when none. }
    DefaultsFile    : string        ;
    { True while ProjectPath holds ONLY a "project" key from a .drag-lint.json.
      A --project on the command line clears it; a POSITIONAL .dpr/.dproj/.dpk
      then wins over the key too (X-11, ApplyPositionalProjectPrecedence). }
    ProjectFromConfig: Boolean      ;
    { True while Path holds ONLY a "path" key from a .drag-lint.json. The first POSITIONAL path
      or --dir replaces it (command line beats the config file, W5-C). }
    PathFromConfig  : Boolean       ;
    { '<file>: <key path>: expected <type>, got <type>' when the .drag-lint.json
      defaults file could not be read (LoadConfigDefaults); '' otherwise. Readers
      carry on with what was read; Run makes the WRITE verbs refuse. }
    ConfigError     : string        ;    { 1.26.2: a convert-* verb does not read a .drag-lint.json. When the file it
      ignored held keys the defaults reader applies, ConvertIgnoredFile names it,
      ConvertIgnoredKeys lists them ('"db", "rule"'), and ConvertIgnoredIndexKey
      is the first of "db" / "project" among them -- a key that would have chosen
      the INDEX, so without an explicit --db the run is refused rather than left
      to pick one on its own (CheckConvertIgnoredDefaults). '' otherwise. }
    ConvertIgnoredFile    : string;
    ConvertIgnoredKeys    : string;
    ConvertIgnoredIndexKey: string;
    { v21: --library-db, repeatable. Extra indexes consulted ONLY for calls the
      primary index cannot resolve; a hit is recorded as a qualified NAME on
      refs.external_target. Explicit rather than auto-opened from the manifest
      so `index` never silently changes what it reads. }
    LibraryDbs      : TArray<string>;
    ExcludeUnder    : TArray<string>; // v0.42: --exclude-under <dir> (repeatable)
    Deep            : Boolean       ; // v0.42: emit identifier usage refs
    DeepExplicit    : Boolean       ; // --deep/--shallow was given on the cmd line
    Width           : string        ; // v0.42: usages width narrow|wide|very-wide
    UsagesScope     : string        ; // 1.52 FUSCOPE: usages --scope symbol|project|group|everywhere
    UsagesGroup     : string        ; // 1.52 FUSCOPE: usages --group <x.groupproj> (scope group)
    Name            : string        ;
    QName           : string        ;
    OfName          : string        ; // v11 (M1): query ancestors --of <ancestor> (is-descendant check)
    InFile          : string        ; // --in <file.pas> (resolve-uses scope context)
    TypeNames       : string        ; // --names A,B,C: type names for `query type-usage`
    NamesFile       : string        ; // --names-file <f>: same list, one name per line
    UnitName        : string        ; // --unit <UnitName>: unit name for `query unit-usage`
    { `sql`: the statement itself, and the wall-clock cap that keeps a bad
      join from wedging the IDE holding a multi-gigabyte index open. The
      OTHER source, --file, reuses InFile above rather than adding a field. }
    NameLike        : string        ; // --name-like <substr>: substring search over symbol names
    HoldSeconds     : Integer       ; // --seconds N: `ide-release` hold length
    Resume          : Boolean       ; // --resume: `ide-release` clears the hold instead of setting it
    StatusOnly      : Boolean       ; // --status: `ide-release` reports the hold without changing it
    HoldOwner       : string        ; // --owner <name>: `ide-release` sets / resumes only this owner's hold (v159 HOLD)
    ExeDir          : string        ; // --exe-dir <folder>: `stop-now` asks only engines whose exe is in this folder (2.6)
    ExeDirSet       : Boolean       ; // --exe-dir was given, whatever its value: an empty one is refused, never read as "every engine"
    GainSince       : string        ; // --since <yyyy-mm-dd>: `gain` skips usage-log lines older than this
    WaitSeconds     : Integer       ; // --wait N: `stop-now` graceful deadline per engine; read it only when WaitGiven (0 = ask once, do not wait)
    WaitGiven       : Boolean       ; // --wait was given; without it the default of 5 s holds
    ForceKill       : Boolean       ; // --force: `stop-now` escalates to TerminateProcess -- only after a refusal
    SqlQuery        : string        ; // --query "SELECT ...": the one statement `sql` runs
    TimeoutMs       : Integer       ; // --timeout-ms N: `sql` wall-clock cap (default 10000)
    { `wiki`: the three modes. Term is the human phrase to look up; the two
      Booleans select --list / --check. Separate fields rather than one mode
      string so "no mode given" stays distinguishable from "an unknown mode",
      which is what lets the verb print usage instead of guessing. }
    Term            : string        ; // --term "<phrase>": `wiki` alias/name lookup
    WikiList        : Boolean       ; // --list : every topic in the resolved DBs
    WikiCheck       : Boolean       ; // --check: SeeCode drift + duplicate-name gate
    Rule            : string        ;
    { N-02: '<first>, <second>' when --rule was given twice with DIFFERENT ids.
      Rule holds one id, so the earlier one used to be dropped in silence; Run
      refuses the command line instead (exit 2). '' otherwise. }
    RuleConflict    : string        ;
    RuleList        : string        ; // --rule a,b: the ids the run is narrowed to (execution and report; v1511 B16); Rule is '' then
    ProjectPath     : string        ;
    AlsoProjects    : TArray<string>; { every --also-project (rename --kind unit): projects without an index that change too }
    RulesDir        : string        ; // --rules-dir <path>: external .scm rules location (default <exe-dir>\rules)
    RuleCategory    : string        ; // --category <name>: filter `rules` output
    RuleStandard    : string        ; // --standard cwe|cert|misra: `rules` lists only rules labelled under it
    ShowLabels      : Boolean       ; // --labels: `lint` / `lint-all` text findings get a  [CWE-476] suffix
    Disable         : string        ; // --disable id1,id2,...: rule ids to drop from lint output
    LayersPath      : string        ; // --layers <file.json>: architecture-layer config for lint-project
    Format          : string        ;
    Output          : string        ;
    OutputDir       : string        ;
    RenderDir       : string        ; // --render <folder>: graph verbs lay their DOT out into a chart bundle (1.69 SHOW-GRAPH)
    Limit           : Integer       ;
    LimitGiven      : Boolean       ; // --limit was on the command line (sql: `--limit 0` = every row)
    MaxRows        : Integer       ; // --max-rows N: per-section row cap of `overview`
    SortBy          : string        ;
    ScanLibraries   : Boolean       ;
    ScanLibrariesAll: Boolean       ; // --scan-libraries-all: every platform subkey
    AsJson          : Boolean       ;
    JsonWrap        : Boolean       ; // 2.8 JSON28: `cycles --json` -- the documents under their schema names
    DryRun          : Boolean       ;
    /// <summary>rule-allow --revoke: takes the permission back.</summary>
    Revoke          : Boolean       ;
    ShowDiff        : Boolean       ; // v(row 2): `format --diff` -- format a COPY, print the diff, write nothing
    Watch           : Boolean       ;
    Interval        : Integer       ;
    Open            : Boolean       ;
    ShowHelp        : Boolean       ;
    HelpVerb        : string        ; // verb whose OWN help <verb> --help prints (menu-tree, menu-drift); empty = the global banner
    ShowVersion     : Boolean       ;
    // v0.66: ergonomics #12 output/CI flags
    FailOn       : string ; // --fail-on error|warning|info|none (ergonomics #12)
    Baseline     : string ; // --baseline <file>: report only findings NOT in it
    WriteBaseline: string ; // --write-baseline <file>: record current findings, exit 0
    CounterpartDb: string ; // --counterpart-db <index>: lint-all's sent-not-handled reads the other side (1.69 SONAR-4, G-71)
    { lint-tree. --unit/--buffer/--project/--db/--baseline/--write-baseline/
      --platform/--format are REUSED from the fields above; only these two are
      new. `--with-rules`, not `--rules`: --rules already takes a VALUE
      (RulesFile, for convert-*), so a boolean spelled --rules would swallow
      the next argument. }
    TreeCompile  : Boolean; // --compile   : lint-tree tier 3 (shadow compile)
    TreeWithRules: Boolean; // --with-rules: also harvest dependent lint findings
    ConfigPath   : string ; // --config <file>: drag-lint-lint.json override path
    Enable       : string ; // --enable id1,id2: re-include disabled/off-by-default rules
    Profile      : string ; // --profile <name>: merge a named enable/disable set
    TaintProfile : string ; // 2.4 --taint-profile strict|desktop: taint source profile, wins over the config's taint.profile
    NoStandDown  : Boolean; // --no-stand-down (1.52 B17): lint-all opens no stand-down channel, so a measurement run is never cut to PARTIAL
    Timings      : Boolean; // --timings (2.9): lint-all says where its time went, per phase
    CodePage: string ; // 2.13 --codepage <number|system> (index): the page of the ANSI files for this run
    CodePages: Boolean; // 2.13 --code-pages (info)
    TargetCompiler: string ; // --target-compiler <ver|auto> (1.38): lint / lint-all / rules; '' = config, then 37
    // v0.16: query find flags
    DocTag     : string ;
    DocContains: string ;
    // v(A2): --decl-contains <phrase>. Matches the DECLARING SOURCE LINE,
    // not the doc comment and not a string literal -- the clauses the
    // extractor does not model (`stored X`, `default V`, `read F write S`).
    DeclContains: string ;
    NoDocs     : Boolean;
    Kind       : string ;
    PublicOnly : Boolean;
    NoLocals   : Boolean; // outline --no-locals: drop local_var and param rows (Gitea #38)
    // v0.40.4: uses-report flags
    IncludeExternal: Boolean; // --include-external
    AllSources     : Boolean; // --all-sources (default: only first DB's files)
    // NOTE: deps-report's --edges reuses the existing Edges field (declared
    // above near CheckPlatform, originally for 'cycles'); see its parse branch.
    // v0.40.5 Tier 2/3: Firebird snapshot + ORM linker
    FbConnection: string ; // --connection "Database=...;User=...;Password=...;DriverID=FB"
    OrmTtl      : Integer; // unused for now; reserved for cache-invalidation control
    // v0.16 Task 13: .drag-lint.json "docs" section
    Docs: TDocConfig;
    // v0.17: blast-radius pack
    Depth         : Integer;
    // 1.20.6 (T2d): --depth was given at all, and its raw text. proptree and
    // convert-scaffold need both: Depth alone cannot tell "--depth 3" from the
    // parse default 3, nor "--depth x" from a number (see ResolveTreeDepth).
    DepthGiven    : Boolean;
    DepthRaw      : string ;
    // 1.20.6 (T2e): --progress-interval S was given, and its raw text (not
    // given = 0 = off).
    // Parsed only for proptree / convert-scaffold (any other verb rejects the
    // flag as an unknown argument, exit 3); validated by
    // ResolveProgressInterval (not decimal digits = exit 2).
    ProgressIntervalGiven: Boolean;
    ProgressIntervalRaw  : string ;
    IncludeImpl   : Boolean;
    AllVisibility : Boolean;
    WiringCoverage: Boolean; // v8: --coverage for the wiring command
    ContextLines  : Integer; // v0.17: find-callers --context N
    Resolved      : Boolean; // v14 (D5 T8): find-callers --resolved (precise callers via call_edges)
    Meaning       : Boolean; // 2.14 TREEREP314: diff --meaning -- uses that reach another declaration
    DlOnly        : Boolean; // 2.2 LSPS7P: --dl-only -- read verbs answer from DL edges alone (lsp edges hidden)
    Candidates    : Boolean; // 2.8 --candidates -- query border-links lists likely protocols instead of links
    CallsOnly     : Boolean; // 1.68 READ168 (GitHub #24): --calls-only -- find-callees / callgraph / call-path / reverse-calltree / butterfly skip ADDRESS edges; 2.6 find-callers lists calls only
    OnlyProject   : Boolean; // 2.7 FLOW28: --only-project -- flow leaves out library calls and messages without a handler
    MinConfidence : string ; // 2.8 FLOW28: flow --min-confidence high|medium|low
    Deadlocks     : Boolean; // 2.9 DEADLOCK29: flow --deadlocks -- where threads can wait for each other for ever
    UnusedFiles   : Boolean; // 2.13 FLOW314: reconcile-project --unused-files -- the .pas files that no project of the folder compiles
    RunTimeLinks  : Boolean; // 2.8 FLOW28: call-path --run-time -- messages, timers, events, forms, threads and datasets count as steps
    UsagesRw      : Boolean; // usages --rw: the users of a member split into readers and writers
    ReceiverType  : string ; // 1.65 ORMQ165 (T14): find-callers --receiver-type <mask>
    RegionFilter  : string ; // 1.65 ORMQ165 (T13): query regions --region <id or mask>
    // v14 (D5 T11): call-graph traversal verbs (call-path / callgraph)
    CallFrom : string ; // --from <A>  (call-path source routine name/qname)
    // CallTo reuses RenameTo: --to is parsed into RenameTo (rename verb); call-path
    // and rename never run together, so call-path reads its --to from RenameTo.
    MaxDepth : Integer; // --max-depth N (call-path BFS safety cap; default 20)
    // Depth (--depth, above, default 3) is reused as callgraph's tree depth.
    Direction: string ; // --direction callers|callees; '' default -> each verb applies own (reverse-calltree=callers, callgraph=callees)
    // v0.18: context bundle
    Task               : string ; // raw --task value
    Verb               : string ; // parsed verb (modify/inspect/refactor/delete/extend)
    BundleQName        : string ; // parsed qname from --task
    MaxCallers         : Integer; // --max-callers N (default 5)
    IncludeClassSurface: Boolean; // default true
    FullSurface        : Boolean; // --full-surface: keep DFM component fields (default lean)
    MaxBodyTokens      : Integer; // context --max-body-tokens N: a TYPE target's body budget (default 20000; 0 = uncapped)
    BenchN             : Integer; // --n N for bench-context (default 20)
    // v0.19: typeat
    Position: string; // raw <file>:<line>:<col>
    // v0.24: rename
    RenameTo: string ; // --to <NewName>
    NoBackup: Boolean; // --no-backup
    NoCreate: Boolean; // --no-create (C8: do not build a missing project index on first use)
    // v0.69 D2a: rename --kind symbol|param
    // RenameKind reuses Kind (--kind already parsed into Kind)
    // RefFile    reuses InFile (--file already parsed into InFile)
    RefLine : Integer; // --line <L> (param rename, 1-based)
    RefCol  : Integer; // --col <C>  (param rename, 1-based)
    // v0.84: extract-method
    // ExFile reuses InFile (--file already parsed into InFile)
    // ExName reuses Name    (--name already parsed into Name)
    FromLine: Integer; // --from-line <L1> (1-based, inclusive)
    ToLine  : Integer; // --to-line <L2>   (1-based, inclusive)
    // v0.25: doc-stub generator + dead-code finder
    DocStubFormat : string ; // --format xmldoc|pasdoc (default 'xmldoc')
    IncludePrivate: Boolean; // --include-private
    // v0.26: compile-check
    Target: string; // --target <file.dproj|.pas>
    // 1.40 implementors (interface report): --uses, --max-sites N, --include-library
    IfrUses       : Boolean;
    IfrMaxSites   : Integer;
    IncludeLibrary: Boolean;
    AllProjects   : Boolean; // impact --all-projects: every manifest DB, not one
    // v0.43: check-unit (in-memory semantic check) + uses-audit
    Shadow         : string ; // --shadow <dir> (unsaved-buffer overlay)
    { ghost-check --in-place: restore the pre-2026-09-08 behaviour of
      OVERWRITING the real files for the duration of the compile. Default
      False = shadow compile, which never writes them. Opt-in because the
      owner's ruling is that a file modified in the editor after its save
      must not be rewritten -- and every entry this verb gets is one. }
    GhostInPlace   : Boolean; // --in-place (ghost-check; DANGEROUS)
    ResolveUsesFlag: Boolean; // --resolve-uses (enrich undeclared errors)
    CheckPlatform  : string ; // --platform win32|win64 (matches project config)
    // fresh compiler findings: refresh-findings --full (force a full build even
    // when fewer than 2 files are stale)
    Full           : Boolean;
    Edges          : Boolean; // --edges (cycles: show the actual uses edges)
    Causes         : Boolean; // --causes (cycles: pinpoint the symbols forcing each interface edge)
    Plan           : Boolean; // --plan (cycles: emit a followable markdown refactoring playbook)
    F2047          : Boolean; // --f2047 (cycles: only the interface-only cycles dcc rejects, N-09)
    Hub            : Boolean; // --hub (cycles: hub analysis per group, spec 2026-11-08-hub-scc-phased P1)
    HubSurface     : Boolean; // --hub-surface (cycles: recipe R3 asked for by name, spec 2026-11-08-hub-scc-phased P2; needed for --apply and for --causes --format json)
    NoHubSurface   : Boolean; // --no-hub-surface (cycles --plan: the planner's own plan for every group; since 1.51 the dry run asks R3 first, phase P6)
    FixCycle       : Integer; // --cycle <n> (cycles --fix: the 1-based group to plan)
    FixCycleGiven  : Boolean; // --cycle was on the command line (so 0 / junk is an error, not 'absent')
    FixPart        : string ; // --part a|b|all (cycles --fix)
    NoCompile      : Boolean; // --no-compile (cycles --fix: skip the baseline build)
    CompileGate    : Boolean; // --compile-gate (lint --fix --apply: write through the --project build gate; the default with a .dproj since 1.51)
    NoCompileGate  : Boolean; // --no-compile-gate (lint --fix --apply --project <X.dproj>: write unbuilt; naming renames stay gated)
    VerifyEdits    : Boolean; // --verify-edits (rename, lint --fix --apply: DelphiLSP checks the new texts before they are written; also set by --verify-strict)
    VerifyStrict   : Boolean; // --verify-strict (as --verify-edits, and an edit that could not be fully verified is not written)
    ShadowOut      : string ; // --shadow-out <dir> (cycles --fix, debug: where the shadow tree is staged)
    CycleRsVars    : string ; // --rsvars <rsvars.bat> (cycles --fix: the Studio build environment, for a Studio the registry does not name)
    ReindexLimit: string; // --reindex-limit <s> (lint, lint-all: whole seconds the refresh of a stale index may take; 0 = no limit; '' = 600, and no limit when every file is read again)
    CycleBuildTimeout: string ; // --build-timeout <s> (cycles --fix: whole seconds one build may take; '' / 0 = no limit, the default)
    Apply          : Boolean; // --apply (uses-fix / autofix: write changes, not dry-run)
    Fix            : Boolean; // --fix (lint: autofix findings that have a quick-fix; dry-run unless --apply)
    // AutoFix Chunk 1 (Task 3): single-finding fix targeting. Each SET flag
    // narrows the fixable set; unset = no filter. Default FixLine:=0, FixRule:=''.
    FixLine      : Integer; // --fix-line <L> (1-based; 0 = all lines)
    FixRule      : string ; // --fix-rule <id> ('' = all rules)
    NpRoutine    : string ; // narrow-param --routine <QName>
    NpParam      : string ; // narrow-param --param <name>
    NpShowBound  : Boolean; // narrow-param --show-bound
    MmToUnit     : string ; // move-member --to-unit <UnitName>
    MmToClass    : string ; // move-member --to-class <Class> (2.2 F23: a class member to another class)
    MmVia        : string ; // move-member --via <Field> (delegate mode: the field that holds the target class)
    MmWiden      : Boolean; // move-member --widen-visibility (2.2 F23C: a member another unit could not see becomes public)
    EiClass      : string ; // extract-interface --class <name>
    EiMembers    : string ; // extract-interface --members <a,b>
    EiReparent   : Boolean; // extract-interface --reparent-interfaced
    EiNoRefCount : Boolean; // extract-interface --reparent-interfaced=norefcount
    EiRetype     : string ; // extract-interface --retype-consumer <Routine>.<param> (v151 REPARENT, P22)
    EiOwnUnit    : string ; // extract-interface --own-unit <UnitName> (2.1 F26)
    LiDefer      : Boolean; // lazy-init --defer (lane 147 G3P)
    CsAdd        : string ; // change-signature --add "<decl>=<default>" (2.1 R05)
    CsRemove     : string ; // change-signature --remove <param>
    CsOrder      : string ; // change-signature --order a,b,c
    CsPosition   : string ; // change-signature --position <N> (with --add)
    CsKeepDefault: Boolean; // change-signature --keep-default (with --add)
    FixNaming    : Boolean; // --fix-naming (batch --fix: explicit consent to the opt-in naming fixes)
    { --stand-in-for <realpath>: analyse THIS file's text, but answer as though
      it were <realpath>. The IDE lints an unsaved buffer by writing a snapshot
      to %TEMP%\drag-lint-live-<tick>.pas; every question that is really about
      IDENTITY rather than text -- which index contains me, what is my file id,
      does my unit name match my file name, which drag-lint-lint.json owns me,
      what path do I report -- must be asked about the real file, or the answer
      is about a temp file nobody has. Measured before it was built:
      `[flowdb] eff=C:\TEMP\drag-lint-live-...pas db= store=False fid=0`. }
    StandInFor   : string ; // --stand-in-for <realpath> ('' = the target is itself)
    { --project-rules: also run the store-backed PER-DECL doc rules (doc-drift,
      missing-doc) for this one file. OFF by default, and the default is a
      MEASUREMENT, not caution: doc-drift rebuilds the expected facts block per
      declaration -- ~16 ms each -- so a 53-decl unit costs 0.83 s and this
      repo's own DRagLint.CLI.pas costs 60.84 s. The IDE spawns `lint` per
      buffer against a HARD 8 s timeout whose failure branch shows NO
      diagnostics at all, so running these by default would replace a partial
      gutter with an EMPTY one on exactly the largest files. }
    ProjectRules : Boolean; // --project-rules (per-file doc-drift + missing-doc)
    RemoveUnused : Boolean; // --remove-unused (uses-fix: also comment unused)
    WithDfm      : Boolean; // --with-dfm (menu-tree / menu-drift: .dfm menus as roots, code links grafted)
    // v0.27: generate-test + format
    TestFramework: string; // --framework dunitx|dunit (default 'dunitx')
    YadfPath     : string; // --yadf-path <YADF.exe>
    // v0.34: workspace
    WorkspaceConfig: string; // --config <path>
    // forms-csv
    RootForm: string; // forms-csv: --root <TfrmMAIN> (auto-detect if ''); graph --format graphify: --root <dir>
    GraphLevel: string; // graph --format graphify: --level unit|symbol ('' = symbol)
    GraphMembers: Boolean; // graph --format graphify: --members (fields and properties too)
    GraphReport: Boolean; // graph --format graphify: --with-report (GRAPH_REPORT.md beside --output)
    GraphRationale: string; // graph: --rationale on|none (2.2 G15; '' = on: rationale notes in every format)
    GraphNoMask: Boolean; // graph: --no-rationale-mask (note text kept as written; default masks secret-looking tokens)
    GraphRationaleMax: string; // graph: --rationale-max N (2.2 G15B; '' = the default cap, 0 = no cap)
    GraphDocs: string; // graph --format json|graphify: --with-docs <dir|file|glob> (documents outside the index, R01)
    GraphCommunities: Boolean; // graph: --communities (the Louvain community of each unit on every node)
    GraphInteractive: Boolean; // graph --format html: --interactive (one-page interactive unit graph, G10)
    GraphNodeLimit: string; // graph --interactive and graph --format dot: --node-limit N (raw; '' = the default)
    GraphCommunityScope: string; // graph --interactive: --community <id> (raw; '' = all)
    GraphSymbolBudget: string; // graph --interactive: --symbol-budget <KB> (raw; '' = the default; 0 = no drill-down, G12)
    UnprovedOut: string; // forms-csv: --unproved <f.csv> (FORMS-REACH-1: the UNPROVED list with reasons)
    RegistryDir: string; // menu-drift: --registry <features dir>
    // library-drift / selftest drift
    Roots: TArray<string>; // --root <dir> repeatable (drift check)
    // v0.45: index manifest (Task 1)
    IndexAll: Boolean; // --all  (index all sections from manifest)
    { --prune / --no-prune: after the walk, drop indexed files under the walked
      roots that no longer exist on disk. DEFAULT ON for a folder walk (a stale
      row silently corrupts every reference-derived output); --no-prune opts out,
      and --prune still forces it for a single-file walk. }
    Prune  : Boolean;
    NoPrune: Boolean;
    // v0.45: index walk filter (Task 4)
    ExcludeGlobs    : TArray<string>; // --exclude <glob> (repeatable)
    IncludeOnlyGlobs: TArray<string>; // --include-only <glob> (repeatable)
    UseIgnore       : Boolean       ; // --use-ignore
    NoSqlMS         : Boolean       ; // --no-sql-ms
    // v0.45: index manifest (Task 7). Track 3 sub-project B Task 2: convert-
    // apply's --only (instance-name allow-list) ALSO reuses this field -- same
    // comma-split parsing, just a different meaning per-command (documented at
    // the call site).
    OnlySections: TArray<string>; // --only <Sec1,Sec2,...>  restrict sections to build | convert-apply instance allow-list
    OnlyTypes   : TArray<string>; // --only-type <T1,T2,...>  convert-apply: every instance of these bare #convert From types (exclusive with --only)
    // v0.45: index manifest (Task 8)
    Jobs: Integer; // --jobs <n>  parallel worker processes (0 = manifest/auto)
    JobsText: string; // the same as written: lint-all refuses what is no number
    // v0.45: index manifest (Task 9) -- DB selection + size guard
    Force32       : Boolean; // --force32  treat this run as 32-bit for size-guard testing
    ForceReparse  : Boolean; // INBOX 2.3: --force-reparse  ignore the incremental up-to-date skip
    // The index MODE axis. Orthogonal to SCAN TYPE (project closure vs folder
    // tree), which is declared by what the target is, not chosen per run.
    //   Rebuild   -- clear every indexed file from the DB, then walk.
    //   Recompile -- update in place. THE DEFAULT, so this field records only
    //                that the flag was given explicitly, which is what makes
    //                `--rebuild --recompile` detectable as a usage error rather
    //                than resolved by a silent precedence rule.
    Rebuild       : Boolean; // --rebuild
    Recompile     : Boolean; // --recompile (explicit; the default either way)
    SizeGuardMB   : Integer; // --size-guard-mb <n>  override manifest sizeGuardMB (0=warn always)
    SizeGuardMBSet: Boolean; // True when --size-guard-mb was explicitly given
    // v0.46: file-size guard (tree-sitter native stack overflow prevention)
    MaxFileKB   : Integer; // --max-file-kb <n>  override default 2048; 0=unlimited; -1=not set
    MaxFileKBSet: Boolean; // True when --max-file-kb was explicitly given
    // v0.47: lifecycle -- when the IDE plugin spawns a long-running server
    // (lsp), it passes --parent-pid <IDE pid> so we self-exit if the IDE dies
    // (belt-and-suspenders alongside the BPL's kill-on-close job object).
    ParentPid: Cardinal; // --parent-pid <n>  (0 = not set)
    // v1.7 Task 1: `lsp --proxy` runs the transparent relay in front of
    // DelphiLSP instead of drag-lint's own LSP server. The two are mutually
    // exclusive by construction -- the relay never opens a database, because
    // in relay form it answers nothing itself.
    LspProxy    : Boolean; // --proxy
    LspDelphiBits: Integer;  // --delphi-lsp-bits <32|64> (0 = not given = 64)
    LspStatsTrend: Boolean;   // lsp-stats --trend
    LspStatsNoRecord: Boolean; // lsp-stats --no-record
    LspDelphiExe: string;  // --delphi-lsp <path>  ('' = resolve from the installed Studio)
    LspNoProjectSettings: Boolean; // --no-project-settings (1.70: the proxy gives DelphiLSP no .delphilsp.json settings)
    LspTraceFile: string;  // --trace <file>       ('' = no trace, the default)
    LspMergeDiagnostics: Boolean; // --merge-diagnostics (merge plan P0; OFF by default)
    LspMergeCompletion : Boolean; // --merge-completion (merge plan A3; OFF by default)
    LspMergeHover      : Boolean; // --merge-hover (merge plan A4; OFF by default)
    LspMergeDefinition : Boolean; // --merge-definition (merge plan A5; OFF by default)
    LspMergeNavigation : Boolean; // --merge-navigation (hierarchy, typeDefinition, highlight, folding; OFF by default)
    LspFullRules       : Boolean; // --full-rules (C1; OFF by default)
    LspNoExceptionFacts: Boolean; // --no-exception-facts (D1, wave 148: the Raises: hover line + exception lens are ON by default)
    LspMergeBudgetMs   : Integer; // --merge-budget-ms <n>
    LspMergeBudgetSet  : Boolean; // False = LSP_MERGE_BUDGET_DEFAULT_MS
    LspTypeFactsOnSave : Boolean; // --typefacts-on-save (2.2 LSPS8; OFF by default)
    LspTypeFactsBudgetMs: Integer; // --typefacts-budget-ms <n>: the budget of one save, 0 = 2000
    ResolveOnly : Boolean; // index --resolve-only: re-derive edges, skip the walk
    StallExitMin: Integer; // index --stall-exit-min: minutes without progress before the run gives up; 0 = warn only
    WaitLibraryMin : Integer; // index --wait-library <minutes>: poll a not-ready platform library, then continue
    RequireLibrary : Boolean; // index --require-library: a not-ready platform library is ERROR, exit 2
    Fresh          : Boolean; // index --all --fresh: rebuild every platform library from scratch into a new file, swapped in on success (1.68 LIBFRESH)
    FreshInto      : string ; // index --all --fresh-into <file>: the --fresh child builds its ONE library section into this file
    FreshSequential: Boolean; // index --all --fresh --sequential: one platform library at a time
    FreshNoKeep    : Boolean; // index --all --fresh --no-keep: delete <db>.before-fresh after a successful swap
    FreshProgressSec: Integer; // index --all --fresh --progress-sec <n>: seconds between progress lines (0 = default 60)
    RuleCacheWarm: string; // index --rule-cache-warm background|wait|off ('' = DRAGLINT_RULE_CACHE_WARM, else wait)
    WarmDetached : Boolean; // warm-rule-cache --detached: spawned by an index run, no console
    // v0.47: ghost-check -- compile the project with one unit's content replaced
    // by an unsaved buffer, with a guaranteed restore. Track 3 sub-project B
    // Task 2: convert-apply's --unit (the .pas being converted) ALSO reuses
    // this field (same non-document-command routing as ghost-check).
    GhostUnit  : string; // --unit <real .pas to overlay | convert-apply target .pas>
    ConvertUnits: TArray<string>; // every --unit in order (convert-apply batch mode, C13 b2); GhostUnit is the last
    GhostBuffer: string; // --buffer <temp file holding the buffer>
    FromStdIn  : Boolean; // verify-edit --stdin (v210 TAILS21B: was read with FindCmdLineSwitch from the process command line)
    // AutoDocument (whole-unit batch): --unit <file.pas> for the `document`
    // command means "document every public decl in this unit". It shares the
    // --unit flag with ghost-check's GhostUnit, so it is parsed into a DISTINCT
    // field ONLY when Command='document' to avoid the ghost-check collision.
    DocUnit    : string; // document --unit <file.pas>
    { 152b DOCU2: '<first>, <second>' when `document` got --unit twice with
      DIFFERENT values. DocUnit holds one file, so the earlier one used to be
      dropped in silence; Run refuses the command line instead (exit 2). }
    DocUnitConflict: string;
    // AutoDocument (batch scope): --stubs flips the facts-only default. Off
    // (default) documents only facts-backed / already-documented decls; on keeps
    // the pure all-TODO create too (opt-in TODO stubs). Consumed by document /
    // document --project / document-all via TDocBatchOptions.Stubs.
    DocStubs   : Boolean; // document [...] --stubs
    // AutoDocument Phase 3 T2: --strip removes engine-owned doc output
    // (AUTO_MARK tags + AUTO_BEGIN..AUTO_END regions) instead of generating
    // it. Mutually exclusive with --stubs (rejected, exit 2). Consumed by
    // document / document --unit / --project / document-all via
    // TDocBatchOptions.Strip, and by document --qname directly via
    // TDocStripper.StripSymbolRegion.
    DocStrip   : Boolean; // document [...] --strip
    // AutoDocument (ADF T4): the <seealso> doc-source (related symbols from the
    // call graph + siblings). ON BY DEFAULT since the Phase C doc pass; use
    // --no-seealso to suppress it. Consumed by document --qname / --unit /
    // --project / document-all via TDocBatchOptions.IncludeSeeAlso (and
    // BuildFor's AIncludeSeeAlso). --seealso is still accepted, and is now a
    // no-op that restates the default rather than an error.
    DocSeeAlso : Boolean; // document [...] --no-seealso to turn OFF
    // AutoDocument (ADF T5): --since opts in the <since> doc-source (git commit
    // date of the decl line). Off by default; git is spawned ONLY when set.
    // DocBaseDir is the repo root for the git lookup ('' -> the file's own dir).
    // Consumed by document --qname / --unit / --project / document-all via
    // TDocBatchOptions.IncludeSince / BaseDir (and BuildFor's AIncludeSince / ABaseDir).
    DocSince   : Boolean; // document [...] --since
    DocBaseDir : string ; // document [...] --base-dir <repoRoot>
    // 2026-09-23: --migrate-pure lets `document` regenerate a stored legacy
    // `Pure` fact line (purity v1). Off by default: a block whose ONLY
    // difference from a fresh render is that line is left byte-identical, per
    // the owner's deferral of the purity migration to one explicit run.
    // Consumed by DoDocument / DoDocumentAll via TSharedFacts.MigrateLegacyPure.
    DocMigratePure: Boolean; // document [...] --migrate-pure
    DocCheckExamples: Boolean; // document [...] --check-examples (2.9, DRagLint.CLI.DocExamples)
    DocDescribeBundle: string; // v220 AIDESC3: document --qname X --describe-in-remarks <bundle> (DRagLint.Ai.Remarks)
    // doc-forget (2026-09-23): the project-tag reaping command. --project <Name>
    // is shared with the other verbs' ProjectPath field (the verb reads it as a
    // TAG name, not a path); these four are its own.
    DocForgetScope   : string ; // doc-forget --scope <file.pas|dir>
    DocForgetRename  : string ; // doc-forget --rename OLD=NEW
    DocForgetList    : Boolean; // doc-forget --list-tags
    DocForgetUntagged: Boolean; // doc-forget --untagged
    // ADP1 T2: --include-accessors disables the batch modes' trivial-property-
    // accessor skip filter for this run (document --unit/--project/-all only;
    // document --qname is never filtered). Off by default (filter ON).
    // Consumed via TDocBatchOptions.IncludeAccessors.
    DocIncludeAccessors: Boolean; // document [...] --include-accessors
    // 2.2 DOCREFRESH: --only-stale refreshes existing managed facts blocks in place and writes nothing
    // else (TDocBatchOptions.OnlyStale). Batch forms only (--unit / --project / document-all).
    DocOnlyStale: Boolean; // document [...] --only-stale
    // ADP1: --reindex (CLI equivalent of IDE menu self-freshening) self-brackets
    // document --project --apply with index: index -> document --apply -> index.
    // INCREMENTAL index auto-detects stale/absent, reindex after document fixes
    // the stale-index-after-document trap (line-shift after --apply).
    DocReindex: Boolean; // document [...] --reindex
    // v0.48: multi-overlay -- a manifest with one 'realpath<TAB>bufferpath' per
    // line, so ALL unsaved units are overlaid for a single compile.
    GhostOverlays: string; // --overlays <manifest>
    // v0.57: text-constant search (Tasks 3-8)
    TextQuery    : string ; // --text "<phrase>"
    ScmQuery     : string ; // query --scm "<tree-sitter query>" | @<file>
    ScmPattern   : string ; // query --pattern <named query>
    ConceptQuery : string ; // --concept "<words>" (xj-5 concept search)
    TextAnyOrder : Boolean; // --any-order
    TextSubstring: Boolean; // --substring
    NearQName    : string ; // query --text --near <QName> (call-graph neighbourhood filter)
    HopsRaw      : string ; // --hops N ('' = default 2; 1..3 accepted)
    HopsUses     : Boolean; // --hops-uses: unit-uses edges join the neighbourhood
    NearBoost    : Boolean; // --near-boost: keep every row, neighbourhood first
    TextSource   : string ; // --source pas|dfm|sql ('' = all)
    { `query --text --kind` reuses the EXISTING Kind field rather than adding a
      second one. --kind is parsed unconditionally further up this chain, so a
      second branch for it would be unreachable dead code -- the same shape as
      the document/ghost-check --unit collision noted above. The two senses are
      disjoint by subcommand: `query find --kind property` means a SYMBOL kind,
      `query --text --kind comment` means a string_literals row kind. }
    // v0.64: lint-all progress
    Quiet : Boolean; // --quiet  suppress per-file progress to stderr
    // Task 5: lint-all ownership scope. --lint-third-party restores the pre-
    // Task-5 behaviour (every indexed .pas file, vendored code included).
    LintThirdParty: Boolean;
    // 2.10 LEGACY300: lint-all --own-root <folder> (repeatable): more folders that hold the project's own code.
    OwnRoots: TArray<string>;
    // 2.10 LEGACY300: lint-all --no-tips: no advice line at the end of a report with very many findings.
    NoTips: Boolean;
    // 1.52 BUDGET (D9): lint / lint-all --no-budget -- no rule is skipped for exceeding rule_time_budget_ms.
    NoBudget: Boolean;
    // 2.4 META24: lint / lint-all --notices-file <path> (run notices as a JSON array, written even when empty) and
    // --notices-in-findings (the 2.3 shape: notice rows inside the findings array; to be removed in a later release).
    NoticesFile: string;
    NoticesInFindings: Boolean;
    // lint-all --shared-db <db> (repeatable): other project indexes whose findings
    // count as evidence for a closure-dependent review marker on a shared unit.
    SharedDbs: TArray<string>;
    // lint-all --companion-db <db> (repeatable, 2.10): indexes that hold more heirs of the project's types (speculative-generality).
    CompanionDbs: TArray<string>;
    // The same scope question for `document --project`, which WRITES rather
    // than reports and so needs it more: without it a YADF run put its only two
    // edits into the vendored DelphiAST checkout. Separate flag from
    // --lint-third-party because opting into reporting on vendored code is a far
    // smaller decision than opting into rewriting it.
    DocumentThirdParty: Boolean;
    // PP-Task-3: dump-pp-eval diagnostic verb (the {$IF expr} evaluator)
    PpExpr    : string        ; // --expr "<E>"        the compile-time expression to evaluate
    PpDefines : TArray<string>; // --define <SYM>      repeatable defined symbols (lowercased on use)
    PpNumeric : TArray<string>; // --numeric <K=V>     repeatable numeric defines (K=V, K lowercased on use)
    // PP-Task-6: preprocess-file include handling
    PpIncludeMode: string     ; // --include-mode <off|defines-only>  ('' => default 'off')
    PpNoNearSearch: Boolean   ; // --no-near-search  (v1.2.1 #2) strict BaseDir-only include resolution
    PpTolerances : Boolean    ; // --tolerances  (v1.2.1 #5) opt-in dcc-tolerance ';' replacement pass
    PpIncludeSites: Boolean  ; // --include-sites (N-06) preprocess-file prints the active include sites instead of the source
    // PP-Task-7: pp-profile define-profile resolver diagnostic verb
    PpDproj      : string     ; // --dproj <file.dproj>  the project whose config defines to resolve
    // PP-Task-9: index-time preprocessing. Preprocessing is ON by default in the
    // index AND lint verbs (per-config conditional resolution before parsing); --no-preprocess
    // reverts to the prior raw all-branch behaviour.
    NoPreprocess : Boolean    ; // --no-preprocess  disable the in-process directive preprocessor for this index run
    BuildConfig  : string     ; // --build-config <name>  index: parse a PROJECT against this build config instead of its ACTIVE one ('' = the .dproj's Config marker)
    // Task 5: create-enum-helper CLI verb (--qname reuses QName; --db/--apply/
    // --no-backup/--json already shared). EnumMethodsStr is the raw --methods
    // CSV ('' = default all 6, parsed by DoCreateEnumHelper); EnumToString is
    // the raw --tostring value ('' -> tsmRtti default, else 'rtti'|'case').
    EnumMethodsStr: string; // --methods tobyte,frombyte,...
    EnumToString  : string; // --tostring rtti|case
    // Track 3 Batch 1 (Task 1): proptree deep-property enumerator. Depth reuses
    // Depth (--depth; proptree / convert-scaffold resolve --depth > the --rules
    // book's #depth > 5 in ResolveTreeDepth). ToPersistent defaults ON (stop the ancestor climb at
    // TPersistent/TObject); --no-to-persistent turns it OFF.
    ToPersistent  : Boolean; // proptree: stop ancestor climb at TPersistent/TObject (default True)
    RefsAsLeaves  : Boolean; // proptree: TComponent-typed props are reference leaves, not expanded (default False)
    ExactOnly     : Boolean; // query: --exact, suppress the fuzzy fallback (INBOX 2.4)
    // proptree write-back is AUTOMATIC by default: the resolving index is opened
    // WRITABLE so a type recovered by the lazy ancestry-bridge is memoized back
    // onto the property row (next query is a plain hit; self-limiting -- once
    // written it never re-fires). --no-write-back forces a read-only (query_only)
    // open that never mutates the DB. A writable open that fails falls back to
    // read-only automatically (resolution still works; memoization skipped).
    NoWriteBack   : Boolean; // proptree: force read-only, no memoization (default False = auto write-back)
    // proptree/2 (Task 2, R2): --min-visibility published|public filters emitted
    // leaves by EFFECTIVE (most-derived) visibility. '' (default/unset) = emit
    // ALL leaves, exactly as proptree/1 did (back-compat).
    MinVisibility : string ; // proptree: --min-visibility published|public ('' = all, back-compat)
    // Track 3 Batch 1 (Task 2): convert-validate. RulesFile is the --rules path
    // (the reFind-superset DSL file). PrintParsed dumps the parsed rules (parse-
    // only diagnostics). --from/--to reuse CallFrom/RenameTo (the From/To types).
    RulesFile     : string ; // --rules <file>  (conversion-rules DSL)
    CastLibFile   : string ; // --castlib <file>  (class + enum cast library)
    GlyphStitch   : Boolean; // --glyph-stitch (convert-apply, convert-validate): realise G-links, N reader check; OFF = refusal
    NoWarnUnlinked: Boolean; // --no-warn-unlinked  (convert-apply: keep the unlinked count, drop the warnings)
    NoReconcileUses: Boolean; // --no-reconcile-uses (convert-apply, C9: the 1.26.6 unit rules exactly)
    NoReindex     : Boolean; // --no-reindex (convert-apply, C9: do not refresh the unit's project DB after --apply)
    UnitProgress  : Boolean; // --progress (convert-apply, 1.33.0 G1: one stderr JSON line per finished unit)
    RaiseEncoding : TArray<string>; // --raise-encoding "<path>=utf8-bom" (convert-apply, 1.34.1 E2; repeatable)
    OldPlatformDbs: TArray<string>; // --old-platform-db <file> (convert-apply, 1.43 ENUMMAP; repeatable)
    PrintParsed   : Boolean; // --print-parsed  (dump parsed rule count + lines)
    // Track 3 Batch 2a-i (Task 8): convert-reemit HIDDEN test verb. FromBlockFile
    // is the --from-block path (one F DFM `object` block, verbatim text).
    FromBlockFile : string ; // --from-block <file>  (F DFM object block file)
    // proptree assignability engine (Task 5): convert-scaffold --surface
    // dfm|pas picks the TARGET (To-side) visibility bar for auto-'#link'
    // matching. '' (default/unset) -> DoConvertScaffold applies 'dfm'.
    Surface       : string ; // convert-scaffold: --surface dfm|pas ('' = default 'dfm')
    OnlyUsed      : Boolean; // convert-scaffold: --only-used (rules only for what the project uses)
    AllPaths      : Boolean; // convert-scaffold: --all-paths (walk into Parent, HostDockSite, Canvas, ActionLink too)
    // shared-unit (dl:shared marker). The unit is --in and the write switch is
    // --apply -- both already parsed into InFile/Apply, so this command adds one
    // field, not three. A second field for a flag that already exists is how two
    // switches with the same name end up meaning different things.
    AddProjectNames: TArray<string>; // shared-unit: --add-project <ProjectName>
    // glyph-vacuum: --append merges this run into an existing --output (rows keyed
    // on dfm_path+object_path+property, images keyed on sha) instead of replacing it.
    AppendOut     : Boolean; // glyph-vacuum: --append
    // compare (charts step 1): the old-side sources and the actions. --in/--file, --line,
    // --project, --target, --format, --output, --open and --db are the existing fields.
    CompareOld    : string ; // --old <report|csv|.dot|bundle dir>
    CompareNew    : string ; // --new <same kinds> (two saved outputs; no rerun)
    CompareOldDb  : string ; // --old-db <old.sqlite> (S4)
    CompareCommand: string ; // --command "<id> -Target ... -Project ..."
    Question      : string ; // --question <id>  (with --target; builds the command)
    CompareAuto   : Boolean; // --auto  (old side = newest auto snapshot; with --save writes one)
    CompareSave   : Boolean; // --save
    CompareShow   : string ; // --show <report|csv|bundle> (F4)
    UpdateDoc     : Boolean; // --update-doc (with --in/--line)
    SnapshotDir   : string ; // --snapshot-dir <dir>
    CompareOutRoot: string ; // --out-root <dir>  (compare: where the rerun's per-run bundle folder is made; '' = %TEMP%\drag-lint-reports)
    // 1.52 FRAME F2: flags of the verbs check-init, repo, explain and rules disable / enable.
    // The verb itself lives in its own unit (DRagLint.CLI.CheckInit / .Repo / .Explain / .RuleScope);
    // --in/--file (InFile), --line (RefLine), --rule, --project, --config, --connection (FbConnection),
    // --output, --rules-dir, --json and --format are the existing fields.
    At          : string ; // --at <file>:<line>[:<col>]  (check-init target by position)
    HbExplain   : Boolean; // --explain  (check-init: roots and reasons in the answer)
    MaxRoutines : Integer; // --max-routines N  (check-init budget; 0 = absent / the verb's default, -1 = not a number)
    MaxSeconds  : string ; // --max-seconds S  (check-init wall-clock cap, v152 HBFIX; '' = absent, validated by the verb)
    RepoPath    : string ; // --repo <file.dlrepo>  (repo verbs; '' = derived from --project)
    Replace     : Boolean; // --replace  (repo import-fb / restore)
    RuleScope   : string ; // --scope line|unit|project  (rules disable / enable only; other verbs keep DocForgetScope)
    Reason      : string ; // --reason "<text>"  (rules disable: stored beside the entry)
    // 1.56 W2FRAME (tranche 2): flags whose readers live in their own units.
    ChangedSince: string ; // --changed-since <rev>  (lint-all: only findings on lines changed since the revision; DRagLint.CLI.ChangedSince, lane VCS-1; '' = absent)
    Place       : string ; // --place <list>  (query --name / --text, find-unit: the places to answer from; DRagLint.Query.PlaceRows, lane TS-N; '' = every place)
    Team        : TTeamExportOptions; // team-export: --revision --branch --commit-time --author --no-messages (DRagLint.CLI.TeamExport)
    PrBase      : string ; // --base <rev>  (pr-report: the revision the change is measured against)
    PrPrevious  : string ; // --previous <bundle.zip>  (pr-report: the team-export bundle of the base revision; '' = none)
    PrMinCoverage: string ; // --min-new-coverage <pct>  (pr-report: the least coverage of the changed lines; '' = not checked)
    // refactor-preview (2.1 F01)
    PreviewJson : Boolean; // --preview-json  (refactor verbs: print refactor-preview/1, write nothing; DRagLint.Refactor.Preview)
    // create-overload (2.1 F15)
    CoSignature : string ; // create-overload --signature <param list> (the new overload's parameters; '' = none)
    CoSigGiven  : Boolean; // create-overload: --signature was on the command line
    CoBodyArgs  : string ; // create-overload --body-args <a,b> (one value per OLD parameter; empty entry = the new parameter of the same name)
  end; // record

  /// <summary>The post-apply refresh of the unit's project index (C9,
  /// apply/1 uses_reindex).</summary>
  /// <remarks>
  /// Status: 'done', 'skipped' (Reason says why: no single project
  /// DB holds the unit, nothing was written), 'failed' (the child index
  /// run's exit code is in Reason), 'dry-run' (Db / Project name what --apply
  /// would refresh) or 'off' (--no-reindex / --no-reconcile-uses). Ms is the
  /// child run's wall time.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.Common.pas) ?, DRagLint.CLI.Common.ReindexOwnerProject (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.WaitForReindexChild (DRagLint.CLI.Common.pas) ?, DRagLint.CLI.ConvertApply.ReindexPreview (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.StaleReindex.RunRefresh (DRagLint.CLI.StaleReindex.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.CLI.Common, DRagLint.CLI.ConvertApply, DRagLint.CLI.ConvertApplyJson, DRagLint.CLI.StaleReindex</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesReindex = record
    Status : string;
    Db     : string;
    Project: string;
    Reason : string;
    Ms     : Int64;
    LibraryDbs: TArray<string>; { v210 TAILS21B: every --library-db the verb received, forwarded to the child index }
    LimitS : Integer; { how long the child may run: REINDEX_LIMIT_DEFAULT, REINDEX_LIMIT_NONE, else whole seconds }
    OnBeat : TProc<Int64>; { called about every 10 s while the child runs, with the seconds since its start; nil = nobody waits }
    TimedOut: Boolean; { the child reached its limit and was terminated; what it had stored stays }
    Remains: string; { with TimedOut: ReindexRemains of the index }
  end;

{ Declared up here because the MANIFEST index path uses them well before the
  single-root one does, and that is the path tools\reindex-all.ps1 drives. }
const RESOLVER_FP_KEY = 'resolver_fingerprint';
  /// <summary>TUsesReindex.LimitS: 10 minutes.</summary>
  REINDEX_LIMIT_DEFAULT = 0;
  /// <summary>TUsesReindex.LimitS: the child may take as long as it needs.</summary>
  REINDEX_LIMIT_NONE = -1;

{ The database's own statement of what it IS -- see the long comment at the
  writers further down. Hoisted up here with RESOLVER_FP_KEY because
  NoteIndexFreshnessOnce, immediately below, reads it to decide which repair
  command a staleness note may honestly advise. }
const
  SCAN_TYPE_KEY     = 'scan_type';
  SCAN_TYPE_PROJECT = 'project';
  SCAN_TYPE_LIBRARY = 'library';
  { How many rows a PROJECT scan found outside its own compile closure. Written
    by DoIndex, read by the freshness note below so the advice it gives can be
    honest: `index --project` never visits a non-member, so for those rows the
    note's own remedy cannot work and only --rebuild can. Absent/'' means
    "unknown" (a DB written before this existed), which reads as zero. }
  OUT_OF_CLOSURE_KEY = 'out_of_closure_count';

  { <db>.rule-cache-warm.pid: the pid of the background warm of that database. }
  RULE_CACHE_WARM_MARKER_SUFFIX = '.rule-cache-warm.pid';

/// <summary>Writes one whole stdout document -- a JSON document (proptree,
/// convert-apply / convert-reemit, info, query / outline --json, sql) or a text
/// document (proptree's tree, convert-scaffold's book) -- with the same bytes as
/// Write(Output, ADoc), after every pending STDERR byte (engine 1.20.6, T2i).</summary>
/// <param name="ADoc">The complete document, line breaks included. Converted to
/// stdout's code page by the RTL exactly as Write/Writeln would convert it.</param>
/// <remarks>
/// Output and ErrOutput are Text files whose Writeln does NOT flush
/// when the handle is a file or a pipe -- only a console flushes per line -- so
/// before this, a stderr note (even the "(loaded defaults ...)" banner) sat in
/// its 128-byte buffer and reached a merged pipe (the editor runs the engine
/// with stdout and stderr on ONE pipe) AFTER, or split around, the document;
/// and the document itself went out in 128-byte WriteFile calls, which is what
/// made a 37 MB proptree take minutes. Order here: flush ErrOutput, flush
/// Output, write ADoc through a buffer swapped in for the call, flush, restore
/// Output's own 128-byte buffer. The buffer is 1 MiB for a file or a pipe (one
/// write for most documents) and 32 KiB when stdout is a console
/// (GetFileType = FILE_TYPE_CHAR), so no single console WriteFile exceeds 32
/// KiB. Nothing else writes to either stream in between (single-threaded;
/// proptree's progress lines are only emitted while the tree builds).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Convert.DoConvertReemit (DRagLint.CLI.Convert.pas) ?, DRagLint.CLI.ConvertApply.DoConvertApply (DRagLint.CLI.ConvertApply.pas) ?, DRagLint.CLI.ConvertApply.DoConvertApply.EmitBatchJson (DRagLint.CLI.ConvertApply.pas) ?, DRagLint.CLI.Graph.WriteGraphify (DRagLint.CLI.Graph.pas), DRagLint.CLI.GraphInteractive.WriteInteractiveGraph (DRagLint.CLI.GraphInteractive.pas) (+4 more)</para>
/// <para>Calls: DRagLint.CLI.Common.WriteStdoutDocument/1, pEmit</para>
/// <para>Overload 1 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.CLI.Common.WriteStdoutDocument"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure WriteStdoutDocument(const ADoc: string); overload;

/// <summary>A JSON document with one large array, as a source that formats the rows of that array one at a time.</summary>
/// <param name="AEnvelope">The document (or the array itself) without the rows; only read during this call.</param>
/// <param name="AArray">The empty array the rows belong to: AEnvelope or a value inside it. Left changed (it
/// holds a place mark); free the envelope afterwards.</param>
/// <param name="ALevel">How deep one row sits in the document: 1 = AEnvelope is the array, 2 = a member of it.</param>
/// <param name="ACount">Number of rows.</param>
/// <param name="ARow">Makes row 0 .. ACount - 1; the source frees it. Called again when the source runs again.</param>
/// <returns>A source with the bytes AEnvelope.Format(2) has when the rows are in AArray.</returns>
/// <remarks>
/// The whole document is never one string and the rows are never all JSON objects at once: one string breaks
/// past 2^30 characters. Pinned by DLTester area v1691outstream.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Convert.DoPropTree (DRagLint.CLI.Convert.pas), DRagLint.CLI.QueryVerbs.SymbolsJsonSource (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.JsonFile.JsonDocText, MakeRow, pEmit, Pos, StringOfChar, System.JSON.TJSONArray.Add/1, System.SysUtils.Exception.Create/1, System.SysUtils.TGUIDHelper.NewGuid, System.SysUtils.TStringHelper.Replace/2</para>
/// <seealso cref="DRagLint.Core.JsonFile.JsonDocText"/>
/// <seealso cref="System.JSON.TJSONArray.Add"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.TGUIDHelper.NewGuid"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function JsonRowsSource(AEnvelope: TJSONValue; AArray: TJSONArray; ALevel, ACount: Integer;
  const ARow: TFunc<Integer, TJSONValue>): TTextSource;

/// <summary>ASource with one line break at its end, as Writeln ends a document.</summary>
/// <param name="ASource">The document.</param>
/// <returns>The longer source.</returns>
function WithLineEnd(const ASource: TTextSource): TTextSource;

/// <summary>WriteStdoutDocument for a document of any size: same bytes and the same stream order, written block by
/// block (EmitInBlocks), so it is never one string.</summary>
/// <param name="ASource">The complete document, line breaks included; run once.</param>
/// <exception cref="EInOutError">stdout cannot take the bytes (closed reader, full disk); the run then ends with a
/// non-zero exit code, which is what marks the bytes already written as incomplete.</exception>
procedure WriteStdoutDocument(const ASource: TTextSource); overload;

/// <summary>The version limb of a stored fingerprint whose FIRST limb is `&lt;APrefix&gt;&lt;ver&gt;`, or ''.</summary>
/// <param name="AFingerprint">The stored stamp, e.g. `v=1.39.0-alpha;...`.</param>
/// <param name="APrefix">`v=` (indexer) or `r=` (resolver).</param>
/// <returns>The version text, or '' when the stamp is absent or not in that form.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.ResolverVersionOfFingerprint (DRagLint.CLI.Common.pas), DRagLint.CLI.IndexRun.ExtractorVersionOfFingerprint (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.StaleReindex.ProbeProjectIndex (DRagLint.CLI.StaleReindex.pas)</para>
/// <para>Calls: Copy, Pos</para>
/// <para>Returns: ''; if SemiPos &gt; 0 then Copy(Rest, 1, SemiPos - 1)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FingerprintVersionLimb(const AFingerprint, APrefix: string): string;

/// <summary>The `r=` limb of a stored resolver fingerprint (`r=&lt;ver&gt;;schema=N`), or ''.</summary>
/// <param name="AFingerprint">The stored resolver fingerprint.</param>
/// <returns>The resolver version, or ''.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.NoteIndexFreshnessOnce (DRagLint.CLI.Common.pas), DRagLint.CLI.ConvertApply.ResolverRefusal (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.IndexRun.RefuseIfEngineOlderThanDb (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.ComputeInfoIndexVerdict (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.FingerprintVersionLimb</para>
/// <para>Returns: FingerprintVersionLimb(AFingerprint, RESOLVER_LIMB_PREFIX)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.CLI.Common.FingerprintVersionLimb"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolverVersionOfFingerprint(const AFingerprint: string): string;

/// <summary>Adds the staleness fact of ADbPath (`stale`, `stale_files`) to an index-reading verb's JSON envelope (ENG-3).</summary>
/// <param name="AObj">The envelope; nil is ignored.</param>
/// <param name="ADbPath">The index the answer came from.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoButterfly (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoCallGraph (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoReverseCallTree (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.Flow.Answer (DRagLint.CLI.Flow.pas), DRagLint.CLI.Schema.DoSchema (DRagLint.CLI.Schema.pas) (+2 more)</para>
/// <para>Calls: Default, DRagLint.CLI.Common.AddLibraryPendingNotes, DRagLint.Index.Freshness.ProbeIndexFreshness, DRagLint.Storage.SQLite.TSQLiteSymbolStore.OpenReadable, System.JSON.TJSONBool.Create, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.SysUtils.ExpandFileName, System.SysUtils.SameText/2</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.AddLibraryPendingNotes"/>
/// <seealso cref="DRagLint.Index.Freshness.ProbeIndexFreshness"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.OpenReadable"/>
/// <seealso cref="System.JSON.TJSONBool.Create"/>
/// <seealso cref="System.JSON.TJSONNumber.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AddStalenessPairs(const AObj: TJSONObject; const ADbPath: string);

/// <summary>The command that refreshes AStore, shaped by the database's own scan type: the project-file form for a PROJECT database, the folder form for a library.</summary>
/// <param name="AStore">The open index.</param>
/// <param name="ADbPath">Its path, as printed in the command.</param>
/// <param name="AResolveOnly">True: the cheap re-derive (`--resolve-only`), False: the re-parse.</param>
/// <returns>The command line to advise.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.AddLibraryPendingNotes (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.NoteIndexFreshnessOnce (DRagLint.CLI.Common.pas), DRagLint.CLI.ConvertApply.ResolverRefusal (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.IndexRun.FinishLibraryResolve (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.ComputeInfoIndexVerdict (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: DRagLint.CLI.RenewHint.RenewIndexArgs</para>
/// <para>Returns: RenewIndexArgs(ADbPath, AStore, if AResolveOnly then ' --resolve-only' else '')</para>
/// <seealso cref="DRagLint.CLI.RenewHint.RenewIndexArgs"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IndexRemedyFor(const AStore: ISymbolStore; const ADbPath: string; AResolveOnly: Boolean): string;

const
  /// <summary>schema_meta key: the files the last scoped `index` run LEFT OUT for --max-file-kb, one
  /// 'size_kb|limit_kb|path' line each ('' = none). Written by DoIndex, read by OversizeSkippedNote and
  /// OversizeSkippedFor (GH #26, 1.66).</summary>
  OVERSIZE_SKIPPED_META_KEY = 'oversize_skipped';

/// <summary>A one-line stderr note when AStore's last index run skipped files for size (GH #26).</summary>
/// <param name="AStore">The open index; nil answers ''.</param>
/// <returns>'' when nothing was skipped; else "note: N unit(s) were NOT indexed ... e.g. <file>" naming --max-file-kb.</returns>
/// <remarks>
/// For answers that came back EMPTY (query --name, find-callers on an unknown name): the symbol may live in
/// a skipped unit. Read-only, one keyed schema_meta lookup.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.OversizeSkippedLines, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Split/2</para>
/// <seealso cref="DRagLint.CLI.Common.OversizeSkippedLines"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OversizeSkippedNote(const AStore: ISymbolStore): string;

/// <summary>Why AFile is not in AStore when the last index run skipped it for size (GH #26).</summary>
/// <param name="AStore">The open index; nil answers ''.</param>
/// <param name="AFile">The file asked about, full or relative to the working directory.</param>
/// <returns>'' when AFile is not among the size-skipped files; else a sentence naming its size, the limit and --max-file-kb.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoOutline (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.OversizeSkippedLines, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Split/2</para>
/// <para>Returns: ''</para>
/// <seealso cref="DRagLint.CLI.Common.OversizeSkippedLines"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OversizeSkippedFor(const AStore: ISymbolStore; const AFile: string): string;

/// <summary>Opens ADbPath READ-ONLY for a query verb and validates its schema without any DDL; prints the once-per-process freshness notes.</summary>
/// <param name="ADbPath">The index to open.</param>
/// <param name="AOk">False when the schema is behind (the caller exits nonzero).</param>
/// <param name="AQuiet">True: no schema-behind line (a caller that only sharpens an analysis).</param>
/// <returns>The store; never nil on a successful open -- check AOk.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoAmbiguousCalls (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoButterfly (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoCallGraph (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoCallPath (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoDumpCallEdges (DRagLint.CLI.CallGraph.pas) (+110 more)</para>
/// <para>Calls: DRagLint.CLI.Common.NoteIndexFreshnessOnce, DRagLint.CLI.Common.NoteIndexIncompleteOnce, DRagLint.CLI.Common.NoteIndexRunInProgressOnce, DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent, DRagLint.Storage.Schema.IsSchemaReadable, DRagLint.Storage.Schema.SchemaUnreadableReason, DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create, System.SysUtils.Format/2, Writeln</para>
/// <para>Returns: TSQLiteSymbolStore.Create(ADbPath, True)</para>
/// <para>Owns returned: new (caller owns)</para>
/// <para>Mutates: AOk (out)</para>
/// <seealso cref="DRagLint.CLI.Common.NoteIndexFreshnessOnce"/>
/// <seealso cref="DRagLint.CLI.Common.NoteIndexIncompleteOnce"/>
/// <seealso cref="DRagLint.CLI.Common.NoteIndexRunInProgressOnce"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent"/>
/// <seealso cref="DRagLint.Storage.Schema.IsSchemaReadable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OpenReadOnlyStore(const ADbPath: string; out AOk: Boolean; AQuiet: Boolean = False): ISymbolStore;

var
  /// <summary>2.2 LSPS7P: --dl-only of the current run. ParseArgs sets it (False on every parse, so an in-process
  /// host's next run starts clean); OpenReadOnlyStore then hides every lsp edge from the store's readers.</summary>
  GDlOnlyRead: Boolean = False;  // dl:ok mutable-global-variable@9537 -- REVIEWED 2026-12-21 LSPS7P: the run's --dl-only reaches OpenReadOnlyStore (100+ callers) without a parameter on each; one writer (ParseArgs), reset on every parse so an in-process host never carries it

/// <summary>Takes `&lt;db&gt;.indexing.lock` for ADbPath: one index run per database, refused at the start (Gitea drag-lint#17).</summary>
/// <param name="ADbPath">The database an index run writes.</param>
/// <param name="AQuiet">True: no refusal line.</param>
/// <param name="AVerb">The verb named in the refusal.</param>
/// <returns>True when this process holds the lock (also when it already did).</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Held until ReleaseIndexLock or process exit; the OS releases it however the process dies.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Format.DoPurgeLocals (DRagLint.CLI.Format.pas), DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LibraryFresh.RunLibraryFresh (DRagLint.CLI.LibraryFresh.pas) (+2 more)</para>
/// <para>Calls: CreateFile, DRagLint.CLI.Common.StopStaleWarm, DRagLint.Lint.RuleCache.TRuleCache.SweepStaleTmp, GetLastError, PChar, Sleep, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.SysUtils.Format/2, System.SysUtils.LowerCase/1, System.SysUtils.SysErrorMessage, Writeln</para>
/// <para>Returns: False; True</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 42 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.StopStaleWarm"/>
/// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.SweepStaleTmp"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AcquireIndexLock(const ADbPath: string; AQuiet: Boolean = False; const AVerb: string = 'index'): Boolean;

/// <summary>Gives back the lock AcquireIndexLock took for ADbPath; a no-op when this process holds none.</summary>
/// <param name="ADbPath">The database whose lock is released.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.ReleaseFailedSection (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LibraryFresh.RunLibraryFresh (DRagLint.CLI.LibraryFresh.pas)</para>
/// <para>Calls: CloseHandle, System.Generics.Collections.TDictionary.Remove, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.Generics.Collections.TDictionary.Remove"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReleaseIndexLock(const ADbPath: string);

/// <summary>Ends one CLI run inside a longer-lived process: gives back every index lock this process
/// still holds and forgets the once-per-run stderr notes (index freshness, run in progress, incomplete).</summary>
/// <remarks>
/// 1.66 INPROC. A CLI process gets this for free from its exit; an in-process host (DLTester,
/// the IDE / MCP hosts) calls DRagLint.CLI.Run many times in one process, so without it the second
/// call found `&lt;db&gt;.indexing.lock` still held and printed no note the first call had printed.
/// Called by DRagLint.CLI.Run after every command. Not thread-safe: one Run at a time.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunAndCleanUp (DRagLint.CLI.pas)</para>
/// <para>Calls: CloseHandle, Default, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator, System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext</para>
/// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure EndCliRunState;

/// <summary>True when there is no database to open, having said why on STDERR (B-21); every caller exits 2 on True.</summary>
/// <param name="ADbPath">The resolved database, '' when none.</param>
/// <param name="AVerb">The verb named in the message.</param>
/// <returns>True when the caller must stop.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Graph.DoArchDiagram (DRagLint.CLI.Graph.pas), DRagLint.CLI.LintRun.DoUnwith (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.ChangeSignatureRequestOf (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoBenchContext (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas) (+22 more)</para>
/// <para>Calls: Writeln</para>
/// <para>Returns: ADbPath = ''</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NoDbResolved(const ADbPath, AVerb: string): Boolean;

/// <summary>Refuses a run whose EXPLICIT --db list names a file that does not
/// exist. Every missing path is reported -- ordinal, path, repair command -- on
/// stderr; the caller must Exit(2) on False.</summary>
/// <param name="AArgs">Parsed args. ONLY DbPaths (the explicit list) is read.</param>
/// <param name="AVerb">Verb name for the message prefix, e.g. 'proptree'.</param>
/// <returns>True when the run may proceed: no --db was given, or all exist.</returns>
/// <remarks>
/// <para>NoDbResolved's sibling: that one says WHY there is no database, this
/// says WHICH named database is not there.</para>
///
/// <para>WHY IT READS AArgs.DbPaths AND NOT THE RESOLVED LIST. DbPaths is
/// non-empty iff the user typed --db. A manifest-resolved run leaves it empty,
/// and those are already filtered by TDbSelect.Resolve(ARequireExists=True), so
/// manifest runs cannot reach this check -- by construction, not by care.</para>
///
/// <para>WHY STDERR. stdout is the DOCUMENT under --format json|sarif, and an
/// error printed there corrupts what a consumer parses. Exit 2 is the
/// machine-readable signal; the prose is for a human, who sees both streams.</para>
///
/// <para>WHY EVERY MISSING PATH AND NOT THE FIRST. Two typos should cost one run,
/// not two.</para>
///
/// <para>The defect this closes: verbs did `if not TFile.Exists(Db) then
/// Continue`, answering from the databases that happened to exist and exiting 0.
/// `convert-scaffold --db app --db lib-typo` drafted rules from a corpus smaller
/// than the operator named, convert-validate then passed them, and convert-apply
/// rewrote a form on that basis -- each step reporting success.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoButterfly (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoReverseCallTree (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.Convert.DoConvertReemit (DRagLint.CLI.Convert.pas), DRagLint.CLI.Convert.DoConvertScaffold (DRagLint.CLI.Convert.pas), DRagLint.CLI.Convert.DoConvertValidate (DRagLint.CLI.Convert.pas) (+43 more)</para>
/// <para>Calls: DRagLint.CLI.DbArg.DbHintWritten, DRagLint.CLI.RenewHint.RenewIndexArgs, Flush, System.SysUtils.Format/2, Writeln</para>
/// <para>Returns: True; False</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.DbArg.DbHintWritten"/>
/// <seealso cref="DRagLint.CLI.RenewHint.RenewIndexArgs"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExplicitDbsExist(const AArgs: TArgs; const AVerb: string): Boolean;

/// <summary>True when at least one of the databases is READABLE (schema &gt;= SCHEMA_READ_MIN; 150 SC).</summary>
/// <param name="APaths">Existing database files, as ResolveConsumerDbs returned them.</param>
/// <returns>True on the first store at the current schema; False when every store
///  is stale or cannot be opened.</returns>
/// <remarks>
/// Opens each store directly rather than through OpenReadOnlyStore, so
/// the probe prints neither the schema note nor the freshness note -- the verb's
/// own loop prints them once when it opens the store for real. A store the probe
/// cannot open (zero-byte, corrupt, locked) counts as not current and the probe
/// moves on: a probe must not turn one bad manifest database into a FATAL.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent, DRagLint.Storage.Schema.IsSchemaReadable, DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create</para>
/// <para>Returns: False</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent"/>
/// <seealso cref="DRagLint.Storage.Schema.IsSchemaReadable"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AnyDbSchemaCurrent(const APaths: TArray<string>): Boolean;

/// <summary>True when the file holds no index at all: an index run was stopped before it wrote its tables, or an empty file.</summary>
/// <param name="ADbPath">The database.</param>
/// <returns>False for every index, also one of an old schema, and for a file that cannot be opened.</returns>
function DbHoldsNoSchema(const ADbPath: string): Boolean;

/// <summary>Decides what a STALE-SCHEMA database means for the run in hand: a
/// refusal when the operator named it with --db, a skip when the manifest chose
/// it. Reports the refusal on stderr; the caller must Exit(2) on True.</summary>
/// <param name="AArgs">Parsed args. ONLY DbPaths (the explicit list) is read.</param>
/// <param name="AVerb">Verb name for the message prefix, e.g. 'proptree'.</param>
/// <param name="ADbPath">The database whose schema is too old to answer from.</param>
/// <returns>True when the run must refuse (the caller Exit(2)s); False when the
/// caller should Continue to the next database.</returns>
/// <remarks>
/// <para>ExplicitDbsExist's sibling. That one refuses a --db that is not THERE;
/// this one refuses a --db that is too OLD TO ANSWER. Both close one hazard:
/// answering from fewer stores than the operator named, and exiting 0.</para>
///
/// <para>WHY `Length(DbPaths) &gt; 0` IS THE WHOLE TEST. ResolveConsumerDbs
/// returns AArgs.DbPaths UNCHANGED when the user typed --db, so inside these
/// loops the explicit list and the iterated list are the same array -- there is
/// no manifest-derived member to mistake for an explicit one. Testing the LIST
/// rather than matching THIS path also cannot fail OPEN on a spelling or
/// separator difference, which a per-path string comparison could.</para>
///
/// <para>WHY IT REFUSES RATHER THAN WARNS -- the 2026-08-13 ruling, verbatim: a
/// stale DB is not authoritative, and the answer is to RESCAN, not to report.
/// The CLI already agreed for single-DB verbs (`outline --db &lt;v12&gt;` exits
/// non-zero) while the multi-DB loops skipped, so one stale database refused one
/// verb and was quietly dropped by the next -- the same file, two contracts.</para>
///
/// <para>THE COST, STATED PLAINLY: an operator whose standing `--db P --db L`
/// list has a stale L is blocked on EVERY verb until they reindex. That is what
/// the ruling asks for, and it will be felt.</para>
///
/// <para>The schema gap itself (`index schema v12 &lt; v22`) is already named on
/// stderr by OpenReadOnlyStore / OpenWritableStore, so this adds the VERDICT and
/// the REPAIR, not the diagnosis.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoButterfly (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoReverseCallTree (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.Convert.ConvertClassIn (DRagLint.CLI.Convert.pas), DRagLint.CLI.Convert.DoConvertScaffold (DRagLint.CLI.Convert.pas), DRagLint.CLI.Convert.DoGlyphVacuum (DRagLint.CLI.Convert.pas) (+38 more)</para>
/// <para>Calls: DRagLint.CLI.Common.DbHoldsNoSchema, DRagLint.CLI.RenewHint.RenewIndexArgs, Flush, System.SysUtils.Format/2, Writeln</para>
/// <para>Returns: Length(AArgs.DbPaths) &gt; 0</para>
/// <seealso cref="DRagLint.CLI.Common.DbHoldsNoSchema"/>
/// <seealso cref="DRagLint.CLI.RenewHint.RenewIndexArgs"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function StaleDbRefusesRun(const AArgs: TArgs; const AVerb, ADbPath: string): Boolean;

/// <summary>The ONE database a --project run may treat as its own: the exact
/// manifest owner of the project file, else the documented default
/// &lt;project dir&gt;\_D-RAG\&lt;project base name&gt;.sqlite.</summary>
/// <param name="AManifest">The manifest this run loaded.</param>
/// <param name="AProjectFile">The --project argument (.dproj/.dpr); a relative
/// path resolves against the process CWD, as ResolveProjectDb does.</param>
/// <param name="ADb">Receives the owner's DB path: the section's DB on
/// pdmUnique, the _D-RAG default on pdmNone, '' on pdmAmbiguous.</param>
/// <param name="AClaimants">Receives the names of the sections that claim the
/// project -- two or more on pdmAmbiguous, which is what a refusal names.</param>
/// <returns>pdmUnique, pdmNone or pdmAmbiguous, exactly as ResolveProjectDb.</returns>
/// <remarks>
/// <para>Never consults manifest ORDER or a folder prefix. Before 1.20.4 a
/// --project run with no --db took the FIRST manifest section whose DB existed,
/// and `index --project` wrote an unregistered project into it -- live, into
/// Micronite2027.sqlite. Owner ruling 2026-08-13: the authoritative set is the
/// platform library plus the project's own DB, nothing else; a guessed owner is
/// worse than none.</para>
/// <para>Does not test existence. Whether a missing file is created (index) or
/// refused (every reader) is the caller's decision.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CodeList.IndexPath (DRagLint.CLI.CodeList.pas), DRagLint.CLI.CodeMap.DbProblem (DRagLint.CLI.CodeMap.pas), DRagLint.CLI.ConsumerDbs.IndexOfRun (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.ConsumerDbs.LoadManifestForProject (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs (DRagLint.CLI.ConsumerDbs.pas) (+17 more)</para>
/// <para>Calls: DRagLint.Index.Manifest.ResolveProjectDb, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFilePath</para>
/// <para>Returns: ResolveProjectDb(AManifest, AProjectFile, ADb, AClaimants)</para>
/// <para>Mutates: ADb (out)</para>
/// <seealso cref="DRagLint.Index.Manifest.ResolveProjectDb"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveOwnProjectDb(const AManifest: TIndexManifest; const AProjectFile: string;
  out ADb: string; out AClaimants: TArray<string>): TProjectDbMatch;

/// <summary>Writes the refusal for a project that two or more manifest sections
/// claim, naming every claimant, on stderr.</summary>
/// <param name="AVerb">Verb name for the message prefix.</param>
/// <param name="AProjectFile">The project file as the user typed it.</param>
/// <param name="AClaimants">The claiming section names, from ResolveOwnProjectDb.</param>
/// <remarks>
/// Same wording as `resolve-dbs --project`, so the two cannot drift
/// into two instructions for one manifest defect. Naming the claimants IS the
/// fix instruction.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CodeList.IndexPath (DRagLint.CLI.CodeList.pas), DRagLint.CLI.DataModule.ResolveDb (DRagLint.CLI.DataModule.pas), DRagLint.CLI.DocCoverage.IndexPath (DRagLint.CLI.DocCoverage.pas), DRagLint.CLI.Explorer.ResolveDb (DRagLint.CLI.Explorer.pas), DRagLint.CLI.IndexRun.ResolveProjectWriteDbIn (DRagLint.CLI.IndexRun.pas) (+5 more)</para>
/// <para>Calls: Flush, System.SysUtils.Format/2, Writeln</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReportAmbiguousProject(const AVerb, AProjectFile: string; const AClaimants: TArray<string>);

/// <summary>Every database a LIBRARY section of AManifest names, for every
/// platform the section expands to, as expanded absolute paths.</summary>
/// <param name="AManifest">The manifest this run loaded.</param>
/// <returns>The library-section DB paths; empty when the manifest has none.</returns>
/// <remarks>
/// Keyed on the section KIND (ResolvePlan's smLibrary), not on a
/// `library-` file-name prefix: a library section may name its DB anything,
/// and a project DB may happen to start with that prefix.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.SplitConsumerDbs (DRagLint.CLI.Common.pas), DRagLint.CLI.ConsumerDbs.LibrariesOfRun (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.DoUnwith (DRagLint.CLI.LintRun.pas) (+4 more)</para>
/// <para>Calls: DRagLint.Index.Plan.ResolvePlan, DRagLint.Project.Resolver.TProjectResolver.Create, System.SysUtils.ExpandFileName</para>
/// <seealso cref="DRagLint.Index.Plan.ResolvePlan"/>
/// <seealso cref="DRagLint.Project.Resolver.TProjectResolver.Create"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LibrarySectionDbs(const AManifest: TIndexManifest): TArray<string>;

/// <summary>True when ADb is one of ALibraryDbs (case-insensitive, after
/// expansion).</summary>
/// <param name="ALibraryDbs">From LibrarySectionDbs.</param>
/// <param name="ADb">The database path to classify.</param>
/// <returns>True for a library-section database.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.SplitConsumerDbs (DRagLint.CLI.Common.pas), DRagLint.CLI.ComponentReport.FindIndexes (DRagLint.CLI.ComponentReport.pas), DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.IndexRun.IsLibraryDbForProjectRefusal (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas) (+7 more)</para>
/// <para>Calls: System.SysUtils.ExpandFileName, System.SysUtils.SameText/2</para>
/// <para>Returns: False</para>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsLibrarySectionDb(const ALibraryDbs: TArray<string>; const ADb: string): Boolean;

/// <summary>The resolver fingerprint of AStore, `r=&lt;resolver version&gt;;schema=&lt;expected schema&gt;`: would this build DERIVE different edges?</summary>
/// <param name="AStore">The index.</param>
/// <returns>The fingerprint text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.NoteIndexFreshnessOnce (DRagLint.CLI.Common.pas), DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.CommitAfterResolveOnly (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.CommitIndexerFingerprint (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent, System.SysUtils.Format/2</para>
/// <para>Returns: Format('r=%s;schema=%d', [DRAGLINT_RESOLVER_VERSION, Expected])</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolverFingerprint(const AStore: ISymbolStore): string;

/// <summary>Stops the previous background rule-cache warm of a database, named by AMarker; only a process running THIS engine's image is stopped.</summary>
/// <param name="AMarker">`&lt;db&gt;.rule-cache-warm.pid`.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.AcquireIndexLock (DRagLint.CLI.Common.pas), DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: CloseHandle, Copy, DRagLint.CLI.Common.SameFileIdentity, DRagLint.CLI.Common.WarmQueryImageName, DRagLint.Core.ControlChannel.ControlPipeNameFor, DRagLint.Core.ControlChannel.ControlRequest, GetCurrentProcessId, OpenProcess, ParamStr, PChar (+9 more)</para>
/// <para>Complexity: 16 (cyclomatic, outer body), 50 lines (full implementation)</para>
/// <para>Catches: EInOutError (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.SameFileIdentity"/>
/// <seealso cref="DRagLint.CLI.Common.WarmQueryImageName"/>
/// <seealso cref="DRagLint.Core.ControlChannel.ControlPipeNameFor"/>
/// <seealso cref="DRagLint.Core.ControlChannel.ControlRequest"/>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure StopStaleWarm(const AMarker: string);

/// <summary>Runs `&lt;this exe&gt; index --project &lt;P&gt; --db &lt;D&gt;` as a CHILD process for ARx (C9); never raises.</summary>
/// <param name="ARx">From ReindexPreview with Status 'dry-run'; ends 'done' or 'failed' (the exit code in Reason).</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.ReindexOwnerProject (DRagLint.CLI.Common.pas), DRagLint.CLI.ConvertApply.DoConvertApply.RunUnit (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.StaleReindex.RunRefresh (DRagLint.CLI.StaleReindex.pas)</para>
/// <para>Calls: CloseHandle, CreateProcess, DRagLint.CLI.Common.NamesLibrary, DRagLint.CLI.Common.WaitForReindexChild, DRagLint.CLI.ReindexProgress.ReindexRemains, DRagLint.CLI.RenewHint.BuildArgsOfDb, DRagLint.CLI.RenewHint.LibraryGoneOfDb, DRagLint.CLI.RenewHint.RenewIndexArgs, DRagLint.Core.JobObject.AssignToDragLintJob, FillChar (+12 more)</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 81 lines (full implementation)</para>
/// <seealso cref="DRagLint.CLI.Common.NamesLibrary"/>
/// <seealso cref="DRagLint.CLI.Common.WaitForReindexChild"/>
/// <seealso cref="DRagLint.CLI.ReindexProgress.ReindexRemains"/>
/// <seealso cref="DRagLint.CLI.RenewHint.BuildArgsOfDb"/>
/// <seealso cref="DRagLint.CLI.RenewHint.LibraryGoneOfDb"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RefreshProjectIndex(var ARx: TUsesReindex);

/// <summary>Do the --library-db values of a command line name a library?</summary>
/// <param name="ALibraryDbs">The values as given.</param>
/// <returns>False for no value and for `none`.</returns>
function NamesLibrary(const ALibraryDbs: TArray<string>): Boolean;

/// <summary>An incremental `index --project &lt;AProjectFile&gt; --db &lt;ADbPath&gt;` in a CHILD engine, never the folder form.</summary>
/// <param name="AProjectFile">The .dproj to index.</param>
/// <param name="ADbPath">Its project index.</param>
/// <param name="AVerb">The caller named in the failure line.</param>
/// <param name="ALibraryDbs">v210 TAILS21F: every --library-db the calling verb received; each is forwarded to the child index (nil: none, the child resolves its own).</param>
/// <returns>True when the child exited 0; on failure the reason goes to stderr.</returns>
/// <remarks>
/// <!-- drag-lint:auto -->The multi-project rename's reindex callback (RefreshOwner's AReindex): an
/// incremental `index --project &lt;AProjectFile&gt; --db &lt;ADbPath&gt;` in a CHILD engine, never
/// the folder form. A child, not DoIndex in-process, because DoIndex writes its progress to STDOUT,
/// which is the lint run's output (and, under --json, a JSON document). True when the child exited
/// 0; on failure its reason goes to stderr and RefreshOwner reports the owner unverified.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConsumerDbs.AutoCreateMissingProjectDb (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.LintRun.PlanMultiOwnerNaming (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.RenameReach (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.Common.RefreshProjectIndex, Writeln</para>
/// <para>Returns: Rx.Status = 'done'</para>
/// <seealso cref="DRagLint.CLI.Common.RefreshProjectIndex"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReindexOwnerProject(const AProjectFile, ADbPath: string; const AVerb: string = 'rename'; const ALibraryDbs: TArray<string> = nil): Boolean;

const
  { Milliseconds per second: proptree / convert progress, the shutdown and ide-release waits, the child re-index. }
  MS_PER_SECOND = 1000;

/// <summary>Prints a "not found" diagnostic: to stderr when the verb was asked for JSON (stdout must stay parseable), to stdout otherwise.</summary>
/// <param name="AJson">The verb's own JSON test -- AsJson, SameText(Format, 'json'), or both, whichever the verb accepts.</param>
/// <param name="AMsg">The diagnostic line.</param>
/// <remarks>
/// The caller passes the test so each verb reads only the output flags it documents (DLTester DLT.T4gs3.RunFlagVerbMap attributes a field read to every verb that reaches it).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoButterfly (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoReverseCallTree (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.Common.ReportNotFound (DRagLint.CLI.Common.pas), DRagLint.CLI.Convert.DoPropTree (DRagLint.CLI.Convert.pas), DRagLint.CLI.GroupQuery.DoBorderLinks (DRagLint.CLI.GroupQuery.pas) (+14 more)</para>
/// <para>Calls: DRagLint.Core.CliError.NoteCliMessage, Writeln</para>
/// <seealso cref="DRagLint.Core.CliError.NoteCliMessage"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReportNotFoundFor(AJson: Boolean; const AMsg: string);

/// <summary>Opens ADbPath WRITABLE with the same schema-current guard as OpenReadOnlyStore (proptree's write-back).</summary>
/// <param name="ADbPath">The index to open.</param>
/// <param name="AOk">False when the open failed or the schema is behind (line on stderr).</param>
/// <returns>The store, or nil when the writable open threw (the caller falls back to read-only).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Convert.DoPropTree (DRagLint.CLI.Convert.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent, DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create, System.SysUtils.Format/2, Writeln</para>
/// <para>Returns: TSQLiteSymbolStore.Create(ADbPath, False); nil</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Mutates: AOk (out)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OpenWritableStore(const ADbPath: string; out AOk: Boolean): ISymbolStore;

/// <summary>The one place a capped list says so (XERJ item 2): a text note, or `omitted` / `cap` keys in AJson.</summary>
/// <param name="AOmitted">Rows the cap hid (a lower bound when AAtLeast).</param>
/// <param name="ACap">The cap in force.</param>
/// <param name="AAtLeast">True when the reader fetched cap + 1, so AOmitted is a lower bound.</param>
/// <param name="AFlag">The flag that raises the cap, named in the note.</param>
/// <param name="ARerun">The value the note suggests for AFlag.</param>
/// <param name="AJson">When given, receives the keys (always, 0 included) instead of a text note.</param>
/// <param name="AAsJsonStream">True: the text note goes to STDERR (stdout is a bare JSON array).</param>
/// <remarks>
/// The exit code is never touched here.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Export.DoTop (DRagLint.CLI.Export.pas), DRagLint.CLI.QueryVerbs.DoQueryText (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Calls: DRagLint.Core.Model.CapOmittedNote, System.JSON.TJSONBool.Create, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.Math.Max/2, Writeln</para>
/// <seealso cref="DRagLint.Core.Model.CapOmittedNote"/>
/// <seealso cref="System.JSON.TJSONBool.Create"/>
/// <seealso cref="System.JSON.TJSONNumber.Create"/>
/// <seealso cref="System.JSON.TJSONObject.AddPair"/>
/// <seealso cref="System.Math.Max"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReportCap(AOmitted, ACap: Integer; AAtLeast: Boolean; const AFlag: string; ARerun: Integer; AJson: TJSONObject; AAsJsonStream: Boolean);

/// <summary>The text after the last ASep in S (all of S when ASep does not occur).</summary>
/// <param name="S">A dotted / separated name.</param>
/// <param name="ASep">The separator.</param>
/// <returns>The last segment.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Export.EmitEnumsDelphiConst.FlushBlock (DRagLint.CLI.Export.pas), DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas)</para>
/// <para>Calls: Copy, System.SysUtils.LastDelimiter</para>
/// <para>Returns: if DotPos &gt; 0 then Copy(S, DotPos + 1, MaxInt)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LastSegmentAfter(const S: string; ASep: Char): string;

/// <summary>Prints a "not found" diagnostic: to stderr under --json (stdout must stay parseable JSON), to stdout otherwise.</summary>
/// <param name="AArgs">Parsed arguments; AsJson selects the stream.</param>
/// <param name="AMsg">The diagnostic line.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoCallGraph (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoCallPath (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoUsesPath (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.DocVerbs.DoDocDrift (DRagLint.CLI.DocVerbs.pas) (+6 more)</para>
/// <para>Calls: DRagLint.CLI.Common.ReportNotFoundFor</para>
/// <seealso cref="DRagLint.CLI.Common.ReportNotFoundFor"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReportNotFound(const AArgs: TArgs; const AMsg: string);

/// <summary>Refuses a WRITING verb whose database came only from a "db" key of a
/// .drag-lint.json found by walking up from the CWD, when the target it writes for is
/// not under that file's folder (1.40 CFG-DBREDIRECT; INBOX 2026-09-29 4b-1).</summary>
/// <param name="AVerb">The verb, for the message.</param>
/// <param name="AArgs">The parsed arguments; DbFromConfig / DbConfigFile say where the db came from.</param>
/// <param name="ATarget">The project or folder the verb writes for; '' when it has none
/// (then a config db is never accepted: a destructive verb must act on a database the
/// user named). 2.3 ISOGUARD2: a stray engine copy (EngineIsStray) is refused before this ownership test.</param>
/// <returns>True when the verb must stop (the ERROR is already on stderr; exit 2).</returns>
/// <remarks>
/// `index` has its own, softer rule (it ignores the key with a WARNING and goes on);
/// these verbs have no fallback database, so they stop. --db on the command line always wins.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Format.DoPurgeLocals (DRagLint.CLI.Format.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.DoFbSnapshot (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoRefreshFindings (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.StrayEngineConfigWriteRefused, System.SysUtils.ExtractFilePath, System.SysUtils.Format/2, System.SysUtils.IncludeTrailingPathDelimiter, System.SysUtils.TStringHelper.StartsWith/2, Writeln</para>
/// <para>Returns: False; True</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.StrayEngineConfigWriteRefused"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ConfigDbRedirectsWrite(const AVerb: string; const AArgs: TArgs; const ATarget: string): Boolean;

/// <summary>2.2 ISOGUARD (owner: fail closed): refuses a WRITE whose target came from a defaults
/// file when this engine is a stray copy.</summary>
/// <param name="AVerb">Verb named in the message (index, repo migrate).</param>
/// <param name="AKey">The defaults key that chose the target (db, project).</param>
/// <param name="AConfigFile">The .drag-lint.json that held the key.</param>
/// <returns>True = refused (message on stderr; the caller exits ISOGUARD_EXIT, 2, and writes nothing).
/// False when the engine is deployed (exe under third_party\dll-win32|dll-win64), installed (EngineIsInstalled) or isolated.</returns>
/// <remarks>A machine-wide C:\Projects\.drag-lint.json names real databases; an engine copy staged in
/// C:\TEMP or a lane folder used to write them (incident 2026-12-05, 5 DBs). Reads stay allowed.
/// An explicit --db never reaches this check (it clears the config flag). Touches: stderr.</remarks>
function StrayEngineConfigWriteRefused(const AVerb, AKey, AConfigFile: string): Boolean;

/// <summary>2.4 ISOWRITE: refuses a WRITE by an isolated engine copy into a database that a machine
/// manifest (TManifestIO.MachineManifestPaths: %APPDATA% or the IDE plugin's engine, never the copy's
/// own drag-lint.json) names as a project or library DB -- whether the path came from --db or not.</summary>
/// <param name="AVerb">Verb named in the message (purge-locals, fb-snapshot, refresh-findings, reconcile-project, index, index --all, compile-check, uses-recover).</param>
/// <param name="ADbPath">The database the verb is about to write.</param>
/// <returns>True = refused (message on stderr; the caller exits 2 and writes nothing). False for a
/// deployed, installed or stray (not isolated) engine, and for a DB no machine manifest names
/// (a lane's own scratch copies stay writable).</returns>
/// <remarks>Incident class: lane engine copies wrote real project DBs (2026-09-29, 2026-12-05).
/// Reads stay allowed. Touches: stderr, file system, environment, registry (read).</remarks>
function ForeignDbWriteRefused(const AVerb, ADbPath: string): Boolean;

/// <summary>2.3 ISOGUARD2: is this running engine a stray copy -- neither the deployed build
/// (third_party\dll-win32|dll-win64), an installed engine (EngineIsInstalled) nor isolated?</summary>
/// <returns>True for a stray copy (C:\TEMP, a lane folder, %LOCALAPPDATA%\Temp).</returns>
/// <remarks>The predicate behind StrayEngineConfigWriteRefused; a verb whose write is optional
/// (proptree's memoization) uses it to fall back to a read-only open instead of refusing.
/// Touches: environment, file system (manifest lookup).</remarks>
function EngineIsStray: Boolean;

/// <summary>The command that builds one plan section's database, as the
/// resolve-dbs never-built NOTE advises it.</summary>
/// <param name="AItem">The plan item whose DbPath has never been built.</param>
/// <param name="AConfigPath">The --config the caller named, or '' for the
/// default manifest lookup; carried into the advice so it reads the same manifest.</param>
/// <returns>"drag-lint index --all --only &lt;Name&gt;", plus " --platform
/// &lt;P&gt;" when the item is a per-platform (library) expansion and
/// " --config &lt;path&gt;" when one was given.</returns>
/// <remarks>
/// --only matches the SECTION name. The advice used to guess it from the
/// DB file's base name, which is wrong for a library ("library-Win64" vs the
/// section "Library") and for a project section ("Foo" for a section "P-Foo"
/// whose DB is _D-RAG\Foo.sqlite): both advised commands exited 2.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.MissingDbBuildCommand (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.Wiring.DoImpactAllProjects (DRagLint.CLI.Wiring.pas)</para>
/// <para>Calls: System.SysUtils.AnsiQuotedStr, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Replace/2</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.SysUtils.AnsiQuotedStr"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IndexSectionCommand(const AItem: TPlanSection; const AConfigPath: string): string;

/// <summary>Splits a consumer DB list into the PROJECT store and the platform
/// LIBRARY store.</summary>
/// <param name="AArgs">Parsed args; an explicit --db list changes the rule.</param>
/// <param name="ADbs">The list, normally ResolveConsumerDbs(AArgs).</param>
/// <param name="AProjectDb">Receives the project store, or '' when there is none.</param>
/// <param name="ALibraryDb">Receives the first existing library-section DB, or ''.</param>
/// <remarks>
/// <para>Manifest-resolved list: the project store is the first EXISTING DB
/// that is not a library section's. A --project with no index of its own gets
/// a library-only list from ResolveConsumerDbs, and before 1.20.4 the "first
/// existing" rule then took the platform library as the project store --
/// exceptions-sync --apply would have harvested RTL/VCL raise sites into the
/// user's unit.</para>
/// <para>Explicit --db list: the first existing DB, whatever it is. The user
/// named it; that is the documented meaning of `--db &lt;proj&gt; --db &lt;lib&gt;`.</para>
/// <para>A manifest that fails to load classifies nothing as a library, and
/// says so on stderr.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.FindCalleesLibraryDb (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.Common.FirstProjectDb (DRagLint.CLI.Common.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.MakeLspContextDbResolver (DRagLint.CLI.pas), DRagLint.CLI.StaleReindex.ProjectIndexOf (DRagLint.CLI.StaleReindex.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.IsLibrarySectionDb, DRagLint.CLI.Common.LibrarySectionDbs, DRagLint.Index.Manifest.TManifestIO.Load, ParamStr, System.SysUtils.ExtractFilePath, System.SysUtils.Format/2, System.SysUtils.GetCurrentDir, Writeln</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Mutates: AProjectDb (out), ALibraryDb (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.IsLibrarySectionDb"/>
/// <seealso cref="DRagLint.CLI.Common.LibrarySectionDbs"/>
/// <seealso cref="DRagLint.Index.Manifest.TManifestIO.Load"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SplitConsumerDbs(const AArgs: TArgs; const ADbs: TArray<string>; out AProjectDb, ALibraryDb: string);

/// <summary>The PROJECT store of a consumer DB list: see SplitConsumerDbs.</summary>
/// <param name="AArgs">Parsed args.</param>
/// <param name="ADbs">The list, normally ResolveConsumerDbs(AArgs).</param>
/// <returns>The project store, or '' -- a verb that writes source from it must
/// then refuse and name --db.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.Wiring.DoWiring (DRagLint.CLI.Wiring.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.SplitConsumerDbs</para>
/// <seealso cref="DRagLint.CLI.Common.SplitConsumerDbs"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FirstProjectDb(const AArgs: TArgs; const ADbs: TArray<string>): string;

/// <summary>Do two paths name the same file on disk?</summary>
/// <param name="A">One path, in any spelling (8.3, through a junction).</param>
/// <param name="B">The other path.</param>
/// <returns>True = the same volume serial and file index; when one of them cannot be opened, the same expanded path.</returns>
function SameFileIdentity(const A, B: string): Boolean;

implementation

uses
  DRagLint.CLI.DbArg, { 2.8 ASK28: DbHintWritten }
  DRagLint.CLI.RenewHint,
  DRagLint.CLI.ReindexProgress,
  DRagLint.Core.JobObject, { AssignToDragLintJob }
  DRagLint.Core.JsonFile, { JsonDocText }
  Winapi.Windows, System.IOUtils, DRagLint.CLI.LibraryMarker, DRagLint.Core.Versions, DRagLint.Core.CliError,
  DRagLint.Core.IndexRunState,  // dl:unit DRagLint.Core.IndexRunState accepted -- the schema_meta key travels with the parser and the wording of its value
  System.StrUtils, System.DateUtils, System.Diagnostics, System.SyncObjs, System.Math, Data.DB,
  FireDAC.Stan.Async, FireDAC.DApt, DRagLint.Lint.RuleCache, DRagLint.Storage.SQLite, DRagLint.Storage.Schema, DRagLint.Storage.IndexAge,
  DRagLint.Core.ControlChannel, DRagLint.Project.Resolver, DRagLint.Index.Freshness;

const
  STDOUT_DOCUMENT_BUFFER = 1 shl 20; // 1 MiB: TFDQuery depth 5 (37 MB) is ~36 WriteFile calls, not ~290,000
  STDOUT_CONSOLE_CHUNK   = 32 shl 10; // 32 KiB: a 1 MiB WriteFile to a CONSOLE handle can fail on older Windows

function JsonRowsSource(AEnvelope: TJSONValue; AArray: TJSONArray; ALevel, ACount: Integer;
  const ARow: TFunc<Integer, TJSONValue>): TTextSource;
const
  JSON_INDENT = 2;
var
  Before, After, Mark, Indent: string;
  MakeRow: TFunc<Integer, TJSONValue>;
  At: Integer;
begin
  MakeRow:= ARow;
  Indent:= sLineBreak + StringOfChar(' ', ALevel * JSON_INDENT);
  After:= '';
  if ACount > 0 then
  begin
    { a mark no value can equal holds the place of the rows }
    Mark:= TGUID.NewGuid.ToString;
    AArray.Add(Mark);
    Mark:= '"' + Mark + '"';
    Before:= JsonDocText(AEnvelope, JSON_INDENT);
    At:= Pos(Mark, Before);
    { no Assert: the compiler would put the path of this file into the program }
    if At <= 0 then raise EAssertionFailed.Create('the rows mark is missing from the JSON envelope');
    After:= Copy(Before, At + Length(Mark), MaxInt);
    SetLength(Before, At - 1);
  end
  else Before:= JsonDocText(AEnvelope, JSON_INDENT);
  Result:= procedure(const pEmit: TTextEmit)
    begin
      pEmit(Before);
      for var i: Integer:= 0 to ACount - 1 do
      begin
        if i > 0 then pEmit(',' + Indent);
        var Row: TJSONValue:= MakeRow(i);
        try
          { a line break INSIDE a value is escaped, so every sLineBreak here is the formatter's own }
          pEmit(JsonDocText(Row, JSON_INDENT).Replace(sLineBreak, Indent));
        finally
          Row.Free;
        end;
      end;
      pEmit(After);
    end;
end;

function WithLineEnd(const ASource: TTextSource): TTextSource;
var
  Source: TTextSource;
begin
  Source:= ASource;
  Result:= procedure(const pEmit: TTextEmit)
    begin
      Source(pEmit);
      pEmit(sLineBreak);
    end;
end;

procedure WriteStdoutDocument(const ADoc: string);
var
  Doc: string;
begin
  Doc:= ADoc;
  WriteStdoutDocument(procedure(const pEmit: TTextEmit)
    begin
      pEmit(Doc);
    end);
end;

procedure WriteStdoutDocument(const ASource: TTextSource);
var
  Buf: TBytes;
begin
  Flush(ErrOutput);
  Flush(Output);
  if GetFileType(TTextRec(Output).Handle) = FILE_TYPE_CHAR then SetLength(Buf, STDOUT_CONSOLE_CHUNK)
  else SetLength(Buf, STDOUT_DOCUMENT_BUFFER);
  SetTextBuf(Output, Buf[0], Length(Buf));
  try
    EmitInBlocks(ASource, procedure(const pBlock: string)
      begin
        Write(Output, pBlock);
      end);
    Flush(Output);
  finally
    SetTextBuf(Output, TTextRec(Output).Buffer, SizeOf(TTextRec(Output).Buffer));
  end;
end;

// v0.86 Task 4: open a store READ-ONLY for a query verb and validate its schema
// without any DDL-on-read. Read verbs (outline, query, surface, context,
// dump-refs, find-unit) use this instead of `Create + Migrate`: a read-only open
// cannot mutate the shared index (no stamp, no FTS5 probe, no DROP TRIGGER),
// which is what silently dropped the string_literals sync triggers on the win32
// sqlite3.dll. On a pre-current schema the DB is NOT migrated (read verbs never
// write): AOk is set False and the actionable stale-schema line is printed --
//   index schema v%d < v%d: run "drag-lint index <dir> --db <db>" to migrate
// -- so the caller exits nonzero instead of hitting a "no such column" field
// error. Returns the store (never nil on a successful open); check AOk.
// AQuiet suppresses the schema-behind line. That line goes to STDOUT, and on a
// machine-readable run (`lint --format sarif|json`) it lands INSIDE the document
// and stops it parsing -- the hazard that gates the --fix store in DoLint, and
// that the DLTester twin t5bs1 (DLT.T5bs1.PipelineTests) pins. A caller that opens a store
// merely to sharpen an analysis (rather than because the user asked for the
// index) has no business printing anything, so it passes True and simply gets
// AOk=False when the schema is behind.
{ Once per process, and that is the whole noise-control strategy. A command may
  open the primary index, a library index and several extra stores; saying the
  same thing about each of them would train the reader to skip the line. The
  FIRST store a command opens is the one it is actually asking about.

  WHERE THIS IS CALLED FROM, AND WHERE IT IS NOT -- stated because the obvious
  reading of "it lives in OpenReadOnlyStore" is WRONG and cost a red test to
  find out. OpenReadOnlyStore has 51 callers, but the CLI ALSO constructs
  TSQLiteSymbolStore directly in 44 places, and `lint-all` is one of them -- so
  putting the probe in the helper alone left the single most important command
  silent while every assertion around it passed vacuously.

  Covered today: OpenReadOnlyStore (query, context, hover, find-unit, per-file
  lint, ...), DoLintAll, DoLintProject. NOT covered: the other direct
  constructions, most of which are write paths or self-tests where a staleness
  note would be noise or actively wrong (the indexer is ABOUT to fix the
  staleness).

  Deliberately not made universal by hooking TSQLiteSymbolStore.Create: that
  would make src\storage depend on src\index, and it would fire during indexing.
  Universal coverage is also exactly the ruling's open "where does the gate
  live" question, which is the owner's to answer, not a side effect of this. }

{ The version limb of a stored fingerprint whose FIRST limb is `<APrefix><ver>`
  (`v=` for the indexer, `r=` for the resolver), or '' when the stamp is absent
  or not in that form. }
function FingerprintVersionLimb(const AFingerprint, APrefix: string): string;
var
  Rest   : string ;
  SemiPos: Integer;
begin
  Result:= '';
  if Pos(APrefix, AFingerprint) <> 1 then Exit;
  Rest   := Copy(AFingerprint, Length(APrefix) + 1, MaxInt);
  SemiPos:= Pos(';', Rest);
  Result := if SemiPos > 0 then Copy(Rest, 1, SemiPos - 1) else Rest;
end;

{ The `r=` limb of a stored resolver fingerprint (`r=<ver>;schema=N`), or ''.
  Read by the never-downgrade refusal and by the freshness note, which must
  both know the DIRECTION of a difference, not only that there is one. }
function ResolverVersionOfFingerprint(const AFingerprint: string): string;
const
  RESOLVER_LIMB_PREFIX = 'r=';
begin
  Result:= FingerprintVersionLimb(AFingerprint, RESOLVER_LIMB_PREFIX);
end;

var GFreshnessNoted: Boolean = False;
    { The last freshness probe and the database it was taken of, so the json
      envelope (AddStalenessPairs) does not sweep the same index twice. }
    GFreshnessDb    : string  = '';
    GFreshnessRep   : TFreshnessReport;


{ Adds the top-level `index_notes` array to an object JSON envelope when ADbPath is marked library-pending.
  AOpen: ADbPath already open (1.70 LIBSPEED2: the freshness probe's store, so a json answer opens the index once
  more, not twice); nil opens it here. }
procedure AddLibraryPendingNotes(const AObj: TJSONObject; const ADbPath: string; const AOpen: ISymbolStore = nil);
var
  Remedy: string;
begin
  if (AObj = nil) or (ADbPath = '') or not TFile.Exists(ADbPath) then Exit;
  { 150 TL: the schema read gate -- an index below SCHEMA_READ_MIN gets no note (its statements are never built). }
  var Why: string;
  var Probe: ISymbolStore:= AOpen;
  if Probe = nil then Probe:= TSQLiteSymbolStore.OpenReadable(ADbPath, Why);
  if Probe = nil then Exit;
  var M: TLibraryMarker:= LibraryMarkerFromJson(Probe.GetMetaValue(LIBRARY_RESOLVE_STATE_META_KEY));
  if M.State <> LIBSTATE_PENDING then Exit;
  Remedy:= 'drag-lint ' + IndexRemedyFor(Probe, ADbPath, {AResolveOnly=}True);
  var Notes: TJSONArray:= TJSONArray.Create;
  var One: TJSONObject:= TJSONObject.Create;
  One.AddPair('db', ADbPath);
  One.AddPair('kind', 'library-pending');
  One.AddPair('reason', M.Reason);
  One.AddPair('since_unix', TJSONNumber.Create(M.SinceUnix));
  One.AddPair('remedy', Remedy);
  Notes.AddElement(One);
  AObj.AddPair('index_notes', Notes);
end;

{ ENG-3 (2026-09-23): THE STALENESS FACT, CARRIED IN THE JSON ENVELOPE.

  The human note ("N of M indexed file(s) changed since this index was built")
  goes to stderr and was never meant to reach a document -- but a consumer that
  merges the two streams, or one that simply cannot see stderr, then parses an
  answer with no way to know it came from a stale index. So the object
  envelopes of the index-reading json verbs carry the fact itself, the way
  sql/1 carries "truncated": "stale" (true only for a PROVEN change -- an index
  too old to carry the freshness stamp is not called stale, matching the note,
  which is silent then too) and "stale_files" (how many indexed files changed).
  Pinned by tests\autotest\run_json_stdout_parses_on_stale_index.ps1. }
procedure AddStalenessPairs(const AObj: TJSONObject; const ADbPath: string);
var
  Rep: TFreshnessReport;
begin
  if AObj = nil then Exit;
  Rep:= Default(TFreshnessReport);
  { A local, not an inline temporary: a freshly created object passed
    straight into a const interface parameter is never reference-counted
    and never freed. }
  var Probe: ISymbolStore:= nil;
  if (ADbPath <> '') and SameText(ExpandFileName(ADbPath), GFreshnessDb) then Rep:= GFreshnessRep
  else if (ADbPath <> '') and TFile.Exists(ADbPath) then
  begin
    var Why: string;
    Probe:= TSQLiteSymbolStore.OpenReadable(ADbPath, Why);
    { 150 TL: below SCHEMA_READ_MIN -> no freshness probe (Rep stays default), never an AV }
    if Probe <> nil then Rep:= ProbeIndexFreshness(Probe, 0);
  end;
  AObj.AddPair('stale'      , TJSONBool.Create(Rep.Verdict = fvStale));
  AObj.AddPair('stale_files', TJSONNumber.Create(Rep.Changed));
  AddLibraryPendingNotes(AObj, ADbPath, Probe);
end;

{ The command that refreshes AStore, shaped by the database's own scan type.

  A PROJECT database is refreshed through its project file. The advisories used
  to print `index <dir> --db <db>` for every database -- the one form the house
  rules forbid against a project DB, because a folder walk adds every loose .pas
  under the folder and then adopts the widened set as the DB's scope (measured
  2026-09-02: DataCopy 39 -> 72 files). `--resolve-only` is exempt from that
  refusal and harmless, but an operator copying the advice does not know that,
  and the same text without `--resolve-only` is the widening command. So the
  advice names the form that is right for the DB it is printed about. A library
  (folder) database keeps the `<dir>` form, which is correct for it.

  AResolveOnly selects the cheap re-derive (minutes) over the re-parse (hours).
  Guarded by tests\autotest\run_resolver_advice_names_project_form.ps1. }
function IndexRemedyFor(const AStore: ISymbolStore; const ADbPath: string; AResolveOnly: Boolean): string;
begin
  Result:= RenewIndexArgs(ADbPath, AStore, if AResolveOnly then ' --resolve-only' else '');
end;

const
  OVERSIZE_FIELDS = 3; { GH #26: size_kb | limit_kb | path }

{ GH #26: the stored 'size_kb|limit_kb|path' lines; empty when the key is absent or the store is nil. }
function OversizeSkippedLines(const AStore: ISymbolStore): TArray<string>;
begin
  Result:= nil;
  if AStore = nil then Exit;
  for var Line: string in AStore.GetMetaValue(OVERSIZE_SKIPPED_META_KEY).Split([#10]) do
    if Length(Line.Split(['|'], OVERSIZE_FIELDS)) = OVERSIZE_FIELDS then Result:= Result + [Line];
end;

function OversizeSkippedNote(const AStore: ISymbolStore): string;
begin
  var Lines: TArray<string>:= OversizeSkippedLines(AStore);
  if Length(Lines) = 0 then Exit('');
  var Parts: TArray<string>:= Lines[0].Split(['|'], OVERSIZE_FIELDS);
  Result:= Format('note: %d unit(s) were NOT indexed because they exceed the parse limit (%s KB), e.g. %s (%s KB); ' +
    'their symbols and calls are missing. Reindex with --max-file-kb <KB> (0 = none).', [Length(Lines), Parts[1], Parts[2], Parts[0]]);
end;

function OversizeSkippedFor(const AStore: ISymbolStore; const AFile: string): string;
begin
  Result:= '';
  var Full: string:= ExpandFileName(AFile);
  for var Line: string in OversizeSkippedLines(AStore) do
  begin
    var Parts: TArray<string>:= Line.Split(['|'], OVERSIZE_FIELDS);
    if SameText(ExpandFileName(Parts[2]), Full) then
      Exit(Format('%s was skipped for size by the last index run: %s KB exceeds the parse limit (%s KB), so it is NOT in the index. ' +
        'Reindex with --max-file-kb <KB> (0 = none).', [AFile, Parts[0], Parts[1]]));
  end;
end;

procedure NoteIndexFreshnessOnce(const AStore: ISymbolStore; const ADbPath: string);
var Note: string;
begin
  if GFreshnessNoted or (AStore = nil) then Exit;
  GFreshnessNoted:= True;

  { THE ADVICE MUST BE A COMMAND THIS ENGINE ACCEPTS.

    FreshnessNote says "refresh with: drag-lint index <dir> --db <db>". Since
    5e4d6c6 that is REFUSED against a project database (exit 2, "refusing to
    index a FOLDER into a PROJECT database") -- so on the commonest case of all,
    a project index gone stale because a member unit was saved, the engine was
    telling the operator to run something it rejects.

    Session 61 corrected --help, README.md and the shared C:\Projects\CLAUDE.md
    in the same change that shipped the refusal. It did not correct the runtime
    advice strings, because the DOCS-IN-SYNC guard walks documents and not
    Writeln. Every "use instead" string in this engine carries that same drift
    risk with none of the coverage.

    The wording deliberately MATCHES the refusal message's own "Use instead"
    block, so an operator who hits both sees one consistent instruction.

    FreshnessNote is still the right text for a LIBRARY database -- a folder
    target is exactly what those take -- and for a database with no scan_type,
    where nothing has been established and the older, broader advice is the
    honest one. It keeps its caller for that reason. }
  var Rep: TFreshnessReport:= ProbeIndexFreshness(AStore);
  GFreshnessDb := ExpandFileName(ADbPath);
  GFreshnessRep:= Rep;
  { No try/except: GetMetaValue's contract is to answer '' for a missing table
    AND a missing key, never to raise -- callers read '' as "unknown". Guarding
    it would buy nothing and cost two real findings (bare-except and
    try-except-swallowed). The older reader at the folder refusal still wraps it;
    that predates this and is left alone deliberately. }
  var ScanType: string:= AStore.GetMetaValue(SCAN_TYPE_KEY);
  var OutOfClosure: Integer:= StrToIntDef(AStore.GetMetaValue(OUT_OF_CLOSURE_KEY), 0);

  Note:= StaleIndexNote(Rep, AStore, ADbPath);
  if Note <> '' then Writeln(ErrOutput, Note);

  { A project index can hold rows outside the compile closure: index --project never visits them, so they can
    neither be refreshed nor evicted by it (INBOX-project-db-permanently-stale; Gitea drag-lint#8). Only a
    --rebuild clears them, and the note says so whether or not anything changed. }
  if (OutOfClosure > 0) and SameText(ScanType, SCAN_TYPE_PROJECT) then
    Writeln(ErrOutput, Format(
      'drag-lint: note: %d indexed file(s) lie OUTSIDE this project''s compile closure and may appear in answers.' +
      ' An incremental run never refreshes or evicts them; drop them with: drag-lint %s',
      [OutOfClosure, RenewIndexArgs(ADbPath, AStore, ' --rebuild')]));

  { THE RESOLVE PASS IS A SECOND FRESHNESS QUESTION, AND IT HAD NO VOICE.
    ProbeIndexFreshness answers "was this DB parsed by the current parser?" and
    cannot answer "were its edges derived by the current resolver?" -- two
    different questions with two different remedies (hours vs minutes).

    This is the residual of INBOX-resolve-pass-staleness-has-no-fingerprint, and
    2026-08-31 is why it earned its place: `index --all` skipped the resolve on
    25 of 31 sections and stamped them current, and NOTHING SAID SO. An operator
    watching for a re-resolve had no way to ask whether one was owed. The
    detection is fixed; this makes the answer visible.

    DELIBERATELY IMPLEMENTED HERE AND NOT IN DRagLint.Index.Freshness, which is
    where it naturally belongs. `src\index` is inside the extractor fingerprint's
    hash surface, so editing that unit bills a ~5 hour re-parse of every database
    for a change that alters not one stored parse. The guard is directory-scoped
    -- exactly the flaw DRAGLINT_RESOLVER_VERSION was created to avoid on the
    resolve side -- so the reporting lives on this side of the line until that
    guard is scoped by function too. }
  var Prev: string:= AStore.GetMetaValue(RESOLVER_FP_KEY);
  var Cur : string:= ResolverFingerprint(AStore);
  { THE DIRECTION IS THE ADVICE. "Edges are stale, re-derive" is right when the
    index is OLDER than this build and is exactly the downgrade when it is NEWER
    -- and the old `Prev <> Cur` gave that advice for both (ENG-2). An index
    newer than this build is refused by RefuseIfEngineOlderThanDb anyway, so
    the note says so rather than advising a command that would fail.

    THE ENGINE IS NAMED BY ITS PRODUCT VERSION, THE EDGES BY THE RESOLVER'S
    (Gitea drag-lint#19). "this build is r=1.19.0-alpha" read as the version of
    the exe while `--version` said 1.18.0-alpha. }
  var PrevVer: string:= ResolverVersionOfFingerprint(Prev);
  var Engine : string:= 'drag-lint ' + DRAGLINT_VERSION;
  var StoredSchema, EngineSchema: Integer;
  AStore.IsSchemaCurrent(StoredSchema, EngineSchema);
  var Built: string:= AStore.GetMetaValue(INDEXER_FINGERPRINT_META_KEY);
  { an index of an older VERSION needs the parse, so the cheap --resolve-only below would be the wrong advice }
  if IsOlderIndex(StoredSchema, Built) then
    Writeln(ErrOutput, 'drag-lint: note: ' + OlderIndexSentence(ADbPath, StoredSchema, Built, ScanType, OLDER_INDEX_ANSWERS))
  else if Prev = '' then
    Writeln(ErrOutput, Format('  resolver: this index carries NO resolver stamp; this engine (%s) resolves with %s -- its edges will be re-derived on the next index run.', [Engine, Cur]))
  else if (PrevVer <> '') and (CompareDottedVersions(DRAGLINT_RESOLVER_VERSION, PrevVer) < 0) then
    Writeln(ErrOutput, Format('  resolver: edges were derived by a NEWER resolver (%s) than this engine''s (%s, resolver %s) -- reads are fine; ' +
      'an index run with this engine is refused. Use the engine that resolved it.', [Prev, Engine, Cur]))
  else if Prev <> Cur then
    Writeln(ErrOutput, Format('  resolver: edges were derived by resolver %s; this engine (%s) resolves with %s -- re-derive with `%s` (minutes, not a re-parse).',
      [Prev, Engine, Cur, IndexRemedyFor(AStore, ADbPath, {AResolveOnly=}True)]));

  { LIBRARY-FIRST RESOLVE: a DB marked `pending` was resolved without its platform library, so
    callers/callees into the library are missing. A reader never writes the marker and never
    re-resolves; it says the answer is incomplete, once, with the exact remedy. }
  var LibMarker: TLibraryMarker:= LibraryMarkerFromJson(AStore.GetMetaValue(LIBRARY_RESOLVE_STATE_META_KEY));
  if LibMarker.State = LIBSTATE_PENDING then
    Writeln(ErrOutput, LibraryPendingNote(LibMarker, ADbPath, 'drag-lint ' + IndexRemedyFor(AStore, ADbPath, {AResolveOnly=}True)));

  { Every note above is written BEFORE the verb's first stdout line, and most
    are longer than the RTL's 128-byte text buffer, which only flushes per line
    on a console. With stdout and stderr on one pipe (bash, cmd `2>&1`) the tail
    of a note was printed after the results (#27 in plans\correcoes). }
  Flush(ErrOutput);
end;

{ Defined beside AcquireIndexLock: True when THIS process holds ADbPath's index lock. }
function HoldsIndexLock(const ADbPath: string): Boolean; forward;

var GInProgressNoted: string = ''; { lower-cased db paths already noted, ';'-joined }

{ 1.41 IDX-HALFREAD: a reader whose database is being written by an index run RIGHT NOW is
  told so, once per database, on stderr. <db>.indexing.lock is opened DELETE_ON_CLOSE by every
  index run (AcquireIndexLock), so it exists only while a holder lives -- the file walk commits
  every 256 files / 5 s, and between those commits and the end of the calls pass a re-emitted
  file's refs are unresolved. No stdout, no exit code. Guard DLTester DLT.T2f1.IndexHalfreadGuard HR3/HR4. }
procedure NoteIndexRunInProgressOnce(const ADbPath: string);
begin
  var Key: string:= LowerCase(ExpandFileName(ADbPath));
  if (';' + GInProgressNoted).Contains(';' + Key + ';') then Exit;
  if (not TFile.Exists(ADbPath + '.indexing.lock')) or HoldsIndexLock(ADbPath) then Exit;
  GInProgressNoted:= GInProgressNoted + Key + ';';
  Writeln(ErrOutput, Format('NOTE: an index run is writing %s right now -- answers may reflect a partly written ' +
    'index until it finishes.', [ADbPath]));
  Flush(ErrOutput);
end;

var GIncompleteNoted: string = ''; { lower-cased db paths already noted, ';'-joined }

{ 149 IC (148 IX row): a database no index run ever COMPLETED -- an auto-create child killed at its
  timeout after the parse wrote the file, or a --rebuild that did not finish -- is announced by
  EVERY reader, once per database, on stderr. Before, only the run that built it said so, and every
  later run read the half index as complete. The evidence is what CommitIndexerFingerprint writes
  last: no indexer_fingerprint, or rebuild_in_progress still '1'. Silent while an index run holds
  the lock (NoteIndexRunInProgressOnce speaks then, or it is this process's own run). No stdout,
  no exit code. Guard DLTester DLT.T4fs1.AutocreateProjectDb arm N. }
procedure NoteIndexIncompleteOnce(const AStore: ISymbolStore; const ADbPath: string);
begin
  var Key: string:= LowerCase(ExpandFileName(ADbPath));
  if (';' + GIncompleteNoted).Contains(';' + Key + ';') then Exit;
  if IndexRunIsLive(ADbPath) then Exit;
  { 2.6: a run that marked its start and never its end says how far it came; an older database has no mark }
  var RunNote: string:= IndexRunNote(ADbPath, AStore.GetMetaValue(INDEX_RUN_STATE_META_KEY));
  if RunNote <> '' then
  begin
    GIncompleteNoted:= GIncompleteNoted + Key + ';';
    Writeln(ErrOutput, 'NOTE: ' + RunNote);
    Flush(ErrOutput);
    Exit;
  end;
  var Why: string:=
    if AStore.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) = '1' then 'a --rebuild of it did not finish'
    else if AStore.GetMetaValue(INDEXER_FINGERPRINT_META_KEY) = '' then 'no index run ever completed it (no indexer fingerprint)'
    else '';
  if Why = '' then Exit;
  GIncompleteNoted:= GIncompleteNoted + Key + ';';
  Writeln(ErrOutput, Format('NOTE: %s is INCOMPLETE -- %s; answers are short until an index run completes it: ' +
    'drag-lint %s', [ADbPath, Why, RenewIndexArgs(ADbPath, AStore)]));
  Flush(ErrOutput);
end;

function OpenReadOnlyStore(const ADbPath: string; out AOk: Boolean; AQuiet: Boolean = False): ISymbolStore;
var
  Found   : Integer;
  Expected: Integer;
begin
  Result:= TSQLiteSymbolStore.Create(ADbPath, {AReadOnly=}True);
  { 150 SC: the READ gate is IsSchemaReadable (>= SCHEMA_READ_MIN), not current: an index one
    additive version old answers every read verb (spec 2026-11-09-schema-read-compat.md). }
  Result.IsSchemaCurrent(Found, Expected);
  if IsSchemaReadable(Found) then AOk:= True
  else
  begin
    AOk:= False;
    if not AQuiet then
      { Both forms, because at this point the schema is too old to be trusted to
        tell us which kind of database this is -- scan_type may predate it. The
        folder form alone would be refused on a project index.

        ErrOutput, not Writeln. This line went to STDOUT until 2026-09-14, which
        is why AQuiet exists at all: callers emitting JSON or SARIF had to ask to
        be spared a diagnostic that would corrupt the document they were writing.
        A diagnostic belongs on stderr in EVERY output format, where it needs no
        opt-out -- and where the 11 verbs measured printing it to stdout stop
        corrupting machine-readable output. AQuiet is kept: it still lets a
        caller that reports the schema gap ITSELF avoid saying it twice. }
      Writeln(ErrOutput, (if Found = 0 then '' else Format('index schema v%d < v%d: built by an older drag-lint; ', [Found, SCHEMA_READ_MIN]))
                   + SchemaUnreadableReason(Found) + ' (a library index: drag-lint index <dir> --db <db>)');
  end;
  { INDEX FRESHNESS -- the 2026-08-13 owner ruling, warn-only half.
    "A stale DB is not authoritative; the answer is to rescan, not to report."
    Until now nothing said so: a session in THIS repo watched type-name-prefix
    fire on a minutes-old exception class purely because the index had not seen
    it yet, and the finding was plausible, confident and wrong.

    ErrOutput, NOT Writeln -- as the schema line above now is too (both moved
    2026-09-14; the schema one used to go to stdout and corrupt --format sarif,
    which is the reason AQuiet was invented). A note on stderr is safe on every
    output path, so it is not gated on AQuiet.

    Advisory only: no finding, no exit code, no stdout. The ruling's open
    questions -- refuse vs warn vs auto-reindex, and whether the gate lives here
    or per-command -- stay open, and a warning cannot pre-empt them. }
  { 2.2 LSPS7P: --dl-only -- the caller readers of this store ignore every lsp edge (TSQLiteSymbolStore.DlOnly). }
  if GDlOnlyRead then (Result as TSQLiteSymbolStore).DlOnly:= True;
  if AOk then NoteIndexFreshnessOnce(Result, ADbPath);
  NoteIndexRunInProgressOnce(ADbPath);
  if AOk then NoteIndexIncompleteOnce(Result, ADbPath);
end;

var GIndexLocks: TDictionary<string, THandle> = nil;

const
  { A delete-pending lock file is retried this often, this far apart (~2 s). }
  INDEX_LOCK_PENDING_TRIES    = 20;
  INDEX_LOCK_PENDING_SLEEP_MS = 100;

{ ONE INDEX RUN PER DATABASE, REFUSED AT THE START (Gitea drag-lint#17).

  Two `index` runs on one database used to find each other only at the END:
  the second parsed all ~2,000 files and then died on its first big write with
  `FATAL: ... database is locked` (exit 3), after the first had already
  cleared and was refilling the tables -- so for minutes the index answered
  queries with a third of its rows. Measured on ProjectA, 2026-10-09.

  The lock is `<db>.indexing.lock`, opened with NO sharing and DELETE_ON_CLOSE
  and held until the process exits. The operating system releases it when the
  process dies, however it dies, so a killed run never leaves a stale lock
  behind -- the failure mode a PID file would have. Readers (query, lint ...)
  never take it; only the writers that index do. The same process asking again
  for a database it already holds is told yes. }
function AcquireIndexLock(const ADbPath: string; AQuiet: Boolean = False; const AVerb: string = 'index'): Boolean;
begin
  if GIndexLocks = nil then GIndexLocks:= TDictionary<string, THandle>.Create;
  var Key: string:= LowerCase(TPath.GetFullPath(ADbPath));
  if GIndexLocks.ContainsKey(Key) then Exit(True);
  var LockPath: string:= ADbPath + '.indexing.lock';
  { A lock file whose delete is still PENDING -- its holder closed it while a
    scanner or the search indexer still had it open -- answers ACCESS_DENIED
    until that last handle goes. Retry for a moment before calling it a failure. }
  var H: THandle:= INVALID_HANDLE_VALUE;
  var Err: DWORD:= ERROR_SUCCESS;
  for var Attempt: Integer:= 1 to INDEX_LOCK_PENDING_TRIES do
  begin
    H:= CreateFile(PChar(LockPath), GENERIC_WRITE, 0, nil, OPEN_ALWAYS,
      FILE_ATTRIBUTE_NORMAL or FILE_FLAG_DELETE_ON_CLOSE, 0);
    if H <> INVALID_HANDLE_VALUE then Break;
    Err:= GetLastError;
    if (Err <> ERROR_ACCESS_DENIED) or (Attempt = INDEX_LOCK_PENDING_TRIES) then Break;
    Sleep(INDEX_LOCK_PENDING_SLEEP_MS);  // console CLI, no VCL message loop; a 100 ms wait between lock retries
  end;
  if H = INVALID_HANDLE_VALUE then
  begin
    if AQuiet then Exit(False); { the caller words the refusal (index --watch skips a tick) }
    if Err = ERROR_SHARING_VIOLATION then
      Writeln(ErrOutput, Format('ERROR: %s: another index run is writing %s (its lock %s is held). ' +
        'Wait for it to finish -- two runs on one database end with "database is locked" after parsing everything.',
        [AVerb, ADbPath, LockPath]))
    else if Err = ERROR_ACCESS_DENIED then
      Writeln(ErrOutput, Format('ERROR: %s: the lock file %s is still being deleted -- another index run on %s ' +
        'is just finishing, or a scanner holds the file open. Retry in a moment. (%s)',
        [AVerb, LockPath, ADbPath, SysErrorMessage(Err)]))
    else
      Writeln(ErrOutput, Format('ERROR: %s: cannot create the lock file %s: %s', [AVerb, LockPath, SysErrorMessage(Err)]));
    Exit(False);
  end;
  GIndexLocks.Add(Key, H); { held until exit or ReleaseIndexLock; the OS closes and deletes it }
  { 1.39.1: a background warm of this database computes on what this run is about
    to rewrite, and would only find its key moved at the end -- stop it now. }
  StopStaleWarm(ADbPath + RULE_CACHE_WARM_MARKER_SUFFIX);
  { 1.41 WARM-TMP: a warm stopped mid-Save leaves rules-<hash>.json.tmp-<pid>; its writer is gone now. }
  TRuleCache.SweepStaleTmp(ADbPath);
  Result:= True;
end;

{ Gives back the lock AcquireIndexLock took for ADbPath (no-op when this process
  holds none). Called once a run has released its WRITE connection: the rule-cache
  warm that follows only reads, and holding the lock through it (minutes on a large
  project) made a save-reindex or agent reindex of the same database exit 2
  (whole-branch review of 1.39). }
function HoldsIndexLock(const ADbPath: string): Boolean;
begin
  Result:= (GIndexLocks <> nil) and GIndexLocks.ContainsKey(LowerCase(TPath.GetFullPath(ADbPath)));
end;

procedure ReleaseIndexLock(const ADbPath: string);
begin
  if GIndexLocks = nil then Exit;
  var Key: string:= LowerCase(TPath.GetFullPath(ADbPath));
  var H: THandle;
  if not GIndexLocks.TryGetValue(Key, H) then Exit;
  CloseHandle(H);
  GIndexLocks.Remove(Key);
end;

procedure EndCliRunState;
begin
  if GIndexLocks <> nil then
  begin
    for var H: THandle in GIndexLocks.Values do CloseHandle(H);
    GIndexLocks.Clear;
  end;
  GFreshnessNoted := False;
  GFreshnessDb    := '';
  GFreshnessRep   := Default(TFreshnessReport);
  GInProgressNoted:= '';
  GIncompleteNoted:= '';
end;

{ ONE PLACE THAT SAYS WHY THERE IS NO DATABASE (2026-08-26).

  Every consumer below used to test TFile.Exists(DbPath) alone. With the cwd
  default gone DbPath can now legitimately be empty, and 'database not found: '
  with a blank path is not a diagnosis. Worse, TFile.Exists was ALREADY tried as
  the fix for the stray-index problem and changed nothing -- a stray that exists
  passes an existence test. Existence is not sufficiency.

  Returns True when there is nothing to open, having said so -- on STDERR
  (B-21, 2026-10-19: it went to stdout, where a caller parsing the verb's
  answer read the refusal AS the answer). Every caller exits 2 on True.
  Pinned by run_nodb_error_on_stderr.ps1. }
function NoDbResolved(const ADbPath, AVerb: string): Boolean;
begin
  Result:= ADbPath = '';
  if not Result then Exit;
  Writeln(ErrOutput, 'ERROR: ', AVerb, ': no --db was given and no project database resolves here.');
  Writeln(ErrOutput, '       Run "drag-lint resolve-dbs" to list the configured databases,');
  Writeln(ErrOutput, '       or pass --db <file.sqlite> explicitly.');
end;

function ExplicitDbsExist(const AArgs: TArgs; const AVerb: string): Boolean;
var
  I    : Integer;
  P    : string ;
  Shown: string ;
begin
  Result:= True;
  for I:= 0 to High(AArgs.DbPaths) do
  begin
    P:= AArgs.DbPaths[I];
    if TFile.Exists(P) then Continue;
    Result:= False;
    Shown:= if P = '' then '(empty)' else P;
    if AArgs.DbFromConfig then
    begin
      { The user typed no --db: name the file that supplied it (INBOX 2026-09-29 item 5). }
      Writeln(ErrOutput, Format('ERROR: %s: --db #%d of %d (the "db" key of %s) does not exist: %s',
        [AVerb, I + 1, Length(AArgs.DbPaths), AArgs.DbConfigFile, Shown]));
      Writeln(ErrOutput, '       A .drag-lint.json "db" counts as an explicit --db and must be an existing index. ' +
        'Nothing was answered.');
    end
    else
    begin
      Writeln(ErrOutput, Format('ERROR: %s: --db #%d of %d does not exist: %s',
        [AVerb, I + 1, Length(AArgs.DbPaths), Shown]));
      Writeln(ErrOutput, '       An explicit --db must be an existing index. Nothing was answered.');
    end;
    if not DbHintWritten then Writeln(ErrOutput, '       Find it:  drag-lint resolve-dbs --project <x.dproj>   (or --in <x.pas>)');
    Writeln(ErrOutput, '       Build it: drag-lint ' + RenewIndexArgs(Shown));
  end;
  if not Result then Flush(ErrOutput);
end;

function AnyDbSchemaCurrent(const APaths: TArray<string>): Boolean;
var
  Found   : Integer;
  Expected: Integer;
begin
  for var P: string in APaths do
  begin
    try
      var Probe: ISymbolStore:= TSQLiteSymbolStore.Create(P, {AReadOnly=}True);
      Probe.IsSchemaCurrent(Found, Expected);
      if IsSchemaReadable(Found) then Exit(True); // 150 SC: readable counts, as at every read gate
    except  // dl:ok try-except-swallowed@5384 -- probe only: an unopenable store counts as not current; the verb's own open reports it
      on E: Exception do Continue;
    end; // try
  end;
  Result:= False;
end; // function

function DbHoldsNoSchema(const ADbPath: string): Boolean;
begin
  var Found   : Integer;
  var Expected: Integer;
  try
    var Probe: ISymbolStore:= TSQLiteSymbolStore.Create(ADbPath, {AReadOnly=}True);
    Probe.IsSchemaCurrent(Found, Expected);
    Result:= Found = 0;
  except  { probe only: a file that cannot be opened is reported by the verb's own open }
    on Exception do Result:= False;
  end;
end;

function StaleDbRefusesRun(const AArgs: TArgs; const AVerb, ADbPath: string): Boolean;
begin
  Result:= Length(AArgs.DbPaths) > 0;
  if not Result then Exit; { manifest-resolved: a stale sibling is not what was asked for }
  var NoIndex: Boolean:= DbHoldsNoSchema(ADbPath);
  if NoIndex then
    Writeln(ErrOutput, Format('ERROR: %s: the explicit --db holds no index: %s. Nothing was answered.', [AVerb, ADbPath]))
  else
  begin
    Writeln(ErrOutput, Format('ERROR: %s: the explicit --db is at an OLD SCHEMA: %s', [AVerb, ADbPath]));
    Writeln(ErrOutput, '       A stale index is not authoritative. Nothing was answered.');
  end;
  Writeln(ErrOutput, (if NoIndex then '       Build it: drag-lint ' else '       Migrate it: drag-lint ') + RenewIndexArgs(ADbPath) + '   (project index)');
  Writeln(ErrOutput, Format('               or: drag-lint index <dir> --db "%s"                 (library index)', [ADbPath]));
  Flush(ErrOutput);
end;

function ResolveOwnProjectDb(const AManifest: TIndexManifest; const AProjectFile: string;
  out ADb: string; out AClaimants: TArray<string>): TProjectDbMatch;
begin
  Result:= ResolveProjectDb(AManifest, AProjectFile, ADb, AClaimants);
  if Result = pdmAmbiguous then ADb:= ''
  else if (Result = pdmNone) and (AProjectFile <> '') then
    ADb:= TPath.Combine(TPath.Combine(ExtractFilePath(ExpandFileName(AProjectFile)), DRAG_HOME_DIR),
                        TPath.GetFileNameWithoutExtension(AProjectFile) + '.sqlite');
end;

procedure ReportAmbiguousProject(const AVerb, AProjectFile: string; const AClaimants: TArray<string>);
begin
  Writeln(ErrOutput, Format('ERROR: %s: %d manifest sections claim %s -- refusing to guess which index it belongs to.',
                            [AVerb, Length(AClaimants), AProjectFile]));
  for var C: string in AClaimants do Writeln(ErrOutput, '  section: ' + C);
  Writeln(ErrOutput, 'Fix the manifest so exactly one section includes this project file, or pass --db.');
  Flush(ErrOutput);
end;

function LibrarySectionDbs(const AManifest: TIndexManifest): TArray<string>;
var
  Resolver: DRagLint.Project.Resolver.TProjectResolver;
  PS      : TPlanSection;
begin
  Result:= nil;
  Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
  try
    for PS in ResolvePlan(AManifest, nil, Resolver).Items do
      if PS.Mode = smLibrary then Result:= Result + [ExpandFileName(PS.DbPath)];
  finally
    Resolver.Free;
  end; // try
end;

function IsLibrarySectionDb(const ALibraryDbs: TArray<string>; const ADb: string): Boolean;
begin
  Result:= False;
  for var L: string in ALibraryDbs do
    if SameText(L, ExpandFileName(ADb)) then Exit(True);
end;

{ The identity of what this build DERIVES from parses it already holds --
  call_edges, type_ancestors, type_helpers, unit_uses targets.

  SEPARATE FROM THE INDEXER FINGERPRINT ON PURPOSE. That one answers "would this
  build PARSE differently?" and a mismatch costs a ~5 hour re-parse of every
  index. This one answers "would it DERIVE different edges?" and a mismatch
  costs a re-resolve measured in minutes -- `index --resolve-only`. Conflating
  them is what left 42 resolve-write commits, one every 2.2 days, moving nothing
  at all while indexes went quietly stale.

  IT CARRIES NO PLATFORM OR PREPROCESS TOKEN, and that is not an oversight: the
  resolve pass consumes symbols and refs that are already in the database, so
  the platform that produced them is the INDEXER's question and is already
  recorded there. Adding it here would invalidate on a change that cannot alter
  a derived edge. The schema is included because a schema migration can change
  the shape of the very tables this pass writes. }
function ResolverFingerprint(const AStore: ISymbolStore): string;
var
  Found, Expected: Integer;
begin
  AStore.IsSchemaCurrent(Found, Expected);
  Result:= Format('r=%s;schema=%d', [DRAGLINT_RESOLVER_VERSION, Expected]);
end;

function WarmQueryImageName(hProcess: THandle; dwFlags: DWORD; lpExeName: PWideChar;
  var lpdwSize: DWORD): BOOL; stdcall; external kernel32 name 'QueryFullProcessImageNameW';

{ True when A and B name the SAME FILE on disk, compared by volume serial and
  file index rather than by spelling: QueryFullProcessImageName gives the long
  path, while ParamStr(0) keeps whatever spelling the engine was started by --
  an 8.3 short path, or a path through a junction -- so a text compare called
  the engine's own previous warm "another program" and left it running. When
  either file cannot be opened, the spellings are compared after expansion. }
function SameFileIdentity(const A, B: string): Boolean;

  function Identify(const APath: string; out AInfo: TByHandleFileInformation): Boolean;
  var
    H: THandle;
  begin
    Result:= False;
    AInfo:= Default(TByHandleFileInformation);
    H:= CreateFile(PChar(APath), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
      nil, OPEN_EXISTING, 0, 0);
    if H = INVALID_HANDLE_VALUE then Exit;
    try
      Result:= GetFileInformationByHandle(H, AInfo);
    finally
      CloseHandle(H);
    end;
  end;

var
  IA, IB: TByHandleFileInformation;
begin
  Result:=
    if Identify(A, IA) and Identify(B, IB) then
      (IA.dwVolumeSerialNumber = IB.dwVolumeSerialNumber)
        and (IA.nFileIndexHigh = IB.nFileIndexHigh) and (IA.nFileIndexLow = IB.nFileIndexLow)
    else
      SameText(ExpandFileName(A), ExpandFileName(B));
end;

{ ONE BACKGROUND WARM PER DATABASE. Every index run starts a warm, and a warm
  of a large project takes minutes, so an edit-index loop would pile them up --
  measured 2026-10-15: three alive at once after three runs -- and every one
  but the newest throws its result away (the index moved under it). The newest
  therefore stops the previous one, named by AMarker (<db>.rule-cache-warm.pid).
  Only a process running THIS engine's image is stopped: a pid the OS has since
  given to another program is left alone.
  1.39.1: an `index` of the database calls this too (AcquireIndexLock), and a warm
  of ANOTHER engine image is asked first over its control channel -- but only
  when that engine's status names this database and nothing else, the shape of a
  warm; an LSP engine that inherited the pid holds a library beside it. }
procedure StopStaleWarm(const AMarker: string);
const
  IMAGE_NAME_CHARS = MAX_PATH * 4; // QueryFullProcessImageName takes long (\\?\) paths
  STOP_WAIT_MS     = 5000;         // how long the stopped warm gets to release the index
  ASK_CONNECT_MS   = 1000;         // WaitNamedPipe for the warm's control pipe
  STATUS_DB_FIELD  = 4;            // status<TAB>pid<TAB>version<TAB>extractor<TAB>db
var
  Pid : Cardinal          ;
  H   : THandle           ;
  Len : DWORD             ;
  Name: array of WideChar ;
begin
  if not TFile.Exists(AMarker) then Exit;
  try
    Pid:= StrToIntDef(Trim(TFile.ReadAllText(AMarker)), 0);
  except
    on E: EInOutError do Pid:= 0; { another warm is rewriting it: nothing to stop }
  end;
  if (Pid = 0) or (Pid = GetCurrentProcessId) then Exit;
  var Db: string:= ExpandFileName(Copy(AMarker, 1, Length(AMarker) - Length(RULE_CACHE_WARM_MARKER_SUFFIX)));
  var Pipe: string:= ControlPipeNameFor(Pid);
  var Reply, Err: string;
  if ControlRequest(Pipe, CONTROL_MSG_STATUS, ASK_CONNECT_MS, Reply, Err) then
  begin
    var Fields: TArray<string>:= Reply.Split([#9]);
    if (Length(Fields) = STATUS_DB_FIELD + 1) and SameText(ExpandFileName(Fields[STATUS_DB_FIELD]), Db)
      and ControlRequest(Pipe, CONTROL_MSG_SHUTDOWN + #9 + IntToStr(STOP_WAIT_MS), ASK_CONNECT_MS, Reply, Err)
      and StartsText(CONTROL_REPLY_EXITING, Reply) then
    begin
      H:= OpenProcess(SYNCHRONIZE, False, Pid);
      if H <> 0 then
      try
        WaitForSingleObject(H, STOP_WAIT_MS);
      finally
        CloseHandle(H);
      end;
      Exit;
    end;
  end;
  H:= OpenProcess(PROCESS_TERMINATE or SYNCHRONIZE or PROCESS_QUERY_LIMITED_INFORMATION_ACCESS, False, Pid);
  if H = 0 then Exit; { already gone }
  try
    SetLength(Name, IMAGE_NAME_CHARS);
    Len:= Length(Name);
    if WarmQueryImageName(H, 0, @Name[0], Len) and SameFileIdentity(string(PChar(@Name[0])), ParamStr(0))
      and TerminateProcess(H, 1) then
      WaitForSingleObject(H, STOP_WAIT_MS);
  finally
    CloseHandle(H);
  end;
end;

{ 1.27.0 (C9): runs `<this exe> index --project <P> --db <D>` -- the
  incremental, sanctioned refresh -- as a CHILD process, so its progress lines
  never reach convert-apply's stdout (a JSON document). ARx must come from
  ReindexPreview with Status 'dry-run'; it ends 'done' or 'failed' (the exit
  code in Reason). Never raises; a failure leaves the converted files as
  written -- only the index is behind, and Reason names the command. A child
  still running after its limit (ARx.LimitS) is TERMINATED and reported 'failed'
  (a hung re-index must not hang convert-apply, nor a batch's later units);
  SQLite rolls its open transaction back, so the DB is left as it was before
  the child's last commit. }
{ Waits for the child index, telling ARx.OnBeat about every 10 s. WAIT_TIMEOUT = ARx.LimitS is over. }
function WaitForReindexChild(AProcess: THandle; const ARx: TUsesReindex): Cardinal;
const
  { An incremental `index --project` after one unit changed takes seconds
    (fixture) to about a minute (a large project's resolve pass); ten
    minutes is far past either and still bounds a hung child. }
  REINDEX_TIMEOUT_MS = 600000;
  DEFAULT_BEAT_S     = 10; { as LintDirHeartbeat }
begin
  var LimitMs: Int64:= 0;
  if ARx.LimitS > 0 then LimitMs:= Int64(ARx.LimitS) * MSecsPerSec
  { TEST SEAM (148 IX): DRAGLINT_TEST_REINDEX_TIMEOUT_MS shortens the default wait, so a guard can time a child out. }
  else if ARx.LimitS = REINDEX_LIMIT_DEFAULT then
    LimitMs:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_TEST_REINDEX_TIMEOUT_MS'), REINDEX_TIMEOUT_MS);
  var BeatMs: Int64:= Int64(Max(1, StrToIntDef(GetEnvironmentVariable('DRAGLINT_LINT_HEARTBEAT_SECS'), DEFAULT_BEAT_S))) * MSecsPerSec;
  var Watch: TStopwatch:= TStopwatch.StartNew;
  repeat
    var SliceMs: Int64:= BeatMs;
    if LimitMs > 0 then SliceMs:= Max(0, Min(BeatMs, LimitMs - Watch.ElapsedMilliseconds));
    Result:= WaitForSingleObject(AProcess, Cardinal(SliceMs));
    if (Result <> WAIT_TIMEOUT) or ((LimitMs > 0) and (Watch.ElapsedMilliseconds >= LimitMs)) then Exit;
    if Assigned(ARx.OnBeat) then ARx.OnBeat(Watch.ElapsedMilliseconds div MSecsPerSec);
  until False;
end;


function NamesLibrary(const ALibraryDbs: TArray<string>): Boolean;
begin
  Result:= (Length(ALibraryDbs) > 0) and not SameText(ALibraryDbs[0], 'none');
end;

procedure RefreshProjectIndex(var ARx: TUsesReindex);
const
  { how long to wait for a terminated child to actually exit }
  REINDEX_KILL_WAIT_MS = 5000;
  { the exit code a terminated child is given }
  REINDEX_KILLED_EXIT  = 1;
  MS_PER_SECOND        = 1000;
var
  SI      : TStartupInfo;
  PI      : TProcessInformation;
  Cmd     : string;
  ExitCode: Cardinal;
  WaitRes : Cardinal;
  WaitErr : string;
  Watch   : TStopwatch;
begin
  { 2.11: a library the verb names goes to the child; else (nothing named, or `none`, which is about what the verb reads) the
    child gets the library the index was resolved with, because without it every call is resolved anew. }
  var Named: Boolean:= NamesLibrary(ARx.LibraryDbs);
  if ARx.LibraryDbs = nil then
  begin
    var Gone: string:= LibraryGoneOfDb(ARx.Db);
    if Gone <> '' then
    begin
      ARx.Status:= 'failed';
      ARx.Reason:= Gone;
      Exit;
    end;
  end;
  var Args: TArray<string>:= [Format('"%s" index --project "%s" --db "%s"', [ParamStr(0), ARx.Project, ARx.Db]), BuildArgsOfDb(ARx.Db, not Named)];
  if Named or not Args[High(Args)].Contains(' --library-db ') then
    for var Lib: string in ARx.LibraryDbs do Args:= Args + [Format(' --library-db "%s"', [Lib])];
  Cmd:= string.Join('', Args);
  FillChar(SI, SizeOf(SI), 0);
  SI.cb         := SizeOf(SI);
  SI.dwFlags    := STARTF_USESHOWWINDOW;
  SI.wShowWindow:= SW_HIDE;
  Watch:= TStopwatch.StartNew;
  UniqueString(Cmd);
  { suspended until it is in the job: it ends with this process then, also when that is killed, and never holds the index alone }
  if not CreateProcess(nil, PChar(Cmd), nil, nil, False, CREATE_NO_WINDOW or CREATE_SUSPENDED, nil, nil, SI, PI) then  // dl:ok unsafe-shellexecute@6874 -- REVIEWED 2026-12-25 PALGAP28: spawns this executable's own ParamStr(0)
  begin
    ARx.Status:= 'failed';
    ARx.Reason:= Format('could not start the re-index (%s) -- run: drag-lint %s',
      [SysErrorMessage(GetLastError), RenewIndexArgs(ARx.Db, nil, '', ARx.Project)]);
    Exit;
  end;
  AssignToDragLintJob(PI.hProcess);
  ResumeThread(PI.hThread);
  ExitCode:= 0;
  try
    WaitRes:= WaitForReindexChild(PI.hProcess, ARx);
    WaitErr:= if WaitRes = WAIT_FAILED then SysErrorMessage(GetLastError) else '';
    if WaitRes = WAIT_OBJECT_0 then
      GetExitCodeProcess(PI.hProcess, ExitCode)
    else
    begin
      TerminateProcess(PI.hProcess, REINDEX_KILLED_EXIT);
      WaitForSingleObject(PI.hProcess, REINDEX_KILL_WAIT_MS);
    end;
  finally
    CloseHandle(PI.hThread);
    CloseHandle(PI.hProcess);
  end;
  ARx.Ms:= Watch.ElapsedMilliseconds;
  if WaitRes <> WAIT_OBJECT_0 then
  begin
    ARx.Status:= 'failed';
    ARx.TimedOut:= WaitRes = WAIT_TIMEOUT;
    ARx.Remains:= ReindexRemains(ARx.Db);
    ARx.Reason:= Format('%s -- the child was terminated%s; run: drag-lint %s',
      [if ARx.TimedOut then Format('index did not finish within %d s', [ARx.Ms div MS_PER_SECOND])
       else 'waiting for the index failed (' + WaitErr + ')', if ARx.Remains = '' then '' else ', ' + ARx.Remains,
       RenewIndexArgs(ARx.Db, nil, '', ARx.Project)]);
  end
  else if ExitCode = 0 then ARx.Status:= 'done'
  else
  begin
    ARx.Status:= 'failed';
    ARx.Reason:= Format('index exited %d -- run: drag-lint %s', [ExitCode, RenewIndexArgs(ARx.Db, nil, '', ARx.Project)]);
  end;
end;

{ The multi-project rename's reindex callback (RefreshOwner's AReindex): an
  incremental `index --project <AProjectFile> --db <ADbPath>` in a CHILD
  engine, never the folder form. A child, not DoIndex in-process, because
  DoIndex writes its progress to STDOUT, which is the lint run's output (and,
  under --json, a JSON document). True when the child exited 0; on failure its
  reason goes to stderr and RefreshOwner reports the owner unverified. }
function ReindexOwnerProject(const AProjectFile, ADbPath: string; const AVerb: string; const ALibraryDbs: TArray<string>): Boolean;
var
  Rx: TUsesReindex;
begin
  Rx        := Default(TUsesReindex);
  Rx.Project:= AProjectFile;
  Rx.Db     := ADbPath;
  Rx.LibraryDbs:= ALibraryDbs;
  RefreshProjectIndex(Rx);
  Result:= Rx.Status = 'done';
  { 149 IC: AVerb names the caller -- the auto-create path printed 'rename:' too (148 IX). }
  if not Result then Writeln(ErrOutput, 'drag-lint: ' + AVerb + ': reindex failed -- ' + Rx.Reason);
end;

procedure ReportNotFoundFor(AJson: Boolean; const AMsg: string);
begin
  if AJson then
  begin
    NoteCliMessage(AMsg); { 2.8 JSON28: the document DRagLint.CLI.JsonGuard writes carries it }
    Writeln(ErrOutput, AMsg);
  end
  else Writeln(AMsg);
end; // procedure

// WRITABLE open (same schema-current guard as OpenReadOnlyStore). Used by
// proptree's default (automatic) write-back so a type recovered by the lazy
// ancestry-bridge is memoized back into the index. Exception-safe: a writable
// open that throws (read-only file, exclusive lock) returns AOk=False + nil so
// the caller can fall back to a read-only open -- the ancestry RESOLUTION still
// works, only the (best-effort) memoization is skipped. NOTE: a normal proptree
// query now opens writable by default; --no-write-back forces read-only.
function OpenWritableStore(const ADbPath: string; out AOk: Boolean): ISymbolStore;
var
  Found   : Integer;
  Expected: Integer;
begin
  AOk:= False;
  try
    Result:= TSQLiteSymbolStore.Create(ADbPath, {AReadOnly=}False);
  except  // dl:ok bare-except@db13 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
    Result:= nil;
    Exit; // writable open failed (locked / read-only file) -> caller falls back
  end;
  if Result.IsSchemaCurrent(Found, Expected) then AOk:= True
  { ErrOutput for the same reason as OpenReadOnlyStore's twin above: proptree
    opens WRITABLE by default, so this -- not that one -- is the line a stale
    `proptree --db <old>` actually printed, and it printed it onto stdout. }
  else
  begin
    AOk:= False;
    Writeln(ErrOutput, Format('index schema v%d < v%d: run "drag-lint index <dir> --db <db>" to migrate', [Found, Expected]));
  end;
end;

{ XERJ item 2: the one place a capped list says so. AOmitted is the number of
  rows the cap hid (a lower bound when AAtLeast: the reader fetched cap + 1).
  AJson, when given, receives `omitted` and `cap` keys (always, 0 included, so
  a consumer can read them unconditionally). Without it the note is a text line
  -- on STDERR when the verb's stdout is a bare JSON array (AAsJsonStream), so
  the array stays parseable. The exit code is never touched here. }
procedure ReportCap(AOmitted, ACap: Integer; AAtLeast: Boolean; const AFlag: string; ARerun: Integer; AJson: TJSONObject; AAsJsonStream: Boolean);
begin
  if AJson <> nil then
  begin
    AJson.AddPair('omitted', TJSONNumber.Create(Max(0, AOmitted)));
    AJson.AddPair('cap'    , TJSONNumber.Create(ACap));
    if AAtLeast and (AOmitted > 0) then AJson.AddPair('omitted_is_lower_bound', TJSONBool.Create(True));
    Exit;
  end;
  if AOmitted <= 0 then Exit;
  if AAsJsonStream then Writeln(ErrOutput, CapOmittedNote(AOmitted, ACap, AAtLeast, AFlag, ARerun))
  else Writeln(CapOmittedNote(AOmitted, ACap, AAtLeast, AFlag, ARerun));
end; // procedure

function LastSegmentAfter(const S: string; ASep: Char): string;
var
  DotPos: Integer;
begin
  DotPos:= LastDelimiter(ASep, S);
  Result:= if DotPos > 0 then Copy(S, DotPos + 1, MaxInt) else S;
end;

procedure ReportNotFound(const AArgs: TArgs; const AMsg: string);
begin
  ReportNotFoundFor(AArgs.AsJson, AMsg);
end; // procedure

function EngineIsStray: Boolean;
begin
  var EngineDir: string:= ExtractFilePath(ParamStr(0));
  Result:= not (TManifestIO.EngineIsDeployed(EngineDir) or TManifestIO.EngineIsInstalled(EngineDir) or TManifestIO.IsIsolated(EngineDir));
end;

function StrayEngineConfigWriteRefused(const AVerb, AKey, AConfigFile: string): Boolean;
begin
  var EngineDir: string:= ExtractFilePath(ParamStr(0));
  Result:= EngineIsStray;
  if not Result then Exit;
  Writeln(ErrOutput, Format('ERROR: %s: refusing to write -- the "%s" key of %s chose the target, and this engine (%s) is neither ' +
    'the deployed build (third_party\dll-win32 or dll-win64), an installed engine (layout v2 / Program Files) nor isolated ("isolated": true in its own drag-lint.json). ' +
    'Pass --db <file.sqlite> (or --repo <file>) explicitly, or add "isolated": true to this engine''s drag-lint.json. ' +
    'Nothing was written; exit 2.', [AVerb, AKey, AConfigFile, EngineDir]));
end;

{ 2.4 ISOWRITE25: the silent twin of ForeignDbWriteRefused, installed as GWriteOpenGuard (initialization below): True only for
  an isolated engine copy and a DB a machine manifest names; no message. The store then opens read-only (query_only), so a
  library opened for reading cannot be converted to WAL or checkpointed. Unit-private. }
function ForeignDbWriteOpenBlocked(const ADbPath: string): Boolean;
begin
  var EngineDir: string:= ExtractFilePath(ParamStr(0));
  var ManifestFile, Section: string;
  if not TManifestIO.IsIsolated(EngineDir) then Exit(False);
  Result:= TManifestIO.ForeignDbOwner(EngineDir, ADbPath, ManifestFile, Section);
end;

function ForeignDbWriteRefused(const AVerb, ADbPath: string): Boolean;
begin
  var EngineDir: string:= ExtractFilePath(ParamStr(0));
  var ManifestFile, Section: string;
  if not TManifestIO.IsIsolated(EngineDir) then Exit(False);
  Result:= TManifestIO.ForeignDbOwner(EngineDir, ADbPath, ManifestFile, Section);
  if not Result then Exit;
  Writeln(ErrOutput, Format('ERROR: %s: refusing to write %s -- the machine manifest %s names it as the database of ' +
    'section "%s", and this engine (%s) is an isolated copy. Write a copy under this engine''s own paths instead. ' +
    'Nothing was written; exit 2.', [AVerb, ADbPath, ManifestFile, Section, EngineDir]));
end;

function ConfigDbRedirectsWrite(const AVerb: string; const AArgs: TArgs; const ATarget: string): Boolean;
begin
  Result:= False;
  if not AArgs.DbFromConfig then Exit;
  { 2.3 ISOGUARD2: a stray engine copy never writes a db a defaults file chose, whoever owns the target. }
  if StrayEngineConfigWriteRefused(AVerb, 'db', AArgs.DbConfigFile) then Exit(True);
  if ATarget <> '' then
  begin
    var CfgDir: string:= IncludeTrailingPathDelimiter(TPath.GetFullPath(ExtractFilePath(AArgs.DbConfigFile)));
    if IncludeTrailingPathDelimiter(TPath.GetFullPath(ATarget)).StartsWith(CfgDir, True) then Exit;
  end;
  Writeln(ErrOutput, Format('ERROR: %s: refusing to write the database named by the "db" key of %s -- ' +
    'that file''s tree does not own this target. Pass --db <file.sqlite> to choose the database.',
    [AVerb, AArgs.DbConfigFile]));
  Result:= True;
end;

function IndexSectionCommand(const AItem: TPlanSection; const AConfigPath: string): string;
begin
  Result:= 'drag-lint index --all --only ' + (if AItem.Name.Contains(' ') or AItem.Name.Contains('"') then '"' + AItem.Name.Replace('"', '\"') + '"' else AItem.Name);
  if AItem.Platform <> '' then Result:= Result + ' --platform ' + AItem.Platform;
  if AConfigPath <> '' then Result:= Result + ' --config ' + AnsiQuotedStr(TPath.GetFullPath(AConfigPath), '"');
end;

procedure SplitConsumerDbs(const AArgs: TArgs; const ADbs: TArray<string>; out AProjectDb, ALibraryDb: string);
var
  LibDbs: TArray<string>;
begin
  AProjectDb:= '';
  ALibraryDb:= '';
  LibDbs    := nil;
  try
    LibDbs:= LibrarySectionDbs(TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir));
  except
    on E: Exception do
    begin
      LibDbs:= nil;
      Writeln(ErrOutput, Format('NOTE: could not load the manifest (%s: %s); no database is treated as the library.',
                                [E.ClassName, E.Message]));
    end;
  end; // try
  for var D: string in ADbs do
  begin
    if not TFile.Exists(D) then Continue;
    var IsLib: Boolean:= IsLibrarySectionDb(LibDbs, D);
    if (ALibraryDb = '') and IsLib then ALibraryDb:= D;
    if (AProjectDb = '') and ((Length(AArgs.DbPaths) > 0) or not IsLib) then AProjectDb:= D;
  end;
end;

function FirstProjectDb(const AArgs: TArgs; const ADbs: TArray<string>): string;
var
  LibDb: string;
begin
  SplitConsumerDbs(AArgs, ADbs, Result, LibDb);
end;

initialization
  GWriteOpenGuard:= ForeignDbWriteOpenBlocked; { 2.4 ISOWRITE25: isolated copy vs a machine-manifest DB, for every store a verb opens }

end.
