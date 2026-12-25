unit DLT.T4cs1.BatteryPrepareGuard;

/// <summary>DLBattery.exe makes the gitignored prerequisites by default (skipped only by --skip-prepare), and every one of them (tests\calls.sqlite for the MCP protocol test, LspStubServer.exe for the LSP proxy test, dl-data-fake.exe for the import-fields tests, GlyphDecodeCheck.exe for the glyph strip test) has a line in DLB.Prepare whose test still names the artifact. Positive control: a text without the calls.sqlite line is reported.</summary>
/// <remarks>From run_battery_prepare_guard.ps1 (1.20.5 #3). The default is read from TDLBOptions; the artifact rows from the source of DLB.Prepare, because running it would build them. No child process. Category t4cs1.</remarks>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>What the battery prepares.</summary>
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
  DLB.Battery,
  DLT.Paths,
  DLT.T4cs1.Common;

const
  ID_CALL = 'the battery prepares by default';
  ID_GATE = '--skip-prepare turns it off';
  ID_ROWS = 'calls.sqlite + LspStubServer.exe rows present and named by their guards';
  ID_CTL = 'the missing row is detected';
  PREPARE_SRC = 'tests\dltester\battery\DLB.Prepare.pas';
  CALLS_TOKEN = 'tests\calls.sqlite';
  LSP_TOKEN = 'LspStubServer.exe';
  FAKE_TOKEN = 'dl-data-fake.exe';
  GLYPH_TOKEN = 'GlyphDecodeCheck';

/// <summary>What the prepare text lacks for the tests that need a prepared file.</summary>
function MissingRows(const pPrepText: string): TArray<string>;
begin
  Result:= nil;
  // the lifecycle and mcp_protocol runners were retired into their twins (1.70): the twins now name LspStubServer.exe / calls.sqlite
  var Guards: TArray<string>:= ['tests\dltester\areas\t4fs5\DLT.T4fs5.McpProtocolGuard.pas', 'tests\dltester\areas\t4fs4\DLT.T4fs4.LspProxyLifecycleGuard.pas',
    'tests\dltester\areas\v260fieldimp26\DLT.V260fieldimp26.TextSize.pas', 'tests\dltester\areas\t4ds1b\DLT.T4ds1b.ConvertGlyphStrip.pas'];
  var Leafs: TArray<string>:= ['calls.sqlite', 'LspStubServer.exe', 'dl-data-fake.exe', 'GlyphDecodeCheck.exe'];
  var Tokens: TArray<string>:= [CALLS_TOKEN, LSP_TOKEN, FAKE_TOKEN, GLYPH_TOKEN];
  for var R: Integer:= 0 to High(Guards) do
  begin
    var GText: string:= '';
    if TFile.Exists(TDLPaths.Repo(Guards[R])) then
      GText:= TT4cs1.RepoText(Guards[R]);
    if not GText.ToLower.Contains(Leafs[R].ToLower) then
      Result:= Result + [Guards[R] + ' no longer names ' + Leafs[R]];
    if not pPrepText.Contains(Tokens[R]) then
      Result:= Result + ['DLB.Prepare has no line for ' + Leafs[R]];
  end;
end;

procedure TDLT4cs1BatteryPrepareGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Prep: string:= TT4cs1.RepoText(PREPARE_SRC);
  var Off: TDLBOptions;
  var Err: string:= TDLBOptions.Parse(['--skip-prepare'], Off);
  FRec.Add(ID_CALL, not TDLBOptions.Defaults.SkipPrepare, 'a default of true would leave a fresh worktree red');
  FRec.Add(ID_GATE, (Err = '') and Off.SkipPrepare, Err);
  var Miss: TArray<string>:= MissingRows(Prep);
  FRec.Add(ID_ROWS, Length(Miss) = 0, string.Join('; ', Miss));
  var Ctl: TArray<string>:= MissingRows(Prep.Replace(CALLS_TOKEN, 'removed'));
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
