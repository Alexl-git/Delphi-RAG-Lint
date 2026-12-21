unit DLT.V220lintdirhb.Heartbeat;

/// <summary>2.2 LINTDIRHB: `lint &lt;dir&gt;` writes a progress line to STDERR at most once per interval
/// (10 s by default; env DRAGLINT_LINT_HEARTBEAT_SECS overrides it, 0 = one line per file) in the pinned
/// shape `lint: &lt;done&gt;/&lt;total&gt; files (&lt;pct&gt;%), current: &lt;file&gt;`.</summary>
/// <remarks>Fixture: a directory of three tests\lint copies. Controls: a single-file run and a default-interval
/// run of the three files print no heartbeat; stdout stays free of heartbeat text. Category v220lintdirhb.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Directory lint heartbeat (LINTDIRHB).</summary>
  [TestFixture]
  [Category('v220lintdirhb')]
  TDLV220lintdirhbHeartbeatTest = class
  strict private
    FDir: string;
    FBeat: string;
    FBeatOut: string;
    FQuiet: string;
    FSingle: string;
  public
    /// <summary>Stages the folder and runs the engine three times.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>RED on 2.1: interval 0 prints one line per file, `lint: 0/3 files (0%), current: ...`.</summary>
    [Test] procedure PrintsOneLinePerFileAtIntervalZero;
    /// <summary>The last line names file 2 of 3 with the integer percentage 66.</summary>
    [Test] procedure ProgressCountsAndPercentArePinned;
    /// <summary>The heartbeat never reaches stdout.</summary>
    [Test] procedure HeartbeatIsStderrOnly;
    /// <summary>CONTROL: a default 10 s interval prints nothing for a run that finishes sooner.</summary>
    [Test] procedure DefaultIntervalIsQuietOnAShortRun;
    /// <summary>CONTROL: a single-file run prints no heartbeat even at interval 0.</summary>
    [Test] procedure SingleFileRunHasNoHeartbeat;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T3s1.Common;

const
  Names: array[0..2] of string = ('raise-in-destructor', 'try-except-swallowed', 'weak-hash-for-secret');
  ENV_NAME = 'DRAGLINT_LINT_HEARTBEAT_SECS';

function BeatLines(const pErr: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pErr.Split([#10]) do
    if L.Trim.StartsWith('lint: ') then
      Result:= Result + [L.Trim];
end;

procedure TDLV220lintdirhbHeartbeatTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220lintdirhb');
  for var N: string in Names do
    TFile.Copy(TDLPaths.Repo('tests\lint\' + N + '.pas'), TPath.Combine(FDir, N + '.pas'), True);
  SetEnvironmentVariable(ENV_NAME, '0');
  try
    var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint', FDir, '--json'], FDir);
    FBeat:= R.StdErr;
    FBeatOut:= R.StdOut;
    FSingle:= TDLProcess.Run(TT3.Exe, ['lint', TPath.Combine(FDir, Names[0] + '.pas'), '--json'], FDir).StdErr;
  finally
    SetEnvironmentVariable(ENV_NAME, nil);
  end;
  FQuiet:= TDLProcess.Run(TT3.Exe, ['lint', FDir, '--json'], FDir).StdErr;
end;

procedure TDLV220lintdirhbHeartbeatTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV220lintdirhbHeartbeatTest.PrintsOneLinePerFileAtIntervalZero;
begin
  var B: TArray<string>:= BeatLines(FBeat);
  Assert.IsTrue(Length(B) = 3, FBeat);
  Assert.IsTrue(TRegEx.IsMatch(B[0], '^lint: 0/3 files \(0%\), current: .+\.pas$'), B[0]);
end;

procedure TDLV220lintdirhbHeartbeatTest.ProgressCountsAndPercentArePinned;
begin
  var B: TArray<string>:= BeatLines(FBeat);
  Assert.IsTrue((Length(B) = 3) and TRegEx.IsMatch(B[2], '^lint: 2/3 files \(66%\), current: .+\.pas$'), FBeat);
end;

procedure TDLV220lintdirhbHeartbeatTest.HeartbeatIsStderrOnly;
begin
  Assert.IsTrue((FBeatOut <> '') and not FBeatOut.Contains('files ('), FBeatOut);
end;

procedure TDLV220lintdirhbHeartbeatTest.DefaultIntervalIsQuietOnAShortRun;
begin
  Assert.IsTrue(Length(BeatLines(FQuiet)) = 0, FQuiet);
end;

procedure TDLV220lintdirhbHeartbeatTest.SingleFileRunHasNoHeartbeat;
begin
  Assert.IsTrue(Length(BeatLines(FSingle)) = 0, FSingle);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220lintdirhbHeartbeatTest);

end.
