program V164RepoDfmTests;
{$APPTYPE CONSOLE}
{ 1.64 lane R1 REPO-DFM: a thin console front for DRagLint.V164.REPO.Dfm, so the test
  DLT.V240ps2405.V164R1Repodfm (twin of the retired run_v164_R1_repodfm.ps1) can ask the six repo-dfm rules on a fixture index.
    V164RepoDfmTests lint <db> --project <x.dproj> [--rule <id>]
    V164RepoDfmTests lint <db> --project <x.dproj> --check-project [--rule <id>] [--enable <id>]
      (REVFIX-164 SF1: through TV164REPODfmRules.CheckProject with a default lint config, as lint-all calls it;
      the verb stays lint: SchemaRepositoryOf reads --project only after lint / lint-all)
  Prints one TAB-separated line per finding: finding, rule, dfm file name, line, col, end col, component, message;
  `facts nil` when the project names no repository. Exit 0, 1 on an exception, 2 on a usage error.
  Build: build\_build_v164_repodfm_tests_local.bat. }
uses
  {$IFDEF EurekaLog}
  EMemLeaks,
  EResLeaks,
  EDebugExports,
  EFixSafeCallException,
  EMapWin32,
  EAppConsole,
  EDialogConsole,
  ExceptionLog7,
  {$ENDIF EurekaLog}
  System.SysUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Lint.Config,
  DRagLint.Storage.SQLite,
  DRagLint.V151.Api,
  DRagLint.V164.RepoFacts in '..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.V164.REPO.Dfm in '..\src\lint\v164\DRagLint.V164.REPO.Dfm.pas';

const
  TAB = #9;
  ARG_VERB = 1;
  ARG_DB = 2;
  RULE_FLAG = '--rule';
  ENABLE_FLAG = '--enable';
  CHECK_PROJECT_FLAG = '--check-project';

function OptionValue(const pFlag: string): string;
var
  VAt: Integer;
begin
  Result := '';
  for VAt := 1 to ParamCount - 1 do
    if SameText(ParamStr(VAt), pFlag) then
      Result := ParamStr(VAt + 1);
end;

function HasFlag(const pFlag: string): Boolean;
var
  VAt: Integer;
begin
  Result := False;
  for VAt := 1 to ParamCount do
    if SameText(ParamStr(VAt), pFlag) then
      Exit(True);
end;

function NarrowRule: string;
begin
  Result := OptionValue(RULE_FLAG);
end;

procedure PrintFinding(const pFinding: TLintFinding);
begin
  Writeln('finding', TAB, pFinding.RuleId, TAB, ExtractFileName(pFinding.FilePath), TAB, pFinding.StartLine, TAB,
    pFinding.StartCol, TAB, pFinding.EndCol, TAB, pFinding.SymbolName, TAB, pFinding.Message);
end;

procedure ProjectCheck(const pDb: string);
var
  VStore: TSQLiteSymbolStore;
  VIntf: ISymbolStore;
  VCfg: TLintConfig;
  VFinding: TLintFinding;
begin
  VStore := TSQLiteSymbolStore.Create(pDb, True);
  VIntf := VStore;
  VCfg := Default(TLintConfig);
  if OptionValue(ENABLE_FLAG) <> '' then
    VCfg.AddEnabled([OptionValue(ENABLE_FLAG)]);
  Writeln('facts', TAB, if LintRepoFactsOf(VIntf) = nil then 'nil' else 'ok');
  for VFinding in TV164REPODfmRules.CheckProject(TV151ProjectCtx.Make(VIntf, nil, VCfg, NarrowRule, nil, '')) do
    PrintFinding(VFinding);
  Writeln('done');
end;

procedure Lint(const pDb: string);
var
  VStore: TSQLiteSymbolStore;
  VIntf: ISymbolStore;
  VFacts: ILintRepoFacts;
  VFinding: TLintFinding;
begin
  VStore := TSQLiteSymbolStore.Create(pDb, True);
  VIntf := VStore;
  VFacts := LintRepoFactsOf(VIntf);
  if VFacts = nil then
  begin
    Writeln('facts', TAB, 'nil');
    Exit;
  end;
  Writeln('facts', TAB, 'ok');
  for VFinding in RepoDfmFindings(VIntf, VFacts, NarrowRule) do
    PrintFinding(VFinding);
end;

begin
  try
    if (ParamCount >= ARG_DB) and SameText(ParamStr(ARG_VERB), 'lint') and HasFlag(CHECK_PROJECT_FLAG) then
      ProjectCheck(ParamStr(ARG_DB))
    else if (ParamCount >= ARG_DB) and SameText(ParamStr(ARG_VERB), 'lint') then
      Lint(ParamStr(ARG_DB))
    else
    begin
      Writeln('usage: V164RepoDfmTests lint <db> --project <x.dproj> [--check-project] [--rule <id>] [--enable <id>]');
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
