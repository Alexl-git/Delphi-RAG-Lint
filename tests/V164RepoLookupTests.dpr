program V164RepoLookupTests;
{$APPTYPE CONSOLE}
{ 1.64 lane R2 REPO-LOOKUP: a thin console front for DRagLint.V164.REPO.Lookup, so the test
  DLT.V240ps2405.V164R2Repolookup (twin of the retired run_v164_R2_repolookup.ps1) can run the two rules on an indexed fixture without the full engine
  (INT wires the lane into the dispatcher; the same checker is what lint-all then calls).
    V164RepoLookupTests lint <db> --project <x.dproj> [--rule <id>] [--enable <id>]...   prints one line per finding:
        finding <TAB> rule <TAB> file <TAB> line <TAB> col <TAB> endcol <TAB> message
      (--project must be on the command line: SchemaRepositoryOf reads it only there).
  The lint config is the default one plus every --enable id (both rules are OFF by default, REVFIX-164 SF1).
  Exit 0, 1 on an exception, 2 on a usage error. Build: build\_build_v164_repolookup_tests_local.bat. }
uses
  {$IFDEF EurekaLog}
  EMemLeaks,
  EResLeaks,
  EDebugExports,
  EFixSafeCallException,
  EMapWin32,
  EAppConsole,
  EDialogConsole,
  DRagLint.Core.EurekaLogStart in '..\src\core\DRagLint.Core.EurekaLogStart.pas', { directly before ExceptionLog7: no thread at the start }
  ExceptionLog7,
  DRagLint.Core.EurekaLogStarted in '..\src\core\DRagLint.Core.EurekaLogStarted.pas', { directly behind it }
  {$ENDIF EurekaLog}
  System.SysUtils,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Lint.Config,
  DRagLint.Storage.SQLite,
  DRagLint.V151.Api,
  DRagLint.Sql.WideBind in '..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.V164.RepoFacts in '..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.V164.REPO.Lookup in '..\src\lint\v164\DRagLint.V164.REPO.Lookup.pas',
  DRagLint.Analysis.Purity in '..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Core.ControlChannel in '..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FileTime in '..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.JsonFile in '..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.LintBudget in '..\src\core\DRagLint.Core.LintBudget.pas',
  DRagLint.Core.OutputEncoding in '..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.StudioEnv in '..\src\core\DRagLint.Core.StudioEnv.pas',
  DRagLint.Core.TextBlocks in '..\src\core\DRagLint.Core.TextBlocks.pas',
  DRagLint.Core.Versions in '..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Index.CallResolver in '..\src\index\DRagLint.Index.CallResolver.pas',
  DRagLint.Index.Closure in '..\src\index\DRagLint.Index.Closure.pas',
  DRagLint.Index.DispatchResolver in '..\src\index\DRagLint.Index.DispatchResolver.pas',
  DRagLint.Index.Freshness in '..\src\index\DRagLint.Index.Freshness.pas',
  DRagLint.Index.Glob in '..\src\index\DRagLint.Index.Glob.pas',
  DRagLint.Index.LibraryOracle.Lookup in '..\src\index\DRagLint.Index.LibraryOracle.Lookup.pas',
  DRagLint.Index.LibraryOracle in '..\src\index\DRagLint.Index.LibraryOracle.pas',
  DRagLint.Index.Manifest in '..\src\index\DRagLint.Index.Manifest.pas',
  DRagLint.Lint.Compliance in '..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.MarkerHash in '..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.ProjectChecks.Parse in '..\src\lint\DRagLint.Lint.ProjectChecks.Parse.pas',
  DRagLint.Lint.ReviewMarker in '..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.Analysis.Cfg in '..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Lint.BodyShape in '..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.RuleCatalog in '..\src\lint\DRagLint.Lint.RuleCatalog.pas',
  DRagLint.Lint.SchemaRules in '..\src\lint\DRagLint.Lint.SchemaRules.pas',
  DRagLint.Lint.SharedScope in '..\src\lint\DRagLint.Lint.SharedScope.pas',
  DRagLint.Lint.SharedUnit in '..\src\lint\DRagLint.Lint.SharedUnit.pas',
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
  DRagLint.FieldRepo.Exceptions in '..\src\sql\DRagLint.FieldRepo.Exceptions.pas',
  DRagLint.FieldRepo.Kinds in '..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.Locate in '..\src\sql\DRagLint.FieldRepo.Locate.pas',
  DRagLint.FieldRepo.Schema in '..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.SchemaFacts in '..\src\sql\DRagLint.FieldRepo.SchemaFacts.pas',
  DRagLint.Storage.FastRows in '..\src\storage\DRagLint.Storage.FastRows.pas',
  DRagLint.Storage.FileMembership in '..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\src\storage\DRagLint.Storage.Schema.pas',
  TreeSitter in '..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Core.FormText in '..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Index.AncestorScope in '..\src\index\DRagLint.Index.AncestorScope.pas',
  DRagLint.Lint.TargetCompiler in '..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V280.CompilerNeeds in '..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.Index.AnonScopes in '..\src\index\DRagLint.Index.AnonScopes.pas',
  DRagLint.Core.DelphiName in '..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Index.OverloadChoice in '..\src\index\DRagLint.Index.OverloadChoice.pas',
  DRagLint.Index.NonUnit in '..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  ARG_VERB = 1;
  ARG_DB = 2;
  ARG_FIRST_OPT = 3;
  TAB = #9;
  OPT_RULE = '--rule';
  OPT_PROJECT = '--project';
  OPT_ENABLE = '--enable';

procedure RunLint(const pDb, pProject, pRule: string; const pEnable: TArray<string>);
var
  VStore: TSQLiteSymbolStore;
  VIntf: ISymbolStore;
  VCtx: TV151ProjectCtx;
  VFinding: TLintFinding;
  VCfg: TLintConfig;
begin
  VStore := TSQLiteSymbolStore.Create(pDb, True);
  VIntf := VStore;
  VCfg := Default(TLintConfig);
  VCfg.AddEnabled(pEnable);
  VCtx := TV151ProjectCtx.Make(VIntf, nil, VCfg, pRule, nil, pProject);
  for VFinding in TV164RepoLookupRules.CheckProject(VCtx) do
    Writeln('finding', TAB, VFinding.RuleId, TAB, ExtractFileName(VFinding.FilePath), TAB, VFinding.StartLine, TAB,
      VFinding.StartCol, TAB, VFinding.EndCol, TAB, VFinding.Message);
  Writeln('done');
end;

var
  VIdx: Integer;
  VProject, VRule: string;
  VEnable: TArray<string>;
begin
  try
    if (ParamCount >= ARG_DB) and SameText(ParamStr(ARG_VERB), 'lint') then
    begin
      VIdx := ARG_FIRST_OPT;
      while VIdx < ParamCount do
      begin
        if SameText(ParamStr(VIdx), OPT_PROJECT) then
          VProject := ParamStr(VIdx + 1)
        else if SameText(ParamStr(VIdx), OPT_RULE) then
          VRule := ParamStr(VIdx + 1)
        else if SameText(ParamStr(VIdx), OPT_ENABLE) then
          VEnable := VEnable + [ParamStr(VIdx + 1)];
        Inc(VIdx);
      end;
      RunLint(ParamStr(ARG_DB), VProject, VRule, VEnable);
    end
    else
    begin
      Writeln('usage: V164RepoLookupTests lint <db> --project <x.dproj> [--rule <id>] [--enable <id>]...');
      Halt(2);
    end;
  except
    on E: Exception do
    begin
      Writeln('error', TAB, E.ClassName, TAB, E.Message);
      Halt(1);
    end;
  end;
end.
