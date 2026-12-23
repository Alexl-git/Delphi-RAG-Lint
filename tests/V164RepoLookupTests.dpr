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
  ExceptionLog7,
  {$ENDIF EurekaLog}
  System.SysUtils,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Lint.Config,
  DRagLint.Storage.SQLite,
  DRagLint.V151.Api,
  DRagLint.V164.RepoFacts in '..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.V164.REPO.Lookup in '..\src\lint\v164\DRagLint.V164.REPO.Lookup.pas';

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
