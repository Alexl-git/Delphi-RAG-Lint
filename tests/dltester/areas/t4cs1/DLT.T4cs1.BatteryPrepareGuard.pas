unit DLT.T4cs1.BatteryPrepareGuard;

/// <summary>Twin of run_battery_prepare_guard.ps1 (1.20.5 #3): the battery driver tests\run_battery.ps1 must call autotest\prepare_battery.ps1 by default (skipped only by -SkipPrepare / a nested run), and every gitignored prerequisite (tests\calls.sqlite for run_mcp_protocol_guard, LspStubServer.exe for run_lsp_proxy_lifecycle_guard, now named by its twin DLT.T4fs4.LspProxyLifecycleGuard) must have a prepare_battery row whose guard still names the artifact. Positive control: a prepare_battery text without the calls.sqlite row is reported.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner's Check names). Pure static text checks over the tree's scripts, no engine, no child process. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_battery_prepare_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatteryPrepareGuardTest = class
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
    procedure T1PrepareCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4cs1.Common;

const
  ID_CALL = 'run_battery.ps1 invokes autotest\prepare_battery.ps1';
  ID_GATE = 'the call is skipped only by -SkipPrepare / a nested run, never by default';
  ID_ROWS = 'calls.sqlite + LspStubServer.exe rows present and named by their guards';
  ID_CTL = 'the missing row is detected';
  GATE_RX = '(?s)-not\s+\$List\s+-and\s+-not\s+\$SkipPrepare\s+-and\s+-not\s+\$env:DRAGLINT_BATTERY_PREPARED';
  CALLS_TOKEN = '''tests\calls.sqlite''';
  LSP_TOKEN = '''LspStubServer.exe''';
  FAKE_TOKEN = '''dl-data-fake.exe''';

/// <summary>Missing-Rows of the runner: what the prepare text lacks for the three guards.</summary>
function MissingRows(const pPrepText: string): TArray<string>;
begin
  Result:= nil;
  // the lifecycle and mcp_protocol runners were retired into their twins (1.70): the twins now name LspStubServer.exe / calls.sqlite
  var Guards: TArray<string>:= ['tests\dltester\areas\t4fs5\DLT.T4fs5.McpProtocolGuard.pas', 'tests\dltester\areas\t4fs4\DLT.T4fs4.LspProxyLifecycleGuard.pas',
    'tests\dltester\areas\v260fieldimp26\DLT.V260fieldimp26.TextSize.pas'];
  var Leafs: TArray<string>:= ['calls.sqlite', 'LspStubServer.exe', 'dl-data-fake.exe'];
  var Tokens: TArray<string>:= [CALLS_TOKEN, LSP_TOKEN, FAKE_TOKEN];
  for var R: Integer:= 0 to High(Guards) do
  begin
    var GText: string:= '';
    if TFile.Exists(TDLPaths.Repo(Guards[R])) then
      GText:= TT4cs1.RepoText(Guards[R]);
    if not GText.ToLower.Contains(Leafs[R].ToLower) then
      Result:= Result + [Guards[R] + ' no longer names ' + Leafs[R]];
    if not pPrepText.Contains(Tokens[R]) then
      Result:= Result + ['prepare_battery has no row for ' + Leafs[R]];
  end;
end;

procedure TDLT4cs1BatteryPrepareGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Driver: string:= TT4cs1.RepoText('tests\run_battery.ps1');
  var Prep: string:= TT4cs1.RepoText('tests\autotest\prepare_battery.ps1');
  FRec.Add(ID_CALL, TT4cs1.Rx(Driver, 'prepare_battery\.ps1'));
  FRec.Add(ID_GATE, TT4cs1.Rx(Driver, GATE_RX), 'a default-false gate would leave a fresh worktree red');
  var Miss: TArray<string>:= MissingRows(Prep);
  FRec.Add(ID_ROWS, Length(Miss) = 0, string.Join('; ', Miss));
  var Ctl: TArray<string>:= MissingRows(Prep.Replace(CALLS_TOKEN, '''removed'''));
  FRec.Add(ID_CTL, (Length(Ctl) = 1) and TT4cs1.Rx(Ctl[0], 'calls\.sqlite'), string.Join('; ', Ctl));
end;

procedure TDLT4cs1BatteryPrepareGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatteryPrepareGuardTest.T1PrepareCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PrepareCheck', [ID_CALL, ID_GATE, ID_ROWS, ID_CTL]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryPrepareGuardTest);

end.
