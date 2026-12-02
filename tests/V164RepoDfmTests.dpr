program V164RepoDfmTests;
{$APPTYPE CONSOLE}
{ 1.64 lane R1 REPO-DFM: a thin console front for DRagLint.V164.REPO.Dfm, so the runner
  tests\autotest\run_v164_R1_repodfm.ps1 can ask the six repo-dfm rules on a fixture index.
    V164RepoDfmTests lint <db> --project <x.dproj> [--rule <id>]
  Prints one TAB-separated line per finding: finding, rule, dfm file name, line, col, end col, component, message;
  `facts nil` when the project names no repository. Exit 0, 1 on an exception, 2 on a usage error.
  Build: build\_build_v164_repodfm_tests_local.bat. }
uses
  System.SysUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DRagLint.V164.RepoFacts in '..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.V164.REPO.Dfm in '..\src\lint\v164\DRagLint.V164.REPO.Dfm.pas';

const
  TAB = #9;
  ARG_VERB = 1;
  ARG_DB = 2;
  RULE_FLAG = '--rule';

function NarrowRule: string;
var
  VAt: Integer;
begin
  Result := '';
  for VAt := 1 to ParamCount - 1 do
    if SameText(ParamStr(VAt), RULE_FLAG) then
      Result := ParamStr(VAt + 1);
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
    Writeln('finding', TAB, VFinding.RuleId, TAB, ExtractFileName(VFinding.FilePath), TAB, VFinding.StartLine, TAB,
      VFinding.StartCol, TAB, VFinding.EndCol, TAB, VFinding.SymbolName, TAB, VFinding.Message);
end;

begin
  try
    if (ParamCount >= ARG_DB) and SameText(ParamStr(ARG_VERB), 'lint') then
      Lint(ParamStr(ARG_DB))
    else
    begin
      Writeln('usage: V164RepoDfmTests lint <db> --project <x.dproj> [--rule <id>]');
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
