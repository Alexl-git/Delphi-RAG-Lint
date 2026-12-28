unit DLT.Dlbattery.Parts;

/// <summary>A long category as several processes: no test is lost or run twice, the long ones start first, what measures time runs alone. And the driver is
/// built only when its sources changed, through the build gate when there is one.</summary>
/// <remarks>White-box on DLT.Parts, DLB.Plan, DLB.SelfCheck and DLB.Build; the runs use the planted category hygplant, whose six tests do nothing.
/// Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>Parts, plan, own build.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryPartsTest = class
  strict private
    class function RunPlan(const pDir, pPlan: string; const pMore: array of string): TDLProcResult; static;
  public
    /// <summary>`2/5` and `2/5:test` are read; anything that is no part is refused.</summary>
    [Test] procedure PartIsReadOrRefused;
    /// <summary>Each name belongs to exactly one part, whatever its case, and no part is empty while there are names enough.</summary>
    [Test] procedure EveryNameBelongsToOnePart;
    /// <summary>A row of the plan is read; no row = whole; a row that cannot be read is an error, not "whole".</summary>
    [Test] procedure PlanIsReadOrRefused;
    /// <summary>The plan of the repository names known categories only, and none has more parts than fixtures (or tests, when it splits inside them).</summary>
    [Test] procedure PlanOfTheRepositoryFits;
    /// <summary>A category in three parts gives the results of the whole one, each once, and is complete. Control: a listed check that is gone is red, once.</summary>
    [Test] procedure PartsTogetherAreTheWhole;
    /// <summary>The queue: long before short, a category without a row in between, what runs alone after them.</summary>
    [Test] procedure LongOnesStartFirst;
    /// <summary>A wrong --part ends the tester with an error; it does not run everything or nothing.</summary>
    [Test] procedure WrongPartEndsTheTester;
    /// <summary>Changed content makes the driver stale even with an old file time; a change during the build leaves no stamp. Control: unchanged = current.</summary>
    [Test] procedure DriverIsCurrentByContent;
    /// <summary>With DL_BUILD_GATE a build goes through that script and a build inside it does not ask again; a gate that is not there is an error.</summary>
    [Test] procedure BuildGoesThroughTheGate;
    /// <summary>A log that a dying child still has open is read. Control: the plain read of the RTL fails on it.</summary>
    [Test] procedure HeldLogIsRead;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLB.Build,
  DLB.Checks,
  DLB.Discover,
  DLB.Plan,
  DLB.SelfCheck,
  DLB.Spawn,
  DLT.Parts,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  PLANT = 'hygplant';
  PLANT_TESTS = 6;
  RUN_LIMIT_MS = 300000;
  GATE_ENV = 'DL_BUILD_GATE';

class function TDLTDlbatteryPartsTest.RunPlan(const pDir, pPlan: string; const pMore: array of string): TDLProcResult;
begin
  var Plan: string:= TPath.Combine(pDir, 'plan.tsv');
  TFile.WriteAllText(Plan, pPlan, TEncoding.ASCII);
  var A: TArray<string>:= ['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--tester', TPath.GetFileNameWithoutExtension(ParamStr(0)),
    '--exe', TDLPaths.EngineExe, '--checks-dir', pDir, '--plan-file', Plan];
  for var S: string in pMore do A:= A + [S];
  Result:= RunDLBattery(A, '', RUN_LIMIT_MS);
end;

procedure TDLTDlbatteryPartsTest.HeldLogIsRead;
const
  LAST_LINE = 'last line';
begin
  var Log: string:= TPath.Combine(TDLTemp.NewTestDir('DlbParts', 'heldlog'), 'console.log');
  var Writer: TFileStream:= TFileStream.Create(Log, fmCreate or fmShareDenyNone);
  try
    var B: TBytes:= TEncoding.UTF8.GetBytes(LAST_LINE);
    Writer.WriteBuffer(B[0], Length(B));
    Assert.WillRaiseAny(
      procedure
      begin
        TFile.ReadAllLines(Log);
      end, 'control');
    Assert.AreEqual(LAST_LINE, TDLBChild.ReadLog(Log));
  finally
    Writer.Free;
  end;
  Assert.AreEqual('', TDLBChild.ReadLog(Log + '.none'), 'no file');
end;

procedure TDLTDlbatteryPartsTest.PartIsReadOrRefused;
var
  P: TDLPart;
begin
  Assert.IsTrue(TDLPart.TryParse('2/5', P));
  Assert.AreEqual('2/5', P.Text);
  Assert.IsTrue(TDLPart.TryParse('5/5:test', P) and P.ByTest);
  Assert.AreEqual('5/5:test', P.Text);
  for var Bad: string in ['', '0/5', '6/5', '1/0', '2', 'a/b', '1/2:fixture', '-1/2', '1/2 '] do Assert.IsFalse(TDLPart.TryParse(Bad, P), Bad);
end;

procedure TDLTDlbatteryPartsTest.EveryNameBelongsToOnePart;
const
  NAMES: array[0..6] of string = ('A.One', 'A.Two', 'a.one', 'B.Three', 'B.Four', 'A.TWO', 'C.Five');
  DIFFERENT = 5;
begin
  for var Count: Integer:= 1 to DIFFERENT do
  begin
    var Owners: array[0..6] of string;
    for var I: Integer:= 1 to Count do
    begin
      var P: TDLPart;
      Assert.IsTrue(TDLPart.TryParse(Format('%d/%d', [I, Count]), P));
      var D: TDLDealer:= TDLDealer.Create(P);
      try
        var Mine: Integer:= 0;
        for var N: Integer:= 0 to High(NAMES) do
          if D.Mine(NAMES[N]) then
          begin
            Owners[N]:= Owners[N] + I.ToString;
            Inc(Mine);
          end;
        Assert.IsTrue(Mine > 0, Format('part %d of %d is empty', [I, Count]));
      finally
        D.Free;
      end;
    end;
    for var N: Integer:= 0 to High(NAMES) do Assert.AreEqual(1, Owners[N].Length, Format('%s in %d parts: %s', [NAMES[N], Count, Owners[N]]));
    Assert.AreEqual(Owners[0], Owners[2], 'the case of a name does not matter');
  end;
end;

procedure TDLTDlbatteryPartsTest.PlanIsReadOrRefused;
const
  TEXT = '# category parts seconds'#13#10#13#10'long'#9'4'#9'800'#9'why'#13#10'one'#9'3 test'#9'90'#13#10'clock'#9'alone'#9'70'#13#10'bad'#9'many'#9'70'#13#10'none'#9'0'#9'70'#13#10'short'#9'2'#13#10;
begin
  var P: TDLBShardPlan:= TDLBPlan.ForCategory(TEXT, 'LONG');
  Assert.IsTrue((P.Parts = 4) and not P.ByTest and not P.Alone and (P.Seconds = 800) and (P.PartSeconds = 200), 'a plain row, the name in any case');
  P:= TDLBPlan.ForCategory(TEXT, 'one');
  Assert.IsTrue((P.Parts = 3) and P.ByTest and not P.Alone, 'inside the fixtures');
  P:= TDLBPlan.ForCategory(TEXT, 'clock');
  Assert.IsTrue((P.Parts = 1) and P.Alone and (P.Seconds = 70), 'alone');
  P:= TDLBPlan.ForCategory(TEXT, 'new');
  Assert.IsTrue((P.Parts = 1) and not P.Alone and (P.Seconds = DLB_PLAN_SECONDS), 'no row = whole');
  for var Bad: string in ['bad', 'none', 'short'] do
    Assert.WillRaise(procedure begin TDLBPlan.ForCategory(TEXT, Bad); end, EDLBPlan, Bad);
  Assert.AreEqual('long,one,clock,bad,none,short', string.Join(',', TDLBPlan.Names(TEXT)));
end;

procedure TDLTDlbatteryPartsTest.PlanOfTheRepositoryFits;
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\battery\shard-plan.tsv'));
  var Known: TArray<string>:= TDLBDiscover.Categories(TDLPaths.Repo('tests\dltester\areas'));
  var Names: TArray<string>:= TDLBPlan.Names(Text);
  Assert.IsTrue(Length(Names) > 0, 'premise: the plan has rows');
  var Bad: string:= '';
  for var N: string in Names do
  begin
    var P: TDLBShardPlan:= TDLBPlan.ForCategory(Text, N);
    var List: string:= TDLBChecks.FileOf(TDLBChecks.Dir(TDLPaths.RepoRoot), N);
    if not MatchText(N, Known) or not TFile.Exists(List) then
    begin
      Bad:= Bad + N + ': no such category; ';
      Continue;
    end;
    var Seen: string:= '|';
    var Units: Integer:= 0;
    for var C: string in TDLBChecks.Parse(TFile.ReadAllText(List, TEncoding.UTF8)) do
    begin
      var U: string:= if P.ByTest then C else C.Split(['.'])[0];
      if Seen.Contains('|' + U + '|') then Continue;
      Seen:= Seen + U + '|';  // dl:ok concat-in-loop@f28f -- REVIEWED 2026-12-28 TESTS311: the names of a few units
      Inc(Units);
    end;
    if P.Parts > Units then Bad:= Bad + Format('%s: %d parts for %d; ', [N, P.Parts, Units]);
  end;
  Assert.AreEqual('', Bad);
end;

procedure TDLTDlbatteryPartsTest.PartsTogetherAreTheWhole;
const
  PARTED = PLANT + #9'3 test'#9'60'#13#10;
  LOST = 'THygPlantTests.LostOnPurpose';
begin
  var Dir: string:= TDLTemp.NewTestDir('DlbParts', 'whole');
  var R: TDLProcResult:= RunPlan(Dir, PARTED, ['--categories', PLANT, '--update-checks']);
  Assert.AreEqual(0, R.ExitCode, 'the list is written from one process; ' + R.Both);
  R:= RunPlan(Dir, PARTED, ['--categories', PLANT]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.Contains(R.Both, Format('shard=all tests=%d pass=4 fail=0 ', [PLANT_TESTS]), 'the two planted leaks are off: skipped');
  Assert.IsFalse(R.Both.Contains('in no list'), 'complete; ' + R.Both);
  for var I: Integer:= 1 to 3 do Assert.Contains(R.Both, Format('shard=%s.%dof3 tests=2 ', [PLANT, I]));
  for var N: string in ['PlantedLeak', 'PlantedCwdLeak', 'Slow1', 'Slow2', 'Slow3', 'Slow4'] do
    Assert.AreEqual(1, Integer(TRegEx.Matches(R.StdOut, '\[(PASS|SKIP)\] THygPlantTests\.' + N + '\b').Count), N + '; ' + R.Both);
  var List: string:= TDLBChecks.FileOf(Dir, PLANT);
  TFile.WriteAllText(List, TFile.ReadAllText(List) + '@' + LOST + #13#10#9'.x'#13#10, TEncoding.ASCII);
  R:= RunPlan(Dir, PARTED, ['--categories', PLANT]);
  Assert.AreEqual(1, R.ExitCode, 'control: a lost check; ' + R.Both);
  Assert.AreEqual(1, Integer(TRegEx.Matches(R.StdOut, '\[FAIL\] ' + LOST).Count), 'named once, by the last part; ' + R.Both);
end;

procedure TDLTDlbatteryPartsTest.LongOnesStartFirst;
begin
  var R: TDLProcResult:= RunPlan(TDLTemp.NewTestDir('DlbParts', 'order'), 'fix'#9'2'#9'900'#13#10'lint'#9'alone'#9'999'#13#10'hyg'#9'1'#9'10'#13#10'misc'#9'1'#9'500'#13#10,
    ['--categories', 'hyg,lint,fix,timing,selftest,misc', '--plan-only']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  var Order: string:= '';
  for var M: TMatch in TRegEx.Matches(R.StdOut, 'PLAN shard=(\S+)') do Order:= Order + M.Groups[1].Value + ' ';  // dl:ok concat-in-loop@f68e -- REVIEWED 2026-12-28 TESTS311: the names of a few shards
  Assert.AreEqual('misc fix.1of2 fix.2of2 selftest hyg lint timing ', Order, R.Both);
  Assert.Contains(R.StdOut, '--part:2/2');
end;

procedure TDLTDlbatteryPartsTest.WrongPartEndsTheTester;
const
  EXIT_CRASH = 3;
  EXIT_EMPTY = 5;
begin
  var Dir: string:= TDLTemp.NewTestDir('DlbParts', 'wrong');
  var R: TDLProcResult:= TDLProcess.Run(ParamStr(0), ['--exitbehavior:Continue', '--include:' + PLANT, '--part:7/6'], Dir, RUN_LIMIT_MS);
  Assert.AreEqual(EXIT_CRASH, Integer(R.ExitCode), R.Both);
  Assert.Contains(R.Both, '7/6 is no part');
  R:= TDLProcess.Run(ParamStr(0), ['--exitbehavior:Continue', '--include:' + PLANT, '--part:7/7:test'], Dir, RUN_LIMIT_MS);
  Assert.AreEqual(EXIT_EMPTY, Integer(R.ExitCode), 'a part without a test is no pass; ' + R.Both);
  R:= TDLProcess.Run(ParamStr(0), ['--exitbehavior:Continue', '--include:' + PLANT, '--part:6/6:test'], Dir, RUN_LIMIT_MS);
  Assert.AreEqual(0, Integer(R.ExitCode), 'control; ' + R.Both);
end;

procedure TDLTDlbatteryPartsTest.DriverIsCurrentByContent;
begin
  var Dir: string:= TPath.Combine(TDLTemp.NewTestDir('DlbParts', 'current'), 'battery');
  TDLTemp.EnsureDir(TPath.Combine(Dir, 'Win64\Debug'));
  TDLTemp.EnsureDir(TPath.Combine(ExtractFileDir(Dir), 'common'));
  var Shared: string:= TPath.Combine(ExtractFileDir(Dir), 'common\B.pas');
  var Started: string:= TPath.Combine(Dir, 'Win64\Debug\build.start');
  var Old: TDateTime:= EncodeDate(2026, 5, 5);
  TFile.WriteAllText(TPath.Combine(Dir, 'DLBattery.dpr'), 'uses System.SysUtils, A in ''A.pas'','#13#10'  B in ''..\common\B.pas'';', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'build_dlbattery.bat'), 'rem', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'A.pas'), 'unit A;', TEncoding.ASCII);
  TFile.WriteAllText(Shared, 'unit B;', TEncoding.ASCII);
  for var F: string in TDLBSelfCheck.Sources(Dir) do TFile.SetLastWriteTimeUtc(F, Old);
  Assert.AreEqual(4, Integer(Length(TDLBSelfCheck.Sources(Dir))), 'the .dpr, the script and both units');
  TFile.WriteAllText(Started, '', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'Win64\Debug\DLBattery.exe'), 'x', TEncoding.ASCII);
  Assert.IsFalse(TDLBSelfCheck.IsCurrent(Dir), 'an exe without a stamp');
  Assert.IsTrue(TDLBSelfCheck.Stamp(Dir, Started));
  Assert.IsTrue(TDLBSelfCheck.IsCurrent(Dir), 'control: nothing changed');
  TFile.WriteAllText(Shared, 'unit B; //', TEncoding.ASCII);
  TFile.SetLastWriteTimeUtc(Shared, Old);
  Assert.IsFalse(TDLBSelfCheck.IsCurrent(Dir), 'another content with the old file time, in a shared folder');
  TFile.SetLastWriteTimeUtc(Shared, TFile.GetLastWriteTimeUtc(Started));
  Assert.IsFalse(TDLBSelfCheck.Stamp(Dir, Started), 'changed while the compiler ran');
  Assert.IsFalse(TDLBSelfCheck.IsCurrent(Dir), 'so the next call builds again');
end;

procedure TDLTDlbatteryPartsTest.BuildGoesThroughTheGate;
const
  WANTED_EXIT = 7;
begin
  Assert.AreEqual('cmd.exe|/c|x.bat', string.Join('|', TDLBBuild.CommandOf('', 'x.bat', 'C:\')), 'control: no gate');
  var Dir: string:= TDLTemp.NewTestDir('DlbParts', 'gate with space');
  Assert.WillRaise(procedure begin TDLBBuild.CommandOf(TPath.Combine(Dir, 'none.ps1'), 'x.bat', Dir); end, EDLBBuildInput, 'a gate that is not there');
  var Gate: string:= TPath.Combine(Dir, 'gate.ps1');
  TFile.WriteAllText(Gate, 'param([string]$Exe,[string]$Arguments,[string]$Dir)'#13#10'''GATE OPENED'''#13#10 +
    '$p = [Diagnostics.Process]::Start([Diagnostics.ProcessStartInfo]@{ FileName = $Exe; Arguments = $Arguments; WorkingDirectory = $Dir; UseShellExecute = $false })'#13#10 +
    '$p.WaitForExit(); exit $p.ExitCode'#13#10, TEncoding.ASCII);
  var Before: string:= GetEnvironmentVariable(GATE_ENV);
  SetEnvironmentVariable(GATE_ENV, PChar(Gate));
  try
    var S: TDLBStep:= TDLBBuild.Run(Dir, 'step', Dir, 'echo inner gate [%' + GATE_ENV + '%] & cmd /c exit ' + WANTED_EXIT.ToString);
    Assert.Contains(S.Text, 'GATE OPENED');
    Assert.Contains(S.Text, 'inner gate []', 'a build inside the build would wait for a second slot');
    Assert.Contains(S.Text, 'BUILD_EXITCODE=' + WANTED_EXIT.ToString);
    Assert.AreEqual(Gate, GetEnvironmentVariable(GATE_ENV), 'the next build asks again');
  finally
    SetEnvironmentVariable(GATE_ENV, if Before = '' then nil else PChar(Before));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryPartsTest);

end.
