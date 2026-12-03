program V165RepoExt2Tests;
{$APPTYPE CONSOLE}
{ 1.65 lane R3b REPO-EXT2: a thin console front for DRagLint.V165.REPO.Ext, so the runner
  tests\autotest\run_v165_R3b_repoext2.ps1 can run the seven rules on an indexed fixture without the full engine
  (INT wires the lane into the dispatcher; the same checker is what lint-all then calls).
    V165RepoExt2Tests lint <db> --project <x.dproj> [--rule <id>]   prints one line per finding:
        finding <TAB> rule <TAB> file <TAB> line <TAB> col <TAB> endcol <TAB> message
      (--project must be on the command line: SchemaRepositoryOf reads it only there).
  Exit 0, 1 on an exception, 2 on a usage error. Build: build\_build_v165_repoext2_tests_local.bat. }
uses
  System.SysUtils,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Lint.Config,
  DRagLint.Storage.SQLite,
  DRagLint.V151.Api,
  DRagLint.V164.RepoFacts in '..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.V165.REPO.Ext2 in '..\src\lint\v165\DRagLint.V165.REPO.Ext2.pas';

const
  ARG_VERB = 1;
  ARG_DB = 2;
  ARG_FIRST_OPT = 3;
  TAB = #9;
  OPT_RULE = '--rule';
  OPT_PROJECT = '--project';

procedure RunLint(const pDb, pProject, pRule: string);
var
  VStore: TSQLiteSymbolStore;
  VIntf: ISymbolStore;
  VCtx: TV151ProjectCtx;
  VFinding: TLintFinding;
begin
  VStore := TSQLiteSymbolStore.Create(pDb, True);
  VIntf := VStore;
  VCtx := TV151ProjectCtx.Make(VIntf, nil, Default(TLintConfig), pRule, nil, pProject);
  for VFinding in TV165RepoExt2Rules.CheckProject(VCtx) do
    Writeln('finding', TAB, VFinding.RuleId, TAB, ExtractFileName(VFinding.FilePath), TAB, VFinding.StartLine, TAB,
      VFinding.StartCol, TAB, VFinding.EndCol, TAB, VFinding.Message);
  Writeln('done');
end;

var
  VIdx: Integer;
  VProject, VRule: string;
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
          VRule := ParamStr(VIdx + 1);
        Inc(VIdx);
      end;
      RunLint(ParamStr(ARG_DB), VProject, VRule);
    end
    else
    begin
      Writeln('usage: V165RepoExt2Tests lint <db> --project <x.dproj> [--rule <id>]');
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
