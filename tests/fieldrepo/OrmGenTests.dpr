program OrmGenTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.52 lane TTGEN -- console tests for DRagLint.FieldRepo.OrmGen and
  DRagLint.FieldRepo.DataServiceGen (TableTools GenerateORMSource / UpdateORMSource /
  GenerateDataServiceUnits ported onto the field repository).

  Default run: unit checks on a repository built in %TEMP%; one PASS / FAIL line per check,
  then "SUMMARY pass=N fail=M"; exit code 0 only when fail=0. Contract: the DocInsight
  comments of TOrmGenerator.UpdateRegions / LoadTable, PlanUpdateOrm, PlanGenOrm,
  ApplyOrmChanges, OrmChangeDiff and PlanGenDataService.

  Tool modes used by tests\autotest\run_fieldrepo_ormgen_golden.ps1:
    --import <connection> <repo>     create <repo> and import the FIB$ registry (Firebird READ only)
    --golden <repo> <objects> <server> <client> <report>
                                     update-orm over the given folders (a COPY: the regenerated units are written there);
                                     per unit: byte-identical / identical-ignoring-blanks /
                                     identical-ignoring-blanks-and-case / different, region ids that
                                     differ, and a check that every byte outside the regions is kept
    --emit-fixture <dir>             the units the DLTester twin DLT.T170at.FieldrepoOrmgenRun compiles and runs }

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  System.Hash,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.SQLite,
  FireDAC.Phys.SQLiteDef,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.Stan.ExprFuncs,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DatS,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.FbImport in '..\..\src\sql\DRagLint.FieldRepo.FbImport.pas',
  DRagLint.FieldRepo.FbTypes in '..\\..\\src\\sql\\DRagLint.FieldRepo.FbTypes.pas',
  DRagLint.FieldRepo.DomainBind in '..\..\src\sql\DRagLint.FieldRepo.DomainBind.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.FieldRepo.OrmGen in '..\..\src\sql\DRagLint.FieldRepo.OrmGen.pas',
  DRagLint.Lint.GeneratedCode in '..\..\src\lint\DRagLint.Lint.GeneratedCode.pas',
  DRagLint.Lint.ReviewMarker in '..\..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.FieldRepo.OrmHeaders in '..\..\src\sql\DRagLint.FieldRepo.OrmHeaders.pas',
  DRagLint.FieldRepo.OrmUses in '..\..\src\sql\DRagLint.FieldRepo.OrmUses.pas',
  DRagLint.FieldRepo.DataServiceGen in '..\..\src\sql\DRagLint.FieldRepo.DataServiceGen.pas',
  DRagLint.FieldRepo.EventRow in '..\..\src\sql\DRagLint.FieldRepo.EventRow.pas',
  DRagLint.FieldRepo.EventRegions in '..\..\src\sql\DRagLint.FieldRepo.EventRegions.pas',
  DRagLint.FieldRepo.OrmCalc in '..\..\src\sql\DRagLint.FieldRepo.OrmCalc.pas',
  DRagLint.FieldRepo.ServerEvents in '..\..\src\sql\DRagLint.FieldRepo.ServerEvents.pas',
  DRagLint.FieldRepo.FieldEvents in '..\..\src\sql\DRagLint.FieldRepo.FieldEvents.pas',
  DRagLint.FieldRepo.EventSide in '..\..\src\sql\DRagLint.FieldRepo.EventSide.pas',
  DRagLint.FieldRepo.Handlers in '..\..\src\sql\DRagLint.FieldRepo.Handlers.pas',
  DRagLint.FieldRepo.GridColumnEvents in '..\..\src\sql\DRagLint.FieldRepo.GridColumnEvents.pas',
  DRagLint.FieldRepo.GridViewEvents in '..\..\src\sql\DRagLint.FieldRepo.GridViewEvents.pas',
  DRagLint.FieldRepo.ChangeSet in '..\..\src\sql\DRagLint.FieldRepo.ChangeSet.pas',
  DRagLint.FieldRepo.GridModel in '..\..\src\sql\DRagLint.FieldRepo.GridModel.pas',
  DRagLint.Lint.Compliance in '..\..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.MarkerHash in '..\..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.BodyShape in '..\..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.RuleCatalog in '..\..\src\lint\DRagLint.Lint.RuleCatalog.pas',
  DRagLint.FieldRepo.CalcPlace in '..\..\src\sql\DRagLint.FieldRepo.CalcPlace.pas',
  DRagLint.FieldRepo.HandlersRegions in '..\..\src\sql\DRagLint.FieldRepo.HandlersRegions.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.OrmAdopt in '..\..\src\sql\DRagLint.FieldRepo.OrmAdopt.pas',
  DRagLint.FieldRepo.OrmBase in '..\..\src\sql\DRagLint.FieldRepo.OrmBase.pas',
  DRagLint.FieldRepo.OrmLegacyForm in '..\..\src\sql\DRagLint.FieldRepo.OrmLegacyForm.pas',
  DRagLint.FieldRepo.OrmPlanJson in '..\..\src\sql\DRagLint.FieldRepo.OrmPlanJson.pas',
  DRagLint.FieldRepo.OrmPreserve in '..\..\src\sql\DRagLint.FieldRepo.OrmPreserve.pas',
  DRagLint.FieldRepo.OrmPublicBase in '..\..\src\sql\DRagLint.FieldRepo.OrmPublicBase.pas',
  DRagLint.FieldRepo.OrmRun in '..\..\src\sql\DRagLint.FieldRepo.OrmRun.pas',
  DRagLint.FieldRepo.OrmStreamForm in '..\..\src\sql\DRagLint.FieldRepo.OrmStreamForm.pas',
  DRagLint.FieldRepo.OrmTestGen in '..\..\src\sql\DRagLint.FieldRepo.OrmTestGen.pas',
  DRagLint.FieldRepo.OrmBlocks in '..\..\src\sql\DRagLint.FieldRepo.OrmBlocks.pas',
  DRagLint.FieldRepo.OrmFile in '..\..\src\sql\DRagLint.FieldRepo.OrmFile.pas',
  DRagLint.FieldRepo.OrmStorage in '..\..\src\sql\DRagLint.FieldRepo.OrmStorage.pas',
  DRagLint.FieldRepo.OrmListService in '..\..\src\sql\DRagLint.FieldRepo.OrmListService.pas',
  DRagLint.FieldRepo.FieldMarks in '..\..\src\sql\DRagLint.FieldRepo.FieldMarks.pas',
  DRagLint.FieldRepo.OrmSensitive in '..\..\src\sql\DRagLint.FieldRepo.OrmSensitive.pas',
  DRagLint.FieldRepo.OrmNewKey in '..\..\src\sql\DRagLint.FieldRepo.OrmNewKey.pas',
  DRagLint.FieldRepo.OrmUnitSet in '..\..\src\sql\DRagLint.FieldRepo.OrmUnitSet.pas',
  DRagLint.Sql.FbConnString in '..\..\src\sql\DRagLint.Sql.FbConnString.pas',
  DRagLint.Lint.TargetCompiler in '..\..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V280.CompilerNeeds in '..\..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.FieldRepo.OrmNames in '..\..\src\sql\DRagLint.FieldRepo.OrmNames.pas',
  DRagLint.Analysis.Cfg in '..\..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Analysis.DataFlow in '..\..\src\analysis\DRagLint.Analysis.DataFlow.pas',
  DRagLint.Analysis.Flow.Lattices in '..\..\src\analysis\DRagLint.Analysis.Flow.Lattices.pas',
  DRagLint.Analysis.Purity in '..\..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Analysis.StructWalk in '..\..\src\analysis\DRagLint.Analysis.StructWalk.pas',
  DRagLint.Analysis.UnitNames in '..\..\src\analysis\DRagLint.Analysis.UnitNames.pas',
  DRagLint.Hover.Renderer in '..\..\src\cli\DRagLint.Hover.Renderer.pas',
  DRagLint.Hover.Returns in '..\..\src\cli\DRagLint.Hover.Returns.pas',
  DRagLint.Core.ControlChannel in '..\..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.FileTime in '..\..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.Interfaces in '..\..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.JobObject in '..\..\src\core\DRagLint.Core.JobObject.pas',
  DRagLint.Core.JsonFile in '..\..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.LintBudget in '..\..\src\core\DRagLint.Core.LintBudget.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.Notices in '..\..\src\core\DRagLint.Core.Notices.pas',
  DRagLint.Core.OutputEncoding in '..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.PascalText in '..\..\src\core\DRagLint.Core.PascalText.pas',
  DRagLint.Core.StudioEnv in '..\..\src\core\DRagLint.Core.StudioEnv.pas',
  DRagLint.Core.TextBlocks in '..\..\src\core\DRagLint.Core.TextBlocks.pas',
  DRagLint.Core.CodeTokens in '..\..\src\core\DRagLint.Core.CodeTokens.pas',
  DRagLint.Core.Versions in '..\..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Diagnostics.AstChecks in '..\..\src\diagnostics\DRagLint.Diagnostics.AstChecks.pas',
  DRagLint.Diagnostics.FlowChecks in '..\..\src\diagnostics\DRagLint.Diagnostics.FlowChecks.pas',
  DRagLint.Diagnostics.FreedUse in '..\..\src\diagnostics\DRagLint.Diagnostics.FreedUse.pas',
  DRagLint.Diagnostics.LeakProof in '..\..\src\diagnostics\DRagLint.Diagnostics.LeakProof.pas',
  DRagLint.Diagnostics.ParseCache in '..\..\src\diagnostics\DRagLint.Diagnostics.ParseCache.pas',
  DRagLint.Diagnostics.TestUnits in '..\..\src\diagnostics\DRagLint.Diagnostics.TestUnits.pas',
  DRagLint.Diagnostics.TextOrigin in '..\..\src\diagnostics\DRagLint.Diagnostics.TextOrigin.pas',
  DRagLint.Diagnostics.UnassignedProof in '..\..\src\diagnostics\DRagLint.Diagnostics.UnassignedProof.pas',
  DRagLint.Diagnostics.ClassTests in '..\..\src\diagnostics\DRagLint.Diagnostics.ClassTests.pas',
  DRagLint.Doc.CoveredBy in '..\..\src\doc\DRagLint.Doc.CoveredBy.pas',
  DRagLint.Query.CallerWalk in '..\..\src\query\DRagLint.Query.CallerWalk.pas',
  DRagLint.Doc.Facts in '..\..\src\doc\DRagLint.Doc.Facts.pas',
  DRagLint.Doc.GitSince in '..\..\src\doc\DRagLint.Doc.GitSince.pas',
  DRagLint.Doc.Harvest in '..\..\src\doc\DRagLint.Doc.Harvest.pas',
  DRagLint.Doc.ProjectTags in '..\..\src\doc\DRagLint.Doc.ProjectTags.pas',
  DRagLint.Doc.Regions in '..\..\src\doc\DRagLint.Doc.Regions.pas',
  DRagLint.Doc.SharedFacts in '..\..\src\doc\DRagLint.Doc.SharedFacts.pas',
  DRagLint.Doc.SymbolFacts in '..\..\src\doc\DRagLint.Doc.SymbolFacts.pas',
  DRagLint.Doc.Wiki in '..\..\src\doc\DRagLint.Doc.Wiki.pas',
  DRagLint.Index.AncestorScope in '..\..\src\index\DRagLint.Index.AncestorScope.pas',
  DRagLint.Index.AnonScopes in '..\..\src\index\DRagLint.Index.AnonScopes.pas',
  DRagLint.Index.CallResolver in '..\..\src\index\DRagLint.Index.CallResolver.pas',
  DRagLint.Index.CallSites in '..\..\src\index\DRagLint.Index.CallSites.pas',
  DRagLint.Index.Closure in '..\..\src\index\DRagLint.Index.Closure.pas',
  DRagLint.Index.DispatchResolver in '..\..\src\index\DRagLint.Index.DispatchResolver.pas',
  DRagLint.Index.Freshness in '..\..\src\index\DRagLint.Index.Freshness.pas',
  DRagLint.Index.Glob in '..\..\src\index\DRagLint.Index.Glob.pas',
  DRagLint.Index.IncludeUses in '..\..\src\index\DRagLint.Index.IncludeUses.pas',
  DRagLint.Index.IndexFacts in '..\..\src\index\DRagLint.Index.IndexFacts.pas',
  DRagLint.Index.LibraryOracle.Lookup in '..\..\src\index\DRagLint.Index.LibraryOracle.Lookup.pas',
  DRagLint.Index.LibraryOracle in '..\..\src\index\DRagLint.Index.LibraryOracle.pas',
  DRagLint.Index.Manifest in '..\..\src\index\DRagLint.Index.Manifest.pas',
  DRagLint.Lint.Config in '..\..\src\lint\DRagLint.Lint.Config.pas',
  DRagLint.Lint.InReach in '..\..\src\lint\DRagLint.Lint.InReach.pas',
  DRagLint.Lint.OutArgument in '..\..\src\lint\DRagLint.Lint.OutArgument.pas',
  DRagLint.Lint.ProjectChecks.Parse in '..\..\src\lint\DRagLint.Lint.ProjectChecks.Parse.pas',
  DRagLint.Lint.QueryRules in '..\..\src\lint\DRagLint.Lint.QueryRules.pas',
  DRagLint.Lint.QueryShapes in '..\..\src\lint\DRagLint.Lint.QueryShapes.pas',
  DRagLint.Lint.RefTypeRules in '..\..\src\lint\DRagLint.Lint.RefTypeRules.pas',
  DRagLint.Lint.RetiredRules in '..\..\src\lint\DRagLint.Lint.RetiredRules.pas',
  DRagLint.Lint.RuleGuard in '..\..\src\lint\DRagLint.Lint.RuleGuard.pas',
  DRagLint.Lint.SchemaRules in '..\..\src\lint\DRagLint.Lint.SchemaRules.pas',
  DRagLint.Lint.SharedScope in '..\..\src\lint\DRagLint.Lint.SharedScope.pas',
  DRagLint.Lint.SharedUnit in '..\..\src\lint\DRagLint.Lint.SharedUnit.pas',
  DRagLint.V151.Api in '..\..\src\lint\v151\DRagLint.V151.Api.pas',
  DRagLint.V154.SCHEMA.Support in '..\..\src\lint\v154\DRagLint.V154.SCHEMA.Support.pas',
  DRagLint.V154.SqlText in '..\..\src\lint\v154\DRagLint.V154.SqlText.pas',
  DRagLint.V156.FACTA.Support in '..\..\src\lint\v156\DRagLint.V156.FACTA.Support.pas',
  DRagLint.V164.RepoFacts in '..\..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.V220.TypedFacts in '..\..\src\lint\v220\DRagLint.V220.TypedFacts.pas',
  DRagLint.V220.TypedRules2 in '..\..\src\lint\v220\DRagLint.V220.TypedRules2.pas',
  DRagLint.V220.TypeOnlyFacts in '..\..\src\lint\v220\DRagLint.V220.TypeOnlyFacts.pas',
  DRagLint.LSP.SyntaxTree in '..\..\src\lsp\DRagLint.LSP.SyntaxTree.pas',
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
  DRagLint.Parser.ValueUses in '..\..\src\parser\DRagLint.Parser.ValueUses.pas',
  DRagLint.Preprocess.Decls in '..\..\src\preprocess\DRagLint.Preprocess.Decls.pas',
  DRagLint.Preprocess.Expr in '..\..\src\preprocess\DRagLint.Preprocess.Expr.pas',
  DRagLint.Preprocess.Lexer in '..\..\src\preprocess\DRagLint.Preprocess.Lexer.pas',
  DRagLint.Preprocess in '..\..\src\preprocess\DRagLint.Preprocess.pas',
  DRagLint.Project.LegacyOptions in '..\..\src\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Preprocess.Profile in '..\..\src\preprocess\DRagLint.Preprocess.Profile.pas',
  DRagLint.Preprocess.Tolerance in '..\..\src\preprocess\DRagLint.Preprocess.Tolerance.pas',
  DRagLint.Preprocess.Types in '..\..\src\preprocess\DRagLint.Preprocess.Types.pas',
  DRagLint.Project.OwnRoots in '..\..\src\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Project.Resolver in '..\..\src\project\DRagLint.Project.Resolver.pas',
  DRagLint.Project.Settings in '..\..\src\project\DRagLint.Project.Settings.pas',
  DRagLint.Query.Callers in '..\..\src\query\DRagLint.Query.Callers.pas',
  DRagLint.Query.IdentWords in '..\..\src\query\DRagLint.Query.IdentWords.pas',
  DRagLint.Query.Vcs in '..\..\src\query\DRagLint.Query.Vcs.pas',
  DRagLint.Refactor.DocStub in '..\..\src\refactor\DRagLint.Refactor.DocStub.pas',
  DRagLint.Core.BackupFile in '..\..\src\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Refactor.TextEdit in '..\..\src\refactor\DRagLint.Refactor.TextEdit.pas',
  DRagLint.FieldRepo.AddColumn in '..\..\src\sql\DRagLint.FieldRepo.AddColumn.pas',
  DRagLint.FieldRepo.CacheOrigin in '..\..\src\sql\DRagLint.FieldRepo.CacheOrigin.pas',
  DRagLint.FieldRepo.CacheOriginTrace in '..\..\src\sql\DRagLint.FieldRepo.CacheOriginTrace.pas',
  DRagLint.FieldRepo.CaptionRule in '..\..\src\sql\DRagLint.FieldRepo.CaptionRule.pas',
  DRagLint.FieldRepo.CrossTable in '..\..\src\sql\DRagLint.FieldRepo.CrossTable.pas',
  DRagLint.FieldRepo.DatasetEvents in '..\..\src\sql\DRagLint.FieldRepo.DatasetEvents.pas',
  DRagLint.FieldRepo.DatasetHome in '..\..\src\sql\DRagLint.FieldRepo.DatasetHome.pas',
  DRagLint.FieldRepo.DbProvider in '..\..\src\sql\DRagLint.FieldRepo.DbProvider.pas',
  DRagLint.FieldRepo.DbProviderFb in '..\..\src\sql\DRagLint.FieldRepo.DbProviderFb.pas',
  DRagLint.FieldRepo.CaptionSources in '..\..\src\sql\DRagLint.FieldRepo.CaptionSources.pas',
  DRagLint.FieldRepo.DfmRead in '..\..\src\sql\DRagLint.FieldRepo.DfmRead.pas',
  DRagLint.FieldRepo.DfmReadCalc in '..\..\src\sql\DRagLint.FieldRepo.DfmReadCalc.pas',
  DRagLint.FieldRepo.DfmReadInherit in '..\..\src\sql\DRagLint.FieldRepo.DfmReadInherit.pas',
  DRagLint.FieldRepo.DfmReadLinks in '..\..\src\sql\DRagLint.FieldRepo.DfmReadLinks.pas',
  DRagLint.FieldRepo.DfmReadPlan in '..\..\src\sql\DRagLint.FieldRepo.DfmReadPlan.pas',
  DRagLint.FieldRepo.DfmReadSelection in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSelection.pas',
  DRagLint.FieldRepo.DfmReadSql in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSql.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.Exceptions in '..\..\src\sql\DRagLint.FieldRepo.Exceptions.pas',
  DRagLint.FieldRepo.GridRead in '..\..\src\sql\DRagLint.FieldRepo.GridRead.pas',
  DRagLint.FieldRepo.GridReadPlan in '..\..\src\sql\DRagLint.FieldRepo.GridReadPlan.pas',
  DRagLint.FieldRepo.GridViewEventRead in '..\..\src\sql\DRagLint.FieldRepo.GridViewEventRead.pas',
  DRagLint.FieldRepo.Locate in '..\..\src\sql\DRagLint.FieldRepo.Locate.pas',
  DRagLint.FieldRepo.RelationGraph in '..\..\src\sql\DRagLint.FieldRepo.RelationGraph.pas',
  DRagLint.FieldRepo.RelationRepo in '..\..\src\sql\DRagLint.FieldRepo.RelationRepo.pas',
  DRagLint.FieldRepo.SchemaFacts in '..\..\src\sql\DRagLint.FieldRepo.SchemaFacts.pas',
  DRagLint.FieldRepo.SchemaFactsEx in '..\..\src\sql\DRagLint.FieldRepo.SchemaFactsEx.pas',
  DRagLint.Storage.FastRows in '..\..\src\storage\DRagLint.Storage.FastRows.pas',
  DRagLint.Storage.FileMembership in '..\..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\..\src\storage\DRagLint.Storage.Schema.pas',
  DRagLint.Storage.SQLite in '..\..\src\storage\DRagLint.Storage.SQLite.pas',
  TreeSitter in '..\..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitter.Query in '..\..\third_party\delphi-tree-sitter\TreeSitter.Query.pas',
  TreeSitterLib in '..\..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Charts.Diff in '..\..\src\charts\DRagLint.Charts.Diff.pas',
  DRagLint.Core.NameRegEx in '..\..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Core.DelphiName in '..\..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Diagnostics.OncePerCause in '..\..\src\diagnostics\DRagLint.Diagnostics.OncePerCause.pas',
  DRagLint.Lint.DeclBody in '..\..\src\lint\DRagLint.Lint.DeclBody.pas',
  DRagLint.Lint.DirectiveNames in '..\..\src\lint\DRagLint.Lint.DirectiveNames.pas',
  DRagLint.Index.OverloadChoice in '..\..\src\index\DRagLint.Index.OverloadChoice.pas',
  DRagLint.V312.HeldInterfaces in '..\..\src\lint\v312\DRagLint.V312.HeldInterfaces.pas',
  DRagLint.FieldRepo.SchemaKeys in '..\..\src\sql\DRagLint.FieldRepo.SchemaKeys.pas',
  DRagLint.FieldRepo.CalcLoop in '..\..\src\sql\DRagLint.FieldRepo.CalcLoop.pas',
  DRagLint.FieldRepo.FieldClass in '..\..\src\sql\DRagLint.FieldRepo.FieldClass.pas',
  DRagLint.FieldRepo.ConnCharset in '..\..\src\sql\DRagLint.FieldRepo.ConnCharset.pas',
  DRagLint.Index.NonUnit in '..\..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas',
  DRagLint.FieldRepo.OrmFieldLabels in '..\..\src\sql\DRagLint.FieldRepo.OrmFieldLabels.pas';

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GDir: string;

procedure Check(const pName: string; pCond: Boolean; const pDetail: string = '');
begin
  if pCond then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

function Sp(pCount: Integer): string;
begin
  Result := StringOfChar(' ', pCount);
end;

function FixedGuid: TGUID;
begin
  Result := StringToGUID('{11111111-2222-3333-4444-555555555555}');
end;

procedure AddRow(pConn: TFDConnection; const pTable, pField, pVarType, pAsType: string;
  pPk: Boolean; const pSeq: string; pIsEnum: Boolean = False; const pEnumType: string = '';
  pCalc: Boolean = False; pKind: Integer = 1; const pDocSummary: string = '';
  const pDefault: string = '');
begin
  pConn.ExecSQL('INSERT INTO DL_FIELDS_INFO (TABLE_NAME, FIELD_NAME, VAR_TYPE, FIELD_AS_TYPE, ' +
    'PRIMARY_KEY, SEQUENCE_NAME, ISENUM, ENUMTYPE, ISCALCULATED, FIELD_KIND, DOC_SUMMARY, ' +
    'DOC_REMARKS, DEFAULTVAL) VALUES (:a, :b, :c, :d, :e, :f, :g, :h, :i, :j, :k, :l, :m)',
    [pTable, pField, pVarType, pAsType, Ord(pPk), pSeq, Ord(pIsEnum), pEnumType, Ord(pCalc),
     pKind, pDocSummary, '', pDefault]);
end;

function NewFixtureRepo: TFDConnection;
var
  vFile: string;
begin
  vFile := TPath.Combine(GDir, 'fixture.dlrepo');
  if TFile.Exists(vFile) then
    TFile.Delete(vFile);
  CreateRepository(vFile);
  Result := OpenRepository(vFile, False);
  AddRow(Result, 'ORDERS', 'ID', 'Int64', 'AsLargeInt', True, 'GEN_ORDERS_ID');
  AddRow(Result, 'ORDERS', 'NAME', 'string', 'AsString', False, '', False, '', False, 1, 'The name');
  AddRow(Result, 'ORDERS', 'CALC', 'string', 'AsString', False, '', False, '', True);
  AddRow(Result, 'ORDERS', 'STATUS', 'Byte', 'AsByte', False, '', True, 'TOrderStatus');
  AddRow(Result, 'ORDERS', 'GHOST', 'string', 'AsString', False, '', False, '', False, 0);
  AddRow(Result, 'LINE$ITEM', 'ORDER_ID', 'Int64', 'AsLargeInt', True, '');
  AddRow(Result, 'LINE$ITEM', 'LINE_NO', 'Integer', 'AsInteger', True, '');
  AddRow(Result, 'LINE$ITEM', 'MEMO', 'TStringList', 'AsString', False, '', False, '', False, 1,
    'Line one'#13#10'Line two');
end;

function Region(const pId: string; const pBody: string): string;
begin
  Result := '  {$REGION ''DB-RAD ' + pId + '''}'#13#10 + pBody + '  {$ENDREGION ''DB-RAD ' + pId + '''}'#13#10;
end;

{ OrmContentHash of DRagLint.FieldRepo.HandlersRegions, written out (1.55 R-155-ORMWS): SHA-256 of the body with every
  space, tab and line break removed, 16 hex }
function HashOf(const pBody: string): string;
begin
  Result := THashSHA2.GetHashString(pBody.Replace(' ', '').Replace(#9, '').Replace(#13, '').Replace(#10, '')).Substring(0, 16).ToLower;
end;

{ Region with the hash of its body in the start marker, as update-orm writes it (1.55 UPDORM Q2) }
function HRegion(const pId: string; const pBody: string): string;
begin
  Result := '  {$REGION ''DB-RAD ' + pId + ' hash=' + HashOf(pBody) + '''}'#13#10 + pBody + '  {$ENDREGION ''DB-RAD ' + pId + '''}'#13#10;
end;

function RegionBody(const pText, pId: string): string;
var
  vLines: TArray<string>;
  vId: string;
  I: Integer;
  vIn: Boolean;
begin
  Result := '';
  vIn := False;
  vLines := OrmSplitLines(pText);
  for I := 0 to High(vLines) do
  begin
    if vIn and IsOrmRegionEnd(vLines[I]) then
      Exit;
    if vIn then
      Result := Result + vLines[I] + #13#10
    else if IsOrmRegionStart(vLines[I], vId) and (vId = pId) then
      vIn := True;
  end;
end;

procedure TestRegionMarkers;
var
  vId: string;
begin
  Check('R1 start DB-RAD 2', IsOrmRegionStart('    {$REGION ''DB-RAD 2''}', vId) and (vId = '2'), vId);
  Check('R2 start DB-RAD 1A', IsOrmRegionStart('{$REGION ''DB-RAD 1A''}', vId) and (vId = '1A'), vId);
  Check('R3 start lower case cl-key', IsOrmRegionStart('{$region ''db-rad cl-key''}', vId) and (vId = 'CL-KEY'), vId);
  Check('R4 Documentation region is not DB-RAD', not IsOrmRegionStart('{$REGION ''Documentation''}', vId) and (vId = ''));
  Check('R5 end with DB-RAD', IsOrmRegionEnd('  {$ENDREGION ''DB-RAD 2''}'));
  Check('R6 bare ENDREGION is not a DB-RAD end', not IsOrmRegionEnd('{$ENDREGION}'));
  { ORM3 uFOLDERS.PAS:276: a hand-written region that merely MENTIONS DB-RAD (TableTools emptied it) }
  Check('R7 name mentioning DB-RAD is not a DB-RAD region', not IsOrmRegionStart('{$REGION ''MicStream prototype -- hand-written, not DB-RAD''}', vId), vId);
  Check('R8 its end is not a DB-RAD end', not IsOrmRegionEnd('{$ENDREGION ''MicStream prototype -- hand-written, not DB-RAD''}'));
  Check('R9 DB-RAD without an id is not a region', not IsOrmRegionStart('{$REGION ''DB-RAD''}', vId), vId);
end;

procedure TestLoadAndSections(pRepo: TFDConnection);
var
  vGen: TOrmGenerator;
  vText, vOut, vBody: string;
  vCount: Integer;
  vNames: TArray<string>;
begin
  vGen := TOrmGenerator.Create(pRepo);
  try
    vNames := vGen.TableNames;
    Check('L1 table names ordered', (Length(vNames) = 2) and (vNames[0] = 'LINE$ITEM') and (vNames[1] = 'ORDERS'),
      string.Join(',', vNames));
    { 1.66 ORMT2-E: a region without a hash is regenerated when its body is generator output -- here an older
      generation without STATUS; hand text in it is kept (L6c) }
    vText := 'unit uORDERS;'#13#10 + Region('1', '    fID : Int64;'#13#10'    fNAME : string;'#13#10) + Region('7', '') +
      Region('9', '      if Obj.ID <= 0 then'#13#10'        Obj.ID:= NextID;'#13#10);
    vOut := vGen.UpdateRegions(vText, 'ORDERS', False, vCount);
    Check('L2 three regions found', vCount = 3, IntToStr(vCount));
    { field list: FIELD_KIND 1 only, calculated left out, ordered by FIELD_NAME: ID, NAME, STATUS }
    vBody := RegionBody(vOut, '1');
    Check('L3 region 1 = ID, NAME, STATUS (no CALC, no GHOST)', vBody =
      '    fID' + Sp(23) + ': Int64' + Sp(5) + ';'#13#10 +
      '    fNAME' + Sp(21) + ': string' + Sp(4) + ';'#13#10 +
      '    fSTATUS' + Sp(19) + ': TOrderStatus;'#13#10, vBody);
    vBody := RegionBody(vOut, '7');
    Check('L4 region 7 NAME accessor is GetNAME', Pos('function TmcORDERS.GetNAME: string;'#13#10'begin'#13#10 +
      '  result:= fNAME;'#13#10'end;'#13#10#13#10'procedure TmcORDERS.SetNAME(const Value: string);'#13#10 +
      'begin'#13#10'  fNAME:= Value;'#13#10'  FModified:= True;'#13#10'end;'#13#10#13#10, vBody) > 0, vBody);
    vBody := RegionBody(vOut, '9');
    Check('L5 region 9 generator key gets the next number of its sequence', vBody.StartsWith(
      '      if Obj.ID <= 0 then'#13#10'        Obj.ID:= NextSequence(ThreadStorage, ''GEN_ORDERS_ID'');'#13#10 +
      '      QRYSave.Params[0].AsLargeInt:= Obj.ID ;'#13#10), vBody);
    { B33 (1.52 BK-TTFINISH): the plain parameter binding uses the FIELD_AS_TYPE accessor, the
      form the ORM3 units were generated with, not .Value }
    Check('L5b region 9 plain param uses FIELD_AS_TYPE (old .AsString form)',
      (Pos('      QRYSave.Params[1].AsString:= Obj.NAME ;', vBody) > 0) and (Pos('.Value:=', vBody) = 0), vBody);
    { 2.5 ORMBINDTS25: Set1Byte in the legacy form too -- .AsByte raises FireDAC [Stan]-19 on a BINARY(1) parameter }
    Check('L6 region 9 enum param is Set1Byte (legacy form too, 2.5)', vBody.Contains('      Set1Byte(QRYSave.Params[2], Obj.STATUS.ToByte);'), vBody);
    { --save-form current: the TableTools 2026-05-19 forms }
    vGen.SaveForm := osfCurrent;
    vBody := RegionBody(vGen.UpdateRegions(vText, 'ORDERS', False, vCount), '9');
    vGen.SaveForm := osfLegacy;
    Check('L6b current form: .Value and Set1Byte',
      (Pos('      QRYSave.Params[1].Value:= Obj.NAME ;', vBody) > 0) and
      (vBody.Contains('      Set1Byte(QRYSave.Params[2], Obj.STATUS.ToByte);')), vBody);
    { positive control (1.66 ORMT2-E): the same regions holding hand text and no hash are kept byte for byte and named }
    vOut := vGen.UpdateRegions('unit uORDERS;'#13#10 + Region('1', '    junk'#13#10) + Region('9', 'old'#13#10), 'ORDERS', False, vCount);
    Check('L6c hand text in regions 1 and 9 without a hash: kept byte for byte',
      (RegionBody(vOut, '1') = '    junk'#13#10) and (RegionBody(vOut, '9') = 'old'#13#10), vOut);
    Check('L6d and named with their lines', (Length(vGen.KeptForeign) = 2) and (string.Join(',', vGen.KeptEdited) = '1,9') and
      (vGen.KeptForeign[0].Id + ':' + string.Join(',', vGen.KeptForeign[0].Lines) = '1:junk') and
      (vGen.KeptForeign[1].Id + ':' + string.Join(',', vGen.KeptForeign[1].Lines) = '9:old'), string.Join(',', vGen.KeptEdited));
    { composite key without generator, '$' table }
    vText := Region('CL-NEXTID', '') + Region('9', '') + Region('2', '');
    vOut := vGen.UpdateRegions(vText, 'LINE$ITEM', True, vCount);
    vBody := RegionBody(vOut, 'CL-NEXTID');
    Check('L7 CL-NEXTID without generator', Pos('  // LINE_ITEM uses a composite key without a Firebird generator.', vBody) > 0, vBody);
    vBody := RegionBody(vOut, '9');
    Check('L8 region 9 non-generator keys validated', Pos('Cannot Save to LINE$ITEM', vBody) > 0, vBody);
    Check('L8b TStringList param is AsString (legacy form)', Pos('].AsString:= Obj.MEMO.Text;', vBody) > 0, vBody);
    vGen.SaveForm := osfCurrent;
    vBody := RegionBody(vGen.UpdateRegions(vText, 'LINE$ITEM', True, vCount), '9');
    vGen.SaveForm := osfLegacy;
    Check('L8c TStringList param is AsWideMemo (current form)', Pos('].AsWideMemo:= Obj.MEMO.Text;', vBody) > 0, vBody);
    vBody := RegionBody(vOut, '2');
    Check('L9 region 2 interface form with DOC_SUMMARY lines', Pos('/// Line one'#13#10'/// Line two'#13#10, vBody) > 0, vBody);
    { the accessor of NAME hides TComponent.SetName: reintroduce in the class, not in the interface }
    vBody := RegionBody(vGen.UpdateRegions(Region('1A', ''), 'ORDERS', False, vCount), '1A');
    Check('L4b region 1A: SetNAME is reintroduced, no other setter is', vBody.Contains('    procedure SetNAME(const Value: string); reintroduce;'#13#10) and
      vBody.Contains('    procedure SetID(const Value: Int64);'#13#10), vBody);
    vBody := RegionBody(vGen.UpdateRegions(Region('2', ''), 'ORDERS', True, vCount), '2');
    Check('L4c interface form has no directive', vBody.Contains('    procedure SetNAME(const Value: string);'#13#10), vBody);
    { summaries: the author's text stays, a placeholder or an empty one becomes what the row says }
    Check('S1 DOC_SUMMARY of the row is kept', vBody.Contains('/// The name'#13#10), vBody);
    Check('S2 empty DOC_SUMMARY: column and key', vBody.Contains('/// <summary>'#13#10'/// Column ORDERS.ID, part of the primary key.'#13#10'/// </summary>'), vBody);
    Check('S3 empty DOC_REMARKS: no remarks block', not vBody.Contains('<remarks>'), vBody);
    pRepo.ExecSQL('INSERT INTO DL_FIELDS_INFO (TABLE_NAME, FIELD_NAME, VAR_TYPE, FIELD_AS_TYPE, FIELD_KIND, DISPLAY_LABEL, DOC_SUMMARY, DOC_REMARKS, DOCUMENTATION) ' +
      'VALUES (''DOCT'', ''AFIELD'', ''string'', ''AsString'', 1, ''A <b> & c'', ''Summary here'', ''Remarks here'', NULL), ' +
      '(''DOCT'', ''BFIELD'', ''string'', ''AsString'', 1, ''B'', '' summary HERE '', ''Keep me'', ''From the documentation column'')');
    try
      vBody := RegionBody(vGen.UpdateRegions(Region('2', ''), 'DOCT', False, vCount), '2');
      Check('S4 placeholder: label in XML-safe form, placeholder remarks dropped', vBody.Contains('/// Column DOCT.AFIELD ("A &lt;b&gt; &amp; c").'#13#10) and
        not vBody.Contains('Remarks here'), vBody);
      Check('S5 DOCUMENTATION wins over the built text, real remarks kept', vBody.Contains('/// From the documentation column'#13#10) and vBody.Contains('/// Keep me'#13#10), vBody);
    finally
      pRepo.ExecSQL('DELETE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''DOCT''');
    end;
    { regions 4 / 6: both objects named; nothing for a table without stored columns }
    Check('C1 region 6', RegionBody(vGen.UpdateRegions(Region('6', ''), 'LINE$ITEM', False, vCount), '6').StartsWith(
      '      var LDest: TmcLINE_ITEM:= TmcLINE_ITEM(Dest);'#13#10'      LDest.LINE_NO' + Sp(18) + ':= Self.fLINE_NO' + Sp(18) + ';'#13#10));
    { a column the generator creates (region 14) and frees (region 15) is copied by content, any other class column by reference }
    vBody := RegionBody(vGen.UpdateRegions(Region('4', ''), 'LINE$ITEM', False, vCount), '4');
    Check('C4 region 4: the owned list is assigned, nil source clears, nil destination and self-assignment are skipped',
      vBody.Contains('      if Assigned(Self.fMEMO) and (LSource <> Self) then'#13#10'        if Assigned(LSource.MEMO) then'#13#10 +
        '          Self.fMEMO.Assign(LSource.MEMO)'#13#10'        else'#13#10'          Self.fMEMO.Clear;'#13#10) and not vBody.Contains('Self.fMEMO:='), vBody);
    vBody := RegionBody(vGen.UpdateRegions(Region('6', ''), 'LINE$ITEM', False, vCount), '6');
    Check('C5 region 6: same for AssignTo, then Modified (an owned column has no setter call)',
      vBody.Contains('      if Assigned(LDest.MEMO) and (LDest <> Self) then'#13#10'        if Assigned(Self.fMEMO) then'#13#10 +
        '          LDest.MEMO.Assign(Self.fMEMO)'#13#10'        else'#13#10'          LDest.MEMO.Clear;'#13#10) and vBody.EndsWith('      LDest.Modified:= True;'#13#10) and not vBody.Contains('LDest.MEMO:='), vBody);
    vBody := RegionBody(vGen.UpdateRegions(Region('5', ''), 'LINE$ITEM', False, vCount), '5');
    Check('C7 region 5 (AssignI): the content is copied, the alias test is by instance, the getter is read once',
      vBody.Contains('    var LMEMO: TStringList:= Value.MEMO;'#13#10'    if Assigned(Self.fMEMO) and (Self.fMEMO <> LMEMO) then'#13#10 +
        '      if Assigned(LMEMO) then'#13#10'        Self.fMEMO.Assign(LMEMO)'#13#10'      else'#13#10'        Self.fMEMO.Clear;'#13#10) and
      not vBody.Contains('fMEMO' + Sp(20) + ':=') and not vBody.Contains('Self <>'), vBody);
    Check('C6 the owned test is the one regions 14 / 15 use',
      RegionBody(vGen.UpdateRegions(Region('14', ''), 'LINE$ITEM', False, vCount), '14').Contains('fMEMO:= TStringList.Create;') and
      RegionBody(vGen.UpdateRegions(Region('15', ''), 'LINE$ITEM', False, vCount), '15').Contains('fMEMO.Free;') and
      not RegionBody(vGen.UpdateRegions(Region('6', ''), 'ORDERS', False, vCount), '6').Contains('Modified'));
    Check('C2 region 11 declares its enumeration local only when needed',
      RegionBody(vGen.UpdateRegions(Region('11', ''), 'ORDERS', False, vCount), '11').StartsWith('  var EnumByte: Byte;'#13#10) and
      not RegionBody(vGen.UpdateRegions(Region('11', ''), 'LINE$ITEM', False, vCount), '11').Contains('var EnumByte'));
    pRepo.ExecSQL('INSERT INTO DL_FIELDS_INFO (TABLE_NAME, FIELD_NAME, VAR_TYPE, FIELD_AS_TYPE, FIELD_KIND, ISCALCULATED) VALUES (''NOCOL'', ''C'', ''string'', ''AsString'', 1, 1)');
    try
      { stamped regions of an older generation (1.66 ORMT2-E: 'x' without a hash is hand text and kept) }
      vOut := vGen.UpdateRegions(HRegion('4', 'x'#13#10) + HRegion('6', 'x'#13#10) + HRegion('11', 'x'#13#10), 'NOCOL', False, vCount);
      Check('C3 no stored column: empty regions, no unused local', vOut = HRegion('4', '') + HRegion('6', '') + HRegion('11', ''), vOut);
    finally
      pRepo.ExecSQL('DELETE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''NOCOL''');
    end;
    Check('L10 unknown table raises EOrmGenError', (function: Boolean
      begin
        Result := False;
        try
          vGen.LoadTable('NOPE');
        except
          on E: EOrmGenError do
            Result := True;
        end;
      end)());
  finally
    vGen.Free;
  end;
end;

procedure TestBytesOutsideRegions(pRepo: TFDConnection);
var
  vGen: TOrmGenerator;
  vText, vOut, vWant, vBody4: string;
  vCount: Integer;

  function Updated(const pText: string): string;
  begin
    try
      Result := vGen.UpdateRegions(pText, 'ORDERS', False, vCount);
    except
      on E: Exception do
        Result := E.ClassName + ': ' + E.Message;
    end;
  end;

  procedure Refused(const pName, pText, pReason: string);
  begin
    vOut := Updated(pText);
    Check(pName, vOut.StartsWith('EOrmRegionError: ') and vOut.Contains(pReason), vOut);
  end;

  procedure CheckText(const pName, pGot, pWant: string);
  begin
    Check(pName, pGot = pWant, pGot);
  end;

begin
  vGen := TOrmGenerator.Create(pRepo);
  try
    { LF-only lines, a tab, trailing blanks and no final line end outside the regions; 1.66 ORMT2-E: the old body is
      TableTools output (its with-form line), so the region without a hash is regenerated }
    vText := 'unit uORDERS;'#10'  x := 1;  '#9#10 + '  {$REGION ''DB-RAD 4''}'#10'      fID:= ID;'#10 +
      '  {$ENDREGION ''DB-RAD 4''}'#10'end.';
    vOut := vGen.UpdateRegions(vText, 'ORDERS', False, vCount);
    vWant := '      var LSource: TmcORDERS:= TmcORDERS(Source);'#13#10 +
      '      Self.fID' + Sp(23) + ':= LSource.ID' + Sp(23) + ';'#13#10 +
      '      Self.fNAME' + Sp(21) + ':= LSource.NAME' + Sp(21) + ';'#13#10 +
      '      Self.fSTATUS' + Sp(19) + ':= LSource.STATUS' + Sp(19) + ';'#13#10;
    { 1.55 UPDORM Q2: the start marker gets the hash of the new body }
    Check('B1 outside bytes kept (LF, tab, blanks, no final EOL)', vOut =
      'unit uORDERS;'#10'  x := 1;  '#9#10'  {$REGION ''DB-RAD 4 hash=' + HashOf(vWant) + '''}'#10 + vWant +
      '  {$ENDREGION ''DB-RAD 4''}'#10'end.', vOut);
    vBody4 := vWant;
    { positive control: a text without regions comes back byte for byte }
    vText := 'a'#13'b'#10'c'#13#10'd';
    Check('B2 text without regions unchanged', vGen.UpdateRegions(vText, 'ORDERS', False, vCount) = vText);
    Check('B3 no region counted', vCount = 0);
    { 1.55 UPDORM (owner 2026-11-26): a region whose id update-orm does not generate is hand code, kept byte for
      byte; the known regions of the unit are still updated. TableTools emptied such a region (1.53.1 refused the unit). }
    vText := Region('99', 'keep?'#13#10) + Region('4', '      fID:= ID;'#13#10);
    vWant := Region('99', 'keep?'#13#10) + Updated(Region('4', ''));
    CheckText('B4 unknown region id: kept as it is, region 4 updated', Updated(vText), vWant);
    Check('B4a only region 4 is counted', vCount = 1, IntToStr(vCount));
    Check('B4a2 control: region 4 changed', vWant <> vText);
    CheckText('B4b a hand region named DB-RAD is kept', Updated(Region('notes', 'keep'#13#10)), Region('notes', 'keep'#13#10));
    CheckText('B4c an id with text behind it is kept', Updated(Region('2 mine', 'keep'#13#10)), Region('2 mine', 'keep'#13#10));
    vText := Region('99', 'keep'#13#10).Replace('DB-RAD', 'DLFR');
    CheckText('B4d DLFR with an unknown number is kept', Updated(vText), vText);
    vText := '{$REGION ''DB-RAD 99''}'#13#10'keep'#13#10'{$ENDREGION}'#13#10;
    CheckText('B4e an unknown id with an unnamed end is kept', Updated(vText), vText);
    vText := 'x; {$REGION ''DB-RAD 99''} y;'#13#10'keep'#13#10'{$ENDREGION ''DB-RAD 99''}'#13#10;
    CheckText('B4f an unknown id whose marker shares its line is kept', Updated(vText), vText);
    vText := '{$REGION ''DB-RAD 99''}'#13#10'hand'#13#10'{$ENDREGION ''DB-RAD 98''}'#13#10;
    CheckText('B4g two unknown ids on one pair: kept', Updated(vText), vText);
    vText := '{$REGION ''DB-RAD 99''}'#13#10'hand'#13#10 + Region('4', '      fID:= ID;'#13#10) + 'hand2'#13#10'{$ENDREGION ''DB-RAD 99''}'#13#10;
    vWant := '{$REGION ''DB-RAD 99''}'#13#10'hand'#13#10 + Updated(Region('4', '')) + 'hand2'#13#10'{$ENDREGION ''DB-RAD 99''}'#13#10;
    CheckText('B4h a known region inside an unknown one: updated, the hand code around it kept', Updated(vText), vWant);
    { an unknown id still refuses where a KNOWN region's bounds or content depend on it }
    Refused('B4i an unknown start closed by a known end', '{$REGION ''DB-RAD 99''}'#13#10'x'#13#10'{$ENDREGION ''DB-RAD 4''}'#13#10,
      'the end marker of "DB-RAD 99" is "DB-RAD 4"');
    Refused('B4j a known start closed by an unknown end', '{$REGION ''DB-RAD 4''}'#13#10'x'#13#10'{$ENDREGION ''DB-RAD 99''}'#13#10,
      'the end marker of "DB-RAD 4" is "DB-RAD 99"');
    Refused('B4k an unknown region inside a known one', '{$REGION ''DB-RAD 4''}'#13#10 + Region('99', 'keep'#13#10) + '{$ENDREGION ''DB-RAD 4''}'#13#10,
      'holds the region');
    Refused('B4l an unknown start without an end', Region('4', '') + '{$REGION ''DB-RAD 99''}'#13#10'tail'#13#10, 'without an end marker: DB-RAD 99');
    Refused('B5 start without end', '{$REGION ''DB-RAD 15''}'#13#10'tail'#13#10, 'without an end marker: DB-RAD 15');
    Refused('B7 an unnamed end', '{$REGION ''DB-RAD 1''}'#13#10'x'#13#10'{$ENDREGION}'#13#10'hand'#13#10 + Region('3', ''), 'the end marker of "DB-RAD 1" is "');
    Refused('B8 the end of another id', '{$REGION ''DB-RAD 1''}'#13#10'x'#13#10'{$ENDREGION ''DB-RAD 2''}'#13#10, 'the end marker of "DB-RAD 1" is "DB-RAD 2"');
    Refused('B9 no end, then another region', '{$REGION ''DB-RAD 1''}'#13#10'x'#13#10'hand'#13#10 + Region('3', ''), 'without an end marker');
    Refused('B10 a region inside a region', '{$REGION ''DB-RAD 1''}'#13#10 + Region('3', 'x'#13#10) + '{$ENDREGION ''DB-RAD 1''}'#13#10, 'holds the region');
    Refused('B10b a DLFR handler region inside a region', '{$REGION ''DB-RAD 1''}'#13#10'{$REGION ''DLFR t.OnX hash=0123456789abcdef''}'#13#10'{$ENDREGION ''DLFR t.OnX''}'#13#10'{$ENDREGION ''DB-RAD 1''}'#13#10, 'holds the region');
    Refused('B11 the end in a comment', '{$REGION ''DB-RAD 1''}'#13#10'x'#13#10'// {$ENDREGION ''DB-RAD 1''}'#13#10'hand'#13#10, 'without an end marker');
    Refused('B12 the end of a hand region names an id', '{$REGION ''mine''}'#13#10'x'#13#10'{$ENDREGION ''DB-RAD 1''}'#13#10, 'the end marker of "mine" is "DB-RAD 1"');
    Refused('B13 code before the end marker', '{$REGION ''DB-RAD 1''}'#13#10'x'#13#10'hand; {$ENDREGION ''DB-RAD 1''}'#13#10, 'alone on its line');
    Refused('B13b code before the start marker', 'hand; {$REGION ''DB-RAD 1''}'#13#10'x'#13#10'{$ENDREGION ''DB-RAD 1''}'#13#10, 'alone on its line');
    Refused('B13c code behind the start marker', '{$REGION ''DB-RAD 1''} hand;'#13#10'x'#13#10'{$ENDREGION ''DB-RAD 1''}'#13#10, 'alone on its line');
    Refused('B14 a conditional ends inside', '{$IFDEF X}'#13#10'{$REGION ''DB-RAD 1''}'#13#10'x'#13#10'{$ENDIF}'#13#10'{$ENDREGION ''DB-RAD 1''}'#13#10, 'conditional');
    Refused('B14b an $ELSE inside', '{$IFDEF X}'#13#10'{$REGION ''DB-RAD 1''}'#13#10'x'#13#10'{$ELSE}'#13#10'{$ENDREGION ''DB-RAD 1''}'#13#10'{$ENDIF}'#13#10, 'conditional');
    Refused('B15 a comment left open', Region('1', '') + '{ x', 'has no end');
    { a stamped region of an older generation is regenerated; 1.66 ORMT2-E: without a hash the conditional is hand code (B14d) }
    vText := '{$IFDEF X}'#13#10 + HRegion('15', '{$IFDEF Y}a{$ELSE}b{$ENDIF}'#13#10) + '{$ENDIF}'#13#10;
    CheckText('B14c a whole conditional inside, and around (control)', Updated(vText), '{$IFDEF X}'#13#10 + HRegion('15', '') + '{$ENDIF}'#13#10);
    vText := '{$IFDEF X}'#13#10 + Region('15', '{$IFDEF Y}a{$ELSE}b{$ENDIF}'#13#10) + '{$ENDIF}'#13#10;
    CheckText('B14d the same region without a hash: not refused, kept byte for byte', Updated(vText), vText);
    Check('B14e and named', string.Join(',', vGen.KeptEdited) = '15', string.Join(',', vGen.KeptEdited));
    { copies that are not regions }
    vText := '(*'#13#10 + Region('1', 'old'#13#10) + '*)'#13#10;
    CheckText('B16 a region in a block comment is text', Updated(vText), vText);
    vText := 's := '''''''#13#10 + Region('1', 'old'#13#10) + '  '''''';'#13#10;
    CheckText('B17 a region in a multi-line string is text', Updated(vText), vText);
    { stamped with the hash of its body (1.66 ORMT2-E: without one, 'x' is hand text and the region is kept) }
    vText := '(*'#13#10'{$ENDREGION ''DB-RAD 15''}'#13#10'*)'#13#10'x'#13#10;
    vText := '{$REGION ''DB-RAD 15 hash=' + HashOf(vText) + '''}'#13#10 + vText + '{$ENDREGION ''DB-RAD 15''}'#13#10'hand'#13#10;
    CheckText('B18 the end in a comment is not the end', Updated(vText), '{$REGION ''DB-RAD 15 hash=' + HashOf('') + '''}'#13#10'{$ENDREGION ''DB-RAD 15''}'#13#10'hand'#13#10);
    vText := '{$REGION ''DB-RAD''}'#13#10'hand'#13#10'{$ENDREGION}'#13#10'{$REGION ''DB-RADIUS''}'#13#10'hand'#13#10'{$ENDREGION ''DB-RADIUS''}'#13#10;
    CheckText('B19 DB-RAD without an id, another word: hand regions', Updated(vText), vText);
    { DLFR n is DB-RAD n, never by prefix }
    CheckText('B20 DLFR n', Updated(Region('4', '      fID:= ID;'#13#10).Replace('DB-RAD', 'DLFR')), Updated(Region('4', '')).Replace('DB-RAD', 'DLFR'));
    Check('B20b counted', vCount = 1, IntToStr(vCount));
    Check('B20c control: region 4 is not empty', Updated(Region('4', '')) <> Region('4', ''));
    vText := '{$REGION ''DLFR 2a hash=0123456789abcdef''}'#13#10'keep'#13#10'{$ENDREGION ''DLFR 2a''}'#13#10'{$REGION ''DLFR 2a''}'#13#10'keep'#13#10'{$ENDREGION ''DLFR 2a''}'#13#10 +
      '{$REGION ''DLFR tblA.OnCalcFields hash=0123456789abcdef''}'#13#10'keep'#13#10'{$ENDREGION ''DLFR tblA.OnCalcFields''}'#13#10'{$REGION ''DLFR notes''}'#13#10'keep'#13#10'{$ENDREGION}'#13#10;
    CheckText('B21 the other DLFR regions are untouched', Updated(vText), vText);
    Check('B21b line by line too', not IsOrmRegionStart('{$REGION ''DLFR 2a hash=0123456789abcdef''}', vOut) and not IsOrmRegionStart('{$REGION ''DLFR 2a''}', vOut) and
      IsOrmRegionStart('{$REGION ''DLFR 2''}', vOut) and (vOut = '2') and IsOrmRegionEnd('{$ENDREGION ''DLFR CL-KEY''}') and not IsOrmRegionEnd('{$ENDREGION ''DLFR 2a''}'));
    CheckText('B22 mixed spellings of the ends are fine', Updated('{$REGION ''DB-RADa 15 hash=' + HashOf('x'#13#10) + '''}'#13#10'x'#13#10'{$ENDREGION ''DB-RAD 15''}'#13#10),
      '{$REGION ''DB-RADa 15 hash=' + HashOf('') + '''}'#13#10'{$ENDREGION ''DB-RAD 15''}'#13#10);
    { 1.55 UPDORM Q2: the hash of each numbered region; 1.66 ORMT2-E: a legacy body is regenerated only when it is
      generator output (here the TableTools with-form lines), hand text in it is kept and named }
    CheckText('H1 a legacy marker without a hash over generator output: overwritten and stamped',
      Updated(Region('4', '      fID:= ID;'#13#10'      fNAME:= NAME;'#13#10)), HRegion('4', vBody4));
    CheckText('H1b a legacy marker without a hash over a hand line: kept byte for byte', Updated(Region('4', '      fID:= ID;'#13#10'stale'#13#10)),
      Region('4', '      fID:= ID;'#13#10'stale'#13#10));
    Check('H1c and named with the hand line only', (Length(vGen.KeptForeign) = 1) and (vGen.KeptForeign[0].Id = '4') and
      (string.Join(',', vGen.KeptForeign[0].Lines) = 'stale') and (string.Join(',', vGen.KeptEdited) = '4'), string.Join(',', vGen.KeptEdited));
    vGen.OverwriteEdited := ['4'];
    CheckText('H1d OverwriteEdited 4: the hand line is overwritten and stamped', Updated(Region('4', '      fID:= ID;'#13#10'stale'#13#10)), HRegion('4', vBody4));
    vGen.OverwriteEdited := nil;
    CheckText('H2 a stamped, intact region: a second run changes nothing', Updated(HRegion('4', vBody4)), HRegion('4', vBody4));
    Check('H2b nothing kept', Length(vGen.KeptEdited) = 0);
    CheckText('H3 an intact region of an older generation: overwritten', Updated(HRegion('4', 'stale'#13#10)), HRegion('4', vBody4));
    vText := HRegion('4', vBody4).Replace('Self.fNAME', 'Self.fNAME2');
    { 1.55 R-155-ORMWS: whitespace is not an edit }
    vText := '  {$REGION ''DB-RAD 4 hash=' + HashOf(vBody4) + '''}'#13#10 + vBody4.Replace('      ', #9).Replace(#13#10, #13#10#13#10) +
      '  {$ENDREGION ''DB-RAD 4''}'#13#10;
    CheckText('H9 a region reformatted (tabs, blank lines) keeps its hash: kept byte for byte', Updated(vText), vText);
    Check('H9b not edited, not listed as changed', (Length(vGen.KeptEdited) = 0) and (Length(vGen.ChangedRegions) = 0), IntToStr(Length(vGen.ChangedRegions)));
    Check('H9c control: the reformatted body really differs from the generated one', vText <> HRegion('4', vBody4));
    vText := HRegion('4', vBody4).Replace('Self.fNAME', 'Self.fNAME2');
    CheckText('H4 a hand-edited region is kept byte for byte', Updated(vText), vText);
    Check('H4b and named', (Length(vGen.KeptEdited) = 1) and (vGen.KeptEdited[0] = '4'), string.Join(',', vGen.KeptEdited));
    Check('H4c control: the edit is real', vText <> HRegion('4', vBody4));
    { 1.66 ORMT2-E: the legacy one holds generator output (the TableTools with-form line of region 6) }
    vWant := vText + Updated(Region('6', ''));
    CheckText('H5 a hand-edited region beside a legacy one: that one updated', Updated(vText + Region('6', '      ID:= fID;'#13#10)), vWant);
    Check('H5b control: region 6 was regenerated', not vWant.Contains('ID:= fID;'), vWant);
    vGen.OverwriteEdited := ['5'];
    CheckText('H6 OverwriteEdited of another id: still kept', Updated(vText), vText);
    vGen.OverwriteEdited := ['4'];
    CheckText('H6b OverwriteEdited 4: overwritten', Updated(vText), HRegion('4', vBody4));
    Check('H6c nothing kept', Length(vGen.KeptEdited) = 0);
    vGen.OverwriteEdited := [OVERWRITE_ALL];
    CheckText('H6d OverwriteEdited ALL: overwritten', Updated(vText), HRegion('4', vBody4));
    vGen.OverwriteEdited := nil;
    CheckText('H7 DLFR n with a hash is DB-RAD n', Updated(HRegion('4', 'stale'#13#10).Replace('DB-RAD', 'DLFR')), HRegion('4', vBody4).Replace('DB-RAD', 'DLFR'));
    Check('H8 a hashed marker is an ORM start, a hashed DLFR 2a is not', IsOrmRegionStart('  {$REGION ''DB-RAD 4 hash=0123456789abcdef''}', vOut) and (vOut = '4') and
      not IsOrmRegionStart('{$REGION ''DLFR 2a hash=0123456789abcdef''}', vOut));
    vText := Region('99 hash=0123456789abcdef', 'keep'#13#10);
    CheckText('H9 an unknown id with a hash is hand code', Updated(vText), vText);
    vText := '{$REGION ''MicStream prototype -- hand-written, not DB-RAD''}'#13#10'hand code'#13#10 +
      '{$ENDREGION ''MicStream prototype -- hand-written, not DB-RAD''}'#13#10;
    Check('B6 hand-written region mentioning DB-RAD is kept', vGen.UpdateRegions(vText, 'ORDERS', False, vCount) = vText);
  finally
    vGen.Free;
  end;
end;

function KindsOf(const pPlan: TArray<TOrmFileChange>): string;
var
  C: TOrmFileChange;
begin
  Result := '';
  for C in pPlan do
    Result := Result + ExtractFileName(C.FileName) + '=' + IntToStr(Ord(C.Kind)) + ' ';
end;

function AllUnchanged(const pPlan: TArray<TOrmFileChange>): Boolean;
var
  C: TOrmFileChange;
begin
  Result := Length(pPlan) > 0;
  for C in pPlan do
    if C.Kind <> ockUnchanged then
      Result := False;
end;

{ v160 ORMGEN3 item 7 (REV-159 S7, owner Q160-8 A): gen-dataservice plans uMicServerDataService /
  uMicClientDataService only when the unit is absent from its target folder AND from the search path (the
  extra folders, e.g. ORM3 COMMON, and the index). Contract: the DocInsight comment of PlanGenDataService. }
function PlansFile(const pPlan: TArray<TOrmFileChange>; const pName: string): Boolean;
begin
  Result := False;
  for var C: TOrmFileChange in pPlan do
    if SameText(ExtractFileName(C.FileName), pName) then
      Exit(True);
end;

{ All generated text of a plan, concatenated (one TStringBuilder, not S := S + X in a loop). }
function PlansText(const pPlan: TArray<TOrmFileChange>): string;
var
  LB: TStringBuilder;
begin
  LB := TStringBuilder.Create;
  try
    for var C: TOrmFileChange in pPlan do
      LB.Append(C.NewText);
    Result := LB.ToString;
  finally
    LB.Free;
  end;
end;

const
  { six units of two tables, the two base units, the helper unit the server base unit names (2.11) and the one that draws the numbers (2.12) }
  PLAN_BOTH_BASES = 10;

procedure TestBaseUnitsOnce(pRepo: TFDConnection; const pSrv, pCli: string);
const
  SRV_BASE = 'uMicServerDataService.PAS';
  CLI_BASE = 'uMicClientDataService.PAS';
  PLAN_BASES_KEPT = 6;
  PLAN_CLIENT_BASE = 8;
  PLAN_SERVER_BASE = 9;
var
  LPlan: TArray<TOrmFileChange>;
  LSrv2, LCli2, LCommon: string;
  LSkipped: TStringList;
begin
  LSkipped := TStringList.Create;
  try
    { the base units the first run wrote are in the target folders now }
    LPlan := PlanGenDataService(pRepo, pSrv, pCli, [], osfLegacy, nil, nil, LSkipped);
    Check('P9b a second gen-dataservice run does not re-plan the base units already in the target',
      (Length(LPlan) = PLAN_BASES_KEPT) and not PlansFile(LPlan, SRV_BASE) and not PlansFile(LPlan, CLI_BASE), KindsOf(LPlan));
    Check('P9c ... and says so (one skipped line per base unit kept)', (LSkipped.Count = 2) and
      LSkipped[0].Contains(SRV_BASE) and LSkipped[1].Contains(CLI_BASE) and LSkipped[0].Contains('already present'), LSkipped.Text);
    { a search-path folder (ORM3 COMMON) holds the client base unit: only the server one is planned }
    LSrv2 := TPath.Combine(GDir, 'SERVER2');
    LCli2 := TPath.Combine(GDir, 'CLIENT2');
    LCommon := TPath.Combine(GDir, 'COMMON2');
    for var D: string in [LSrv2, LCli2, LCommon] do
    begin
      if TDirectory.Exists(D) then
        TDirectory.Delete(D, True);
      TDirectory.CreateDirectory(D);
    end;
    TFile.WriteAllText(TPath.Combine(LCommon, CLI_BASE), 'unit uMicClientDataService;', TEncoding.ASCII);
    LSkipped.Clear;
    LPlan := PlanGenDataService(pRepo, LSrv2, LCli2, [], osfLegacy, nil, [LCommon], LSkipped);
    Check('P9d a base unit on the search path is not planned, the other one is',
      (Length(LPlan) = PLAN_SERVER_BASE) and PlansFile(LPlan, SRV_BASE) and not PlansFile(LPlan, CLI_BASE), KindsOf(LPlan));
    { the index knows TMicServerDataService (the project already compiles it from somewhere): not planned }
    LSkipped.Clear;
    LPlan := PlanGenDataService(pRepo, LSrv2, LCli2, [], osfLegacy,
      function(const pSymbol: string): string
      begin
        Result := if SameText(pSymbol, 'TMicServerDataService') then 'uMicServerDataService' else '';
      end, nil, LSkipped);
    Check('P9e a base class the index places in a unit is not planned',
      (Length(LPlan) = PLAN_CLIENT_BASE) and not PlansFile(LPlan, SRV_BASE) and PlansFile(LPlan, CLI_BASE), KindsOf(LPlan));
    { control: empty folders, no search path, no index -> both planned (P7) }
    LPlan := PlanGenDataService(pRepo, LSrv2, LCli2, []);
    Check('P9f control: absent everywhere -> both base units planned', (Length(LPlan) = PLAN_BOTH_BASES) and
      PlansFile(LPlan, SRV_BASE) and PlansFile(LPlan, CLI_BASE), KindsOf(LPlan));
  finally
    LSkipped.Free;
  end;
end;

{ v160 ORMGEN3 S8 (acceptance on MICRONITEV6A, 140 tables): a column whose Firebird default is a context
  variable ('NOW') was written as StrToSQLTimeStamp(''NOW'') -- the literal quoted twice, a unit that does not
  compile (uCOMPHIST). A server-side default has no client-side value: the field starts like a column without a
  default (NullSQLTimeStamp, ORM3 uCOMPHIST). A quoted ISO timestamp literal is a constant (2.5). }
procedure TestServerDefaults;
var
  LConn: TFDConnection;
  LFile, LText: string;
  LPlan: TArray<TOrmFileChange>;
begin
  LFile := TPath.Combine(GDir, 'defaults.dlrepo');
  if not DeleteFile(LFile) and TFile.Exists(LFile) then
    raise EInOutError.Create('cannot remove ' + LFile);
  CreateRepository(LFile);
  LConn := OpenRepository(LFile, False);
  try
    AddRow(LConn, 'NOWDEF', 'ID', 'Int64', 'AsLargeInt', True, '');
    AddRow(LConn, 'NOWDEF', 'CTIME', 'TSQLTimeStamp', 'AsSQLTimeStamp', False, '', False, '', False, 1, '', '''NOW''');
    AddRow(LConn, 'NOWDEF', 'STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp', False, '', False, '', False, 1, '', '''2026-01-02 03:04:05''');
    AddRow(LConn, 'NOWDEF', 'CDATE', 'TDateTime', 'AsDateTime', False, '', False, '', False, 1, '', 'CURRENT_TIMESTAMP');
    LPlan := PlanGenOrm(LConn, TPath.Combine(GDir, 'NOWDEF'), ['NOWDEF'], FixedGuid);
    LText := PlansText(LPlan);
    Check('SD1 a context-variable default (''NOW'') is NullSQLTimeStamp, never StrToSQLTimeStamp(''''NOW'''')',
      TRegEx.IsMatch(LText, 'fCTIME\s*:= NullSQLTimeStamp;') and not LText.Contains('''NOW'''), LText);
    Check('SD2 a quoted timestamp literal is a constant, no StrToSQLTimeStamp (2.5 ORMDEFTS25)',
      LText.Contains('DateTimeToSQLTimeStamp(EncodeDate(2026, 1, 2) + EncodeTime(3, 4, 5, 0))'));
    Check('SD3 CURRENT_TIMESTAMP on a TDateTime column writes no StrToDateTime', not LText.Contains('CURRENT_TIMESTAMP'));
    { S8 MICRONITEV6A: the imported default carries the domain comment ('0 /* D_INTEGER = INTEGER */', cut off
      unterminated), a quoted number on a Byte column ('1'), a char on a BINARY(1) Byte column ('A'), a text on a
      TStringList column }
    AddRow(LConn, 'NOWDEF', 'WIDTH', 'Integer', 'AsInteger', False, '', False, '', False, 1, '', '0 /* D_INTEGER = INTEGER */');
    AddRow(LConn, 'NOWDEF', 'FLAG', 'Boolean', 'AsBoolean', False, '', False, '', False, 1, '', 'FALSE /* D_BOOLEAN = BOOLEAN DEFAULT FALSE NOT NUL');
    AddRow(LConn, 'NOWDEF', 'CTYPE', 'Byte', 'AsByte', False, '', False, '', False, 1, '', '''1''');
    AddRow(LConn, 'NOWDEF', 'HEXB', 'Byte', 'AsByte', False, '', False, '', False, 1, '', 'x''00''');
    AddRow(LConn, 'NOWDEF', 'LETTER', 'Byte', 'AsByte', False, '', False, '', False, 1, '', '''A''');
    AddRow(LConn, 'NOWDEF', 'REMARKS', 'TStringList', 'AsString', False, '', False, '', False, 1, '', '''Remarks here'' /* D_TEXTBLOB');
    AddRow(LConn, 'NOWDEF', 'OPNAME', 'string', 'AsString', False, '', False, '', False, 1, '', '''N/A'' /* D_OPERATOR = VARCHAR(16) DEFAULT ''N/A'' NO');
    LPlan := PlanGenOrm(LConn, TPath.Combine(GDir, 'NOWDEF'), ['NOWDEF'], FixedGuid);
    LText := PlansText(LPlan);
    Check('SD4 the domain comment after a default is dropped (closed or cut off)', not LText.Contains('/* D_'), LText);
    Check('SD5 numeric / Boolean defaults keep their value', TRegEx.IsMatch(LText, 'fWIDTH\s*:= 0;') and TRegEx.IsMatch(LText, 'fFLAG\s*:= FALSE;'));
    Check('SD6 a quoted number on a Byte column is the number, a quoted char its ordinal',
      TRegEx.IsMatch(LText, 'fCTYPE\s*:= 1;') and TRegEx.IsMatch(LText, 'fLETTER\s*:= Ord\(''A''\);'));
    Check('SD8 a Firebird hex literal (x''00'' on a BINARY(1) Byte column) is the Pascal hex number',
      TRegEx.IsMatch(LText, 'fHEXB\s*:= \$00;'), TRegEx.Match(LText, '(?m)^.*fHEXB\s*:=.*$').Value);
    Check('SD7 a text default on a TStringList column writes nothing; a string keeps its literal',
      not TRegEx.IsMatch(LText, 'fREMARKS\s*:= ''') and TRegEx.IsMatch(LText, 'fOPNAME\s*:= ''N/A'';'));
  finally
    LConn.Free;
  end;
end;

{ v160 ORMGEN3 item 8 (ORMGEN2 finding "review-marker hash on an attribute line"): the high-response marker sits on
  the [ComponentPlatformsAttribute] line, where the finding starts; the lint hashes that ONE line, the same text in
  every unit (29 of 29 MICRONITEV6A markers carry @3c46), so the marker never goes stale when the class is edited.
  Its reason must say so instead of claiming the opposite. }
{ 1.71: the two extra methods of the field-metadata table are documented in both units }
procedure TestMetadataTableDocs;
var
  Repo: TFDConnection;
  Gen: TOrmGenerator;
  IntfLines, PasLines: TStringList;
begin
  Repo := NewFixtureRepo;
  IntfLines := TStringList.Create;
  PasLines := TStringList.Create;
  try
    AddRow(Repo, 'FIB_FIELDS_INFO', 'TABLE_NAME', 'string', 'AsString', True, '');
    AddRow(Repo, 'FIB_FIELDS_INFO', 'FIELD_NAME', 'string', 'AsString', True, '');
    Gen := TOrmGenerator.Create(Repo);
    try
      Gen.GenerateNewTableObject('FIB_FIELDS_INFO', IntfLines, PasLines);
    finally
      Gen.Free;
    end;
    for var UnitText: string in [IntfLines.Text, PasLines.Text] do
    begin
      Check('GD1 GetCurrentFieldName is documented', TRegEx.IsMatch(UnitText, '/// <returns>The name\.</returns>\s+function GetCurrentFieldName'), UnitText);
      Check('GD2 Setup is documented', TRegEx.IsMatch(UnitText, '/// <returns>This row\.</returns>\s+function Setup\('), UnitText);
    end;
  finally
    PasLines.Free;
    IntfLines.Free;
    Repo.Free;
  end;
end;

{ 2.8: the marker stands only where the rule at its default limit would report, else it suppresses nothing. }
procedure TestWideMarker;

  function PlannedText(const pName: string; pColumns: Integer): string;
  begin
    var LFile: string := TPath.Combine(GDir, pName + '.dlrepo');
    if not DeleteFile(LFile) and TFile.Exists(LFile) then
      raise EInOutError.Create('cannot remove ' + LFile);
    CreateRepository(LFile);
    var LConn: TFDConnection := OpenRepository(LFile, False);
    try
      AddRow(LConn, 'WIDE', 'ID', 'Int64', 'AsLargeInt', True, '');
      for var I: Integer := 1 to pColumns do
        AddRow(LConn, 'WIDE', Format('C%d', [I]), 'string', 'AsString', False, '');
      Result := PlansText(PlanGenOrm(LConn, TPath.Combine(GDir, pName), ['WIDE'], FixedGuid));
    finally
      LConn.Free;
    end;
  end;

const
  BELOW_THE_LIMIT = 30;  { about 80 methods and callees: reported until 2.7, when the limit was 50 }
  WIDE_COLUMNS = 60;
  MARKER = 'dl:ok high-response@';
begin
  var LLine: string := TRegEx.Match(PlannedText('wide', WIDE_COLUMNS), '(?m)^.*' + MARKER + '.*$').Value;
  Check('HR1 a wide data class carries the high-response marker on its attribute line',
    LLine.TrimLeft.StartsWith('[ComponentPlatformsAttribute'), LLine);
  Check('HR2 the marker says its hash covers that line only (no stale-on-edit claim)',
    LLine.Contains('the hash covers the attribute line only') and not LLine.Contains('goes stale when the class shape is edited'), LLine);
  var LSmall: string := PlannedText('narrow', BELOW_THE_LIMIT);
  Check('HR3 a data class below the limit of the rule carries no high-response marker',
    LSmall.Contains('[ComponentPlatformsAttribute') and not LSmall.Contains(MARKER), TRegEx.Match(LSmall, '(?m)^.*' + MARKER + '.*$').Value);
end;

{ v166 ORMGEN6 (owner Q2, approved 2026-12-03): Writer / Reader of a Tmc<T> data class were one
  `Result:= Result and AStream.X(f)` per column, so cyclomatic / cognitive complexity grew with the table (each `and`
  counts). The `and` moved into StreamOut / StreamIn (unit uMicStreamFields, planned once): the routines are flat,
  and each helper is the old line exactly -- no stream call once pOk is False, else pOk:= the call's result. }
procedure TestFlatStreamRoutines;
const
  WIDE_COLUMNS = 70;
var
  LConn: TFDConnection;
  LFile, LText, LBody: string;
  LPlan: TArray<TOrmFileChange>;
begin
  LFile := TPath.Combine(GDir, 'flatstream.dlrepo');
  if not DeleteFile(LFile) and TFile.Exists(LFile) then
    raise EInOutError.Create('cannot remove ' + LFile);
  CreateRepository(LFile);
  LConn := OpenRepository(LFile, False);
  try
    AddRow(LConn, 'FLAT', 'ID', 'Int64', 'AsLargeInt', True, '');
    for var I: Integer := 1 to WIDE_COLUMNS do
      AddRow(LConn, 'FLAT', Format('C%d', [I]), 'string', 'AsString', False, '');
    LPlan := PlanGenOrm(LConn, TPath.Combine(GDir, 'FLAT'), ['FLAT'], FixedGuid);
    LText := PlansText(LPlan);
    LBody := TRegEx.Match(LText, '(?s)function TmcFLAT\.Writer\(.*?\nend;').Value;
    Check('FS1 Writer holds no `and`: one StreamOut per column', (LBody <> '') and not TRegEx.IsMatch(LBody, '\band\b') and
      LBody.Contains('  StreamOut(Result, AStream, fC70);') and LBody.Contains('  StreamOut(Result, AStream, fID);'), LBody);
    LBody := TRegEx.Match(LText, '(?s)function TmcFLAT\.Reader\(.*?\nend;').Value;
    Check('FS2 Reader holds no `and`: one StreamIn per column', (LBody <> '') and not TRegEx.IsMatch(LBody, '\band\b') and
      LBody.Contains('  StreamIn(Result, AStream, fC1);'), LBody);
    Check('FS3 gen-orm plans the helper unit once, after the table units (v170 REGSPLIT: the design-time pair follows)', (Length(LPlan) = 5) and
      LPlan[2].FileName.EndsWith('uMicStreamFields.PAS', True), KindsOf(LPlan));
    LBody := if Length(LPlan) = 5 then LPlan[2].NewText else '';
    Check('FS4 each helper is the old line: no call once pOk is False, else pOk:= the call',
      LBody.Contains('procedure StreamOut(var pOk: Boolean; pStream: TABZMemoryStream; const pValue: string);'#13#10 +
        'begin'#13#10'  if pOk then'#13#10'    pOk:= pStream.WriteB(pValue);'#13#10'end;') and
      LBody.Contains('procedure StreamIn(var pOk: Boolean; pStream: TABZMemoryStream; var pValue: Int64);'#13#10 +
        'begin'#13#10'  if pOk then'#13#10'    pOk:= pStream.Read(pValue);'#13#10'end;'), LBody);
    Check('FS5 the data unit names uMicStreamFields in its uses', TRegEx.IsMatch(LText, '(?s)unit uFLAT;.*?uMicStreamFields.*?implementation'));
    ApplyOrmChanges(LPlan, True);
    LPlan := PlanGenOrm(LConn, TPath.Combine(GDir, 'FLAT'), ['FLAT'], FixedGuid);
    Check('FS6 an existing helper unit is kept, not planned again (the two units + the design-time pair)', Length(LPlan) = 4, KindsOf(LPlan));
  finally
    LConn.Free;
  end;
end;
procedure TestPlans(pRepo: TFDConnection);
var
  vCode, vSrv, vCli: string;
  vPlan: TArray<TOrmFileChange>;
  vSkipped: TStringList;
  vWritten: Integer;
  vDiff, vText, vAsked: string;
begin
  vCode := TPath.Combine(GDir, 'OBJECTS');
  vSrv := TPath.Combine(GDir, 'SERVER');
  vCli := TPath.Combine(GDir, 'CLIENT');
  for vText in [vCode, vSrv, vCli] do
    if TDirectory.Exists(vText) then
      TDirectory.Delete(vText, True);
  { gen-orm into an empty folder: 4 new files }
  vPlan := PlanGenOrm(pRepo, vCode, [], FixedGuid);
  Check('P1 gen-orm plans 4 new files + v166 uMicStreamFields + v170 REGSPLIT uMicOrmRegister / dclMicOrm.dpk', (Length(vPlan) = 7) and (vPlan[0].Kind = ockNew), KindsOf(vPlan));
  Check('P2 interface unit header', (Length(vPlan) = 7) and vPlan[2].NewText.StartsWith('unit iORDERS;'), Copy(vPlan[2].NewText, 1, 40));
  Check('P3 pinned GUID in interface', (Length(vPlan) = 7) and (Pos('[''{11111111-2222-3333-4444-555555555555}'']', vPlan[2].NewText) > 0));
  Check('P4 dry-run diff of a new file is all +', OrmChangeDiff(vPlan[0]).Contains('@@ new file,'));
  vWritten := ApplyOrmChanges(vPlan, True);
  Check('P5 apply writes 7', vWritten = 7, IntToStr(vWritten));
  Check('P6 written text is the planned text', TFile.ReadAllText(vPlan[0].FileName) = vPlan[0].NewText);
  { gen-dataservice: 2 tables x (server, client) + 2 DI units }
  vPlan := PlanGenDataService(pRepo, vSrv, vCli, []);
  Check('P7 gen-dataservice plans 10 files (6 + the two base units + uMicColumnValues of 2.11 + uMicNextNumber of 2.12)', Length(vPlan) = PLAN_BOTH_BASES, KindsOf(vPlan));
  Check('P8 server DI lists uORDERS_SERVER', (Length(vPlan) = PLAN_BOTH_BASES) and vPlan[4].NewText.Contains('  uORDERS_SERVER,'));
  { v166 ORMGEN6: the server DI unit swallowed every registration error (SafeRegister: try .. except on E: Exception
    do ;) although each registration is already guarded by HasService; one flat RegisterOnce call per service now,
    so a wrong registration raises at start-up and RegisterDependenciesServer stays at cyclomatic 1 }
  Check('P8a server DI has no SafeRegister and no except handler',
    (Length(vPlan) = PLAN_BOTH_BASES) and not vPlan[4].NewText.Contains('SafeRegister') and not vPlan[4].NewText.Contains('except'),
    vPlan[4].NewText);
  { v169 ORM-TAIL (owner 2026-12-15, Q1b): GENERIC registrations the DI lint rules can read (di-resolve-unregistered,
    di-duplicate-registration, di-impl-not-implementing then cover the data services); supersedes the PTypeInfo
    RegisterOnce helper of ORMGEN6. Still one flat line per service (no HasService branch per table). }
  Check('P8b server DI registers ORDERS generically (service, per-thread) and (object, transient)',
    (Length(vPlan) = PLAN_BOTH_BASES) and
    vPlan[4].NewText.Contains('  GlobalContainer.RegisterType<TDataService_ORDERS_SERVER>.Implements<IDataService<ImcORDERS>>.AsSingletonPerThread;') and
    vPlan[4].NewText.Contains('  GlobalContainer.RegisterType<TmcORDERS>.Implements<ImcORDERS>;'));
  Check('P8c server DI has no RegisterOnce helper and no System.TypInfo',
    (Length(vPlan) = PLAN_BOTH_BASES) and not vPlan[4].NewText.Contains('RegisterOnce') and not vPlan[4].NewText.Contains('System.TypInfo'));
  { v162 ORMGEN5.2 D2: the CLIENT DI unit lists only referenced units; every _CLIENT call sits in the comment block.
    v169 ORM-TAIL (ORM3S-6 ruling 4): its body references no unit at all, so it has no uses clause (the old list --
    Spring, Spring.Container, iLoggingServiceP, IuMicObject, ... -- was all unused-unit-in-uses) }
  Check('P9 client DI: no uses clause, LINE_ITEM only in the comment block',
    (Length(vPlan) = PLAN_BOTH_BASES) and not vPlan[5].NewText.Contains('uses') and not vPlan[5].NewText.Contains('IuMicObject') and
    not vPlan[5].NewText.Contains('Spring') and vPlan[5].NewText.Contains('TDataService_LINE_ITEM_CLIENT.Create'));
  ApplyOrmChanges(vPlan, True);
  TestBaseUnitsOnce(pRepo, vSrv, vCli);
  { update-orm right after generation must change nothing (regions of new units = region generators) }
  vSkipped := TStringList.Create;
  try
    vPlan := PlanUpdateOrm(pRepo, vCode, vSrv, vCli, [], vSkipped);
    Check('P10 update-orm finds 8 units, skips none', (Length(vPlan) = 8) and (vSkipped.Count = 0), KindsOf(vPlan) + vSkipped.Text);
    Check('P11 update-orm after gen-orm/gen-dataservice changes nothing', AllUnchanged(vPlan), KindsOf(vPlan));
    { a table whose rows all have FIELD_KIND <> 1: skipped, never emptied }
    AddRow(pRepo, 'NOKIND', 'X', 'string', 'AsString', False, '', False, '', False, 2);
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['NOKIND'], vSkipped);
    Check('P11b table without FIELD_KIND 1 rows is skipped', (Length(vPlan) = 0) and (vSkipped.Count = 1) and
      vSkipped[0].Contains('FIELD_KIND = 1'), vSkipped.Text);
    vSkipped.Clear;
    { change the repository: a new column shows up as a changed region, nothing else }
    AddRow(pRepo, 'ORDERS', 'AMOUNT', 'Double', 'AsFloat', False, '');
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped);
    Check('P12 new column -> both ORDERS units changed', (Length(vPlan) = 2) and (vPlan[0].Kind = ockChanged) and (vPlan[1].Kind = ockChanged), KindsOf(vPlan));
    vDiff := if Length(vPlan) = 2 then OrmChangeDiff(vPlan[1]) else '';
    Check('P13 diff shows the new field line', vDiff.Contains('+    fAMOUNT') and vDiff.StartsWith('--- '), vDiff);
    Check('P14 diff has no - line for an unchanged field', not vDiff.Contains('-    fNAME'), vDiff);
    vWritten := ApplyOrmChanges(vPlan, True);
    Check('P15 backup .BCK1 written', (vWritten = 2) and TFile.Exists(vPlan[1].FileName + '.BCK1'));
    TFile.Delete(TPath.Combine(vCli, 'uORDERS_CLIENT.PAS'));
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, vSrv, vCli, ['ORDERS'], vSkipped);
    Check('P16 missing client file is skipped and named', (vSkipped.Count = 1) and vSkipped[0].Contains('uORDERS_CLIENT.PAS'), vSkipped.Text);
    { a unit with a start marker and no end: refused, named, not planned; the other units of the table are }
    vText := TFile.ReadAllText(TPath.Combine(vCode, 'uORDERS.PAS'));
    TFile.WriteAllText(TPath.Combine(vCode, 'uORDERS.PAS'), vText.Replace('end.', '{$REGION ''DB-RAD 4''}'#13#10'hand'#13#10 + 'end.'));
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped);
    Check('P18 a refused unit is named and not planned, the other one is', (Length(vPlan) = 1) and vPlan[0].FileName.EndsWith('iORDERS.PAS') and (vSkipped.Count = 1) and
      vSkipped[0].Contains('uORDERS.PAS: REFUSED') and vSkipped[0].Contains('without an end marker: DB-RAD 4'), KindsOf(vPlan) + vSkipped.Text);
    { 1.55 UPDORM: a hand region DB-RAD notes is kept, the unit is planned }
    TFile.WriteAllText(TPath.Combine(vCode, 'uORDERS.PAS'), vText.Replace('end.', Region('notes', 'hand'#13#10) + 'end.'));
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped);
    Check('P18b a unit with a region of an unknown id is planned, the region kept', (Length(vPlan) = 2) and (vSkipped.Count = 0) and
      vPlan[1].NewText.Contains(Region('notes', 'hand'#13#10)), KindsOf(vPlan) + vSkipped.Text);
    TFile.WriteAllText(TPath.Combine(vCode, 'uORDERS.PAS'), vText.Replace('DB-RAD', 'DLFR'));
    AddRow(pRepo, 'ORDERS', 'ZADDED', 'Double', 'AsFloat', False, '');
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped);
    Check('P19 a renumbered unit is regenerated', (Length(vPlan) = 2) and (vSkipped.Text.Trim = 'column ORDERS.ZADDED: new, Double') and (vPlan[1].Kind = ockChanged) and vPlan[1].NewText.Contains('fZADDED'), KindsOf(vPlan) + vSkipped.Text);
    vDiff := if Length(vPlan) = 2 then OrmChangeDiff(vPlan[1]) else '';
    { 1.55 UPDORM Q2: a changed body changes the hash of its start marker; the end markers stay out of the diff }
    Check('P20 its diff ends at the DLFR end markers', vDiff.Contains('+    fZADDED') and not vDiff.Contains('ENDREGION ''DLFR') and
      vDiff.Contains('+{$REGION ''DLFR 1 hash='), vDiff);
    pRepo.ExecSQL('DELETE FROM DL_FIELDS_INFO WHERE FIELD_NAME = ''ZADDED''');
    TFile.WriteAllText(TPath.Combine(vCode, 'uORDERS.PAS'), vText);
    { REVFIX-165: a unit holding a character above 127 is refused (it would be written back as '?'), the other unit is planned }
    TFile.WriteAllText(TPath.Combine(vCode, 'uORDERS.PAS'), vText.Replace('end.', '// caf' + #$E9 + #13#10 + 'end.'), TEncoding.ANSI);
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped);
    Check('P20a a unit with a byte above 127 is REFUSED and not planned (no silent ? rewrite)', (Length(vPlan) = 1) and (vSkipped.Count = 1) and
      vSkipped[0].Contains('uORDERS.PAS: REFUSED') and vSkipped[0].Contains('above 127'), KindsOf(vPlan) + vSkipped.Text);
    TFile.WriteAllText(TPath.Combine(vCode, 'uORDERS.PAS'), vText);    { 1.55 UPDORM Q2: a hand-edited region (its body no longer matches its hash) is kept and named; asked or listed, it is overwritten }
    Check('P21 control: the gen-orm unit carries hashed markers', vText.Contains('{$REGION ''DB-RAD 4 hash=') and vText.Contains('var LSource: TmcORDERS:= TmcORDERS(pSource);'), Copy(vText, 1, 400));  // dl:ok magic-literal@ce97 -- REVIEWED 2026-11-29 NITS: test data (the first 400 chars of a generated text shown as failure detail)
    TFile.WriteAllText(TPath.Combine(vCode, 'uORDERS.PAS'), vText.Replace('var LSource: TmcORDERS:= TmcORDERS(pSource);', 'var LSource: TmcORDERS:= TmcORDERS(pSource); // mine'));
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped);
    Check('P21a a hand-edited region is kept, named REFUSED region 4, the unit still planned', (Length(vPlan) = 2) and (vSkipped.Count = 1) and
      vSkipped[0].Contains('uORDERS.PAS: REFUSED region 4, hand-edited') and vPlan[1].NewText.Contains('// mine'), KindsOf(vPlan) + vSkipped.Text);
    vAsked := '';
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped, osfLegacy, nil,
      function(const pFile, pRegionId: string): Boolean
      begin
        vAsked := vAsked + ExtractFileName(pFile) + ':' + pRegionId + ' ';
        Result := True;
      end);
    Check('P21b asked once, YES: overwritten, nothing refused', (vAsked = 'uORDERS.PAS:4 ') and (vSkipped.Count = 0) and (Length(vPlan) = 2) and
      not vPlan[1].NewText.Contains('// mine') and (vPlan[1].NewText = vText), vAsked + vSkipped.Text);
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped, osfLegacy, nil,
      function(const pFile, pRegionId: string): Boolean
      begin
        Result := False;
      end);
    Check('P21c asked, NO: kept and refused', (vSkipped.Count = 1) and (Length(vPlan) = 2) and vPlan[1].NewText.Contains('// mine'), vSkipped.Text);
    for vDiff in ['4', 'all'] do
    begin
      vSkipped.Clear;
      vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped, osfLegacy, [vDiff.ToUpper]);
      Check('P21d --overwrite-edited ' + vDiff + ': overwritten', (vSkipped.Count = 0) and (Length(vPlan) = 2) and (vPlan[1].NewText = vText), vSkipped.Text);
    end;
    vSkipped.Clear;
    vPlan := PlanUpdateOrm(pRepo, vCode, '', '', ['ORDERS'], vSkipped, osfLegacy, ['5']);
    Check('P21e --overwrite-edited 5 leaves region 4 kept', (vSkipped.Count = 1) and (Length(vPlan) = 2) and vPlan[1].NewText.Contains('// mine'), vSkipped.Text);
    TFile.WriteAllText(TPath.Combine(vCode, 'uORDERS.PAS'), vText);
    Check('P17 unknown table in a plan raises', (function: Boolean
      begin
        Result := False;
        try
          PlanUpdateOrm(pRepo, vCode, '', '', ['NOPE'], vSkipped);
        except
          on E: EOrmGenError do
            Result := True;
        end;
      end)());
  finally
    vSkipped.Free;
  end;
end;

function ReadOld(const pFile: string): string;
begin
  Result := TFile.ReadAllText(pFile);
end;

{ the shapes ORM3 units carry: generated, re-formatted (YADF), hand-edited }
procedure TestHeaderUpgrade(pRepo: TFDConnection; const pRepoFile: string);
const
  { v240 ORMGEN24: empty bodies -- a line that is not <ident> := <ident> now keeps the with header (DLTester v240ormgen24) }
  RGN4 = '      {$REGION ''DB-RAD 4''}'#13#10'      {$ENDREGION ''DB-RAD 4''}'#13#10;
  RGN6 = '      {$REGION ''DB-RAD 6''}'#13#10'      {$ENDREGION ''DB-RAD 6''}'#13#10;
  OLD4 = 'procedure TmcORDERS.Assign(Source: TPersistent);'#13#10'begin'#13#10'  if not (Source is TmcORDERS) then inherited'#13#10 +
    '  else'#13#10'    with Source as TmcORDERS do'#13#10'    begin'#13#10 + RGN4 + '    end;'#13#10#13#10'end; // procedure'#13#10;
  OLD6 = 'procedure TmcORDERS.AssignTo(Dest: TPersistent);'#13#10'begin'#13#10'  if not (Dest is TmcORDERS) then'#13#10'    inherited'#13#10 +
    '  else'#13#10'    WITH Dest AS TmcORDERS DO'#13#10'    begin'#13#10 + RGN6 + '    end;'#13#10' '#13#10'end;'#13#10;
  NEW4 = 'procedure TmcORDERS.Assign(Source: TPersistent);'#13#10'begin'#13#10'  if Source is not TmcORDERS then'#13#10'    inherited'#13#10 +
    '  else'#13#10'  begin'#13#10 + RGN4 + '    end;'#13#10#13#10'end; // procedure'#13#10;
  NEW6 = 'procedure TmcORDERS.AssignTo(Dest: TPersistent);'#13#10'begin'#13#10'  if Dest is not TmcORDERS then'#13#10'    inherited'#13#10 +
    '  else'#13#10'  begin'#13#10 + RGN6 + '    end;'#13#10' '#13#10'end;'#13#10;
  READ_HEAD = 'function TmcORDERS.Reader(AStream:TABZMemoryStream): boolean;'#13#10;
  READ_VARS = 'var'#13#10'  StreamSize: integer;'#13#10'  ByteTemp  : Byte   ;'#13#10;
  READ_BODY = 'begin'#13#10'  result:= True;'#13#10'end;'#13#10#13#10;
  FOREIGN = 'procedure TmcOTHER.Assign(Source: TPersistent);'#13#10'begin'#13#10'  with Source as TmcORDERS do Foo;'#13#10'end;'#13#10;
var
  vNotes, vOut: TStringList;
  vGot, vDir, vFile, vHand, vBefore: string;
  vOpt: TOrmVerbOptions;
begin
  vNotes := TStringList.Create;
  vOut := TStringList.Create;
  try
    vGot := UpgradeOrmHeaderText('head'#13#10 + READ_HEAD + READ_VARS + READ_BODY + OLD4 + OLD6 + FOREIGN, 'ORDERS', vNotes);
    Check('H1 generated and re-formatted headers are upgraded, the rest kept byte for byte',
      (vGot = 'head'#13#10 + READ_HEAD + READ_BODY + NEW4 + NEW6 + FOREIGN) and (vNotes.Count = 0), vNotes.Text + vGot);
    Check('H2 a second run changes nothing and reports nothing', (UpgradeOrmHeaderText(vGot, 'ORDERS', vNotes) = vGot) and (vNotes.Count = 0), vNotes.Text);
    { hand-edited: a statement before the region, one after it, a comment in the header }
    vHand := OLD4.Replace('    begin'#13#10, '    begin'#13#10'      Foo;'#13#10);
    vGot := UpgradeOrmHeaderText(vHand + OLD6, 'ORDERS', vNotes);
    Check('H3 hand-edited Assign is left alone and listed, AssignTo is still upgraded', (vGot = vHand + NEW6) and (vNotes.Count = 1) and
      vNotes[0].StartsWith('Assign '), vNotes.Text + vGot);
    vNotes.Clear;
    vHand := OLD6.Replace('    end;'#13#10' ', '    end;'#13#10'  Foo;'#13#10);
    Check('H4 a statement after the region: left alone and listed', (UpgradeOrmHeaderText(NEW4 + vHand, 'ORDERS', vNotes) = NEW4 + vHand) and (vNotes.Count = 1), vNotes.Text);
    vNotes.Clear;
    vHand := OLD4.Replace('then inherited', 'then inherited // keep');
    Check('H5 a comment in the header: left alone and listed', (UpgradeOrmHeaderText(vHand + NEW6, 'ORDERS', vNotes) = vHand + NEW6) and (vNotes.Count = 1), vNotes.Text);
    vNotes.Clear;
    vHand := READ_HEAD + READ_VARS + 'begin'#13#10'  AStream.Read(ByteTemp);'#13#10'end;'#13#10;
    Check('H6 Reader locals still used: left alone and listed', (UpgradeOrmHeaderText(vHand + NEW4 + NEW6, 'ORDERS', vNotes) = vHand + NEW4 + NEW6) and
      (vNotes.Count = 1) and vNotes[0].StartsWith('Reader '), vNotes.Text);
    vNotes.Clear;
    vHand := READ_HEAD + 'var'#13#10'  StreamSize: integer;'#13#10'  Mine: Byte;'#13#10'  ByteTemp: Byte;'#13#10 + READ_BODY;
    Check('H7 Reader var block with another local: left alone and listed', (UpgradeOrmHeaderText(vHand + NEW4 + NEW6, 'ORDERS', vNotes) = vHand + NEW4 + NEW6) and (vNotes.Count = 1), vNotes.Text);
    vNotes.Clear;
    vNotes.Clear;
    Check('H7b the formatter comment // else behind the block is not an edit', (UpgradeOrmHeaderText(OLD4.Replace('    end;'#13#10, '    end; // else'#13#10) + NEW6, 'ORDERS', vNotes) =
      NEW4.Replace('    end;'#13#10, '    end; // else'#13#10) + NEW6) and (vNotes.Count = 0), vNotes.Text);
    vHand := OLD4.Replace('    end;'#13#10, '    end; // else keep me'#13#10);
    Check('H7c any other comment there is', (UpgradeOrmHeaderText(vHand + NEW6, 'ORDERS', vNotes) = vHand + NEW6) and (vNotes.Count = 1), vNotes.Text);
    vNotes.Clear;
    Check('H8 LF-only unit keeps LF', UpgradeOrmHeaderText((OLD4 + OLD6).Replace(#13#10, #10), 'ORDERS', vNotes) = (NEW4 + NEW6).Replace(#13#10, #10));

    { the verb: dry run by default, --apply writes with a backup }
    vDir := TPath.Combine(GDir, 'HDR');
    ForceDirectories(vDir);
    vFile := TPath.Combine(vDir, 'uORDERS.PAS');
    vBefore := 'unit uORDERS;'#13#10 + OLD4 + OLD6.Replace('    begin'#13#10, '    begin'#13#10'      Foo;'#13#10) + 'end.'#13#10;
    TFile.WriteAllText(vFile, vBefore, TEncoding.ASCII);
    vOpt := Default(TOrmVerbOptions);
    vOpt.Sub := 'upgrade-orm-headers';
    vOpt.RepoPath := pRepoFile;
    vOpt.CodeDir := vDir;
    vOpt.Tables := 'ORDERS';
    vOpt.Backup := True;
    Check('H9 verb dry run: diff, the hand-edited header listed, nothing written', (RunOrmGenVerb(vOpt, vOut) = 0) and
      vOut.Text.Contains('+  if Source is not TmcORDERS then') and vOut.Text.Contains('uORDERS.PAS: AssignTo is not in the generated form') and
      vOut[vOut.Count - 1].EndsWith('repo upgrade-orm-headers: 0 new, 1 changed, 0 unchanged, 1 skipped; dry run') and (ReadOld(vFile) = vBefore), vOut.Text);
    vOut.Clear;
    vOpt.Apply := True;
    Check('H10 verb apply writes the unit and a .BCK1', (RunOrmGenVerb(vOpt, vOut) = 0) and ReadOld(vFile).Contains(NEW4) and
      ReadOld(vFile).Contains('with Dest as TmcORDERS do'.Replace('with', 'WITH').Replace(' as ', ' AS ').Replace(' do', ' DO')) and
      (ReadOld(vFile + '.BCK1') = vBefore), vOut.Text);
    vOut.Clear;
    vOpt.CodeDir := '';
    Check('H11 missing --code-dir -> 1', (RunOrmGenVerb(vOpt, vOut) = 1) and vOut.Text.Contains('--code-dir'), vOut.Text);

    { a column SOURCE hides the parameter inside the old 'with': update-orm refuses that unit }
    AddRow(pRepo, 'TRAP', 'SOURCE', 'Integer', 'AsInteger', False, '');
    try
      vFile := TPath.Combine(vDir, 'uTRAP.PAS');
      vBefore := 'unit uTRAP;'#13#10 + OLD4.Replace('ORDERS', 'TRAP') + 'end.'#13#10;
      TFile.WriteAllText(vFile, vBefore, TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(vDir, 'iTRAP.PAS'), 'unit iTRAP;'#13#10, TEncoding.ASCII);
      vNotes.Clear;
      Check('W1 column SOURCE under the old header: unit skipped and named', (Length(PlanUpdateOrm(pRepo, vDir, '', '', ['TRAP'], vNotes)) = 1) and
        (vNotes.Count = 1) and vNotes[0].Contains('upgrade-orm-headers'), vNotes.Text);
      TFile.WriteAllText(vFile, vBefore.Replace('DB-RAD', 'DLFR'), TEncoding.ASCII);
      vNotes.Clear;
      Check('W1b ... with renumbered regions too', (Length(PlanUpdateOrm(pRepo, vDir, '', '', ['TRAP'], vNotes)) = 1) and
        (vNotes.Count = 1) and vNotes[0].Contains('upgrade-orm-headers'), vNotes.Text);
      vNotes.Clear;
      Check('W1c upgrade-orm-headers reads renumbered regions', (UpgradeOrmHeaderText(vBefore.Replace('DB-RAD', 'DLFR'), 'TRAP', vNotes) =
        UpgradeOrmHeaderText(vBefore, 'TRAP', vNotes).Replace('DB-RAD', 'DLFR')) and (UpgradeOrmHeaderText(vBefore, 'TRAP', vNotes) <> vBefore), vNotes.Text);
      vGot := vBefore.Replace('if not (Source is TmcTRAP) then inherited', 'if Source is not TmcTRAP then inherited').Replace('with Source as TmcTRAP do', '');
      { 1.66 ORMT2-E: region 4 (no hash) holds the TableTools with-form line of the column -- generator output }
      TFile.WriteAllText(vFile, vGot.Replace('{$REGION ''DB-RAD 4''}'#13#10, '{$REGION ''DB-RAD 4''}'#13#10'      fSOURCE:= SOURCE;'#13#10), TEncoding.ASCII);
      vNotes.Clear;
      Check('W2 under the new header it is regenerated', (Length(PlanUpdateOrm(pRepo, vDir, '', '', ['TRAP'], vNotes)) = 2) and (vNotes.Count = 0), vNotes.Text);
      TFile.WriteAllText(vFile, vGot.Replace('{$REGION ''DB-RAD 4''}'#13#10, '{$REGION ''DB-RAD 4''}'#13#10'      x'#13#10), TEncoding.ASCII);
      vNotes.Clear;
      PlanUpdateOrm(pRepo, vDir, '', '', ['TRAP'], vNotes);
      Check('W2b a hand line in it instead: region 4 refused and the line named', (vNotes.Count = 1) and
        vNotes[0].Contains('REFUSED region 4, hand code in a region without a hash') and vNotes[0].Contains('the first: x)'), vNotes.Text);
    finally
      pRepo.ExecSQL('DELETE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''TRAP''');
    end;
  finally
    vOut.Free;
    vNotes.Free;
  end;
end;

{ AssignI -> Assign overload: the i / u pair }
{ the i / u pair of TestAssignUpgrade (unit level since REVFIX-166: TestNonAsciiRewriters plans the same pair) }
const
  I_OLD ='unit iORDERS;'#13#10'interface'#13#10'type'#13#10'  ImcORDERS = interface(IMicObject)'#13#10'    procedure AssignI(const IValue: ImcORDERS);'#13#10'  end;'#13#10'end.'#13#10;
  I_NEW = 'unit iORDERS;'#13#10'interface'#13#10'type'#13#10'  ImcORDERS = interface(IMicObject)'#13#10'    procedure Assign(const pValue: ImcORDERS);'#13#10'  end;'#13#10'end.'#13#10;
  U_HEAD = 'unit uORDERS;'#13#10'interface'#13#10'type'#13#10'  TmcORDERS = class(TMicObjectBase<ImcORDERS>, ImcORDERS)'#13#10'  published'#13#10;
  U_DECL_OLD = '     procedure Assign(Source: TPersistent); override;'#13#10'     procedure Initialize; override;'#13#10'     procedure AssignI(const Value: ImcORDERS);'#13#10;
  U_DECL_NEW = '     procedure Assign(Source: TPersistent); overload; override;'#13#10'     procedure Initialize; override;'#13#10'  public'#13#10'     procedure Assign(const Value: ImcORDERS); reintroduce; overload;'#13#10'  published'#13#10;
  U_IMPL_OLD = '  end;'#13#10'implementation'#13#10'procedure TmcORDERS.AssignI(const Value: ImcORDERS);'#13#10'begin'#13#10'{$REGION ''DB-RAD 5''}'#13#10'  x'#13#10'{$ENDREGION ''DB-RAD 5''}'#13#10'end;'#13#10'end.'#13#10;
  U_IMPL_NEW = '  end;'#13#10'implementation'#13#10'procedure TmcORDERS.Assign(const Value: ImcORDERS);'#13#10'begin'#13#10'{$REGION ''DB-RAD 5''}'#13#10'  x'#13#10'{$ENDREGION ''DB-RAD 5''}'#13#10'end;'#13#10'end.'#13#10;

procedure TestAssignUpgrade(const pRepoFile: string);  // dl:ok cyclomatic-complexity@3d54 -- REVIEWED 2026-12-04 REVFIX-166: unchanged routine (complexity 41 as before); only its pair constants moved to unit level so TestNonAsciiRewriters plans the same pair
var
  vNotes, vOut: TStringList;
  vI, vU, vDir, vCaller: string;
  vOpt: TOrmVerbOptions;
  vCalls: TArray<Integer>;
begin
  vNotes := TStringList.Create;
  vOut := TStringList.Create;
  try
    UpgradeOrmAssignPair(I_OLD, U_HEAD + U_DECL_OLD + U_IMPL_OLD, 'ORDERS', True, vNotes, vI, vU);
    Check('AI1 generated pair: AssignI becomes the overloaded Assign on both sides, the rest byte for byte',
      (vI = I_NEW) and (vU = U_HEAD + U_DECL_NEW + U_IMPL_NEW) and (vNotes.Count = 0), vNotes.Text + vI + vU);
    UpgradeOrmAssignPair(I_NEW, U_HEAD + U_DECL_NEW + U_IMPL_NEW, 'ORDERS', True, vNotes, vI, vU);
    Check('AI2 second run: nothing changes, no note', (vI = I_NEW) and (vU = U_HEAD + U_DECL_NEW + U_IMPL_NEW) and (vNotes.Count = 0), vNotes.Text);
    { the pair rule: a hand-edited side keeps BOTH as they are }
    UpgradeOrmAssignPair(I_OLD.Replace('IValue', 'IV'), U_HEAD + U_DECL_OLD + U_IMPL_OLD, 'ORDERS', True, vNotes, vI, vU);
    Check('AI3 hand-edited i unit (parameter renamed): u stays too, one note', (vI = I_OLD.Replace('IValue', 'IV')) and (vU = U_HEAD + U_DECL_OLD + U_IMPL_OLD) and (vNotes.Count = 1), vNotes.Text);
    vNotes.Clear;
    UpgradeOrmAssignPair(I_OLD, U_HEAD + U_DECL_OLD + U_IMPL_OLD.Replace('begin'#13#10'{$REGION', 'begin'#13#10'  Foo;'#13#10'{$REGION'), 'ORDERS', True, vNotes, vI, vU);
    Check('AI4 hand-edited u body header: i stays too, one note', (vI = I_OLD) and (vU = U_HEAD + U_DECL_OLD + U_IMPL_OLD.Replace('begin'#13#10'{$REGION', 'begin'#13#10'  Foo;'#13#10'{$REGION')) and (vNotes.Count = 1), vNotes.Text);
    vNotes.Clear;
    UpgradeOrmAssignPair(I_OLD, U_HEAD + U_DECL_OLD + U_IMPL_OLD.Replace('end;'#13#10'end.', '  // AssignI is gone'#13#10'end;'#13#10'end.'), 'ORDERS', True, vNotes, vI, vU);
    Check('AI4b a comment naming AssignI in the body is not code: converted, the comment kept', (vI = I_NEW) and (vNotes.Count = 0) and vU.Contains('// AssignI is gone') and
      vU.Contains('procedure TmcORDERS.Assign(const Value'), vNotes.Text + vI + vU);
    vNotes.Clear;
    UpgradeOrmAssignPair(I_OLD.Replace('    procedure', '    /// <seealso cref="iORDERS.AssignI"/>'#13#10'    procedure'), U_HEAD + U_DECL_OLD.Replace('     procedure AssignI', '     /// AssignI of the autodoc block'#13#10'     procedure AssignI') + U_IMPL_OLD, 'ORDERS', True, vNotes, vI, vU);
    Check('AI4c doc comments naming AssignI (autodoc) are not code: converted, the comments kept', (vNotes.Count = 0) and vI.Contains('cref="iORDERS.AssignI"') and vI.Contains('procedure Assign(const pValue') and
      vU.Contains('/// AssignI of the autodoc block') and vU.Contains('procedure TmcORDERS.Assign(const Value'), vNotes.Text + vI + vU);
    vNotes.Clear;
    UpgradeOrmAssignPair(I_OLD, U_HEAD + U_DECL_OLD + U_IMPL_OLD + '  Typed.AssignI(Base);'#13#10, 'ORDERS', True, vNotes, vI, vU);
    Check('AI4d a call of AssignI in the u unit itself is hand code: the pair is converted, the call stays', (vNotes.Count = 0) and (vI = I_NEW) and
      (vU = U_HEAD + U_DECL_NEW + U_IMPL_NEW + '  Typed.AssignI(Base);'#13#10), vNotes.Text + vU);
    vNotes.Clear;
    { a commented-out declaration above the real one: editing the comment would leave a pair that does not compile }
    UpgradeOrmAssignPair(I_OLD.Replace('    procedure', '    // procedure AssignI(const IValue: ImcORDERS);'#13#10'    procedure'), U_HEAD + U_DECL_OLD + U_IMPL_OLD, 'ORDERS', True, vNotes, vI, vU);
    Check('AI4e commented-out declaration in i: both left unchanged, one note', (vNotes.Count = 1) and (vU = U_HEAD + U_DECL_OLD + U_IMPL_OLD) and
      (vI = I_OLD.Replace('    procedure', '    // procedure AssignI(const IValue: ImcORDERS);'#13#10'    procedure')), vNotes.Text + vI + vU);
    vNotes.Clear;
    UpgradeOrmAssignPair(I_OLD, U_HEAD + '     // procedure Assign(Source: TPersistent); override;'#13#10 + U_DECL_OLD + U_IMPL_OLD, 'ORDERS', True, vNotes, vI, vU);
    Check('AI4f commented-out Assign(Source) in u: both left unchanged, one note', (vNotes.Count = 1) and (vI = I_OLD) and
      (vU = U_HEAD + '     // procedure Assign(Source: TPersistent); override;'#13#10 + U_DECL_OLD + U_IMPL_OLD), vNotes.Text + vI + vU);
    vNotes.Clear;
    UpgradeOrmAssignPair('', U_HEAD + U_DECL_OLD + U_IMPL_OLD, 'ORDERS', False, vNotes, vI, vU);
    Check('AI5 i unit missing: u stays, one note', (vU = U_HEAD + U_DECL_OLD + U_IMPL_OLD) and (vNotes.Count = 1), vNotes.Text);
    vNotes.Clear;
    UpgradeOrmAssignPair(I_OLD, U_HEAD + U_DECL_NEW + U_IMPL_NEW, 'ORDERS', True, vNotes, vI, vU);
    Check('AI6 u already converted, i not: i is completed (a half pair does not compile)', (vI = I_NEW) and (vU = U_HEAD + U_DECL_NEW + U_IMPL_NEW) and (vNotes.Count = 0), vNotes.Text);
    UpgradeOrmAssignPair('unit iORDERS;'#13#10, 'unit uORDERS;'#13#10, 'ORDERS', True, vNotes, vI, vU);
    Check('AI7 units without AssignI: untouched, silent', (vI = 'unit iORDERS;'#13#10) and (vU = 'unit uORDERS;'#13#10) and (vNotes.Count = 0), vNotes.Text);
    UpgradeOrmAssignPair((I_OLD + U_HEAD).Replace(#13#10, #10), (U_DECL_OLD + U_IMPL_OLD).Replace(#13#10, #10), 'ORDERS', True, vNotes, vI, vU);
    Check('AI7b LF-only text: converted, LF kept', (vNotes.Count = 0) and not vU.Contains(#13) and vU.Contains('procedure Assign(const Value: ImcORDERS); reintroduce; overload;'), vNotes.Text);
    vCalls := FindAssignICalls('x'#13#10'  Typed.AssignI(Base);'#13#10'  // Typed.AssignI(Base);'#13#10'    procedure AssignI(const Value: ImcX);'#13#10'procedure TmcX.AssignI(const Value: ImcX);'#13#10'  AssignI(B);'#13#10);
    Check('AI8 calls found, a declaration / implementation header / comment is not a call', (Length(vCalls) = 2) and (vCalls[0] = 2) and (vCalls[1] = 6));

    { the verb: dry run lists the calls and writes nothing; apply converts the pair; a second apply changes nothing }
    vDir := TPath.Combine(GDir, 'ASSIGNI');
    ForceDirectories(vDir);
    TFile.WriteAllText(TPath.Combine(vDir, 'iORDERS.PAS'), I_OLD, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(vDir, 'uORDERS.PAS'), U_HEAD + U_DECL_OLD + U_IMPL_OLD, TEncoding.ASCII);
    vCaller := 'unit uCALLER;'#13#10'implementation'#13#10'begin'#13#10'  Typed.AssignI(Base);'#13#10'end.'#13#10;
    TFile.WriteAllText(TPath.Combine(vDir, 'uCALLER.PAS'), vCaller, TEncoding.ASCII);
    vOpt := Default(TOrmVerbOptions);
    vOpt.Sub := 'upgrade-orm-headers';
    vOpt.RepoPath := pRepoFile;
    vOpt.CodeDir := vDir;
    vOpt.Tables := 'ORDERS';
    vOpt.Backup := True;
    Check('AI9 verb dry run: both units shown, the call listed with file(line), nothing written',
      (RunOrmGenVerb(vOpt, vOut) = 0) and vOut.Text.Contains('+    procedure Assign(const pValue: ImcORDERS);') and
      vOut.Text.Contains('uCALLER.PAS(4): a call of AssignI stays') and vOut[vOut.Count - 1].EndsWith('2 changed, 0 unchanged, 3 skipped; dry run') and
      (ReadOld(TPath.Combine(vDir, 'iORDERS.PAS')) = I_OLD) and (ReadOld(TPath.Combine(vDir, 'uORDERS.PAS')) = U_HEAD + U_DECL_OLD + U_IMPL_OLD), vOut.Text);
    vOut.Clear;
    vOpt.Apply := True;
    Check('AI10 verb apply: i and u converted, the caller is not edited',
      (RunOrmGenVerb(vOpt, vOut) = 0) and (ReadOld(TPath.Combine(vDir, 'iORDERS.PAS')) = I_NEW) and
      (ReadOld(TPath.Combine(vDir, 'uORDERS.PAS')) = U_HEAD + U_DECL_NEW + U_IMPL_NEW) and (ReadOld(TPath.Combine(vDir, 'uCALLER.PAS')) = vCaller), vOut.Text);
    vOut.Clear;
    Check('AI11 second apply changes nothing', (RunOrmGenVerb(vOpt, vOut) = 0) and vOut.Text.Contains('0 changed') and
      (ReadOld(TPath.Combine(vDir, 'iORDERS.PAS')) = I_NEW), vOut.Text);
  finally
    vOut.Free;
    vNotes.Free;
  end;
end;

{ REVFIX-166 (REV-166 blocker): a verb that rewrites an existing unit plans it as text and ApplyOrmChanges writes 7-bit
  ASCII, so a character above 127 came back as '?' (exit 0, the dry-run diff silent). upgrade-orm-headers (the i / u
  pair) and --fix-callers (a hand unit anywhere) now REFUSE such a unit: named in the skipped lines (the dry run shows
  it), never planned, never written. A refused pair is not converted, so no caller is rewritten to an Assign the pair
  does not declare. Positive controls: the same units in ASCII are planned. }
procedure TestNonAsciiRewriters(const pRepoFile: string);
const
  NON_ASCII = '  // Gr' + #$F6#$DF + 'e -- caf' + #$E9 + #13#10;  { cp1252 o-umlaut, eszett, e-acute }
  SAME_ASCII = '  // Groe -- cafe'#13#10;
  CALLER_HEAD = 'unit uHAND;'#13#10'implementation'#13#10;
  CALLER_BODY = 'begin'#13#10'  Typed.AssignI(Base);'#13#10'end.'#13#10;
  CALL_LINE = 5;
  CALL_COL = 9;
var
  LConn: TFDConnection;
  LSkipped, LOut: TStringList;
  LPlan: TArray<TOrmFileChange>;
  LDir, LCaller, LUnit, LIntf: string;
  LSite: TOrmCallerSite;
  LBefore, LAfter: TBytes;
  LOpt: TOrmVerbOptions;
  LCode: Integer;

  function Changed(const pName: string): Boolean;
  begin
    Result := False;
    for var C: TOrmFileChange in LPlan do
      if SameText(ExtractFileName(C.FileName), pName) and (C.Kind <> ockUnchanged) then
        Exit(True);
  end;

  function RefusedLine(const pName: string): Boolean;
  begin
    Result := False;
    for var S: string in LSkipped do
      if S.Contains(pName + ': REFUSED') and S.Contains('above 127') then
        Exit(True);
  end;

  procedure ResetPair;
  begin
    TFile.WriteAllText(LIntf, I_OLD, TEncoding.ASCII);
    TFile.WriteAllText(LUnit, U_HEAD + U_DECL_OLD + U_IMPL_OLD, TEncoding.ASCII);
    LSkipped.Clear;
  end;

begin
  LDir := TPath.Combine(GDir, 'NONASCII');
  TDirectory.CreateDirectory(TPath.Combine(LDir, 'hand'));
  LCaller := TPath.Combine(TPath.Combine(LDir, 'hand'), 'uHAND.PAS');
  LUnit := TPath.Combine(LDir, 'uORDERS.PAS');
  LIntf := TPath.Combine(LDir, 'iORDERS.PAS');
  LSite := Default(TOrmCallerSite);
  LSite.FileName := LCaller;
  LSite.Line := CALL_LINE;
  LSite.Col := CALL_COL;
  LSite.ReceiverType := 'TmcORDERS';
  LSkipped := TStringList.Create;
  LOut := TStringList.Create;
  LConn := OpenRepository(pRepoFile, True);
  try
    { --fix-callers (PlanCallerFixes): the ASCII hand unit is rewritten (control), the one with an umlaut is refused }
    ResetPair;
    TFile.WriteAllText(LCaller, CALLER_HEAD + SAME_ASCII + CALLER_BODY, TEncoding.ASCII);
    LPlan := PlanUpgradeOrmHeaders(LConn, LDir, ['ORDERS'], LSkipped, [LSite]);
    Check('NA1 control: an ASCII hand unit is planned, its call rewritten; the pair converted', Changed('uHAND.PAS') and
      Changed('uORDERS.PAS') and PlansText(LPlan).Contains('  Typed.Assign(Base);'), KindsOf(LPlan) + LSkipped.Text);
    ResetPair;
    TFile.WriteAllText(LCaller, CALLER_HEAD + NON_ASCII + CALLER_BODY, TEncoding.ANSI);
    LPlan := PlanUpgradeOrmHeaders(LConn, LDir, ['ORDERS'], LSkipped, [LSite]);
    Check('NA2 --fix-callers: a hand unit with a byte above 127 is REFUSED and not planned (no silent ? rewrite)',
      not PlansFile(LPlan, 'uHAND.PAS') and RefusedLine('uHAND.PAS'), KindsOf(LPlan) + LSkipped.Text);
    { upgrade-orm-headers (the pair): a u or i unit with an umlaut refuses BOTH units, and the ASCII caller stays }
    ResetPair;
    TFile.WriteAllText(LUnit, (U_HEAD + U_DECL_OLD + U_IMPL_OLD).Replace('implementation'#13#10, 'implementation'#13#10 + NON_ASCII),
      TEncoding.ANSI);
    TFile.WriteAllText(LCaller, CALLER_HEAD + SAME_ASCII + CALLER_BODY, TEncoding.ASCII);
    LPlan := PlanUpgradeOrmHeaders(LConn, LDir, ['ORDERS'], LSkipped, [LSite]);
    Check('NA3 a u unit with a byte above 127: REFUSED, neither unit of the pair planned as changed', RefusedLine('uORDERS.PAS') and
      not Changed('uORDERS.PAS') and not Changed('iORDERS.PAS'), KindsOf(LPlan) + LSkipped.Text);
    Check('NA4 ... and the caller of the refused pair is not rewritten (the pair keeps AssignI)', not Changed('uHAND.PAS'),
      KindsOf(LPlan) + LSkipped.Text);
    ResetPair;
    TFile.WriteAllText(LIntf, I_OLD.Replace('interface'#13#10'type', 'interface'#13#10 + NON_ASCII + 'type'), TEncoding.ANSI);
    LPlan := PlanUpgradeOrmHeaders(LConn, LDir, ['ORDERS'], LSkipped);
    Check('NA5 an i unit with a byte above 127: REFUSED, neither unit of the pair planned as changed', RefusedLine('iORDERS.PAS') and
      not Changed('uORDERS.PAS') and not Changed('iORDERS.PAS'), KindsOf(LPlan) + LSkipped.Text);
    { the verb end to end: the dry run names the refusal, --apply exits 1 and leaves every byte }
    ResetPair;
    TFile.WriteAllText(LUnit, (U_HEAD + U_DECL_OLD + U_IMPL_OLD).Replace('implementation'#13#10, 'implementation'#13#10 + NON_ASCII),
      TEncoding.ANSI);
    LBefore := TFile.ReadAllBytes(LUnit);
    LOpt := Default(TOrmVerbOptions);
    LOpt.Sub := 'upgrade-orm-headers';
    LOpt.RepoPath := pRepoFile;
    LOpt.CodeDir := LDir;
    LOpt.Tables := 'ORDERS';
    LOpt.Backup := True;
    Check('NA6 verb dry run: exit 0, the skipped line names uORDERS.PAS REFUSED above 127',
      (RunOrmGenVerb(LOpt, LOut) = 0) and LOut.Text.Contains('skipped ' + LUnit + ': REFUSED') and LOut.Text.Contains('above 127'), LOut.Text);
    LOut.Clear;
    LOpt.Apply := True;
    LCode := RunOrmGenVerb(LOpt, LOut);
    LAfter := TFile.ReadAllBytes(LUnit);
    Check('NA7 verb --apply: exit 1 (a refused unit fails the apply), the unit byte for byte, no backup',
      (LCode = 1) and (Length(LBefore) > 0) and (Length(LAfter) = Length(LBefore)) and CompareMem(@LBefore[0], @LAfter[0], Length(LBefore)) and
      not TFile.Exists(LUnit + '.BCK1'), Format('exit %d ', [LCode]) + LOut.Text);
  finally
    LConn.Free;
    LOut.Free;
    LSkipped.Free;
  end;
end;

{ REVFIX-166 (REV-166 should-fix 5): the temp-file-and-rename write keeps the name the target has on disk -- a plan
  that spells it uORDERS.PAS must not rename uOrders.pas (version control and case-sensitive tools would see a
  rename). Contract: the DocInsight comment of ApplyOrmChanges. }
procedure TestApplyKeepsNameCase;
var
  LDir: string;
  LChange: TOrmFileChange;
  LNames: TArray<string>;
begin
  LDir := TPath.Combine(GDir, 'NAMECASE');
  TDirectory.CreateDirectory(LDir);
  TFile.WriteAllText(TPath.Combine(LDir, 'uOrders.pas'), 'old'#13#10, TEncoding.ASCII);
  LChange := Default(TOrmFileChange);
  LChange.FileName := TPath.Combine(LDir, 'uORDERS.PAS');
  LChange.OldText := 'old'#13#10;
  LChange.NewText := 'new'#13#10;
  LChange.Kind := ockChanged;
  ApplyOrmChanges([LChange], False);
  LNames := TDirectory.GetFiles(LDir);
  Check('NC1 apply over uOrders.pas planned as uORDERS.PAS: the new text under the on-disk name uOrders.pas',
    (Length(LNames) = 1) and (ExtractFileName(LNames[0]) = 'uOrders.pas') and (TFile.ReadAllText(LNames[0]) = 'new'#13#10),  // dl:ok filename-compare-case@b3b7 -- REVIEWED 2026-12-04 REVFIX-166: the check IS the letter case of the on-disk name; SameText would pass the renamed file
    string.Join(', ', LNames));
  LChange.FileName := TPath.Combine(LDir, 'uNEW.PAS');
  LChange.Kind := ockNew;
  ApplyOrmChanges([LChange], False);
  Check('NC2 control: a new file takes the planned name', TFile.Exists(TPath.Combine(LDir, 'uNEW.PAS')) and
    (Length(TDirectory.GetFiles(LDir, 'uNEW.PAS')) = 1) and (ExtractFileName(TDirectory.GetFiles(LDir, 'uNEW.PAS')[0]) = 'uNEW.PAS'));  // dl:ok filename-compare-case@7005 -- REVIEWED 2026-12-04 REVFIX-166: the control pins the planned letter case of a new file; SameText could not fail
end;

{ v161 ORMGEN4.2 (iFOLDERS TLotStatusCode): an existing unit can declare, outside the DB-RAD regions, a type the
  generated code names (VAR_TYPE TLotStatusCode, its members only in the hand-written enum). gen-orm writes a fresh
  unit, so overwriting would drop the declaration and the unit would not compile. gen-orm refuses that table (both
  units unchanged) and names the type, the file and update-orm, which keeps the text outside the regions. }
procedure TestHandTypesOutsideRegions;
const
  I_HAND = 'unit iLOTS;'#13#10'interface'#13#10'type'#13#10'  TLotStatusCode = (lsOpen, lsDone);'#13#10 +
    '  {$REGION ''DB-RAD 2''}'#13#10'  {$ENDREGION ''DB-RAD 2''}'#13#10'implementation'#13#10'end.'#13#10;
  I_OTHER = 'unit iLOTS;'#13#10'interface'#13#10'type'#13#10'  TUnrelated = (unA, unB);'#13#10 +
    'implementation'#13#10'end.'#13#10;
var
  LConn: TFDConnection;
  LFile, LDir, LIntf: string;
  LOpt: TOrmVerbOptions;
  LOut: TStringList;
  LRaised: string;
  LPlanLen: Integer;
begin
  LFile := TPath.Combine(GDir, 'hand.dlrepo');
  if not DeleteFile(LFile) and TFile.Exists(LFile) then
    raise EInOutError.Create('cannot remove ' + LFile);
  CreateRepository(LFile);
  LConn := OpenRepository(LFile, False);
  try
    AddRow(LConn, 'LOTS', 'ID', 'Int64', 'AsLargeInt', True, '');
    AddRow(LConn, 'LOTS', 'STATUS', 'TLotStatusCode', 'AsString', False, '');
    LDir := TPath.Combine(GDir, 'HAND');
    ForceDirectories(LDir);
    LIntf := TPath.Combine(LDir, 'iLOTS.PAS');
    LOut := TStringList.Create;
    try
      LOpt := Default(TOrmVerbOptions);
      LOpt.Sub := 'gen-orm';
  LOpt.StreamForm := 'both'; { 2.10: not the default any more }
      LOpt.RepoPath := LFile;
      LOpt.CodeDir := LDir;
      LOpt.Tables := 'LOTS';
      Check('HT1 control: into an empty folder both units (+ v166 uMicStreamFields, v170 uMicOrmRegister + dclMicOrm.dpk) are new, nothing refused',
        (RunOrmGenVerb(LOpt, LOut) = 0) and LOut[LOut.Count - 1].Contains('5 new, 0 changed, 0 unchanged, 0 skipped'), LOut.Text);
      TFile.WriteAllText(LIntf, I_HAND, TEncoding.ASCII);
      LOut.Clear;
      Check('HT2 dry run (v169 ORM168, OQ14: warn, never refuse): the table is planned and the WARNING line names the file, the type and update-orm',
        (RunOrmGenVerb(LOpt, LOut) = 0) and LOut.Text.Contains('iLOTS.PAS: WARNING') and LOut.Text.Contains('TLotStatusCode') and  // dl:ok boolean-expression-complexity@92ca -- REVIEWED 2026-12-15 v169 INT-ROLL6: one check of one WARNING line: every part is an expected text of the same output
        LOut.Text.Contains('update-orm') and not LOut.Text.Contains('REFUSED') and LOut.Text.Contains('changed ' + LIntf) and
        LOut[LOut.Count - 1].Contains('4 new, 1 changed, 0 unchanged, 0 skipped, 1 warned'), LOut.Text);
      LOut.Clear;
      LOpt.Apply := True;
      LOpt.Backup := True;
      Check('HT3 apply: exit 0, both units written, the hand-written unit is kept as .BCK1 byte for byte',
        (RunOrmGenVerb(LOpt, LOut) = 0) and (ReadOld(LIntf) <> I_HAND) and (ReadOld(LIntf + '.BCK1') = I_HAND) and
        TFile.Exists(TPath.Combine(LDir, 'uLOTS.PAS')), LOut.Text);
      TFile.WriteAllText(LIntf, I_HAND, TEncoding.ASCII);
      LRaised := '';
      LPlanLen := 0;
      try
        LPlanLen := Length(PlanGenOrm(LConn, LDir, ['LOTS'], FixedGuid));
      except
        on E: EOrmGenError do
          LRaised := E.Message;
      end;
      Check('HT4 without a skip list PlanGenOrm does not raise: the pair is planned (the warning is dropped)',
        (LRaised = '') and (LPlanLen >= 2), LRaised);      { positive control: a hand-written type the generated code does not name is no reason to refuse }
      { HT3 wrote both units and the stream helper: remove them so HT5 sees the folder as before }
      TFile.Delete(TPath.Combine(LDir, 'uLOTS.PAS'));
      TFile.Delete(TPath.Combine(LDir, 'uMicStreamFields.PAS'));
      TFile.WriteAllText(LIntf, I_OTHER, TEncoding.ASCII);
      LOut.Clear;
      LOpt.Apply := False;
      Check('HT5 control: an unnamed hand-written type does not refuse (iLOTS changed, uLOTS new; the design-time pair HT3 wrote unchanged)',
        (RunOrmGenVerb(LOpt, LOut) = 0) and LOut[LOut.Count - 1].Contains('2 new, 1 changed, 2 unchanged, 0 skipped'), LOut.Text);
    finally
      LOut.Free;
    end;
  finally
    LConn.Free;
  end;
end;

{ v162 ORMGEN5.2 D1: a column with no VAR_TYPE / FIELD_AS_TYPE would generate a field with no type. gen-orm and
  gen-dataservice refuse that table (nothing planned, left out of the DI lists) and name table + column. }
procedure TestTypelessColumn;
var
  LConn: TFDConnection;
  LFile: string;
  LPlan: TArray<TOrmFileChange>;
  LSkip: TStringList;
  LRaised, LDI: string;
  LChange: TOrmFileChange;
begin
  LFile := TPath.Combine(GDir, 'typeless.dlrepo');
  if not DeleteFile(LFile) and TFile.Exists(LFile) then
    raise EInOutError.Create('cannot remove ' + LFile);
  CreateRepository(LFile);
  LConn := OpenRepository(LFile, False);
  LSkip := TStringList.Create;
  try
    AddRow(LConn, 'GOOD', 'ID', 'Int64', 'AsLargeInt', True, '');
    AddRow(LConn, 'BADT', 'ID', 'Int64', 'AsLargeInt', True, '');
    AddRow(LConn, 'BADT', 'LAYOUT', '', '', False, '');
    AddRow(LConn, 'BADA', 'ID', 'Int64', 'AsLargeInt', True, '');
    AddRow(LConn, 'BADA', 'LAYOUT', 'string', '', False, '');
    { positive control: the typed table is planned, nothing refused }
    LPlan := PlanGenOrm(LConn, TPath.Combine(GDir, 'TYPELESS'), ['GOOD'], FixedGuid, nil, LSkip);
    Check('TL1 control: a fully typed table plans 2 units (+ v166 uMicStreamFields, v170 the design-time pair), nothing refused', (Length(LPlan) = 5) and (LSkip.Count = 0), LSkip.Text);
    Check('TL2 TypelessColumns of a typed table is empty', Length(TypelessColumns(LConn, 'GOOD')) = 0);
    Check('TL3 TypelessColumns names LAYOUT (empty VAR_TYPE and AS_TYPE)',
      (Length(TypelessColumns(LConn, 'BADT')) = 1) and (TypelessColumns(LConn, 'BADT')[0] = 'LAYOUT'));
    Check('TL4 an empty FIELD_AS_TYPE alone also counts', (Length(TypelessColumns(LConn, 'BADA')) = 1));
    LPlan := PlanGenOrm(LConn, TPath.Combine(GDir, 'TYPELESS'), ['BADT', 'GOOD'], FixedGuid, nil, LSkip);
    Check('TL5 gen-orm refuses BADT naming table and column, plans only GOOD (+ v166 uMicStreamFields)',
      (Length(LPlan) = 5) and (LSkip.Count = 1) and LSkip[0].Contains('REFUSED') and LSkip[0].Contains('BADT') and
      LSkip[0].Contains('LAYOUT') and LSkip[0].Contains('no VAR_TYPE / FIELD_AS_TYPE'), LSkip.Text);
    LRaised := '';
    try
      PlanGenOrm(LConn, TPath.Combine(GDir, 'TYPELESS'), ['BADT'], FixedGuid);
    except
      on E: EOrmGenError do
        LRaised := E.Message;
    end;
    Check('TL6 without a skip list PlanGenOrm raises with the same reason', LRaised.Contains('LAYOUT') and LRaised.Contains('BADT'), LRaised);
    LSkip.Clear;
    LPlan := PlanGenDataService(LConn, TPath.Combine(GDir, 'TLS'), TPath.Combine(GDir, 'TLC'), [], osfLegacy, nil, nil, LSkip);
    LDI := '';
    for LChange in LPlan do
      LDI := LDI + LChange.NewText;
    Check('TL7 gen-dataservice refuses BADT and BADA, names the column, leaves them out of the DI lists',
      (LSkip.Count = 2) and LSkip[0].Contains('LAYOUT') and not LDI.Contains('BADT') and not LDI.Contains('BADA') and
      LDI.Contains('uGOOD_SERVER'), LSkip.Text);
  finally
    LSkip.Free;
    LConn.Free;
  end;
end;
{ v162 ORMGEN5.2 D4: a unit carrying the generator's DB-RAD region marker is exempt from the six size / complexity
  rules; every other rule still runs; the same finding in a unit without the marker is kept (positive control).
  REVFIX-162A S4: the METHOD-level rules (cyclomatic, cognitive, method-too-long, duplicate-code) are dropped only on
  a line INSIDE a DB-RAD region -- a hand method outside the regions of a marked unit is still reported; god-class
  and unit-too-large stay per unit. The marker cache is keyed on the file age: an edited file is re-read. }
procedure TestGeneratedCodeExemption;
const
  { line 5 opens the region, 6 is generated, 7 closes it; 10-13 is a HAND method of the same (marked) unit }
  MIXED_TEXT = 'unit uM;'#13#10'interface'#13#10'type'#13#10'  T = class'#13#10'{$REGION ''DB-RAD 1 hash=b591ea87b969450a''}'#13#10 +
    '    fA: string;'#13#10'{$ENDREGION ''DB-RAD 1''}'#13#10'  end;'#13#10'implementation'#13#10'procedure Hand;'#13#10 +
    'begin'#13#10'  Writeln(1);'#13#10'end;'#13#10'end.'#13#10;
  GEN_TEXT = 'unit uX;'#13#10'interface'#13#10'type'#13#10'  T = class'#13#10'{$REGION ''DB-RAD 1 hash=b591ea87b969450a''}'#13#10 +
    '    fA: string;'#13#10'{$ENDREGION ''DB-RAD 1''}'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10;
  HAND_TEXT = 'unit uY;'#13#10'interface'#13#10'type'#13#10'  T = class'#13#10'    fA: string;'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10;
  END_ONLY = 'unit uZ;'#13#10'interface'#13#10'{$ENDREGION ''DB-RAD 1''}'#13#10'implementation'#13#10'end.'#13#10;
var
  LGen, LHand, LRule, LMixed: string;
begin
  LGen := TPath.Combine(GDir, 'gen_marked.PAS');
  LHand := TPath.Combine(GDir, 'hand_plain.PAS');
  TFile.WriteAllText(LGen, GEN_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(LHand, HAND_TEXT, TEncoding.ASCII);
  Check('GC1 the marker is a DB-RAD region START with a hash', HasGeneratorMarker(GEN_TEXT));
  Check('GC2 control: no region -> no marker; an END line alone is no marker', not HasGeneratorMarker(HAND_TEXT) and not HasGeneratorMarker(END_ONLY));
  for LRule in ['cyclomatic-complexity', 'cognitive-complexity', 'god-class', 'duplicate-code', 'unit-too-large', 'method-too-long'] do
  begin
    Check('GC3 ' + LRule + ' is dropped inside the region of a marked unit', DropForGeneratedCode(LRule, LGen, 6));
    Check('GC4 control: ' + LRule + ' is kept for an unmarked unit', not DropForGeneratedCode(LRule, LHand, 5));
  end;
  Check('GC5 every other rule still runs on a marked unit',
    not DropForGeneratedCode('unused-unit-in-uses', LGen, 6) and not DropForGeneratedCode('syntax-error', LGen, 6) and
    not DropForGeneratedCode('magic-literal', LGen, 6));
  Check('GC6 a missing file is not marked', not DropForGeneratedCode('god-class', TPath.Combine(GDir, 'nope.PAS'), 1));
  LMixed := TPath.Combine(GDir, 'gen_mixed.PAS');
  TFile.WriteAllText(LMixed, MIXED_TEXT, TEncoding.ASCII);
  for LRule in ['cyclomatic-complexity', 'cognitive-complexity', 'duplicate-code', 'method-too-long'] do
  begin
    Check('GC7 ' + LRule + ' on a hand method OUTSIDE the regions of a marked unit is kept', not DropForGeneratedCode(LRule, LMixed, 10));
    Check('GC8 ' + LRule + ' inside the region of the same unit is dropped', DropForGeneratedCode(LRule, LMixed, 6));
  end;
  Check('GC9 god-class / unit-too-large stay per unit: dropped on a hand line of a marked unit',
    DropForGeneratedCode('god-class', LMixed, 10) and DropForGeneratedCode('unit-too-large', LMixed, 1));
  { the cache must notice an edit: drop the marker, move the file age on }
  TFile.WriteAllText(LMixed, HAND_TEXT, TEncoding.ASCII);
  TFile.SetLastWriteTime(LMixed, IncSecond(Now, 5));
  Check('GC10 an edited file is re-read: marker removed -> god-class kept', not DropForGeneratedCode('god-class', LMixed, 1));
end;
procedure TestVerb(const pRepoFile: string);
var
  vOpt: TOrmVerbOptions;
  vOut: TStringList;
  vCode: string;
  vBefore: string;
begin
  vCode := TPath.Combine(GDir, 'OBJECTS');
  vBefore := TFile.ReadAllText(TPath.Combine(vCode, 'uORDERS.PAS'));
  vOut := TStringList.Create;
  try
    vOpt := Default(TOrmVerbOptions);
    vOpt.Sub := 'update-orm';
  vOpt.StreamForm := 'both'; { 2.10: not the default any more }
    vOpt.RepoPath := pRepoFile;
    vOpt.CodeDir := vCode;
    vOpt.Tables := 'ORDERS';
    vOpt.Backup := True;
    Check('V1 dry run exit 0', RunOrmGenVerb(vOpt, vOut) = 0, vOut.Text);
    Check('V2 dry run summary and diff', vOut[vOut.Count - 1].EndsWith(': 0 new, 2 changed, 0 unchanged, 0 skipped; dry run') and vOut.Text.Contains('+    fBMOUNT'), vOut.Text);
    Check('V3 dry run wrote nothing', TFile.ReadAllText(TPath.Combine(vCode, 'uORDERS.PAS')) = vBefore);
    vOut.Clear;
    vOpt.CodeDir := '';
    Check('V4 missing --code-dir -> 1 with a message', (RunOrmGenVerb(vOpt, vOut) = 1) and vOut.Text.Contains('--code-dir'), vOut.Text);
    vOut.Clear;
    vOpt.CodeDir := vCode;
    vOpt.Tables := 'NOPE';
    Check('V5 unknown table -> 1 with a message', (RunOrmGenVerb(vOpt, vOut) = 1) and vOut.Text.Contains('NOPE'), vOut.Text);
    vOut.Clear;
    vOpt.Sub := 'gen-something';
    Check('V6 unknown sub-verb -> 1', RunOrmGenVerb(vOpt, vOut) = 1, vOut.Text);
  finally
    vOut.Free;
  end;
end;

{ ---- tool modes ---- }
function RunImport(const pConn, pRepo: string): Integer;
var
  vConn: TFDConnection;
begin
  if TFile.Exists(pRepo) then
    TFile.Delete(pRepo);
  CreateRepository(pRepo);
  vConn := OpenRepository(pRepo, False);
  try
    ImportFromFirebird(pConn, vConn, False);
    Writeln('IMPORTED DL_FIELDS_INFO rows=', RepoRowCount(vConn, 'DL_FIELDS_INFO'));
  finally
    vConn.Free;
  end;
  Result := 0;
end;

function Squash(const pText: string; pIgnoreCase: Boolean): string;
var
  SB: TStringBuilder;
  C: Char;
begin
  SB := TStringBuilder.Create;
  try
    for C in pText do
      if not CharInSet(C, [' ', #9, #10, #13]) then
        SB.Append(C);
    Result := if pIgnoreCase then SB.ToString.ToUpper else SB.ToString;
  finally
    SB.Free;
  end;
end;

{ every byte outside the regions: the text with the region bodies cut out; the hash a start marker carries (1.55 UPDORM Q2)
  is part of the region, not of the outside }
function OutsideRegions(const pText: string): string;
var
  vLines: TArray<string>;
  vId: string;
  I: Integer;
  vIn: Boolean;
begin
  Result := '';
  vIn := False;
  vLines := OrmSplitLines(pText);
  for I := 0 to High(vLines) do
  begin
    if vIn and IsOrmRegionEnd(vLines[I]) then
      vIn := False;
    if not vIn then
      Result := Result + TRegEx.Replace(vLines[I], ' hash=[0-9a-f]{16}''', '''') + #10;
    if (not vIn) and IsOrmRegionStart(vLines[I], vId) then
      vIn := True;
  end;
end;

{ 1.65 ORMT-A3: the new text without each region 16 / 17 (marker lines and body) the old text does not have --
  update-orm inserts them into a unit that predates them; every other byte stays in the comparison. 1.66 ORMT2-A: the
  same for regions 18 / 19, and the ', uMicBinaryStream' update-orm adds to the interface uses clause with them }
function WithoutInsertedRegions(const pOld, pNew: string): string;
const
  INSERTED_IDS: array [0 .. 3] of string = ('16', '17', '18', '19');
  INSERTED_UNIT = ', uMicBinaryStream';
var
  vId: string;
begin
  Result := pNew;
  for vId in INSERTED_IDS do
    if not TRegEx.IsMatch(pOld, '\{\$REGION ''(DB-RAD|DLFR) ' + vId + '[ '']') then
      Result := TRegEx.Replace(Result, '^[ \t]*\{\$REGION ''(DB-RAD|DLFR) ' + vId + '[ ''][^\r\n]*\r?\n.*?^[ \t]*\{\$ENDREGION ''(DB-RAD|DLFR) ' +
        vId + '''\}[^\r\n]*\r?\n', '', [roMultiLine, roSingleLine]);
  if not pOld.Contains(INSERTED_UNIT.Substring(2)) then
    Result := StringReplace(Result, INSERTED_UNIT, '', []);
end;

{ v158 ORMGEN S3: region 8 reads the row inside try .. finally QRYLoad.Close; TableTools read it
  after Open with no try. Returns the TableTools form. }
function LegacyLoadRead(const pBody: string): string;
var
  M: TMatch;
  Line, Inner: string;
begin
  { the query field is QRYLoad in an ORM3 unit, FQryLoad in a v2 one }
  M := TRegEx.Match(pBody, '(?s)^(.*?      (\w+)\.Open;\r\n)      try\r\n(.*)      finally\r\n        \2\.Close;\r\n      end;\r\n(.*)$');
  if not M.Success then
    Exit(pBody);
  Inner := '';
  for Line in OrmSplitLines(M.Groups[3].Value) do
    Inner := Inner + (if Line.StartsWith('  ') then Line.Substring(2) else Line) + #13#10;
  Result := M.Groups[1].Value + Inner + M.Groups[4].Value;
end;

{ v158 ORMGEN S3: a _CLIENT key-check region (one KeyError chain, one Exit) in the TableTools form:
  one 'if .. then begin Log(..); Exit; end;' per key. }
function LegacyKeyChecks(const pBody: string): string;
var
  Line, Prefix: string;
  M: TMatch;
begin
  M := TRegEx.Match(pBody, 'Log\(mtError, ''([^'']+): '' \+ KeyError\);');
  if not M.Success then
    Exit(pBody);
  Prefix := M.Groups[1].Value;
  Result := '';
  for Line in OrmSplitLines(pBody) do
  begin
    M := TRegEx.Match(Line, '^  (?:else )?if (.+) then KeyError := ''(.+)'';?$');
    if M.Success then
      Result := Result + '  if ' + M.Groups[1].Value + ' then'#13#10'  begin'#13#10 +
        '    Log(mtError, ''' + Prefix + ': ' + M.Groups[2].Value + ''');'#13#10'    Exit;'#13#10'  end;'#13#10;
  end;
end;

{ 1.65 ORMT-A1 (E2b): what the enumeration changes look like in the form before them -- no Low(T) line in
  Initialize (3), no 'stored False' on the published property (2), and a SMALLINT enumeration bound as its byte in
  the key read (8) and the save (9) }
function LegacyEnumForm(const pId, pBody: string): string;
begin
  Result := pBody;
  if pId = '3' then
    Result := TRegEx.Replace(Result, '(?m)^    f\w+\s*:= Low\(\w+\);\r?\n', '')
  else if pId = '2' then
    Result := Result.Replace(' stored False;', ';')
  else if pId = '8' then
    Result := TRegEx.Replace(Result, '(QRYLoad\.ParamByName\(''\w+''\)\.As\w+:= Obj\.\w+)\.ToInteger ;', '$1.ToByte ;')
  else if pId = '9' then
    Result := TRegEx.Replace(Result, '(QRYSave\.Params\[\d+\])\.As\w+:= Obj\.(\w+)\.ToInteger ;', '$1.AsByte:= Obj.$2.ToByte ;');
end;

{ 1.65 ORMT-A2 (ORM-redo T1, Template spec 1.3): the form before A5 / A7 / A9 / A10 / A11 / A15 -- an owned
  setter (7) took the pointer, a TBytes setter the array; the bytes were written without a count (10) and read
  with a fixed size (11); a list was read straight into the field, an enumeration through its setter (11); Load
  (8) read the row whatever RecordCount said. The fixed size a unit was written with is not in the region:
  TemplateNeutral writes it as N on both sides. }
function LegacyTemplateForm(const pId, pBody: string): string;
var
  M: TMatch;
  Inner, Line: string;
begin
  Result := pBody;
  { v166 ORMGEN6: StreamOut / StreamIn are the old `Result:= Result and AStream.WriteB / Read(..)` line, one to one }
  if pId = '10' then
    Result := TRegEx.Replace(Result, '(?m)^(\s*)StreamOut\(Result, AStream, (.*)\);', '$1Result:= Result and AStream.WriteB($2);')
  else if pId = '11' then
    Result := TRegEx.Replace(Result, '(?m)^(\s*)StreamIn\(Result, AStream, (.*)\);', '$1Result:= Result and AStream.Read($2);');
  if pId = '7' then
  begin
    Result := TRegEx.Replace(Result, '(?m)^  if \(f(\w+) <> nil\) and \(f\1 <> (\w+)\) then\r?\n(?:(?:    [^\r\n]*|  begin|  end;)\r?\n)+', '  f$1:= $2;'#13#10);
    Result := TRegEx.Replace(Result, '(?m)^  f(\w+):= Copy\((\w+)\);', '  f$1:= $2;');
  end
  else if pId = '10' then
    Result := TRegEx.Replace(Result, '(?m)^  Result:= Result and AStream\.WriteB\(Integer\(Length\(f(\w+)\)\)\);\r?\n  if Length\(f\1\) > 0 then\r?\n' +
      '    Result:= Result and AStream\.WriteB\(f\1\);\r?\n', '  Result:= Result and AStream.WriteB(f$1);'#13#10)
  else if pId = '11' then
  begin
    Result := TRegEx.Replace(Result, '(?m)^  var \w+Len: Integer;\r?\n', '');
    Result := TRegEx.Replace(Result, '(?m)^  Result:= Result and AStream\.Read\((\w+)Len\);\r?\n  if Result and \(\1Len > 0\) then\r?\n' +
      '    Result:= AStream\.Read\(f\1, \1Len\)\r?\n  else if Result then\r?\n    f\1:= nil;\r?\n', '  Result:= Result and AStream.Read(f$1, N);'#13#10);
    Result := TRegEx.Replace(Result, '(?m)^  var L(\w+): TStringList:= nil;\r?\n  try\r?\n    Result:= Result and AStream\.Read\(L\1\);\r?\n' +
      '    if Result then\r?\n      f\1\.Assign\(L\1\);\r?\n  finally\r?\n    L\1\.Free;\r?\n  end;\r?\n', '  Result:= Result and AStream.Read(f$1);'#13#10);
    Result := TRegEx.Replace(Result, '(?m)^  if Result then\r?\n    f(\w+):= (\w+)\.FromByte\(EnumByte\);', '  $1:= $2.FromByte(EnumByte);');
  end
  else if pId = '8' then
  begin
    { A16: the Ord(..) <= 0 test of an enumeration key (its parameter is bound with .ToByte / .ToInteger) came
      first after STmp -- right for the single enumeration keys ORM3 has (INSPNAME.ID) }
    Inner := '';
    for M in TRegEx.Matches(Result, '(?m)^      QRYLoad\.ParamByName\(''(\w+)''\)\.As\w+:= Obj\.\1\.To(?:Byte|Integer) ;') do
      Inner := Inner + Format('      if Ord(Obj.%s) <= 0 then'#13#10'        STmp := if STmp <> '''' then STmp + '', %s'' else ''%s'';'#13#10,
        [M.Groups[1].Value, M.Groups[1].Value, M.Groups[1].Value]);
    if Inner <> '' then
      Result := Result.Replace('      var STmp: string := '''';'#13#10, '      var STmp: string := '''';'#13#10 + Inner);
    M := TRegEx.Match(Result, '(?s)^(.*?        result:= )not (\w+)\.IsEmpty;\r?\n        if result then\r?\n        begin\r?\n(.*?)        end;\r?\n(      finally\r?\n.*)$');
    if M.Success then
    begin
      Inner := '';
      for Line in OrmSplitLines(M.Groups[3].Value) do
        Inner := Inner + (if Line.StartsWith('  ') then Line.Substring(2) else Line) + #13#10;
      Result := M.Groups[1].Value + M.Groups[2].Value + '.RecordCount > 0;'#13#10 + Inner + M.Groups[4].Value;
    end;
  end;
end;

{ 1.65 ORMT-A2: what neither side of a region-3 / region-11 comparison may hold against the other. Region 3
  (A13 / A14) now resets every column, so a reset line ('fX:= 0;', 'fX.Clear;', NullSQLTimeStamp, a zero-time
  StrToDateTime ...) is generator output wherever it stands; region 11 loses the fixed TBytes size (A7). Applied
  to the unit's region AND to LegacyForm of the generated one, so a real default or any other line still counts. }
function TemplateNeutral(const pId, pBody: string): string;
begin
  Result := pBody;
  if pId = '3' then
  begin
    Result := TRegEx.Replace(Result, '(?mi)^\s*f\w+\s*:=\s*(0|''''|False|nil|NullSQLTimeStamp|NullSQLTimeStampOffset|NullBcd|Low\(\w+\))\s*;[ \t]*\r?\n', '');
    Result := TRegEx.Replace(Result, '(?mi)^\s*f\w+\.(Clear|Graphic\s*:=\s*nil)\s*;[ \t]*\r?\n', '');
    Result := TRegEx.Replace(Result, '(?mi)^\s*f\w+\s*:=\s*StrTo(Date|Time|DateTime)\(''[0: ]*''(, FormatSettings)?\)\s*;[ \t]*\r?\n', '');
  end
  else if pId = '11' then
    Result := TRegEx.Replace(Result, '(?i)Read\(f(\w+), \d+\)', 'Read(f$1, N)');
end;

{ The 1.54 generator differs from TableTools on purpose (owner rulings 2026-11-23). This turns a
  region the generator wrote back into what TableTools wrote, one named change at a time, so a unit
  that differs ONLY by those changes is DELIBERATE-DRIFT and any other difference is DIFFERENT. }
function LegacyForm(const pId: string; pBody: string): string;
var
  vLine, vT: string;
  vSynth: Boolean;

  function OldAccessor(const pText: string): string;
  begin
    Result := TRegEx.Replace(pText, '\b(Get|Set)NAME\b', '$1ZNAME');
  end;

begin
  Result := '';
  vSynth := False;
  { 2.9: Assigned(X) and the written type of a local, back to the lines before }
  pBody := TRegEx.Replace(pBody, '\bvar (L\w+): \w+:= (?!nil)', 'var $1:= ');
  pBody := TRegEx.Replace(pBody, '\bif not Assigned\((\w+)\) then', 'if $1 = nil then');
  pBody := TRegEx.Replace(pBody, '\bif Assigned\(([\w.]+)\) and', 'if ($1 <> nil) and');
  pBody := TRegEx.Replace(pBody, '\bif Assigned\(([\w.]+)\) then', 'if $1 <> nil then');
  pBody := LegacyTemplateForm(pId, pBody);
  if pId = '4' then
    pBody := TRegEx.Replace(pBody, '(?m)^      if \(Self\.f(\w+) <> nil\) and \(LSource <> Self\) then\r?\n(?:(?:        [^\r\n]*|      begin|      end;)\r?\n)+', '      f$1:= $1;'#13#10)
  else if pId = '5' then
    pBody := TRegEx.Replace(pBody, '(?m)^    var (\w+):= Value\.(\w+);\r?\n    if \(Self\.f\2 <> nil\)[^\r\n]*\r?\n(?:(?:      [^\r\n]*|    begin|    end;)\r?\n)+', '    f$2:= Value.$2;'#13#10)
  else if pId = '6' then
  begin
    pBody := TRegEx.Replace(pBody, '(?m)^      if \(LDest\.(\w+) <> nil\) and \(LDest <> Self\) then\r?\n(?:(?:        [^\r\n]*|      begin|      end;)\r?\n)+', '      $1:= f$1;'#13#10);
    pBody := pBody.Replace('      LDest.Modified:= True;'#13#10, '');
  end;
  { v158 ORMGEN S3 (owner ruling Q156-UUIL, lint-clean output) }
  pBody := TRegEx.Replace(pBody, '(?m)^(\s*)STmp := if STmp <> '''' then STmp \+ '', (\w+)'' else ''\2'';',
    '$1if STmp <> '''' then STmp := STmp + '', $2'' else STmp := ''$2'';');
  if pId = '8' then
    pBody := LegacyLoadRead(pBody)
  else if pId = '3' then
    pBody := TRegEx.Replace(pBody, '\b(StrToTime|StrToDate|StrToDateTime)\((.*), FormatSettings\);', '$1($2);')
  else if pId = 'CL-NEXTID' then
    pBody := pBody.Replace('(Length(RspPayload) = SizeOf(Result))', '(Length(RspPayload) = 8)')
  else if MatchText(pId, ['CL-LOAD', 'CL-SAVE', 'CL-DEL']) then
    pBody := LegacyKeyChecks(pBody);
  pBody := LegacyEnumForm(pId, pBody);
  { v170 ORMGENLINT: the generator's rtti-unavailable review marker on a hand-streamed record column (region 2) }
  if pId = '2' then
    pBody := TRegEx.Replace(pBody, '[ \t]*// dl:ok rtti-unavailable@[^\r\n]*', '');
  for vLine in OrmSplitLines(pBody) do
  begin
    vT := vLine;
    if pId = '4' then
    begin
      if vT.Trim.StartsWith('var LSource:= Tmc') and vT.EndsWith('(Source);') then
        Continue;
      vT := TRegEx.Replace(vT, '^      Self\.f(\w+)(\s*):= LSource\.', '      f$1$2:= ');
    end
    else if pId = '6' then
    begin
      if vT.Trim.StartsWith('var LDest:= Tmc') and vT.EndsWith('(Dest);') then
        Continue;
      vT := TRegEx.Replace(vT, '^      LDest\.(\w+)(\s*):= Self\.f', '      $1$2:= f');
    end
    else if pId = '11' then
    begin
      if (vT = '  var EnumByte: Byte;') or (vT = '  var StreamLen: Integer;') then
        Continue;
      vT := vT.Replace('(EnumByte)', '(ByteTemp)').Replace(', StreamLen)', ', StreamSize)');
    end
    else if pId = '2' then
    begin
      if vT.StartsWith('/// Column ') then
      begin
        vT := '/// Summary here';
        vSynth := True;
      end
      else if vSynth and vT.StartsWith('/// </summary>') then
      begin
        vT := vT + #13#10'/// <remarks>'#13#10'/// Remarks here'#13#10'/// </remarks>';
        vSynth := False;
      end;
      vT := OldAccessor(vT);
    end
    else if pId = '1A' then
      vT := OldAccessor(vT).Replace('const Value: string); reintroduce;', 'const Value: string);')
    else if pId = '7' then
      vT := OldAccessor(vT);
    Result := Result + vT + #13#10;
  end;
end;

const
  LEVEL_DELIBERATE = 3;
  LEVEL_DIFFERENT = 4;

{ level: 0 byte-identical, 1 same ignoring blanks, 2 same ignoring blanks + case,
  3 only deliberate drift (ids in pDeliberate), 4 different (ids in the result) }
function DifferingRegions(const pOld, pNew: string; out pLevel: Integer; out pDeliberate: string): string;
var
  vLines: TArray<string>;
  vId: string;
  I: Integer;
  vIds: TList<string>;
  vO, vN: string;
begin
  Result := '';
  pDeliberate := '';
  pLevel := 0;
  vIds := TList<string>.Create;
  try
    vLines := OrmSplitLines(pOld);
    for I := 0 to High(vLines) do
      if IsOrmRegionStart(vLines[I], vId) and not vIds.Contains(vId) then
        vIds.Add(vId);
    for vId in vIds do
    begin
      vO := RegionBody(pOld, vId);
      vN := RegionBody(pNew, vId);
      if vO = vN then
        Continue;
      if Squash(vO, False) = Squash(vN, False) then
        pLevel := if pLevel < 1 then 1 else pLevel
      else if Squash(vO, True) = Squash(vN, True) then
        pLevel := if pLevel < 2 then 2 else pLevel
      else if Squash(TemplateNeutral(vId, vO), True) = Squash(TemplateNeutral(vId, LegacyForm(vId, vN)), True) then
      begin
        pLevel := if pLevel < LEVEL_DELIBERATE then LEVEL_DELIBERATE else pLevel;
        pDeliberate := pDeliberate + vId + ' ';
      end
      else
      begin
        pLevel := LEVEL_DIFFERENT;
        Result := Result + vId + ' ';
      end;
    end;
  finally
    vIds.Free;
  end;
  Result := Result.Trim;
  pDeliberate := pDeliberate.Trim;
end;

function Chg(const pOld, pNew: string): TOrmFileChange;
begin
  Result.FileName := 'X.PAS';
  Result.OldText := pOld;
  Result.NewText := pNew;
  Result.Kind := if pOld = pNew then ockUnchanged else ockChanged;
end;

procedure TestDiff;
var
  vD: string;
begin
  vD := OrmChangeDiff(Chg('a'#13#10'b'#13#10, 'a'#13#10'c'#13#10));
  Check('D1 outside-region change gets a hunk', vD.Contains('@@ line 2 @@'#13#10'-b'#13#10'+c'#13#10), vD);
  vD := OrmChangeDiff(Chg('{$ENDREGION ''DB-RAD 1''}'#13#10'z'#13#10, '{$ENDREGION ''DB-RAD 2''}'#13#10'z'#13#10));
  Check('D2 two different region-end lines: walk moves on', vD.Contains('-{$ENDREGION ''DB-RAD 1''}'#13#10'+{$ENDREGION ''DB-RAD 2''}'#13#10) and not vD.Contains('-z'), vD);
  vD := OrmChangeDiff(Chg('a'#10, 'a'#13#10));
  Check('D3 line ends only', vD.Contains('@@ line ends only @@'), vD);
  Check('D4 unchanged = empty diff', OrmChangeDiff(Chg('a', 'a')) = '');
  vD := OrmChangeDiff(Chg('a'#13#10, 'a'#13#10'b'#13#10'c'#13#10));
  Check('D5 lines added at the end', vD.Contains('+b'#13#10'+c'#13#10), vD);
end;

procedure TestGoldenDetectors;
var
  vLevel: Integer;
  vA, vDel, vNew: string;
  WithUses: string;
begin
  vA := 'x'#13#10 + Region('1', 'a b'#13#10);
  { positive controls: the golden's detectors must be able to fire }
  Check('G1 outside change is detected', OutsideRegions(vA) <> OutsideRegions('y'#13#10 + Region('1', 'a b'#13#10)));
  Check('G2 region-only change is not an outside change', OutsideRegions(vA) = OutsideRegions('x'#13#10 + Region('1', 'zzz'#13#10)));
  { 1.65 ORMT-A3: update-orm inserts regions 16 / 17 a unit lacks; only those whole blocks are not an outside change }
  Check('G12 inserted regions 16 / 17 are not an outside change', OutsideRegions(vA) =
    OutsideRegions(WithoutInsertedRegions(vA, 'x'#13#10 + Region('16', 'd'#13#10) + Region('1', 'a b'#13#10) + Region('17', 'e'#13#10))));
  Check('G13 inserted region 16 plus an outside byte is an outside change', OutsideRegions(vA) <>
    OutsideRegions(WithoutInsertedRegions(vA, 'y'#13#10 + Region('16', 'd'#13#10) + Region('1', 'a b'#13#10))));
  Check('G14 a region 16 the old text has stays part of the comparison', WithoutInsertedRegions(Region('16', 'd'#13#10),
    Region('16', 'e'#13#10)) = Region('16', 'e'#13#10));
  { 1.66 ORMT2-A: update-orm inserts regions 18 / 19 and names uMicBinaryStream in the interface uses clause }
  WithUses := 'uses'#13#10'  A, B;'#13#10 + vA;
  Check('G15 inserted regions 18 / 19 and the added uMicBinaryStream are not an outside change', OutsideRegions(WithUses) =
    OutsideRegions(WithoutInsertedRegions(WithUses, 'uses'#13#10'  A, B, uMicBinaryStream;'#13#10'x'#13#10 + Region('18', 'd'#13#10) +
    Region('1', 'a b'#13#10) + Region('19', 'e'#13#10))));
  Check('G16 another added unit is an outside change', OutsideRegions(WithUses) <>
    OutsideRegions(WithoutInsertedRegions(WithUses, 'uses'#13#10'  A, B, Other;'#13#10 + vA)));
  Check('G3 blank-only difference = level 1', (DifferingRegions(vA, 'x'#13#10 + Region('1', 'ab'#13#10), vLevel, vDel) = '') and (vLevel = 1), IntToStr(vLevel));
  Check('G4 case-only difference = level 2', (DifferingRegions(vA, 'x'#13#10 + Region('1', 'A B'#13#10), vLevel, vDel) = '') and (vLevel = 2), IntToStr(vLevel));
  Check('G5 real difference = level 4 with the id', (DifferingRegions(vA, 'x'#13#10 + Region('1', 'c'#13#10), vLevel, vDel) = '1') and (vLevel = LEVEL_DIFFERENT), IntToStr(vLevel));
  { deliberate drift: exactly the named change passes, the same change plus anything else does not }
  vNew := '      var LSource:= TmcT(Source);'#13#10'      Self.fA   := LSource.A   ;'#13#10;
  Check('G7 region 4 deliberate form', (DifferingRegions(Region('4', 'fA:=A;'#13#10), Region('4', vNew), vLevel, vDel) = '') and
    (vLevel = LEVEL_DELIBERATE) and (vDel = '4'), vDel);
  Check('G8 region 4 with another column is DIFFERENT', (DifferingRegions(Region('4', 'fB:=B;'#13#10), Region('4', vNew), vLevel, vDel) = '4') and (vLevel = LEVEL_DIFFERENT), vDel);
  Check('G9 the same text in another region is DIFFERENT', (DifferingRegions(Region('5', 'fA:=A;'#13#10), Region('5', vNew), vLevel, vDel) = '5') and (vLevel = LEVEL_DIFFERENT), vDel);
  Check('G10 a hand-written summary in the unit is DIFFERENT', (DifferingRegions(Region('2', '/// <summary>'#13#10'/// Mine'#13#10'/// </summary>'#13#10),
    Region('2', '/// <summary>'#13#10'/// Column T.A.'#13#10'/// </summary>'#13#10), vLevel, vDel) = '2') and (vLevel = LEVEL_DIFFERENT), vDel);
  Check('G11 a lost column is DIFFERENT', (DifferingRegions(Region('6', 'A:=fA;'#13#10'B:=fB;'#13#10),
    Region('6', '      var LDest:= TmcT(Dest);'#13#10'      LDest.A   := Self.fA   ;'#13#10), vLevel, vDel) = '6') and (vLevel = LEVEL_DIFFERENT), vDel);
  Check('G6 identical = level 0', (DifferingRegions(vA, vA, vLevel, vDel) = '') and (vLevel = 0), IntToStr(vLevel));
end;

function RunGolden(const pRepo, pObjects, pServer, pClient, pReport: string): Integer;
const
  LEVEL_NAME: array [0 .. LEVEL_DIFFERENT] of string = ('BYTE-IDENTICAL', 'SAME-IGNORING-BLANKS',
    'SAME-IGNORING-BLANKS-AND-CASE', 'DELIBERATE-DRIFT', 'DIFFERENT');
var
  vConn: TFDConnection;
  vPlan: TArray<TOrmFileChange>;
  vSkipped, vOut: TStringList;
  C: TOrmFileChange;
  vLevel, vOutsideBad: Integer;
  vCounts: array [0 .. LEVEL_DIFFERENT] of Integer;
  vIds, vNoRegion, vDeliberate: string;
begin
  FillChar(vCounts, SizeOf(vCounts), 0);
  vOutsideBad := 0;
  vConn := OpenRepository(pRepo, True);
  vSkipped := TStringList.Create;
  vOut := TStringList.Create;
  try
    vPlan := PlanUpdateOrm(vConn, pObjects, pServer, pClient, [], vSkipped);
    for C in vPlan do
    begin
      vIds := DifferingRegions(C.OldText, C.NewText, vLevel, vDeliberate);
      Inc(vCounts[vLevel]);
      vNoRegion := '';
      if OutsideRegions(C.OldText) <> OutsideRegions(WithoutInsertedRegions(C.OldText, C.NewText)) then
      begin
        Inc(vOutsideBad);
        vNoRegion := ' OUTSIDE-CHANGED';
      end;
      if not C.OldText.Contains('DB-RAD') then
        vNoRegion := vNoRegion + ' NO-REGIONS';
      vOut.Add(Format('UNIT %s %s%s%s%s', [ExtractFileName(C.FileName), LEVEL_NAME[vLevel],
        if vIds <> '' then ' regions=' + vIds else '', vNoRegion,
        if vDeliberate <> '' then ' deliberate=' + vDeliberate else '']));
    end;
    { regenerate INTO the folders given (the runner passes a COPY of ORM3) for side-by-side diffs }
    ApplyOrmChanges(vPlan, False);
    for vIds in vSkipped do
      vOut.Add('SKIPPED ' + vIds);
    vOut.Add(Format('GOLDEN units=%d byte_identical=%d same_ignoring_blanks=%d same_ignoring_blanks_and_case=%d deliberate=%d different=%d outside_changed=%d skipped=%d',
      [Length(vPlan), vCounts[0], vCounts[1], vCounts[2], vCounts[LEVEL_DELIBERATE], vCounts[LEVEL_DIFFERENT], vOutsideBad, vSkipped.Count]));
    vOut.SaveToFile(pReport, TEncoding.ASCII);
    Writeln(vOut[vOut.Count - 1]);
    Result := if vOutsideBad = 0 then 0 else 1;
  finally
    vOut.Free;
    vSkipped.Free;
    vConn.Free;
  end;
end;

{ ---- fixture for tests\fieldrepo\ormgen (DLT.T170at.FieldrepoOrmgenRun) ---- }

{ The Assign / AssignTo header TableTools wrote around regions 4 and 6, put back into a freshly
  generated unit: the region text must also be right under it. }
function WithOldHeaders(const pText, pIdent: string): string;
begin
  Result := pText.Replace(
    '  if Source is not Tmc' + pIdent + ' then'#13#10'    inherited'#13#10'  else'#13#10'  begin'#13#10,
    '  if not (Source is Tmc' + pIdent + ') then'#13#10'    inherited'#13#10'  else'#13#10'    with Source as Tmc' + pIdent + ' do'#13#10'    begin'#13#10);
  Result := Result.Replace(
    '  if Dest is not Tmc' + pIdent + ' then'#13#10'    inherited'#13#10'  else'#13#10'  begin'#13#10,
    '  if not (Dest is Tmc' + pIdent + ') then'#13#10'    inherited'#13#10'  else'#13#10'    with Dest as Tmc' + pIdent + ' do'#13#10'    begin'#13#10);
end;

{ a unit without the summaries of the Assign declarations: they are written since 1.71 and only into a new unit }
function WithoutAssignDocs(const pText: string): string;
begin
  Result := TRegEx.Replace(pText, '[ ]*/// <summary>Copies every column [^\r\n]*\r\n([ ]*/// <param[^\r\n]*\r\n)?', '');
end;

{ the AssignI form of the units written before 1.54 (the reverse of UpgradeOrmAssignPair) }
function WithLegacyAssignI(const pText, pIdent: string): string;
begin
  Result := WithoutAssignDocs(pText);
  Result := Result.Replace('procedure Assign(const IValue: Imc' + pIdent + ');', 'procedure AssignI(const IValue: Imc' + pIdent + ');');
  Result := Result.Replace('procedure Assign(Source: TPersistent); overload; override;', 'procedure Assign(Source: TPersistent); override;');
  Result := Result.Replace('  public'#13#10'     procedure Assign(const Value: Imc' + pIdent + '); reintroduce; overload;'#13#10'  published'#13#10, '     procedure AssignI(const Value: Imc' + pIdent + ');'#13#10);
  Result := Result.Replace('procedure Tmc' + pIdent + '.Assign(const Value: Imc' + pIdent + ');', 'procedure Tmc' + pIdent + '.AssignI(const Value: Imc' + pIdent + ');');
end;

procedure AddFixtureTables(pRepo: TFDConnection);
begin
  AddRow(pRepo, 'ORMFIX', 'ID', 'Int64', 'AsLargeInt', True, 'GEN_ORMFIX_ID', False, '', False, 1, 'Summary here', '0');
  AddRow(pRepo, 'ORMFIX', 'NAME', 'string', 'AsString', False, '', False, '', False, 1, 'Summary here', '''N/A''');
  AddRow(pRepo, 'ORMFIX', 'ACTIVE', 'Boolean', 'AsBoolean', False, '', False, '', False, 1, 'Summary here', 'FALSE');
  AddRow(pRepo, 'ORMFIX', 'AMOUNT', 'double', 'AsFloat', False, '');
  AddRow(pRepo, 'ORMFIX', 'QTY', 'integer', 'AsInteger', False, '');
  AddRow(pRepo, 'ORMFIX', 'SMALLN', 'smallint', 'AsInteger', False, '');
  AddRow(pRepo, 'ORMFIX', 'FLAG8', 'Byte', 'AsByte', False, '');
  AddRow(pRepo, 'ORMFIX', 'STATUS', 'TOrderStatus', 'AsByte', False, '', True, 'TOrderStatus');
  AddRow(pRepo, 'ORMFIX', 'STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp', False, '');
  AddRow(pRepo, 'ORMFIX', 'WHENAT', 'TDateTime', 'AsDateTime', False, '', False, '', False, 1, '', '''01/01/2020''');
  AddRow(pRepo, 'ORMFIX', 'RAW', 'TBytes', 'AsBytes', False, '');
  AddRow(pRepo, 'ORMFIX', 'MEMO', 'TStringList', 'AsString', False, '', False, '', False, 1, 'Free text of the row');
  AddRow(pRepo, 'ORMFIX', 'PIC', 'TPicture', 'AsBlob', False, '');
  AddRow(pRepo, 'ORMFIX', 'STRM', 'TABZMemoryStream', 'AsBlob', False, '');
  AddRow(pRepo, 'ORMFIX', 'BCD', 'TBcd', 'AsBCD', False, '');
  AddRow(pRepo, 'ORMFIX', 'CALCF', 'string', 'AsString', False, '', False, '', True);
  AddRow(pRepo, 'ORMFIX', 'INTERNALF', 'string', 'AsString', False, '', False, '', False, 2);
  AddRow(pRepo, 'PLAINFIX', 'CODE', 'string', 'AsString', True, '');
  AddRow(pRepo, 'PLAINFIX', 'LINE_NO', 'integer', 'AsInteger', True, '');
  AddRow(pRepo, 'EMPTYFIX', 'ONLYCALC', 'string', 'AsString', False, '', False, '', True);
end;

{ <dir>\new = the units as generated; <dir>\old = the same units with the old 'with' headers }
{ v158 ORMGEN S1: a unit as the generator wrote it before v2 -- the TableTools parameter names
  (Obj / Source / Dest / IValue / ThreadStorage) -- with its region markers re-stamped, the form the
  ORM3 units have; update-orm and upgrade-orm-headers keep those names }
function WithLegacyNames(const pText: string): string;
const
  NAMES: array [0 .. 8] of array [0 .. 1] of string = (('pObj', 'Obj'), ('pSource', 'Source'), ('pDest', 'Dest'),
    ('pValue', 'IValue'), ('pThreadStorage', 'ThreadStorage'), ('FQryLoad.RecordCount', 'qryLoad.RecordCount'),
    ('FQryLoad', 'QRYLoad'), ('FQrySave', 'QRYSave'), ('FCmdNextID', 'CmdNextID'));
var
  Lines: TStringList;
  I: Integer;
begin
  Result := pText;
  for I := Low(NAMES) to High(NAMES) do
    { v159 ORMGEN2 S4: a thin service unit declares no field -- its base class has only the v2 field names }
    if (I < 5) or not TRegEx.IsMatch(pText, '(TMicServerDataService|TMicClientDataService)<') then
      Result := TRegEx.Replace(Result, '(?<![.\w])' + NAMES[I][0] + '\b', NAMES[I][1]);
  Lines := TStringList.Create;
  try
    Lines.Text := Result;
    Result := OrmPlanFile(TPath.Combine(GDir, 'no-such-unit.pas'), Lines).NewText;
  finally
    Lines.Free;
  end;
end;

{ v158 ORMGEN S7: one GUID per generated interface (FixedGuid with a counter in the last byte), so the
  fixture's units are as distinct as a real gen-orm run and duplicate-interface-guid stays 0 }
var
  GFixtureGuids: Byte = 0;

function NextFixtureGuid: TGUID;
begin
  Result := FixedGuid;
  Inc(GFixtureGuids);
  Result.D4[7] := GFixtureGuids;
end;

function RunEmitFixture(const pDir: string): Integer;
const
  ORM_TABLES: array [0 .. 2] of string = ('ORMFIX', 'PLAINFIX', 'EMPTYFIX');
var
  vConn: TFDConnection;
  vNew, vOld, vFile, vText: string;
  vSkipped: TStringList;
begin
  vNew := TPath.Combine(pDir, 'new');
  vOld := TPath.Combine(pDir, 'old');
  ForceDirectories(vNew);
  ForceDirectories(vOld);
  ForceDirectories(TPath.Combine(pDir, 'legacy'));
  ForceDirectories(TPath.Combine(pDir, 'upgraded'));
  TDirectory.CreateDirectory(TPath.Combine(pDir, 'named'));
  GDir := pDir;
  vFile := TPath.Combine(pDir, 'fixture.dlrepo');
  if TFile.Exists(vFile) then
    TFile.Delete(vFile);
  CreateRepository(vFile);
  vConn := OpenRepository(vFile, False);
  try
    AddFixtureTables(vConn);
    ApplyOrmChanges(PlanGenOrm(vConn, vNew, [ORM_TABLES[0], ORM_TABLES[1], ORM_TABLES[2]], NextFixtureGuid), False);
    ApplyOrmChanges(PlanGenDataService(vConn, vNew, vNew, [ORM_TABLES[0], ORM_TABLES[1]]), False);
  finally
    vConn.Free;
  end;
  for vFile in TDirectory.GetFiles(vNew, '*.pas') do
  begin
    { named = the unit with the pre-v2 parameter names: what upgrade-orm-headers must give back. An existing unit gets
      no Assign summaries (1.71), so named has none; the converted i unit reads 'const pValue' (2.3) }
    vText := WithLegacyNames(TFile.ReadAllText(vFile));
    TFile.WriteAllText(TPath.Combine(pDir, 'named\' + ExtractFileName(vFile)),
      WithoutAssignDocs(vText).Replace('procedure Assign(const IValue: Imc', 'procedure Assign(const pValue: Imc'), TEncoding.ASCII);
    vText := WithOldHeaders(vText, TPath.GetFileNameWithoutExtension(vFile).Substring(1));
    TFile.WriteAllText(TPath.Combine(vOld, ExtractFileName(vFile)), vText, TEncoding.ASCII);
    { legacy = old headers + AssignI, then update-orm over it: regions regenerate under the old headers }
    vText := WithLegacyAssignI(vText, TPath.GetFileNameWithoutExtension(vFile).Substring(1));
    TFile.WriteAllText(TPath.Combine(pDir, 'legacy\' + ExtractFileName(vFile)), vText, TEncoding.ASCII);
  end;
  vConn := OpenRepository(TPath.Combine(pDir, 'fixture.dlrepo'), False);
  try
    vSkipped := TStringList.Create;
    try
      ApplyOrmChanges(PlanUpdateOrm(vConn, TPath.Combine(pDir, 'legacy'), '', '', [ORM_TABLES[0], ORM_TABLES[1], ORM_TABLES[2]], vSkipped), False);
      if vSkipped.Count > 0 then
        Writeln('LEGACY SKIPPED ', vSkipped.Text);
      { upgraded = legacy + repo upgrade-orm-headers: must equal named\ (the units as generated, pre-v2 names), byte for byte }
      for vFile in TDirectory.GetFiles(TPath.Combine(pDir, 'legacy'), '*.pas') do
        TFile.Copy(vFile, TPath.Combine(pDir, 'upgraded\' + ExtractFileName(vFile)), True);
      vSkipped.Clear;
      ApplyOrmChanges(PlanUpgradeOrmHeaders(vConn, TPath.Combine(pDir, 'upgraded'), [ORM_TABLES[0], ORM_TABLES[1], ORM_TABLES[2]], vSkipped), False);
      if vSkipped.Count > 0 then
        Writeln('UPGRADE SKIPPED ', vSkipped.Text);
    finally
      vSkipped.Free;
    end;
  finally
    vConn.Free;
  end;
  Writeln('EMITTED ', Length(TDirectory.GetFiles(vNew, '*.pas')));
  Result := 0;
end;

{ v158 ORMGEN S1 (docs\superpowers\specs\2026-11-29-ormgen-v2-lint-clean-design.md): fresh units use
  pName parameters and carry no inline-unit dl:ok marker; update-orm writes the parameter name the
  unit's own header declares (the legacy name when there is no header), so old units still compile. }
function NamesWord(const pText, pName: string): Boolean;
begin
  Result := TRegEx.IsMatch(pText, '(?<![.\w])' + pName + '\b');
end;

procedure TestV2Names(pRepo: TFDConnection);
var
  Gen: TOrmGenerator;
  IntfLines, PasLines: TStringList;
  UnitText: string;
  RegionCount: Integer;
begin
  Gen := TOrmGenerator.Create(pRepo);
  IntfLines := TStringList.Create;
  PasLines := TStringList.Create;
  try
    Gen.GuidProvider := FixedGuid;
    Gen.FatServices := True; { v159 ORMGEN2 S4: N3 / N5 pin the pre-1.59 service units update-orm still serves }
    Gen.GenerateNewTableObject('ORDERS', IntfLines, PasLines);
    UnitText := PasLines.Text;
    Check('N1 fresh u unit: AssignTo(pDest) / Assign(pSource), region 6 casts pDest',
      UnitText.Contains('procedure AssignTo(pDest: TPersistent); override;') and
      UnitText.Contains('procedure TmcORDERS.Assign(pSource: TPersistent);') and
      UnitText.Contains('var LDest: TmcORDERS:= TmcORDERS(pDest);') and not NamesWord(UnitText, 'Dest') and not NamesWord(UnitText, 'Source'), UnitText);
    Check('N2 fresh i unit: Assign(const pValue)', IntfLines.Text.Contains('procedure Assign(const pValue: ImcORDERS);') and
      not NamesWord(IntfLines.Text, 'IValue'), IntfLines.Text);
    PasLines.Clear;
    Gen.GenerateNewServerObject('ORDERS', PasLines);
    UnitText := PasLines.Text;
    Check('N3 fresh _SERVER: pThreadStorage / pObj, no Obj left',
      UnitText.Contains('constructor Create(const pThreadStorage: IThreadStorage;') and
      UnitText.Contains('function Load(const pObj: ImcORDERS): boolean;') and not NamesWord(UnitText, 'Obj'), UnitText);
    Check('N4 fresh _SERVER: no inline-unit review marker in the uses list', not UnitText.Contains('dl:ok unused-unit-in-uses'), UnitText);
    PasLines.Clear;
    Gen.GenerateNewClientObject('ORDERS', PasLines);
    Check('N5 fresh _CLIENT: pObj, no Obj left', PasLines.Text.Contains('function Load(const pObj: ImcORDERS): Boolean;') and
      not NamesWord(PasLines.Text, 'Obj'), PasLines.Text);
    UnitText := Gen.UpdateRegions('procedure TmcORDERS.AssignTo(Dest: TPersistent);'#13#10 + Region('6', ''), 'ORDERS', False, RegionCount);
    Check('N6 update-orm, legacy header: region 6 keeps Dest', RegionBody(UnitText, '6').Contains('TmcORDERS(Dest);'), UnitText);
    UnitText := Gen.UpdateRegions('procedure TmcORDERS.AssignTo(pDest: TPersistent);'#13#10 + Region('6', ''), 'ORDERS', False, RegionCount);
    Check('N7 update-orm, v2 header: region 6 casts pDest', RegionBody(UnitText, '6').Contains('TmcORDERS(pDest);'), UnitText);
    UnitText := Gen.UpdateRegions(Region('6', ''), 'ORDERS', False, RegionCount);
    Check('N8 update-orm, no header: the legacy name', RegionBody(UnitText, '6').Contains('TmcORDERS(Dest);'), UnitText);
    UnitText := Gen.UpdateRegions('function TDataService_ORDERS_SERVER.Save(const pObj: ImcORDERS): boolean;'#13#10 + Region('9', ''),
      'ORDERS', False, RegionCount);
    Check('N9 update-orm, v2 _SERVER header: region 9 uses pObj', RegionBody(UnitText, '9').Contains('pObj.ID') and
      not NamesWord(RegionBody(UnitText, '9'), 'Obj'), UnitText);
    UnitText := Gen.UpdateRegions('function TDataService_ORDERS_SERVER.Save(const Obj: ImcORDERS): boolean;'#13#10 + Region('9', ''),
      'ORDERS', False, RegionCount);
    Check('N10 update-orm, legacy _SERVER header: region 9 keeps Obj', RegionBody(UnitText, '9').Contains('Obj.ID') and
      not RegionBody(UnitText, '9').Contains('pObj'), UnitText);
  finally
    PasLines.Free;
    IntfLines.Free;
    Gen.Free;
  end;
end;

{ v158 ORMGEN S2: the _SERVER fields are FQryLoad / FQrySave / FCmdNextID in a fresh unit; update-orm
  keeps the names the unit declares; the client's pipe command cmdNextID is not the field }
procedure TestV2Fields(pRepo: TFDConnection);
var
  Gen: TOrmGenerator;
  PasLines: TStringList;
  UnitText: string;
  RegionCount: Integer;
begin
  Gen := TOrmGenerator.Create(pRepo);
  PasLines := TStringList.Create;
  try
    Gen.FatServices := True; { v159 ORMGEN2 S4: F1 / F2 pin the pre-1.59 service units }
    Gen.GenerateNewServerObject('ORDERS', PasLines);
    UnitText := PasLines.Text;
    Check('F1 fresh _SERVER: FQryLoad / FQrySave / FCmdNextID, no old field name left',
      TRegEx.IsMatch(UnitText, '(?m)^\s*FQryLoad\s*:\s*TFDQuery;') and TRegEx.IsMatch(UnitText, '(?m)^\s*FQrySave\s*:\s*TFDCommand;') and
      TRegEx.IsMatch(UnitText, '(?m)^\s*FCmdNextID\s*:\s*TFDCommand;') and
      not TRegEx.IsMatch(UnitText, '(?i)(?<![.\w])(QRYLoad|QRYSave|CmdNextID)\b'), UnitText);
    PasLines.Clear;
    Gen.GenerateNewClientObject('ORDERS', PasLines);
    Check('F2 fresh _CLIENT: the pipe command cmdNextID is kept', PasLines.Text.Contains('ExecuteCommand(cmdNextID,') and
      not PasLines.Text.Contains('FCmdNextID'), PasLines.Text);
    UnitText := Gen.UpdateRegions('    QRYLoad       : TFDQuery;'#13#10 + Region('8A', ''), 'ORDERS', False, RegionCount);
    Check('F3 update-orm, legacy field: region 8A keeps QRYLoad', RegionBody(UnitText, '8A').Contains('QRYLoad.SQL.Add(') and
      not RegionBody(UnitText, '8A').Contains('FQryLoad'), UnitText);
    UnitText := Gen.UpdateRegions('    FQryLoad: TFDQuery;'#13#10 + Region('8A', ''), 'ORDERS', False, RegionCount);
    Check('F4 update-orm, v2 field: region 8A uses FQryLoad', RegionBody(UnitText, '8A').Contains('FQryLoad.SQL.Add(') and
      not TRegEx.IsMatch(RegionBody(UnitText, '8A'), '(?i)(?<![.\w])QRYLoad\b'), UnitText);
  finally
    PasLines.Free;
    Gen.Free;
  end;
end;

{ v170 ORMGENLINT: True when the line carries a generator review marker for pRule whose hash is the one the
  lint checker computes for that line (TReviewMarkers.HashLine; the trailing comment is not part of the hash) }
function HasGenMarker(const pLine, pRule: string): Boolean;  // dl:ok dpr-declares-routine@b75e -- REVIEWED 2026-12-18 v170 ORMGENLINT: OrmGenTests is one console program whose 61 test routines all live in the .dpr (the file's convention); a test helper beside them
var
  M: TMatch;
begin
  M := TRegEx.Match(pLine, '^(.*?)\s*// dl:ok ' + pRule + '@([0-9a-f]{4}) -- REVIEWED \d{4}-\d{2}-\d{2} by the drag-lint ORM generator');
  Result := M.Success and (M.Groups[2].Value = TReviewMarkers.HashLine(M.Groups[1].Value));
end;

{ v170 ORMGENLINT: the line of pText that matches pPattern, '' when none does }
function LineMatching(const pText, pPattern: string): string;  // dl:ok dpr-declares-routine@9c89 -- REVIEWED 2026-12-18 v170 ORMGENLINT: OrmGenTests is one console program whose 61 test routines all live in the .dpr (the file's convention); a test helper beside them
var
  Line: string;
begin
  Result := '';
  for Line in OrmSplitLines(pText) do
    if TRegEx.IsMatch(Line, pPattern) then
      Exit(Line);
end;

{ v170 ORMGENLINT: the two hints / notes the generated u unit could not avoid by its shape are reviewed IN the template:
  component-palette-icon on RegisterComponents (moved to uMicOrmRegister by v170 REGSPLIT) and rtti-unavailable (info,
  covered by hand) on a published record column that regions 16 / 17 stream. Control: with no regions 16 / 17 the record
  is NOT covered, the rule warns, and no marker may hide that }
procedure TestGenLintMarkers(pRepo: TFDConnection);  // dl:ok dpr-declares-routine@b25e -- REVIEWED 2026-12-18 v170 ORMGENLINT: OrmGenTests is one console program whose 61 test routines all live in the .dpr (the file's convention); a test helper beside them
var
  Gen: TOrmGenerator;
  IntfLines, PasLines: TStringList;
  Body: string;
  RegionCount: Integer;
begin
  AddRow(pRepo, 'RECMK', 'ID', 'Int64', 'AsLargeInt', True, '');
  AddRow(pRepo, 'RECMK', 'AMT', 'TBcd', 'AsBCD', False, '');
  AddRow(pRepo, 'RECMK', 'STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp', False, '');
  AddRow(pRepo, 'RECMK', 'NAME', 'string', 'AsString', False, '');
  Gen := TOrmGenerator.Create(pRepo);
  IntfLines := TStringList.Create;
  PasLines := TStringList.Create;
  try
    Gen.GuidProvider := FixedGuid;
    Gen.GenerateNewTableObject('RECMK', IntfLines, PasLines);
    Body := PasLines.Text;
    { v170 REGSPLIT: the u unit is a runtime unit and registers nothing; the one palette review sits in uMicOrmRegister (RS3) }
    Check('GM1 fresh u unit: no RegisterComponents and no component-palette-icon marker (v170 REGSPLIT)',
      (LineMatching(Body, 'RegisterComponents\(') = '') and not Body.Contains('component-palette-icon'), LineMatching(Body, 'RegisterComponents\('));
    { v240 ORMGEN24 (owner Q1): rtti-unavailable is silent under DefineProperties, so the generator writes no marker }
    Check('GM2 fresh u unit: no published record column carries an rtti-unavailable marker (v240)',
      not LineMatching(Body, '^\s*property AMT\b').Contains('dl:ok') and
      not LineMatching(Body, '^\s*property STAMP\b').Contains('dl:ok'), LineMatching(Body, '^\s*property AMT\b'));
    Check('GM3 fresh u unit: no marker on a column that is not a record',
      not LineMatching(Body, '^\s*property NAME\b').Contains('dl:ok') and not LineMatching(Body, '^\s*property ID\b').Contains('dl:ok'),
      LineMatching(Body, '^\s*property NAME\b'));
    Check('GM4 fresh i unit: no rtti-unavailable marker (an interface property is not streamed)',
      not IntfLines.Text.Contains('dl:ok rtti-unavailable'), LineMatching(IntfLines.Text, '^\s*property AMT\b'));
    Body := RegionBody(Gen.UpdateRegions(Region('2', '') + Region('16', '') + Region('17', ''), 'RECMK', False, RegionCount), '2');
    Check('GM5 update-orm region 2 with regions 16 / 17: no rtti-unavailable marker on the record columns (v240)',
      not LineMatching(Body, '^\s*property AMT\b').Contains('dl:ok') and
      not LineMatching(Body, '^\s*property STAMP\b').Contains('dl:ok'), Body);
    Check('GM7 LegacyForm 2 drops the marker (golden: DELIBERATE-DRIFT, not DIFFERENT)', not LegacyForm('2', Body).Contains('dl:ok') and
      LegacyForm('2', Body).Contains(' write SetAMT;'), LegacyForm('2', Body));
    Body := RegionBody(Gen.UpdateRegions(Region('2', ''), 'RECMK', False, RegionCount), '2');
    Check('GM6 control: region 2 alone (no 16 / 17, the record is not streamed by hand): no marker hides the warning',
      not Body.Contains('dl:ok rtti-unavailable') and (LineMatching(Body, '^\s*property AMT\b') <> ''), Body);
  finally
    PasLines.Free;
    IntfLines.Free;
    Gen.Free;
    pRepo.ExecSQL('DELETE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''RECMK''');
  end;
end;

{ v220 SCHEMANUM2: a NUMERIC / DECIMAL column (Firebird types 7 / 8 / 16 with sub_type 1 / 2) is seeded through
  FbTypes.FindEntry as TBCD / AsBCD, and gen-orm then writes the BCD forms for it: the TBCD field, the
  AsFMTBCD save line, the NullBcd default, the Data.FmtBcd unit and the WriteBcd / ReadBcd stream pair }
procedure TestNumericColumn(pRepo: TFDConnection);  // dl:ok dpr-declares-routine@a1f0 -- REVIEWED 2026-12-21 v220 SCHEMANUM2: OrmGenTests is one console program whose test routines all live in the .dpr (the file's convention); a test beside them
var
  Gen: TOrmGenerator;
  IntfLines, PasLines: TStringList;
  Body: string;
  Accessor, VarType: string;
  Reg9: string;
  RegionCount: Integer;
  RowOk: Boolean;
begin
  RowOk:= TryFbFieldAccessor(16, 1, Accessor) and TryFbFieldVarType(16, 1, 0, VarType);
  Check('NU1 INT64 / NUMERIC is TBCD / AsBCD', RowOk and (Accessor = 'AsBCD') and SameText(VarType, 'TBCD'), Accessor + ' ' + VarType);
  if not RowOk then
    Exit;
  AddRow(pRepo, 'NUMFIX', 'ID', 'Int64', 'AsLargeInt', True, '');
  AddRow(pRepo, 'NUMFIX', 'PRICE', VarType, Accessor, False, '');
  Gen:= TOrmGenerator.Create(pRepo);
  IntfLines:= TStringList.Create;
  PasLines:= TStringList.Create;
  try
    Gen.GuidProvider:= FixedGuid;
    Gen.GenerateNewTableObject('NUMFIX', IntfLines, PasLines);
    Body:= PasLines.Text;
    Check('NU2 field and property are declared TBCD', TRegEx.IsMatch(Body, '(?i)\bfPRICE\s*:\s*TBCD\s*;') and TRegEx.IsMatch(Body, '(?i)property PRICE\s*:\s*TBCD'), LineMatching(Body, '(?i)PRICE'));
    Reg9:= RegionBody(Gen.UpdateRegions(Region('9', ''), 'NUMFIX', False, RegionCount), '9');
    Check('NU3 region 9 save binds AsFMTBCD (not .Value / AsBCD)', Reg9.Contains('QRYSave.Params[1].AsFMTBCD:= Obj.PRICE ;'), Reg9);
    Check('NU4 default is NullBcd', TRegEx.IsMatch(Body, '(?i)fPRICE\s*:=\s*NullBcd;'), LineMatching(Body, '(?i)fPRICE\s*:='));
    Check('NU5 Data.FmtBcd is in uses', Body.Contains('Data.FmtBcd'), LineMatching(Body, '^uses'));
    Check('NU6 stream pair uses StreamOut / StreamIn on the field', Body.Contains('StreamOut(Result, AStream, fPRICE);') and Body.Contains('StreamIn(Result, AStream, fPRICE);'), LineMatching(Body, '(?i)fPRICE'));
  finally
    PasLines.Free;
    IntfLines.Free;
    Gen.Free;
    pRepo.ExecSQL('DELETE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''NUMFIX''');
  end;
end;

{ v170 REGSPLIT (owner 2026-12-06, ORMGEN8): the ORM units are runtime units, linked statically into CLIENT and SERVER, and
  carry no Register. gen-orm plans ONE design-time unit uMicOrmRegister.PAS whose Register puts every Tmc<T> of the code
  folder on the palette, and the design-only package dclMicOrm.dpk that contains it and the ORM units (no runtime
  package exists to require). A unit that still registers itself is contained but never registered twice. }
procedure TestDesignTimeSplit;  // dl:ok dpr-declares-routine@f0a9 -- REVIEWED 2026-12-18 v170 REGSPLIT: OrmGenTests is one console program whose test routines all live in the .dpr (the file's convention); a test beside them
const
  REG_FILE = 'uMicOrmRegister.PAS';
  DPK_FILE = 'dclMicOrm.dpk';
  WIDE_UNITS = 60;
  LINE_MAX = 1020;
  { iRSA, uRSA, iRSB, uRSB, uMicStreamFields, then the design-time pair }
  PLAN_WITH_PAIR = 7;
var
  LConn: TFDConnection;
  LFile, LDir, LReg, LDpk, LLines: string;
  LPlan: TArray<TOrmFileChange>;
  LMarked, LLong: Integer;
  LAllIn: Boolean;

  function Planned(const pName: string): TOrmFileChange;
  begin
    Result := Default(TOrmFileChange);
    for var C: TOrmFileChange in LPlan do
      if SameText(ExtractFileName(C.FileName), pName) then
        Exit(C);
  end;

begin
  LFile := TPath.Combine(GDir, 'regsplit.dlrepo');
  if not DeleteFile(LFile) and TFile.Exists(LFile) then
    raise EInOutError.Create('cannot remove ' + LFile);
  CreateRepository(LFile);
  LConn := OpenRepository(LFile, False);
  try
    AddRow(LConn, 'RSA', 'ID', 'Int64', 'AsLargeInt', True, '');
    AddRow(LConn, 'RSB', 'ID', 'Int64', 'AsLargeInt', True, '');
    LDir := TPath.Combine(GDir, 'REGSPLIT');
    LPlan := PlanGenOrm(LConn, LDir, ['RSA', 'RSB'], FixedGuid);
    Check('RS1 a fresh u unit declares no Register and calls no RegisterComponents (a runtime unit)',
      (Planned('uRSA.PAS').NewText <> '') and not TRegEx.IsMatch(Planned('uRSA.PAS').NewText, '(?i)procedure\s+Register\s*;|RegisterComponents\('),
      Planned('uRSA.PAS').NewText);
    LReg := Planned(REG_FILE).NewText;
    Check('RS2 gen-orm plans the one registration unit: Register in the interface, both tables on one RegisterComponents line',
      LReg.StartsWith('unit uMicOrmRegister;') and TRegEx.IsMatch(LReg, '(?s)interface.*procedure Register;.*implementation') and
      (TRegEx.Matches(LReg, 'RegisterComponents\(').Count = 1) and
      LineMatching(LReg, 'RegisterComponents\(').Contains('RegisterComponents(''Micronite'', [TmcRSA, TmcRSB]);'), LReg);
    Check('RS3 the registration line carries the ONE component-palette-icon generator marker the checker verifies',
      HasGenMarker(LineMatching(LReg, 'RegisterComponents\('), 'component-palette-icon'), LineMatching(LReg, 'RegisterComponents\('));
    Check('RS4 the registration unit uses System.Classes and the u units of the classes it registers',
      TRegEx.IsMatch(LReg, '(?s)implementation\s+uses\s+System\.Classes,\s+uRSA,\s+uRSB;'), LReg);
    LDpk := Planned(DPK_FILE).NewText;
    Check('RS5 the design-only package contains the registration unit, the stream helper (v240) and the i / u units and requires no ORM runtime package',
      LDpk.StartsWith('package dclMicOrm;') and LDpk.Contains('{$DESIGNONLY}') and TRegEx.IsMatch(LDpk, '(?s)requires\s+rtl,\s+vcl,\s+dbrtl,\s+FireDACCommon,\s+FireDACCommonDriver,\s+FireDAC;') and
      LDpk.Contains('  uMicOrmRegister in ''uMicOrmRegister.PAS'','#13#10'  uMicStreamFields in ''uMicStreamFields.PAS'','#13#10'  iRSA in ''iRSA.PAS'','#13#10'  uRSA in ''uRSA.PAS'',') and
      LDpk.Contains('  uRSB in ''uRSB.PAS'';'#13#10#13#10'end.'), LDpk);
    Check('RS6 the pair is planned after the table units and the stream helper', (Length(LPlan) = PLAN_WITH_PAIR) and
      SameText(ExtractFileName(LPlan[PLAN_WITH_PAIR - 2].FileName), REG_FILE) and SameText(ExtractFileName(LPlan[PLAN_WITH_PAIR - 1].FileName), DPK_FILE), KindsOf(LPlan));
    ApplyOrmChanges(LPlan, False);
    LPlan := PlanGenOrm(LConn, LDir, ['RSB'], FixedGuid);
    Check('RS7 gen-orm over one table keeps the units already in the folder registered: the pair is unchanged',
      (Planned(REG_FILE).Kind = ockUnchanged) and (Planned(DPK_FILE).Kind = ockUnchanged) and
      Planned(REG_FILE).NewText.Contains('[TmcRSA, TmcRSB]'), KindsOf(LPlan) + Planned(REG_FILE).NewText);
    TFile.WriteAllText(TPath.Combine(LDir, 'uRSOLD.PAS'), 'unit uRSOLD;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10 +
      '  System.Classes;'#13#10#13#10'type'#13#10'  TmcRSOLD = class(TComponent)'#13#10'  end;'#13#10#13#10'procedure Register;' +
      #13#10#13#10'implementation'#13#10#13#10'procedure Register;'#13#10'begin'#13#10 +
      '  RegisterComponents(''Micronite'', [TmcRSOLD]);'#13#10'end;'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
    LPlan := PlanGenOrm(LConn, LDir, ['RSB'], FixedGuid);
    Check('RS8 a unit that still registers itself (generated before 1.70) is contained, never registered a second time',
      Planned(DPK_FILE).NewText.Contains('  uRSOLD in ''uRSOLD.PAS'';') and not Planned(REG_FILE).NewText.Contains('TmcRSOLD') and
      Planned(REG_FILE).NewText.Contains('[TmcRSA, TmcRSB]'), Planned(REG_FILE).NewText + Planned(DPK_FILE).NewText);
    TFile.Delete(TPath.Combine(LDir, 'uRSOLD.PAS'));
    for var I: Integer := 1 to WIDE_UNITS do
      TFile.WriteAllText(TPath.Combine(LDir, Format('uRSWIDE%.2d.PAS', [I])), Format('unit uRSWIDE%.2d;'#13#10#13#10'interface'#13#10 +
        #13#10'uses'#13#10'  System.Classes;'#13#10#13#10'type'#13#10'  TmcRSWIDE%.2d = class(TComponent)'#13#10'  end;'#13#10#13#10 +
        'implementation'#13#10#13#10'end.'#13#10, [I, I]), TEncoding.ASCII);
    LPlan := PlanGenOrm(LConn, LDir, ['RSB'], FixedGuid);
    LReg := Planned(REG_FILE).NewText;
    LMarked := 0;
    LLong := 0;
    LLines := '';
    for var Line: string in OrmSplitLines(LReg) do
    begin
      if Line.Length > LINE_MAX then
        Inc(LLong);
      if Line.Contains('RegisterComponents(') and HasGenMarker(Line, 'component-palette-icon') then
        Inc(LMarked);
      if Line.Contains('RegisterComponents(') then
        LLines := LLines + Line + #10;
    end;
    LAllIn := LReg.Contains('TmcRSWIDE01') and LReg.Contains('TmcRSWIDE60') and LReg.Contains('TmcRSA') and LReg.Contains('TmcRSB');
    Check('RS9 many units: every line stays within line-too-long (1020), each RegisterComponents line is reviewed, all registered',
      (LLong = 0) and (LMarked = TRegEx.Matches(LReg, 'RegisterComponents\(').Count) and (LMarked > 1) and LAllIn, LLines);
  finally
    LConn.Free;
  end;
end;

{ v158 ORMGEN S3: template bodies the lint rules accept -- one if-expression per key in regions 8 / 9,
  the row read inside try .. finally Close, FormatSettings on a date default, one Exit in a _CLIENT
  key check, SizeOf(Result) for the NextID payload; LegacyForm turns each back }
procedure TestV2Bodies(pRepo: TFDConnection);
var
  Gen: TOrmGenerator;
  Body: string;
  RegionCount: Integer;

  function RegionOf(const pId, pTable: string): string;
  begin
    Result := RegionBody(Gen.UpdateRegions(Region(pId, ''), pTable, False, RegionCount), pId);
  end;

begin
  Gen := TOrmGenerator.Create(pRepo);
  try
    Body := RegionOf('9', 'LINE$ITEM');
    Check('X1 region 9: STmp := if .. then .. else ..', Body.Contains('        STmp := if STmp <> '''' then STmp + '', ORDER_ID'' else ''ORDER_ID'';') and
      not Body.Contains('then STmp := STmp'), Body);
    Check('X1b LegacyForm 9 is the TableTools line', LegacyForm('9', Body).Contains('        if STmp <> '''' then STmp := STmp + '', ORDER_ID'' else STmp := ''ORDER_ID'';'));
    Body := RegionOf('8', 'LINE$ITEM');
    Check('X2 region 8: the row is read inside try .. finally QRYLoad.Close, only when there is one (1.65 A15)', Body.Contains('      QRYLoad.Open;'#13#10'      try'#13#10'        result:= not qryLoad.IsEmpty;'#13#10'        if result then'#13#10'        begin'#13#10) and
      Body.EndsWith('      finally'#13#10'        QRYLoad.Close;'#13#10'      end;'#13#10), Body);
    Check('X2b LegacyForm 8: no try, the read dedented', LegacyForm('8', Body).Contains('      QRYLoad.Open;'#13#10'      result:= qryLoad.RecordCount > 0;') and
      not LegacyForm('8', Body).Contains('finally'), LegacyForm('8', Body));
    AddRow(pRepo, 'DTDEF', 'ID', 'Int64', 'AsLargeInt', True, '');
    { a two-digit year: every other numeric date is an EncodeDate constant since 2.6 }
    AddRow(pRepo, 'DTDEF', 'WHENAT', 'TDateTime', 'AsDateTime', False, '', False, '', False, 1, '', '''01/01/20''');
    try
      Body := RegionOf('3', 'DTDEF');
      Check('X3 region 3: StrToDateTime with FormatSettings', Body.Contains('StrToDateTime(''01/01/20'', FormatSettings);'), Body);
      Check('X3b LegacyForm 3 drops it', LegacyForm('3', Body).Contains('StrToDateTime(''01/01/20'');'), LegacyForm('3', Body));
    finally
      pRepo.ExecSQL('DELETE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''DTDEF''');
    end;
    Body := RegionOf('CL-LOAD', 'LINE$ITEM');
    Check('X4 CL-LOAD: one KeyError chain, one Exit', Body.Contains('  var KeyError: string := '''';') and
      Body.Contains('    Log(mtError, ''LINE_ITEM.Load: '' + KeyError);') and (Body.IndexOf('Exit;') = Body.LastIndexOf('Exit;')), Body);
    Check('X4b LegacyForm CL-LOAD: one Exit per key', LegacyForm('CL-LOAD', Body) =
      '  if Obj.LINE_NO <= 0 then'#13#10'  begin'#13#10'    Log(mtError, ''LINE_ITEM.Load: LINE_NO must be > 0'');'#13#10'    Exit;'#13#10'  end;'#13#10 +
      '  if Obj.ORDER_ID <= 0 then'#13#10'  begin'#13#10'    Log(mtError, ''LINE_ITEM.Load: ORDER_ID must be > 0'');'#13#10'    Exit;'#13#10'  end;'#13#10, LegacyForm('CL-LOAD', Body));
    Body := RegionOf('CL-NEXTID', 'ORDERS');
    Check('X5 CL-NEXTID: SizeOf(Result), no literal 8', Body.Contains('(Length(RspPayload) = SizeOf(Result))'), Body);
    { 1.65 ORMT-A1 (E2b): a SMALLINT enumeration key KIND beside a byte enumeration STATUS }
    AddRow(pRepo, 'ENUMSI', 'KIND', 'TOrderKind', 'AsSmallInt', True, '', True, 'TOrderKind');
    AddRow(pRepo, 'ENUMSI', 'STATUS', 'TOrderStatus', 'AsByte', False, '', True, 'TOrderStatus');
    try
      Body := RegionOf('3', 'ENUMSI');
      Check('X6 region 3: each enumeration starts at Low(T)', Body.Contains(':= Low(TOrderKind);') and Body.Contains(':= Low(TOrderStatus);'), Body);
      Check('X6b LegacyForm 3 drops the Low(T) lines', not LegacyForm('3', Body).Contains('Low('), LegacyForm('3', Body));
      { 1.65 ORMT-A3: stored False only in a unit that has (or gets) regions 16 / 17 }
      Body := RegionBody(Gen.UpdateRegions(Region('2', '') + Region('16', '') + Region('17', ''), 'ENUMSI', False, RegionCount), '2');
      Check('X7 region 2: an enumeration property is stored False', Body.Contains(' write SetKIND stored False;'#13#10), Body);
      { 1.66 ORMT2-A: region 2 alone has no anchor for regions 18 / 19 either -- a second note, which never turns stored False off }
      Check('X7c region 2 alone (no 16 / 17, nowhere to put them): no stored False, a stream note',
        not RegionOf('2', 'ENUMSI').Contains('stored False') and (Length(Gen.StreamNotes) = 2) and
        Gen.StreamNotes[0].StartsWith('regions 16 / 17 not inserted') and Gen.StreamNotes[1].StartsWith('regions 18 / 19 not inserted'),
        RegionOf('2', 'ENUMSI') + string.Join(' | ', Gen.StreamNotes));
      Check('X7b LegacyForm 2 drops stored False', not LegacyForm('2', Body).Contains('stored False') and LegacyForm('2', Body).Contains(' write SetKIND;'#13#10), LegacyForm('2', Body));
      { 1.66 ORMT2-A: the seam ORMT2-C builds its per-table round-trip test on -- BinFields lists the columns in the order the
        generated BinWrite writes them, each with its wire form }
      var vBin: TArray<TOrmBinField> := Gen.BinFields;
      Check('X7d BinFields: the columns in wire order', (Length(vBin) = 2) and (vBin[0].Name = 'KIND') and (vBin[1].Name = 'STATUS'),
        IntToStr(Length(vBin)));
      Check('X7d2 BinFields: each enumeration is one byte, with its type', (Length(vBin) = 2) and (vBin[0].Kind = obkEnumByte) and
        (vBin[0].EnumType = 'TOrderKind') and (vBin[1].Kind = obkEnumByte) and (vBin[1].EnumType = 'TOrderStatus'), '');
      { 1.67 ORM167: the SERVER test generator binds the key by its stored column name }
      Check('X7h BinFields: Column = FIELD_NAME as stored, Key marks the key column only', (Length(vBin) = 2) and
        (vBin[0].Column = 'KIND') and vBin[0].Key and (vBin[1].Column = 'STATUS') and not vBin[1].Key, '');
      Check('X7e OrmBinKind: VAR_TYPE to wire form, letter case ignored', (OrmBinKind('Integer', False) = obkInt32) and
        (OrmBinKind('INT64', False) = obkInt64) and (OrmBinKind('TTime', False) = obkDateTime) and (OrmBinKind('TABZMemoryStream', False) = obkStream), '');
      Check('X7e2 OrmBinKind: ISENUM first, an unknown type stays unknown', (OrmBinKind('TPicture', False) = obkPicture) and
        (OrmBinKind('SmallInt', True) = obkEnumByte) and (OrmBinKind('Currency', False) = obkUnknown), '');
      Body := RegionOf('19', 'ENUMSI');
      Check('X7f region 19 of a SMALLINT enumeration key: still one byte on the Binary wire', Body.Contains('  AWriter.Write(fKIND.ToByte);') and
        Body.Contains('  fKIND  := AReader.ReadEnumByte<TOrderKind>(''KIND'');'), Body);
      { 1.67 ORMT3-ENUMREAD: BinRead reads an enumeration through the range-checked ORM3 reader, never TEnum.FromByte }
      Check('X7g region 19 reads every enumeration with ReadEnumByte<T>(''X''), no FromByte', not Body.Contains('FromByte') and
        Body.Contains('  fSTATUS:= AReader.ReadEnumByte<TOrderStatus>(''STATUS'');'), Body);
      Body := RegionOf('8', 'ENUMSI');
      Check('X8 region 8: the SMALLINT enumeration key is bound with ToInteger', Body.Contains('QRYLoad.ParamByName(''KIND'').AsSmallInt:= Obj.KIND.ToInteger ;'), Body);
      Check('X8b LegacyForm 8 binds it with ToByte', LegacyForm('8', Body).Contains('QRYLoad.ParamByName(''KIND'').AsSmallInt:= Obj.KIND.ToByte ;'), LegacyForm('8', Body));
      Body := RegionOf('9', 'ENUMSI');
      Check('X9 region 9: the SMALLINT enumeration is saved with ToInteger, the byte one with ToByte',
        Body.Contains('QRYSave.Params[0].AsSmallInt:= Obj.KIND.ToInteger ;') and Body.Contains('Set1Byte(QRYSave.Params[1], Obj.STATUS.ToByte);'), Body);
      Check('X9b LegacyForm 9 saves both as a byte', LegacyForm('9', Body).Contains('QRYSave.Params[0].AsByte:= Obj.KIND.ToByte ;'), LegacyForm('9', Body));
      { 1.65 ORMT-A2 (A16): the enumeration key is never tested -- not on load, not on save }
      Body := RegionOf('8', 'ENUMSI');
      Check('X10 region 8: no Ord(..) test on the enumeration key', not Body.Contains('Ord(') and not Body.Contains('STmp :='), Body);
      Check('X10c LegacyForm 8 puts the Ord(..) <= 0 test back', LegacyForm('8', Body).Contains('      if Ord(Obj.KIND) <= 0 then'#13#10 +
        '        if STmp <> '''' then STmp := STmp + '', KIND'' else STmp := ''KIND'';'), LegacyForm('8', Body));
      Body := RegionOf('9', 'ENUMSI');
      Check('X10b region 9: no "<= 0" test on the enumeration key', not Body.Contains('Obj.KIND <= 0'), Body);
    finally
      pRepo.ExecSQL('DELETE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''ENUMSI''');
    end;
    { 1.65 ORMT-A2 (Template spec 1.3 fold): LegacyForm / TemplateNeutral turn the new regions back, nothing more }
    AddRow(pRepo, 'TPLFIX', 'ID', 'Integer', 'AsInteger', True, '');
    AddRow(pRepo, 'TPLFIX', 'NOTES', 'TStringList', 'AsString', False, '');
    AddRow(pRepo, 'TPLFIX', 'RAW', 'TBytes', 'AsBytes', False, '');
    AddRow(pRepo, 'TPLFIX', 'PIC', 'TPicture', 'AsBlob', False, '');
    AddRow(pRepo, 'TPLFIX', 'STATUS', 'TOrderStatus', 'AsByte', False, '', True, 'TOrderStatus');
    AddRow(pRepo, 'TPLFIX', 'WHENAT', 'TDateTime', 'AsDateTime', False, '', False, '', False, 1, '', '''0:0:0''');
    try
      Body := RegionOf('7', 'TPLFIX');
      Check('X11 LegacyForm 7: owned setters and the TBytes setter take the value again', LegacyForm('7', Body).Contains('  fNOTES:= Value;') and
        LegacyForm('7', Body).Contains('  fRAW:= Value;') and LegacyForm('7', Body).Contains('  fPIC:= Value;') and
        not LegacyForm('7', Body).Contains('Assign') and not LegacyForm('7', Body).Contains('Copy('), LegacyForm('7', Body));
      Body := RegionOf('10', 'TPLFIX');
      Check('X12 LegacyForm 10: the bytes without a count', LegacyForm('10', Body).Contains('  Result:= Result and AStream.WriteB(fRAW);') and
        not LegacyForm('10', Body).Contains('Length('), LegacyForm('10', Body));
      Body := TemplateNeutral('11', LegacyForm('11', RegionOf('11', 'TPLFIX')));
      Check('X13 LegacyForm 11: fixed-size bytes, the list into the field, the enumeration through its setter',
        Body.Contains('AStream.Read(fRAW, N);') and Body.Contains('AStream.Read(fNOTES);') and Body.Contains('  STATUS:= TOrderStatus.FromByte(ByteTemp);') and
        not Body.Contains('RAWLen') and not Body.Contains('LNOTES'), Body);
      Check('X13b TemplateNeutral 11 writes the size of an old unit as N', TemplateNeutral('11', '  Result:= Result and AStream.Read(fRAW, 144);') =
        '  Result:= Result and AStream.Read(fRAW, N);');
      Check('FS7 LegacyForm maps the helper calls back to the 1.65 lines (golden compare)',
        (LegacyForm('10', '  StreamOut(Result, AStream, fC1.ToByte);'#13#10) = '  Result:= Result and AStream.WriteB(fC1.ToByte);'#13#10) and
        (LegacyForm('11', '    StreamIn(Result, AStream, LNOTES);'#13#10) = '    Result:= Result and AStream.Read(LNOTES);'#13#10));
      Body := RegionOf('3', 'TPLFIX');
      Check('X14 region 3 is reset lines only, all of which TemplateNeutral drops', Body.Contains('fNOTES.Clear;') and Body.Contains('fPIC.Graphic:= nil;') and
        (TemplateNeutral('3', Body) = ''), Body);
      Check('X14b TemplateNeutral 3 keeps a real default and drops an old zero-time call',
        TemplateNeutral('3', '    fQTY := 5;'#13#10'    fWHENAT := StrToDateTime(''0:0:0'');'#13#10) = '    fQTY := 5;'#13#10);
      Check('X15 LegacyForm 7 leaves a setter it does not know', LegacyForm('7', '  fX:= Value + 1;'#13#10) = '  fX:= Value + 1;'#13#10);
    finally
      pRepo.ExecSQL('DELETE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''TPLFIX''');
    end;
  finally
    Gen.Free;
  end;
end;

{ v159 ORMGEN2 S4 (owner Q158-ORM-2): fresh _SERVER / _CLIENT units are thin overrides of the generic base
  classes the generator also writes; update-orm regenerates the thin regions of such a unit with the v2 names.
  S6 (Q158-ORM-4): the uses clauses list what the unit names, the index (UnitResolver) first. }
procedure TestThinServices(pRepo: TFDConnection);
var
  Gen: TOrmGenerator;
  Lines: TStringList;
  Text, Thin: string;
  RegionCount: Integer;
begin
  Gen := TOrmGenerator.Create(pRepo);
  Lines := TStringList.Create;
  try
    Gen.GenerateNewServerObject('ORDERS', Lines);
    Text := Lines.Text;
    Check('T1 fresh _SERVER is thin: class(TMicServerDataService<ImcORDERS>), no transaction scaffolding',
      Text.Contains('TDataService_ORDERS_SERVER = class(TMicServerDataService<ImcORDERS>)') and
      not Text.Contains('StartTransaction') and not Text.Contains('EFDException'), Text);
    Check('T2 thin _SERVER: regions 8A 9A 8K 8 9K 9, overrides named pObj',
      Text.Contains('{$REGION ''DB-RAD 8K''}') and Text.Contains('{$REGION ''DB-RAD 9K''}') and
      Text.Contains('procedure TDataService_ORDERS_SERVER.LoadKeys(const pObj: ImcORDERS);') and
      Text.Contains('CheckKeys([''ID''], [pObj.ID > 0], ''Load'');') and
      Text.Contains('  if pObj.ID <= 0 then') and not NamesWord(Text, 'Obj'), Text);
    Check('T3 thin _SERVER uses: the base unit, none of the scaffolding units (FireDAC.Comp.Client, FireDAC.Stan.Error, CommonExceptions)',
      Text.Contains('  uMicServerDataService') and not Text.Contains('FireDAC.Comp.Client') and not Text.Contains('FireDAC.Stan.Error') and
      not Text.Contains('CommonExceptions'), Text);
    Lines.Clear;
    Gen.GenerateNewClientObject('ORDERS', Lines);
    Text := Lines.Text;
    Check('T4 fresh _CLIENT is thin: KeyError region, RequestNextID, no pipe call of its own',
      Text.Contains('TDataService_ORDERS_CLIENT = class(TMicClientDataService<ImcORDERS>)') and
      Text.Contains('  if pObj.ID <= 0 then Result := ''ID must be > 0'';') and
      Text.Contains('  Result := RequestNextID(''GEN_ORDERS_ID'');') and not Text.Contains('ExecuteCommand'), Text);
    Thin := 'type T = class(TMicServerDataService<ImcORDERS>)'#13#10 +
      'procedure TDataService_ORDERS_SERVER.LoadKeys(const pObj: ImcORDERS);'#13#10 + Region('8K', '') + Region('8', '');
    Text := Gen.UpdateRegions(Thin, 'ORDERS', False, RegionCount);
    Check('T5 update-orm on a thin unit: 8K binds FQryLoad with pObj, 8 is the row copy only',
      RegionBody(Text, '8K').Contains('FQryLoad.ParamByName(''ID'').AsLargeInt:= pObj.ID;') and
      not RegionBody(Text, '8').Contains('Open') and RegionBody(Text, '8').Contains('pObj.NAME:= FQryLoad.Fields[1]'), Text);
    Text := Gen.UpdateRegions('procedure TDataService_ORDERS_SERVER.Load(const Obj: ImcORDERS);'#13#10 + Region('8', ''),
      'ORDERS', False, RegionCount);
    Check('T6 update-orm on a pre-1.59 unit: region 8 keeps its full form', RegionBody(Text, '8').Contains('QRYLoad.Open;'), Text);
    Lines.Clear;
    Gen.GenerateBaseUnit(True, Lines);
    Text := Lines.Text;
    Check('T7 server base unit: the generic class and its computed uses',
      Text.Contains('TMicServerDataService<I: IMicObject> = class(TInterfacedObject, IDataService, IDataService<I>)'#13#10) and
      Text.Contains('  iLoggingServiceP') and Text.Contains('  FireDAC.Stan.Error') and Text.Contains('  CommonExceptions'), Text);
    { S6: the index answers first -- a resolver that places IThreadStorage elsewhere moves the uses entry }
    Gen.UnitResolver := function(const pSymbol: string): string
      begin
        Result := if SameText(pSymbol, 'IThreadStorage') then 'Fake.Runtime' else '';
      end;
    Lines.Clear;
    Gen.GenerateNewServerObject('ORDERS', Lines);
    Text := Lines.Text;
    Check('U1 the index decides the unit of a symbol (IThreadStorage -> Fake.Runtime)',
      Text.Contains('  Fake.Runtime') and not Text.Contains('IuMicObject'), Text);
    Text := Gen.UpdateRegions('unit uX;'#13#10'interface'#13#10'uses'#13#10'  Data.FmtBcd,'#13#10'  MyHand;'#13#10 +
      'type T = class end;'#13#10'implementation'#13#10'end.'#13#10, 'ORDERS', False, RegionCount);
    Check('U2 update-orm with the index drops an unused TableTools unit, keeps a hand-written one',
      not Text.Contains('Data.FmtBcd') and Text.Contains('  MyHand;') and (Length(Gen.UsesChanges) = 1) and
      (Gen.UsesChanges[0] = 'uses -Data.FmtBcd'), Text);
    Text := Gen.UpdateRegions('unit uX;'#13#10'interface'#13#10'uses'#13#10'  Data.FmtBcd;'#13#10 +
      'var V: TBcd;'#13#10'implementation'#13#10'end.'#13#10, 'ORDERS', False, RegionCount);
    Check('U3 update-orm keeps a TableTools unit the unit names a symbol of', Text.Contains('  Data.FmtBcd;') and
      (Length(Gen.UsesChanges) = 0), Text);
    Gen.UnitResolver := nil;
    Text := Gen.UpdateRegions('unit uX;'#13#10'interface'#13#10'uses'#13#10'  Data.FmtBcd;'#13#10 +
      'implementation'#13#10'end.'#13#10, 'ORDERS', False, RegionCount);
    Check('U4 update-orm without the index leaves the uses clause alone', Text.Contains('  Data.FmtBcd;'), Text);    { REV-159 S1: removal needs positive evidence -- the index answers '' for every name here, the table decides }
    Gen.UnitResolver := function(const pSymbol: string): string
      begin
        Result := '';
      end;
    Text := Gen.UpdateRegions('unit uX;'#13#10'interface'#13#10'uses'#13#10'  iLoggingServiceP;'#13#10 +
      'implementation'#13#10'procedure P;'#13#10'begin'#13#10'  case 0 of'#13#10'    mtError: Exit;'#13#10'  end;'#13#10 +
      'end;'#13#10'end.'#13#10, 'ORDERS', False, RegionCount);
    Check('U5 a case label (mtError:) is a use: iLoggingServiceP is kept', Text.Contains('  iLoggingServiceP;') and
      (Length(Gen.UsesChanges) = 0), Text);
    Text := Gen.UpdateRegions('unit uX;'#13#10'interface'#13#10'uses'#13#10'  Data.DB;'#13#10 +
      'type T = class F: Data.DB.TField; end;'#13#10'implementation'#13#10'end.'#13#10, 'ORDERS', False, RegionCount);
    Check('U6 a unit-qualified name (Data.DB.TField) keeps Data.DB', Text.Contains('  Data.DB;') and
      (Length(Gen.UsesChanges) = 0), Text);
    Text := Gen.UpdateRegions('unit uX;'#13#10'interface'#13#10'uses'#13#10'  System.Classes;'#13#10 +
      'var L: TList;'#13#10'implementation'#13#10'end.'#13#10, 'ORDERS', False, RegionCount);
    Check('U7 a name no unit answers (TList: ambiguous / not indexed) keeps every unit, and says why', Text.Contains('  System.Classes;') and
      (Length(Gen.UsesChanges) = 1) and (Gen.UsesChanges[0] = 'uses ?-System.Classes (kept: no unit is known for TList)'),
      Text + string.Join(' | ', Gen.UsesChanges));
    Text := Gen.UpdateRegions('unit uX;'#13#10'interface'#13#10'uses'#13#10'  Data.FmtBcd;'#13#10 +
      'var L: TList; S: TStringList;'#13#10'implementation'#13#10'end.'#13#10, 'ORDERS', False, RegionCount);
    Check('U8 unsure still adds what it needs (uses +System.Classes) but removes nothing', Text.Contains('Data.FmtBcd') and
      Text.Contains('System.Classes') and (Length(Gen.UsesChanges) = 2) and (Gen.UsesChanges[0] = 'uses +System.Classes') and
      (Gen.UsesChanges[1] = 'uses ?-Data.FmtBcd (kept: no unit is known for TList)'), Text + string.Join(' | ', Gen.UsesChanges));
    { REV-159 S2, 1.71: a clause with directives or comments is edited entry by entry, its non-code stays }
    Thin := 'unit uX;'#13#10'interface'#13#10'uses'#13#10'  {$IFDEF DEBUG} FastMM4, {$ENDIF}'#13#10'  Data.FmtBcd;'#13#10 +
      'type T = class end;'#13#10'implementation'#13#10'end.'#13#10;
    Text := Gen.UpdateRegions(Thin, 'ORDERS', False, RegionCount);
    Check('U9 a clause with {$IFDEF} is left byte-identical, the removal only suggested (uses ?-Data.FmtBcd)',
      (Text = Thin) and (Length(Gen.UsesChanges) = 1) and Gen.UsesChanges[0].StartsWith('uses ?-Data.FmtBcd (kept: part of a conditional block'), Text);
    Thin := 'unit uX;'#13#10'interface'#13#10'uses'#13#10'  Data.FmtBcd, // TableTools'#13#10'  MyHand;'#13#10 +
      'type T = class end;'#13#10'implementation'#13#10'end.'#13#10;
    Text := Gen.UpdateRegions(Thin, 'ORDERS', False, RegionCount);
    Check('U10 a clause with a comment loses the unit and keeps the comment (1.71)',
      (Text = Thin.Replace('  Data.FmtBcd, // TableTools', '  // TableTools')) and (Length(Gen.UsesChanges) = 1) and
      (Gen.UsesChanges[0] = 'uses -Data.FmtBcd'), Text);
    Gen.UnitResolver := nil;
  finally
    Lines.Free;
    Gen.Free;
  end;
end;

{ v160 ORMGEN3 item 9 (PROBE REPORT-A): the index reader counted an unscoped enumeration value as a
  unit-level symbol, so the intrinsic Integer resolved to dxRichEdit...TdxFastComparerType.Integer and the
  generator listed that unit. Contract: the DocInsight comment of OrmPickUnit. }
function Hit(const pUnit: string; pUnitLevel, pEnum: Boolean; pImpl: Boolean = False): TOrmSymbolHit;
begin
  Result := Default(TOrmSymbolHit);
  Result.UnitName := pUnit;
  Result.AtUnitLevel := pUnitLevel;
  Result.UnscopedEnumValue := pEnum;
  Result.InImplementation := pImpl;
end;

procedure TestUnitPick;
const
  DX_UNIT = 'dxRichEdit.Utils.FastComparer';
var
  LUnit: string;
  LOk: Boolean;
begin
  LOk := OrmPickUnit('Integer', [Hit(DX_UNIT, False, True)], LUnit);
  Check('UP1 intrinsic Integer beside a library enum value Integer is System', LOk and (LUnit = 'System'), LUnit);
  LOk := OrmPickUnit('Round', [], LUnit);
  Check('UP2 intrinsic Round with no index row is System (the index decides, not unknown)', LOk and (LUnit = 'System'), LUnit);
  LOk := OrmPickUnit('Log', [Hit('FMX.Types', True, False), Hit('AdFax', False, True)], LUnit);
  Check('UP3 a unit-level declaration wins over an enum value of the same name', LOk and (LUnit = 'FMX.Types'), LUnit);
  LOk := OrmPickUnit('mtError', [Hit('iLoggingServiceP', False, True)], LUnit);
  Check('UP4 an unscoped enum value alone still answers its unit (control)', LOk and (LUnit = 'iLoggingServiceP'), LUnit);
  LOk := OrmPickUnit('TFoo', [Hit('A', True, False), Hit('B', True, False)], LUnit);
  Check('UP5 two unit-level units = ambiguous (True, empty)', LOk and (LUnit = ''), LUnit);
  LOk := OrmPickUnit('TFoo', [Hit('A', True, False, True)], LUnit);
  Check('UP6 an implementation-only declaration says nothing (next index)', not LOk, LUnit);
  LOk := OrmPickUnit('Integer', [Hit('MyTypes', True, False)], LUnit);
  Check('UP7 a unit-level Integer shadows the intrinsic', LOk and (LUnit = 'MyTypes'), LUnit);
  { S8 MICRONITEV6A uFIB_FIELDS_INFO: `fFIELD_NAME.Replace('$', '_')` needs the string helper (E2671 without it) }
  var vMap: TOrmUnitMap := OrmDefaultUnitMap;
  try
    var vUnit2: string := OrmComputeUses('unit uX;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10 +
      'function F(const pS: string): string;'#13#10'begin'#13#10'  Result:= pS.Replace(''$'', ''_'').ToUpper;'#13#10'end;'#13#10#13#10'end.'#13#10, nil, vMap);
    Check('UP9 a string-helper member (.Replace / .ToUpper) lists System.SysUtils', vUnit2.Contains('System.SysUtils'), vUnit2);
  finally
    vMap.Free;
  end;
  Check('UP8 OrmIsCompilerIntrinsic: Integer / string yes, Log / TObject no',
    OrmIsCompilerIntrinsic('integer') and OrmIsCompilerIntrinsic('string') and
    not OrmIsCompilerIntrinsic('Log') and not OrmIsCompilerIntrinsic('TObject'));
end;

var
  vRepo: TFDConnection;
begin
  try
    if (ParamCount = 2) and (ParamStr(1) = '--emit-fixture') then
      Halt(RunEmitFixture(ParamStr(2)));
    if (ParamCount = 3) and (ParamStr(1) = '--import') then
      Halt(RunImport(ParamStr(2), ParamStr(3)));
    if (ParamCount = 6) and (ParamStr(1) = '--golden') then
      Halt(RunGolden(ParamStr(2), ParamStr(3), ParamStr(4), ParamStr(5), ParamStr(6)));
    GDir := TPath.Combine(TPath.GetTempPath, 'dl-ormgen-' + IntToStr(GetCurrentProcessId));
    ForceDirectories(GDir);
    TestRegionMarkers;
    TestUnitPick;
    TestServerDefaults;
    TestWideMarker;
    TestMetadataTableDocs;
    TestFlatStreamRoutines;
    TestHandTypesOutsideRegions;
    TestTypelessColumn;
    TestGeneratedCodeExemption;
    TestGoldenDetectors;
    TestDiff;
    vRepo := NewFixtureRepo;
    try
      TestLoadAndSections(vRepo);
      TestV2Names(vRepo);
      TestV2Fields(vRepo);
      TestV2Bodies(vRepo);
      TestGenLintMarkers(vRepo);
      TestNumericColumn(vRepo);
      TestDesignTimeSplit;
      TestThinServices(vRepo);
      TestBytesOutsideRegions(vRepo);
      TestHeaderUpgrade(vRepo, TPath.Combine(GDir, 'fixture.dlrepo'));
      TestAssignUpgrade(TPath.Combine(GDir, 'fixture.dlrepo'));
      TestNonAsciiRewriters(TPath.Combine(GDir, 'fixture.dlrepo'));
      TestApplyKeepsNameCase;
      TestPlans(vRepo);
      { a column the units do not have yet, so the verb's dry run has a diff to show }
      AddRow(vRepo, 'ORDERS', 'BMOUNT', 'Double', 'AsFloat', False, '');
    finally
      vRepo.Free;
    end;
    TestVerb(TPath.Combine(GDir, 'fixture.dlrepo'));
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL unexpected ', E.ClassName, ': ', E.Message);
    end;
  end;
  { 1.69 INBOX3 (INBOX-test-temp-dl-folder-leak): the scratch folder goes with the run. }
  if (GDir <> '') and TDirectory.Exists(GDir) then
  try
    TDirectory.Delete(GDir, True);
  except
    on E: Exception do
      Writeln('NOTE temp folder not deleted: ', GDir, ' -- ', E.Message);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    Halt(1);
end.
