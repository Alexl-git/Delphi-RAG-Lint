program GridWriteTests;

{ Self-contained console test runner (no DUnitX) for `repo write-grid` (drag-lint 1.60 lane FR-WRITE):
  DRagLint.FieldRepo.GridWrite on the bytes of tests\fixtures\fieldrepo\gridwrite (a table view with one column, a
  TDBGrid with one persistent column, a TDBGrid without any) and on a schema-6 repository made in TEMP. Every applied
  plan is compared byte for byte with the fixture plus the expected lines and is converted to a binary DFM by the
  RTL. One PASS/FAIL line per case, a summary line, exit code 1 on any failure.
  Usage: GridWriteTests.exe [fixture folder]
       | GridWriteTests.exe --apply DIR VIEW     (writes every change that is not blocked into DIR\uGridWrite.*)
       | GridWriteTests.exe --make-repo FILE     (the repository of the fixture rows, for the CLI part)
       | GridWriteTests.exe --make-repo7 FILE    (the same rows as a schema-7 repository: what the frozen 1.61 / 1.62 engines can read; P1 golden)
       | GridWriteTests.exe --make-repo6 FILE    (an empty schema-6 repository: banded / layout views are refused)
       | GridWriteTests.exe --make-repo-fdgp FILE (1.63: the rows of the FDGridProvider fixture, gridfdgp) }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Variants,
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
  FireDAC.Stan.ExprFuncs,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DatS,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmNames in '..\..\src\sql\DRagLint.FieldRepo.OrmNames.pas',
  DRagLint.FieldRepo.ChangeSet in '..\..\src\sql\DRagLint.FieldRepo.ChangeSet.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.GridCopy in '..\..\src\sql\DRagLint.FieldRepo.GridCopy.pas',
  DRagLint.FieldRepo.GridModel in '..\..\src\sql\DRagLint.FieldRepo.GridModel.pas',
  DRagLint.FieldRepo.GridWrite.Untangle in '..\..\src\sql\DRagLint.FieldRepo.GridWrite.Untangle.pas',
  DRagLint.FieldRepo.GridWrite in '..\..\src\sql\DRagLint.FieldRepo.GridWrite.pas',
  DRagLint.Analysis.Cfg in '..\..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Analysis.DataFlow in '..\..\src\analysis\DRagLint.Analysis.DataFlow.pas',
  DRagLint.Analysis.Flow.Lattices in '..\..\src\analysis\DRagLint.Analysis.Flow.Lattices.pas',
  DRagLint.Analysis.Purity in '..\..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Analysis.StructWalk in '..\..\src\analysis\DRagLint.Analysis.StructWalk.pas',
  DRagLint.Analysis.UnitNames in '..\..\src\analysis\DRagLint.Analysis.UnitNames.pas',
  DRagLint.Hover.Renderer in '..\..\src\cli\DRagLint.Hover.Renderer.pas',
  DRagLint.Hover.Returns in '..\..\src\cli\DRagLint.Hover.Returns.pas',
  DRagLint.Core.ControlChannel in '..\..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.FileTime in '..\..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.Interfaces in '..\..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.JobObject in '..\..\src\core\DRagLint.Core.JobObject.pas',
  DRagLint.Core.JsonFile in '..\..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.LintBudget in '..\..\src\core\DRagLint.Core.LintBudget.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.OutputEncoding in '..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.StudioEnv in '..\..\src\core\DRagLint.Core.StudioEnv.pas',
  DRagLint.Core.TextBlocks in '..\..\src\core\DRagLint.Core.TextBlocks.pas',
  DRagLint.Core.CodeTokens in '..\..\src\core\DRagLint.Core.CodeTokens.pas',
  DRagLint.Core.Versions in '..\..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Diagnostics.AstChecks in '..\..\src\diagnostics\DRagLint.Diagnostics.AstChecks.pas',
  DRagLint.Diagnostics.FlowChecks in '..\..\src\diagnostics\DRagLint.Diagnostics.FlowChecks.pas',
  DRagLint.Diagnostics.FreedUse in '..\..\src\diagnostics\DRagLint.Diagnostics.FreedUse.pas',
  DRagLint.Diagnostics.ParseCache in '..\..\src\diagnostics\DRagLint.Diagnostics.ParseCache.pas',
  DRagLint.Diagnostics.TestUnits in '..\..\src\diagnostics\DRagLint.Diagnostics.TestUnits.pas',
  DRagLint.Diagnostics.TextOrigin in '..\..\src\diagnostics\DRagLint.Diagnostics.TextOrigin.pas',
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
  DRagLint.Index.CallResolver in '..\..\src\index\DRagLint.Index.CallResolver.pas',
  DRagLint.Index.Closure in '..\..\src\index\DRagLint.Index.Closure.pas',
  DRagLint.Index.DispatchResolver in '..\..\src\index\DRagLint.Index.DispatchResolver.pas',
  DRagLint.Index.Freshness in '..\..\src\index\DRagLint.Index.Freshness.pas',
  DRagLint.Index.Glob in '..\..\src\index\DRagLint.Index.Glob.pas',
  DRagLint.Index.IncludeUses in '..\..\src\index\DRagLint.Index.IncludeUses.pas',
  DRagLint.Index.LibraryOracle.Lookup in '..\..\src\index\DRagLint.Index.LibraryOracle.Lookup.pas',
  DRagLint.Index.LibraryOracle in '..\..\src\index\DRagLint.Index.LibraryOracle.pas',
  DRagLint.Index.Manifest in '..\..\src\index\DRagLint.Index.Manifest.pas',
  DRagLint.Lint.Compliance in '..\..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.Config in '..\..\src\lint\DRagLint.Lint.Config.pas',
  DRagLint.Lint.MarkerHash in '..\..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.ProjectChecks.Parse in '..\..\src\lint\DRagLint.Lint.ProjectChecks.Parse.pas',
  DRagLint.Lint.RefTypeRules in '..\..\src\lint\DRagLint.Lint.RefTypeRules.pas',
  DRagLint.Lint.ReviewMarker in '..\..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.Lint.BodyShape in '..\..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.RuleCatalog in '..\..\src\lint\DRagLint.Lint.RuleCatalog.pas',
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
  DRagLint.Refactor.DocStub in '..\..\src\refactor\DRagLint.Refactor.DocStub.pas',
  DRagLint.Core.BackupFile in '..\..\src\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Refactor.TextEdit in '..\..\src\refactor\DRagLint.Refactor.TextEdit.pas',
  DRagLint.FieldRepo.CacheOrigin in '..\..\src\sql\DRagLint.FieldRepo.CacheOrigin.pas',
  DRagLint.FieldRepo.CacheOriginTrace in '..\..\src\sql\DRagLint.FieldRepo.CacheOriginTrace.pas',
  DRagLint.FieldRepo.CaptionRule in '..\..\src\sql\DRagLint.FieldRepo.CaptionRule.pas',
  DRagLint.FieldRepo.CrossTable in '..\..\src\sql\DRagLint.FieldRepo.CrossTable.pas',
  DRagLint.FieldRepo.DatasetHome in '..\..\src\sql\DRagLint.FieldRepo.DatasetHome.pas',
  DRagLint.FieldRepo.CaptionSources in '..\..\src\sql\DRagLint.FieldRepo.CaptionSources.pas',
  DRagLint.FieldRepo.DfmRead in '..\..\src\sql\DRagLint.FieldRepo.DfmRead.pas',
  DRagLint.FieldRepo.DfmReadCalc in '..\..\src\sql\DRagLint.FieldRepo.DfmReadCalc.pas',
  DRagLint.FieldRepo.DfmReadInherit in '..\..\src\sql\DRagLint.FieldRepo.DfmReadInherit.pas',
  DRagLint.FieldRepo.DfmReadLinks in '..\..\src\sql\DRagLint.FieldRepo.DfmReadLinks.pas',
  DRagLint.FieldRepo.DfmReadPlan in '..\..\src\sql\DRagLint.FieldRepo.DfmReadPlan.pas',
  DRagLint.FieldRepo.DfmReadSelection in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSelection.pas',
  DRagLint.FieldRepo.DfmReadSql in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSql.pas',
  DRagLint.FieldRepo.Exceptions in '..\..\src\sql\DRagLint.FieldRepo.Exceptions.pas',
  DRagLint.FieldRepo.GridColumnEvents in '..\..\src\sql\DRagLint.FieldRepo.GridColumnEvents.pas',
  DRagLint.FieldRepo.DatasetEvents in '..\..\src\sql\DRagLint.FieldRepo.DatasetEvents.pas',
  DRagLint.FieldRepo.GridEventRegion in '..\..\src\sql\DRagLint.FieldRepo.GridEventRegion.pas',
  DRagLint.FieldRepo.GridRead in '..\..\src\sql\DRagLint.FieldRepo.GridRead.pas',
  DRagLint.FieldRepo.GridReadPlan in '..\..\src\sql\DRagLint.FieldRepo.GridReadPlan.pas',
  DRagLint.FieldRepo.GridViewEventRead in '..\..\src\sql\DRagLint.FieldRepo.GridViewEventRead.pas',
  DRagLint.FieldRepo.GridViewEvents in '..\..\src\sql\DRagLint.FieldRepo.GridViewEvents.pas',
  DRagLint.FieldRepo.GridWriteProps in '..\..\src\sql\DRagLint.FieldRepo.GridWriteProps.pas',
  DRagLint.FieldRepo.Handlers in '..\..\src\sql\DRagLint.FieldRepo.Handlers.pas',
  DRagLint.FieldRepo.CalcPlace in '..\..\src\sql\DRagLint.FieldRepo.CalcPlace.pas',
  DRagLint.FieldRepo.HandlersRegions in '..\..\src\sql\DRagLint.FieldRepo.HandlersRegions.pas',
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
  TreeSitterLib in '..\..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Core.Notices in '..\..\src\core\DRagLint.Core.Notices.pas',
  DRagLint.Core.PascalText in '..\..\src\core\DRagLint.Core.PascalText.pas',
  DRagLint.Index.AncestorScope in '..\..\src\index\DRagLint.Index.AncestorScope.pas',
  DRagLint.Index.CallSites in '..\..\src\index\DRagLint.Index.CallSites.pas',
  DRagLint.Lint.QueryRules in '..\..\src\lint\DRagLint.Lint.QueryRules.pas',
  DRagLint.Lint.QueryShapes in '..\..\src\lint\DRagLint.Lint.QueryShapes.pas',
  DRagLint.Lint.RetiredRules in '..\..\src\lint\DRagLint.Lint.RetiredRules.pas',
  DRagLint.Lint.RuleGuard in '..\..\src\lint\DRagLint.Lint.RuleGuard.pas',
  DRagLint.Lint.TargetCompiler in '..\..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V280.CompilerNeeds in '..\..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.Parser.ValueUses in '..\..\src\parser\DRagLint.Parser.ValueUses.pas',
  TreeSitter.Query in '..\..\third_party\delphi-tree-sitter\TreeSitter.Query.pas',
  DRagLint.Lint.InReach in '..\..\src\lint\DRagLint.Lint.InReach.pas',
  DRagLint.Diagnostics.LeakProof in '..\..\src\diagnostics\DRagLint.Diagnostics.LeakProof.pas',
  DRagLint.Diagnostics.UnassignedProof in '..\..\src\diagnostics\DRagLint.Diagnostics.UnassignedProof.pas',
  DRagLint.Diagnostics.ClassTests in '..\..\src\diagnostics\DRagLint.Diagnostics.ClassTests.pas',
  DRagLint.Index.AnonScopes in '..\..\src\index\DRagLint.Index.AnonScopes.pas',
  DRagLint.Index.IndexFacts in '..\..\src\index\DRagLint.Index.IndexFacts.pas',
  DRagLint.Lint.OutArgument in '..\..\src\lint\DRagLint.Lint.OutArgument.pas',
  DRagLint.Query.Vcs in '..\..\src\query\DRagLint.Query.Vcs.pas',
  DRagLint.FieldRepo.AddColumn in '..\..\src\sql\DRagLint.FieldRepo.AddColumn.pas',
  DRagLint.FieldRepo.DbProvider in '..\..\src\sql\DRagLint.FieldRepo.DbProvider.pas',
  DRagLint.FieldRepo.DbProviderFb in '..\..\src\sql\DRagLint.FieldRepo.DbProviderFb.pas',
  DRagLint.FieldRepo.FbImport in '..\..\src\sql\DRagLint.FieldRepo.FbImport.pas',
  DRagLint.FieldRepo.FbTypes in '..\..\src\sql\DRagLint.FieldRepo.FbTypes.pas',
  DRagLint.Sql.FbConnString in '..\..\src\sql\DRagLint.Sql.FbConnString.pas',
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
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  NL = #13#10;
  PLAN_ID_LENGTH = 16;
  ARG_SWITCH = 1;
  ARG_FIRST = 2;
  ARG_SECOND = 3;
  TV_NEW = 7;
  GRID_NEW = 5;
  GRID_BLOCKED = 2;
  DRAW_BODY = 'if {{QTY}}.AsInteger > 10 then' + NL + '  ACanvas.Font.Color := clRed;';
  TEXT_BODY = 'AText := ''<'' + AText + ''>'';';
  QTY_ANCHOR = '        Width = 64' + NL + '      end' + NL;
  TV_BLOCKS =
    '      object tvOrdersID: TcxGridDBColumn' + NL +
    '        Caption = ''Id''' + NL +
    '        DataBinding.FieldName = ''ID''' + NL +
    '        Width = 40' + NL +
    '      end' + NL +
    '      object tvOrdersSTATUS_ICON: TcxGridDBColumn' + NL +
    '        Caption = ''State''' + NL +
    '        Options.Editing = False' + NL +
    '        OnCustomDrawCell = tvOrdersSTATUS_ICONCustomDrawCell' + NL +
    '        Width = 24' + NL +
    '      end' + NL +
    '      object tvOrdersPRICE: TcxGridDBColumn' + NL +
    '        Caption = ''Price''' + NL +
    '        DataBinding.FieldName = ''PRICE''' + NL +
    '        PropertiesClassName = ''TcxSpinEditProperties''' + NL +
    '        Properties.ValueType = vtFloat' + NL +
    '        Width = 72' + NL +
    '      end' + NL +
    '      object tvOrdersTOTAL: TcxGridDBColumn' + NL +
    '        Caption = ''Total''' + NL +
    '        DataBinding.FieldName = ''TOTAL''' + NL +
    '        Options.Editing = False' + NL +
    '      end' + NL +
    '      object tvOrdersSTATUS_NAME: TcxGridDBColumn' + NL +
    '        Caption = ''Status''' + NL +
    '        DataBinding.FieldName = ''STATUS_NAME''' + NL +
    '      end' + NL +
    '      object tvOrdersNOTE: TcxGridDBColumn' + NL +
    '        Caption = ''Note''' + NL +
    '        DataBinding.FieldName = ''NOTE''' + NL +
    '      end' + NL +
    '      object tvOrdersLABEL_TEXT: TcxGridDBColumn' + NL +
    '        Caption = ''Label''' + NL +
    '        Options.Editing = False' + NL +
    '        OnGetDisplayText = tvOrdersLABEL_TEXTGetDisplayText' + NL +
    '        Width = 80' + NL +
    '      end' + NL;
  TV_DECLS =
    '    tvOrdersQTY: TcxGridDBColumn;' + NL +
    '    tvOrdersID: TcxGridDBColumn;' + NL +
    '    tvOrdersSTATUS_ICON: TcxGridDBColumn;' + NL +
    '    tvOrdersPRICE: TcxGridDBColumn;' + NL +
    '    tvOrdersTOTAL: TcxGridDBColumn;' + NL +
    '    tvOrdersSTATUS_NAME: TcxGridDBColumn;' + NL +
    '    tvOrdersNOTE: TcxGridDBColumn;' + NL +
    '    tvOrdersLABEL_TEXT: TcxGridDBColumn;' + NL +
    '    cxGrid1Level1: TcxGridLevel;' + NL;
  GRID_ITEMS_TAIL =
    '      item' + NL +
    '        FieldName = ''QTY''' + NL +
    '        Title.Caption = ''Qty''' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''PRICE''' + NL +
    '        Title.Caption = ''Price''' + NL +
    '        Width = 72' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''TOTAL''' + NL +
    '        ReadOnly = True' + NL +
    '        Title.Caption = ''Total''' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''STATUS_NAME''' + NL +
    '        Title.Caption = ''Status''' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''NOTE''' + NL +
    '        Title.Caption = ''Note''' + NL +
    '      end>';
  GRID1_ANCHOR = '        Visible = True' + NL + '      end>';
  GRID2_ANCHOR = '    TabOrder = 2' + NL +
    '    TitleFont.Charset = DEFAULT_CHARSET' + NL +
    '    TitleFont.Color = clWindowText' + NL +
    '    TitleFont.Height = -12' + NL +
    '    TitleFont.Name = ''Segoe UI''' + NL +
    '    TitleFont.Style = []' + NL;
  GRID2_ID_ITEM =
    '      item' + NL +
    '        FieldName = ''ID''' + NL +
    '        Title.Caption = ''Id''' + NL +
    '        Width = 40' + NL +
    '      end' + NL;

var
  GPass, GFail: Integer;
  GFixtures: string;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
    Inc(GPass)
  else
    Inc(GFail);
  Writeln(if pOk then 'PASS ' else 'FAIL ', pName, if pOk or (pDetail = '') then '' else ' -- ' + pDetail);
end;

function Shown(const pText: string): string;
begin
  Result := pText.Replace(#13, '\r').Replace(#10, '\n');
end;

procedure CheckText(const pName, pGot, pWant: string);
begin
  Check(pName, pGot = pWant, 'got <' + Shown(pGot) + '> want <' + Shown(pWant) + '>');
end;

procedure CheckRaises(const pName: string; const pProc: TProc; pClass: ExceptClass; const pPart: string);
var
  VGot: string;
begin
  VGot := 'no exception';
  try
    pProc;
  except
    on E: Exception do
      if (E is pClass) and E.Message.Contains(pPart) then
        VGot := ''
      else
        VGot := E.ClassName + ': ' + E.Message;
  end;
  Check(pName, VGot = '', VGot);
end;

function Text(const pBytes: TBytes): string;
begin
  Result := TEncoding.ANSI.GetString(pBytes);
end;

function Fixture: TGridCopyForm;
begin
  Result := Default(TGridCopyForm);
  Result.DfmFile := TPath.Combine(GFixtures, 'uGridWrite.dfm');
  Result.DfmBytes := TFile.ReadAllBytes(Result.DfmFile);
  Result.UnitFile := TPath.Combine(GFixtures, 'uGridWrite.pas');
  Result.UnitBytes := TFile.ReadAllBytes(Result.UnitFile);
end;

function Row(const pField: string; pKind: TFrFieldKind; const pCaption: string; pWidth: Integer): TGridWriteRow;
begin
  Result := Default(TGridWriteRow);
  Result.FieldName := pField;
  Result.Kind := pKind;
  Result.Caption := pCaption;
  Result.Width := pWidth;
end;

{ The rows of table ORDERS in repository order, as --make-repo stores them. }
function FixtureRows: TArray<TGridWriteRow>;
var
  VIcon, VPrice, VTotal, VLabel: TGridWriteRow;
begin
  VIcon := Row('STATUS_ICON', frkGraphical, 'State', 24);
  VIcon.UnboundKind := fukGraphic;
  VIcon.DrawCellBody := DRAW_BODY;
  VPrice := Row('PRICE', frkData, 'Price', 72);
  VPrice.EditorClass := 'TcxSpinEditProperties';
  VPrice.Editor := 'Properties.ValueType = vtFloat';
  VTotal := Row('TOTAL', frkCalc, 'Total', 0);
  VTotal.EditorClass := 'TcxCalcEditProperties';
  VTotal.Editor := 'Properties.Precision = 2';
  VLabel := Row('LABEL_TEXT', frkGraphical, 'Label', 80);
  VLabel.UnboundKind := fukText;
  VLabel.DisplayTextBody := TEXT_BODY;
  Result := [Row('ID', frkData, 'Id', 40), Row('QTY', frkData, 'Qty', 0), VIcon, VPrice, VTotal,
    Row('STATUS_NAME', frkLookup, 'Status', 0), Row('NOTE', frkData, 'Note', 0), VLabel];
end;

function Request(const pView: string; const pRows: TArray<TGridWriteRow>): TGridWriteRequest;
begin
  Result := Default(TGridWriteRequest);
  Result.View := pView;
  Result.TableName := 'ORDERS';
  Result.Rows := pRows;
end;

function PlanOf(const pView: string): TGridWritePlan;
begin
  Result := PlanGridWrite(Fixture, Request(pView, FixtureRows));
end;

{ Every insert that is not blocked: --apply leaves out the columns of fields the dataset does not have (2.13.1). }
function EveryNewId(const pPlan: TGridWritePlan): TArray<Integer>;
var
  VI: Integer;
begin
  Result := nil;
  for VI := 0 to High(pPlan.Changes) - Length(pPlan.PropRows) do
    if pPlan.Changes[VI].Blocked = '' then
      Result := Result + [VI + 1];
end;
function OutputOf(const pOutputs: TArray<TDfmwOutput>; const pExt: string): string;
var
  VOutput: TDfmwOutput;
begin
  Result := '';
  for VOutput in pOutputs do
    if SameText(ExtractFileExt(VOutput.FileName), pExt) then
      Exit(Text(VOutput.NewBytes));
end;

{ ---- plan, text, JSON ---- }

procedure TestPlanTableView;
var
  VPlan: TGridWritePlan;
  VLines: TArray<string>;
  VJson: TJSONObject;
  VColumns: TJSONArray;
  VFormName: string;
const
  NOTE_AT = 5; // the insert of NOTE
begin
  CheckText('W1 the table of the view''s dataset (UpdateOptions.UpdateTableName)',
    GridWriteTableOf(Fixture, 'tvOrders', VFormName) + '|' + VFormName, 'ORDERS|frmWrite');
  VPlan := PlanOf('tvOrders');
  Check('W2 a column for every row but QTY (it has one): 7 inserts, none blocked',
    (Length(VPlan.Changes) = TV_NEW) and (Length(EveryNewId(VPlan)) = TV_NEW), IntToStr(Length(VPlan.Changes)));
  Check('W2b --apply takes all but NOTE, which memOrders does not have (2.13.1)',
    (Length(GridWriteDefaultIds(VPlan)) = TV_NEW - 1) and not VPlan.Changes[NOTE_AT].Checked, IntToStr(Length(GridWriteDefaultIds(VPlan))));
  Check('W3 the plan id is 16 hex digits and the same for the same input',
    (Length(VPlan.PlanId) = PLAN_ID_LENGTH) and (VPlan.PlanId = PlanOf('tvOrders').PlanId), VPlan.PlanId);
  VLines := RenderGridWriteText(VPlan);
  CheckText('W4 text', string.Join('|', VLines), '# plan ' + VPlan.PlanId
    + '|write-grid ORDERS -> tvOrders (TcxGridDBTableView) in uGridWrite.dfm: 7 changes, 0 blocked'
    + '|direction repo-to-dfm, 7 changes, 0 blocked, 1 unchecked'
    + '|[1] insert uGridWrite.dfm tvOrdersID:  -> TcxGridDBColumn ID'
    + '|[2] insert uGridWrite.dfm tvOrdersSTATUS_ICON:  -> TcxGridDBColumn (graphic STATUS_ICON) OnCustomDrawCell = tvOrdersSTATUS_ICONCustomDrawCell'
    + '|[3] insert uGridWrite.dfm tvOrdersPRICE:  -> TcxGridDBColumn PRICE'
    + '|[4] insert uGridWrite.dfm tvOrdersTOTAL:  -> TcxGridDBColumn TOTAL (calculated)'
    + '|  NOTE: editor TcxCalcEditProperties left out: no item of the form uses it, so the form may not load it'
    + '|[5] insert uGridWrite.dfm tvOrdersSTATUS_NAME:  -> TcxGridDBColumn STATUS_NAME (lookup)'
    + '|[6] insert uGridWrite.dfm tvOrdersNOTE:  -> TcxGridDBColumn NOTE'
    + '|  (unchecked)'
    + '|  NOTE: memOrders has no persistent field NOTE: the column shows nothing until it has (Write Field Info into Dataset)'
    + '|[7] insert uGridWrite.dfm tvOrdersLABEL_TEXT:  -> TcxGridDBColumn (text LABEL_TEXT) OnGetDisplayText = tvOrdersLABEL_TEXTGetDisplayText');
  VJson := TJSONObject.ParseJSONValue(RenderGridWriteJson(VPlan)) as TJSONObject;
  try
    Check('W5 JSON head: verb, plan, form, view, class, table',
      (VJson <> nil) and (VJson.GetValue<string>('verb') = 'write-grid') and (VJson.GetValue<string>('plan') = VPlan.PlanId)
      and (VJson.GetValue<string>('form') = 'frmWrite') and (VJson.GetValue<string>('view') = 'tvOrders')
      and (VJson.GetValue<string>('class') = 'TcxGridDBTableView') and (VJson.GetValue<string>('table') = 'ORDERS')
      and (VJson.GetValue<string>('dfm') = Fixture.DfmFile));
    VColumns := VJson.GetValue<TJSONArray>('columns');
    Check('W6 JSON columns: the existing one first (new false, its editor, width, caption), then the 7 new in order',
      (VColumns.Count = TV_NEW + 1)
      and (VColumns.Items[0].GetValue<string>('column') = 'tvOrdersQTY') and not VColumns.Items[0].GetValue<Boolean>('new')
      and (VColumns.Items[0].GetValue<string>('propertiesClass') = 'TcxSpinEditProperties')
      and (VColumns.Items[0].GetValue<Integer>('width') = 64) and (VColumns.Items[0].GetValue<string>('caption') = 'Quantity')
      and (VColumns.Items[1].GetValue<string>('column') = 'tvOrdersID') and VColumns.Items[1].GetValue<Boolean>('new')
      and (VColumns.Items[1].GetValue<Integer>('index') = 1)
      and (VColumns.Items[2].GetValue<string>('unbound') = 'graphic') and (VColumns.Items[2].GetValue<string>('field') = 'STATUS_ICON')
      and (VColumns.Items[2].GetValue<TJSONArray>('events').Items[0].GetValue<string>('handler') = 'tvOrdersSTATUS_ICONCustomDrawCell')
      and (VColumns.Items[TV_NEW].GetValue<string>('unbound') = 'text'),
      if VJson = nil then 'no JSON' else VJson.ToJSON);
    Check('W7 JSON changeSet is the change set (direction repo-to-dfm, 7 changes)',
      (VJson.GetValue<TJSONObject>('changeSet').GetValue<string>('direction') = 'repo-to-dfm')
      and (VJson.GetValue<TJSONObject>('changeSet').GetValue<Integer>('count') = TV_NEW));
  finally
    VJson.Free;
  end;
end;

{ ---- the applied bytes ---- }

procedure TestApplyTableView;
var
  VForm: TGridCopyForm;
  VPlan: TGridWritePlan;
  VOutputs: TArray<TDfmwOutput>;
  VDfm, VPas: string;
  VAgain: TGridCopyForm;
  VSecond: TGridWritePlan;
begin
  VForm := Fixture;
  VPlan := PlanGridWrite(VForm, Request('tvOrders', FixtureRows));
  VOutputs := ApplyGridWrite(VPlan, EveryNewId(VPlan));
  Check('A1 two outputs: the DFM and the unit', Length(VOutputs) = 2, IntToStr(Length(VOutputs)));
  VDfm := OutputOf(VOutputs, '.dfm');
  CheckText('A2 the DFM is the fixture plus the 7 column blocks after tvOrdersQTY, nothing else changed', VDfm,
    Text(VForm.DfmBytes).Replace(QTY_ANCHOR, QTY_ANCHOR + TV_BLOCKS));
  VPas := OutputOf(VOutputs, '.pas');
  Check('A3 the unit declares the 7 columns after tvOrdersQTY', VPas.Contains(TV_DECLS), Shown(VPas));
  Check('A4 the unit declares and implements the two handlers',
    VPas.Contains('    procedure tvOrdersSTATUS_ICONCustomDrawCell(Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);')
    and VPas.Contains('    procedure tvOrdersLABEL_TEXTGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);')
    and VPas.Contains('procedure TfrmWrite.tvOrdersSTATUS_ICONCustomDrawCell(')
    and VPas.Contains('procedure TfrmWrite.tvOrdersLABEL_TEXTGetDisplayText('), Shown(VPas));
  Check('A5 the handler bodies: the field macro became the field component, the text body is as stored',
    VPas.Contains('if memOrdersQTY.AsInteger > 10 then') and VPas.Contains(TEXT_BODY), Shown(VPas));
  Check('A6 the unit is the fixture plus inserted lines only (every fixture line is still there, in order)',
    VPas.StartsWith(Copy(Text(VForm.UnitBytes), 1, Text(VForm.UnitBytes).IndexOf('    tvOrdersQTY')))
    and VPas.EndsWith('end.' + NL));
  VAgain := VForm;
  VAgain.DfmBytes := VOutputs[0].NewBytes;
  VAgain.UnitBytes := VOutputs[1].NewBytes;
  VSecond := PlanGridWrite(VAgain, Request('tvOrders', FixtureRows));
  Check('A7 a second write has nothing to do: 0 changes and a remark',
    (Length(VSecond.Changes) = 0) and (Length(VSecond.Remarks) = 1)
    and VSecond.Remarks[0].Contains('tvOrders has a column for every field and entry of ORDERS'),
    string.Join('|', RenderGridWriteText(VSecond)));
  Check('A8 nothing chosen = no output', Length(ApplyGridWrite(VPlan, nil)) = 0);
end;

procedure TestDbGrid;
var
  VForm: TGridCopyForm;
  VPlan: TGridWritePlan;
  VOutputs: TArray<TDfmwOutput>;
  VText: string;
  VI, VBlocked: Integer;
begin
  VForm := Fixture;
  VPlan := PlanGridWrite(VForm, Request('DBGrid1', FixtureRows));
  VBlocked := 0;
  for VI := 0 to High(VPlan.Changes) do
    if VPlan.Changes[VI].Blocked <> '' then
      Inc(VBlocked);
  Check('G1 TDBGrid1: ID is there; 5 columns, the 2 unbound entries blocked',
    (Length(VPlan.Changes) = GRID_NEW + GRID_BLOCKED) and (VBlocked = GRID_BLOCKED), string.Join('|', RenderGridWriteText(VPlan)));
  Check('G2 the blocked reason and the TDBGrid target',
    (VPlan.Changes[1].Blocked = 'TDBGrid has no unbound column') and (VPlan.Changes[0].Target = 'uGridWrite.dfm DBGrid1')
    and (VPlan.Changes[0].Prop = 'Columns[1]') and (VPlan.Changes[0].NewValue = 'QTY'), string.Join('|', RenderGridWriteText(VPlan)));
  VOutputs := ApplyGridWrite(VPlan, EveryNewId(VPlan));
  Check('G3 one output: the DFM only (a TColumn has no declaration)', Length(VOutputs) = 1);
  CheckText('G4 the DFM: the 5 items appended after the ID item, which keeps every byte', OutputOf(VOutputs, '.dfm'),
    Text(VForm.DfmBytes).Replace(GRID1_ANCHOR, '        Visible = True' + NL + '      end' + NL + GRID_ITEMS_TAIL));
  VPlan := PlanGridWrite(VForm, Request('DBGrid2', FixtureRows));
  VOutputs := ApplyGridWrite(VPlan, EveryNewId(VPlan));
  VText := OutputOf(VOutputs, '.dfm');
  CheckText('G5 a TDBGrid without Columns gets Columns with every field, in order', VText,
    Text(VForm.DfmBytes).Replace(GRID2_ANCHOR, GRID2_ANCHOR + '    Columns = <' + NL + GRID2_ID_ITEM + GRID_ITEMS_TAIL + NL));
  Check('G6 ...and a remark that the grid showed every field before',
    (Length(VPlan.Remarks) = 1) and VPlan.Remarks[0].Contains('DBGrid2 had no persistent columns'), string.Join('|', VPlan.Remarks));
end;

{ ---- 1.65 FR165: the remaining field kinds (owner INBOX 2026-11-29 "a column for every kind of persistent field") ---- }

procedure TestKinds165;
const
  KIND_BLOCKS =
    '      object tvOrdersINTERNAL: TcxGridDBColumn' + NL +
    '        Caption = ''Internal''' + NL +
    '        DataBinding.FieldName = ''INTERNAL''' + NL +
    '        Options.Editing = False' + NL +
    '      end' + NL +
    '      object tvOrdersSUMQTY: TcxGridDBColumn' + NL +
    '        Caption = ''Sum''' + NL +
    '        DataBinding.FieldName = ''SUMQTY''' + NL +
    '        Options.Editing = False' + NL +
    '      end' + NL +
    '      object tvOrdersSTATUS_NAME: TcxGridDBColumn' + NL +
    '        Caption = ''Status''' + NL +
    '        DataBinding.FieldName = ''STATUS_NAME''' + NL +
    '      end' + NL;
  KIND_ITEMS =
    '      item' + NL +
    '        FieldName = ''INTERNAL''' + NL +
    '        ReadOnly = True' + NL +
    '        Title.Caption = ''Internal''' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''SUMQTY''' + NL +
    '        ReadOnly = True' + NL +
    '        Title.Caption = ''Sum''' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''STATUS_NAME''' + NL +
    '        Title.Caption = ''Status''' + NL +
    '      end>';
  NOTE_AGG = 'every row shows the same value';
  KIND_NEW = 3; { the three rows of the test, each a new column }
var
  VForm: TGridCopyForm;
  VRows: TArray<TGridWriteRow>;
  VPlan: TGridWritePlan;
  VText: string;
begin
  VForm := Fixture;
  VRows := [Row('INTERNAL', frkInternalCalc, 'Internal', 0), Row('SUMQTY', frkAggregate, 'Sum', 0),
    Row('STATUS_NAME', frkLookup, 'Status', 0)];
  VPlan := PlanGridWrite(VForm, Request('tvOrders', VRows));
  VText := string.Join('|', RenderGridWriteText(VPlan));
  Check('K1 a cxGrid view: internal-calc, aggregate and lookup each get a column, none blocked',
    (Length(VPlan.Changes) = KIND_NEW) and (Length(EveryNewId(VPlan)) = KIND_NEW), VText);
  Check('K2 the plan names the kinds and the aggregate''s note',
    VText.Contains('TcxGridDBColumn INTERNAL (internal calculated)') and VText.Contains('TcxGridDBColumn SUMQTY (aggregate)')
    and VText.Contains(NOTE_AGG) and VText.Contains('TcxGridDBColumn STATUS_NAME (lookup)'), VText);
  CheckText('K3 internal-calc and aggregate columns are read-only; the lookup column has no editor of its own (the grid ' +
    'takes the lookup list from the field: cxDBLookupEdit.pas GetLookupField / cxEditDBRegisteredRepositoryItems)',
    OutputOf(ApplyGridWrite(VPlan, EveryNewId(VPlan)), '.dfm'),
    Text(VForm.DfmBytes).Replace(QTY_ANCHOR, QTY_ANCHOR + KIND_BLOCKS));
  VPlan := PlanGridWrite(VForm, Request('DBGrid1', VRows));
  VText := string.Join('|', RenderGridWriteText(VPlan));
  Check('K4 a TDBGrid: the three are offered too, none blocked, the aggregate''s note',
    (Length(EveryNewId(VPlan)) = KIND_NEW) and VText.Contains(NOTE_AGG), VText);
  CheckText('K5 TDBGrid items: internal-calc and aggregate ReadOnly = True, lookup as a data field',
    OutputOf(ApplyGridWrite(VPlan, EveryNewId(VPlan)), '.dfm'),
    Text(VForm.DfmBytes).Replace(GRID1_ANCHOR, '        Visible = True' + NL + '      end' + NL + KIND_ITEMS));
end;

{ ---- selection and refusals ---- }

procedure TestSelectAndRefusals;
var
  VPlan, VOther: TGridWritePlan;
  VIds: TArray<Integer>;
  VForm: TGridCopyForm;
  VRows: TArray<TGridWriteRow>;
  VOutputs: TArray<TDfmwOutput>;
begin
  VPlan := PlanOf('tvOrders');
  VIds := SelectGridWrite(VPlan, ['# plan ' + VPlan.PlanId, '', '# a comment', '3']);
  Check('S1 a selection file of this plan', (Length(VIds) = 1) and (VIds[0] = 3));
  VOutputs := ApplyGridWrite(VPlan, VIds);
  Check('S2 only the chosen column is written',
    OutputOf(VOutputs, '.dfm').Contains('object tvOrdersPRICE') and not OutputOf(VOutputs, '.dfm').Contains('object tvOrdersID'));
  CheckRaises('S3 a selection of another plan', procedure begin SelectGridWrite(VPlan, ['# plan 0123456789abcdef', '1']); end,
    EGridWriteError, 'the selection is of plan 0123456789abcdef');
  VOther := PlanOf('DBGrid1');
  CheckRaises('S4 a blocked change named by id', procedure begin SelectGridWrite(VOther, ['2']); end, EFrChangeSetError, 'change 2 is blocked');
  CheckRaises('S5 applying a blocked change', procedure begin ApplyGridWrite(VOther, [2]); end, EGridWriteError, 'change 2 is blocked');
  CheckRaises('S6 an id the plan does not have', procedure begin ApplyGridWrite(VOther, [99]); end, EGridWriteError, 'no change 99');
  CheckRaises('R1 a view the form does not have', procedure begin PlanOf('tvNone'); end, EGridWriteError, 'no grid view tvNone');
  CheckRaises('R2 a component that is no grid of the slice', procedure begin PlanOf('memOrders'); end, EGridWriteError,
    'memOrders is a TFDMemTable');
  VForm := Fixture;
  VForm.UnitBytes := nil;
  VForm.UnitFile := '';
  VOther := PlanGridWrite(VForm, Request('tvOrders', FixtureRows));
  Check('R3 no unit: every cxGrid column is blocked (it needs its declaration)',
    (Length(VOther.Changes) = TV_NEW) and (VOther.Changes[0].Blocked = 'no unit: a new column needs its declaration in the form class')
    and (Length(EveryNewId(VOther)) = 0));
  VForm := Fixture;
  VForm.UnitBytes := TEncoding.ANSI.GetBytes(Text(VForm.UnitBytes).Replace('cxGraphics, ', ''));
  VOther := PlanGridWrite(VForm, Request('tvOrders', FixtureRows));
  Check('R4 a unit that does not use cxGraphics: the graphic entry is blocked, the text entry is not',
    (VOther.Changes[1].Blocked = 'the interface section of the unit does not use cxGraphics (OnCustomDrawCell)')
    and (VOther.Changes[TV_NEW - 1].Blocked = ''), string.Join('|', RenderGridWriteText(VOther)));
  VRows := FixtureRows;
  VRows[2].DrawCellBody := 'if {{NOSUCH}}.IsNull then Exit;';
  VOther := PlanGridWrite(Fixture, Request('tvOrders', VRows));
  Check('R5 a handler macro the dataset cannot resolve blocks the column', VOther.Changes[1].Blocked.Contains('NOSUCH'),
    VOther.Changes[1].Blocked);
  VRows := [Row('PRICE', frkData, 'Price', 0)];
  VRows[0].ColumnName := 'colPrice';
  VOther := PlanGridWrite(Fixture, Request('tvOrders', VRows));
  Check('R6 the COLUMN_NAME the repository holds names the new column',
    (Length(VOther.Changes) = 1) and (VOther.Changes[0].Target = 'uGridWrite.dfm colPrice'));
  VRows := [Row('STATUS_ICON', frkGraphical, '', 0)];
  VRows[0].UnboundKind := fukGraphic;
  VRows[0].ColumnName := 'tvOrdersQTY';
  VOther := PlanGridWrite(Fixture, Request('tvOrders', VRows));
  Check('R7 a column whose name the repository holds for the row stands for it (no field needed)', Length(VOther.Changes) = 0);
  VRows := [Row('tvOrdersID', frkData, '', 0)];
  VRows[0].FieldName := 'X';
  VRows[0].ColumnName := 'cxGrid1';
  VOther := PlanGridWrite(Fixture, Request('tvOrders', VRows));
  Check('R8 a stored name another component has: a number is added',
    (Length(VOther.Changes) = 1) and (VOther.Changes[0].Target = 'uGridWrite.dfm cxGrid11'), VOther.Changes[0].Target);
end;

{ ---- banded and layout views (1.61 FR2-VIEWS-W) ---- }

const
  BANDS_WANT =
    '      Bands = <' + NL +
    '        item' + NL +
    '          Caption = ''Order''' + NL +
    '          Width = 200' + NL +
    '        end' + NL +
    '        item' + NL +
    '          Caption = ''Amounts''' + NL +
    '          Options.Moving = False' + NL +
    '        end' + NL +
    '        item' + NL +
    '          Caption = ''Detail''' + NL +
    '          Position.BandIndex = 1' + NL +
    '          Width = 80' + NL +
    '        end>' + NL;
  BANDED_QTY =
    '      object bvOrdersQTY: TcxGridDBBandedColumn' + NL +
    '        Caption = ''Qty''' + NL +
    '        DataBinding.FieldName = ''QTY''' + NL +
    '        Position.BandIndex = 2' + NL +
    '        Position.ColIndex = 1' + NL +
    '        Position.LineCount = 2' + NL +
    '      end' + NL;
  BANDED_NOTE =
    '      object bvOrdersNOTE: TcxGridDBBandedColumn' + NL +
    '        Caption = ''Note''' + NL +
    '        DataBinding.FieldName = ''NOTE''' + NL +
    '        Position.BandIndex = 0' + NL +
    '        Position.RowIndex = 1' + NL +
    '      end' + NL;
  LAYOUT_QTY =
    '      object lvOrdersQTY: TcxGridDBLayoutViewItem' + NL +
    '        Caption = ''Qty''' + NL +
    '        DataBinding.FieldName = ''QTY''' + NL +
    '        LayoutItem = lvOrdersLayoutItem2' + NL +
    '      end' + NL;
  LAYOUT_GROUP2 =
    '      object lvOrdersGroup2: TdxLayoutGroup' + NL +
    '        Parent = lvOrdersGroup_Root' + NL +
    '        CaptionOptions.Text = ''Extra''' + NL +
    '        LayoutDirection = ldHorizontal' + NL +
    '        SizeOptions.Width = 120' + NL +
    '        Index = 1' + NL +
    '      end' + NL;
  LAYOUT_BOX2 =
    '      object lvOrdersLayoutItem2: TcxGridLayoutItem' + NL +
    '        Parent = lvOrdersGroup2' + NL +
    '        AlignHorz = ahClient' + NL +
    '        Index = 0' + NL +
    '      end' + NL;
  LAYOUT_BOX3 =
    '      object lvOrdersLayoutItem3: TcxGridLayoutItem' + NL +
    '        Parent = lvOrdersGroup1' + NL +
    '        Index = 1' + NL +
    '      end' + NL;

function ViewsForm: TGridCopyForm;
var
  VDir: string;
begin
  VDir := TPath.GetFullPath(TPath.Combine(GFixtures, '..\gridviews'));
  Result := Default(TGridCopyForm);
  Result.DfmFile := TPath.Combine(VDir, 'uGridPlace.dfm');
  Result.DfmBytes := TFile.ReadAllBytes(Result.DfmFile);
  Result.UnitFile := TPath.Combine(VDir, 'uGridPlace.pas');
  Result.UnitBytes := TFile.ReadAllBytes(Result.UnitFile);
end;

function Cont(const pName: string; pKind: TFrContainerKind; pIndex: Integer; const pParent, pCaption: string;
  pWidth: Integer; const pProps: string): TFrGridContainer;
begin
  Result := Default(TFrGridContainer);
  Result.Name := pName;
  Result.Kind := pKind;
  Result.Index := pIndex;
  Result.ParentName := pParent;
  Result.Caption := pCaption;
  Result.Width := pWidth;
  Result.Properties := pProps;
end;

function PlacedRow(const pField, pCaption, pContainer: string; pRowIndex, pColIndex: Integer; const pLayout: string): TGridWriteRow;
begin
  Result := Row(pField, frkData, pCaption, 0);
  Result.ContainerName := pContainer;
  Result.RowIndex := pRowIndex;
  Result.ColIndex := pColIndex;
  Result.Layout := pLayout;
end;

function ViewsRequest(const pView: string; const pRows: TArray<TGridWriteRow>;
  const pContainers: TArray<TFrGridContainer>): TGridWriteRequest;
begin
  Result := Request(pView, pRows);
  Result.Containers := pContainers;
end;

function BandedRows: TArray<TGridWriteRow>;
begin
  Result := [PlacedRow('ID', 'Id', 'Band0', 0, 0, ''), PlacedRow('QTY', 'Qty', 'Band2', 0, 1, 'Position.LineCount = 2'),
    PlacedRow('NOTE', 'Note', 'Band0', 1, 0, '')];
end;

function BandedContainers: TArray<TFrGridContainer>;
begin
  Result := [Cont('Band0', fckBand, 0, '', 'Order', 200, ''), Cont('Band1', fckBand, 1, '', 'Amounts', 0, 'Options.Moving = False'),
    Cont('Band2', fckBand, 2, 'Band1', 'Detail', 80, '')];
end;

function LayoutRows: TArray<TGridWriteRow>;
begin
  Result := [PlacedRow('ID', 'Id', 'lvOrdersGroup1', 0, 0, 'LayoutItem = lvOrdersLayoutItem1'),
    PlacedRow('QTY', 'Qty', 'lvOrdersGroup2', 0, 0, 'LayoutItem = lvOrdersLayoutItem2' + NL + 'AlignHorz = ahClient' + NL + 'Index = 0'),
    PlacedRow('NOTE', 'Note', 'lvOrdersGroup1', 0, 0, 'LayoutItem = lvOrdersLayoutItem3' + NL + 'Index = 1')];
end;

function LayoutContainers: TArray<TFrGridContainer>;
begin
  Result := [Cont('lvOrdersGroup_Root', fckGroup, -1, '', 'Template Card', 0, ''),
    Cont('lvOrdersGroup1', fckGroup, 0, 'lvOrdersGroup_Root', 'Main', 0, ''),
    Cont('lvOrdersGroup2', fckGroup, 1, 'lvOrdersGroup_Root', 'Extra', 120, 'LayoutDirection = ldHorizontal')];
end;

function ChangeCount(const pPlan: TGridWritePlan; pBlocked: Boolean): Integer;
var
  VChange: TFrChange;
begin
  Result := 0;
  for VChange in pPlan.Changes do
    if (VChange.Blocked <> '') = pBlocked then
      Inc(Result);
end;

procedure TestBanded;
var
  VForm, VAgain: TGridCopyForm;
  VPlan, VSecond, VOther: TGridWritePlan;
  VOutputs: TArray<TDfmwOutput>;
  VDfm, VPas, VText: string;
  VRows: TArray<TGridWriteRow>;
  VJson: TJSONObject;
begin
  VForm := ViewsForm;
  VPlan := PlanGridWrite(VForm, ViewsRequest('bvOrders', BandedRows, BandedContainers));
  Check('B1 a banded view is a view of the slice: class, ID stands, 2 inserts (QTY, NOTE), none blocked',
    (VPlan.ViewClass = fgvCxGridDBBandedTableView) and (Length(VPlan.Changes) = 2) and (ChangeCount(VPlan, True) = 0),
    string.Join('|', RenderGridWriteText(VPlan)));
  Check('B2 the change names the class and the band',
    (VPlan.Changes[0].NewValue = 'TcxGridDBBandedColumn QTY in Band2') and (VPlan.Changes[1].NewValue = 'TcxGridDBBandedColumn NOTE in Band0'),
    VPlan.Changes[0].NewValue);
  Check('B3 the plan adds Band1 and Band2 (the view has Band0), by index',
    (Length(VPlan.Containers) = 2) and (VPlan.Containers[0].Name = 'Band1') and (VPlan.Containers[1].Name = 'Band2')
    and (VPlan.Containers[1].ParentName = 'Band1'), IntToStr(Length(VPlan.Containers)));
  Check('B4 the existing column carries its placement',
    (VPlan.Columns[0].ContainerName = 'Band0') and (VPlan.Columns[0].RowIndex = 0) and (VPlan.Columns[0].ColIndex = 0)
    and not VPlan.IsNew[0] and (VPlan.Columns[1].ContainerName = 'Band2') and (VPlan.Columns[1].ColIndex = 1)
    and (VPlan.Columns[1].Layout = 'Position.LineCount = 2'));
  VJson := TJSONObject.ParseJSONValue(RenderGridWriteJson(VPlan)) as TJSONObject;
  try
    Check('B5 JSON: column placement and the containers the plan adds',
      (VJson <> nil) and (VJson.GetValue<TJSONArray>('columns').Items[1].GetValue<string>('container') = 'Band2')
      and (VJson.GetValue<TJSONArray>('columns').Items[1].GetValue<Integer>('colIndex') = 1)
      and (VJson.GetValue<TJSONArray>('columns').Items[1].GetValue<string>('layout') = 'Position.LineCount = 2')
      and (VJson.GetValue<TJSONArray>('containers').Count = 2)
      and (VJson.GetValue<TJSONArray>('containers').Items[1].GetValue<string>('parent') = 'Band1')
      and VJson.GetValue<TJSONArray>('containers').Items[1].GetValue<Boolean>('new'), if VJson = nil then 'no JSON' else VJson.ToJSON);
  finally
    VJson.Free;
  end;
  VOutputs := ApplyGridWrite(VPlan, EveryNewId(VPlan));
  VDfm := OutputOf(VOutputs, '.dfm');
  Check('B6 the DFM: the two Bands items added after Band0 (Caption, other lines, parent, Width), old item byte for byte',
    VDfm.Contains(BANDS_WANT), Shown(VDfm));
  Check('B7 the DFM: the two columns with Position.BandIndex / ColIndex / the Layout line / RowIndex',
    VDfm.Contains(BANDED_QTY) and VDfm.Contains(BANDED_NOTE) and VDfm.Contains('object bvOrdersID: TcxGridDBBandedColumn'), Shown(VDfm));
  Check('B8 nothing else changed: the layout view and the dataset are as in the fixture',
    VDfm.Contains(Copy(Text(VForm.DfmBytes), Text(VForm.DfmBytes).IndexOf('    object lvOrders'), MaxInt)));
  VPas := OutputOf(VOutputs, '.pas');
  Check('B9 the unit declares the two columns as TcxGridDBBandedColumn',
    VPas.Contains('    bvOrdersQTY: TcxGridDBBandedColumn;') and VPas.Contains('    bvOrdersNOTE: TcxGridDBBandedColumn;'), Shown(VPas));
  VAgain := VForm;
  VAgain.DfmBytes := VOutputs[0].NewBytes;
  VAgain.UnitBytes := VOutputs[1].NewBytes;
  VSecond := PlanGridWrite(VAgain, ViewsRequest('bvOrders', BandedRows, BandedContainers));
  Check('B10 a second write has nothing to do', Length(VSecond.Changes) = 0, string.Join('|', RenderGridWriteText(VSecond)));
  { negative controls }
  VOther := PlanGridWrite(VForm, ViewsRequest('bvOrders', [PlacedRow('QTY', 'Qty', 'Band0', 0, 1, '')], nil));
  Check('B11 control: a band the form has needs no Bands item', (Length(VOther.Containers) = 0) and (Length(VOther.Steps[0].Bands) = 0));
  VOther := PlanGridWrite(VForm, ViewsRequest('bvOrders', [PlacedRow('QTY', 'Qty', 'Band3', 0, 0, '')], nil));
  Check('B12 a band the repository has no row for becomes empty items up to its index (Band1, Band2, Band3)',
    (Length(VOther.Steps[0].Bands) = 3) and (VOther.Steps[0].Bands[2].Lines[0] = 'item') and (Length(VOther.Steps[0].Bands[2].Lines) = 2));
  VOther := PlanGridWrite(VForm, ViewsRequest('bvOrders', [PlacedRow('QTY', 'Qty', 'notaband', 0, 0, '')], nil));
  Check('B13 a container that is no Band<n> blocks the column', VOther.Changes[0].Blocked.Contains('is no band'), VOther.Changes[0].Blocked);
  VRows := [PlacedRow('QTY', 'Qty', '', 0, 0, 'Position.LineCount = 3')];
  VOther := PlanGridWrite(VForm, ViewsRequest('bvOrders', VRows, nil));
  VText := string.Join('|', VOther.Steps[0].Lines);
  Check('B14 (1.62 GRIDPROP re-pin) a column without a band is PLACED: Band0 (band of the last column), ColIndex 1 after bvOrdersID, its other Position lines kept',
    VText.Contains('|  Position.BandIndex = 0|  Position.ColIndex = 1|  Position.LineCount = 3|end') and (VOther.Changes[0].NewValue
    = 'TcxGridDBBandedColumn QTY in Band0'), VText);
  Check('B14b (1.62 GRIDPROP re-pin) the placed column says in its note where it was put and that the repository places it in no band',
    VOther.Notes[0].Contains('no band in the repository') and VOther.Notes[0].Contains('placed in Band0 after its last column'), VOther.Notes[0]);
  VOther := PlanGridWrite(VForm, ViewsRequest('bvOrders', [PlacedRow('QTY', 'Qty', '', 0, 0, ''),
    PlacedRow('NOTE', 'Note', '', 0, 0, '')], nil));
  Check('B17 (1.62) two unplaced columns go one after the other: ColIndex 1, then 2 (the columns this plan adds count)',
    string.Join('|', VOther.Steps[0].Lines).Contains('Position.ColIndex = 1')
    and string.Join('|', VOther.Steps[1].Lines).Contains('Position.ColIndex = 2'), string.Join('|', VOther.Steps[1].Lines));
  VAgain := VForm;
  VAgain.DfmBytes := TEncoding.ANSI.GetBytes(Text(VForm.DfmBytes).Replace('      Bands = <' + NL + '        item' + NL
    + '          Caption = ''Order''' + NL + '          Width = 200' + NL + '        end>' + NL, '')
    .Replace('        Position.BandIndex = 0' + NL + '        Position.ColIndex = 0' + NL + '        Position.RowIndex = 0' + NL, ''));
  VOther := PlanGridWrite(VAgain, ViewsRequest('bvOrders', [PlacedRow('QTY', 'Qty', '', 0, 0, '')], nil));
  Check('B18 (1.62) a view with no Bands: the column goes into a new Band0 (one Bands item), ColIndex 0',
    (Length(VOther.Steps) = 1) and (Length(VOther.Steps[0].Bands) = 1) and (VOther.Steps[0].Bands[0].Index = 0)
    and string.Join('|', VOther.Steps[0].Lines).Contains('Position.BandIndex = 0')
    and not string.Join('|', VOther.Steps[0].Lines).Contains('ColIndex'), string.Join('|', VOther.Steps[0].Lines));
  VDfm := OutputOf(ApplyGridWrite(VOther, EveryNewId(VOther)), '.dfm');
  Check('B18b the written DFM gets Bands = < item end > and the placed column (the RTL converts it)',
    VDfm.Contains('      Bands = <' + NL + '        item' + NL + '        end>') and VDfm.Contains('Position.BandIndex = 0'), Shown(VDfm));
  VOther := PlanGridWrite(VForm, ViewsRequest('bvOrders', [PlacedRow('QTY', 'Qty', 'Band2', 0, 0, '')],
    [Cont('Band1', fckBand, 1, '', 'A', 0, ''), Cont('Band2', fckBand, 2, 'Band1', 'D', 0, 'Position.ColIndex = 1')]));
  VText := string.Join(NL, VOther.Steps[0].Bands[High(VOther.Steps[0].Bands)].Lines);
  Check('B16 REVFIX: a band item writes Position.BandIndex BEFORE its other Position lines (ColIndex is read relative to the parent band)',
    (VText.IndexOf('Position.BandIndex') >= 0) and (VText.IndexOf('Position.ColIndex') > VText.IndexOf('Position.BandIndex')), VText);
  VAgain := VForm;
  VAgain.UnitBytes := TEncoding.ANSI.GetBytes(Text(VForm.UnitBytes).Replace('cxGridDBBandedTableView, ', ''));
  VOther := PlanGridWrite(VAgain, ViewsRequest('bvOrders', BandedRows, BandedContainers));
  Check('B15 a unit that does not use cxGridDBBandedTableView blocks the columns',
    (ChangeCount(VOther, True) = 2) and VOther.Changes[0].Blocked.Contains('does not use cxGridDBBandedTableView'),
    VOther.Changes[0].Blocked);
end;

procedure TestLayout;
var
  VForm, VAgain: TGridCopyForm;
  VPlan, VSecond, VOther: TGridWritePlan;
  VDraw: TGridWriteRow;
  VOutputs: TArray<TDfmwOutput>;
  VDfm, VPas: string;
  VJson: TJSONObject;
begin
  VForm := ViewsForm;
  VPlan := PlanGridWrite(VForm, ViewsRequest('lvOrders', LayoutRows, LayoutContainers));
  Check('V1 a layout view is a view of the slice: class, ID stands, 2 inserts (QTY, NOTE), none blocked',
    (VPlan.ViewClass = fgvCxGridDBLayoutView) and (Length(VPlan.Changes) = 2) and (ChangeCount(VPlan, True) = 0),
    string.Join('|', RenderGridWriteText(VPlan)));
  Check('V2 the plan adds the group Group2 only (Group_Root and Group1 are in the form); the existing item shows its group',
    (Length(VPlan.Containers) = 1) and (VPlan.Containers[0].Name = 'lvOrdersGroup2') and (VPlan.Containers[0].Kind = fckGroup)
    and (VPlan.Columns[0].ContainerName = 'lvOrdersGroup1') and not VPlan.IsNew[0], IntToStr(Length(VPlan.Containers)));
  VOutputs := ApplyGridWrite(VPlan, EveryNewId(VPlan));
  VDfm := OutputOf(VOutputs, '.dfm');
  Check('V3 the DFM: the new items with LayoutItem, the new group, the two TcxGridLayoutItem (Parent = the group)',
    VDfm.Contains(LAYOUT_QTY) and VDfm.Contains(LAYOUT_GROUP2) and VDfm.Contains(LAYOUT_BOX2) and VDfm.Contains(LAYOUT_BOX3), Shown(VDfm));
  Check('V4 the group is written once, before the layout items that sit in it',
    (VDfm.IndexOf('object lvOrdersGroup2') >= 0) and (VDfm.IndexOf('object lvOrdersGroup2') < VDfm.IndexOf('object lvOrdersLayoutItem2'))
    and (VDfm.IndexOf('object lvOrdersGroup2') = VDfm.LastIndexOf('object lvOrdersGroup2')));
  VPas := OutputOf(VOutputs, '.pas');
  Check('V5 the unit declares the items, the group and the layout items',
    VPas.Contains('    lvOrdersQTY: TcxGridDBLayoutViewItem;') and VPas.Contains('    lvOrdersGroup2: TdxLayoutGroup;')
    and VPas.Contains('    lvOrdersLayoutItem2: TcxGridLayoutItem;') and VPas.Contains('    lvOrdersLayoutItem3: TcxGridLayoutItem;'),
    Shown(VPas));
  VAgain := VForm;
  VAgain.DfmBytes := VOutputs[0].NewBytes;
  VAgain.UnitBytes := VOutputs[1].NewBytes;
  VSecond := PlanGridWrite(VAgain, ViewsRequest('lvOrders', LayoutRows, LayoutContainers));
  Check('V6 a second write has nothing to do', Length(VSecond.Changes) = 0, string.Join('|', RenderGridWriteText(VSecond)));
  VJson := TJSONObject.ParseJSONValue(RenderGridWriteJson(VPlan)) as TJSONObject;
  try
    Check('V7 JSON: the group in containers (kind group, parent, width), the item''s container',
      (VJson <> nil) and (VJson.GetValue<TJSONArray>('containers').Items[0].GetValue<string>('kind') = 'group')
      and (VJson.GetValue<TJSONArray>('containers').Items[0].GetValue<string>('parent') = 'lvOrdersGroup_Root')
      and (VJson.GetValue<TJSONArray>('containers').Items[0].GetValue<Integer>('width') = 120)
      and (VJson.GetValue<TJSONArray>('columns').Items[1].GetValue<string>('container') = 'lvOrdersGroup2'),
      if VJson = nil then 'no JSON' else VJson.ToJSON);
  finally
    VJson.Free;
  end;
  { negative controls }
  VOther := PlanGridWrite(VForm, ViewsRequest('lvOrders', LayoutRows, nil));
  Check('V8 a group the repository has no row for blocks the column that needs it, not the others',
    (VOther.Changes[0].Blocked.Contains('lvOrdersGroup2 is not in the repository')) and (VOther.Changes[1].Blocked = ''),
    string.Join('|', RenderGridWriteText(VOther)));
  VOther := PlanGridWrite(VForm, ViewsRequest('lvOrders', [PlacedRow('QTY', 'Qty', 'lvOrdersLayoutItem1', 0, 0, '')], LayoutContainers));
  Check('V9 a container that is another kind of component blocks the column',
    VOther.Changes[0].Blocked.Contains('not a layout group'), VOther.Changes[0].Blocked);
  VOther := PlanGridWrite(VForm, ViewsRequest('lvOrders', [Row('QTY', frkData, 'Qty', 0)], nil));
  Check('V10 a row with no placement is added as an item without LayoutItem',
    (VOther.Changes[0].Blocked = '') and (Length(VOther.Steps[0].Boxes) = 0) and (Length(VOther.Containers) = 0));
  Check('V10b REVFIX: the unplaced item says in its note that the view does not show it until it is placed',
    VOther.Notes[0].Contains('no layout group'), VOther.Notes[0]);
  VDraw := Row('STATUS_ICON', frkGraphical, 'State', 0);
  VDraw.UnboundKind := fukGraphic;
  VDraw.DrawCellBody := DRAW_BODY;
  VOther := PlanGridWrite(VForm, ViewsRequest('lvOrders', [VDraw], nil));
  Check('V12 REVFIX: a layout view item takes OnCustomDrawCell (published on TcxCustomGridTableItem, as repo gen-events writes it)',
    (VOther.Changes[0].Blocked = '') and VOther.Changes[0].NewValue.Contains('OnCustomDrawCell'), VOther.Changes[0].Blocked + ' / ' + VOther.Changes[0].NewValue);
  VOther := PlanGridWrite(VForm, ViewsRequest('lvOrders', [PlacedRow('QTY', 'Qty', 'lvOrdersAuto1', 0, 0, '')],
    LayoutContainers + [Cont('lvOrdersAuto1', fckGroup, 0, 'lvOrdersGroup_Root', '', 0, 'AutoCreated = True')]));
  Check('V13 REVFIX: a stored auto-created group (AutoCreated = True) is written back as a TdxLayoutAutoCreatedGroup',
    (VOther.Changes[0].Blocked = '') and (Length(VOther.Steps) = 1) and (Length(VOther.Steps[0].Groups) >= 1)
    and (VOther.Steps[0].Groups[High(VOther.Steps[0].Groups)].Lines[0] = 'object lvOrdersAuto1: TdxLayoutAutoCreatedGroup'),
    VOther.Changes[0].Blocked);  VAgain := VForm;
  VAgain.UnitBytes := TEncoding.ANSI.GetBytes(Text(VForm.UnitBytes).Replace('cxGridLayoutView, ', ''));
  VOther := PlanGridWrite(VAgain, ViewsRequest('lvOrders', LayoutRows, LayoutContainers));
  Check('V11 a unit that does not use cxGridLayoutView blocks the columns with a layout item',
    VOther.Changes[0].Blocked.Contains('does not use cxGridLayoutView'), VOther.Changes[0].Blocked);
end;

procedure TestTableViewIgnoresPlacement;
var
  VPlain, VPlaced: TArray<TGridWriteRow>;
  VForm: TGridCopyForm;
  VA, VB: TArray<TDfmwOutput>;
  VPlanA, VPlanB: TGridWritePlan;
  VI: Integer;
begin
  VForm := Fixture;
  VPlain := FixtureRows;
  VPlaced := FixtureRows;
  for VI := 0 to High(VPlaced) do
  begin
    VPlaced[VI].ContainerName := 'Band1';
    VPlaced[VI].RowIndex := 2;
    VPlaced[VI].ColIndex := 3;
    VPlaced[VI].Layout := 'Position.LineCount = 2';
  end;
  VPlanA := PlanGridWrite(VForm, Request('tvOrders', VPlain));
  VPlanB := PlanGridWrite(VForm, ViewsRequest('tvOrders', VPlaced, [Cont('Band1', fckBand, 1, '', 'x', 0, '')]));
  VA := ApplyGridWrite(VPlanA, EveryNewId(VPlanA));
  VB := ApplyGridWrite(VPlanB, EveryNewId(VPlanB));
  Check('T1 a table view ignores placement and containers: the same plan, the same bytes',
    (VPlanA.PlanId = VPlanB.PlanId) and (Length(VPlanB.Containers) = 0) and (Text(VA[0].NewBytes) = Text(VB[0].NewBytes))
    and (Text(VA[1].NewBytes) = Text(VB[1].NewBytes)));
  CheckRaises('T2 a TFDMemTable is still no view', procedure begin PlanGridWrite(VForm, Request('memOrders', nil)); end,
    EGridWriteError, 'not a TcxGridDBTableView, TcxGridDBBandedTableView, TcxGridDBLayoutView, TFDGPGridTableView or TDBGrid');
end;

{ ---- the repository side ---- }

procedure Exec(pConn: TFDConnection; const pSql: string);
begin
  pConn.ExecSQL(pSql);
end;

function NullIfEmpty(const pText: string): Variant;
begin
  if pText = '' then
    Result := Null
  else
    Result := pText;
end;

procedure InsertField(pConn: TFDConnection; const pTable, pField: string; const pKind: Variant; const pLabel: string;
  pWidth: Integer; const pUnbound, pText, pDraw: string);
begin
  pConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "DISPLAY_LABEL", "DISPLAY_WIDTH", ' +
    '"UNBOUND_KIND", "GRID_DISPLAYTEXT_BODY", "GRID_DRAWCELL_BODY") VALUES (:T, :F, :K, :L, :W, :U, :X, :D)',
    [pTable, pField, pKind, pLabel, pWidth, NullIfEmpty(pUnbound), NullIfEmpty(pText), NullIfEmpty(pDraw)],
    [ftString, ftString, ftInteger, ftString, ftInteger, ftString, ftString, ftString]);
end;

function Keyed(const pForm, pView: string; const pContainer: TFrGridContainer): TFrGridContainer;
begin
  Result := pContainer;
  Result.FormName := pForm;
  Result.ViewName := pView;
end;

{ The stored banded and layout columns and their bands / groups of the views fixture (form frmPlace). }
procedure MakePlacedRepo(pConn: TFDConnection);
var
  VCont: TFrGridContainer;
  VBands, VGroups: TArray<TFrGridContainer>;
begin
  Exec(pConn, 'INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
    '"COLUMN_INDEX", "VIEW_CLASS", "CONTAINER_NAME", "ROW_INDEX", "COL_INDEX", "LAYOUT") VALUES (''frmPlace'', ''bvOrders'', ' +
    '''bvOrdersQTY'', ''ORDERS'', ''QTY'', 0, ''TcxGridDBBandedTableView'', ''Band2'', 0, 1, ''Position.LineCount = 2'')');
  Exec(pConn, 'INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
    '"COLUMN_INDEX", "VIEW_CLASS", "CONTAINER_NAME", "LAYOUT") VALUES (''frmPlace'', ''lvOrders'', ''lvOrdersQTY'', ''ORDERS'', ' +
    '''QTY'', 0, ''TcxGridDBLayoutView'', ''lvOrdersGroup2'', ''LayoutItem = lvOrdersLayoutItem2'' || char(13, 10) || ''AlignHorz = ahClient'')');
  VBands := nil;
  for VCont in BandedContainers do
    VBands := VBands + [Keyed('frmPlace', 'bvOrders', VCont)];
  SaveGridContainers(pConn, 'frmPlace', 'bvOrders', VBands);
  VGroups := nil;
  for VCont in LayoutContainers do
    VGroups := VGroups + [Keyed('frmPlace', 'lvOrders', VCont)];
  SaveGridContainers(pConn, 'frmPlace', 'lvOrders', VGroups);
end;
{ The schema-6 repository of the fixture rows (table ORDERS) plus rows the loader must leave out. }
procedure MakeRepo(const pPath: string; pVersion: Integer = REPO_SCHEMA_VERSION);
var
  VConn: TFDConnection;
begin
  if TFile.Exists(pPath) then
    TFile.Delete(pPath);
  CreateRepository(pPath, pVersion);
  VConn := OpenRepository(pPath, False);
  try
    InsertField(VConn, 'ORDERS', 'ID', Null, 'Id', 40, '', '', ''); { 40 characters: must not become 40 pixels }
    InsertField(VConn, 'OTHER', 'X', 1, 'X', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'QTY', 1, 'Qty', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'STATUS_ICON', 10, 'State', 24, 'graphic', '', DRAW_BODY);
    InsertField(VConn, 'ORDERS', 'PRICE', 1, 'Price', 12, '', '', '');
    InsertField(VConn, 'ORDERS', 'TOTAL', 2, 'Total', 0, '', '', '');
    { 1.65 FR165: internal-calc and aggregate fields are offered now; they live in their own table so that the ORDERS
      pins (and the 1.61 P1 goldens made from them) keep their meaning }
    InsertField(VConn, 'ORDER_TOTALS', 'INTERNAL', 4, 'Internal', 0, '', '', '');
    InsertField(VConn, 'ORDER_TOTALS', 'SUMQTY', 5, 'Sum', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'STATUS_NAME', 3, 'Status', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'NOTE', 1, 'Note', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'LABEL_TEXT', 10, 'Label', 80, 'text', TEXT_BODY, '');
    Exec(VConn, 'INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
      '"COLUMN_INDEX", "VIEW_CLASS", "PROPERTIES_CLASS_NAME", "PROPERTIES", "WIDTH") VALUES (''frmWrite'', ''tvOrders'', ''tvOrdersPRICE'', ' +
      '''ORDERS'', ''PRICE'', 0, ''TcxGridDBTableView'', ''TcxSpinEditProperties'', ''Properties.ValueType = vtFloat'', 72)');
    Exec(VConn, 'INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
      '"COLUMN_INDEX", "VIEW_CLASS", "CAPTION", "WIDTH") VALUES (''frmWrite'', ''tvOther'', ''tvOtherTOTAL'', ' +
      '''ORDERS'', ''TOTAL'', 0, ''TcxGridDBTableView'', ''Sum total'', 99)');
    MakePlacedRepo(VConn);
  finally
    VConn.Free;
  end;
end;

function RowNames(const pRows: TArray<TGridWriteRow>): string;
var
  VRow: TGridWriteRow;
begin
  Result := '';
  for VRow in pRows do
    Result := Result + VRow.FieldName + ',';
end;

procedure TestLoader;
var
  VPath: string;
  VConn: TFDConnection;
  VRows: TArray<TGridWriteRow>;
  VContainers: TArray<TFrGridContainer>;
begin
  VPath := TPath.Combine(TPath.GetTempPath, Format('drag-lint-gridwrite-%d.dlrepo', [GetCurrentProcessId]));
  MakeRepo(VPath);
  try
    VConn := OpenRepository(VPath, True);
    try
      VRows := LoadGridWriteRows(VConn, 'frmWrite', 'tvOrders', 'orders');
      CheckText('L1 rows of the table with kinds data / calc / lookup / unbound; the stored column first, then rowid order',
        RowNames(VRows), 'PRICE,ID,QTY,STATUS_ICON,TOTAL,STATUS_NAME,NOTE,LABEL_TEXT,');
      Check('L2 the stored row: its COLUMN_NAME, editor and WIDTH; the others: label, no column name, no width (DISPLAY_WIDTH = characters)',
        (VRows[0].ColumnName = 'tvOrdersPRICE') and (VRows[0].EditorClass = 'TcxSpinEditProperties')
        and (VRows[0].Editor = 'Properties.ValueType = vtFloat') and (VRows[0].Caption = 'Price') and (VRows[0].Width = 72)
        and (VRows[1].ColumnName = '') and (VRows[1].Caption = 'Id') and (VRows[1].Width = 0) and (VRows[1].Kind = frkData));
      Check('L3 kinds and unbound entries: kind, UNBOUND_KIND, bodies',
        (VRows[3].Kind = frkGraphical) and (VRows[3].UnboundKind = fukGraphic) and (VRows[3].DrawCellBody = DRAW_BODY)
        and (VRows[4].Kind = frkCalc) and (VRows[5].Kind = frkLookup) and (VRows[7].UnboundKind = fukText)
        and (VRows[7].DisplayTextBody = TEXT_BODY) and (VRows[2].UnboundKind = fukNone));
      VRows := LoadGridWriteRows(VConn, 'frmWrite', 'tvOther', 'ORDERS');
      Check('L4 a stored CAPTION wins over DISPLAY_LABEL; a stored WIDTH counts',
        (VRows[0].FieldName = 'TOTAL') and (VRows[0].Caption = 'Sum total') and (VRows[0].Width = 99)
        and (VRows[0].ColumnName = 'tvOtherTOTAL'));
      Check('L5 a table without rows gives none', Length(LoadGridWriteRows(VConn, 'frmWrite', 'tvOrders', 'NOSUCH')) = 0);
      VRows := LoadGridWriteRows(VConn, 'frmWrite', 'tvOrders', 'ORDER_TOTALS');
      Check('L11 (1.65) internal-calc (4) and aggregate (5) fields are offered, with their kinds',
        (RowNames(VRows) = 'INTERNAL,SUMQTY,') and (VRows[0].Kind = frkInternalCalc) and (VRows[1].Kind = frkAggregate),
        RowNames(VRows));
      VRows := LoadGridWriteRows(VConn, 'frmPlace', 'bvOrders', 'ORDERS');
      Check('L7 a stored banded column carries its placement (band, row, column, the Layout line); the others none',
        (VRows[0].FieldName = 'QTY') and (VRows[0].ContainerName = 'Band2') and (VRows[0].RowIndex = 0) and (VRows[0].ColIndex = 1)
        and (VRows[0].Layout = 'Position.LineCount = 2') and (VRows[1].ContainerName = ''), VRows[0].ContainerName);
      VRows := LoadGridWriteRows(VConn, 'frmPlace', 'lvOrders', 'ORDERS');
      Check('L8 a stored layout item carries its group and its layout lines',
        (VRows[0].ContainerName = 'lvOrdersGroup2') and VRows[0].Layout.StartsWith('LayoutItem = lvOrdersLayoutItem2'), VRows[0].Layout);
      VContainers := LoadGridWriteContainers(VConn, 'frmPlace', 'bvOrders');
      Check('L9 the bands of the view, in the repository''s order',
        (Length(VContainers) = 3) and (VContainers[2].Name = 'Band2') and (VContainers[2].ParentName = 'Band1')
        and (VContainers[1].Properties = 'Options.Moving = False'), IntToStr(Length(VContainers)));
      Check('L10 the groups of the layout view, root first',
        (Length(LoadGridWriteContainers(VConn, 'frmPlace', 'lvOrders')) = 3)
        and (Length(LoadGridWriteContainers(VConn, 'frmPlace', 'tvNone')) = 0));
    finally
      VConn.Free;
    end;
  finally
    TFile.Delete(VPath);
  end;
  VPath := TPath.Combine(TPath.GetTempPath, Format('drag-lint-gridwrite5-%d.dlrepo', [GetCurrentProcessId]));
  CreateRepository(VPath, REPO_SCHEMA_VERSION_DERIVED);
  try
    VConn := OpenRepository(VPath, True);
    try
      CheckRaises('L6 a schema-5 repository is refused', procedure begin LoadGridWriteRows(VConn, 'f', 'v', 'T'); end,
        EFrGridModelError, 'repo migrate --apply');
    finally
      VConn.Free;
    end;
  finally
    TFile.Delete(VPath);
  end;
  VPath := TPath.Combine(TPath.GetTempPath, Format('drag-lint-gridwrite6-%d.dlrepo', [GetCurrentProcessId]));
  CreateRepository(VPath, REPO_SCHEMA_VERSION_GRID);
  try
    VConn := OpenRepository(VPath, True);
    try
      CheckRaises('L11 a schema-6 repository holds no bands or groups: refused for a banded / layout view',
        procedure begin LoadGridWriteContainers(VConn, 'frmPlace', 'bvOrders'); end, EFrGridModelError, 'repo migrate --apply');
      Check('L12 control: a schema-6 repository still serves the rows of a table view',
        Length(LoadGridWriteRows(VConn, 'frmWrite', 'tvOrders', 'ORDERS')) = 0);
    finally
      VConn.Free;
    end;
  finally
    TFile.Delete(VPath);
  end;
end;

{ ---- 1.62 GRIDPROP: --columns, the property rows of existing columns ---- }

function Selected(const pView: string; const pRows: TArray<TGridWriteRow>; const pColumns: TArray<string>): TGridWriteRequest;
begin
  Result := Request(pView, pRows);
  Result.Columns := pColumns;
end;

{ A repository row with a DL_GRID_COLUMNS row: caption / width from there, its editor. }
function StoredRow(const pField, pCaption: string; pWidth: Integer; const pClass, pEditor: string): TGridWriteRow;
begin
  Result := Row(pField, frkData, pCaption, pWidth);
  Result.Stored := True;
  Result.CaptionSource := if pCaption <> '' then 'DL_GRID_COLUMNS.CAPTION' else '';
  Result.WidthSource := if pWidth > 0 then 'DL_GRID_COLUMNS.WIDTH' else '';
  Result.EditorClass := pClass;
  Result.Editor := pEditor;
end;

{ FixtureRows with the QTY row replaced. }
function RowsWithQty(const pQty: TGridWriteRow): TArray<TGridWriteRow>;
begin
  Result := FixtureRows;
  Result[1] := pQty;
end;

function PropAt(const pPlan: TGridWritePlan; const pProp: string): Integer;
begin
  for Result := 0 to High(pPlan.PropRows) do
    if pPlan.PropRows[Result].PropertyName = pProp then
      Exit;
  Result := -1;
end;

function PropList(const pPlan: TGridWritePlan): string;
var
  VRow: TGridWritePropRow;
begin
  Result := '';
  for VRow in pPlan.PropRows do
    Result := Result + Format('[%d %s %s %d: %s -> %s (%s)%s] ', [VRow.Id, VRow.Column, VRow.PropertyName, Ord(VRow.Op),
      VRow.Current, VRow.Repository, VRow.Source, if VRow.Blocked = '' then '' else ' BLOCKED ' + VRow.Blocked]);
end;

function FormWith(const pForm: TGridCopyForm; const pFrom, pTo: string): TGridCopyForm;
begin
  Result := pForm;
  Result.DfmBytes := TEncoding.ANSI.GetBytes(Text(pForm.DfmBytes).Replace(pFrom, pTo));
end;

function DfmAfter(const pPlan: TGridWritePlan; const pIds: TArray<Integer>): string;
begin
  Result := OutputOf(ApplyGridWrite(pPlan, pIds), '.dfm');
end;

procedure TestGridProp;
const
  QTY_EDITOR = '        PropertiesClassName = ''TcxSpinEditProperties''' + NL + '        Width = 64' + NL;
  QTY_LINES = '        PropertiesClassName = ''TcxSpinEditProperties''' + NL + '        Properties.ValueType = vtFloat' + NL
    + '        Properties.MaxValue = 10.000000000000000000' + NL + '        Width = 64' + NL;
  GRID1_ITEM = '        FieldName = ''ID''' + NL + '        Width = 40' + NL;
var
  VForm, VLines, VAgain: TGridCopyForm;
  VBase, VPlan: TGridWritePlan;
  VQty: TGridWriteRow;
  VAt, VUpd, VIns, VDel: Integer;
  VFix, VDfm: string;
  VJson: TJSONObject;
  VProps: TJSONArray;
begin
  VForm := Fixture;
  VFix := Text(VForm.DfmBytes);
  VBase := PlanOf('tvOrders');
  Check('P1 no --columns: the 1.61 plan -- the inserts only, no selection, no property rows, no DFM text',
    (Length(VBase.Changes) = TV_NEW) and (Length(VBase.PropRows) = 0) and (Length(VBase.Selection) = 0)
    and (Length(VBase.DfmText) = 0) and (Length(EveryNewId(VBase)) = TV_NEW));
  VJson := TJSONObject.ParseJSONValue(RenderGridWriteJson(VBase)) as TJSONObject;
  try
    Check('P1b the JSON has the three new keys, empty', (VJson.GetValue<TJSONArray>('selection').Count = 0)
      and (VJson.GetValue<TJSONArray>('propertyChanges').Count = 0) and (VJson.GetValue<TJSONArray>('dfmText').Count = 0));
  finally
    VJson.Free;
  end;
  VPlan := PlanGridWrite(VForm, Selected('tvOrders', FixtureRows, ['tvOrdersQTY']));
  Check('P1c positive control: --columns tvOrdersQTY on the same fixture offers Caption Quantity -> Qty, unchecked, id after the 7 inserts; another plan id',
    (Length(VPlan.PropRows) = 1) and (VPlan.PropRows[0].Id = TV_NEW + 1) and (VPlan.PropRows[0].PropertyName = 'Caption')
    and (VPlan.PropRows[0].Op = fcoUpdate) and (VPlan.PropRows[0].Current = 'Quantity') and (VPlan.PropRows[0].Repository = 'Qty')
    and not VPlan.Changes[TV_NEW].Checked and (VPlan.PlanId <> VBase.PlanId) and (Length(VPlan.Selection) = 1), PropList(VPlan));
  { P2 Caption and its exact source }
  VPlan := PlanGridWrite(VForm, Selected('tvOrders', RowsWithQty(StoredRow('QTY', 'Qty', 0, 'TcxSpinEditProperties', '')), ['qty']));
  Check('P2 Caption: update, source DL_GRID_COLUMNS.CAPTION; the column is selected by its field name (any case)',
    (Length(VPlan.PropRows) = 1) and (VPlan.PropRows[0].Source = 'DL_GRID_COLUMNS.CAPTION') and (VPlan.Selection[0] = 'tvOrdersQTY'),
    PropList(VPlan));
  VQty := Row('QTY', frkData, 'Qty', 0);
  VQty.CaptionSource := 'DL_FIELDS_INFO.DISPLAY_LABEL';
  VPlan := PlanGridWrite(VForm, Selected('tvOrders', RowsWithQty(VQty), ['tvOrdersQTY']));
  Check('P2b a row without a DL_GRID_COLUMNS row: Caption from DL_FIELDS_INFO.DISPLAY_LABEL, no editor row',
    (Length(VPlan.PropRows) = 1) and (VPlan.PropRows[0].Source = 'DL_FIELDS_INFO.DISPLAY_LABEL'), PropList(VPlan));
  VDfm := DfmAfter(VPlan, [VPlan.PropRows[0].Id]);
  CheckText('P2c applied alone: the Caption line changes, every other byte is the fixture''s', VDfm,
    VFix.Replace('        Caption = ''Quantity''', '        Caption = ''Qty'''));
  { P3 Width; a layout view offers none }
  VPlan := PlanGridWrite(VForm, Selected('tvOrders', RowsWithQty(StoredRow('QTY', '', 80, 'TcxSpinEditProperties', '')), ['tvOrdersQTY']));
  VAt := PropAt(VPlan, 'Width');
  Check('P3 Width 64 -> 80, update, source DL_GRID_COLUMNS.WIDTH, nothing else',
    (Length(VPlan.PropRows) = 1) and (VAt = 0) and (VPlan.PropRows[0].Current = '64') and (VPlan.PropRows[0].Repository = '80')
    and (VPlan.PropRows[0].Source = 'DL_GRID_COLUMNS.WIDTH'), PropList(VPlan));
  CheckText('P3b applied: only the Width line', DfmAfter(VPlan, [VPlan.PropRows[0].Id]),
    VFix.Replace(QTY_EDITOR, QTY_EDITOR.Replace('64', '80')));
  VQty := PlacedRow('ID', 'Id', 'lvOrdersGroup1', 0, 0, 'LayoutItem = lvOrdersLayoutItem1');
  VQty.Width := 50;
  VQty.Stored := True;
  VPlan := PlanGridWrite(ViewsForm, Selected('lvOrders', [VQty], ['lvOrdersID']));
  Check('P3c a layout view item offers no Width (its layout item sizes it); the Caption it lacks is an insert',
    (PropAt(VPlan, 'Width') < 0) and (PropAt(VPlan, 'Caption') >= 0) and (VPlan.PropRows[PropAt(VPlan, 'Caption')].Op = fcoInsert),
    PropList(VPlan));
  { P4 one Properties line: update / insert / delete, the others byte-identical }
  VLines := FormWith(VForm, QTY_EDITOR, QTY_LINES);
  VPlan := PlanGridWrite(VLines, Selected('tvOrders', RowsWithQty(StoredRow('QTY', '', 0, 'TcxSpinEditProperties',
    'Properties.ValueType = vtInteger' + NL + 'Properties.MinValue = 1.000000000000000000')), ['tvOrdersQTY']));
  VUpd := PropAt(VPlan, 'Properties.ValueType');
  VIns := PropAt(VPlan, 'Properties.MinValue');
  VDel := PropAt(VPlan, 'Properties.MaxValue');
  Check('P4 same editor class: ValueType update, MinValue insert, MaxValue delete; group editor:tvOrdersQTY, no requires',
    (Length(VPlan.PropRows) = 3) and (VUpd >= 0) and (VIns >= 0) and (VDel >= 0) and (VPlan.PropRows[VUpd].Op = fcoUpdate)
    and (VPlan.PropRows[VIns].Op = fcoInsert) and (VPlan.PropRows[VDel].Op = fcoDelete)
    and (VPlan.PropRows[VUpd].Group = 'editor:tvOrdersQTY') and (Length(VPlan.PropRows[VUpd].Requires) = 0)
    and (VPlan.PropRows[VUpd].Current = 'vtFloat') and (VPlan.PropRows[VUpd].Repository = 'vtInteger'), PropList(VPlan));
  if (VUpd >= 0) and (VIns >= 0) and (VDel >= 0) then
  begin
    CheckText('P4b the update alone: one line', DfmAfter(VPlan, [VPlan.PropRows[VUpd].Id]), Text(VLines.DfmBytes).Replace('vtFloat', 'vtInteger'));
    CheckText('P4c the insert alone: one line after the last Properties line', DfmAfter(VPlan, [VPlan.PropRows[VIns].Id]),
      Text(VLines.DfmBytes).Replace('10.000000000000000000' + NL, '10.000000000000000000' + NL + '        Properties.MinValue = 1.000000000000000000' + NL));
    CheckText('P4d the delete alone: one line gone', DfmAfter(VPlan, [VPlan.PropRows[VDel].Id]),
      Text(VLines.DfmBytes).Replace('        Properties.MaxValue = 10.000000000000000000' + NL, ''));
  end;
  { P5 another class: the class row requires the new editor's lines }
  VAgain := VForm;
  VAgain.DfmBytes := ApplyGridWrite(VBase, EveryNewId(VBase))[0].NewBytes; // PRICE (TcxSpinEditProperties) now in the form
  VAgain := FormWith(VAgain, QTY_EDITOR, '        PropertiesClassName = ''TcxTextEditProperties''' + NL
    + '        Properties.MaxLength = 5' + NL + '        Width = 64' + NL);
  VPlan := PlanGridWrite(VAgain, Selected('tvOrders', RowsWithQty(StoredRow('QTY', '', 0, 'TcxSpinEditProperties',
    'Properties.ValueType = vtFloat')), ['tvOrdersQTY']));
  VUpd := PropAt(VPlan, 'PropertiesClassName');
  VIns := PropAt(VPlan, 'Properties.ValueType');
  Check('P5 class TcxTextEditProperties -> TcxSpinEditProperties: the class row and the new line row require each other, not blocked',
    (Length(VPlan.PropRows) = 2) and (VUpd >= 0) and (VIns >= 0) and (VPlan.PropRows[VUpd].Op = fcoUpdate)
    and (VPlan.PropRows[VUpd].Source = 'DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME')
    and (Length(VPlan.PropRows[VUpd].Requires) = 1) and (VPlan.PropRows[VUpd].Requires[0] = VPlan.PropRows[VIns].Id)
    and (Length(VPlan.PropRows[VIns].Requires) = 1) and (VPlan.PropRows[VUpd].Blocked = ''), PropList(VPlan));
  if (VUpd >= 0) and (VIns >= 0) then
  begin
    CheckRaises('P5b a --select naming the class row without the line it requires: refused (exit 2 in the CLI)',
      procedure begin SelectGridWrite(VPlan, ['# plan ' + VPlan.PlanId, IntToStr(VPlan.PropRows[VUpd].Id)]); end,
      EGridWriteSelectError, 'requires change');
    VDfm := DfmAfter(VPlan, [VPlan.PropRows[VUpd].Id, VPlan.PropRows[VIns].Id]);
    Check('P5c both applied: one SetEditor -- the new class, its line, the old line gone',
      VDfm.Contains('        PropertiesClassName = ''TcxSpinEditProperties''' + NL + '        Properties.ValueType = vtFloat' + NL
      + '        Width = 64' + NL) and not VDfm.Contains('MaxLength'), Shown(VDfm));
  end;
  { P6 an editor class no item of the form uses }
  VPlan := PlanGridWrite(VForm, Selected('tvOrders', RowsWithQty(StoredRow('QTY', '', 0, 'TcxCalcEditProperties',
    'Properties.Precision = 2')), ['tvOrdersQTY']));
  Check('P6 an editor class no item of the form uses: the class row and its line row blocked',
    (Length(VPlan.PropRows) = 2) and VPlan.PropRows[0].Blocked.Contains('no item of the form uses it')
    and (VPlan.PropRows[1].Blocked <> '') and (VPlan.Changes[VPlan.PropRows[0].Id - 1].Blocked <> ''), PropList(VPlan));
  { P7 inherited view; a missing unit }
  VPlan := PlanGridWrite(FormWith(VForm, 'object tvOrders: TcxGridDBTableView', 'inherited tvOrders: TcxGridDBTableView'),
    Selected('tvOrders', RowsWithQty(StoredRow('QTY', 'Qty', 80, 'TcxSpinEditProperties', '')), ['tvOrdersQTY']));
  Check('P7 an inherited view: every property row blocked',
    (Length(VPlan.PropRows) = 2) and VPlan.PropRows[0].Blocked.Contains('inherited') and VPlan.PropRows[1].Blocked.Contains('inherited'),
    PropList(VPlan));
  VAgain := VForm;
  VAgain.UnitBytes := nil;
  VAgain.UnitFile := '';
  VPlan := PlanGridWrite(VAgain, Selected('tvOrders', RowsWithQty(StoredRow('QTY', 'Qty', 80, 'TcxSpinEditProperties', '')), ['tvOrdersQTY']));
  Check('P7b control: no unit blocks the new columns, not the property rows',
    (Length(VPlan.PropRows) = 2) and (VPlan.PropRows[0].Blocked = '') and (VPlan.PropRows[1].Blocked = '')
    and VPlan.Changes[0].Blocked.Contains('no unit'), PropList(VPlan));
  { P8 a band move to a band the view lacks }
  VQty := PlacedRow('ID', '', 'Band2', 0, 1, '');
  VQty.Stored := True;
  VPlan := PlanGridWrite(ViewsForm, Selected('bvOrders', [VQty], ['bvOrdersID']));
  VAt := PropAt(VPlan, 'Position.ColIndex');
  Check('P8 a band move to Band2 (the view has Band0 only): BandIndex blocked; ColIndex requires it and is blocked',
    (PropAt(VPlan, 'Position.BandIndex') >= 0) and VPlan.PropRows[PropAt(VPlan, 'Position.BandIndex')].Blocked.Contains('has no Band2')
    and (VAt >= 0) and (VPlan.PropRows[VAt].Blocked <> '') and (Length(VPlan.PropRows[VAt].Requires) = 1), PropList(VPlan));
  VQty := PlacedRow('ID', '', 'Band0', 0, 1, 'Position.LineCount = 2');
  VQty.Stored := True;
  VPlan := PlanGridWrite(ViewsForm, Selected('bvOrders', [VQty], ['bvOrdersID']));
  Check('P8b control: the same band -- no BandIndex row; ColIndex 0 -> 1 and the LineCount insert, not blocked',
    (PropAt(VPlan, 'Position.BandIndex') < 0) and (PropAt(VPlan, 'Position.ColIndex') >= 0)
    and (VPlan.PropRows[PropAt(VPlan, 'Position.ColIndex')].Blocked = '') and (PropAt(VPlan, 'Position.LineCount') >= 0)
    and (VPlan.PropRows[PropAt(VPlan, 'Position.LineCount')].Op = fcoInsert), PropList(VPlan));
  { P9 --apply alone writes no property change; `all` takes them }
  VPlan := PlanGridWrite(VForm, Selected('tvOrders', FixtureRows, ['tvOrdersQTY']));
  VDfm := DfmAfter(VPlan, GridWriteDefaultIds(VPlan));
  Check('P9 the default ids (--apply alone): the inserts without NOTE, the Caption stays Quantity',
    (Length(GridWriteDefaultIds(VPlan)) = TV_NEW - 1) and VDfm.Contains('Caption = ''Quantity''') and VDfm.Contains('tvOrdersPRICE'));
  Check('P9b `all` in a --select file takes the property rows too',
    Length(SelectGridWrite(VPlan, ['# plan ' + VPlan.PlanId, 'all'])) = TV_NEW + 1);
  { TDBGrid: Title.Caption inside the Columns item }
  VPlan := PlanGridWrite(VForm, Selected('DBGrid1', FixtureRows, ['ID']));
  Check('P2d TDBGrid: Columns[0] gets the Title.Caption it lacks (insert), Width 40 is the same',
    (Length(VPlan.PropRows) = 1) and (VPlan.PropRows[0].PropertyName = 'Title.Caption') and (VPlan.PropRows[0].Op = fcoInsert)
    and (VPlan.PropRows[0].Column = 'Columns[0]'), PropList(VPlan));
  if Length(VPlan.PropRows) = 1 then
  begin
    CheckText('P2e TDBGrid applied alone: one line in the item, after FieldName', DfmAfter(VPlan, [VPlan.PropRows[0].Id]),
      VFix.Replace(GRID1_ITEM, '        FieldName = ''ID''' + NL + '        Title.Caption = ''Id''' + NL + '        Width = 40' + NL));
    VDfm := DfmAfter(VPlan, SelectGridWrite(VPlan, ['all']));
    Check('P2f TDBGrid with the new items too: the edited item and the 5 new ones', VDfm.Contains('        Title.Caption = ''Id''' + NL
      + '        Width = 40' + NL + '        Visible = True' + NL + '      end' + NL + '      item') and VDfm.Contains('FieldName = ''NOTE'''), Shown(VDfm));
  end;
  { REVFIX-B S13: a byte above 127 elsewhere in the Columns value survives the rewrite (it used to become '?') }
  VPlan := PlanGridWrite(FormWith(VForm, '        FieldName = ''ID''' + NL, '        FieldName = ''ID''' + NL + '        Title.Font.Name = ''Caf' + #$E9 + '''' + NL),
    Selected('DBGrid1', FixtureRows, ['ID']));
  VDfm := DfmAfter(VPlan, SelectGridWrite(VPlan, ['all']));
  Check('P2g TDBGrid Columns rewrite keeps a raw 0xE9 byte (and writes the Title.Caption insert next to it)',
    VDfm.Contains('Title.Font.Name = ''Caf' + #$E9 + '''') and VDfm.Contains('Title.Caption = ''Id''') and not VDfm.Contains('Caf?'), Shown(VDfm));
  { unknown name; JSON }
  CheckRaises('P12 --columns naming a column the view lacks: refused, the message lists its columns',
    procedure begin PlanGridWrite(VForm, Selected('tvOrders', FixtureRows, ['tvNope'])); end, EGridWriteSelectError,
    'has no column tvNope; its columns: tvOrdersQTY');
  VPlan := PlanGridWrite(VForm, Selected('tvOrders', RowsWithQty(StoredRow('QTY', 'Qty', 80, 'TcxSpinEditProperties', '')), ['*']));
  VJson := TJSONObject.ParseJSONValue(RenderGridWriteJson(VPlan)) as TJSONObject;
  try
    VProps := VJson.GetValue<TJSONArray>('propertyChanges');
    Check('P13 JSON: selection, propertyChanges (id, column, field, property, op, current, repository, source, group, blocked, note), dfmText of the column and the new ones',
      (VJson.GetValue<TJSONArray>('selection').Count = 1) and (VProps.Count = 2)
      and (VProps.Items[0].GetValue<string>('column') = 'tvOrdersQTY') and (VProps.Items[0].GetValue<string>('field') = 'QTY')
      and (VProps.Items[0].GetValue<string>('property') = 'Caption') and (VProps.Items[0].GetValue<string>('op') = 'update')
      and (VProps.Items[0].GetValue<string>('current') = 'Quantity') and (VProps.Items[0].GetValue<string>('repository') = 'Qty')
      and (VProps.Items[0].GetValue<string>('source') = 'DL_GRID_COLUMNS.CAPTION') and (VProps.Items[0].GetValue<string>('blocked') = '')
      and (VJson.GetValue<TJSONArray>('dfmText').Count = 1 + Length(VPlan.Steps))
      and (VJson.GetValue<TJSONArray>('dfmText').Items[0].GetValue<string>('object') = 'tvOrdersQTY')
      and (VJson.GetValue<TJSONArray>('dfmText').Items[0].GetValue<TJSONArray>('hunks').Count = 2), VJson.ToJSON);
  finally
    VJson.Free;
  end;
end;

{ ---- 1.63 FR3-WRITE: the FDGridProvider target (TFDGPGridTableView) and the provider macro dialect ---- }

const
  FDGP_TEXT_BODY = 'if {{NOTE}}.IsNull then' + NL + '  AText := ''-''' + NL + 'else' + NL +
    '  AText := {{NOTE}}.AsString + ''/'' + IntToStr({{QTY}}.AsInteger);';
  FD_TEXT_VIEW = 'TFDGPGridTableView(Sender.GridView).FieldValue(ARecord, ';
  FD_DRAW_VIEW = 'TFDGPGridTableView(Sender).FieldValue(AViewInfo.GridRecord, ';
  FD_ANCHOR = '        Width = 64' + NL + '      end' + NL;

function FdgpForm: TGridCopyForm;
var
  VDir: string;
begin
  VDir := TPath.GetFullPath(TPath.Combine(GFixtures, '..\gridfdgp'));
  Result := Default(TGridCopyForm);
  Result.DfmFile := TPath.Combine(VDir, 'uGridFdgp.dfm');
  Result.DfmBytes := TFile.ReadAllBytes(Result.DfmFile);
  Result.UnitFile := TPath.Combine(VDir, 'uGridFdgp.pas');
  Result.UnitBytes := TFile.ReadAllBytes(Result.UnitFile);
end;

{ FixtureRows with a display-text body that reads two fields (the --make-repo-fdgp rows). }
function FdgpRows: TArray<TGridWriteRow>;
begin
  Result := FixtureRows;
  Result[High(Result)].DisplayTextBody := FDGP_TEXT_BODY;
end;

function FdNames: TArray<string>;
begin
  Result := ['ID', 'QTY', 'PRICE', 'TOTAL', 'STATUS_NAME', 'NOTE'];
end;

function Expanded(const pBody: string): string;
var
  VReason: string;
begin
  if not ProviderMacroBody(pBody, 'Sender.GridView', 'ARecord', FdNames, Result, VReason) then
    Result := 'REFUSED ' + VReason;
end;

procedure CheckRefused(const pName, pBody, pPart: string);
var
  VCode, VReason: string;
  VOk: Boolean;
begin
  VOk := ProviderMacroBody(pBody, 'Sender.GridView', 'ARecord', FdNames, VCode, VReason);
  Check(pName, not VOk and (VCode = '') and VReason.Contains(pPart), 'ok=' + BoolToStr(VOk, True) + ' code=<' + Shown(VCode)
    + '> reason=<' + VReason + '>');
end;

procedure TestProviderDialect;
const
  V_QTY = FD_TEXT_VIEW + '''QTY'')';
  V_NOTE = FD_TEXT_VIEW + '''NOTE'')';
var
  VCode, VReason: string;
  VOk: Boolean;
begin
  CheckText('PM1 positive control: a body without macros is the code as stored', Expanded(TEXT_BODY), TEXT_BODY);
  CheckText('PM2 .AsInteger: the row value, 0 when Null (one Delphi 13 if expression)', Expanded('X := {{QTY}}.AsInteger;'),
    'X := (if VarIsNull(' + V_QTY + ') then 0 else Integer(' + V_QTY + '));');
  CheckText('PM3 .IsNull and .AsString', Expanded('if {{NOTE}}.IsNull then AText := {{NOTE}}.AsString;'),
    'if VarIsNull(' + V_NOTE + ') then AText := VarToStr(' + V_NOTE + ');');
  CheckText('PM4 .Value, .AsVariant and a bare macro are the Variant itself', Expanded('V := {{QTY}}.Value; W := {{QTY}}.AsVariant; U := {{QTY}};'),
    'V := ' + V_QTY + '; W := ' + V_QTY + '; U := ' + V_QTY + ';');
  CheckText('PM5 .AsFloat / .AsCurrency / .AsLargeInt / .AsBoolean / .AsDateTime: converted, 0 / False when Null',
    Expanded('A({{QTY}}.AsFloat, {{QTY}}.AsCurrency, {{QTY}}.AsLargeInt, {{QTY}}.AsBoolean, {{QTY}}.AsDateTime);'),
    'A((if VarIsNull(' + V_QTY + ') then 0 else Double(' + V_QTY + ')), (if VarIsNull(' + V_QTY + ') then 0 else Currency('
    + V_QTY + ')), (if VarIsNull(' + V_QTY + ') then 0 else Int64(' + V_QTY + ')), (if VarIsNull(' + V_QTY
    + ') then False else Boolean(' + V_QTY + ')), (if VarIsNull(' + V_QTY + ') then 0 else TDateTime(' + V_QTY + ')));');
  CheckText('PM6 .Text / .DisplayText read as text; case-insensitive member and field, the macro keeps its spelling',
    Expanded('A({{qty}}.text, {{Note}}.DISPLAYTEXT);'),
    'A(VarToStr(' + FD_TEXT_VIEW + '''qty'')), VarToStr(' + FD_TEXT_VIEW + '''Note'')));');
  CheckText('PM7 a macro in a string or a comment is text', Expanded('AText := ''{{QTY}}''; // {{NOTE}}'),
    'AText := ''{{QTY}}''; // {{NOTE}}');
  VOk := ProviderMacroBody('B := {{QTY}};', 'Sender', 'AViewInfo.GridRecord', FdNames, VCode, VReason);
  CheckText('PM8 the draw-cell view and record expressions', VCode + VReason + BoolToStr(VOk, True),
    'B := ' + FD_DRAW_VIEW + '''QTY'');True');
  CheckRefused('PM9 a written macro (member) is refused: grid events read the row', '{{QTY}}.AsInteger := 1;', 'cannot write {{QTY}}');
  CheckRefused('PM10 a written macro (bare) is refused', '{{QTY}} := 1;', 'cannot write {{QTY}}');
  CheckRefused('PM11 a member the dialect does not have is refused, named', '{{QTY}}.Clear;', '.Clear');
  CheckRefused('PM12 a field the table does not have is refused, named', 'X := {{NOPE}}.AsInteger;', 'NOPE');
  CheckRefused('PM13 a field of another table is refused as in the TField dialect', 'X := {{S.NAME}}.AsString;', 'other tables');
  CheckRefused('PM14 a malformed macro is refused', 'X := {{QTY;', 'offset');
end;

procedure TestFdgp;
var
  VForm, VAgain, VBare: TGridCopyForm;
  VPlan, VSecond, VCx: TGridWritePlan;
  VOutputs: TArray<TDfmwOutput>;
  VFormName, VDfm, VPas, VBlocks, VDecls: string;
  VJson: TJSONObject;
  VRows: TArray<TGridWriteRow>;
begin
  VForm := FdgpForm;
  CheckText('FD1 the table of an FDGP view: the TABLE= part of DescribeKey, upper case',
    GridWriteTableOf(VForm, 'fvOrders', VFormName) + '|' + VFormName, 'ORDERS|frmFdgp');
  VPlan := PlanGridWrite(VForm, Request('fvOrders', FdgpRows));
  CheckText('FD2 text: the FDGP class, TFDGPGridColumn inserts, nothing blocked, no persistent-field note (no design-time dataset)',
    string.Join('|', RenderGridWriteText(VPlan)), '# plan ' + VPlan.PlanId
    + '|write-grid ORDERS -> fvOrders (TFDGPGridTableView) in uGridFdgp.dfm: 7 changes, 0 blocked'
    + '|direction repo-to-dfm, 7 changes, 0 blocked, 0 unchecked'
    + '|[1] insert uGridFdgp.dfm fvOrdersID:  -> TFDGPGridColumn ID'
    + '|[2] insert uGridFdgp.dfm fvOrdersSTATUS_ICON:  -> TFDGPGridColumn (graphic STATUS_ICON) OnCustomDrawCell = fvOrdersSTATUS_ICONCustomDrawCell'
    + '|[3] insert uGridFdgp.dfm fvOrdersPRICE:  -> TFDGPGridColumn PRICE'
    + '|[4] insert uGridFdgp.dfm fvOrdersTOTAL:  -> TFDGPGridColumn TOTAL (calculated)'
    + '|  NOTE: editor TcxCalcEditProperties left out: no item of the form uses it, so the form may not load it'
    + '|[5] insert uGridFdgp.dfm fvOrdersSTATUS_NAME:  -> TFDGPGridColumn STATUS_NAME (lookup)'
    + '|[6] insert uGridFdgp.dfm fvOrdersNOTE:  -> TFDGPGridColumn NOTE'
    + '|[7] insert uGridFdgp.dfm fvOrdersLABEL_TEXT:  -> TFDGPGridColumn (text LABEL_TEXT) OnGetDisplayText = fvOrdersLABEL_TEXTGetDisplayText');
  Check('FD3 the plan says Provider; the cxGrid fixture plan does not (control)', VPlan.Provider and not PlanOf('tvOrders').Provider);
  VJson := TJSONObject.ParseJSONValue(RenderGridWriteJson(VPlan)) as TJSONObject;
  try
    Check('FD4 JSON: class TFDGPGridTableView, table ORDERS, 8 columns (the existing QTY first)',
      (VJson <> nil) and (VJson.GetValue<string>('class') = 'TFDGPGridTableView') and (VJson.GetValue<string>('table') = 'ORDERS')
      and (VJson.GetValue<TJSONArray>('columns').Count = TV_NEW + 1)
      and (VJson.GetValue<TJSONArray>('columns').Items[0].GetValue<string>('column') = 'fvOrdersQTY'),
      if VJson = nil then 'no JSON' else VJson.ToJSON);
  finally
    VJson.Free;
  end;
  VOutputs := ApplyGridWrite(VPlan, EveryNewId(VPlan));
  VBlocks := TV_BLOCKS.Replace('tvOrders', 'fvOrders').Replace('TcxGridDBColumn', 'TFDGPGridColumn');
  VDecls := TV_DECLS.Replace('tvOrders', 'fvOrders').Replace('TcxGridDBColumn', 'TFDGPGridColumn');
  VDfm := OutputOf(VOutputs, '.dfm');
  CheckText('FD5 the DFM is the fixture plus the 7 TFDGPGridColumn blocks after fvOrdersQTY, nothing else changed', VDfm,
    Text(VForm.DfmBytes).Replace(FD_ANCHOR, FD_ANCHOR + VBlocks));
  VPas := OutputOf(VOutputs, '.pas');
  Check('FD6 the unit declares the 7 columns as TFDGPGridColumn after fvOrdersQTY', VPas.Contains(VDecls), Shown(VPas));
  Check('FD7 the draw handler: the macro in the provider dialect (Sender / AViewInfo.GridRecord)',
    VPas.Contains('if (if VarIsNull(' + FD_DRAW_VIEW + '''QTY'')) then 0 else Integer(' + FD_DRAW_VIEW + '''QTY''))) > 10 then'),
    Shown(VPas));
  Check('FD8 the text handler: the macros in the provider dialect (Sender.GridView / ARecord)',
    VPas.Contains('if VarIsNull(' + FD_TEXT_VIEW + '''NOTE'')) then')
    and VPas.Contains('AText := VarToStr(' + FD_TEXT_VIEW + '''NOTE'')) + ''/'' + IntToStr((if VarIsNull(' + FD_TEXT_VIEW
      + '''QTY'')) then 0 else Integer(' + FD_TEXT_VIEW + '''QTY''))));')
    and not VPas.Contains('{{'), Shown(VPas));
  VAgain := VForm;
  VAgain.DfmBytes := VOutputs[0].NewBytes;
  VAgain.UnitBytes := VOutputs[1].NewBytes;
  VSecond := PlanGridWrite(VAgain, Request('fvOrders', FdgpRows));
  Check('FD9 a second write has nothing to do', (Length(VSecond.Changes) = 0) and (Length(VSecond.Remarks) = 1),
    string.Join('|', RenderGridWriteText(VSecond)));
  VBare := VForm;
  VBare.UnitBytes := TEncoding.ANSI.GetBytes(Text(VForm.UnitBytes).Replace(' System.Variants,', ''));
  VSecond := PlanGridWrite(VBare, Request('fvOrders', FdgpRows));
  Check('FD10 a unit without System.Variants: both handler columns blocked, naming it; the 5 others not',
    (ChangeCount(VSecond, True) = 2) and (ChangeCount(VSecond, False) = 5)
    and VSecond.Changes[1].Blocked.Contains('System.Variants') and VSecond.Changes[6].Blocked.Contains('System.Variants'),
    string.Join('|', RenderGridWriteText(VSecond)));
  VRows := FdgpRows;
  VRows[High(VRows)].DisplayTextBody := '{{NOTE}}.AsString := AText;';
  VSecond := PlanGridWrite(VForm, Request('fvOrders', VRows));
  Check('FD11 a body that writes a field: that column blocked (the dialect reads the row), the others not',
    (ChangeCount(VSecond, True) = 1) and VSecond.Changes[6].Blocked.Contains('cannot write {{NOTE}}'),
    string.Join('|', RenderGridWriteText(VSecond)));
  VCx := PlanOf('tvOrders');
  Check('FD12 control: the cxGrid table view still expands macros to the field component (TField dialect)',
    OutputOf(ApplyGridWrite(VCx, EveryNewId(VCx)), '.pas').Contains('if memOrdersQTY.AsInteger > 10 then'));
  VSecond := PlanGridWrite(VForm, Selected('fvOrders', RowsWithQty(StoredRow('QTY', 'Qty', 0, '', '')), ['fvOrdersQTY']));
  Check('FD13 --columns on an FDGP view: the existing column''s caption is a property row (Quantity -> Qty)',
    (PropAt(VSecond, 'Caption') >= 0) and (VSecond.PropRows[PropAt(VSecond, 'Caption')].Current = 'Quantity')
    and (VSecond.PropRows[PropAt(VSecond, 'Caption')].Repository = 'Qty'), PropList(VSecond));
end;

{ `--make-repo-fdgp FILE`: the rows of FdgpRows as a schema-7 repository (the CLI and the form-load part), and the stored
  PRICE column of fvOrders as read-grid stored it BEFORE the view became a TFDGPGridTableView (VIEW_CLASS
  TcxGridDBTableView: ORM3 converted its DB views in place, keeping the component names; read-grid has no FDGP arm). }
procedure MakeFdgpRepo(const pPath: string);
var
  VConn: TFDConnection;
begin
  if TFile.Exists(pPath) then
    TFile.Delete(pPath);
  CreateRepository(pPath, REPO_SCHEMA_VERSION);
  VConn := OpenRepository(pPath, False);
  try
    InsertField(VConn, 'ORDERS', 'ID', Null, 'Id', 40, '', '', ''); { 40 characters: must not become 40 pixels }
    InsertField(VConn, 'ORDERS', 'QTY', 1, 'Qty', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'STATUS_ICON', 10, 'State', 24, 'graphic', '', DRAW_BODY);
    InsertField(VConn, 'ORDERS', 'PRICE', 1, 'Price', 12, '', '', '');
    InsertField(VConn, 'ORDERS', 'TOTAL', 2, 'Total', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'STATUS_NAME', 3, 'Status', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'NOTE', 1, 'Note', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'LABEL_TEXT', 10, 'Label', 80, 'text', FDGP_TEXT_BODY, '');
    Exec(VConn, 'INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
      '"COLUMN_INDEX", "VIEW_CLASS", "PROPERTIES_CLASS_NAME", "PROPERTIES", "WIDTH") VALUES (''frmFdgp'', ''fvOrders'', ''fvOrdersPRICE'', ' +
      '''ORDERS'', ''PRICE'', 0, ''TcxGridDBTableView'', ''TcxSpinEditProperties'', ''Properties.ValueType = vtFloat'', 72)');
  finally
    VConn.Free;
  end;
end;

{ `--apply DIR VIEW`: writes every change that is not blocked into DIR\uGridWrite.dfm / .pas (with backups). }procedure ApplyTo(const pDir, pView: string);
var
  VPlan: TGridWritePlan;
  VLine: string;
begin
  GFixtures := pDir;
  try
    VPlan := PlanOf(pView);
    for VLine in RenderGridWriteText(VPlan) do
      Writeln(VLine);
    Writeln('WRITTEN ', Length(WriteOutputs(ApplyGridWrite(VPlan, EveryNewId(VPlan)))));
  except
    on E: Exception do
    begin
      Writeln('FAILED ', E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end;

begin
  if (ParamCount = ARG_SECOND) and (ParamStr(ARG_SWITCH) = '--apply') then
  begin
    ApplyTo(ParamStr(ARG_FIRST), ParamStr(ARG_SECOND));
    Exit;
  end;
  if (ParamCount = ARG_FIRST) and (ParamStr(ARG_SWITCH) = '--make-repo6') then
  begin
    if TFile.Exists(ParamStr(ARG_FIRST)) then
      TFile.Delete(ParamStr(ARG_FIRST));
    CreateRepository(ParamStr(ARG_FIRST), REPO_SCHEMA_VERSION_GRID);
    Writeln('REPO ', ParamStr(ARG_FIRST));
    Exit;
  end;
  if (ParamCount = ARG_FIRST) and (ParamStr(ARG_SWITCH) = '--make-repo') then
  begin
    MakeRepo(ParamStr(ARG_FIRST));
    Writeln('REPO ', ParamStr(ARG_FIRST));
    Exit;
  end;
  if (ParamCount = ARG_FIRST) and (ParamStr(ARG_SWITCH) = '--make-repo7') then
  begin
    MakeRepo(ParamStr(ARG_FIRST), REPO_SCHEMA_VERSION_SLICE2);
    Writeln('REPO ', ParamStr(ARG_FIRST));
    Exit;
  end;
  if (ParamCount = ARG_FIRST) and (ParamStr(ARG_SWITCH) = '--make-repo-fdgp') then
  begin
    MakeFdgpRepo(ParamStr(ARG_FIRST));
    Writeln('REPO ', ParamStr(ARG_FIRST));
    Exit;
  end;
  GFixtures := if ParamCount >= 1 then ParamStr(1)
    else TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\fixtures\fieldrepo\gridwrite'));
  try
    TestPlanTableView;
    TestApplyTableView;
    TestDbGrid;
    TestKinds165;
    TestSelectAndRefusals;
    TestBanded;
    TestLayout;
    TestTableViewIgnoresPlacement;
    TestLoader;
    TestGridProp;
    TestProviderDialect;
    TestFdgp;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL unexpected ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
