unit DLB.Tests.Parity;

/// <summary>Parity of the two battery drivers: tests\run_battery.ps1 (the reference) and
/// DLBattery.exe run on the same runner set must agree on every result row, the summary line
/// and the exit code.</summary>
/// <remarks>DESIGN.txt section 8, T3-T5. T3 builds a synthetic repo (a COPY of run_battery.ps1
/// and its two lib helpers + growth guard) whose runners PASS, FAIL, SKIP, TIME OUT, need -Exe,
/// sit at the tests root and carry a dl:serial marker; T4 compares --list on the real tree; T5
/// runs two read-only guards of the real tree through both drivers. Seconds and the log FOLDER
/// differ by construction and are not compared; everything else in results.csv is.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Old driver vs new driver, same input, same answer.</summary>
  [TestFixture]
  [Category('battery')]
  TParityTests = class
  private
    FRepo: string;
    FPwsh: string;
    FBattery: string;
    FRoot: string;
    FSynth: string;
    procedure BuildSynthRepo;
    function RunOld(const pRepo, pLogDir: string; const pArgs: array of string): Integer;
    function RunNew(const pRepo, pLogDir: string; const pArgs: array of string): Integer;
    procedure CompareRuns(const pOldDir, pNewDir: string; pOldExit, pNewExit: Integer; pSynthetic: Boolean);
  public
    /// <summary>Locates the repo, pwsh.exe and DLBattery.exe; builds the synthetic repo.</summary>
    [SetupFixture] procedure Setup;
    /// <summary>Deletes the scratch root (DLB_KEEP=1 keeps it).</summary>
    [TearDownFixture] procedure TearDown;
    /// <summary>T3a: synthetic repo, serial (-Jobs 1 / --jobs 1).</summary>
    [Test] procedure SynthSerial;
    /// <summary>T3b: synthetic repo, -Jobs 3: doubled budget, dl:serial quarantine.</summary>
    [Test] procedure SynthJobs3;
    /// <summary>T4: -List on the real tree: same runner list, same order, same denominator.</summary>
    [Test] procedure RealTreeList;
    /// <summary>T5: two read-only guards of the real tree through both drivers.</summary>
    [Test] procedure RealTreeSubset;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  DLB.Spawn,
  DLB.Tree;

const
  RUN_TIMEOUT_MS = 900000;
  { pwsh start-up alone took > 4 s on a loaded box: the first parity run timed out EVERY runner in both drivers }
  SYNTH_TIMEOUT_SEC = '30';
  SYNTH_INCLUDE = 'tests/alpha,tests/beta,tests/gamma,tests/run_rootlevel';
  EXIT_RED = 1;
  EXIT_GREEN = 0;
  CSV_COLS = 6;
  COL_RUNNER = 0;
  COL_STATE = 1;
  COL_EXIT = 2;
  COL_LOG = 4;
  COL_BUDGET = 5;
  { Two read-only guards of the real tree: source scans, no engine, no DB. Both stay PowerShell (PS-KEEP list of 2.6). }
  REAL_SUBSET = 'tests/autotest/run_encoding_guard.ps1,tests/autotest/run_stage_engine_scope_guard.ps1';

procedure WriteAscii(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(pPath));
  TFile.WriteAllText(pPath, AdjustLineBreaks(pText, tlbsCRLF), TEncoding.ASCII);
end;

function ReadLines(const pPath: string): TArray<string>;
begin
  if not TFile.Exists(pPath) then Exit(nil);
  Result:= TFile.ReadAllLines(pPath, TEncoding.UTF8);
end;

{ The line of pLines that contains every needle, '' when none does. }
function FindLine(const pLines: TArray<string>; const pNeedles: array of string): string;
begin
  for var L: string in pLines do
  begin
    var All: Boolean:= True;
    for var N: string in pNeedles do
      if not ContainsText(L, N) then All:= False;
    if All then Exit(Trim(L));
  end;
  Result:= '';
end;

{ Collapses runs of blanks. Only for the one line whose colon column differs between the drivers: run_battery.ps1 pads
  'runners to execute' one column short of its siblings, DLB.Battery aligns it. The count after the colon is still compared. }
function Squeeze(const pLine: string): string;
begin
  Result:= pLine;
  while Pos('  ', Result) > 0 do Result:= StringReplace(Result, '  ', ' ', [rfReplaceAll]);
end;

{ One CSV line split into fields (Export-Csv shape: quoted fields with "" escapes; a $null is an EMPTY unquoted field). }
function SplitCsvLine(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Field: string:= '';
  var InQ: Boolean:= False;
  var I: Integer:= 1;
  while I <= Length(pLine) do
  begin
    var C: Char:= pLine[I];
    if InQ and (C = '"') and (I < Length(pLine)) and (pLine[I + 1] = '"') then
    begin
      Field:= Field + '"';
      Inc(I);
    end
    else if C = '"' then InQ:= not InQ
    else if (C = ',') and not InQ then
    begin
      Result:= Result + [Field];
      Field:= '';
    end
    else Field:= Field + C;
    Inc(I);
  end;
  Result:= Result + [Field];
end;

{ results.csv as rows of fields, header first. }
function ReadCsv(const pPath: string): TList<TArray<string>>;
begin
  Result:= TList<TArray<string>>.Create;
  for var L: string in ReadLines(pPath) do
    if L <> '' then Result.Add(SplitCsvLine(L));
end;

{ TParityTests }

procedure TParityTests.Setup;
begin
  FRepo:= TDLBTree.FindRepo(ExtractFilePath(ParamStr(0)));
  Assert.IsTrue(FRepo <> '', 'repo root above the test exe');
  FPwsh:= TDLBChild.FindOnPath('pwsh.exe');
  FBattery:= TPath.Combine(FRepo, 'tests\dltester\battery\Win64\Debug\DLBattery.exe');
  var Base: string:= GetEnvironmentVariable('DLB_TEST_TEMP');
  if Base = '' then Base:= TPath.Combine(ExtractFilePath(ParamStr(0)), 'scratch');
  FRoot:= TPath.Combine(Base, Format('parity-%d', [GetCurrentProcessId]));
  TDirectory.CreateDirectory(FRoot);
  { both drivers append to results.tsv: keep that out of the shared file }
  SetEnvironmentVariable('DLTESTER_RESULTS', PChar(TPath.Combine(FRoot, 'results.tsv')));
  BuildSynthRepo;
end;

procedure TParityTests.TearDown;
begin
  if (GetEnvironmentVariable('DLB_KEEP') <> '1') and TDirectory.Exists(FRoot) then
    TDirectory.Delete(FRoot, True);
end;

procedure TParityTests.BuildSynthRepo;
begin
  FSynth:= TPath.Combine(FRoot, 'synth');
  var T: string:= TPath.Combine(FSynth, 'tests');
  TDirectory.CreateDirectory(TPath.Combine(T, 'autotest\lib'));
  for var Rel: string in ['tests\run_battery.ps1', 'tests\autotest\lib\WorkDirCleanup.ps1',
    'tests\autotest\lib\ResultsTsv.ps1', 'tests\autotest\run_battery_temp_growth_guard.ps1'] do
    TFile.Copy(TPath.Combine(FRepo, Rel), TPath.Combine(FSynth, Rel), True);
  WriteAscii(TPath.Combine(T, 'alpha\run_pass.ps1'), 'Write-Output ''pass-runner-ok''' + sLineBreak + 'exit 0' + sLineBreak);
  WriteAscii(TPath.Combine(T, 'alpha\run_fail.ps1'), 'Write-Output ''failing on purpose''' + sLineBreak + 'exit 3' + sLineBreak);
  WriteAscii(TPath.Combine(T, 'beta\run_skip.ps1'), 'Write-Output ''SKIP: no oracle here''' + sLineBreak + 'exit 77' + sLineBreak);
  WriteAscii(TPath.Combine(T, 'beta\deep\run_slow.ps1'), 'Start-Sleep -Seconds 120' + sLineBreak + 'exit 0' + sLineBreak);
  WriteAscii(TPath.Combine(T, 'run_rootlevel.ps1'), 'exit 0' + sLineBreak);
  WriteAscii(TPath.Combine(T, 'gamma\run_needs_exe.ps1'),
    'param([Parameter(Mandatory)][string]$Exe)' + sLineBreak +
    'if ($Exe -like ''*\src\cli\Win64\Debug\drag-lint.exe'') { exit 0 } else { exit 5 }' + sLineBreak);
  WriteAscii(TPath.Combine(T, 'gamma\run_serial.ps1'),
    '# dl:serial: shares a fixture sentinel' + sLineBreak + 'exit 0' + sLineBreak);
  { a helper that is NOT a runner (not named run_*.ps1) }
  WriteAscii(TPath.Combine(T, 'gamma\helper.ps1'), 'exit 9' + sLineBreak);
end;

function TParityTests.RunOld(const pRepo, pLogDir: string; const pArgs: array of string): Integer;
begin
  var Args: TArray<string>:= ['-NoProfile', '-NonInteractive', '-File', TPath.Combine(pRepo, 'tests\run_battery.ps1'),
    '-HeartbeatMin', '0', '-LogDir', pLogDir];
  for var A: string in pArgs do Args:= Args + [A];
  TDirectory.CreateDirectory(pLogDir);
  var C: TDLBChild:= TDLBChild.Create;
  try
    C.Start(FPwsh, Args, pRepo, pLogDir + '.out', pLogDir + '.err');
    Assert.IsTrue(C.Wait(RUN_TIMEOUT_MS), 'old driver ended');
    Result:= C.ExitCode;
  finally
    C.Free;
  end;
end;

function TParityTests.RunNew(const pRepo, pLogDir: string; const pArgs: array of string): Integer;
begin
  Assert.IsTrue(TFile.Exists(FBattery), 'DLBattery.exe built: ' + FBattery);
  var Args: TArray<string>:= ['--repo', pRepo, '--heartbeat-min', '0', '--log-dir', pLogDir];
  for var A: string in pArgs do Args:= Args + [A];
  TDirectory.CreateDirectory(pLogDir);
  var C: TDLBChild:= TDLBChild.Create;
  try
    C.Start(FBattery, Args, pRepo, pLogDir + '.out', pLogDir + '.err');
    Assert.IsTrue(C.Wait(RUN_TIMEOUT_MS), 'new driver ended');
    Result:= C.ExitCode;
  finally
    C.Free;
  end;
end;

procedure TParityTests.CompareRuns(const pOldDir, pNewDir: string; pOldExit, pNewExit: Integer; pSynthetic: Boolean);
begin
  var OldOut: TArray<string>:= ReadLines(pOldDir + '.out');
  var NewOut: TArray<string>:= ReadLines(pNewDir + '.out');
  { On the real tree another session may grow C:\TEMP during one run and not the other: the growth guard
    then decides the exit code, not the runners. Compare the exit only when both guards passed. }
  var GrowthOk: string:= 'TEMP GROWTH GUARD: PASS';
  if pSynthetic or ((FindLine(OldOut, [GrowthOk]) <> '') and (FindLine(NewOut, [GrowthOk]) <> '')) then
    Assert.AreEqual(pOldExit, pNewExit, 'exit code')
  else
    TDUnitX.CurrentRunner.Log(TLogLevel.Warning, 'exit code not compared: TEMP growth differed between the runs');
  var OldSum: string:= FindLine(OldOut, [' pass / ', ' executed  (of ']);
  Assert.IsTrue(OldSum <> '', 'old summary line present (positive control)');
  Assert.AreEqual(OldSum, FindLine(NewOut, [' pass / ', ' executed  (of ']), 'summary line');
  Assert.AreEqual(Squeeze(FindLine(OldOut, ['runners to execute'])), Squeeze(FindLine(NewOut, ['runners to execute'])), 'denominator');
  Assert.AreEqual(FindLine(OldOut, ['runners found under tests']), FindLine(NewOut, ['runners found under tests']), 'found');
  var OldSkip: string:= FindLine(OldOut, ['  SKIP: ', '.ps1']);
  Assert.AreEqual(OldSkip, FindLine(NewOut, ['  SKIP: ', '.ps1']), 'SKIP reason line');
  var OldCsv: TList<TArray<string>>:= ReadCsv(TPath.Combine(pOldDir, 'results.csv'));
  var NewCsv: TList<TArray<string>>:= ReadCsv(TPath.Combine(pNewDir, 'results.csv'));
  try
    Assert.IsTrue(OldCsv.Count > 1, 'old results.csv has rows (positive control)');
    Assert.AreEqual(OldCsv.Count, NewCsv.Count, 'results.csv row count');
    Assert.AreEqual(string.Join(',', OldCsv[0]), string.Join(',', NewCsv[0]), 'results.csv header');
    for var I: Integer:= 1 to OldCsv.Count - 1 do
    begin
      var O: TArray<string>:= OldCsv[I];
      var N: TArray<string>:= NewCsv[I];
      Assert.AreEqual(CSV_COLS, Integer(Length(N)), 'columns, row ' + IntToStr(I));
      var Who: string:= O[COL_RUNNER];
      Assert.AreEqual(O[COL_RUNNER], N[COL_RUNNER], 'Runner, row ' + IntToStr(I));
      Assert.AreEqual(O[COL_STATE], N[COL_STATE], 'State ' + Who);
      Assert.AreEqual(O[COL_EXIT], N[COL_EXIT], 'ExitCode ' + Who);
      Assert.AreEqual(ExtractFileName(O[COL_LOG]), ExtractFileName(N[COL_LOG]), 'log file name ' + Who);
      if Length(O) > COL_BUDGET then
        Assert.AreEqual(O[COL_BUDGET], N[COL_BUDGET], 'Budget ' + Who);
      Assert.IsTrue(TFile.Exists(N[COL_LOG]), 'new log exists ' + Who);
      if pSynthetic then
        Assert.AreEqual(TFile.ReadAllText(O[COL_LOG]), TFile.ReadAllText(N[COL_LOG]), 'runner stdout ' + Who);
    end;
  finally
    OldCsv.Free;
    NewCsv.Free;
  end;
end;

procedure TParityTests.SynthSerial;
begin
  var OldDir: string:= TPath.Combine(FRoot, 's1-old');
  var NewDir: string:= TPath.Combine(FRoot, 's1-new');
  var OE: Integer:= RunOld(FSynth, OldDir, ['-SkipPrepare', '-TimeoutSec', SYNTH_TIMEOUT_SEC, '-Include', SYNTH_INCLUDE]);
  var NE: Integer:= RunNew(FSynth, NewDir, ['--skip-prepare', '--timeout-sec', SYNTH_TIMEOUT_SEC, '--include', SYNTH_INCLUDE]);
  Assert.AreEqual(EXIT_RED, OE, 'old driver: a FAIL + a TIMEOUT is red');
  CompareRuns(OldDir, NewDir, OE, NE, True);
end;

procedure TParityTests.SynthJobs3;
begin
  var OldDir: string:= TPath.Combine(FRoot, 's3-old');
  var NewDir: string:= TPath.Combine(FRoot, 's3-new');
  var OE: Integer:= RunOld(FSynth, OldDir, ['-SkipPrepare', '-Jobs', '3', '-TimeoutSec', SYNTH_TIMEOUT_SEC, '-Include', SYNTH_INCLUDE]);
  var NE: Integer:= RunNew(FSynth, NewDir, ['--skip-prepare', '--jobs', '3', '--timeout-sec', SYNTH_TIMEOUT_SEC, '--include', SYNTH_INCLUDE]);
  Assert.AreEqual(EXIT_RED, OE);
  CompareRuns(OldDir, NewDir, OE, NE, True);
  var NewOut: TArray<string>:= ReadLines(NewDir + '.out');
  Assert.IsTrue(FindLine(NewOut, ['serial:', 'tests/gamma/run_serial.ps1', 'shares a fixture sentinel']) <> '',
    'the dl:serial runner is quarantined with its reason');
end;

procedure TParityTests.RealTreeList;
begin
  var OldDir: string:= TPath.Combine(FRoot, 'list-old');
  var NewDir: string:= TPath.Combine(FRoot, 'list-new');
  var OE: Integer:= RunOld(FRepo, OldDir, ['-List', '-Tier', 'all']);
  var NE: Integer:= RunNew(FRepo, NewDir, ['--list']);
  Assert.AreEqual(EXIT_GREEN, OE);
  Assert.AreEqual(OE, NE, 'exit code');
  var OldOut: TArray<string>:= ReadLines(OldDir + '.out');
  var NewOut: TArray<string>:= ReadLines(NewDir + '.out');
  var OldList: TStringList:= TStringList.Create;
  var NewList: TStringList:= TStringList.Create;
  try
    for var L: string in OldOut do if L.StartsWith('tests/') then OldList.Add(L);
    for var L: string in NewOut do if L.StartsWith('tests/') then NewList.Add(L);
    Assert.IsTrue(OldList.Count > 100, 'the real tree enumerates runners (positive control)');
    Assert.AreEqual(OldList.Count, NewList.Count, 'runner count');
    for var I: Integer:= 0 to OldList.Count - 1 do
      Assert.AreEqual(OldList[I], NewList[I], 'runner order at ' + IntToStr(I));
  finally
    OldList.Free;
    NewList.Free;
  end;
  for var Needle: string in ['runners found under tests', 'of which UNTRACKED', 'legacy .bat tests',
    'still reached by NOTHING', 'excluded by policy', 'runners to execute', 'commit / worktree state'] do
    if Needle = 'runners to execute' then
      Assert.AreEqual(Squeeze(FindLine(OldOut, [Needle])), Squeeze(FindLine(NewOut, [Needle])), Needle)
    else
      Assert.AreEqual(FindLine(OldOut, [Needle]), FindLine(NewOut, [Needle]), Needle);
end;

procedure TParityTests.RealTreeSubset;
begin
  var OldDir: string:= TPath.Combine(FRoot, 'real-old');
  var NewDir: string:= TPath.Combine(FRoot, 'real-new');
  var OE: Integer:= RunOld(FRepo, OldDir, ['-SkipPrepare', '-Include', REAL_SUBSET]);
  var NE: Integer:= RunNew(FRepo, NewDir, ['--skip-prepare', '--include', REAL_SUBSET]);
  CompareRuns(OldDir, NewDir, OE, NE, False);
end;

initialization
  TDUnitX.RegisterTestFixture(TParityTests);

end.
