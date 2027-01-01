program EventGenTests;

{ Self-contained console test runner (no DUnitX) for `repo gen-events` (drag-lint 1.61 lane FR2-EVENTS):
  DRagLint.FieldRepo.EventGen on the bytes of tests\fixtures\fieldrepo\eventgen (a table view with four columns, one of
  them with a hand-written OnGetDisplayText; a banded view with one column; a layout view with two items under groups) and on a schema-7 repository made in TEMP.
  Every applied plan is compared byte for byte with the fixture plus the expected lines and converted to a binary DFM
  by the RTL. One PASS/FAIL line per case, a summary line, exit code 1 on any failure.
  Usage: EventGenTests.exe [fixture folder]
       | EventGenTests.exe --make-repo FILE     (the repository of the fixture rows, for the CLI part) }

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
  DRagLint.FieldRepo.EventGen in '..\..\src\sql\DRagLint.FieldRepo.EventGen.pas',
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
  DRagLint.FieldRepo.GridWrite in '..\..\src\sql\DRagLint.FieldRepo.GridWrite.pas',
  DRagLint.FieldRepo.GridWrite.Untangle in '..\..\src\sql\DRagLint.FieldRepo.GridWrite.Untangle.pas',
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
  OLD_SCHEMA = 2;
  TV_CHANGES = 5;
  TV_HANDLERS = 3;
  ID_NOTE_FOO = 3;
  ID_NOTE_DATA = 4;
  ID_ID_TEXT = 5;
  TEXT_BODY = 'AText := ''<'' + AText + ''>'';';
  DRAW_BODY = 'if {{QTY}}.AsInteger > 10 then' + NL + '  ACanvas.Font.Color := clRed;';
  PRICE_BODY = 'AText := AText + ''$'';';
  ID_BODY = 'AText := ''#'' + AText;';
  ID_LAYOUT_BODY = 'AText := ''id'';';
  DATA_BODY = 'AText := UpperCase(AText);';
  FOO_BODY = 'Beep;';
  HINT_BODY = 'AHintText := ''qty hint'';';
  VIEW_BODY = 'ADone := False;';
  SRC_TEXT = 'DL_FIELDS_INFO.GRID_DISPLAYTEXT_BODY';
  SRC_DRAW = 'DL_FIELDS_INFO.GRID_DRAWCELL_BODY';
  SRC_TABLE = 'DL_LAYOUT_EVENTS DBTable';
  SRC_BANDED = 'DL_LAYOUT_EVENTS DBBanded';
  SRC_LAYOUT = 'DL_LAYOUT_EVENTS DBLayout';
  QTY_ANCHOR = '        Width = 50' + NL;
  QTY_EVENTS = '        OnGetDisplayText = tvOrdersQTYGetDisplayText' + NL +
    '        OnCustomDrawCell = tvOrdersQTYCustomDrawCell' + NL;
  { REV-FR 1.63: with the Caption line, so the layout view's NOTE item (no caption) does not match too. }
  NOTE_ANCHOR = '        Caption = ''Note''' + NL + '        DataBinding.FieldName = ''NOTE''' + NL;
  NOTE_EVENTS = '        OnGetDataText = tvOrdersNOTEGetDataText' + NL;
  DECL_TEXT = '    procedure tvOrdersQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; ' +
    'var AText: string);';
  IMPL_TEXT = 'procedure TfrmEvents.tvOrdersQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; ' +
    'var AText: string);' + NL + 'begin' + NL + '  {$REGION ''DLFR tvOrdersQTY.OnGetDisplayText ';
  { 1.64 FR-TAILS: the FDGridProvider view (fixture folder eventgen-fdgp) and its macro bodies }
  FDGP_FOLDER = 'eventgen-fdgp';
  FDGP_TEXT_BODY = 'AText := ''<'' + {{QTY}}.AsString + ''>'';';
  FDGP_DATA_BODY = 'if {{NOTE}}.IsNull then' + NL + '  AText := ''-''' + NL + 'else' + NL +
    '  AText := UpperCase({{NOTE}}.AsString);';
  FDGP_TEXT_CODE = 'AText := ''<'' + VarToStr(TFDGPGridTableView(Sender.GridView).FieldValue(ARecord, ''QTY'')) + ''>'';';
  FDGP_DRAW_CODE = 'if (if VarIsNull(TFDGPGridTableView(Sender).FieldValue(AViewInfo.GridRecord, ''QTY'')) then 0 else ' +
    'Integer(TFDGPGridTableView(Sender).FieldValue(AViewInfo.GridRecord, ''QTY''))) > 10 then';
  FDGP_DATA_CODE = 'if VarIsNull(TFDGPGridTableView(Sender.GridView).FieldValue(' +
    'Sender.GridView.ViewData.GetRecordByRecordIndex(ARecordIndex), ''NOTE'')) then';
  FDGP_CHANGES = 5;
  FDGP_HANDLERS = 3;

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

function Bytes(const pText: string): TBytes;
begin
  Result := TEncoding.ANSI.GetBytes(pText);
end;

function Fixture: TGridCopyForm;
begin
  Result := Default(TGridCopyForm);
  Result.DfmFile := TPath.Combine(GFixtures, 'uEventGen.dfm');
  Result.DfmBytes := TFile.ReadAllBytes(Result.DfmFile);
  Result.UnitFile := TPath.Combine(GFixtures, 'uEventGen.pas');
  Result.UnitBytes := TFile.ReadAllBytes(Result.UnitFile);
end;

function WithUnit(const pFrom, pTo: string): TGridCopyForm;
begin
  Result := Fixture;
  Result.UnitBytes := Bytes(Text(Result.UnitBytes).Replace(pFrom, pTo));
end;

function Row(const pField, pEvent, pBody, pSource: string): TEventGenRow;
begin
  Result.FieldName := pField;
  Result.Event := pEvent;
  Result.Body := pBody;
  Result.Source := pSource;
end;

{ The DBTable rows of table ORDERS in the order LoadEventGenRows gives them for the --make-repo repository. }
function TableRows: TArray<TEventGenRow>;
begin
  Result := [Row('ID', 'OnGetDisplayText', ID_BODY, SRC_TEXT), Row('QTY', 'OnGetDisplayText', TEXT_BODY, SRC_TEXT),
    Row('QTY', 'OnCustomDrawCell', DRAW_BODY, SRC_DRAW), Row('PRICE', 'OnGetDisplayText', PRICE_BODY, SRC_TEXT),
    Row('ID', 'OnGetDisplayText', ID_LAYOUT_BODY, SRC_TABLE), Row('NOTE', 'OnFooBar', FOO_BODY, SRC_TABLE),
    Row('NOTE', 'OnGetDataText', DATA_BODY, SRC_TABLE)];
end;

function Request(const pView: string; const pRows: TArray<TEventGenRow>): TEventGenRequest;
begin
  Result.View := pView;
  Result.TableName := 'ORDERS';
  Result.Rows := pRows;
end;

function PlanOf(const pView: string; const pRows: TArray<TEventGenRow>): TEventGenPlan;
begin
  Result := PlanEventGen(Fixture, Request(pView, pRows));
end;

function ChangeLine(const pChange: TFrChange): string;
begin
  Result := pChange.Target + '|' + pChange.Prop + '|' + pChange.NewValue + '|' + BoolToStr(pChange.Blocked = '', True);
end;

function Joined(const pItems: TArray<string>): string;
begin
  Result := string.Join(NL, pItems);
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

procedure TestPlanTableView;
var
  VPlan, VAgain: TEventGenPlan;
  VFormName, VLayout: string;
  VJson: TJSONObject;
begin
  CheckText('T1 the table of tvOrders: UpdateOptions.UpdateTableName of its dataset, layout DBTable',
    EventGenTableOf(Fixture, 'tvOrders', VFormName, VLayout) + '|' + VFormName + '|' + VLayout, 'ORDERS|frmEvents|DBTable');
  EventGenTableOf(Fixture, 'bvOrders', VFormName, VLayout);
  CheckText('T2 a banded view is layout DBBanded', VLayout, 'DBBanded');
  VPlan := PlanOf('tvOrders', TableRows);
  Check('P1 five changes, ids 1..5, the layout and class of the view',
    (Length(VPlan.Changes) = TV_CHANGES) and (VPlan.Changes[TV_CHANGES - 1].Id = TV_CHANGES) and (VPlan.Layout = 'DBTable')
    and (VPlan.ViewClass = fgvCxGridDBTableView) and (VPlan.FormName = 'frmEvents'), IntToStr(Length(VPlan.Changes)));
  if Length(VPlan.Changes) <> TV_CHANGES then
    Exit;
  CheckText('P2 column order, then row order: QTY text + draw, NOTE OnFooBar + data text, ID text',
    ChangeLine(VPlan.Changes[0]) + NL + ChangeLine(VPlan.Changes[1]) + NL + ChangeLine(VPlan.Changes[2]) + NL +
    ChangeLine(VPlan.Changes[3]) + NL + ChangeLine(VPlan.Changes[4]),
    'uEventGen.dfm tvOrdersQTY|OnGetDisplayText|tvOrdersQTYGetDisplayText|True' + NL +
    'uEventGen.dfm tvOrdersQTY|OnCustomDrawCell|tvOrdersQTYCustomDrawCell|True' + NL +
    'uEventGen.dfm tvOrdersNOTE|OnFooBar|tvOrdersNOTEFooBar|False' + NL +
    'uEventGen.dfm tvOrdersNOTE|OnGetDataText|tvOrdersNOTEGetDataText|True' + NL +
    'uEventGen.dfm tvOrdersID|OnGetDisplayText|tvOrdersIDGetDisplayText|False');
  Check('P3 an event without a known signature is blocked and says so',
    VPlan.Changes[ID_NOTE_FOO - 1].Blocked.Contains('no handler signature is known for OnFooBar'), VPlan.Changes[ID_NOTE_FOO - 1].Blocked);
  Check('P4 two bodies for one field and event (field row + DL_LAYOUT_EVENTS DBTable) block the change',
    VPlan.Changes[ID_ID_TEXT - 1].Blocked.Contains('two bodies for ID OnGetDisplayText'), VPlan.Changes[ID_ID_TEXT - 1].Blocked);
  CheckText('P5 the assigned PRICE event is a remark, never a change', Joined(VPlan.Remarks),
    'tvOrdersPRICE.OnGetDisplayText is assigned to tvOrdersPRICEGetDisplayText already: not replaced');
  CheckText('P6 the notes name where each body is stored', Joined(VPlan.Notes),
    SRC_TEXT + NL + SRC_DRAW + NL + SRC_TABLE + NL + SRC_TABLE + NL + SRC_TEXT);
  Check('P7 three steps with the DevExpress parameter lists and a DLFR region holding the expanded macro',
    (Length(VPlan.Steps) = TV_HANDLERS) and (VPlan.Steps[1].Params = EventGenParams('OnCustomDrawCell'))
    and VPlan.Steps[1].Params.Contains('ACanvas: TcxCanvas') and VPlan.Steps[1].Body.Contains('memOrdersQTY.AsInteger > 10')
    and VPlan.Steps[1].Body.Contains('{$REGION ''DLFR tvOrdersQTY.OnCustomDrawCell ') and (VPlan.Steps[2].ChangeId = ID_NOTE_DATA));
  Check('P8 EventGenParams: the five survey events known, any other ''''',
    (EventGenParams('ongetdisplaytext') <> '') and (EventGenParams('OnGetDataText') <> '') and (EventGenParams('OnGetProperties') <> '')
    and (EventGenParams('OnGetCellHint') <> '') and (EventGenParams('OnFooBar') = ''));
  VAgain := PlanOf('tvOrders', TableRows);
  Check('P9 the plan id: 16 hex digits, the same for the same input, another for other rows',
    (Length(VPlan.PlanId) = PLAN_ID_LENGTH) and (VPlan.PlanId = VAgain.PlanId)
    and (PlanOf('tvOrders', [Row('QTY', 'OnGetDisplayText', TEXT_BODY, SRC_TEXT)]).PlanId <> VPlan.PlanId));
  CheckText('X1 text header', RenderEventGenText(VPlan)[1],
    'gen-events ORDERS -> tvOrders (TcxGridDBTableView, layout DBTable) in uEventGen.dfm: 5 changes, 2 blocked');
  VJson := TJSONObject.ParseJSONValue(RenderEventGenJson(VPlan)) as TJSONObject;
  try
    Check('J1 JSON: verb, layout, three handlers, the change set with five changes, the remark',
      (VJson <> nil) and (VJson.GetValue<string>('verb') = 'gen-events') and (VJson.GetValue<string>('layout') = 'DBTable')
      and (VJson.GetValue<TJSONArray>('handlers').Count = TV_HANDLERS)
      and (VJson.GetValue<string>('handlers[0].handler') = 'tvOrdersQTYGetDisplayText')
      and (VJson.GetValue<Integer>('changeSet.count') = TV_CHANGES) and (VJson.GetValue<TJSONArray>('remarks').Count = 1));
  finally
    VJson.Free;
  end;
end;

procedure TestApply;
var
  VPlan, VSecond: TEventGenPlan;
  VOutputs: TArray<TDfmwOutput>;
  VDfm, VPas, VWant: string;
  VForm: TGridCopyForm;
begin
  VPlan := PlanOf('tvOrders', TableRows);
  VOutputs := ApplyEventGen(VPlan, EventGenDefaultIds(VPlan));
  Check('A1 two outputs: the DFM and the unit, with the bytes the plan was made from', (Length(VOutputs) = 2)
    and (Length(VOutputs[0].OldBytes) = Length(VPlan.Form.DfmBytes)));
  if Length(VOutputs) <> 2 then
    Exit;
  VDfm := OutputOf(VOutputs, '.dfm');
  VWant := Text(VPlan.Form.DfmBytes).Replace(QTY_ANCHOR, QTY_ANCHOR + QTY_EVENTS).Replace(NOTE_ANCHOR, NOTE_ANCHOR + NOTE_EVENTS);
  CheckText('A2 the DFM: every byte kept, each new event after the last property of its column', VDfm, VWant);
  VPas := OutputOf(VOutputs, '.pas');
  Check('A3 the unit declares the three handlers and implements them with the DLFR region',
    VPas.Contains(DECL_TEXT + NL) and VPas.Contains(IMPL_TEXT) and VPas.Contains('procedure TfrmEvents.tvOrdersNOTEGetDataText(')
    and VPas.Contains('procedure TfrmEvents.tvOrdersQTYCustomDrawCell(') and VPas.Contains('AText := UpperCase(AText);')
    and VPas.Contains('AText := ''hand'';'), Shown(VPas));
  VForm := VPlan.Form;
  VForm.DfmBytes := VOutputs[0].NewBytes;
  VForm.UnitBytes := VOutputs[1].NewBytes;
  VSecond := PlanEventGen(VForm, Request('tvOrders', TableRows));
  Check('A4 a second run has nothing to apply: only the two blocked changes, four events reported as assigned',
    (Length(EventGenDefaultIds(VSecond)) = 0) and (Length(VSecond.Changes) = 2) and (Length(VSecond.Remarks) = 4), Joined(VSecond.Remarks));
  VOutputs := ApplyEventGen(VPlan, [2]);
  VDfm := OutputOf(VOutputs, '.dfm');
  Check('A5 a selection applies only its ids', VDfm.Contains('OnCustomDrawCell = tvOrdersQTYCustomDrawCell')
    and not VDfm.Contains('OnGetDisplayText = tvOrdersQTYGetDisplayText') and not OutputOf(VOutputs, '.pas').Contains('GetDataText('));
  Check('A6 no ids: no output', Length(ApplyEventGen(VPlan, nil)) = 0);
end;

procedure TestSelectAndRefusals;
var
  VPlan: TEventGenPlan;
  VIds: TArray<Integer>;
  VForm: TGridCopyForm;
begin
  VPlan := PlanOf('tvOrders', TableRows);
  VIds := SelectEventGen(VPlan, ['# plan ' + VPlan.PlanId, '2', '', '4']);
  Check('S1 --select lines: the plan line and two ids', (Length(VIds) = 2) and (VIds[0] = 2) and (VIds[1] = ID_NOTE_DATA));
  CheckRaises('S2 a --select file of another plan', procedure begin SelectEventGen(VPlan, ['# plan 0000000000000000', '1']); end,
    EEventGenError, 'the selection is of plan 0000000000000000');
  CheckRaises('S3 a blocked id in a --select file', procedure begin SelectEventGen(VPlan, ['3']); end, EFrChangeSetError, '3');
  CheckRaises('S4 apply: a blocked id', procedure begin ApplyEventGen(VPlan, [ID_ID_TEXT]); end, EEventGenError, 'change 5 is blocked');
  CheckRaises('S5 apply: an unknown id', procedure begin ApplyEventGen(VPlan, [99]); end, EEventGenError, 'no change 99');
  CheckRaises('R1 a view the form does not have', procedure begin PlanOf('tvNone', TableRows); end, EEventGenError, 'no grid view tvNone');
  CheckRaises('R2 a component that is no grid view', procedure begin PlanOf('cxGrid1', TableRows); end, EEventGenError,
    'is a TcxGrid, not a TcxGridDBTableView');
  VPlan := PlanEventGen(WithUnit('cxGraphics, ', ''), Request('tvOrders', TableRows));
  Check('R3 a unit without cxGraphics: OnCustomDrawCell blocked, OnGetDisplayText not (positive control)',
    VPlan.Changes[1].Blocked.Contains('does not use cxGraphics (OnCustomDrawCell)') and (VPlan.Changes[0].Blocked = ''),
    VPlan.Changes[1].Blocked);
  VPlan := PlanEventGen(WithUnit('Calls: string;', 'Calls: string;' + NL + '    tvOrdersQTYGetDisplayText: Integer;'),
    Request('tvOrders', TableRows));
  Check('R4 a handler name the unit has already is blocked; the other column is not',
    VPlan.Changes[0].Blocked.Contains('the unit already has tvOrdersQTYGetDisplayText') and (VPlan.Changes[1].Blocked = ''),
    VPlan.Changes[0].Blocked);
  VPlan := PlanOf('tvOrders', [Row('QTY', 'OnGetDisplayText', '{{NOSUCH}}.Clear;', SRC_TEXT)]);
  Check('R5 a macro naming a field the dataset lacks is blocked', (Length(VPlan.Changes) = 1) and (VPlan.Changes[0].Blocked <> ''));
  VForm := Fixture;
  VForm.UnitBytes := nil;
  VPlan := PlanEventGen(VForm, Request('tvOrders', TableRows));
  Check('R6 no unit: every change blocked, the reason says why',
    (Length(EventGenDefaultIds(VPlan)) = 0) and VPlan.Changes[0].Blocked.Contains('no unit'), VPlan.Changes[0].Blocked);
  VPlan := PlanOf('tvOrders', nil);
  Check('R7 no rows: no change and a remark', (Length(VPlan.Changes) = 0) and (Length(VPlan.Remarks) = 1)
    and VPlan.Remarks[0].Contains('no DBTable column event code for table ORDERS'), Joined(VPlan.Remarks));
end;

{ REV-FR 1.63 (REV-GAP E2): a view in an inherited form that the descendant DFM restates (`inherited tvOrders`) lists
  only the columns it changes; a column declared only in the ancestor DFM is not in these bytes. Its stored bodies get no
  change -- and a remark says why, instead of the plan reading as if the view had no such column. }
procedure TestInherited;
var
  VForm: TGridCopyForm;
  VPlan: TEventGenPlan;
  VRemarks: string;
begin
  VForm := Fixture;
  VForm.DfmBytes := Bytes(Text(VForm.DfmBytes).Replace('object frmEvents: TfrmEvents', 'inherited frmEvents: TfrmEvents')
    .Replace('    object tvOrders: TcxGridDBTableView', '    inherited tvOrders: TcxGridDBTableView')
    .Replace('      object tvOrdersQTY: TcxGridDBColumn' + NL + '        Caption = ''Qty''' + NL
      + '        DataBinding.FieldName = ''QTY''' + NL + '        Width = 50' + NL + '      end' + NL, ''));
  VPlan := PlanEventGen(VForm, Request('tvOrders', TableRows));
  Check('I1 control: the restated NOTE column is still planned', Joined(VPlan.Notes).Contains(SRC_TABLE)
    and (Length(VPlan.Changes) = TV_CHANGES - 2), IntToStr(Length(VPlan.Changes)));
  VRemarks := Joined(VPlan.Remarks);
  CheckText('I2 the ancestor-only QTY column: no change, one remark naming the view, the field and where to generate',
    if VRemarks.IndexOf('tvOrders is inherited') < 0 then VRemarks else VRemarks.Substring(VRemarks.IndexOf('tvOrders is inherited')),
    'tvOrders is inherited: QTY has stored column event code but no column in uEventGen.dfm (it is declared in the '
    + 'ancestor form only) -- generate in the ancestor''s DFM and unit');
end;

procedure TestBanded;var
  VPlan: TEventGenPlan;
  VOutputs: TArray<TDfmwOutput>;
begin
  VPlan := PlanOf('bvOrders', [Row('QTY', 'OnGetCellHint', HINT_BODY, SRC_BANDED)]);
  Check('B1 banded: one change bvOrdersQTY OnGetCellHint, layout DBBanded',
    (Length(VPlan.Changes) = 1) and (ChangeLine(VPlan.Changes[0]) = 'uEventGen.dfm bvOrdersQTY|OnGetCellHint|bvOrdersQTYGetCellHint|True')
    and (VPlan.Layout = 'DBBanded') and (VPlan.ViewClass = fgvCxGridDBBandedTableView));
  VOutputs := ApplyEventGen(VPlan, EventGenDefaultIds(VPlan));
  Check('B2 banded apply: the event after Position.RowIndex, the handler with the TPoint / TRect parameters',
    OutputOf(VOutputs, '.dfm').Contains('        Position.RowIndex = 0' + NL + '        OnGetCellHint = bvOrdersQTYGetCellHint' + NL)
    and OutputOf(VOutputs, '.pas').Contains('const AMousePos: TPoint; var AHintText: TCaption;'));
  VPlan := PlanEventGen(WithUnit('Winapi.Windows, ', ''), Request('bvOrders', [Row('QTY', 'OnGetCellHint', HINT_BODY, SRC_BANDED)]));
  Check('B3 OnGetCellHint needs a unit for TPoint / TRect',
    VPlan.Changes[0].Blocked.Contains('does not use System.Types or Types or Winapi.Windows or Windows'), VPlan.Changes[0].Blocked);
end;

{ REV-FR 1.63 (REVIEW-2 should-fix 2, REV-GAP E1 / E3): a layout view as the IDE streams it -- the items are direct
  children of the view, their TcxGridLayoutItem sits under a group or an auto-created group. Both items are planned and
  OnCustomDrawCell is not blocked (published on TcxCustomGridTableItem); run_v161_FR2EVENTS part 3 compiles and loads it. }
procedure TestLayout;
var
  VPlan: TEventGenPlan;
  VFormName, VLayout: string;
  VDfm: string;
begin
  EventGenTableOf(Fixture, 'lvOrders', VFormName, VLayout);
  CheckText('LV1 a layout view is layout DBLayout', VLayout, 'DBLayout');
  VPlan := PlanOf('lvOrders', [Row('QTY', 'OnCustomDrawCell', DRAW_BODY, SRC_LAYOUT),
    Row('NOTE', 'OnGetDataText', DATA_BODY, SRC_LAYOUT)]);
  Check('LV2 the plan is of a TcxGridDBLayoutView with two changes', (VPlan.ViewClass = fgvCxGridDBLayoutView)
    and (Length(VPlan.Changes) = 2), IntToStr(Length(VPlan.Changes)));
  if Length(VPlan.Changes) <> 2 then
    Exit;
  CheckText('LV3 both items (QTY under the auto-created group, NOTE under a group) get a change, none blocked',
    Joined([ChangeLine(VPlan.Changes[0]), ChangeLine(VPlan.Changes[1])]),
    'uEventGen.dfm lvOrdersQTY|OnCustomDrawCell|lvOrdersQTYCustomDrawCell|True' + NL +
    'uEventGen.dfm lvOrdersNOTE|OnGetDataText|lvOrdersNOTEGetDataText|True');
  VDfm := OutputOf(ApplyEventGen(VPlan, EventGenDefaultIds(VPlan)), '.dfm');
  Check('LV4 apply: each event after the LayoutItem line of its item',
    VDfm.Contains('        LayoutItem = lvOrdersLayoutItem1' + NL + '        OnCustomDrawCell = lvOrdersQTYCustomDrawCell' + NL)
    and VDfm.Contains('        LayoutItem = lvOrdersLayoutItem2' + NL + '        OnGetDataText = lvOrdersNOTEGetDataText' + NL));
end;

{ ---- 1.64 FR-TAILS: the FDGridProvider view ---- }
function FdgpFixture: TGridCopyForm;
begin
  Result := Default(TGridCopyForm);
  Result.DfmFile := TPath.GetFullPath(TPath.Combine(GFixtures, '..\' + FDGP_FOLDER + '\uEventGenFdgp.dfm'));
  Result.DfmBytes := TFile.ReadAllBytes(Result.DfmFile);
  Result.UnitFile := ChangeFileExt(Result.DfmFile, '.pas');
  Result.UnitBytes := TFile.ReadAllBytes(Result.UnitFile);
end;

function WithUnitOf(const pForm: TGridCopyForm; const pFrom, pTo: string): TGridCopyForm;
begin
  Result := pForm;
  Result.UnitBytes := Bytes(Text(Result.UnitBytes).Replace(pFrom, pTo));
end;

{ The DBTable rows LoadEventGenRows gives for the --make-repo-fdgp repository. }
function FdgpRows: TArray<TEventGenRow>;
begin
  Result := [Row('ID', 'OnGetDisplayText', ID_BODY, SRC_TEXT), Row('QTY', 'OnGetDisplayText', FDGP_TEXT_BODY, SRC_TEXT),
    Row('QTY', 'OnCustomDrawCell', DRAW_BODY, SRC_DRAW), Row('PRICE', 'OnGetDisplayText', PRICE_BODY, SRC_TEXT),
    Row('ID', 'OnGetDisplayText', ID_LAYOUT_BODY, SRC_TABLE), Row('NOTE', 'OnFooBar', FOO_BODY, SRC_TABLE),
    Row('NOTE', 'OnGetDataText', FDGP_DATA_BODY, SRC_TABLE)];
end;

function FdgpPlan(const pForm: TGridCopyForm; const pRows: TArray<TEventGenRow>): TEventGenPlan;
var
  VRequest: TEventGenRequest;
begin
  VRequest := Request('fvOrders', pRows);
  VRequest.Fields := ['ID', 'QTY', 'PRICE', 'NOTE'];
  Result := PlanEventGen(pForm, VRequest);
end;

function StepBody(const pPlan: TEventGenPlan; const pHandler: string): string;
var
  VStep: TEventGenStep;
begin
  Result := '';
  for VStep in pPlan.Steps do
    if VStep.Handler = pHandler then
      Exit(VStep.Body);
end;

procedure TestProvider;
var
  VPlan: TEventGenPlan;
  VFormName, VLayout, VTable, VDfm, VPas: string;
  VJson: TJSONValue;
begin
  VTable := EventGenTableOf(FdgpFixture, 'fvOrders', VFormName, VLayout);
  CheckText('FG1 a TFDGPGridTableView: layout DBTable, the table from DescribeKey TABLE=', VLayout + ' ' + VTable,
    'DBTable ORDERS');
  VPlan := FdgpPlan(FdgpFixture, FdgpRows);
  Check('FG2 the plan: Provider, a table view, five changes, two blocked, three steps', VPlan.Provider
    and (VPlan.ViewClass = fgvCxGridDBTableView) and (Length(VPlan.Changes) = FDGP_CHANGES)
    and (Length(VPlan.Steps) = FDGP_HANDLERS), Format('changes=%d steps=%d', [Length(VPlan.Changes), Length(VPlan.Steps)]));
  CheckText('FG3 the change lines (ID two bodies and NOTE OnFooBar blocked, PRICE assigned)',
    Joined([ChangeLine(VPlan.Changes[0]), ChangeLine(VPlan.Changes[1]), ChangeLine(VPlan.Changes[2]),
      ChangeLine(VPlan.Changes[3]), ChangeLine(VPlan.Changes[4])]),
    'uEventGenFdgp.dfm fvOrdersQTY|OnGetDisplayText|fvOrdersQTYGetDisplayText|True' + NL +
    'uEventGenFdgp.dfm fvOrdersQTY|OnCustomDrawCell|fvOrdersQTYCustomDrawCell|True' + NL +
    'uEventGenFdgp.dfm fvOrdersNOTE|OnFooBar|fvOrdersNOTEFooBar|False' + NL +
    'uEventGenFdgp.dfm fvOrdersNOTE|OnGetDataText|fvOrdersNOTEGetDataText|True' + NL +
    'uEventGenFdgp.dfm fvOrdersID|OnGetDisplayText|fvOrdersIDGetDisplayText|False');
  Check('FG4 OnGetDisplayText in the provider dialect: Sender.GridView and ARecord',
    StepBody(VPlan, 'fvOrdersQTYGetDisplayText').Contains(FDGP_TEXT_CODE), StepBody(VPlan, 'fvOrdersQTYGetDisplayText'));
  Check('FG5 OnCustomDrawCell: Sender and AViewInfo.GridRecord, .AsInteger Null-safe',
    StepBody(VPlan, 'fvOrdersQTYCustomDrawCell').Contains(FDGP_DRAW_CODE), StepBody(VPlan, 'fvOrdersQTYCustomDrawCell'));
  Check('FG6 OnGetDataText: the view data''s record of ARecordIndex',
    StepBody(VPlan, 'fvOrdersNOTEGetDataText').Contains(FDGP_DATA_CODE), StepBody(VPlan, 'fvOrdersNOTEGetDataText'));
  Check('FG7 the text names the provider class',
    Joined(RenderEventGenText(VPlan)).Contains('-> fvOrders (TFDGPGridTableView, layout DBTable) in uEventGenFdgp.dfm: 5 changes, 2 blocked'),
    Joined(RenderEventGenText(VPlan)));
  VJson := TJSONObject.ParseJSONValue(RenderEventGenJson(VPlan));
  try
    Check('FG8 JSON class TFDGPGridTableView', (VJson <> nil) and (VJson.GetValue<string>('class') = 'TFDGPGridTableView'));
  finally
    VJson.Free;
  end;
  VPlan := FdgpPlan(FdgpFixture, [Row('QTY', 'OnGetDisplayText', 'AText := {{NOPE}}.AsString;', SRC_TEXT),
    Row('NOTE', 'OnGetDisplayText', '{{NOTE}}.AsString := AText;', SRC_TEXT),
    Row('ID', 'OnGetDisplayText', 'AText := {{ID}}.FieldName;', SRC_TEXT)]);
  Check('FG9 blocked: a field the table lacks, a written macro, a member the dialect lacks', (Length(VPlan.Changes) = 3)
    and VPlan.Changes[0].Blocked.Contains('the table has no field NOPE') and (VPlan.Changes[1].Blocked <> '')
    and VPlan.Changes[2].Blocked.Contains('provider dialect'),
    Joined([VPlan.Changes[0].Blocked, VPlan.Changes[1].Blocked, VPlan.Changes[2].Blocked]));
  VPlan := FdgpPlan(WithUnitOf(FdgpFixture, 'System.Classes, System.Variants,', 'System.Classes,'),
    [Row('QTY', 'OnGetDisplayText', FDGP_TEXT_BODY, SRC_TEXT), Row('NOTE', 'OnGetDataText', DATA_BODY, SRC_TABLE)]);
  Check('FG10 a unit without System.Variants: the VarToStr body blocked, a body without a Variant call not (positive control)',
    (Length(VPlan.Changes) = 2) and VPlan.Changes[0].Blocked.Contains('System.Variants') and (VPlan.Changes[1].Blocked = ''));
  VPlan := PlanEventGen(FdgpFixture, Request('fvOrders', [Row('QTY', 'OnGetDisplayText', FDGP_TEXT_BODY, SRC_TEXT)]));
  Check('FG11 no Fields in the request: a macro body is blocked (the provider has no dataset to check against)',
    (Length(VPlan.Changes) = 1) and VPlan.Changes[0].Blocked.Contains('the table has no field QTY'));
  VPlan := FdgpPlan(FdgpFixture, FdgpRows);
  VDfm := OutputOf(ApplyEventGen(VPlan, EventGenDefaultIds(VPlan)), '.dfm');
  VPas := OutputOf(ApplyEventGen(VPlan, EventGenDefaultIds(VPlan)), '.pas');
  Check('FG12 apply: the events in the TFDGPGridColumn items, the handlers declared and implemented',
    VDfm.Contains('        Width = 50' + NL + '        OnGetDisplayText = fvOrdersQTYGetDisplayText' + NL +
      '        OnCustomDrawCell = fvOrdersQTYCustomDrawCell' + NL)
    and VDfm.Contains('DataBinding.FieldName = ''NOTE''' + NL + '        OnGetDataText = fvOrdersNOTEGetDataText' + NL)
    and VPas.Contains('    procedure fvOrdersNOTEGetDataText(Sender: TcxCustomGridTableItem; ARecordIndex: Integer; var AText: string);')
    and VPas.Contains(FDGP_DATA_CODE), VDfm);
  CheckRaises('FG13 a TcxGrid is still refused, the message names the provider class too',
    procedure begin PlanEventGen(FdgpFixture, Request('cxGrid1', nil)); end, EEventGenError, 'or TFDGPGridTableView');
end;

{ ---- the repository side ---- }
function NullIfEmpty(const pText: string): Variant;
begin
  if pText = '' then
    Result := Null
  else
    Result := pText;
end;

procedure InsertField(pConn: TFDConnection; const pField, pText, pDraw: string);
begin
  pConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "GRID_DISPLAYTEXT_BODY", ' +
    '"GRID_DRAWCELL_BODY") VALUES (''ORDERS'', :F, 1, :X, :D)',
    [pField, NullIfEmpty(pText), NullIfEmpty(pDraw)], [ftString, ftString, ftString]);
end;

procedure InsertEvent(pConn: TFDConnection; const pTable, pField, pLayout, pEvent, pCode: string);
begin
  pConn.ExecSQL('INSERT INTO "DL_LAYOUT_EVENTS" ("TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE") ' +
    'VALUES (:T, :F, :L, :E, :C)', [pTable, pField, pLayout, pEvent, pCode]);
end;

{ The repository of the fixture rows (table ORDERS) plus rows the loader must leave out. }
procedure MakeRepo(const pPath: string);
var
  VConn: TFDConnection;
begin
  if TFile.Exists(pPath) then
    TFile.Delete(pPath);
  CreateRepository(pPath, REPO_SCHEMA_VERSION);
  VConn := OpenRepository(pPath, False);
  try
    InsertField(VConn, 'ID', ID_BODY, '');
    InsertField(VConn, 'QTY', TEXT_BODY, DRAW_BODY);
    InsertField(VConn, 'PRICE', PRICE_BODY, '');
    InsertField(VConn, 'NOTE', '', '');
    InsertEvent(VConn, 'ORDERS', 'NOTE', 'DBTable', 'OnGetDataText', DATA_BODY);
    InsertEvent(VConn, 'ORDERS', 'NOTE', 'DBTable', 'OnFooBar', FOO_BODY);
    InsertEvent(VConn, 'ORDERS', 'ID', 'DBTable', 'OnGetDisplayText', ID_LAYOUT_BODY);
    InsertEvent(VConn, 'ORDERS', 'QTY', 'DBBanded', 'OnGetCellHint', HINT_BODY);
    InsertEvent(VConn, 'ORDERS', 'QTY', 'DBLayout', 'OnCustomDrawCell', DRAW_BODY);
    InsertEvent(VConn, 'ORDERS', 'NOTE', 'DBLayout', 'OnGetDataText', DATA_BODY);
    InsertEvent(VConn, 'ORDERS', '', 'DBTable', 'OnCustomDrawCell', VIEW_BODY);
    InsertEvent(VConn, 'OTHER', 'QTY', 'DBTable', 'OnGetDataText', DATA_BODY);
  finally
    VConn.Free;
  end;
end;

{ 1.64 FR-TAILS: the repository of the FDGP rows (FdgpRows), for run_v164_FDGPEVENTS.ps1. }
procedure MakeRepoFdgp(const pPath: string);
var
  VConn: TFDConnection;
begin
  if TFile.Exists(pPath) then
    TFile.Delete(pPath);
  CreateRepository(pPath, REPO_SCHEMA_VERSION);
  VConn := OpenRepository(pPath, False);
  try
    InsertField(VConn, 'ID', ID_BODY, '');
    InsertField(VConn, 'QTY', FDGP_TEXT_BODY, DRAW_BODY);
    InsertField(VConn, 'PRICE', PRICE_BODY, '');
    InsertField(VConn, 'NOTE', '', '');
    InsertEvent(VConn, 'ORDERS', 'NOTE', 'DBTable', 'OnGetDataText', FDGP_DATA_BODY);
    InsertEvent(VConn, 'ORDERS', 'NOTE', 'DBTable', 'OnFooBar', FOO_BODY);
    InsertEvent(VConn, 'ORDERS', 'ID', 'DBTable', 'OnGetDisplayText', ID_LAYOUT_BODY);
  finally
    VConn.Free;
  end;
end;

function RowsText(const pRows: TArray<TEventGenRow>): string;
var
  VRow: TEventGenRow;
begin
  Result := '';
  for VRow in pRows do
    Result := Result + VRow.FieldName + ' ' + VRow.Event + ' ' + VRow.Source + NL;
end;

procedure TestLoader;
var
  VPath: string;
  VConn: TFDConnection;
  VRows: TArray<TEventGenRow>;
begin
  VPath := TPath.Combine(TPath.GetTempPath, Format('drag-lint-eventgen-%d.dlrepo', [GetCurrentProcessId]));
  MakeRepo(VPath);
  try
    VConn := OpenRepository(VPath, True);
    try
      VRows := LoadEventGenRows(VConn, 'orders', 'DBTable');
      CheckText('L1 DBTable: the field-row bodies in rowid order, then the DL_LAYOUT_EVENTS DBTable rows with a field',
        RowsText(VRows), RowsText(TableRows));
      Check('L2 the bodies as stored', (Length(VRows) = Length(TableRows)) and (VRows[2].Body = DRAW_BODY) and (VRows[6].Body = DATA_BODY));
      CheckText('L3 DBBanded: only its DL_LAYOUT_EVENTS rows (no field-row body: those are DBTable only)',
        RowsText(LoadEventGenRows(VConn, 'ORDERS', 'dbbanded')), 'QTY OnGetCellHint ' + SRC_BANDED + NL);
      { REV-FR 1.63: ORDERS has DBLayout rows now (the layout-view fixture); a table without rows keeps the pin. }
      Check('L4 a layout without rows gives none', Length(LoadEventGenRows(VConn, 'OTHER', 'DBLayout')) = 0);
      CheckText('L6 DBLayout: only its DL_LAYOUT_EVENTS rows', RowsText(LoadEventGenRows(VConn, 'ORDERS', 'DBLayout')),
        'NOTE OnGetDataText ' + SRC_LAYOUT + NL + 'QTY OnCustomDrawCell ' + SRC_LAYOUT + NL);
      CheckText('L7 LoadEventGenFields: the table''s field names in rowid order; another table none',
        Joined(LoadEventGenFields(VConn, 'orders')) + '|' + Joined(LoadEventGenFields(VConn, 'OTHER')),
        'ID' + NL + 'QTY' + NL + 'PRICE' + NL + 'NOTE|');
    finally
      VConn.Free;
    end;
  finally
    TFile.Delete(VPath);
  end;
  VPath := TPath.Combine(TPath.GetTempPath, Format('drag-lint-eventgen2-%d.dlrepo', [GetCurrentProcessId]));
  CreateRepository(VPath, OLD_SCHEMA);
  try
    VConn := OpenRepository(VPath, True);
    try
      CheckRaises('L5 a schema-2 repository is refused', procedure begin LoadEventGenRows(VConn, 'T', 'DBTable'); end,
        EEventGenError, 'repo migrate --apply');
    finally
      VConn.Free;
    end;
  finally
    TFile.Delete(VPath);
  end;
end;

begin
  if (ParamCount = ARG_FIRST) and (ParamStr(ARG_SWITCH) = '--make-repo') then
  begin
    MakeRepo(ParamStr(ARG_FIRST));
    Writeln('REPO ', ParamStr(ARG_FIRST));
    Exit;
  end;
  if (ParamCount = ARG_FIRST) and (ParamStr(ARG_SWITCH) = '--make-repo-fdgp') then
  begin
    MakeRepoFdgp(ParamStr(ARG_FIRST));
    Writeln('REPO ', ParamStr(ARG_FIRST));
    Exit;
  end;
  GFixtures := if ParamCount >= 1 then ParamStr(1)
    else TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\fixtures\fieldrepo\eventgen'));
  try
    TestPlanTableView;
    TestApply;
    TestSelectAndRefusals;
    TestBanded;
    TestLayout;
    TestProvider;
    TestInherited;
    TestLoader;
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
