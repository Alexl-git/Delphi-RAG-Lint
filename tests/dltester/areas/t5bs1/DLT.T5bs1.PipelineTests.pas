unit DLT.T5bs1.PipelineTests;

/// <summary>Twin of tests\ergonomics\run_pipeline_tests.ps1: SARIF output (version 2.1.0, CERT taxonomy and relationship for used-before-assignment), --fail-on exit codes, severity override and disable through --config, baseline round trip, and the lint-all --json stdout contract (pure JSON array, no scanning banner; the banner still goes out in text mode).</summary>
/// <remarks>17 Checks -> 17 tests. The fixture is read in place; the runner's pipeline_sev.json / pipeline_dis.json / pipeline.baseline.json and the JSON scratch DB live in the scratch folder (the runner wrote the configs beside itself). The runner resolves its engine from DRAGLINT_TEST_EXE (else third_party\dll-win64): the AGREE run sets it to the same engine as the twin. Engine calls go through TDLEngineHost (1.69 INPROC-HOST pilot): in-process unless DLTESTER_HOST_ROUTE=spawn. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pipeline_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1PipelineTestsTest = class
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
    procedure T1PipelineTestsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.EngineHost,
  DLT.Paths,
  DLT.Process;

const
  IDS: array[0..16] of string = ('sarif parses', 'sarif version 2.1.0', 'sarif has used-before-assignment',
    'sarif carries a CERT taxonomy and a relationship for used-before-assignment (EXP33-C)', 'fail-on error => 0 (only warning)', 'fail-on warning => 1', 'fail-on none => 0',
    'severity bump => fail-on error trips', 'summary line parses in both runs', 'disabled rule drops finding', 'un-disabled run still has it', 'disable removes exactly one finding',
    'baseline suppresses known finding', 'lint-all --json stdout parses with no preamble', 'lint-all --json stdout starts at the array', 'lint-all --json stdout has no scanning banner',
    'lint-all banner is still printed (text mode)');

/// <summary>INPROC-HOST pilot (1.69): one engine call in the fixture's scratch folder through TDLEngineHost -- in-process for lint / index / lint-all, where this twin spawned 12 engines.</summary>
function Go(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLEngineHost.Go(pArgs, (if pFx.Cwd = '' then pFx.Work else pFx.Cwd));
end;

/// <summary>The last "N finding(s)" summary line of a text run, -1 when none.</summary>
function FindingCount(const pText: string): Integer;
begin
  Result:= -1;
  for var M: TMatch in TRegEx.Matches(pText, '(?m)^\s*(\d+)\s+finding\(s\)\s*$') do
    Result:= StrToInt(M.Groups[1].Value);
end;

procedure TDLT5bs1PipelineTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1pipeline');
  try
    var Fixture: string:= TDLPaths.Repo('tests\ergonomics\pipeline_fixture.pas');
    var Sarif: string:= Go(Fx, ['lint', Fixture, '--format', 'sarif']).StdOut;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Sarif);
    try
      FRec.Add(IDS[0], J <> nil);
      FRec.Add(IDS[1], (J <> nil) and (C4Str(J, 'version') = '2.1.0'));
      FRec.Add(IDS[2], Sarif.Contains('used-before-assignment'));
      var Cert: Integer:= 0;
      var Rel: Integer:= 0;
      if J <> nil then
      begin
        var Tx: TJSONValue:= J.FindValue('runs[0].taxonomies');
        if Tx is TJSONArray then
          for var T: TJSONValue in TJSONArray(Tx) do
            if C4Str(T, 'name') = 'CERT' then
              Inc(Cert);
        var Rs: TJSONValue:= J.FindValue('runs[0].tool.driver.rules');
        if Rs is TJSONArray then
          for var R: TJSONValue in TJSONArray(Rs) do
            if (C4Str(R, 'id') = 'used-before-assignment') and (R.FindValue('relationships') is TJSONArray) and (TJSONArray(R.FindValue('relationships')).Count >= 1) then
              Inc(Rel);
      end;
      FRec.Add(IDS[3], (Cert = 1) and (Rel = 1), 'taxonomies=' + IntToStr(Cert) + ' rules=' + IntToStr(Rel));
    finally
      J.Free;
    end;
    var EcErr: Integer:= Go(Fx, ['lint', Fixture, '--fail-on', 'error']).ExitCode;
    var EcWarn: Integer:= Go(Fx, ['lint', Fixture, '--fail-on', 'warning']).ExitCode;
    var EcNone: Integer:= Go(Fx, ['lint', Fixture, '--fail-on', 'none']).ExitCode;
    FRec.Add(IDS[4], EcErr = 0, IntToStr(EcErr));
    FRec.Add(IDS[5], EcWarn = 1, IntToStr(EcWarn));
    FRec.Add(IDS[6], EcNone = 0, IntToStr(EcNone));
    { the fixture reads a local that is written on one path only: maybe-used-before-assignment, which is off by default. The settings
      are the subject here, so they name that rule themselves. }
    TDLProcess.PlainDefaults:= True;
    Fx.Put('pipeline_sev.json', '{ "enabled": ["maybe-used-before-assignment"], "severity": { "maybe-used-before-assignment": "error" } }');
    FRec.Add(IDS[7], Go(Fx, ['lint', Fixture, '--config', Fx.P('pipeline_sev.json'), '--fail-on', 'error']).ExitCode = 1);
    Fx.Put('pipeline_on.json', '{ "enabled": ["maybe-used-before-assignment"] }');
    Fx.Put('pipeline_dis.json', '{ "enabled": ["maybe-used-before-assignment"], "disabled": ["maybe-used-before-assignment"] }');
    var All: string:= Go(Fx, ['lint', Fixture, '--config', Fx.P('pipeline_on.json')]).StdOut;
    var Dis: string:= Go(Fx, ['lint', Fixture, '--config', Fx.P('pipeline_dis.json')]).StdOut;
    TDLProcess.PlainDefaults:= False;
    FRec.Add(IDS[8], (FindingCount(All) >= 0) and (FindingCount(Dis) >= 0));
    FRec.Add(IDS[9], not Dis.Contains('used-before-assignment'));
    FRec.Add(IDS[10], All.Contains('used-before-assignment'));
    FRec.Add(IDS[11], (FindingCount(All) >= 1) and (FindingCount(Dis) = FindingCount(All) - 1), IntToStr(FindingCount(All)) + ' vs ' + IntToStr(FindingCount(Dis)));
    var Base: string:= Fx.P('pipeline.baseline.json');
    Go(Fx, ['lint', Fixture, '--write-baseline', Base]);
    var Known: string:= Go(Fx, ['lint', Fixture, '--baseline', Base]).StdOut;
    FRec.Add(IDS[12], FindingCount(Known) = 0, IntToStr(FindingCount(Known)));
    Fx.Put('json\pipeline_fixture.pas', TFile.ReadAllText(Fixture, TEncoding.ASCII));
    var Db: string:= Fx.P('json\pipeline.sqlite');
    Go(Fx, ['index', Fx.P('json'), '--db', Db]);
    var Raw: string:= Go(Fx, ['lint-all', '--db', Db, '--json']).StdOut;
    var Jr: TJSONValue:= TJSONObject.ParseJSONValue(Raw);
    FRec.Add(IDS[13], Jr <> nil);
    Jr.Free;
    FRec.Add(IDS[14], Raw.TrimLeft.StartsWith('['));
    FRec.Add(IDS[15], not Raw.Contains('lint-all: scanning'));
    var Txt: string:= Go(Fx, ['lint-all', '--db', Db, '--output', Fx.P('json\lint-report.txt')]).Both;
    FRec.Add(IDS[16], Txt.Contains('lint-all: scanning'));
  finally
    TDLProcess.PlainDefaults:= False;
    Fx.Free;
  end;
end;

procedure TDLT5bs1PipelineTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1PipelineTestsTest.T1PipelineTestsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PipelineTestsCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT5bs1PipelineTestsTest);

end.
