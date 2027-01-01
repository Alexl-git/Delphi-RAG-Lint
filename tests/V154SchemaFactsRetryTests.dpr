program V154SchemaFactsRetryTests;
{$APPTYPE CONSOLE}
{ Pins DRagLint.V154.SCHEMA.Support.FactsOf (1.54): a field repository that could not be read once is read again although
  the file did not change. Run as `V154SchemaFactsRetryTests lint --project <X.dproj> --repo <file>`: the project names the
  repository as in a lint run. Run by DLT.T2i1.Schema (tests\dltester\areas\t2i1). }
uses
  System.SysUtils,
  System.Classes,
  DRagLint.V151.Api,
  DRagLint.FieldRepo.SchemaFactsEx,
  DRagLint.V154.SCHEMA.Support,
  DRagLint.Analysis.Cfg in '..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Analysis.DataFlow in '..\src\analysis\DRagLint.Analysis.DataFlow.pas',
  DRagLint.Analysis.Flow.Lattices in '..\src\analysis\DRagLint.Analysis.Flow.Lattices.pas',
  DRagLint.Analysis.Purity in '..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Analysis.StructWalk in '..\src\analysis\DRagLint.Analysis.StructWalk.pas',
  DRagLint.Analysis.UnitNames in '..\src\analysis\DRagLint.Analysis.UnitNames.pas',
  DRagLint.Hover.Renderer in '..\src\cli\DRagLint.Hover.Renderer.pas',
  DRagLint.Hover.Returns in '..\src\cli\DRagLint.Hover.Returns.pas',
  DRagLint.Core.ControlChannel in '..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FileTime in '..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.Interfaces in '..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.JobObject in '..\src\core\DRagLint.Core.JobObject.pas',
  DRagLint.Core.JsonFile in '..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.LintBudget in '..\src\core\DRagLint.Core.LintBudget.pas',
  DRagLint.Core.Model in '..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.OutputEncoding in '..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.StudioEnv in '..\src\core\DRagLint.Core.StudioEnv.pas',
  DRagLint.Core.TextBlocks in '..\src\core\DRagLint.Core.TextBlocks.pas',
  DRagLint.Core.CodeTokens in '..\src\core\DRagLint.Core.CodeTokens.pas',
  DRagLint.Core.Versions in '..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Diagnostics.AstChecks in '..\src\diagnostics\DRagLint.Diagnostics.AstChecks.pas',
  DRagLint.Diagnostics.FlowChecks in '..\src\diagnostics\DRagLint.Diagnostics.FlowChecks.pas',
  DRagLint.Diagnostics.FreedUse in '..\src\diagnostics\DRagLint.Diagnostics.FreedUse.pas',
  DRagLint.Diagnostics.ParseCache in '..\src\diagnostics\DRagLint.Diagnostics.ParseCache.pas',
  DRagLint.Diagnostics.TestUnits in '..\src\diagnostics\DRagLint.Diagnostics.TestUnits.pas',
  DRagLint.Diagnostics.TextOrigin in '..\src\diagnostics\DRagLint.Diagnostics.TextOrigin.pas',
  DRagLint.Doc.CoveredBy in '..\src\doc\DRagLint.Doc.CoveredBy.pas',
  DRagLint.Query.CallerWalk in '..\src\query\DRagLint.Query.CallerWalk.pas',
  DRagLint.Doc.Facts in '..\src\doc\DRagLint.Doc.Facts.pas',
  DRagLint.Doc.GitSince in '..\src\doc\DRagLint.Doc.GitSince.pas',
  DRagLint.Doc.Harvest in '..\src\doc\DRagLint.Doc.Harvest.pas',
  DRagLint.Doc.ProjectTags in '..\src\doc\DRagLint.Doc.ProjectTags.pas',
  DRagLint.Doc.Regions in '..\src\doc\DRagLint.Doc.Regions.pas',
  DRagLint.Doc.SharedFacts in '..\src\doc\DRagLint.Doc.SharedFacts.pas',
  DRagLint.Doc.SymbolFacts in '..\src\doc\DRagLint.Doc.SymbolFacts.pas',
  DRagLint.Doc.Wiki in '..\src\doc\DRagLint.Doc.Wiki.pas',
  DRagLint.Index.CallResolver in '..\src\index\DRagLint.Index.CallResolver.pas',
  DRagLint.Index.Closure in '..\src\index\DRagLint.Index.Closure.pas',
  DRagLint.Index.DispatchResolver in '..\src\index\DRagLint.Index.DispatchResolver.pas',
  DRagLint.Index.Freshness in '..\src\index\DRagLint.Index.Freshness.pas',
  DRagLint.Index.Glob in '..\src\index\DRagLint.Index.Glob.pas',
  DRagLint.Index.IncludeUses in '..\src\index\DRagLint.Index.IncludeUses.pas',
  DRagLint.Index.LibraryOracle.Lookup in '..\src\index\DRagLint.Index.LibraryOracle.Lookup.pas',
  DRagLint.Index.LibraryOracle in '..\src\index\DRagLint.Index.LibraryOracle.pas',
  DRagLint.Index.Manifest in '..\src\index\DRagLint.Index.Manifest.pas',
  DRagLint.Lint.Compliance in '..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.Config in '..\src\lint\DRagLint.Lint.Config.pas',
  DRagLint.Lint.MarkerHash in '..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.ProjectChecks.Parse in '..\src\lint\DRagLint.Lint.ProjectChecks.Parse.pas',
  DRagLint.Sql.WideBind in '..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.Lint.RefTypeRules in '..\src\lint\DRagLint.Lint.RefTypeRules.pas',
  DRagLint.Lint.ReviewMarker in '..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.Lint.BodyShape in '..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.RuleCatalog in '..\src\lint\DRagLint.Lint.RuleCatalog.pas',
  DRagLint.Lint.SchemaRules in '..\src\lint\DRagLint.Lint.SchemaRules.pas',
  DRagLint.Lint.SharedScope in '..\src\lint\DRagLint.Lint.SharedScope.pas',
  DRagLint.Lint.SharedUnit in '..\src\lint\DRagLint.Lint.SharedUnit.pas',
  DRagLint.V154.SqlText in '..\src\lint\v154\DRagLint.V154.SqlText.pas',
  DRagLint.V156.FACTA.Support in '..\src\lint\v156\DRagLint.V156.FACTA.Support.pas',
  DRagLint.V164.RepoFacts in '..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.V220.TypedFacts in '..\src\lint\v220\DRagLint.V220.TypedFacts.pas',
  DRagLint.V220.TypedRules2 in '..\src\lint\v220\DRagLint.V220.TypedRules2.pas',
  DRagLint.V220.TypeOnlyFacts in '..\src\lint\v220\DRagLint.V220.TypeOnlyFacts.pas',
  DRagLint.LSP.TypeFacts in '..\src\lsp\DRagLint.LSP.TypeFacts.pas',
  DRagLint.LSP.TypeFactsStore in '..\src\lsp\DRagLint.LSP.TypeFactsStore.pas',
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
  DRagLint.Project.OwnRoots in '..\src\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Project.Resolver in '..\src\project\DRagLint.Project.Resolver.pas',
  DRagLint.Project.Settings in '..\src\project\DRagLint.Project.Settings.pas',
  DRagLint.Query.Callers in '..\src\query\DRagLint.Query.Callers.pas',
  DRagLint.Query.IdentWords in '..\src\query\DRagLint.Query.IdentWords.pas',
  DRagLint.Refactor.DocStub in '..\src\refactor\DRagLint.Refactor.DocStub.pas',
  DRagLint.Core.BackupFile in '..\src\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Refactor.TextEdit in '..\src\refactor\DRagLint.Refactor.TextEdit.pas',
  DRagLint.FieldRepo.CacheOrigin in '..\src\sql\DRagLint.FieldRepo.CacheOrigin.pas',
  DRagLint.FieldRepo.DfmReadSql in '..\src\sql\DRagLint.FieldRepo.DfmReadSql.pas',
  DRagLint.FieldRepo.Exceptions in '..\src\sql\DRagLint.FieldRepo.Exceptions.pas',
  DRagLint.FieldRepo.Kinds in '..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.Locate in '..\src\sql\DRagLint.FieldRepo.Locate.pas',
  DRagLint.FieldRepo.Schema in '..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.SchemaFacts in '..\src\sql\DRagLint.FieldRepo.SchemaFacts.pas',
  DRagLint.Storage.FastRows in '..\src\storage\DRagLint.Storage.FastRows.pas',
  DRagLint.Storage.FileMembership in '..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\src\storage\DRagLint.Storage.Schema.pas',
  DRagLint.Storage.SQLite in '..\src\storage\DRagLint.Storage.SQLite.pas',
  TreeSitter in '..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Core.FormText in '..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.Notices in '..\src\core\DRagLint.Core.Notices.pas',
  DRagLint.Core.PascalText in '..\src\core\DRagLint.Core.PascalText.pas',
  DRagLint.Index.AncestorScope in '..\src\index\DRagLint.Index.AncestorScope.pas',
  DRagLint.Index.CallSites in '..\src\index\DRagLint.Index.CallSites.pas',
  DRagLint.Lint.QueryRules in '..\src\lint\DRagLint.Lint.QueryRules.pas',
  DRagLint.Lint.QueryShapes in '..\src\lint\DRagLint.Lint.QueryShapes.pas',
  DRagLint.Lint.RetiredRules in '..\src\lint\DRagLint.Lint.RetiredRules.pas',
  DRagLint.Lint.RuleGuard in '..\src\lint\DRagLint.Lint.RuleGuard.pas',
  DRagLint.Lint.TargetCompiler in '..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V280.CompilerNeeds in '..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.Parser.ValueUses in '..\src\parser\DRagLint.Parser.ValueUses.pas',
  TreeSitter.Query in '..\third_party\delphi-tree-sitter\TreeSitter.Query.pas',
  DRagLint.Lint.InReach in '..\src\lint\DRagLint.Lint.InReach.pas',
  DRagLint.Diagnostics.LeakProof in '..\src\diagnostics\DRagLint.Diagnostics.LeakProof.pas',
  DRagLint.Diagnostics.UnassignedProof in '..\src\diagnostics\DRagLint.Diagnostics.UnassignedProof.pas',
  DRagLint.Diagnostics.ClassTests in '..\src\diagnostics\DRagLint.Diagnostics.ClassTests.pas',
  DRagLint.Index.AnonScopes in '..\src\index\DRagLint.Index.AnonScopes.pas',
  DRagLint.Index.IndexFacts in '..\src\index\DRagLint.Index.IndexFacts.pas',
  DRagLint.Lint.OutArgument in '..\src\lint\DRagLint.Lint.OutArgument.pas',
  DRagLint.Query.Vcs in '..\src\query\DRagLint.Query.Vcs.pas',
  DRagLint.Core.NameRegEx in '..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Core.DelphiName in '..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Diagnostics.OncePerCause in '..\src\diagnostics\DRagLint.Diagnostics.OncePerCause.pas',
  DRagLint.Lint.DeclBody in '..\src\lint\DRagLint.Lint.DeclBody.pas',
  DRagLint.Lint.DirectiveNames in '..\src\lint\DRagLint.Lint.DirectiveNames.pas',
  DRagLint.Index.OverloadChoice in '..\src\index\DRagLint.Index.OverloadChoice.pas',
  DRagLint.V312.HeldInterfaces in '..\src\lint\v312\DRagLint.V312.HeldInterfaces.pas',
  DRagLint.FieldRepo.SchemaKeys in '..\src\sql\DRagLint.FieldRepo.SchemaKeys.pas',
  DRagLint.Index.NonUnit in '..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  ARG_REPO = 5;
  AFTER_TTL_MS = 2200;   // the located path is trusted for LOCATE_TTL_MS

var
  GFailed: Integer;

procedure Check(const AName: string; AOk: Boolean);
begin
  Writeln(if AOk then '[PASS] ' else '[FAIL] ', AName);
  if not AOk then Inc(GFailed);
end;

procedure Run;
var
  Ctx : TV151FileCtx;
  Lock: TFileStream;
begin
  Ctx := Default(TV151FileCtx);
  Lock:= TFileStream.Create(ParamStr(ARG_REPO), fmOpenRead or fmShareExclusive);
  try
    Check('a locked repository gives no facts', FactsOf(Ctx) = nil);
  finally
    Lock.Free;
  end;
  Sleep(AFTER_TTL_MS);
  Check('the same file is read once the lock is gone', FactsOf(Ctx) <> nil);
  Sleep(AFTER_TTL_MS);
  Check('and stays read', FactsOf(Ctx) <> nil);
end;

begin
  try
    Run;
  except
    on E: Exception do
      Check(E.ClassName + ': ' + E.Message, False);
  end;
  Writeln('failed=', GFailed);
  if GFailed > 0 then Halt(1);
end.