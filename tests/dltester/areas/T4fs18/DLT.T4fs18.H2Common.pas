unit DLT.T4fs18.H2Common;

/// <summary>Shared helpers of the h2 twins of DTEST4F slice 18 (run_v1511_NAMING_accessors, run_v1511_TLSPERF, run_v156_CHA1, run_v152_EXTR_resolve, run_v152_BK-COLS2, run_marker_unused_unjudgeable_rules, run_mcp_config_verb): the tests\lint fixture harness as a function, PowerShell Compare-Object as a count, and a sorted text list join.</summary>
/// <remarks>The fixture harness spawns the private engine once per fixture with a PRIVATE staged copy of repo rules\ (--rules-dir), exactly as tests\lint\run_lint_tests.ps1 does; no shared engine folder is written. Not thread-safe. Category T4fs18.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Helpers shared by the h2 twins.</summary>
  TH2s18 = class
  public
    /// <summary>run_lint_tests.ps1 over the fixtures of tests\lint whose base name matches a wildcard: one spawned `lint` per fixture, the .expected directives compared as the runner does.</summary>
    /// <param name="pFilter">The runner's -Filter (PowerShell -like on the base name).</param>
    /// <param name="pOut">Out: the runner's stdout lines (PASS / FAIL per fixture, the problems, the totals).</param>
    /// <returns>The runner's exit code: 0 when no matched fixture failed, else 1.</returns>
    class function LintFixtures(const pFilter: string; out pOut: string): Integer;
    /// <summary>PowerShell @(Compare-Object a b).Count: the size of the multiset symmetric difference of two lists (case-insensitive).</summary>
    /// <param name="pA">First list.</param>
    /// <param name="pB">Second list.</param>
    /// <returns>The number of differing entries.</returns>
    class function DiffCount(const pA, pB: TArray<string>): Integer;
    /// <summary>The list sorted by ordinal-ignore-case (PowerShell Sort-Object) as a new array.</summary>
    /// <param name="pA">The list.</param>
    /// <returns>The sorted copy.</returns>
    class function Sorted(const pA: TArray<string>): TArray<string>;
    /// <summary>The entries joined by pSep.</summary>
    /// <param name="pA">The list.</param>
    /// <param name="pSep">The separator.</param>
    /// <returns>The joined text.</returns>
    class function Join(const pA: TArray<string>; const pSep: string): string;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Masks,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

class function TH2s18.Sorted(const pA: TArray<string>): TArray<string>;
begin
  Result:= Copy(pA);
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const pL, pR: string): Integer
    begin
      Result:= CompareText(pL, pR);
    end));
end;

class function TH2s18.Join(const pA: TArray<string>; const pSep: string): string;
begin
  Result:= '';
  for var S: string in pA do
    Result:= Result + (if Result = '' then '' else pSep) + S;
end;

class function TH2s18.DiffCount(const pA, pB: TArray<string>): Integer;  // dl:ok method-order@0b65 -- REVIEWED 2026-12-09 DTEST4F: helper kept beside its sole callers, order has no meaning in a static test helper
begin
  var Cnt: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  try
    var N0: Integer;
    for var S: string in pA do
    begin
      Cnt.TryGetValue(S, N0);  // dl:ok ignored-must-use-result@749e -- REVIEWED 2026-12-09 DTEST4F: TryGetValue only seeds the zero default of the counter; the out value stays 0 when the key is absent
      Cnt.AddOrSetValue(S, N0 + 1);
    end;
    for var S: string in pB do
    begin
      Cnt.TryGetValue(S, N0);  // dl:ok ignored-must-use-result@749e -- REVIEWED 2026-12-09 DTEST4F: TryGetValue only seeds the zero default of the counter; the out value stays 0 when the key is absent
      Cnt.AddOrSetValue(S, N0 - 1);
    end;
    Result:= 0;
    for var N: Integer in Cnt.Values do
      Inc(Result, Abs(N));
  finally
    Cnt.Free;
  end;
end;

/// <summary>The problems one fixture's .expected directives find in its findings (the runner's directive loop).</summary>
function FixtureProblems(const pExpFile: string; const pFound: TDLFindings): TArray<string>;
begin
  Result:= nil;
  for var Raw: string in TFile.ReadAllLines(pExpFile) do
  begin
    var T: string:= Raw.Trim;
    if (T = '') or T.StartsWith('#') then Continue;
    if T = 'none' then
    begin
      if Length(pFound.Items) > 0 then
        Result:= Result + [Format('expected NO findings, got %d: %s', [Length(pFound.Items), pFound.Summary])];
    end
    else if T.StartsWith('!') then
    begin
      var Body: string:= T.Substring(1).Trim;
      var Parts: TArray<string>:= Body.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
      if Length(Parts) >= 2 then
      begin
        if pFound.Has(Parts[0], StrToIntDef(Parts[1], -1)) then
          Result:= Result + [Format('rule ''%s'' should NOT fire at line %s but did', [Parts[0], Parts[1]])];
      end
      else if pFound.CountOf(Body) > 0 then
        Result:= Result + [Format('rule ''%s'' should NOT fire but did', [Body])];
    end
    else
    begin
      var Parts: TArray<string>:= T.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
      if (Length(Parts) < 2) or not pFound.Has(Parts[0], StrToIntDef(Parts[1], -1)) then
        Result:= Result + [Format('missing expected ''%s'' at line %s', [Parts[0], (if Length(Parts) > 1 then Parts[1] else '')])];
    end;
  end;
end;

class function TH2s18.LintFixtures(const pFilter: string; out pOut: string): Integer;
begin
  var Stage: string:= TDLWorkDir.New('t4fs18-lintrules');
  var StageRules: string:= TPath.Combine(Stage, 'rules');
  TDirectory.CreateDirectory(StageRules);
  for var Pat: string in ['*.scm', '*.json'] do
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('rules'), Pat) do
      TFile.Copy(F, TPath.Combine(StageRules, TPath.GetFileName(F)), True);
  var Dir: string:= TDLPaths.Repo('tests\lint');
  var Lines: TStringList:= TStringList.Create;
  try
    var Pass: Integer:= 0;
    var Fail: Integer:= 0;
    var Files: TArray<string>:= nil;
    for var Ext: string in ['*.pas', '*.dfm'] do
    begin
      var L: TArray<string>:= TDirectory.GetFiles(Dir, Ext);
      TArray.Sort<string>(L, TComparer<string>.Construct(
        function(const pL, pR: string): Integer
        begin
          Result:= CompareText(pL, pR);
        end));
      Files:= Files + L;
    end;
    for var F: string in Files do
    begin
      if not MatchesMask(TPath.GetFileNameWithoutExtension(F), pFilter) then Continue;
      var Exp: string:= F + '.expected';
      if not TFile.Exists(Exp) then
        Exp:= TPath.ChangeExtension(F, '.expected');
      if not TFile.Exists(Exp) then Continue;
      var Cfg: string:= TPath.ChangeExtension(F, '.config.json');
      var Res: TDLProcResult:= if TFile.Exists(Cfg)
        then TDLProcess.Run(TDLPaths.EngineExe, ['lint', F, '--config', Cfg, '--rules-dir', StageRules, '--json'], TDLPaths.RepoRoot)
        else TDLProcess.Run(TDLPaths.EngineExe, ['lint', F, '--rules-dir', StageRules, '--json'], TDLPaths.RepoRoot);
      var Found: TDLFindings:= TDLJson.Findings(Res.StdOut);
      var Problems: TArray<string>:= FixtureProblems(Exp, Found);
      if Length(Problems) = 0 then
      begin
        Inc(Pass);
        Lines.Add('PASS  ' + TPath.GetFileName(F));
      end
      else
      begin
        Inc(Fail);
        Lines.Add('FAIL  ' + TPath.GetFileName(F));
        for var P: string in Problems do
          Lines.Add('        ' + P);
        Lines.Add('        actual: ' + (if Length(Found.Items) > 0 then Found.Summary else '(none)'));
      end;
    end;
    Lines.Add('lint-tests: ' + IntToStr(Pass) + ' pass / ' + IntToStr(Fail) + ' fail / ' + IntToStr(Pass + Fail) + ' total');
    pOut:= Lines.Text;
    Result:= (if Fail > 0 then 1 else 0);
  finally
    Lines.Free;
  end;
end;

end.
