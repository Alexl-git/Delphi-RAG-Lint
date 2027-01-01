program VerifyIndexTests;
{$APPTYPE CONSOLE}
{ Pure tests of DRagLint.CLI.VerifyIndex (1.53.0 LSP1-VERB): location parsing, classification,
  skip checks, rate, rendering, sampling SQL. No process, no DB. Spec ACs in the comments;
  plan: docs\superpowers\plans\2026-11-20-verify-index.md Task 4. Built by
  tests\autotest\run_verify_index_tests.ps1. }
uses
  System.SysUtils,
  System.JSON,
  DRagLint.CLI.VerifyIndex,
  DRagLint.Analysis.Cfg in '..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Analysis.DataFlow in '..\src\analysis\DRagLint.Analysis.DataFlow.pas',
  DRagLint.Analysis.Flow.Lattices in '..\src\analysis\DRagLint.Analysis.Flow.Lattices.pas',
  DRagLint.Analysis.Liveness in '..\src\analysis\DRagLint.Analysis.Liveness.pas',
  DRagLint.Analysis.Purity in '..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Analysis.StructWalk in '..\src\analysis\DRagLint.Analysis.StructWalk.pas',
  DRagLint.Analysis.UnitNames in '..\src\analysis\DRagLint.Analysis.UnitNames.pas',
  DRagLint.Charts.Dot in '..\src\charts\DRagLint.Charts.Dot.pas',
  DRagLint.Charts.Index in '..\src\charts\DRagLint.Charts.Index.pas',
  DRagLint.Charts.Process in '..\src\charts\DRagLint.Charts.Process.pas',
  DRagLint.Charts.Text in '..\src\charts\DRagLint.Charts.Text.pas',
  DRagLint.Charts.Tools in '..\src\charts\DRagLint.Charts.Tools.pas',
  DRagLint.CLI.DbArg in '..\src\cli\DRagLint.CLI.DbArg.pas',
  DRagLint.CLI.Common in '..\src\cli\DRagLint.CLI.Common.pas',
  DRagLint.CLI.ConsumerDbs in '..\src\cli\DRagLint.CLI.ConsumerDbs.pas',
  DRagLint.CLI.Coverage in '..\src\cli\DRagLint.CLI.Coverage.pas',
  DRagLint.CLI.GraphRender in '..\src\cli\DRagLint.CLI.GraphRender.pas',
  DRagLint.CLI.HelpText in '..\src\cli\DRagLint.CLI.HelpText.pas',
  DRagLint.CLI.LibraryMarker in '..\src\cli\DRagLint.CLI.LibraryMarker.pas',
  DRagLint.CLI.Metrics in '..\src\cli\DRagLint.CLI.Metrics.pas',
  DRagLint.CLI.RenewHint in '..\src\cli\DRagLint.CLI.RenewHint.pas',
  DRagLint.CLI.TeamExport in '..\src\cli\DRagLint.CLI.TeamExport.pas',
  DRagLint.CLI.Wiring in '..\src\cli\DRagLint.CLI.Wiring.pas',
  DRagLint.Hover.Renderer in '..\src\cli\DRagLint.Hover.Renderer.pas',
  DRagLint.Hover.Returns in '..\src\cli\DRagLint.Hover.Returns.pas',
  DRagLint.Core.CliError in '..\src\core\DRagLint.Core.CliError.pas',
  DRagLint.Core.ControlChannel in '..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DeclText in '..\src\core\DRagLint.Core.DeclText.pas',
  DRagLint.Core.DirWalk in '..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.DelphiName in '..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Core.SourcePages in '..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FileTime in '..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.IndexRunState in '..\src\core\DRagLint.Core.IndexRunState.pas',
  DRagLint.Core.Interfaces in '..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.JobObject in '..\src\core\DRagLint.Core.JobObject.pas',
  DRagLint.Core.JsonFile in '..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.LintBudget in '..\src\core\DRagLint.Core.LintBudget.pas',
  DRagLint.Core.LiveDocs in '..\src\core\DRagLint.Core.LiveDocs.pas',
  DRagLint.Core.Model in '..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.OutputEncoding in '..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.PascalText in '..\src\core\DRagLint.Core.PascalText.pas',
  DRagLint.Core.StudioEnv in '..\src\core\DRagLint.Core.StudioEnv.pas',
  DRagLint.Core.TextBlocks in '..\src\core\DRagLint.Core.TextBlocks.pas',
  DRagLint.Core.CodeTokens in '..\src\core\DRagLint.Core.CodeTokens.pas',
  DRagLint.Core.UsesInsert in '..\src\core\DRagLint.Core.UsesInsert.pas',
  DRagLint.Core.Versions in '..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Project.Coherence in '..\src\core\DRagLint.Project.Coherence.pas',
  DRagLint.Project.Members in '..\src\core\DRagLint.Project.Members.pas',
  DRagLint.Wiring in '..\src\core\DRagLint.Wiring.pas',
  DRagLint.Diagnostics.AstChecks in '..\src\diagnostics\DRagLint.Diagnostics.AstChecks.pas',
  DRagLint.Diagnostics.CloneChecks in '..\src\diagnostics\DRagLint.Diagnostics.CloneChecks.pas',
  DRagLint.Diagnostics.CompileCheck in '..\src\diagnostics\DRagLint.Diagnostics.CompileCheck.pas',
  DRagLint.Diagnostics.FlowChecks in '..\src\diagnostics\DRagLint.Diagnostics.FlowChecks.pas',
  DRagLint.Diagnostics.FreedUse in '..\src\diagnostics\DRagLint.Diagnostics.FreedUse.pas',
  DRagLint.Diagnostics.ParseCache in '..\src\diagnostics\DRagLint.Diagnostics.ParseCache.pas',
  DRagLint.Diagnostics.TestUnits in '..\src\diagnostics\DRagLint.Diagnostics.TestUnits.pas',
  DRagLint.Diagnostics.TextOrigin in '..\src\diagnostics\DRagLint.Diagnostics.TextOrigin.pas',
  DRagLint.Doc.CoveredBy in '..\src\doc\DRagLint.Doc.CoveredBy.pas',
  DRagLint.Doc.Facts in '..\src\doc\DRagLint.Doc.Facts.pas',
  DRagLint.Doc.FromBase in '..\src\doc\DRagLint.Doc.FromBase.pas',
  DRagLint.Doc.GitSince in '..\src\doc\DRagLint.Doc.GitSince.pas',
  DRagLint.Doc.Harvest in '..\src\doc\DRagLint.Doc.Harvest.pas',
  DRagLint.Doc.OwnText in '..\src\doc\DRagLint.Doc.OwnText.pas',
  DRagLint.Doc.ProjectTags in '..\src\doc\DRagLint.Doc.ProjectTags.pas',
  DRagLint.Doc.Regions in '..\src\doc\DRagLint.Doc.Regions.pas',
  DRagLint.Doc.SharedFacts in '..\src\doc\DRagLint.Doc.SharedFacts.pas',
  DRagLint.Doc.SymbolFacts in '..\src\doc\DRagLint.Doc.SymbolFacts.pas',
  DRagLint.Doc.Wiki in '..\src\doc\DRagLint.Doc.Wiki.pas',
  DRagLint.Index.CallResolver in '..\src\index\DRagLint.Index.CallResolver.pas',
  DRagLint.Index.Closure in '..\src\index\DRagLint.Index.Closure.pas',
  DRagLint.Index.DbSelect in '..\src\index\DRagLint.Index.DbSelect.pas',
  DRagLint.Index.DispatchResolver in '..\src\index\DRagLint.Index.DispatchResolver.pas',
  DRagLint.Index.Freshness in '..\src\index\DRagLint.Index.Freshness.pas',
  DRagLint.Index.Glob in '..\src\index\DRagLint.Index.Glob.pas',
  DRagLint.Index.IncludeUses in '..\src\index\DRagLint.Index.IncludeUses.pas',
  DRagLint.Index.LibraryOracle.Lookup in '..\src\index\DRagLint.Index.LibraryOracle.Lookup.pas',
  DRagLint.Index.LibraryOracle in '..\src\index\DRagLint.Index.LibraryOracle.pas',
  DRagLint.Index.Manifest in '..\src\index\DRagLint.Index.Manifest.pas',
  DRagLint.Index.Plan in '..\src\index\DRagLint.Index.Plan.pas',
  DRagLint.Lint.Autofix in '..\src\lint\DRagLint.Lint.Autofix.pas',
  DRagLint.Lint.Baseline in '..\src\lint\DRagLint.Lint.Baseline.pas',
  DRagLint.Lint.Compliance in '..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.Config in '..\src\lint\DRagLint.Lint.Config.pas',
  DRagLint.Lint.ExceptionNaming in '..\src\lint\DRagLint.Lint.ExceptionNaming.pas',
  DRagLint.Lint.BodyShape in '..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.HouseStyle in '..\src\lint\DRagLint.Lint.HouseStyle.pas',
  DRagLint.Lint.Linter in '..\src\lint\DRagLint.Lint.Linter.pas',
  DRagLint.Lint.MarkerHash in '..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.FormMarker in '..\src\lint\DRagLint.Lint.FormMarker.pas',
  DRagLint.Lint.MissingUses in '..\src\lint\DRagLint.Lint.MissingUses.pas',
  DRagLint.Lint.ProjectChecks.Parse in '..\src\lint\DRagLint.Lint.ProjectChecks.Parse.pas',
  DRagLint.Lint.QueryRules in '..\src\lint\DRagLint.Lint.QueryRules.pas',
  DRagLint.Lint.QueryShapes in '..\src\lint\DRagLint.Lint.QueryShapes.pas',
  DRagLint.Sql.WideBind in '..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.Lint.RefTypeRules in '..\src\lint\DRagLint.Lint.RefTypeRules.pas',
  DRagLint.Lint.RetiredRules in '..\src\lint\DRagLint.Lint.RetiredRules.pas',
  DRagLint.Lint.ReviewMarker in '..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.Lint.RuleCache in '..\src\lint\DRagLint.Lint.RuleCache.pas',
  DRagLint.Lint.RuleCatalog in '..\src\lint\DRagLint.Lint.RuleCatalog.pas',
  DRagLint.Lint.IndexRule in '..\src\lint\DRagLint.Lint.IndexRule.pas',
  DRagLint.Lint.IndexRuleFile in '..\src\lint\DRagLint.Lint.IndexRuleFile.pas',
  DRagLint.Lint.IndexRuleTrust in '..\src\lint\DRagLint.Lint.IndexRuleTrust.pas',
  DRagLint.Sql.StoppableFunctions in '..\src\sql\DRagLint.Sql.StoppableFunctions.pas',
  DRagLint.Lint.IndexRuleRun in '..\src\lint\DRagLint.Lint.IndexRuleRun.pas',
  DRagLint.Sql.Guarded in '..\src\sql\DRagLint.Sql.Guarded.pas',
  DRagLint.Lint.SchemaRules in '..\src\lint\DRagLint.Lint.SchemaRules.pas',
  DRagLint.Lint.SharedScope in '..\src\lint\DRagLint.Lint.SharedScope.pas',
  DRagLint.Lint.SharedUnit in '..\src\lint\DRagLint.Lint.SharedUnit.pas',
  DRagLint.Lint.Supersede in '..\src\lint\DRagLint.Lint.Supersede.pas',
  DRagLint.Lint.TargetCompiler in '..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.Fix.ProjectWide in '..\src\lint\fixers\DRagLint.Fix.ProjectWide.pas',
  DRagLint.V151.Api in '..\src\lint\v151\DRagLint.V151.Api.pas',
  DRagLint.V154.SCHEMA.Support in '..\src\lint\v154\DRagLint.V154.SCHEMA.Support.pas',
  DRagLint.V154.SqlText in '..\src\lint\v154\DRagLint.V154.SqlText.pas',
  DRagLint.V156.FACTA.Support in '..\src\lint\v156\DRagLint.V156.FACTA.Support.pas',
  DRagLint.V164.RepoFacts in '..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.V220.TypedFacts in '..\src\lint\v220\DRagLint.V220.TypedFacts.pas',
  DRagLint.V220.TypedRules2 in '..\src\lint\v220\DRagLint.V220.TypedRules2.pas',
  DRagLint.V220.TypeOnlyFacts in '..\src\lint\v220\DRagLint.V220.TypeOnlyFacts.pas',
  DRagLint.LSP.Completion in '..\src\lsp\DRagLint.LSP.Completion.pas',
  DRagLint.LSP.Context in '..\src\lsp\DRagLint.LSP.Context.pas',
  DRagLint.LSP.Feature.CallHierarchy in '..\src\lsp\DRagLint.LSP.Feature.CallHierarchy.pas',
  DRagLint.LSP.Feature.CodeLens in '..\src\lsp\DRagLint.LSP.Feature.CodeLens.pas',
  DRagLint.LSP.Feature.DocumentHighlight in '..\src\lsp\DRagLint.LSP.Feature.DocumentHighlight.pas',
  DRagLint.LSP.Feature.DocumentSymbol in '..\src\lsp\DRagLint.LSP.Feature.DocumentSymbol.pas',
  DRagLint.LSP.Feature.ExecuteCommand in '..\src\lsp\DRagLint.LSP.Feature.ExecuteCommand.pas',
  DRagLint.LSP.Feature.FoldingRange in '..\src\lsp\DRagLint.LSP.Feature.FoldingRange.pas',
  DRagLint.LSP.Feature.ImplDecl in '..\src\lsp\DRagLint.LSP.Feature.ImplDecl.pas',
  DRagLint.LSP.Feature.InactiveRegions in '..\src\lsp\DRagLint.LSP.Feature.InactiveRegions.pas',
  DRagLint.LSP.Feature.InlayHint in '..\src\lsp\DRagLint.LSP.Feature.InlayHint.pas',
  DRagLint.LSP.Feature.Ping in '..\src\lsp\DRagLint.LSP.Feature.Ping.pas',
  DRagLint.LSP.Feature.Rename in '..\src\lsp\DRagLint.LSP.Feature.Rename.pas',
  DRagLint.LSP.Feature.SemanticTokens in '..\src\lsp\DRagLint.LSP.Feature.SemanticTokens.pas',
  DRagLint.LSP.Feature.TypeDefinition in '..\src\lsp\DRagLint.LSP.Feature.TypeDefinition.pas',
  DRagLint.LSP.Feature.TypeHierarchy in '..\src\lsp\DRagLint.LSP.Feature.TypeHierarchy.pas',
  DRagLint.LSP.Features in '..\src\lsp\DRagLint.LSP.Features.pas',
  DRagLint.LSP.HierarchyUtil in '..\src\lsp\DRagLint.LSP.HierarchyUtil.pas',
  DRagLint.LSP.SymbolSearch in '..\src\lsp\DRagLint.LSP.SymbolSearch.pas',
  DRagLint.LSP.BareNames in '..\src\lsp\DRagLint.LSP.BareNames.pas',
  DRagLint.LSP.LocalScope in '..\src\lsp\DRagLint.LSP.LocalScope.pas',
  DRagLint.LSP.Proxy.Facts in '..\src\lsp\DRagLint.LSP.Proxy.Facts.pas',
  DRagLint.LSP.Proxy.Merge in '..\src\lsp\DRagLint.LSP.Proxy.Merge.pas',
  DRagLint.LSP.Proxy in '..\src\lsp\DRagLint.LSP.Proxy.pas',
  DRagLint.LSP.Proxy.MakeSettings in '..\src\lsp\DRagLint.LSP.Proxy.MakeSettings.pas',
  DRagLint.LSP.Proxy.Settings in '..\src\lsp\DRagLint.LSP.Proxy.Settings.pas',
  DRagLint.LSP.Server in '..\src\lsp\DRagLint.LSP.Server.pas',
  DRagLint.LSP.SyntaxTree in '..\src\lsp\DRagLint.LSP.SyntaxTree.pas',
  DRagLint.LSP.TypeFacts in '..\src\lsp\DRagLint.LSP.TypeFacts.pas',
  DRagLint.LSP.TypeFactsStore in '..\src\lsp\DRagLint.LSP.TypeFactsStore.pas',
  DRagLint.LSP.UsesOnSave in '..\src\lsp\DRagLint.LSP.UsesOnSave.pas',
  DRagLint.LSP.VerifyClient in '..\src\lsp\DRagLint.LSP.VerifyClient.pas',
  DRagLint.Parser.Delphi13 in '..\src\parser\DRagLint.Parser.Delphi13.pas',
  DRagLint.Parser.DFM in '..\src\parser\DRagLint.Parser.DFM.pas',
  DRagLint.Parser.DfmNav in '..\src\parser\DRagLint.Parser.DfmNav.pas',
  DRagLint.Parser.DFMProps in '..\src\parser\DRagLint.Parser.DFMProps.pas',
  DRagLint.Parser.DocComments in '..\src\parser\DRagLint.Parser.DocComments.pas',
  DRagLint.Parser.SpringDI in '..\src\parser\DRagLint.Parser.SpringDI.pas',
  DRagLint.Parser.TreeErrors in '..\src\parser\DRagLint.Parser.TreeErrors.pas',
  DRagLint.Preprocess.Decls in '..\src\preprocess\DRagLint.Preprocess.Decls.pas',
  DRagLint.Preprocess.Expr in '..\src\preprocess\DRagLint.Preprocess.Expr.pas',
  DRagLint.Preprocess.Lexer in '..\src\preprocess\DRagLint.Preprocess.Lexer.pas',
  DRagLint.Preprocess in '..\src\preprocess\DRagLint.Preprocess.pas',
  DRagLint.Project.LegacyOptions in '..\src\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Preprocess.Profile in '..\src\preprocess\DRagLint.Preprocess.Profile.pas',
  DRagLint.Preprocess.Tolerance in '..\src\preprocess\DRagLint.Preprocess.Tolerance.pas',
  DRagLint.Preprocess.Types in '..\src\preprocess\DRagLint.Preprocess.Types.pas',
  DRagLint.Project.CondSeed in '..\src\project\DRagLint.Project.CondSeed.pas',
  DRagLint.Project.CondSelect in '..\src\project\DRagLint.Project.CondSelect.pas',
  DRagLint.Project.DefineProfile in '..\src\project\DRagLint.Project.DefineProfile.pas',
  DRagLint.Project.OwnRoots in '..\src\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Project.Resolver in '..\src\project\DRagLint.Project.Resolver.pas',
  DRagLint.Project.Settings in '..\src\project\DRagLint.Project.Settings.pas',
  DRagLint.Project.TargetStudio in '..\src\project\DRagLint.Project.TargetStudio.pas',
  DRagLint.Query.Callers in '..\src\query\DRagLint.Query.Callers.pas',
  DRagLint.Query.CopyShadow in '..\src\query\DRagLint.Query.CopyShadow.pas',
  DRagLint.Query.CrossImpact in '..\src\query\DRagLint.Query.CrossImpact.pas',
  DRagLint.Query.DfmRefs in '..\src\query\DRagLint.Query.DfmRefs.pas',
  DRagLint.Query.ExceptionFacts in '..\src\query\DRagLint.Query.ExceptionFacts.pas',
  DRagLint.Query.Halstead in '..\src\query\DRagLint.Query.Halstead.pas',
  DRagLint.Query.HandlerNotes in '..\src\query\DRagLint.Query.HandlerNotes.pas',
  DRagLint.Query.IdentWords in '..\src\query\DRagLint.Query.IdentWords.pas',
  DRagLint.Query.Implementors in '..\src\query\DRagLint.Query.Implementors.pas',
  DRagLint.Query.Metrics in '..\src\query\DRagLint.Query.Metrics.pas',
  DRagLint.Query.ProjectNotes in '..\src\query\DRagLint.Query.ProjectNotes.pas',
  DRagLint.Query.Vcs in '..\src\query\DRagLint.Query.Vcs.pas',
  DRagLint.Symbol.Describe in '..\src\query\DRagLint.Symbol.Describe.pas',
  DRagLint.Refactor.CompileGate in '..\src\refactor\DRagLint.Refactor.CompileGate.pas',
  DRagLint.Refactor.BuildOutputs in '..\src\refactor\DRagLint.Refactor.BuildOutputs.pas',
  DRagLint.Refactor.DocStub in '..\src\refactor\DRagLint.Refactor.DocStub.pas',
  DRagLint.Refactor.ExtractMethod in '..\src\refactor\DRagLint.Refactor.ExtractMethod.pas',
  DRagLint.Refactor.GateBaselineCache in '..\src\refactor\DRagLint.Refactor.GateBaselineCache.pas',
  DRagLint.Refactor.MultiProjectRename in '..\src\refactor\DRagLint.Refactor.MultiProjectRename.pas',
  DRagLint.Refactor.NamingFix in '..\src\refactor\DRagLint.Refactor.NamingFix.pas',
  DRagLint.Refactor.LocalScope in '..\src\refactor\DRagLint.Refactor.LocalScope.pas',
  DRagLint.Refactor.DocParamName in '..\src\refactor\DRagLint.Refactor.DocParamName.pas',
  DRagLint.Refactor.Rename in '..\src\refactor\DRagLint.Refactor.Rename.pas',
  DRagLint.Refactor.TypeNames in '..\src\refactor\DRagLint.Refactor.TypeNames.pas',
  DRagLint.Refactor.RenameProof in '..\src\refactor\DRagLint.Refactor.RenameProof.pas',
  DRagLint.Refactor.ScratchGate in '..\src\refactor\DRagLint.Refactor.ScratchGate.pas',
  DRagLint.Core.BackupFile in '..\src\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Refactor.TextEdit in '..\src\refactor\DRagLint.Refactor.TextEdit.pas',
  DRagLint.Convert.Backup in '..\src\report\DRagLint.Convert.Backup.pas',
  DRagLint.Convert.PropTree in '..\src\report\DRagLint.Convert.PropTree.pas',
  DRagLint.Report.DotGraph in '..\src\report\DRagLint.Report.DotGraph.pas',
  DRagLint.Report.RCallTree in '..\src\report\DRagLint.Report.RCallTree.pas',
  DRagLint.Report.TeamBundle in '..\src\report\DRagLint.Report.TeamBundle.pas',
  DRagLint.Resolver.TypeAt in '..\src\resolver\DRagLint.Resolver.TypeAt.pas',
  DRagLint.FieldRepo.CacheOrigin in '..\src\sql\DRagLint.FieldRepo.CacheOrigin.pas',
  DRagLint.FieldRepo.DfmReadSql in '..\src\sql\DRagLint.FieldRepo.DfmReadSql.pas',
  DRagLint.FieldRepo.Exceptions in '..\src\sql\DRagLint.FieldRepo.Exceptions.pas',
  DRagLint.FieldRepo.Kinds in '..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.Locate in '..\src\sql\DRagLint.FieldRepo.Locate.pas',
  DRagLint.FieldRepo.Schema in '..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.SchemaFacts in '..\src\sql\DRagLint.FieldRepo.SchemaFacts.pas',
  DRagLint.FieldRepo.SchemaFactsEx in '..\src\sql\DRagLint.FieldRepo.SchemaFactsEx.pas',
  DRagLint.Storage.FastRows in '..\src\storage\DRagLint.Storage.FastRows.pas',
  DRagLint.Storage.FileMembership in '..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\src\storage\DRagLint.Storage.Schema.pas',
  DRagLint.Storage.SQLite in '..\src\storage\DRagLint.Storage.SQLite.pas',
  TreeSitter in '..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitter.Query in '..\third_party\delphi-tree-sitter\TreeSitter.Query.pas',
  TreeSitterLib in '..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Charts.Adapter.Grid in '..\src\charts\DRagLint.Charts.Adapter.Grid.pas',
  DRagLint.Charts.Q.ChangeCoupling in '..\src\charts\DRagLint.Charts.Q.ChangeCoupling.pas',
  DRagLint.Charts.Question in '..\src\charts\DRagLint.Charts.Question.pas',
  DRagLint.Charts.ReportHeader in '..\src\charts\DRagLint.Charts.ReportHeader.pas',
  DRagLint.Charts.TestShow in '..\src\charts\DRagLint.Charts.TestShow.pas',
  DRagLint.CLI.ReindexProgress in '..\src\cli\DRagLint.CLI.ReindexProgress.pas',
  DRagLint.CLI.RepairOrder in '..\src\cli\DRagLint.CLI.RepairOrder.pas',
  DRagLint.CLI.Tests in '..\src\cli\DRagLint.CLI.Tests.pas',
  DRagLint.CLI.Unreadable in '..\src\cli\DRagLint.CLI.Unreadable.pas',
  DRagLint.Core.FormText in '..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.Notices in '..\src\core\DRagLint.Core.Notices.pas',
  DRagLint.Index.AncestorScope in '..\src\index\DRagLint.Index.AncestorScope.pas',
  DRagLint.Index.CallSites in '..\src\index\DRagLint.Index.CallSites.pas',
  DRagLint.Index.ProjectGroup in '..\src\index\DRagLint.Index.ProjectGroup.pas',
  DRagLint.Lint.CommentBlock in '..\src\lint\DRagLint.Lint.CommentBlock.pas',
  DRagLint.Lint.FixPlace in '..\src\lint\DRagLint.Lint.FixPlace.pas',
  DRagLint.Lint.FixPlaceNotes in '..\src\lint\DRagLint.Lint.FixPlaceNotes.pas',
  DRagLint.Lint.FixProof in '..\src\lint\DRagLint.Lint.FixProof.pas',
  DRagLint.Lint.FixScope in '..\src\lint\DRagLint.Lint.FixScope.pas',
  DRagLint.Lint.FixTier in '..\src\lint\DRagLint.Lint.FixTier.pas',
  DRagLint.Lint.FixUsesOrder in '..\src\lint\DRagLint.Lint.FixUsesOrder.pas',
  DRagLint.Lint.RuleGuard in '..\src\lint\DRagLint.Lint.RuleGuard.pas',
  DRagLint.V280.CompilerNeeds in '..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.LSP.Feature.CallView in '..\src\lsp\DRagLint.LSP.Feature.CallView.pas',
  DRagLint.Parser.ValueUses in '..\src\parser\DRagLint.Parser.ValueUses.pas',
  DRagLint.Query.BorderLinks in '..\src\query\DRagLint.Query.BorderLinks.pas',
  DRagLint.Query.BorderView in '..\src\query\DRagLint.Query.BorderView.pas',
  DRagLint.Query.CallerSites in '..\src\query\DRagLint.Query.CallerSites.pas',
  DRagLint.Query.ImplementorCounts in '..\src\query\DRagLint.Query.ImplementorCounts.pas',
  DRagLint.Query.FileCallers in '..\src\query\DRagLint.Query.FileCallers.pas',
  DRagLint.Query.CallerWalk in '..\src\query\DRagLint.Query.CallerWalk.pas',
  DRagLint.Query.CallView in '..\src\query\DRagLint.Query.CallView.pas',
  DRagLint.Query.GroupCallers in '..\src\query\DRagLint.Query.GroupCallers.pas',
  DRagLint.Query.UnfinishedIndex in '..\src\query\DRagLint.Query.UnfinishedIndex.pas',
  DRagLint.Query.UsageScope in '..\src\query\DRagLint.Query.UsageScope.pas',
  DRagLint.Report.ChangeHistory in '..\src\report\DRagLint.Report.ChangeHistory.pas',
  DRagLint.Report.FindingsSource in '..\src\report\DRagLint.Report.FindingsSource.pas',
  DRagLint.Report.RepairOrder in '..\src\report\DRagLint.Report.RepairOrder.pas',
  DRagLint.Report.RepairOrderHtml in '..\src\report\DRagLint.Report.RepairOrderHtml.pas',
  DRagLint.Report.RepairOrderText in '..\src\report\DRagLint.Report.RepairOrderText.pas',
  DRagLint.Report.TestReach in '..\src\report\DRagLint.Report.TestReach.pas',
  DRagLint.Report.TestResults in '..\src\report\DRagLint.Report.TestResults.pas',
  DRagLint.Site.Html in '..\src\site\DRagLint.Site.Html.pas',
  DRagLint.Lint.InReach in '..\src\lint\DRagLint.Lint.InReach.pas',
  DRagLint.Core.CmdArgs in '..\src\core\DRagLint.Core.CmdArgs.pas',
  DRagLint.Core.ContextDefaults in '..\src\core\DRagLint.Core.ContextDefaults.pas',
  DRagLint.Diagnostics.LeakProof in '..\src\diagnostics\DRagLint.Diagnostics.LeakProof.pas',
  DRagLint.Diagnostics.UnassignedProof in '..\src\diagnostics\DRagLint.Diagnostics.UnassignedProof.pas',
  DRagLint.Diagnostics.ClassTests in '..\src\diagnostics\DRagLint.Diagnostics.ClassTests.pas',
  DRagLint.Index.AnonScopes in '..\src\index\DRagLint.Index.AnonScopes.pas',
  DRagLint.Index.IndexFacts in '..\src\index\DRagLint.Index.IndexFacts.pas',
  DRagLint.Lint.OutArgument in '..\src\lint\DRagLint.Lint.OutArgument.pas',
  DRagLint.Query.VcsLines in '..\src\query\DRagLint.Query.VcsLines.pas',
  DRagLint.Report.AuthorNames in '..\src\report\DRagLint.Report.AuthorNames.pas',
  DRagLint.Report.RoutineHistory in '..\src\report\DRagLint.Report.RoutineHistory.pas',
  DRagLint.Report.RoutineHistoryStore in '..\src\report\DRagLint.Report.RoutineHistoryStore.pas',
  DRagLint.CLI.LibraryReady in '..\src\cli\DRagLint.CLI.LibraryReady.pas',
  DRagLint.Refactor.UnitDirectives in '..\src\refactor\DRagLint.Refactor.UnitDirectives.pas',
  DRagLint.Diagnostics.OncePerCause in '..\src\diagnostics\DRagLint.Diagnostics.OncePerCause.pas',
  DRagLint.Lint.DeclBody in '..\src\lint\DRagLint.Lint.DeclBody.pas',
  DRagLint.Core.IndexPages in '..\src\core\DRagLint.Core.IndexPages.pas',
  DRagLint.Core.PageHint in '..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.Indexer in '..\src\core\DRagLint.Core.Indexer.pas',
  DRagLint.Index.CommentFacts in '..\src\index\DRagLint.Index.CommentFacts.pas',
  DRagLint.Index.DataFlowFacts in '..\src\index\DRagLint.Index.DataFlowFacts.pas',
  DRagLint.Index.NonUnit in '..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Index.PPUnitSource in '..\src\index\DRagLint.Index.PPUnitSource.pas',
  DRagLint.Lint.DirectiveNames in '..\src\lint\DRagLint.Lint.DirectiveNames.pas',
  DRagLint.Core.UnitOrder in '..\src\core\DRagLint.Core.UnitOrder.pas',
  DRagLint.Lint.InitSections in '..\src\lint\DRagLint.Lint.InitSections.pas',
  DRagLint.Parser.SecretMask in '..\src\parser\DRagLint.Parser.SecretMask.pas',
  DRagLint.Parser.TextDoc in '..\src\parser\DRagLint.Parser.TextDoc.pas',
  DRagLint.Query.HappensBefore.Events in '..\src\query\DRagLint.Query.HappensBefore.Events.pas',
  DRagLint.Query.HappensBefore.Fields in '..\src\query\DRagLint.Query.HappensBefore.Fields.pas',
  DRagLint.Query.HappensBefore.Handlers in '..\src\query\DRagLint.Query.HappensBefore.Handlers.pas',
  DRagLint.Query.HappensBefore.Intra in '..\src\query\DRagLint.Query.HappensBefore.Intra.pas',
  DRagLint.Query.HappensBefore in '..\src\query\DRagLint.Query.HappensBefore.pas',
  DRagLint.Query.HappensBefore.Pump in '..\src\query\DRagLint.Query.HappensBefore.Pump.pas',
  DRagLint.Query.HappensBefore.Receiver in '..\src\query\DRagLint.Query.HappensBefore.Receiver.pas',
  DRagLint.Query.HappensBefore.Render in '..\src\query\DRagLint.Query.HappensBefore.Render.pas',
  DRagLint.Query.HappensBefore.Roots in '..\src\query\DRagLint.Query.HappensBefore.Roots.pas',
  DRagLint.Query.HappensBefore.Types in '..\src\query\DRagLint.Query.HappensBefore.Types.pas',
  DRagLint.Query.HoverModel in '..\src\query\DRagLint.Query.HoverModel.pas',
  DRagLint.Index.OverloadChoice in '..\src\index\DRagLint.Index.OverloadChoice.pas',
  DRagLint.V312.HeldInterfaces in '..\src\lint\v312\DRagLint.V312.HeldInterfaces.pas',
  DRagLint.V312.StyleProof in '..\src\lint\v312\DRagLint.V312.StyleProof.pas',
  DRagLint.V312.SwapBranches in '..\src\lint\v312\DRagLint.V312.SwapBranches.pas',
  DRagLint.V312.CallTarget in '..\src\lint\v312\DRagLint.V312.CallTarget.pas',
  DRagLint.V312.TypeFit in '..\src\lint\v312\DRagLint.V312.TypeFit.pas',
  DRagLint.Query.NamedInStrings in '..\src\query\DRagLint.Query.NamedInStrings.pas',
  DRagLint.Refactor.ChangeSignature.Family in '..\src\refactor\DRagLint.Refactor.ChangeSignature.Family.pas',
  DRagLint.Refactor.UnitGap in '..\src\refactor\DRagLint.Refactor.UnitGap.pas',
  DRagLint.Charts.Picture in '..\src\charts\DRagLint.Charts.Picture.pas',
  DRagLint.Lint.EffectFilter in '..\src\lint\DRagLint.Lint.EffectFilter.pas',
  DRagLint.Lint.EffectRules in '..\src\lint\DRagLint.Lint.EffectRules.pas',
  DRagLint.Query.Effects in '..\src\query\DRagLint.Query.Effects.pas',
  DRagLint.Query.Effects.Maker in '..\src\query\DRagLint.Query.Effects.Maker.pas',
  DRagLint.Refactor.RedundantCast in '..\src\refactor\DRagLint.Refactor.RedundantCast.pas',
  DRagLint.Refactor.UnreadText in '..\src\refactor\DRagLint.Refactor.UnreadText.pas',
  DRagLint.Convert.GlyphExpr in '..\src\report\DRagLint.Convert.GlyphExpr.pas',
  DRagLint.Convert.PropCache in '..\src\report\DRagLint.Convert.PropCache.pas',
  DRagLint.Convert.Rules in '..\src\report\DRagLint.Convert.Rules.pas',
  DRagLint.Convert.UnitRules in '..\src\report\DRagLint.Convert.UnitRules.pas',
  DRagLint.Report.CycleEdge in '..\src\report\DRagLint.Report.CycleEdge.pas',
  DRagLint.Report.CyclePlan in '..\src\report\DRagLint.Report.CyclePlan.pas',
  DRagLint.Report.UntangleCatalog in '..\src\report\DRagLint.Report.UntangleCatalog.pas',
  DRagLint.FieldRepo.SchemaKeys in '..\src\sql\DRagLint.FieldRepo.SchemaKeys.pas',
  DRagLint.Core.ThreadEnd in '..\src\core\DRagLint.Core.ThreadEnd.pas',
  DRagLint.LSP.HeldFindings in '..\src\lsp\DRagLint.LSP.HeldFindings.pas',
  DRagLint.Refactor.LastChange in '..\src\refactor\DRagLint.Refactor.LastChange.pas',
  DRagLint.Refactor.UndoJournal in '..\src\refactor\DRagLint.Refactor.UndoJournal.pas',
  DRagLint.FieldRepo.DfmWrite in '..\src\sql\DRagLint.FieldRepo.DfmWrite.pas';

var
  Failed: Integer = 0;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  if AOk then Writeln('  [PASS] ', AName)
  else begin Writeln('  [FAIL] ', AName, '  ', ADetail); Inc(Failed); end;
end;

function Parse(const AJson: string): TArray<TVerifyLocation>;
var
  V: TJSONValue;
begin
  V:= TJSONObject.ParseJSONValue(AJson);
  try
    Result:= ParseDefinitionLocations(V);
  finally
    V.Free;
  end;
end;

function Loc(const APath: string; ALine: Integer): TVerifyLocation;
begin
  Result.Path:= APath;
  Result.Line:= ALine;
end;

function MakeRow: TVerifyRow;
begin
  Result:= Default(TVerifyRow);
  Result.RefId:= 7;
  Result.Kind:= 'call';
  Result.Name:= 'LibProc';
  Result.RefPath:= 'C:\p\Main.pas';
  Result.Line:= 10;
  Result.Col:= 5;
  Result.QName:= 'VerifyLib.LibProc';
  Result.SymPath:= 'C:\p\Lib.pas';
  Result.DeclLine:= 7;
  Result.DeclEnd:= 8;
  Result.ImplLine:= 40;
end;

var
  Locs  : TArray<TVerifyLocation>;
  R     : TVerifyRow;
  C     : TVerifyCounts;
  Opts  : TVerifyOptions;
  Doc   : TJSONObject;
  Rows  : TArray<TVerifyRow>;
  Sql   : string;
  Nul   : TJSONNull;
begin
  Writeln('VerifyIndexTests');
  // T1 (AC11)
  Nul:= TJSONNull.Create;
  try
    Check('T1 null -> 0 locations', Length(ParseDefinitionLocations(Nul)) = 0);
  finally
    Nul.Free;
  end;
  Check('T1b nil -> 0 locations', Length(ParseDefinitionLocations(nil)) = 0);
  // T2
  Locs:= Parse('{"uri":"file:///c%3A/p/Lib.pas","range":{"start":{"line":6,"character":0},"end":{"line":6,"character":3}}}');
  Check('T2 single Location', (Length(Locs) = 1) and (Locs[0].Line = 7) and SameText(Locs[0].Path, 'c:\p\Lib.pas'),
    'got ' + IntToStr(Length(Locs)));
  // T3
  Locs:= Parse('[{"uri":"file:///C:/a.pas","range":{"start":{"line":0,"character":0}}},{"uri":"file:///C:/b.pas","range":{"start":{"line":1,"character":0}}}]');
  Check('T3 Location[] of 2 in order', (Length(Locs) = 2) and (Locs[0].Line = 1) and (Locs[1].Line = 2) and SameText(Locs[1].Path, 'C:\b.pas'));
  // T4
  Locs:= Parse('[{"targetUri":"file:///C:/a.pas","targetRange":{"start":{"line":9,"character":0}},"targetSelectionRange":{"start":{"line":11,"character":0}}}]');
  Check('T4 LocationLink uses targetSelectionRange', (Length(Locs) = 1) and (Locs[0].Line = 12));
  Locs:= Parse('[{"targetUri":"file:///C:/a.pas","targetRange":{"start":{"line":9,"character":0}}}]');
  Check('T4b LocationLink falls back to targetRange', (Length(Locs) = 1) and (Locs[0].Line = 10));
  // T5 (AC8)
  Check('T5 empty array -> 0 locations', Length(Parse('[]')) = 0);

  R:= MakeRow;
  // T6 (AC5)
  Check('T6 same file (case + ..\ segment), line in decl range -> match',
    ClassifyLocations(R, [Loc('c:\P\x\..\LIB.pas', 8)]) = voMatch);
  // T7 (AC6)
  Check('T7 line = ImplLine -> match', ClassifyLocations(R, [Loc('C:\p\Lib.pas', 40)]) = voMatch);
  // T8 (AC7)
  Check('T8 same file, line outside both -> mismatch', ClassifyLocations(R, [Loc('C:\p\Lib.pas', 12)]) = voMismatch);
  // T9
  Check('T9 other file, same line -> mismatch', ClassifyLocations(R, [Loc('C:\p\Other.pas', 7)]) = voMismatch);
  // T10
  Check('T10 two locations, second matches -> match', ClassifyLocations(R, [Loc('C:\p\Other.pas', 7), Loc('C:\p\Lib.pas', 7)]) = voMatch);
  Check('T10b no locations -> empty', ClassifyLocations(R, nil) = voEmpty);

  // T11 (AC10)
  Check('T11 name at column -> ""', SkipReason(R, 'bbb LibProc;') = '');
  Check('T11 name moved -> moved', SkipReason(R, 'x LibProc;') = 'moved');
  Check('T11 non-ASCII before col -> non-ascii', SkipReason(R, 'a' + #$00E4 + 'b LibProc;') = 'non-ascii');
  Check('T11 non-ASCII after the name -> ""', SkipReason(R, 'bbb LibProc; // ' + #$00E4) = '');

  // T12 (AC14)
  C:= Default(TVerifyCounts);
  C.Match:= 180;
  C.Mismatch:= 3;
  Check('T12 rate = 3/183', Abs(MismatchRate(C) - 3 / 183) < 1E-9);
  Check('T12b rate 0 when match+mismatch = 0', MismatchRate(Default(TVerifyCounts)) = 0);
  // T13 (AC12)
  C.Empty:= 12;
  C.Skipped:= 5;
  Check('T13 summary line', SummaryLine('d.sqlite', 200, 1, C) =
    'verify-index: db=d.sqlite sample=200 seed=1 match=180 mismatch=3 empty=12 error=0 skipped=5 rate=1.6%',
    SummaryLine('d.sqlite', 200, 1, C));
  // T14
  R.Outcome:= voMismatch;
  R.Lsp:= [Loc('C:\p\Lib.pas', 12)];
  Check('T14 mismatch row line', RowLine(R) =
    'mismatch'#9'C:\p\Main.pas:10:5'#9'LibProc'#9'call'#9'dl=VerifyLib.LibProc @ C:\p\Lib.pas:7/40'#9'lsp=C:\p\Lib.pas:12',
    RowLine(R));
  // T15 (AC13)
  Opts:= Default(TVerifyOptions);
  Opts.DbPath:= 'd.sqlite';
  Opts.Sample:= 200;
  Opts.Seed:= 1;
  Rows:= [R];
  Doc:= ReportJson(Opts, 'x.exe', C, Rows);
  try
    Check('T15 json keys', (Doc.GetValue<string>('verb') = 'verify-index') and (Doc.GetValue<Integer>('counts.mismatch') = 3)
      and (Abs(Doc.GetValue<Double>('rate') - 0.0164) < 1E-4)
      and (Doc.GetValue<string>('rows[0].outcome') = 'mismatch') and (Doc.GetValue<Integer>('rows[0].dl.line') = 7),
      Doc.ToJSON);
  finally
    Doc.Free;
  end;
  // T16 (AC1-3)
  Sql:= VerifySampleSql(200, 3);
  Check('T16 sampling SQL', (Pos('LIMIT 200', Sql) > 0) and (Pos('3 * 2246822519', Sql) > 0)
    and (Pos('NOT IN (''local_var'',''param'')', Sql) > 0) and (Pos('inc_variant = 0', Sql) > 0), Sql);

  if Failed > 0 then
  begin
    Writeln(Failed, ' FAILED');
    Halt(1);
  end;
  Writeln('ALL PASS');
end.