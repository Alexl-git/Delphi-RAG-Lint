unit DLT.T4as4.V152FrameGuard;

/// <summary>Twin of run_v152_frame_guard.ps1: the rule catalog counts (total / fixable / default-on, no duplicate id), every v152 scaffold unit exists and is in the dpr and dproj, every lane is a BuildLanes row of V151.Dispatch, RegisterProviderRules has one caller, the CLI dispatch lines, the ParseArgs flags and the Lint.Config keys are present.</summary>
/// <remarks>Same 26 checks as the runner (its dynamic check names are fixed here): one spawned `rules --json --rules-dir`, the rest reads of the repo sources. The expected counts live in DLT.RuleCounts (one place for every frame guard; 1.68.1: 607 / 161 / 474); a rule added without bumping them fails here exactly as it fails there. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_frame_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4V152FrameGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4FrameGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.RuleCounts,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

type
  TStrPair = array[0..1] of string;

const
  VERBS: array[0..3] of TStrPair = (
    ('Args.Command = ''check-init''', 'RunCheckInit('),
    ('Args.Command = ''repo''', 'RunRepoVerb('),
    ('Args.Command = ''explain''', 'RunExplain('),
    ('(Args.Command = ''rules'') and MatchText(Args.SubCommand, [''disable'', ''enable''])', 'RunRuleScope('));
  EXPECT_TOTAL = RULES_EXPECT_TOTAL; // one place: common\DLT.RuleCounts.pas
  EXPECT_FIXABLE = RULES_EXPECT_FIXABLE;
  EXPECT_ON = RULES_EXPECT_ON;

function Src(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRel));
end;

function InSet(const pName: string; const pSet: array of string): Boolean;
begin
  Result:= False;
  for var S: string in pSet do
    if SameText(S, pName) then
      Exit(True);
end;

function IsTrue(pV: TJSONValue; const pKey: string): Boolean;
begin
  var K: TJSONValue:= pV.FindValue(pKey);
  Result:= (K <> nil) and (K is TJSONTrue);
end;

procedure TDLT4as4V152FrameGuardTest.SetupFixture;
const
  LANES: array[0..10] of string = ('UNCONN', 'DOCPOL', 'XCONST', 'PTW', 'PROJ2', 'APP2', 'ATLA', 'ATLB', 'RTTI5', 'FPS', 'DEFAULTS');
  HB: array[0..8] of string = ('', '.Types', '.Render', '.Roots', '.Events', '.Intra', '.Fields', '.Receiver', '.Handlers');
  FR: array[0..8] of string = ('Schema', 'FbImport', 'TextBackup', 'SchemaSeed', 'FbTypes', 'CsvMemTable', 'ParamArray', 'OrmGen', 'DataServiceGen');
  CLI_UNITS: array[0..3] of string = ('CheckInit', 'Repo', 'Explain', 'RuleScope');
  FLAGS: array[0..5] of string = ('--at', '--explain', '--max-routines', '--repo', '--replace', '--reason');
  KEYS: array[0..5] of string = ('rule_overrides', 'exclude_units', 'form_object_without_field', 'exempt_classes', 'use_default_list', 'rule_time_budget_ms');
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4frameguard');
  try
    var Raw: string:= TT4.Go(Fx, ['rules', '--json', '--rules-dir', TT43.Rules]).StdOut;
    var Total, Fixable, OnCnt: Integer;
    var Dups: Integer:= 0;
    Total:= 0;
    Fixable:= 0;
    OnCnt:= 0;
    var Jv: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(Raw.IndexOf('{')));
    try
      if Jv <> nil then
      begin
        Total:= StrToIntDef(Jv.FindValue('summary.total').Value, 0);
        var Seen: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
        try
          var Rs: TJSONValue:= Jv.FindValue('rules');
          if Rs is TJSONArray then
            for var Rule: TJSONValue in TJSONArray(Rs) do
            begin
              if IsTrue(Rule, 'fixable') then
                Inc(Fixable);
              if IsTrue(Rule, 'default_enabled') then
                Inc(OnCnt);
              var Id: string:= C4Str(Rule, 'id');
              var Prev: Integer;
              if not Seen.TryGetValue(Id, Prev) then
                Prev:= 0;
              Seen.AddOrSetValue(Id, Prev + 1);
            end;
          for var P: TPair<string, Integer> in Seen do
            if P.Value > 1 then
              Inc(Dups);
        finally
          Seen.Free;
        end;
      end;
    finally
      Jv.Free;
    end;
    FRec.Add('rules total = ExpectTotal', Total = EXPECT_TOTAL, 'got ' + IntToStr(Total) + ', want ' + IntToStr(EXPECT_TOTAL));
    FRec.Add('rules fixable = ExpectFixable', Fixable = EXPECT_FIXABLE, 'got ' + IntToStr(Fixable) + ', want ' + IntToStr(EXPECT_FIXABLE));
    FRec.Add('rules default-on = ExpectOn', OnCnt = EXPECT_ON, 'got ' + IntToStr(OnCnt) + ', want ' + IntToStr(EXPECT_ON));
    FRec.Add('no duplicate rule id in the catalog', Dups = 0, IntToStr(Dups) + ' duplicated ids');
    // scaffold units: file + dpr + dproj
    var Units: TArray<string>:= nil;
    for var L: string in LANES do
    begin
      Units:= Units + ['lint\v152\DRagLint.V152.' + L + '.pas'];
      if not InSet(L, ['DEFAULTS', 'FPS', 'PTW']) then
        Units:= Units + ['lint\v152\DRagLint.V152.' + L + '.Support.pas'];
      if InSet(L, ['XCONST', 'PTW']) then
        Units:= Units + ['lint\fixers\DRagLint.Fix.V152.' + L + '.pas'];
    end;
    for var S: string in HB do
      Units:= Units + ['query\DRagLint.Query.HappensBefore' + S + '.pas'];
    for var S: string in FR do
      Units:= Units + ['sql\DRagLint.FieldRepo.' + S + '.pas'];
    var Dpr: string:= Src('src\cli\drag-lint.dpr');
    var Dproj: string:= Src('src\cli\drag-lint.dproj');
    var Missing: string:= '';
    for var U: string in Units do
    begin
      var Rel: string:= '..\' + U;
      if not TFile.Exists(TDLPaths.Repo('src\' + U)) then
        Missing:= Missing + ' file:' + U;
      if not Dpr.Contains('''' + Rel + '''') then
        Missing:= Missing + ' dpr:' + U;
      if not Dproj.Contains('Include="' + Rel + '"') then
        Missing:= Missing + ' dproj:' + U;
    end;
    for var C: string in CLI_UNITS do
    begin
      var F: string:= 'DRagLint.CLI.' + C + '.pas';
      if not TFile.Exists(TDLPaths.Repo('src\cli\' + F)) then
        Missing:= Missing + ' file:' + F;
      if not Dpr.Contains('''' + F + '''') then
        Missing:= Missing + ' dpr:' + F;
      if not Dproj.Contains('Include="' + F + '"') then
        Missing:= Missing + ' dproj:' + F;
    end;
    FRec.Add('all v152 scaffold units exist and are in dpr + dproj', Missing = '', Missing);
    // dispatch
    var Disp: string:= Src('src\lint\v151\DRagLint.V151.Dispatch.pas');
    var NotWired: string:= '';
    for var L: string in LANES do
    begin
      var C: string:= 'TV152' + L + 'Rules';
      var Hooks: string:= C + '.Catalog, ' + C + '.CheckFile, ' + C + '.CheckDfm, ' + C + '.CheckRawBytes, ' + C + '.CheckProject)';
      if not (Disp.Contains('Lane(''' + L + ''',') and Disp.Contains(Hooks) and TRegEx.IsMatch(Disp, 'DRagLint\.V152\.' + L + '\b', [roIgnoreCase])) then
        NotWired:= NotWired + ' ' + L;
    end;
    FRec.Add('every v152 lane is a BuildLanes row of V151.Dispatch with its five hooks', NotWired = '', NotWired);
    var Callers: TArray<string>:= nil;
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src'), '*.pas', TSearchOption.soAllDirectories) do
      if (ExtractFileName(F) <> 'DRagLint.Lint.RuleCatalog.pas') and TFile.ReadAllText(F).Contains('RegisterProviderRules(') then
        Callers:= Callers + [ExtractFileName(F)];
    FRec.Add('RegisterProviderRules is called from ONE unit, V151.Dispatch', (Length(Callers) = 1) and (Callers[0] = 'DRagLint.V151.Dispatch.pas'), string.Join(', ', Callers));
    // CLI verbs
    var Cli: string:= Src('src\cli\DRagLint.CLI.pas');
    for var VI: Integer:= 0 to High(VERBS) do
    begin
      var V: TStrPair:= VERBS[VI];
      var Hits: Integer:= 0;
      for var L: string in Cli.Split([#10]) do
        if L.Contains(V[0]) and L.Contains(V[1]) then
          Inc(Hits);
      FRec.Add('CLI dispatch: ' + V[0] + ' -> ' + V[1] + ' on exactly one line', Hits = 1, 'got ' + IntToStr(Hits));
    end;
    var ScopeIdx: Integer:= Cli.IndexOf('RunRuleScope(LowerCase(Args.SubCommand)');
    var RulesIdx: Integer:= Cli.IndexOf('Args.Command = ''rules''             then Result:= DoRules');
    FRec.Add('rules disable/enable is dispatched BEFORE the plain rules verb', (ScopeIdx > 0) and (RulesIdx > ScopeIdx), '');
    for var Flag: string in FLAGS do
      FRec.Add('ParseArgs knows ' + Flag, Cli.Contains('A = ''' + Flag + ''''), '');
    FRec.Add('ParseArgs: --scope under `rules` goes to RuleScope', Cli.Contains('(A = ''--scope'') and (Result.Command = ''rules'')'), '');
    var Cfg: string:= Src('src\lint\DRagLint.Lint.Config.pas');
    for var Key: string in KEYS do
      FRec.Add('Lint.Config reads "' + Key + '"', Cfg.Contains('''' + Key + ''''), '');
    FRec.Add('DEFAULT_RULE_TIME_BUDGET_MS = 2000 (PLAN D9)', TRegEx.IsMatch(Cfg, 'DEFAULT_RULE_TIME_BUDGET_MS\s*=\s*2000;', [roIgnoreCase]), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4V152FrameGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4V152FrameGuardTest.T4FrameGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4FrameGuardCheck', ['rules total = ExpectTotal', 'rules fixable = ExpectFixable', 'rules default-on = ExpectOn', 'no duplicate rule id in the catalog',
    'all v152 scaffold units exist and are in dpr + dproj', 'every v152 lane is a BuildLanes row of V151.Dispatch with its five hooks',
    'RegisterProviderRules is called from ONE unit, V151.Dispatch',
    'CLI dispatch: Args.Command = ''check-init'' -> RunCheckInit( on exactly one line', 'CLI dispatch: Args.Command = ''repo'' -> RunRepoVerb( on exactly one line',
    'CLI dispatch: Args.Command = ''explain'' -> RunExplain( on exactly one line',
    'CLI dispatch: (Args.Command = ''rules'') and MatchText(Args.SubCommand, [''disable'', ''enable'']) -> RunRuleScope( on exactly one line',
    'rules disable/enable is dispatched BEFORE the plain rules verb', 'ParseArgs knows --at', 'ParseArgs knows --explain', 'ParseArgs knows --max-routines', 'ParseArgs knows --repo',
    'ParseArgs knows --replace', 'ParseArgs knows --reason', 'ParseArgs: --scope under `rules` goes to RuleScope', 'Lint.Config reads "rule_overrides"', 'Lint.Config reads "exclude_units"',
    'Lint.Config reads "form_object_without_field"', 'Lint.Config reads "exempt_classes"', 'Lint.Config reads "use_default_list"', 'Lint.Config reads "rule_time_budget_ms"',
    'DEFAULT_RULE_TIME_BUDGET_MS = 2000 (PLAN D9)']);
  TDUnitX.RegisterTestFixture(TDLT4as4V152FrameGuardTest);

end.
