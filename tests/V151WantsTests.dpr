program V151WantsTests;
{$APPTYPE CONSOLE}
{ FIX165 item 4: TV151ProjectCtx.Wants honours the config (--disable / --enable) and the run's rule filter (RuleKept, the
  CLI's RuleKeptByRun), not only --rule. Project rules that gate only on Wants used to compute OFF rules.
  Output: PASS/FAIL lines and one SUMMARY line; exit 1 on any FAIL. Build: build\_build_v151_wants_tests_local.bat.
  Define BASE_API to build against an Api without RuleKept (the RED run on the base). }
uses
  System.SysUtils,
  DRagLint.Lint.Config,
  DRagLint.V151.Api,
  DRagLint.Core.DirWalk in '..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FileTime in '..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.Interfaces in '..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.JsonFile in '..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.LintBudget in '..\src\core\DRagLint.Core.LintBudget.pas',
  DRagLint.Core.Model in '..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.StudioEnv in '..\src\core\DRagLint.Core.StudioEnv.pas',
  DRagLint.Core.TextBlocks in '..\src\core\DRagLint.Core.TextBlocks.pas',
  DRagLint.Index.Closure in '..\src\index\DRagLint.Index.Closure.pas',
  DRagLint.Index.Freshness in '..\src\index\DRagLint.Index.Freshness.pas',
  DRagLint.Index.Glob in '..\src\index\DRagLint.Index.Glob.pas',
  DRagLint.Lint.Compliance in '..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.MarkerHash in '..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.ProjectChecks.Parse in '..\src\lint\DRagLint.Lint.ProjectChecks.Parse.pas',
  DRagLint.Lint.ReviewMarker in '..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.Analysis.Cfg in '..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Lint.BodyShape in '..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.RuleCatalog in '..\src\lint\DRagLint.Lint.RuleCatalog.pas',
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
  DRagLint.Core.FormText in '..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Lint.TargetCompiler in '..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V280.CompilerNeeds in '..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.Core.DelphiName in '..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Index.NonUnit in '..\src\index\DRagLint.Index.NonUnit.pas',
  TreeSitter in '..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\third_party\delphi-tree-sitter\TreeSitterLib.pas';

var
  GPass, GFail: Integer;

procedure Check(const pName: string; pOk: Boolean);
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName);
  end;
end;

function CtxOf(const pCfg: TLintConfig; const pNarrow: string): TV151ProjectCtx;
begin
  Result := TV151ProjectCtx.Make(nil, nil, pCfg, pNarrow, nil, '');
end;

var
  VCfg: TLintConfig;
  VCtx: TV151ProjectCtx;
begin
  VCfg := Default(TLintConfig);
  Check('W1 default config, no --rule: every rule wanted', CtxOf(VCfg, '').Wants('some-rule'));
  Check('W2 --rule narrows: the named rule wanted', CtxOf(VCfg, 'some-rule').Wants('some-rule'));
  Check('W3 --rule narrows: another rule not wanted', not CtxOf(VCfg, 'some-rule').Wants('other-rule'));
  VCfg := Default(TLintConfig);
  VCfg.AddDisabled(['off-rule']);
  VCtx := CtxOf(VCfg, '');
  Check('W4 --disable: the disabled rule is not wanted', not VCtx.Wants('off-rule'));
  Check('W5 positive control: another rule is still wanted', VCtx.Wants('on-rule'));
  VCtx := CtxOf(VCfg, 'off-rule');
  Check('W6 --disable beats --rule narrowing on the same id (the run drops it)', not VCtx.Wants('off-rule'));
{$IFNDEF BASE_API}
  VCfg := Default(TLintConfig);
  VCtx := CtxOf(VCfg, '');
  VCtx.RuleKept := function(const pId: string): Boolean begin Result := pId <> 'default-off-rule'; end;
  Check('W7 probe: a rule OFF by default and not enabled is not wanted', not VCtx.Wants('default-off-rule'));
  Check('W8 positive control: probe keeps the others', VCtx.Wants('on-rule'));
  VCtx.NarrowRule := 'on-rule';
  Check('W9 probe plus --rule: only the named rule', VCtx.Wants('on-rule') and not VCtx.Wants('x-rule'));
{$ENDIF}
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    Halt(1);
end.