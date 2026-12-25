unit DLT.Ps2602b.FbRegenProfile;

/// <summary>Twin of run_fb_regen_profile.ps1: measures where `repo regen-build --via-modules` spends its time against the in-engine load, on a private embedded Firebird 4, and holds that every build printed its PROFILE line.</summary>
/// <remarks>PipeModFirebirdTests.exe runs with DL_TEST_FB_PROFILE = 100000 BULK rows: the source is built in-engine, --via-modules, --via-modules with 10000-row batches and --via-modules with the driver on a thread, twice each. Fields of a line: load_ms = first OpenTable .. last CloseTable; sink_ms = inside the sink; outside_sink_ms = load_ms - sink_ms; sinklink_send_ms / sinklink_wait_ms / srclink_wait_ms = time on the module pipes. No time is judged (the runner judged none); the lines go to the test log. The runner had no labelled checks: its five exit conditions are five tests, and the sixth (each configuration measured twice) is new, because the runner's "at least 8 lines" also counts the codec line and so let one missing build through. SKIP only without an installed Firebird 4. Category ps2602b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fb_regen_profile.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2602b')]
  TDLPs2602bFbRegenProfileTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds both exes, runs the profile once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per exit condition of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2602bFbRegenProfileCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DLT.FbScratch,
  DLT.Paths,
  DLT.Process,
  DLT.Ps2602b.Common,
  DLT.WorkDir;

const
  MODULE_BAT = 'src\tools\data-modules\firebird\build_firebird.bat';
  MODULE_EXE = 'dl-data-firebird.exe';
  TESTS_BAT = 'tests\pipemod\firebird\build_pipemod_fb_tests.bat';
  TESTS_EXE = 'PipeModFirebirdTests.exe';
  BULK_ROWS = '100000';
  MIN_LINES = 8;
  CONFIGS = 4;
  REPEATS = 2;
  RUN_MS = 1_800_000;
  CHECKS: array[0..5] of string = (
    'dl-data-firebird.exe builds',
    'PipeModFirebirdTests.exe builds',
    'both exes exist',
    'at least 8 PROFILE lines',
    'no PROFILE line says FAILED',
    'each of the 4 build configurations printed its line twice');

/// <summary>Runs the tests exe in profile mode against the embedded Firebird.</summary>
function Profile(const pBin, pModule, pEmbed, pWork: string): string;  // dl:ok primitive-obsession@db8a -- REVIEWED 2026-12-24 SELFLZ26: parts of one call of a test helper, named at the parameter
begin
  var SavedFb: string:= TDLFbScratch.UseEmbed(pEmbed);
  var SavedEmbed: string:= SwapEnv('DL_TEST_FB_EMBED', pEmbed);
  var SavedModule: string:= SwapEnv('DL_TEST_FB_MODULE', pModule);
  var SavedRows: string:= SwapEnv('DL_TEST_FB_PROFILE', BULK_ROWS);
  try
    Result:= TDLProcess.Run(pBin, [], pWork, RUN_MS).Both;
  finally
    SwapEnv('DL_TEST_FB_PROFILE', SavedRows);
    SwapEnv('DL_TEST_FB_MODULE', SavedModule);
    SwapEnv('DL_TEST_FB_EMBED', SavedEmbed);
    TDLFbScratch.RestoreEnv(SavedFb);
  end;
end;

/// <summary>Judges the PROFILE lines of one run.</summary>
procedure Judge(pRec: TC4Rec; const pLog: string);
begin
  var Lines: Integer:= 0;
  var Failed: string:= '';
  for var M: TMatch in TRegEx.Matches(pLog, '^PROFILE [^\r\n]*', [roMultiLine]) do
  begin
    Inc(Lines);
    TDUnitX.CurrentRunner.Log(TLogLevel.Information, M.Value);
    if M.Value.Contains('FAILED') then
      Failed:= Failed + M.Value + ' ';  // dl:ok concat-in-loop@bccc -- REVIEWED 2026-12-24 PS26-02B: a few short items for a red check's text
  end;
  pRec.Add(CHECKS[3], Lines >= MIN_LINES, Lines.ToString + ' line(s): ' + pLog);
  pRec.Add(CHECKS[4], (Lines > 0) and (Failed = ''), if Lines = 0 then 'no PROFILE line at all' else Failed);
  var Builds: Integer:= 0;
  for var Rep: Integer:= 1 to REPEATS do
    for var Mode: string in ['in-engine batch=1000 ', 'via-modules batch=1000 ', 'via-modules batch=10000 ', 'via-thread batch=1000 '] do
      if pLog.Contains(Format('PROFILE rows=%s rep=%d mode=%s', [BULK_ROWS, Rep, Mode])) then
        Inc(Builds);
  pRec.Add(CHECKS[5], Builds = CONFIGS * REPEATS, Builds.ToString + ' of 8 builds: ' + pLog);
end;

/// <summary>CHECKS as a dynamic array.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var Id: string in CHECKS do
    Result:= Result + [Id];
end;

/// <summary>Puts the source schema where the tests exe looks for it: ..\..\fieldrepo\regen\verify\source.sql from its own folder.</summary>
procedure PlaceSchema(const pBin: string);
const
  SCHEMA = 'fieldrepo\regen\verify\source.sql';
begin
  var Target: string:= TPath.GetFullPath(TPath.Combine(TPath.GetDirectoryName(pBin), '..\..\' + SCHEMA));
  if TFile.Exists(Target) then
    Exit;
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Target));
  TFile.Copy(TDLPaths.Repo('tests\' + SCHEMA), Target);
end;

procedure Script(pRec: TC4Rec; const pWork: string);
begin
  var Module: TPrivateExe:= TPrivateExe.Build(MODULE_BAT, MODULE_EXE);
  pRec.Add(CHECKS[0], Module.Ok, Module.Detail);
  var Bin: TPrivateExe:= TPrivateExe.Build(TESTS_BAT, TESTS_EXE);
  pRec.Add(CHECKS[1], Bin.Ok, Bin.Detail);
  var Have: Boolean:= TFile.Exists(Module.Path) and TFile.Exists(Bin.Path);
  pRec.Add(CHECKS[2], Have, Module.Path + ' ' + Bin.Path);
  if not (Have and Module.Ok and Bin.Ok) then
    Exit;
  PlaceSchema(Bin.Path);
  var Embed: string:= TDLFbScratch.Embed(TPath.Combine(pWork, 'fb'));
  if Embed = '' then
    Rest(pRec, Ids, True, 'SKIP: no Firebird 4 on this machine')
  else
    Judge(pRec, Profile(Bin.Path, Module.Path, Embed, pWork));
end;

procedure TDLPs2602bFbRegenProfileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('ps2602bfb');
  try
    Script(FRec, Work);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2602bFbRegenProfileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2602bFbRegenProfileTest.TPs2602bFbRegenProfileCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2602bFbRegenProfileCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLPs2602bFbRegenProfileTest);

end.
