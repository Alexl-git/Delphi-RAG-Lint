unit DLT.T3s6.IndexAllJobsSpawnsWorkers;

/// <summary>Twin of run_index_all_jobs_spawns_workers.ps1: `index --all --jobs N` must actually spawn N workers, and a parallel run must do the SAME WORK as a sequential one (docs\INBOX-index-all-jobs-is-silently-ignored.md). A scratch folder holds a probe manifest (.drag-lint.json) with three sections of 250 inert units each; every run is restricted with --only and a dry-run first asserts the plan is EXACTLY the three probe sections. The sequential control (--jobs 1) must measure as EXACTLY one engine process and print no parallel summary; the defect case (--jobs 3, no --config) must show more than one concurrent engine, no "requires --config" note, the "parallel build: 3/3 sections OK (jobs=3)" summary and the same table counts as the sequential index; --resolve-only must reach the children (no section parsed, by contrast with the run without the flag); an explicit --config still parallelises.</summary>
/// <remarks>24 runner checks -> 24 tests, 1:1; the runner prints two ids twice ("more than one concurrent engine" and "JobsProbeX matches the sequential index"), the twin prefixes them with the part ("THE DEFECT:" / "REGRESSION:") because test ids must be unique. The runner SAMPLES the live process table while the engine is in flight (Get-CimInstance Win32_Process, command line holding "JobsProbe"), so every probe run has a sampler thread beside the engine (TProbeSampler: WMI Win32_Process in its own COM apartment, the largest count of one sample; the runner's probe_run.ps1 was deleted in 2.6 PS26-11); the dry-run and the `schema` table counts are spawned engines. Run this twin on its own: another probe run at the same time would add engines to the count. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_all_jobs_spawns_workers.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6IndexAllJobsSpawnsWorkersTest = class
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
    procedure T1JobsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Math,
  System.RegularExpressions,
  System.Variants,
  System.Win.ComObj,
  Winapi.ActiveX,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s6.Common;

const
  Units = 250;
  ProbeTimeoutMs = 600000;
  Sections: array[0..2] of string = ('JobsProbeA', 'JobsProbeB', 'JobsProbeC');
  Only = 'JobsProbeA,JobsProbeB,JobsProbeC';

type
  /// <summary>One probe run: the engine's exit code, the most concurrent probe engines seen, the merged stdout and stderr.</summary>
  TProbe = record
    /// <summary>Engine exit code.</summary>
    Code: Integer;
    /// <summary>Most concurrent engines seen.</summary>
    MaxProcs: Integer;
    /// <summary>stdout + newline + stderr of the engine.</summary>
    Out: string;
  end;

  /// <summary>Raised in the probe run when its sampler thread could not read the process table.</summary>
  EProbeSampler = class(Exception);

  /// <summary>Samples the process table (WMI Win32_Process, as the runner's probe script did) while a probe run is in flight: the most engines seen whose command line holds 'JobsProbe'.</summary>
  /// <remarks>Own COM apartment; the largest count of one sample is kept. A WMI failure ends the thread and is kept in Failed, so a sampler that never saw the table cannot read as "1 engine".</remarks>
  TProbeSampler = class(TThread)
  strict private
    FMaxProcs: Integer;
    FFailed: string;
    procedure Sample(const pSvc: OleVariant);
  protected
    procedure Execute; override;
  public
    /// <summary>Starts sampling at once.</summary>
    constructor Create;
    /// <summary>Most concurrent probe engines of any sample.</summary>
    property MaxProcs: Integer read FMaxProcs;
    /// <summary>The WMI error text, '' when the sampling worked.</summary>
    property Failed: string read FFailed;
  end;

const
  SAMPLE_PERIOD_MS = 50;
  ENGINE_QUERY = 'SELECT CommandLine FROM Win32_Process WHERE Name = ''drag-lint.exe''';

constructor TProbeSampler.Create;
begin
  inherited Create(False);
end;

procedure TProbeSampler.Sample(const pSvc: OleVariant);
begin
  var Rows: OleVariant:= pSvc.ExecQuery(ENGINE_QUERY);
  var Enum: IEnumVariant:= IUnknown(Rows._NewEnum) as IEnumVariant;
  var Item: OleVariant;
  var Got: Cardinal;
  var N: Integer:= 0;
  while Enum.Next(1, Item, Got) = S_OK do
  begin
    var Cmd: Variant:= Item.CommandLine;
    if (not VarIsNull(Cmd)) and string(Cmd).ToLower.Contains('jobsprobe') then
      Inc(N);
    Item:= Unassigned;
  end;
  FMaxProcs:= Max(FMaxProcs, N);
end;

procedure TProbeSampler.Execute;
begin
  try
    CoInitializeEx(nil, COINIT_MULTITHREADED);
    try
      var Loc: OleVariant:= CreateOleObject('WbemScripting.SWbemLocator');
      var Svc: OleVariant:= Loc.ConnectServer('.', 'root\cimv2');
      while not Terminated do
      begin
        Sample(Svc);
        Sleep(SAMPLE_PERIOD_MS);
      end;
    finally
      CoUninitialize;
    end;
  except  // dl:ok try-except-swallowed@7b48 -- REVIEWED 2026-12-24 PS26-11: a thread cannot raise into the test; the text is kept in Failed and ProbeRun raises EProbeSampler from it
    on E: Exception do
      FFailed:= E.ClassName + ': ' + E.Message;
  end;
end;
/// <summary>Writes the inert fixture units of one section (7-bit ASCII, CRLF).</summary>
procedure MakeSection(const pDir, pSection: string);
begin
  TDirectory.CreateDirectory(TPath.Combine(pDir, pSection));
  for var I: Integer:= 1 to Units do
  begin
    var U: string:= 'u' + pSection + IntToStr(I);
    var T: string:= 'unit ' + U + ';'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  T' + U + ' = class'#13#10'  public'#13#10'    function Calc(const A, B: Integer): Integer;'#13#10 +
      '    procedure Walk;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'function T' + U + '.Calc(const A, B: Integer): Integer;'#13#10'begin'#13#10'  Result := A * B + ' + IntToStr(I) + ';'#13#10'end;'#13#10#13#10 +
      'procedure T' + U + '.Walk;'#13#10'var'#13#10'  K: Integer;'#13#10'begin'#13#10'  for K := 0 to 10 do'#13#10'    if Calc(K, ' + IntToStr(I) + ') > 0 then'#13#10'      Continue;'#13#10'end;'#13#10#13#10'end.'#13#10;
    TFile.WriteAllText(TPath.Combine(TPath.Combine(pDir, pSection), U + '.pas'), T, TEncoding.ASCII);
  end;
end;

/// <summary>The runner's Table-Counts: "files=N symbols=N refs=N" of one section index ("?" for an absent table).</summary>
function TableCounts(pFx: TC4Fx; const pSection: string): string;
begin
  var T: string:= TT3.Go(pFx, ['schema', '--db', pFx.P(pSection + '.sqlite')]).Both;
  Result:= '';
  for var K: string in ['files', 'symbols', 'refs'] do
  begin
    var N: Integer:= TT3s6.SchemaRows(T, K);
    Result:= Result + (if Result = '' then '' else ' ') + K + '=' + (if N >= 0 then IntToStr(N) else '?');
  end;
end;

/// <summary>The runner's File-Count: the files row count of one section index; -1 when absent.</summary>
function FileCount(pFx: TC4Fx; const pSection: string): Integer;
begin
  Result:= TT3s6.SchemaRows(TT3.Go(pFx, ['schema', '--db', pFx.P(pSection + '.sqlite')]).Both, 'files');
end;

/// <summary>Deletes the section indexes.</summary>
procedure RemoveDbs(pFx: TC4Fx);
begin
  for var S: string in Sections do
    Winapi.Windows.DeleteFile(PChar(pFx.P(S + '.sqlite')));
end;

/// <summary>One probe run (the runner's Probe-Run): the engine runs index --all --only from the fixture folder, so discovery finds .drag-lint.json, while a sampler thread counts the concurrent probe engines.</summary>
function ProbeRun(pFx: TC4Fx; const pLabel: string; const pExtra: array of string): TProbe;
begin
  var Args: TArray<string>:= ['index', '--all', '--only', Only];
  for var S: string in pExtra do
    Args:= Args + [S];
  var Sampler: TProbeSampler:= TProbeSampler.Create;
  var R: TDLProcResult;
  try
    R:= TDLProcess.Run(TT3.Exe, Args, pFx.Work, ProbeTimeoutMs);
  finally
    Sampler.Terminate;
    Sampler.WaitFor;
  end;
  try
    if Sampler.Failed <> '' then
      raise EProbeSampler.Create('probe sampler: ' + Sampler.Failed);
    Result.Code:= (if R.TimedOut then -1 else R.ExitCode);
    Result.MaxProcs:= Sampler.MaxProcs;
  finally
    Sampler.Free;
  end;
  Result.Out:= R.StdOut + #10 + R.StdErr;
  TFile.WriteAllText(pFx.P(pLabel + '.out'), R.StdOut);
  TFile.WriteAllText(pFx.P(pLabel + '.out.err'), R.StdErr);
end;

procedure TDLT3s6IndexAllJobsSpawnsWorkersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6jobsprobe');
  try
    for var S: string in Sections do
      MakeSection(Fx.Work, S);
    var Cfg: string:= Fx.P('.drag-lint.json');
    TFile.WriteAllText(Cfg, '{'#13#10'  "indexes": {'#13#10'    "outDir": ".",'#13#10'    "sections": ['#13#10'      { "name": "JobsProbeA", "include": [".\\JobsProbeA"] },'#13#10 +
      '      { "name": "JobsProbeB", "include": [".\\JobsProbeB"] },'#13#10'      { "name": "JobsProbeC", "include": [".\\JobsProbeC"] }'#13#10'    ]'#13#10'  }'#13#10'}'#13#10, TEncoding.ASCII);

    // SAFETY -- the plan must be exactly the three probe sections
    var Dry: string:= TT3.Go(Fx, ['index', '--all', '--only', Only, '--dry-run']).Both;
    var Planned: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(Dry, '(?m)^\s{4}\[([^\]]+)\]') do
      Planned:= Planned + [M.Groups[1].Value];
    var PlanText: string:= string.Join(', ', Planned);
    FRec.Add('dry-run plans exactly 3 sections', Length(Planned) = 3, 'planned: ' + PlanText);  // dl:ok magic-literal@f17b -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Others: Integer:= 0;
    for var P: string in Planned do
      if not P.StartsWith('JobsProbe', True) then
        Inc(Others);
    FRec.Add('and they are the probe sections only', Others = 0, 'planned: ' + PlanText);
    if (Length(Planned) <> 3) or (Others <> 0) then  // dl:ok magic-literal@e033 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      Exit;  // ABORTING before any build: --only did not scope the plan (the runner exits here too)

    // B. the sequential control
    RemoveDbs(Fx);
    var Seq: TProbe:= ProbeRun(Fx, 'jobs1', ['--jobs', '1']);
    FRec.Add('sequential run succeeded', Seq.Code = 0, 'exit=' + IntToStr(Seq.Code));
    FRec.Add('exactly 1 concurrent engine', Seq.MaxProcs = 1, 'max=' + IntToStr(Seq.MaxProcs) + ' -- if this is >1 the sampler cannot discriminate and part A proves nothing');
    FRec.Add('no parallel summary line', not TRegEx.IsMatch(Seq.Out, 'parallel build:'));
    var SeqCounts: array[0..2] of string;
    var Empty: Integer:= 0;
    for var K: Integer:= 0 to 2 do
    begin
      SeqCounts[K]:= TableCounts(Fx, Sections[K]);
      if not SeqCounts[K].Contains('files=0') then
        Inc(Empty);
    end;
    FRec.Add('the sequential run actually indexed something', Empty = 3, 'a fixture that indexes nothing would make every comparison below vacuous');  // dl:ok magic-literal@a9ae -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check

    // A. the defect: --jobs N with NO --config must spawn workers
    RemoveDbs(Fx);
    var Par: TProbe:= ProbeRun(Fx, 'jobs3-noconfig', ['--jobs', '3']);
    FRec.Add('parallel run succeeded', Par.Code = 0, 'exit=' + IntToStr(Par.Code));
    FRec.Add('THE DEFECT: more than one concurrent engine', Par.MaxProcs > 1, 'max=' + IntToStr(Par.MaxProcs) + ' (parent + workers)');
    FRec.Add('no self-downgrade note', not TRegEx.IsMatch(Par.Out, 'requires --config'), 'the run must not demand a path it has already resolved');
    FRec.Add('the parallel summary reports jobs=3', TRegEx.IsMatch(Par.Out, 'parallel build: 3/3 sections OK \(jobs=3\)'), 'asserted separately from the process count: a deleted NOTE with a still-sequential run must not pass');
    var Now0: string:= TableCounts(Fx, Sections[0]);
    FRec.Add('THE DEFECT: JobsProbeA matches the sequential index', Now0 = SeqCounts[0], 'seq[' + SeqCounts[0] + '] par[' + Now0 + ']');
    var Now1: string:= TableCounts(Fx, Sections[1]);
    FRec.Add('THE DEFECT: JobsProbeB matches the sequential index', Now1 = SeqCounts[1], 'seq[' + SeqCounts[1] + '] par[' + Now1 + ']');
    var Now2: string:= TableCounts(Fx, Sections[2]);
    FRec.Add('THE DEFECT: JobsProbeC matches the sequential index', Now2 = SeqCounts[2], 'seq[' + SeqCounts[2] + '] par[' + Now2 + ']');

    // C. flag propagation, by contrast: --resolve-only must reach the children
    RemoveDbs(Fx);
    var Ro: TProbe:= ProbeRun(Fx, 'jobs3-resolveonly', ['--jobs', '3', '--resolve-only']);
    FRec.Add('resolve-only run succeeded', Ro.Code = 0, 'exit=' + IntToStr(Ro.Code));
    var RoCounts: string:= '';
    var RoParsed: Integer:= 0;
    for var S: string in Sections do
    begin
      var N: Integer:= FileCount(Fx, S);
      RoCounts:= RoCounts + (if RoCounts = '' then '' else ', ') + IntToStr(N);
      if N <> 0 then
        Inc(RoParsed);
    end;
    FRec.Add('no section was parsed under --resolve-only', RoParsed = 0, 'files per section: ' + RoCounts + ' -- non-zero means the child performed a FULL INDEX');
    // BOTH FORMS: the bare form passed even on the pre-fix engine (it downgraded to sequential); the explicit --config leg is the one that fails when the flag stops travelling
    RemoveDbs(Fx);
    var RoCfg: TProbe:= ProbeRun(Fx, 'jobs3-resolveonly-config', ['--jobs', '3', '--config', Cfg, '--resolve-only']);
    FRec.Add('resolve-only run with explicit --config succeeded', RoCfg.Code = 0, 'exit=' + IntToStr(RoCfg.Code));
    // this leg lasts well under a second, so the process count is a coin flip: assert the parallel path's own summary line instead
    FRec.Add('it went parallel (so the flag really had to travel)', TRegEx.IsMatch(RoCfg.Out, 'parallel build: 3/3 sections OK \(jobs=3\)'), 'sampled max=' + IntToStr(RoCfg.MaxProcs) + ' (NOT asserted on -- see the comment above)');
    var RoCfgCounts: string:= '';
    var RoCfgParsed: Integer:= 0;
    for var S: string in Sections do
    begin
      var N: Integer:= FileCount(Fx, S);
      RoCfgCounts:= RoCfgCounts + (if RoCfgCounts = '' then '' else ', ') + IntToStr(N);
      if N <> 0 then
        Inc(RoCfgParsed);
    end;
    FRec.Add('no section was parsed under --config --resolve-only', RoCfgParsed = 0, 'files per section: ' + RoCfgCounts + ' -- the pre-fix engine gave ' + IntToStr(Units) + ' per section here');
    var NoFlagEmpty: Integer:= 0;
    for var K: Integer:= 0 to 2 do
      if SeqCounts[K].Contains('files=0') then
        Inc(NoFlagEmpty);
    FRec.Add('the contrast is real: the same run without the flag DOES parse', NoFlagEmpty = 0, 'without --resolve-only every section indexed ' + IntToStr(Units) + ' files');

    // D. --config regression: an explicit --config still parallelises
    RemoveDbs(Fx);
    var CfgRun: TProbe:= ProbeRun(Fx, 'jobs3-config', ['--jobs', '3', '--config', Cfg]);
    FRec.Add('explicit --config run succeeded', CfgRun.Code = 0, 'exit=' + IntToStr(CfgRun.Code));
    FRec.Add('REGRESSION: more than one concurrent engine', CfgRun.MaxProcs > 1, 'max=' + IntToStr(CfgRun.MaxProcs));
    var C0: string:= TableCounts(Fx, Sections[0]);
    FRec.Add('REGRESSION: JobsProbeA matches the sequential index', C0 = SeqCounts[0], 'seq[' + SeqCounts[0] + '] cfg[' + C0 + ']');
    var C1: string:= TableCounts(Fx, Sections[1]);
    FRec.Add('REGRESSION: JobsProbeB matches the sequential index', C1 = SeqCounts[1], 'seq[' + SeqCounts[1] + '] cfg[' + C1 + ']');
    var C2: string:= TableCounts(Fx, Sections[2]);
    FRec.Add('REGRESSION: JobsProbeC matches the sequential index', C2 = SeqCounts[2], 'seq[' + SeqCounts[2] + '] cfg[' + C2 + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s6IndexAllJobsSpawnsWorkersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6IndexAllJobsSpawnsWorkersTest.T1JobsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1JobsCheck', [
    'dry-run plans exactly 3 sections', 'and they are the probe sections only', 'sequential run succeeded', 'exactly 1 concurrent engine',
    'no parallel summary line', 'the sequential run actually indexed something', 'parallel run succeeded', 'THE DEFECT: more than one concurrent engine',
    'no self-downgrade note', 'the parallel summary reports jobs=3', 'THE DEFECT: JobsProbeA matches the sequential index',
    'THE DEFECT: JobsProbeB matches the sequential index', 'THE DEFECT: JobsProbeC matches the sequential index', 'resolve-only run succeeded',
    'no section was parsed under --resolve-only', 'resolve-only run with explicit --config succeeded', 'it went parallel (so the flag really had to travel)',
    'no section was parsed under --config --resolve-only', 'the contrast is real: the same run without the flag DOES parse', 'explicit --config run succeeded',
    'REGRESSION: more than one concurrent engine', 'REGRESSION: JobsProbeA matches the sequential index',
    'REGRESSION: JobsProbeB matches the sequential index', 'REGRESSION: JobsProbeC matches the sequential index']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6IndexAllJobsSpawnsWorkersTest);

end.
