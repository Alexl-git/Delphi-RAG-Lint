unit DLT.T4bs5.V154FrameGuard;

/// <summary>Twin of run_v154_frame_guard.ps1 (1.54.0-alpha FRAME scaffold guard): every v154 scaffold unit exists and is listed in drag-lint.dpr and .dproj (the dialog unit in the plugin's .dpk and .dproj); the v154 lanes are BuildLanes rows of V151.Dispatch with all five hooks; CLI.Repo dispatches the Table Tools lane units on exactly one line each and names their sub-verbs in the unknown-sub-verb message; the lint config key schema_rules.local_naming_match loads when valid and a malformed value is refused by name; DRAGLINT_VERSION is at least 1.54.</summary>
/// <remarks>Same 10 checks as the runner (repo-file reads plus three spawned lint runs with a config file; the engine is SPAWNED, DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v154_frame_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5V154FrameGuardTest = class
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
    procedure T1V154FrameGuardCheck(const pId: string);
  end;

/// <summary>True when the DRAGLINT_VERSION constant in the text of DRagLint.Core.Model.pas is 1.54 or later.</summary>
/// <param name="pModelText">The unit's text.</param>
/// <param name="pGot">The version found; '' when the constant is missing.</param>
/// <returns>False when the constant is missing or older.</returns>
function HasFrameVersion(const pModelText: string; out pGot: string): Boolean;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.Versions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common,
  DLT.T4bs5.Common;

const
  Lanes: array[0..4] of string = ('DFM', 'EXPR', 'FLOW', 'SCHEMA', 'SQL');
  MinVersion = '1.54.0';

function HasFrameVersion(const pModelText: string; out pGot: string): Boolean;
begin
  pGot:= '';
  var M: TMatch:= TRegEx.Match(pModelText, 'DRAGLINT_VERSION = ''([^'']+)''');
  if M.Success then pGot:= M.Groups[1].Value;
  Result:= M.Success and (CompareDottedVersions(pGot, MinVersion) >= 0);
end;

procedure TDLT4bs5V154FrameGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5frame');
  try
    var Units: TArray<string>:= ['lint\v154\DRagLint.V154.ParamModes.pas', 'lint\v154\DRagLint.V154.SqlText.pas'];
    for var L: string in Lanes do
      Units:= Units + ['lint\v154\DRagLint.V154.' + L + '.pas', 'lint\v154\DRagLint.V154.' + L + '.Support.pas'];
    for var S: string in ['SchemaFactsEx', 'DfmWrite', 'DfmWritePlan', 'Handlers', 'HandlersRegions'] do
      Units:= Units + ['sql\DRagLint.FieldRepo.' + S + '.pas'];
    var CliUnits: TArray<string>:= ['RepoDfmWrite', 'RepoHandlers', 'RepoFib'];
    var Dpr: string:= TT5.Text('src\cli\drag-lint.dpr');
    var Dproj: string:= TT5.Text('src\cli\drag-lint.dproj');
    var Missing: string:= '';
    for var U: string in Units do
    begin
      if not TFile.Exists(TT4s.Repo('src\' + U)) then
        Missing:= Missing + ', file:' + U;
      if not Dpr.Contains('''..\' + U + '''') then
        Missing:= Missing + ', dpr:' + U;
      if not Dproj.Contains('Include="..\' + U + '"') then
        Missing:= Missing + ', dproj:' + U;
    end;
    for var C: string in CliUnits do
    begin
      var F: string:= 'DRagLint.CLI.' + C + '.pas';
      if not TFile.Exists(TT4s.Repo('src\cli\' + F)) then
        Missing:= Missing + ', file:' + F;
      if not Dpr.Contains('''' + F + '''') then
        Missing:= Missing + ', dpr:' + F;
      if not Dproj.Contains('Include="' + F + '"') then
        Missing:= Missing + ', dproj:' + F;
    end;
    var Dlg: string:= 'DragLint.Plugin.FieldSelectDialog.pas';
    if not TFile.Exists(TT4s.Repo('src\delphi-plugin\' + Dlg)) then
      Missing:= Missing + ', file:' + Dlg;
    if not TT5.Text('src\delphi-plugin\dclDragLintWizard.dpk').Contains('''' + Dlg + '''') then
      Missing:= Missing + ', dpk:' + Dlg;
    if not TT5.Text('src\delphi-plugin\dclDragLintWizard.dproj').Contains('Include="' + Dlg + '"') then
      Missing:= Missing + ', plugin dproj:' + Dlg;
    FRec.Add('all v154 scaffold units exist and are in their project files', Missing = '', Missing);
    var Disp: string:= TT5.Text('src\lint\v151\DRagLint.V151.Dispatch.pas');
    var NotWired: string:= '';
    for var L: string in Lanes do
    begin
      var C: string:= 'TV154' + L + 'Rules';
      var Hooks: string:= C + '.Catalog, ' + C + '.CheckFile, ' + C + '.CheckDfm, ' + C + '.CheckRawBytes, ' + C + '.CheckProject)';
      if not (Disp.Contains('Lane(''' + L + ''',') and Disp.Contains(Hooks) and TRegEx.IsMatch(Disp, 'DRagLint\.V154\.' + L + '\b', [roIgnoreCase])) then
        NotWired:= NotWired + ', ' + L;
    end;
    FRec.Add('every v154 lane is a BuildLanes row of V151.Dispatch with its five hooks', NotWired = '', NotWired);
    var CliRepo: string:= TT5.Text('src\cli\DRagLint.CLI.Repo.pas');
    var Pairs: TArray<TArray<string>>:= [['IsRepoDfmWriteSub(pSub)', 'RunRepoDfmWriteVerb('], ['IsRepoHandlersSub(pSub)', 'RunRepoHandlersVerb('], ['IsRepoFibSub(pSub)', 'RunRepoFibVerb(']];
    for var P: TArray<string> in Pairs do
    begin
      var Hits: Integer:= 0;
      for var Ln: string in CliRepo.Split([#10]) do
        if Ln.Contains(P[0]) and Ln.Contains(P[1]) then
          Inc(Hits);
      FRec.Add('CLI.Repo: ' + P[0] + ' -> ' + P[1] + ' on exactly one line', Hits = 1, 'got ' + IntToStr(Hits));
    end;
    FRec.Add('CLI.Repo: the unknown-sub-verb message takes the lanes'' names', CliRepo.Contains('+ REPO_DFMWRITE_SUBS + REPO_HANDLERS_SUBS + REPO_FIB_SUBS'));
    var Pas: string:= Fx.P('uA.pas');
    TFile.WriteAllText(Pas, 'unit uA;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
    var LintWith: TFunc<string, Boolean, string>:= { True = the config is wrong on purpose: its FATAL is the answer, not a crash }
      function(pJson: string; pRefused: Boolean): string
      begin
        TFile.WriteAllText(Fx.P('cfg.json'), pJson, TEncoding.ASCII);
        Result:= TDLProcess.Run(TDLPaths.EngineExe, ['lint', Pas, '--config', Fx.P('cfg.json')], Fx.Work, DLT_DEFAULT_TIMEOUT_MS, pRefused).Both;
      end;
    FRec.Add('config: schema_rules.local_naming_match = true loads', not TT4s.Rx(LintWith('{"schema_rules":{"local_naming_match":true}}', False), 'schema_rules'));
    FRec.Add('config: schema_rules.local_naming_match = 1 is refused by name', TT4s.Rx(LintWith('{"schema_rules":{"local_naming_match":1}}', True), 'schema_rules\.local_naming_match'));
    FRec.Add('config: schema_rules = [] is refused by name', TT4s.Rx(LintWith('{"schema_rules":[]}', True), '"schema_rules" must be an object'));
    var Got: string;
    var VersionOk: Boolean:= HasFrameVersion(TT5.Text('src\core\DRagLint.Core.Model.pas'), Got);
    FRec.Add('DRAGLINT_VERSION is 1.54 or later', VersionOk, 'got ' + Got);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5V154FrameGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5V154FrameGuardTest.T1V154FrameGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V154FrameGuardCheck', ['all v154 scaffold units exist and are in their project files',
    'every v154 lane is a BuildLanes row of V151.Dispatch with its five hooks',
    'CLI.Repo: IsRepoDfmWriteSub(pSub) -> RunRepoDfmWriteVerb( on exactly one line', 'CLI.Repo: IsRepoHandlersSub(pSub) -> RunRepoHandlersVerb( on exactly one line',
    'CLI.Repo: IsRepoFibSub(pSub) -> RunRepoFibVerb( on exactly one line', 'CLI.Repo: the unknown-sub-verb message takes the lanes'' names',
    'config: schema_rules.local_naming_match = true loads', 'config: schema_rules.local_naming_match = 1 is refused by name',
    'config: schema_rules = [] is refused by name', 'DRAGLINT_VERSION is 1.54 or later']);
  TDUnitX.RegisterTestFixture(TDLT4bs5V154FrameGuardTest);

end.
