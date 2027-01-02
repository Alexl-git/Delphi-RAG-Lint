program ChartsTests;

{ DUnitX console runner for the engine-side charts units under src\charts (diff
  core, report adapters, compare, renderers). Build and run through
  tests\charts\run_charts_tests.ps1.

  `ChartsTests --filter <prefix>` runs only the fixtures whose full name starts
  with <prefix> (DUnitX TNameFilter), e.g. `--filter ChartsTests.Diff`.

  Each later task appends its src\charts unit and its ChartsTests.<Name> case
  unit to the uses list below, one per line. }

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  System.SysUtils
  , DUnitX.TestFramework
  , DUnitX.Filters
  , DUnitX.Loggers.Console
  , DRagLint.Charts.Diff in '..\..\src\charts\DRagLint.Charts.Diff.pas'
  , ChartsTests.Diff in 'ChartsTests.Diff.pas'
  , DRagLint.Charts.ReportHeader in '..\..\src\charts\DRagLint.Charts.ReportHeader.pas'
  , ChartsTests.ReportHeader in 'ChartsTests.ReportHeader.pas'
  , DRagLint.Charts.DocInsight in '..\..\src\charts\DRagLint.Charts.DocInsight.pas'
  , ChartsTests.DocInsight in 'ChartsTests.DocInsight.pas'
  , DRagLint.Charts.Adapter.Text in '..\..\src\charts\DRagLint.Charts.Adapter.Text.pas'
  , ChartsTests.AdapterText in 'ChartsTests.AdapterText.pas'
  , DRagLint.Charts.Adapter.FormsCsv in '..\..\src\charts\DRagLint.Charts.Adapter.FormsCsv.pas'
  , DRagLint.Charts.Adapter.Graph in '..\..\src\charts\DRagLint.Charts.Adapter.Graph.pas'
  , DRagLint.Charts.Adapter.Grid in '..\..\src\charts\DRagLint.Charts.Adapter.Grid.pas'
  , DRagLint.Charts.BoxText in '..\..\src\charts\DRagLint.Charts.BoxText.pas'
   , DRagLint.Charts.LaneLayout in '..\..\src\charts\DRagLint.Charts.LaneLayout.pas'
  , DRagLint.Charts.Adapters in '..\..\src\charts\DRagLint.Charts.Adapters.pas'
  , ChartsTests.Adapters in 'ChartsTests.Adapters.pas'
  , DRagLint.Charts.Process in '..\..\src\charts\DRagLint.Charts.Process.pas'
  , DRagLint.Charts.Producer in '..\..\src\charts\DRagLint.Charts.Producer.pas'
  , ChartsTests.Process in 'ChartsTests.Process.pas'
  , DRagLint.Charts.Remarks in '..\..\src\charts\DRagLint.Charts.Remarks.pas'
  , DRagLint.Charts.Snapshot in '..\..\src\charts\DRagLint.Charts.Snapshot.pas'
  , ChartsTests.RemarksSnapshot in 'ChartsTests.RemarksSnapshot.pas'
  , DRagLint.Charts.Compare in '..\..\src\charts\DRagLint.Charts.Compare.pas'
  , ChartsTests.Compare in 'ChartsTests.Compare.pas'
  , DRagLint.Charts.Render in '..\..\src\charts\DRagLint.Charts.Render.pas'
  , ChartsTests.Render in 'ChartsTests.Render.pas'
  , DRagLint.Charts.Text in '..\..\src\charts\DRagLint.Charts.Text.pas'
  , ChartsTests.CoreText in 'ChartsTests.CoreText.pas'
  , DRagLint.Charts.Index in '..\..\src\charts\DRagLint.Charts.Index.pas'
  , ChartsTests.CoreIndex in 'ChartsTests.CoreIndex.pas'
  , DRagLint.Charts.Source in '..\..\src\charts\DRagLint.Charts.Source.pas'
  , ChartsTests.CoreSource in 'ChartsTests.CoreSource.pas'
  , DRagLint.Charts.Tools in '..\..\src\charts\DRagLint.Charts.Tools.pas'
  , ChartsTests.CoreTools in 'ChartsTests.CoreTools.pas'
  , DRagLint.Charts.Dot in '..\..\src\charts\DRagLint.Charts.Dot.pas'
  , DRagLint.Charts.Viewer in '..\..\src\charts\DRagLint.Charts.Viewer.pas'
  , DRagLint.Charts.Picture in '..\..\src\charts\DRagLint.Charts.Picture.pas'
  , ChartsTests.CoreDot in 'ChartsTests.CoreDot.pas'
  , ChartsTests.Viewer in 'ChartsTests.Viewer.pas'
  , DRagLint.Charts.Checks in '..\..\src\charts\DRagLint.Charts.Checks.pas'
  , ChartsTests.CoreChecks in 'ChartsTests.CoreChecks.pas'
  , ChartsTests.CoreMemberAccess in 'ChartsTests.CoreMemberAccess.pas'
  , ChartsTests.CoreTraceFormA in 'ChartsTests.CoreTraceFormA.pas'
  , ChartsTests.CoreTraceShim in 'ChartsTests.CoreTraceShim.pas'
  , ChartsTests.CoreTraceAnchor in 'ChartsTests.CoreTraceAnchor.pas'
  , ChartsTests.CoreTraceWalk in 'ChartsTests.CoreTraceWalk.pas'
  , DRagLint.Charts.Sql in '..\..\src\charts\DRagLint.Charts.Sql.pas'
  , ChartsTests.CoreSql in 'ChartsTests.CoreSql.pas'
  , DRagLint.Charts.Columns in '..\..\src\charts\DRagLint.Charts.Columns.pas'
  , ChartsTests.CoreColumns in 'ChartsTests.CoreColumns.pas'
  , DRagLint.Charts.Chain in '..\..\src\charts\DRagLint.Charts.Chain.pas'
  , ChartsTests.CoreChain in 'ChartsTests.CoreChain.pas'
  , DRagLint.Charts.Exceptions in '..\..\src\charts\DRagLint.Charts.Exceptions.pas'
  , ChartsTests.CoreExceptions in 'ChartsTests.CoreExceptions.pas'
  , DRagLint.Charts.PsSort in '..\..\src\charts\DRagLint.Charts.PsSort.pas'
  , ChartsTests.PsSort in 'ChartsTests.PsSort.pas'
  , DRagLint.Charts.Question in '..\..\src\charts\DRagLint.Charts.Question.pas'
  , DRagLint.Charts.Ask in '..\..\src\charts\DRagLint.Charts.Ask.pas'
  , DRagLint.Charts.Facts in '..\..\src\charts\DRagLint.Charts.Facts.pas'
  , ChartsTests.Question in 'ChartsTests.Question.pas'
  , DRagLint.Charts.Q.TouchesTables in '..\..\src\charts\DRagLint.Charts.Q.TouchesTables.pas'
  , DRagLint.Charts.Q.ShownWhere in '..\..\src\charts\DRagLint.Charts.Q.ShownWhere.pas'
  , DRagLint.Charts.Q.Deps in '..\..\src\charts\DRagLint.Charts.Q.Deps.pas'
  , DRagLint.Charts.Q.ClassSurface in '..\..\src\charts\DRagLint.Charts.Q.ClassSurface.pas'
  , DRagLint.Charts.Q.EventWiring in '..\..\src\charts\DRagLint.Charts.Q.EventWiring.pas'
  , DRagLint.Charts.TestShow in '..\..\src\charts\DRagLint.Charts.TestShow.pas' { v210 N21: used by Q.TestedBy }
  , DRagLint.Charts.Q.TestedBy in '..\..\src\charts\DRagLint.Charts.Q.TestedBy.pas'
  , DRagLint.Charts.Q.ChangeImpact in '..\..\src\charts\DRagLint.Charts.Q.ChangeImpact.pas'
  , DRagLint.Charts.Q.CrossesBoundary in '..\..\src\charts\DRagLint.Charts.Q.CrossesBoundary.pas'
  , DRagLint.Charts.Q.ProtocolTrace in '..\..\src\charts\DRagLint.Charts.Q.ProtocolTrace.pas'
  , DRagLint.Charts.Q.Lifecycle in '..\..\src\charts\DRagLint.Charts.Q.Lifecycle.pas'
  , DRagLint.Charts.Q.Effects in '..\..\src\charts\DRagLint.Charts.Q.Effects.pas'
  , DRagLint.Charts.Q.FeedsFrom in '..\..\src\charts\DRagLint.Charts.Q.FeedsFrom.pas'
  , DRagLint.Charts.Q.LandsWhere in '..\..\src\charts\DRagLint.Charts.Q.LandsWhere.pas'
  , DRagLint.Charts.Q.Consumers in '..\..\src\charts\DRagLint.Charts.Q.Consumers.pas'
  , DRagLint.Charts.Q.ExceptionPaths in '..\..\src\charts\DRagLint.Charts.Q.ExceptionPaths.pas'
  , DRagLint.Charts.Q.WhoCalls in '..\..\src\charts\DRagLint.Charts.Q.WhoCalls.pas'
  , DRagLint.Charts.Q.Butterfly in '..\..\src\charts\DRagLint.Charts.Q.Butterfly.pas'
  , DRagLint.Charts.Q.Hierarchy in '..\..\src\charts\DRagLint.Charts.Q.Hierarchy.pas'
  , DRagLint.Charts.Q.Implementors in '..\..\src\charts\DRagLint.Charts.Q.Implementors.pas'
  , DRagLint.Charts.Q.Wiring in '..\..\src\charts\DRagLint.Charts.Q.Wiring.pas'
  , DRagLint.Charts.Overload in '..\..\src\charts\DRagLint.Charts.Overload.pas'
  , DRagLint.Charts.Q.Path in '..\..\src\charts\DRagLint.Charts.Q.Path.pas'
  , DRagLint.Charts.Q.Architecture in '..\..\src\charts\DRagLint.Charts.Q.Architecture.pas'
  , DRagLint.Charts.Q.Cycles in '..\..\src\charts\DRagLint.Charts.Q.Cycles.pas'
  , DRagLint.Charts.MemberAccess in '..\..\src\charts\DRagLint.Charts.MemberAccess.pas'
  , DRagLint.Charts.Q.MemberAccess in '..\..\src\charts\DRagLint.Charts.Q.MemberAccess.pas'
  , DRagLint.Charts.Trace.FormA in '..\..\src\charts\DRagLint.Charts.Trace.FormA.pas'
  , DRagLint.Charts.Trace.Shim in '..\..\src\charts\DRagLint.Charts.Trace.Shim.pas'
  , DRagLint.Charts.Trace.Payload in '..\..\src\charts\DRagLint.Charts.Trace.Payload.pas'
  , DRagLint.Charts.CallCond in '..\..\src\charts\DRagLint.Charts.CallCond.pas'
  , DRagLint.Charts.Trace.Branches in '..\..\src\charts\DRagLint.Charts.Trace.Branches.pas'
  , DRagLint.Charts.Trace.Anchor in '..\..\src\charts\DRagLint.Charts.Trace.Anchor.pas'
  , DRagLint.Charts.Trace.Calc in '..\..\src\charts\DRagLint.Charts.Trace.Calc.pas'
  , DRagLint.Charts.Trace.Walk in '..\..\src\charts\DRagLint.Charts.Trace.Walk.pas'
  , DRagLint.Charts.Trace.Chart in '..\..\src\charts\DRagLint.Charts.Trace.Chart.pas'
  , DRagLint.Charts.Trace.DataFlow in '..\..\src\charts\DRagLint.Charts.Trace.DataFlow.pas'
  , DRagLint.Charts.Q.RoundTrip in '..\..\src\charts\DRagLint.Charts.Q.RoundTrip.pas'
  , DRagLint.Charts.Q.ClassDiagram in '..\..\src\charts\DRagLint.Charts.Q.ClassDiagram.pas'
  , DRagLint.Charts.Q.Sequence in '..\..\src\charts\DRagLint.Charts.Q.Sequence.pas'
  , DRagLint.Charts.Q.ControlFlow in '..\..\src\charts\DRagLint.Charts.Q.ControlFlow.pas'
  , DRagLint.Charts.Q.SentNotHandled in '..\..\src\charts\DRagLint.Charts.Q.SentNotHandled.pas'
  , DRagLint.Charts.Q.DepMatrix in '..\..\src\charts\DRagLint.Charts.Q.DepMatrix.pas'
  , DRagLint.Charts.Q.MainSequence in '..\..\src\charts\DRagLint.Charts.Q.MainSequence.pas'
  , DRagLint.Charts.Q.ArchDelta in '..\..\src\charts\DRagLint.Charts.Q.ArchDelta.pas'
  , DRagLint.CLI.Coverage in '..\..\src\cli\DRagLint.CLI.Coverage.pas'
  , DRagLint.Report.TestResults in '..\..\src\report\DRagLint.Report.TestResults.pas' { v210 N20 }
  , DRagLint.CLI.Tests in '..\..\src\cli\DRagLint.CLI.Tests.pas' { v210 N20: used by Charts.TestShow / Q.TestedBy }
  , DRagLint.Ai.Credentials in '..\..\src\ai\DRagLint.Ai.Credentials.pas' { v220 AIDESC2: used by Charts.AskVerb }
  , DRagLint.Ai.Describe in '..\..\src\ai\DRagLint.Ai.Describe.pas' { v220 AIDESC2: used by Charts.AskVerb }
  , DRagLint.Charts.Q.Risk in '..\..\src\charts\DRagLint.Charts.Q.Risk.pas'
  , DRagLint.Charts.Q.Hotspots in '..\..\src\charts\DRagLint.Charts.Q.Hotspots.pas'
  , DRagLint.Charts.Q.ChangeCoupling in '..\..\src\charts\DRagLint.Charts.Q.ChangeCoupling.pas'
  , DRagLint.Charts.Q.KnowledgeMap in '..\..\src\charts\DRagLint.Charts.Q.KnowledgeMap.pas'
  , DRagLint.Core.DelphiName in '..\..\src\core\DRagLint.Core.DelphiName.pas'
  , DRagLint.Core.NameRegEx in '..\..\src\core\DRagLint.Core.NameRegEx.pas'
  , DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas'
  , DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas'
  , DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas'
  , DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas'
  , DRagLint.Charts.Q.ContainerMap in '..\..\src\charts\DRagLint.Charts.Q.ContainerMap.pas'
  , DRagLint.Charts.Q.FieldJourney in '..\..\src\charts\DRagLint.Charts.Q.FieldJourney.pas'
  , DRagLint.Charts.FormData in '..\..\src\charts\DRagLint.Charts.FormData.pas'
  , DRagLint.Charts.Q.FormDataMap in '..\..\src\charts\DRagLint.Charts.Q.FormDataMap.pas'
  , DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas'
  , DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas'
  , DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas'
  , DRagLint.FieldRepo.Locate in '..\..\src\sql\DRagLint.FieldRepo.Locate.pas'
  , DRagLint.FieldRepo.RelationGraph in '..\..\src\sql\DRagLint.FieldRepo.RelationGraph.pas'
  , DRagLint.FieldRepo.RelationRepo in '..\..\src\sql\DRagLint.FieldRepo.RelationRepo.pas'
  , DRagLint.Charts.Q.TableRelations in '..\..\src\charts\DRagLint.Charts.Q.TableRelations.pas'
  , DRagLint.Charts.Q.FindingsMap in '..\..\src\charts\DRagLint.Charts.Q.FindingsMap.pas'
  , DRagLint.Charts.Q.ThreadMap in '..\..\src\charts\DRagLint.Charts.Q.ThreadMap.pas'
  , DRagLint.Charts.DataModule in '..\..\src\charts\DRagLint.Charts.DataModule.pas'
  , DRagLint.Query.DfmRefs in '..\..\src\query\DRagLint.Query.DfmRefs.pas'
  , DRagLint.Charts.Q.DataModuleMap in '..\..\src\charts\DRagLint.Charts.Q.DataModuleMap.pas'
  , ChartsTests.CoreTraceChart in 'ChartsTests.CoreTraceChart.pas'
  , ChartsTests.Questions in 'ChartsTests.Questions.pas'
  , DRagLint.Charts.Pairs in '..\..\src\charts\DRagLint.Charts.Pairs.pas'
  , DRagLint.Charts.Producer.Delphi in '..\..\src\charts\DRagLint.Charts.Producer.Delphi.pas'
  , ChartsTests.ProducerDelphi in 'ChartsTests.ProducerDelphi.pas'
  , DRagLint.Charts.AskJson in '..\..\src\charts\DRagLint.Charts.AskJson.pas'
  , DRagLint.Charts.AskVerb in '..\..\src\charts\DRagLint.Charts.AskVerb.pas'
  , ChartsTests.AskVerb in 'ChartsTests.AskVerb.pas'
  ,
  DRagLint.Analysis.Cfg in '..\..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Analysis.DataFlow in '..\..\src\analysis\DRagLint.Analysis.DataFlow.pas',
  DRagLint.Analysis.Flow.Lattices in '..\..\src\analysis\DRagLint.Analysis.Flow.Lattices.pas',
  DRagLint.Analysis.Purity in '..\..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Analysis.StructWalk in '..\..\src\analysis\DRagLint.Analysis.StructWalk.pas',
  DRagLint.Analysis.UnitNames in '..\..\src\analysis\DRagLint.Analysis.UnitNames.pas',
  DRagLint.CLI.DbArg in '..\..\src\cli\DRagLint.CLI.DbArg.pas',
  DRagLint.CLI.Common in '..\..\src\cli\DRagLint.CLI.Common.pas',
  DRagLint.CLI.EdgeMode in '..\..\src\cli\DRagLint.CLI.EdgeMode.pas',
  DRagLint.CLI.HelpText in '..\..\src\cli\DRagLint.CLI.HelpText.pas',
  DRagLint.CLI.LibraryMarker in '..\..\src\cli\DRagLint.CLI.LibraryMarker.pas',
  DRagLint.CLI.Metrics in '..\..\src\cli\DRagLint.CLI.Metrics.pas',
  DRagLint.CLI.RenewHint in '..\..\src\cli\DRagLint.CLI.RenewHint.pas',
  DRagLint.CLI.TeamExport in '..\..\src\cli\DRagLint.CLI.TeamExport.pas',
  DRagLint.Hover.Renderer in '..\..\src\cli\DRagLint.Hover.Renderer.pas',
  DRagLint.Hover.Returns in '..\..\src\cli\DRagLint.Hover.Returns.pas',
  DRagLint.Core.CliError in '..\..\src\core\DRagLint.Core.CliError.pas',
  DRagLint.Core.ControlChannel in '..\..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.FileTime in '..\..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.IndexRunState in '..\..\src\core\DRagLint.Core.IndexRunState.pas',
  DRagLint.Core.Interfaces in '..\..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.JobObject in '..\..\src\core\DRagLint.Core.JobObject.pas',
  DRagLint.Core.JsonFile in '..\..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.LintBudget in '..\..\src\core\DRagLint.Core.LintBudget.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.Notices in '..\..\src\core\DRagLint.Core.Notices.pas',
  DRagLint.Core.OutputEncoding in '..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.StudioEnv in '..\..\src\core\DRagLint.Core.StudioEnv.pas',
  DRagLint.Core.TextBlocks in '..\..\src\core\DRagLint.Core.TextBlocks.pas',
  DRagLint.Core.CodeTokens in '..\..\src\core\DRagLint.Core.CodeTokens.pas',
  DRagLint.Core.Versions in '..\..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Project.Coherence in '..\..\src\core\DRagLint.Project.Coherence.pas',
  DRagLint.Project.Members in '..\..\src\core\DRagLint.Project.Members.pas',
  DRagLint.Diagnostics.AstChecks in '..\..\src\diagnostics\DRagLint.Diagnostics.AstChecks.pas',
  DRagLint.Diagnostics.CloneChecks in '..\..\src\diagnostics\DRagLint.Diagnostics.CloneChecks.pas',
  DRagLint.Diagnostics.CompileCheck in '..\..\src\diagnostics\DRagLint.Diagnostics.CompileCheck.pas',
  DRagLint.Diagnostics.FlowChecks in '..\..\src\diagnostics\DRagLint.Diagnostics.FlowChecks.pas',
  DRagLint.Diagnostics.FreedUse in '..\..\src\diagnostics\DRagLint.Diagnostics.FreedUse.pas',
  DRagLint.Diagnostics.ParseCache in '..\..\src\diagnostics\DRagLint.Diagnostics.ParseCache.pas',
  DRagLint.Diagnostics.TestUnits in '..\..\src\diagnostics\DRagLint.Diagnostics.TestUnits.pas',
  DRagLint.Diagnostics.TextOrigin in '..\..\src\diagnostics\DRagLint.Diagnostics.TextOrigin.pas',
  DRagLint.Doc.CoveredBy in '..\..\src\doc\DRagLint.Doc.CoveredBy.pas',
  DRagLint.Doc.Facts in '..\..\src\doc\DRagLint.Doc.Facts.pas',
  DRagLint.Doc.GitSince in '..\..\src\doc\DRagLint.Doc.GitSince.pas',
  DRagLint.Doc.Harvest in '..\..\src\doc\DRagLint.Doc.Harvest.pas',
  DRagLint.Doc.ProjectTags in '..\..\src\doc\DRagLint.Doc.ProjectTags.pas',
  DRagLint.Doc.Regions in '..\..\src\doc\DRagLint.Doc.Regions.pas',
  DRagLint.Doc.SharedFacts in '..\..\src\doc\DRagLint.Doc.SharedFacts.pas',
  DRagLint.Doc.SymbolFacts in '..\..\src\doc\DRagLint.Doc.SymbolFacts.pas',
  DRagLint.Doc.Wiki in '..\..\src\doc\DRagLint.Doc.Wiki.pas',
  DRagLint.Index.CallResolver in '..\..\src\index\DRagLint.Index.CallResolver.pas',
  DRagLint.Index.Closure in '..\..\src\index\DRagLint.Index.Closure.pas',
  DRagLint.Index.DispatchResolver in '..\..\src\index\DRagLint.Index.DispatchResolver.pas',
  DRagLint.Index.Freshness in '..\..\src\index\DRagLint.Index.Freshness.pas',
  DRagLint.Index.Glob in '..\..\src\index\DRagLint.Index.Glob.pas',
  DRagLint.Index.IncludeUses in '..\..\src\index\DRagLint.Index.IncludeUses.pas',
  DRagLint.Index.LibraryOracle.Lookup in '..\..\src\index\DRagLint.Index.LibraryOracle.Lookup.pas',
  DRagLint.Index.LibraryOracle in '..\..\src\index\DRagLint.Index.LibraryOracle.pas',
  DRagLint.Index.Manifest in '..\..\src\index\DRagLint.Index.Manifest.pas',
  DRagLint.Index.Plan in '..\..\src\index\DRagLint.Index.Plan.pas',
  DRagLint.Lint.Baseline in '..\..\src\lint\DRagLint.Lint.Baseline.pas',
  DRagLint.Lint.Compliance in '..\..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.Config in '..\..\src\lint\DRagLint.Lint.Config.pas',
  DRagLint.Lint.MarkerHash in '..\..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.ProjectChecks.Parse in '..\..\src\lint\DRagLint.Lint.ProjectChecks.Parse.pas',
  DRagLint.Lint.RefTypeRules in '..\..\src\lint\DRagLint.Lint.RefTypeRules.pas',
  DRagLint.Lint.ReviewMarker in '..\..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.Lint.RuleCache in '..\..\src\lint\DRagLint.Lint.RuleCache.pas',
  DRagLint.Lint.BodyShape in '..\..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.RuleCatalog in '..\..\src\lint\DRagLint.Lint.RuleCatalog.pas',
  DRagLint.Lint.SchemaRules in '..\..\src\lint\DRagLint.Lint.SchemaRules.pas',
  DRagLint.Lint.SharedScope in '..\..\src\lint\DRagLint.Lint.SharedScope.pas',
  DRagLint.Lint.SharedUnit in '..\..\src\lint\DRagLint.Lint.SharedUnit.pas',
  DRagLint.Lint.TargetCompiler in '..\..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V151.Api in '..\..\src\lint\v151\DRagLint.V151.Api.pas',
  DRagLint.V154.SCHEMA.Support in '..\..\src\lint\v154\DRagLint.V154.SCHEMA.Support.pas',
  DRagLint.V154.SqlText in '..\..\src\lint\v154\DRagLint.V154.SqlText.pas',
  DRagLint.V156.FACTA.Support in '..\..\src\lint\v156\DRagLint.V156.FACTA.Support.pas',
  DRagLint.V164.RepoFacts in '..\..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.V220.TypedFacts in '..\..\src\lint\v220\DRagLint.V220.TypedFacts.pas',
  DRagLint.V220.TypedRules2 in '..\..\src\lint\v220\DRagLint.V220.TypedRules2.pas',
  DRagLint.V220.TypeOnlyFacts in '..\..\src\lint\v220\DRagLint.V220.TypeOnlyFacts.pas',
  DRagLint.LSP.TypeFacts in '..\..\src\lsp\DRagLint.LSP.TypeFacts.pas',
  DRagLint.LSP.TypeFactsStore in '..\..\src\lsp\DRagLint.LSP.TypeFactsStore.pas',
  DRagLint.LSP.VerifyClient in '..\..\src\lsp\DRagLint.LSP.VerifyClient.pas',
  DRagLint.Parser.Delphi13 in '..\..\src\parser\DRagLint.Parser.Delphi13.pas',
  DRagLint.Parser.DFM in '..\..\src\parser\DRagLint.Parser.DFM.pas',
  DRagLint.Parser.DfmNav in '..\..\src\parser\DRagLint.Parser.DfmNav.pas',
  DRagLint.Parser.DFMProps in '..\..\src\parser\DRagLint.Parser.DFMProps.pas',
  DRagLint.Parser.DocComments in '..\..\src\parser\DRagLint.Parser.DocComments.pas',
  DRagLint.Parser.SpringDI in '..\..\src\parser\DRagLint.Parser.SpringDI.pas',
  DRagLint.Parser.TreeErrors in '..\..\src\parser\DRagLint.Parser.TreeErrors.pas',
  DRagLint.Preprocess.Decls in '..\..\src\preprocess\DRagLint.Preprocess.Decls.pas',
  DRagLint.Preprocess.Expr in '..\..\src\preprocess\DRagLint.Preprocess.Expr.pas',
  DRagLint.Preprocess.Lexer in '..\..\src\preprocess\DRagLint.Preprocess.Lexer.pas',
  DRagLint.Preprocess in '..\..\src\preprocess\DRagLint.Preprocess.pas',
  DRagLint.Project.LegacyOptions in '..\..\src\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Preprocess.Profile in '..\..\src\preprocess\DRagLint.Preprocess.Profile.pas',
  DRagLint.Preprocess.Tolerance in '..\..\src\preprocess\DRagLint.Preprocess.Tolerance.pas',
  DRagLint.Preprocess.Types in '..\..\src\preprocess\DRagLint.Preprocess.Types.pas',
  DRagLint.Project.DefineProfile in '..\..\src\project\DRagLint.Project.DefineProfile.pas',
  DRagLint.Project.OwnRoots in '..\..\src\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Project.Resolver in '..\..\src\project\DRagLint.Project.Resolver.pas',
  DRagLint.Project.Settings in '..\..\src\project\DRagLint.Project.Settings.pas',
  DRagLint.Project.TargetStudio in '..\..\src\project\DRagLint.Project.TargetStudio.pas',
  DRagLint.Query.Callers in '..\..\src\query\DRagLint.Query.Callers.pas',
  DRagLint.Query.CopyShadow in '..\..\src\query\DRagLint.Query.CopyShadow.pas',
  DRagLint.Query.Halstead in '..\..\src\query\DRagLint.Query.Halstead.pas',
  DRagLint.Query.IdentWords in '..\..\src\query\DRagLint.Query.IdentWords.pas',
  DRagLint.Query.Implementors in '..\..\src\query\DRagLint.Query.Implementors.pas',
  DRagLint.Query.Metrics in '..\..\src\query\DRagLint.Query.Metrics.pas',
  DRagLint.Query.Vcs in '..\..\src\query\DRagLint.Query.Vcs.pas',
  DRagLint.Refactor.CompileGate in '..\..\src\refactor\DRagLint.Refactor.CompileGate.pas',
  DRagLint.Refactor.BuildOutputs in '..\..\src\refactor\DRagLint.Refactor.BuildOutputs.pas',
  DRagLint.Refactor.DocStub in '..\..\src\refactor\DRagLint.Refactor.DocStub.pas',
  DRagLint.Refactor.GateBaselineCache in '..\..\src\refactor\DRagLint.Refactor.GateBaselineCache.pas',
  DRagLint.Refactor.MultiProjectRename in '..\..\src\refactor\DRagLint.Refactor.MultiProjectRename.pas',
  DRagLint.Refactor.NamingFix in '..\..\src\refactor\DRagLint.Refactor.NamingFix.pas',
  DRagLint.Refactor.LocalScope in '..\..\src\refactor\DRagLint.Refactor.LocalScope.pas',
  DRagLint.Refactor.DocParamName in '..\..\src\refactor\DRagLint.Refactor.DocParamName.pas',
  DRagLint.Refactor.Rename in '..\..\src\refactor\DRagLint.Refactor.Rename.pas',
  DRagLint.Refactor.TypeNames in '..\..\src\refactor\DRagLint.Refactor.TypeNames.pas',
  DRagLint.Refactor.RenameProof in '..\..\src\refactor\DRagLint.Refactor.RenameProof.pas',
  DRagLint.Core.BackupFile in '..\..\src\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Refactor.TextEdit in '..\..\src\refactor\DRagLint.Refactor.TextEdit.pas',
  DRagLint.Convert.Backup in '..\..\src\report\DRagLint.Convert.Backup.pas',
  DRagLint.Report.Deps in '..\..\src\report\DRagLint.Report.Deps.pas',
  DRagLint.Report.DotGraph in '..\..\src\report\DRagLint.Report.DotGraph.pas',
  DRagLint.Report.RCallTree in '..\..\src\report\DRagLint.Report.RCallTree.pas',
  DRagLint.Report.TeamBundle in '..\..\src\report\DRagLint.Report.TeamBundle.pas',
  DRagLint.FieldRepo.CacheOrigin in '..\..\src\sql\DRagLint.FieldRepo.CacheOrigin.pas',
  DRagLint.FieldRepo.DfmReadSql in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSql.pas',
  DRagLint.FieldRepo.Exceptions in '..\..\src\sql\DRagLint.FieldRepo.Exceptions.pas',
  DRagLint.FieldRepo.SchemaFacts in '..\..\src\sql\DRagLint.FieldRepo.SchemaFacts.pas',
  DRagLint.FieldRepo.SchemaFactsEx in '..\..\src\sql\DRagLint.FieldRepo.SchemaFactsEx.pas',
  DRagLint.Storage.FastRows in '..\..\src\storage\DRagLint.Storage.FastRows.pas',
  DRagLint.Storage.FileMembership in '..\..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.ProtocolCommands in '..\..\src\storage\DRagLint.Storage.ProtocolCommands.pas',
  DRagLint.Storage.Schema in '..\..\src\storage\DRagLint.Storage.Schema.pas',
  DRagLint.Storage.SQLite in '..\..\src\storage\DRagLint.Storage.SQLite.pas',
  TreeSitter in '..\..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.CLI.ReindexProgress in '..\..\src\cli\DRagLint.CLI.ReindexProgress.pas',
  DRagLint.CLI.RepairOrder in '..\..\src\cli\DRagLint.CLI.RepairOrder.pas',
  DRagLint.Core.PascalText in '..\..\src\core\DRagLint.Core.PascalText.pas',
  DRagLint.Index.AncestorScope in '..\..\src\index\DRagLint.Index.AncestorScope.pas',
  DRagLint.Index.CallSites in '..\..\src\index\DRagLint.Index.CallSites.pas',
  DRagLint.Lint.Autofix in '..\..\src\lint\DRagLint.Lint.Autofix.pas',
  DRagLint.Lint.CommentBlock in '..\..\src\lint\DRagLint.Lint.CommentBlock.pas',
  DRagLint.Lint.FixPlace in '..\..\src\lint\DRagLint.Lint.FixPlace.pas',
  DRagLint.Lint.FixPlaceNotes in '..\..\src\lint\DRagLint.Lint.FixPlaceNotes.pas',
  DRagLint.Lint.FixProof in '..\..\src\lint\DRagLint.Lint.FixProof.pas',
  DRagLint.Lint.FixScope in '..\..\src\lint\DRagLint.Lint.FixScope.pas',
  DRagLint.Lint.FixTier in '..\..\src\lint\DRagLint.Lint.FixTier.pas',
  DRagLint.Lint.FixUsesOrder in '..\..\src\lint\DRagLint.Lint.FixUsesOrder.pas',
  DRagLint.Lint.QueryRules in '..\..\src\lint\DRagLint.Lint.QueryRules.pas',
  DRagLint.Lint.QueryShapes in '..\..\src\lint\DRagLint.Lint.QueryShapes.pas',
  DRagLint.Lint.RetiredRules in '..\..\src\lint\DRagLint.Lint.RetiredRules.pas',
  DRagLint.Lint.RuleGuard in '..\..\src\lint\DRagLint.Lint.RuleGuard.pas',
  DRagLint.V280.CompilerNeeds in '..\..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.Parser.ValueUses in '..\..\src\parser\DRagLint.Parser.ValueUses.pas',
  DRagLint.Query.CallerWalk in '..\..\src\query\DRagLint.Query.CallerWalk.pas',
  DRagLint.Report.ChangeHistory in '..\..\src\report\DRagLint.Report.ChangeHistory.pas',
  DRagLint.Report.FindingsSource in '..\..\src\report\DRagLint.Report.FindingsSource.pas',
  DRagLint.Report.RepairOrder in '..\..\src\report\DRagLint.Report.RepairOrder.pas',
  DRagLint.Report.RepairOrderHtml in '..\..\src\report\DRagLint.Report.RepairOrderHtml.pas',
  DRagLint.Report.RepairOrderText in '..\..\src\report\DRagLint.Report.RepairOrderText.pas',
  DRagLint.Report.TestReach in '..\..\src\report\DRagLint.Report.TestReach.pas',
  DRagLint.Site.Html in '..\..\src\site\DRagLint.Site.Html.pas',
  TreeSitter.Query in '..\..\third_party\delphi-tree-sitter\TreeSitter.Query.pas',
  DRagLint.Lint.InReach in '..\..\src\lint\DRagLint.Lint.InReach.pas',
  DRagLint.Charts.FieldEvents in '..\..\src\charts\DRagLint.Charts.FieldEvents.pas',
  DRagLint.FieldRepo.EventSide in '..\..\src\sql\DRagLint.FieldRepo.EventSide.pas',
  DRagLint.Core.CmdArgs in '..\..\src\core\DRagLint.Core.CmdArgs.pas',
  DRagLint.Diagnostics.LeakProof in '..\..\src\diagnostics\DRagLint.Diagnostics.LeakProof.pas',
  DRagLint.Diagnostics.UnassignedProof in '..\..\src\diagnostics\DRagLint.Diagnostics.UnassignedProof.pas',
  DRagLint.Diagnostics.ClassTests in '..\..\src\diagnostics\DRagLint.Diagnostics.ClassTests.pas',
  DRagLint.Explorer.Store in '..\..\src\explorer\DRagLint.Explorer.Store.pas',
  DRagLint.Explorer.Types in '..\..\src\explorer\DRagLint.Explorer.Types.pas',
  DRagLint.Index.AnonScopes in '..\..\src\index\DRagLint.Index.AnonScopes.pas',
  DRagLint.Index.IndexFacts in '..\..\src\index\DRagLint.Index.IndexFacts.pas',
  DRagLint.Lint.OutArgument in '..\..\src\lint\DRagLint.Lint.OutArgument.pas',
  DRagLint.V156.OOB1.Support in '..\..\src\lint\v156\DRagLint.V156.OOB1.Support.pas',
  DRagLint.Lint.GeneratedCode in '..\..\src\lint\DRagLint.Lint.GeneratedCode.pas',
  DRagLint.V312.KeepsAlive in '..\..\src\lint\v312\DRagLint.V312.KeepsAlive.pas',
  DRagLint.Project.CondSeed in '..\..\src\project\DRagLint.Project.CondSeed.pas',
  DRagLint.Project.CondSelect in '..\..\src\project\DRagLint.Project.CondSelect.pas',
  DRagLint.Query.VcsLines in '..\..\src\query\DRagLint.Query.VcsLines.pas',
  DRagLint.Graph.Community in '..\..\src\report\DRagLint.Graph.Community.pas',
  DRagLint.Report.AuthorNames in '..\..\src\report\DRagLint.Report.AuthorNames.pas',
  DRagLint.Report.Health in '..\..\src\report\DRagLint.Report.Health.pas',
  DRagLint.Report.HealthStore in '..\..\src\report\DRagLint.Report.HealthStore.pas',
  DRagLint.Report.Knowledge in '..\..\src\report\DRagLint.Report.Knowledge.pas',
  DRagLint.Report.KnowledgeHistory in '..\..\src\report\DRagLint.Report.KnowledgeHistory.pas',
  DRagLint.Report.KnowledgeHtml in '..\..\src\report\DRagLint.Report.KnowledgeHtml.pas',
  DRagLint.Report.KnowledgeText in '..\..\src\report\DRagLint.Report.KnowledgeText.pas',
  DRagLint.Report.RoutineHistory in '..\..\src\report\DRagLint.Report.RoutineHistory.pas',
  DRagLint.Report.RoutineHistoryStore in '..\..\src\report\DRagLint.Report.RoutineHistoryStore.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Refactor.UnitDirectives in '..\..\src\refactor\DRagLint.Refactor.UnitDirectives.pas',
  DRagLint.Diagnostics.OncePerCause in '..\..\src\diagnostics\DRagLint.Diagnostics.OncePerCause.pas',
  DRagLint.Lint.DeclBody in '..\..\src\lint\DRagLint.Lint.DeclBody.pas',
  DRagLint.Lint.DirectiveNames in '..\..\src\lint\DRagLint.Lint.DirectiveNames.pas',
  DRagLint.Index.OverloadChoice in '..\..\src\index\DRagLint.Index.OverloadChoice.pas',
  DRagLint.V312.HeldInterfaces in '..\..\src\lint\v312\DRagLint.V312.HeldInterfaces.pas',
  DRagLint.V312.StyleProof in '..\..\src\lint\v312\DRagLint.V312.StyleProof.pas',
  DRagLint.V312.SwapBranches in '..\..\src\lint\v312\DRagLint.V312.SwapBranches.pas',
  DRagLint.V312.CallTarget in '..\..\src\lint\v312\DRagLint.V312.CallTarget.pas',
  DRagLint.V312.TypeFit in '..\..\src\lint\v312\DRagLint.V312.TypeFit.pas',
  DRagLint.Refactor.ChangeSignature.Family in '..\..\src\refactor\DRagLint.Refactor.ChangeSignature.Family.pas',
  DRagLint.Refactor.UnitGap in '..\..\src\refactor\DRagLint.Refactor.UnitGap.pas',
  DRagLint.FieldRepo.SchemaKeys in '..\..\src\sql\DRagLint.FieldRepo.SchemaKeys.pas',
  DRagLint.Index.NonUnit in '..\..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas',
  DRagLint.Core.ContextDefaults in '..\..\src\core\DRagLint.Core.ContextDefaults.pas',
  DRagLint.Refactor.LastChange in '..\..\src\refactor\DRagLint.Refactor.LastChange.pas',
  DRagLint.Refactor.UndoJournal in '..\..\src\refactor\DRagLint.Refactor.UndoJournal.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas';

const
  EXIT_FAILED = 1;
  EXIT_CRASHED = 2;
  FILTER_SWITCH = '--filter';

var
  Runner : ITestRunner;
  Results: IRunResults;
begin
  try
    if (ParamCount >= 2) and SameText(ParamStr(1), FILTER_SWITCH) then
      TDUnitX.Filter:= TNameFilter.Create(ParamStr(2));
    Runner:= TDUnitX.CreateRunner;
    Runner.UseRTTI:= True;
    Runner.FailsOnNoAsserts:= True;
    Runner.AddLogger(TDUnitXConsoleLogger.Create(True));
    Results:= Runner.Execute;
    Writeln(Format('%d passed, %d failed', [Results.PassCount, Results.FailureCount + Results.ErrorCount]));
    if not Results.AllPassed then System.ExitCode:= EXIT_FAILED;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode:= EXIT_CRASHED;
    end;
  end;
end.
