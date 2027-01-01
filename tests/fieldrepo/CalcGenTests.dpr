program CalcGenTests;

(* Self-contained console test runner (no DUnitX) for lane FR2-CALC (drag-lint 1.61, `repo gen-calc`): the volatile
   region of HandlersRegions (marker, find, replace, conversion of a hashed region, replaced-line count) and the volatile
   job of Handlers.ApplyHandlerJob (insert, rewrite of a hand edit, conversion, refusal of a hand-edited hashed region,
   gen-handlers skipping a volatile region, hand code around the region). One PASS/FAIL line per case, a summary line,
   exit code 1 on any failure. The CLI and the form compile are the DLTester twin DLT.T4e3.Calcgen (tests\dltester\areas\t4e3). *)

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.FieldRepo.OrmNames in '..\..\src\sql\DRagLint.FieldRepo.OrmNames.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.CalcPlace in '..\..\src\sql\DRagLint.FieldRepo.CalcPlace.pas',
  DRagLint.FieldRepo.HandlersRegions in '..\..\src\sql\DRagLint.FieldRepo.HandlersRegions.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.Handlers in '..\..\src\sql\DRagLint.FieldRepo.Handlers.pas',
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
  DRagLint.FieldRepo.ChangeSet in '..\..\src\sql\DRagLint.FieldRepo.ChangeSet.pas',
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
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.Exceptions in '..\..\src\sql\DRagLint.FieldRepo.Exceptions.pas',
  DRagLint.FieldRepo.GridColumnEvents in '..\..\src\sql\DRagLint.FieldRepo.GridColumnEvents.pas',
  DRagLint.FieldRepo.DatasetEvents in '..\..\src\sql\DRagLint.FieldRepo.DatasetEvents.pas',
  DRagLint.FieldRepo.GridModel in '..\..\src\sql\DRagLint.FieldRepo.GridModel.pas',
  DRagLint.FieldRepo.GridRead in '..\..\src\sql\DRagLint.FieldRepo.GridRead.pas',
  DRagLint.FieldRepo.GridReadPlan in '..\..\src\sql\DRagLint.FieldRepo.GridReadPlan.pas',
  DRagLint.FieldRepo.GridViewEventRead in '..\..\src\sql\DRagLint.FieldRepo.GridViewEventRead.pas',
  DRagLint.FieldRepo.GridViewEvents in '..\..\src\sql\DRagLint.FieldRepo.GridViewEvents.pas',
  DRagLint.FieldRepo.Locate in '..\..\src\sql\DRagLint.FieldRepo.Locate.pas',
  DRagLint.FieldRepo.RelationGraph in '..\..\src\sql\DRagLint.FieldRepo.RelationGraph.pas',
  DRagLint.FieldRepo.RelationRepo in '..\..\src\sql\DRagLint.FieldRepo.RelationRepo.pas',
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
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
  REGION_ID = 'tblA.OnCalcFields';
  CALC_A = 'begin // A' + NL + '  tA.AsFloat := 1;' + NL + 'end;' + NL;
  CALC_B = 'begin // A' + NL + '  tA.AsFloat := 2;' + NL + 'end;' + NL;

var
  GPass, GFail: Integer;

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
  Check(pName, pGot = pWant, 'got <' + pGot.Replace(NL, '|') + '> want <' + pWant.Replace(NL, '|') + '>');
end;

function L(const pLines: array of string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pLines do
    Result := Result + VLine + NL;
end;

function Indented(const pContent: string): string;
begin
  Result := '  ' + pContent.TrimRight.Replace(NL, NL + '  ') + NL;
end;

function FormUnit(const pBody: string): string;
begin
  Result := L(['unit u1;', '', 'interface', '', 'type', '  TfrmA = class(TForm)', '    procedure tblACalcFields(DataSet: TDataSet);',
    '  end;', '', 'implementation', '']) + 'procedure TfrmA.tblACalcFields(DataSet: TDataSet);' + NL + pBody + NL + 'end.' + NL;
end;

function Job(const pContent: string; pVolatile: Boolean): TFrhJob;
begin
  Result := Default(TFrhJob);
  Result.RegionId := REGION_ID;
  Result.Method := 'TfrmA.tblACalcFields';
  Result.StdParams := ['DataSet'];
  Result.Content := pContent;
  Result.Volatile := pVolatile;
  Result.Components := ['tA'];
end;

var
  GNotes: string; // of the last Apply

function Apply(const pText: string; const pJob: TFrhJob; out pState: TFrhState; out pReason: string): string;
var
  VItem: TFrhItem;
begin
  Result := ApplyHandlerJob(pText, 'u1.pas', pJob, VItem);
  GNotes := string.Join('|', VItem.Notes);
  pState := VItem.State;
  pReason := VItem.Reason;
end;

{ ---- region text ---- }

procedure TestRegions;
var
  VRegion: TDlfrRegion;
  VReason, VText, VHashed: string;
  VState: TDlfrRegionState;
begin
  CheckText('R1 the volatile marker pair', RenderVolatileRegion(REGION_ID, '  x;' + NL, '  ', NL),
    '  {$REGION ''DLFR tblA.OnCalcFields volatile''}' + NL + '  x;' + NL + '  {$ENDREGION ''DLFR tblA.OnCalcFields''}' + NL);
  VText := L(['begin']) + RenderVolatileRegion(REGION_ID, '  x;' + NL, '  ', NL) + L(['end.']);
  VState := FindDlfrRegion(VText, REGION_ID, VRegion, VReason);
  Check('R2 a volatile region is found as volatile, never as intact',
    (VState = drsEdited) and VRegion.Volatile and VReason.StartsWith('volatile:') and (VRegion.Hash = ''), VReason);
  Check('R3 the volatile writer may use it, the hashed writer may not',
    DlfrRegionUsable(VState, VRegion, True) and not DlfrRegionUsable(VState, VRegion, False));
  VHashed := L(['begin']) + RenderDlfrRegion(REGION_ID, '  x;' + NL, '  ', NL) + L(['end.']);
  VState := FindDlfrRegion(VHashed, REGION_ID, VRegion, VReason);
  Check('R4 control: a hashed region is intact and not volatile; only the hashed writer may use it',
    (VState = drsIntact) and not VRegion.Volatile and DlfrRegionUsable(VState, VRegion, False) and not DlfrRegionUsable(VState, VRegion, True));
  CheckText('R5 converting a hashed region makes its marker volatile and keeps the end marker',
    ReplaceVolatileContent(VHashed, VRegion, '  y;' + NL), L(['begin']) + RenderVolatileRegion(REGION_ID, '  y;' + NL, '  ', NL) + L(['end.']));
  VState := FindDlfrRegion(VText, REGION_ID, VRegion, VReason);
  Check('R6 a volatile region that holds the content already: the text is the same object of text',
    ReplaceVolatileContent(VText, VRegion, '  x;' + NL) = VText);
  VText := L(['begin', '  {$REGION ''DLFR tblA.OnCalcFields volatile''}', '  x;', '  {$ENDREGION ''DLFR other''}', 'end.']);
  Check('R7 a volatile region whose end names another id is unusable for both writers',
    FindDlfrRegion(VText, REGION_ID, VRegion, VReason) = drsUnusable, VReason);
  VText := L(['begin', '  {$REGION ''DLFR tblA.OnCalcFields volatilex''}', '  x;', '  {$ENDREGION ''DLFR tblA.OnCalcFields''}', 'end.']);
  VState := FindDlfrRegion(VText, REGION_ID, VRegion, VReason);
  Check('R8 a near-miss word is not volatile (hand-edited header, no hash)', (VState = drsEdited) and not VRegion.Volatile, VReason);
  Check('R9 no line replaced when the content is the same, blanks aside', ReplacedLineCount('  a;' + NL + NL + 'b;' + NL, 'a;' + NL + '  b;  ' + NL) = 0);
  Check('R10 one edited line counts once', ReplacedLineCount('a;' + NL + 'b := 2;' + NL, 'a;' + NL + 'b := 1;' + NL) = 1);
  Check('R11 a line repeated twice and generated once counts once', ReplacedLineCount('a;' + NL + 'a;' + NL, 'a;' + NL) = 1);
end;

{ ---- the volatile job ---- }

procedure TestVolatileJob;
var
  VState: TFrhState;
  VReason, VOut, VWant, VEdited, VHashed, VWithAfter: string;
begin
  VWant := FormUnit(L(['begin', '  x := 1;']) + RenderVolatileRegion(REGION_ID, Indented(CALC_A), '  ', NL) + L(['end;']));
  VOut := Apply(FormUnit(L(['begin', '  x := 1;', 'end;'])), Job(CALC_A, True), VState, VReason);
  Check('V1 a volatile region is inserted at the END of the handler', VState = fhsInserted, VReason);
  CheckText('V1 text', VOut, VWant);
  VOut := Apply(VWant, Job(CALC_A, True), VState, VReason);
  Check('V2 a second run changes nothing', (VState = fhsUnchanged) and (VOut = VWant), VReason);
  VEdited := VWant.Replace('tA.AsFloat := 1;', 'tA.AsFloat := 99; // mine');
  VOut := Apply(VEdited, Job(CALC_A, True), VState, VReason);
  Check('V3 a hand edit inside the volatile region is overwritten', (VState = fhsUpdated) and (VOut = VWant), VReason + ' ' + VOut);
  CheckText('V3 notes: the replaced line is counted', GNotes, 'volatile: 1 hand-edited lines replaced (the backup keeps them)');
  VOut := Apply(VWant, Job(CALC_B, True), VState, VReason);
  Check('V4 a new repository body rewrites the region', (VState = fhsUpdated) and ContainsStr(VOut, 'tA.AsFloat := 2;') and not ContainsStr(VOut, 'tA.AsFloat := 1;'), VReason);
  VWithAfter := VWant.Replace(L(['  {$ENDREGION ''DLFR tblA.OnCalcFields''}', 'end;']),
    L(['  {$ENDREGION ''DLFR tblA.OnCalcFields''}', '  if tA.AsFloat > 9 then', '    tA.AsFloat := 9;', 'end;']));
  VOut := Apply(VWithAfter, Job(CALC_B, True), VState, VReason);
  Check('V5 hand code before and after the region survives a rewrite', (VState = fhsUpdated) and ContainsStr(VOut, '  x := 1;' + NL)
    and ContainsStr(VOut, '  {$ENDREGION ''DLFR tblA.OnCalcFields''}' + NL + '  if tA.AsFloat > 9 then' + NL + '    tA.AsFloat := 9;' + NL + 'end;'), VOut);
  VHashed := FormUnit(L(['begin', '  x := 1;']) + RenderDlfrRegion(REGION_ID, Indented(CALC_A), '  ', NL) + L(['end;']));
  VOut := Apply(VHashed, Job(CALC_A, False), VState, VReason);
  Check('V6 control: gen-handlers keeps its hashed region', (VState = fhsUnchanged) and (VOut = VHashed), VReason);
  VOut := Apply(VHashed, Job(CALC_A, True), VState, VReason);
  Check('V7 a hashed region of the same id is converted to volatile', (VState = fhsUpdated) and (VOut = VWant), VReason + ' ' + VOut);
  CheckText('V7 notes', GNotes, 'converted: the hashed region is volatile now');
  VEdited := VHashed.Replace('tA.AsFloat := 1;', 'tA.AsFloat := 5;');
  VOut := Apply(VEdited, Job(CALC_A, True), VState, VReason);
  Check('V8 a hand-edited hashed region is refused, not converted', (VState = fhsRefused) and (VOut = VEdited)
    and ContainsText(VReason, 'hand-edited') and ContainsText(VReason, 'not converted'), VReason);
  VOut := Apply(VWant, Job(CALC_B, False), VState, VReason);
  Check('V9 gen-handlers skips a handler that holds a volatile region (no second region)', (VState = fhsSkipped) and (VOut = VWant)
    and ContainsText(VReason, 'volatile'), VReason);
  VOut := Apply(FormUnit(L(['begin', '  x := 1;', 'end;'])), Job(CALC_A, False), VState, VReason);
  Check('V10 control: gen-handlers still inserts a hashed region where there is none', (VState = fhsInserted)
    and ContainsStr(VOut, 'DLFR tblA.OnCalcFields hash=') and not ContainsStr(VOut, 'volatile'), VReason);
  Check('V13 the content of a hashed region about to be converted is not hand code (K7b)',
    not HandlerHoldsCode(VHashed, 'u1.pas', Job(CALC_A, True), 'tA.AsFloat := 1;'));
  Check('V14 control: the same statement written by hand outside the region is',
    HandlerHoldsCode(VHashed.Replace('  x := 1;', '  tA.AsFloat := 1;'), 'u1.pas', Job(CALC_A, True), 'tA.AsFloat := 1;'));
  VOut := Apply(VWant, Job('', True), VState, VReason);
  Check('V11 nothing left in the repository: the volatile region is reported, not deleted', (VState = fhsRefused) and (VOut = VWant), VReason);
  VOut := Apply(FormUnit(L(['begin', 'end;'])).Replace('TfrmA.tblACalcFields', 'TfrmA.Other'), Job(CALC_A, True), VState, VReason);
  Check('V12 a handler that does not exist is refused, never created', (VState = fhsRefused) and not ContainsStr(VOut, 'REGION'), VReason);
end;

procedure Run(const pTests: array of TProc);
var
  VTest: TProc;
begin
  for VTest in pTests do
    try
      VTest();
    except
      on E: Exception do
        Check('no exception', False, E.ClassName + ': ' + E.Message);
    end;
end;

begin
  Run([TestRegions, TestVolatileJob]);
  Writeln(Format('Summary: pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    Halt(1);
end.
