program DfmReadGcr2Tests;

{ Self-contained console test runner (no DUnitX) for lane GCR-2 (drag-lint 1.56): the dataset / field tests DfmRead
  exports, SourceOf / FieldSource of DfmReadPlan (one resolver, two callers), the module finder of DfmReadInherit (a
  module in another folder) and the planner extension lane LIN-2 registers into. One PASS/FAIL line per case, a summary
  line, exit code 1 on any failure.
  Usage: DfmReadGcr2Tests <fixture folder tests\fixtures\v156\GCR2> <empty work folder>
  The CLI side is tests\autotest\run_v156_GCR2.ps1. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.DfmReadInherit,
  DRagLint.FieldRepo.DfmReadPlan,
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
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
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
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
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
  DRagLint.FieldRepo.CaptionSources in '..\..\src\sql\DRagLint.FieldRepo.CaptionSources.pas',
  DRagLint.FieldRepo.CrossTable in '..\..\src\sql\DRagLint.FieldRepo.CrossTable.pas',
  DRagLint.FieldRepo.DatasetHome in '..\..\src\sql\DRagLint.FieldRepo.DatasetHome.pas',
  DRagLint.FieldRepo.DfmReadCalc in '..\..\src\sql\DRagLint.FieldRepo.DfmReadCalc.pas',
  DRagLint.FieldRepo.DfmReadLinks in '..\..\src\sql\DRagLint.FieldRepo.DfmReadLinks.pas',
  DRagLint.FieldRepo.DfmReadSelection in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSelection.pas',
  DRagLint.FieldRepo.DfmReadSql in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSql.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.Exceptions in '..\..\src\sql\DRagLint.FieldRepo.Exceptions.pas',
  DRagLint.FieldRepo.GridColumnEvents in '..\..\src\sql\DRagLint.FieldRepo.GridColumnEvents.pas',
  DRagLint.FieldRepo.DatasetEvents in '..\..\src\sql\DRagLint.FieldRepo.DatasetEvents.pas',
  DRagLint.FieldRepo.GridModel in '..\..\src\sql\DRagLint.FieldRepo.GridModel.pas',
  DRagLint.FieldRepo.GridRead in '..\..\src\sql\DRagLint.FieldRepo.GridRead.pas',
  DRagLint.FieldRepo.GridReadPlan in '..\..\src\sql\DRagLint.FieldRepo.GridReadPlan.pas',
  DRagLint.FieldRepo.GridViewEventRead in '..\..\src\sql\DRagLint.FieldRepo.GridViewEventRead.pas',
  DRagLint.FieldRepo.GridViewEvents in '..\..\src\sql\DRagLint.FieldRepo.GridViewEvents.pas',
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
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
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
  NOTE_TEXT = 'written by the extension';

var
  GPass, GFail, GCalls: Integer;
  GFix, GWork: string;
  GSeen: string;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
    Inc(GPass)
  else
    Inc(GFail);
  Writeln(if pOk then 'PASS ' else 'FAIL ', pName, if pOk or (pDetail = '') then '' else ' -- ' + pDetail);
end;

procedure CheckText(const pName, pGot, pWant: string);
begin
  Check(pName, pGot = pWant, 'got <' + pGot + '> want <' + pWant + '>');
end;

function Fix(const pName: string): string;
begin
  Result := TPath.Combine(GFix, pName);
end;

{ ---- DfmRead exports ---- }

procedure TestClasses;
begin
  Check('E1 TFDQuery is a dataset class', IsDatasetClass('tfdquery'));
  Check('E2 control: TForm is none', not IsDatasetClass('TForm'));
  Check('E3 a known field class is a persistent field under any owner', IsPersistentFieldClass('TIntegerField', False));
  Check('E4 an unknown ...Field class only under a known dataset', IsPersistentFieldClass('TMyOddField', True)
    and not IsPersistentFieldClass('TMyOddField', False));
  Check('E5 control: a class that does not end in Field', not IsPersistentFieldClass('TDataSource', True));
  Check('E6 FieldKind wins', DfmFieldKind('TStringField', 'fkLookup', '', '') = frkLookup);
  Check('E7 legacy Calculated / Lookup', (DfmFieldKind('TFloatField', '', '', 'True') = frkCalc)
    and (DfmFieldKind('TStringField', '', 'True', '') = frkLookup));
  Check('E8 TAggregateField', DfmFieldKind('TAggregateField', '', '', '') = frkAggregate);
  Check('E9 control: nothing stated is data', DfmFieldKind('TIntegerField', '', '', '') = frkData);
end;

{ ---- one resolver ---- }

function DataField(const pName: string; const pOrigin: string = ''): TDfmrField;
begin
  Result := Default(TDfmrField);
  Result.CompName := 'x' + pName;
  Result.FieldName := pName;
  Result.FieldClass := 'TIntegerField';
  Result.Kind := frkData;
  Result.Origin := pOrigin;
end;

{ `TABLE.COLUMN`, or `-(reason)`. }
function Resolved(const pDataset: TDfmrDataset; const pField: TDfmrField): string;
var
  VSource: TDatasetSource;
  VTable, VColumn, VReason: string;
begin
  VSource := SourceOf(pDataset);
  if FieldSource(VSource, pField, VTable, VColumn, VReason) then
    Result := VTable + '.' + VColumn
  else
    Result := '-(' + VReason + ')';
end;

procedure TestResolver;
var
  VDataset: TDfmrDataset;
  VCalc: TDfmrField;
begin
  VDataset := Default(TDfmrDataset);
  VDataset.Name := 'tbl';
  VDataset.TableName := 'Orders.DB';
  CheckText('R1 TableName', Resolved(VDataset, DataField('Qty')), 'ORDERS.QTY');
  VDataset.UpdateTableName := 'ORD2';
  CheckText('R2 UpdateTableName wins', Resolved(VDataset, DataField('Qty')), 'ORD2.QTY');
  VDataset := Default(TDfmrDataset);
  VDataset.Sql := 'select ID, NAME as TITLE from CUSTOMERS';
  CheckText('R3 a SELECT over one table, through the select list', Resolved(VDataset, DataField('TITLE')), 'CUSTOMERS.NAME');
  VCalc := DataField('TOTAL');
  VCalc.Kind := frkCalc;
  CheckText('R4 a calc field has the table of the SELECT', Resolved(VDataset, VCalc), 'CUSTOMERS.TOTAL');
  VDataset.Sql := 'select O.ID, C.NAME from ORDERS O join CUSTOMERS C on C.ID = O.CUST_ID';
  Check('R5 a join has no table of its own', SourceOf(VDataset).IsJoin and (SourceOf(VDataset).TableName = ''));
  CheckText('R6 ... its data field has the table of its qualifier', Resolved(VDataset, DataField('NAME')), 'CUSTOMERS.NAME');
  VDataset := Default(TDfmrDataset);
  CheckText('R7 control: nothing stated', Resolved(VDataset, DataField('ID')), '-(no TableName and no SQL in the DFM)');
end;

{ ---- module finder ---- }

procedure TestUsedUnits;
begin
  CheckText('M1 both uses clauses, comments and `in` paths left out',
    string.Join(',', UsedUnitsOf('unit a; interface uses System.Classes, { uGhost, } uMod, uMain.Model in ''x\y.pas'';'
    + ' implementation uses uTwin; // uses uNot;'#13#10' end.')), 'System.Classes,uMod,uMain.Model,uTwin');
  CheckText('M2 control: no uses clause', string.Join(',', UsedUnitsOf('unit a; interface implementation end.')), '');
end;

procedure TestModules;
var
  VFinder: IDfmrModuleFinder;
  VBare: string;
begin
  VFinder := NewDfmrModuleFinder;
  CheckText('M3 a module in a subfolder', VFinder.ModuleFile(Fix('uForm.dfm'), 'dmMod'), Fix('dm\uMod.dfm'));
  CheckText('M4 a form below the project file: a sibling folder', VFinder.ModuleFile(Fix('sub\uSub.dfm'), 'DMMOD'),
    Fix('dm\uMod.dfm'));
  CheckText('M5 two DFMs of the used unit: none', VFinder.ModuleFile(Fix('uForm.dfm'), 'dmTwin'), '');
  CheckText('M6 the unit is not used: none', VFinder.ModuleFile(Fix('uForm.dfm'), 'dmGhost'), '');
  CheckText('M7 a used unit without a DFM: none', VFinder.ModuleFile(Fix('uForm.dfm'), 'dmGone'), '');
  CheckText('M8 a DFM without a unit: none', VFinder.ModuleFile(Fix('orph\uOrphan.dfm'), 'dmMod'), '');
  CheckText('M9 one note, for the two DFMs', string.Join(' / ', VFinder.Notes),
    'uForm.dfm: 2 DFMs of the used unit uTwin have the root dmTwin (dm\uTwin.dfm, dm2\uTwin.dfm): module not read');
  VBare := TPath.Combine(GWork, 'bare');
  TDirectory.CreateDirectory(TPath.Combine(VBare, 'sub'));
  TDirectory.CreateDirectory(TPath.Combine(VBare, 'dm'));
  TFile.Copy(Fix('sub\uSub.dfm'), TPath.Combine(VBare, 'sub\uSub.dfm'), True);
  TFile.Copy(Fix('sub\uSub.pas'), TPath.Combine(VBare, 'sub\uSub.pas'), True);
  TFile.Copy(Fix('dm\uMod.dfm'), TPath.Combine(VBare, 'dm\uMod.dfm'), True);
  CheckText('M10 control: no project file above the form, the sibling folder is not searched',
    NewDfmrModuleFinder.ModuleFile(TPath.Combine(VBare, 'sub\uSub.dfm'), 'dmMod'), '');
end;

{ ---- planner extension ---- }

function HasProp(const pPlan: TDfmrPlan; const pTarget, pProp: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to High(pPlan.ChangeSet.Changes) do
    if SameText(pPlan.ChangeSet.Changes[VI].Target, pTarget) and SameText(pPlan.ChangeSet.Changes[VI].Prop, pProp) then
      Exit(VI);
end;

procedure Extension(pHost: TDfmrPlanHost);
var
  VReport: TDfmrDatasetReport;
begin
  Inc(GCalls);
  GSeen := Format('files=%d repo=%s changes=%d', [Length(pHost.Files), BoolToStr(pHost.Repo <> nil, True),
    Length(pHost.Changes)]);
  for VReport in pHost.Datasets do
    if SameText(VReport.Dataset, 'tblLocal') then
      GSeen := GSeen + ' ' + ExtractFileName(VReport.DfmFile) + ':' + VReport.TableName;
  pHost.AddFieldChange(fcoUpdate, 'LOCALS', 'ID', REPO_COL_NOTES, '', NOTE_TEXT, nil, False);
  pHost.Warn('extension ran');
end;

procedure TestExtension;
var
  VRepo: TFDConnection;
  VFile, VPath: string;
  VPlan: TDfmrPlan;
  VChosen: TArray<TFrChange>;
  VChange: TFrChange;
  VAt: Integer;
  VQuery: TFDQuery;
begin
  VPath := TPath.Combine(GWork, 'ext.dlrepo');
  VFile := Fix('uForm.dfm');
  CreateRepository(VPath);
  VRepo := OpenRepository(VPath, False);
  try
    VPlan := PlanDfmRead(VRepo, [VFile], '');
    Check('H1 control: no extension registered, no NOTES change', HasProp(VPlan, 'DL_FIELDS_INFO LOCALS|ID', REPO_COL_NOTES) < 0);
    RegisterDfmrPlanExtension(Extension);
    try
      VPlan := PlanDfmRead(VRepo, [VFile], '');
    finally
      RegisterDfmrPlanExtension(nil);
    end;
    Check('H2 the extension is called once per plan', GCalls = 1, IntToStr(GCalls));
    Check('H3 it sees the files, the repository, the changes planned so far and the datasets with their DFM path',
      GSeen.StartsWith('files=1 repo=True changes=') and (not GSeen.Contains('changes=0'))
      and GSeen.EndsWith(' uForm.dfm:LOCALS'), GSeen);
    VAt := HasProp(VPlan, 'DL_FIELDS_INFO LOCALS|ID', REPO_COL_NOTES);
    Check('H4 its change is in the plan, unchecked as asked, with its item', (VAt >= 0)
      and (not VPlan.ChangeSet.Changes[VAt].Checked) and (VPlan.ChangeSet.Changes[VAt].Id = VAt + 1)
      and (VPlan.Items[VAt].TableName = 'LOCALS') and (VPlan.Items[VAt].FieldName = 'ID')
      and (VPlan.ChangeSet.Changes[VAt].NewValue = NOTE_TEXT));
    Check('H5 its warning is a warning of the plan', string.Join('|', VPlan.Warnings).Contains('extension ran'));
    VChosen := nil;
    for VChange in VPlan.ChangeSet.Changes do
      if VChange.Checked or (VChange.Id = VAt + 1) then
        VChosen := VChosen + [VChange];
    ApplyDfmRead(VRepo, VPlan, VChosen);
    VQuery := TFDQuery.Create(nil);
    try
      VQuery.Connection := VRepo;
      VQuery.Open('SELECT NOTES FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''LOCALS'' AND FIELD_NAME = ''ID''');
      try
        CheckText('H6 the applier writes the change of the extension', VQuery.Fields[0].AsString, NOTE_TEXT);
      finally
        VQuery.Close;
      end;
    finally
      VQuery.Free;
    end;
    VPlan := PlanDfmRead(VRepo, [VFile], '');
    Check('H7 control: unregistered, it is not called again', GCalls = 1, IntToStr(GCalls));
  finally
    VRepo.Free;
  end;
end;

begin
  try
    if ParamCount < 2 then
      raise Exception.Create('usage: DfmReadGcr2Tests <fixture folder> <work folder>');
    GFix := TPath.GetFullPath(ParamStr(1));
    GWork := TPath.GetFullPath(ParamStr(2));
    TestClasses;
    TestResolver;
    TestUsedUnits;
    TestModules;
    TestExtension;
  except
    on E: Exception do
      Check('no exception', False, E.ClassName + ': ' + E.Message);
  end;
  Writeln(Format('Summary: pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
