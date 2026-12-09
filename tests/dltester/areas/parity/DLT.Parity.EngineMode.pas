unit DLT.Parity.EngineMode;

/// <summary>Pins the GATE-B harness changes behind parity rule P4 (DTEST-PARITY PLAN.md 2.4):
/// DLT.Engine exe mode (DLTESTER_ENGINE_MODE=exe), the DLT.Process spawn counter, the DLT.Engine
/// in-process counter and the two results.tsv columns they feed.</summary>
/// <remarks>Replaces no PowerShell runner (gate tooling, GATE-B 1.68). Category parity.
/// Every test sets DLTESTER_ENGINE_MODE itself and restores it, so the fixture behaves the same in an
/// in-process and in an exe-mode run. The exe-mode tests need an engine exe (TDLPaths.EngineExe:
/// DLTESTER_ENGINE_EXE, else the tree's build) and FAIL without one, never pass vacuously.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Exe mode, counters and results columns.</summary>
  [TestFixture]
  [Category('parity')]
  TParityEngineModeTests = class
  public
    /// <summary>Each child started through TDLProcess adds exactly one to SpawnCount.</summary>
    [Test] procedure SpawnCountCountsEachChild;
    /// <summary>An in-process Run adds one to InProcCount and nothing to SpawnCount.</summary>
    [Test] procedure InProcRunIsCounted;
    /// <summary>In exe mode Run spawns the engine once, runs nothing in-process and returns its output.</summary>
    [Test] procedure ExeModeSpawnsTheEngine;
    /// <summary>Both modes give the same exit code for the same failing command, in the same work dir.</summary>
    [Test] procedure ExeModeMatchesInProcExitCode;
    /// <summary>Exe mode keeps the in-process argument and work-dir contract (same exceptions).</summary>
    [Test] procedure ExeModeKeepsTheArgumentContract;
    /// <summary>Mode reads '', inproc and exe in any case; any other value raises EDLEngineMode.</summary>
    [Test] procedure ModeParsesAndRejectsTypos;
    /// <summary>The 10-column line: columns 9 and 10 are engine_spawns and engine_inproc.</summary>
    [Test] procedure ResultsLineHasCounterColumns;
    /// <summary>TestLine with counters writes 10 columns; RUN-START with a mode ends `engine=&lt;mode&gt;`.</summary>
    [Test] procedure ResultsWriterWritesCountersAndMode;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Engine,
  DLT.Process,
  DLT.Paths,
  DLT.Temp,
  DLT.Results;

const
  MODE_VAR = 'DLTESTER_ENGINE_MODE';
  COLS_WITH_COUNTERS = 10;
  COL_SPAWNS = 8;
  COL_INPROC = 9;
  COL_MSG = 7;
  SOME_SPAWNS = 3;
  SOME_INPROC = 2;
  CHILD_EXIT = 3;

type
  TProcRef = reference to procedure;

{ Runs pBody with DLTESTER_ENGINE_MODE = pValue ('' = unset) and restores the old value. }
procedure WithMode(const pValue: string; const pBody: TProcRef);
begin
  var Old: string:= GetEnvironmentVariable(MODE_VAR);
  var HadOld: Boolean:= Old <> '';
  if pValue = '' then SetEnvironmentVariable(MODE_VAR, nil) else SetEnvironmentVariable(MODE_VAR, PChar(pValue));
  try
    pBody();
  finally
    if HadOld then SetEnvironmentVariable(MODE_VAR, PChar(Old)) else SetEnvironmentVariable(MODE_VAR, nil);
  end;
end;

procedure RequireEngineExe;
begin
  if TDLPaths.EngineExe = '' then
    Assert.Fail('no engine exe: set DLTESTER_ENGINE_EXE or build src\cli (an exe-mode test never passes without one)');
end;

procedure TParityEngineModeTests.SpawnCountCountsEachChild;
begin
  var Before: Int64:= TDLProcess.SpawnCount;
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', 'exit', IntToStr(CHILD_EXIT)]);
  Assert.AreEqual(CHILD_EXIT, R.ExitCode, 'the child ran');
  Assert.AreEqual(Int64(1), TDLProcess.SpawnCount - Before, 'one child, one count');
  R:= TDLProcess.Run('cmd.exe', ['/c', 'exit', '0']);
  Assert.AreEqual(0, R.ExitCode, 'the second child ran');
  Assert.AreEqual(Int64(2), TDLProcess.SpawnCount - Before, 'a second child, a second count');
end;

procedure TParityEngineModeTests.InProcRunIsCounted;
begin
  WithMode('inproc',
    procedure
    begin
      var S0: Int64:= TDLProcess.SpawnCount;
      var I0: Int64:= TDLEngine.InProcCount;
      var R: TDLRunResult:= TDLEngine.Run(['--version']);
      Assert.AreEqual(0, R.ExitCode, R.Both);
      Assert.AreEqual(Int64(1), TDLEngine.InProcCount - I0, 'one in-process run');
      Assert.AreEqual(Int64(0), TDLProcess.SpawnCount - S0, 'no child');
    end);
end;

procedure TParityEngineModeTests.ExeModeSpawnsTheEngine;
begin
  RequireEngineExe;
  WithMode('exe',
    procedure
    begin
      var S0: Int64:= TDLProcess.SpawnCount;
      var I0: Int64:= TDLEngine.InProcCount;
      var R: TDLRunResult:= TDLEngine.Run(['--version'], TDLTemp.NewTestDir('EngineMode', 'ver'));
      Assert.AreEqual(0, R.ExitCode, R.Both);
      Assert.Contains(R.StdOut, 'drag-lint', 'the child''s stdout came back');
      Assert.AreEqual('', R.Escaped, 'no timeout');
      Assert.AreEqual(Int64(1), TDLProcess.SpawnCount - S0, 'one engine spawn');
      Assert.AreEqual(Int64(0), TDLEngine.InProcCount - I0, 'nothing in-process');
    end);
end;

procedure TParityEngineModeTests.ExeModeMatchesInProcExitCode;
begin
  RequireEngineExe;
  var Dir: string:= TDLTemp.NewTestDir('EngineMode', 'same');
  var InProc, Exe: TDLRunResult;
  WithMode('inproc', procedure begin InProc:= TDLEngine.Run(['no-such-verb-gateb'], Dir); end);
  WithMode('exe', procedure begin Exe:= TDLEngine.Run(['no-such-verb-gateb'], Dir); end);
  Assert.AreNotEqual(0, InProc.ExitCode, 'positive control: an unknown verb fails in-process: ' + InProc.Both);
  Assert.AreEqual(InProc.ExitCode, Exe.ExitCode, 'same exit code; exe said: ' + Exe.Both);
  Assert.IsTrue(Exe.Both.Contains('no-such-verb-gateb'), 'the child named the verb: ' + Exe.Both);
end;

procedure TParityEngineModeTests.ExeModeKeepsTheArgumentContract;
begin
  WithMode('exe',
    procedure
    begin
      Assert.WillRaise(procedure begin TDLEngine.Run(['a"b']); end, EArgumentException, 'a double quote');
      Assert.WillRaise(procedure begin TDLEngine.Run(['']); end, EArgumentException, 'an empty argument');
      Assert.WillRaise(procedure begin TDLEngine.Run(['--version'], 'C:\no\such\gateb\dir'); end,  // dl:ok hardcoded-absolute-path@863a -- REVIEWED 2026-12-08 GATE-B: a path that must NOT exist, to pin the missing-work-dir exception
        EDirectoryNotFoundException, 'a missing work dir');
    end);
end;

procedure TParityEngineModeTests.ModeParsesAndRejectsTypos;
begin
  WithMode('', procedure begin Assert.AreEqual('inproc', TDLEngine.ModeText, 'unset'); end);
  WithMode('InProc', procedure begin Assert.AreEqual('inproc', TDLEngine.ModeText, 'inproc'); end);
  WithMode('EXE', procedure begin Assert.IsTrue(TDLEngine.Mode = emExe, 'EXE'); end);
  WithMode('exee',
    procedure
    begin
      Assert.WillRaise(procedure begin TDLEngine.Mode; end, EDLEngineMode, 'Mode on a typo');
      Assert.WillRaise(procedure begin TDLEngine.Run(['--version']); end, EDLEngineMode, 'Run on a typo');
    end);
end;

procedure TParityEngineModeTests.ResultsLineHasCounterColumns;
begin
  var L: string:= TDLResultsWriter.FormatLine(Now, 'run1', 'DLTester1.exe', 'parity', 'U.TFix.T', 'PASS', 1, 'm',
    SOME_SPAWNS, SOME_INPROC);
  var C: TArray<string>:= L.Split([#9]);
  Assert.AreEqual(COLS_WITH_COUNTERS, Integer(Length(C)), L);
  Assert.AreEqual('m', C[COL_MSG], 'message stays column 8');
  Assert.AreEqual(IntToStr(SOME_SPAWNS), C[COL_SPAWNS], 'engine_spawns');
  Assert.AreEqual(IntToStr(SOME_INPROC), C[COL_INPROC], 'engine_inproc');
end;

procedure TParityEngineModeTests.ResultsWriterWritesCountersAndMode;
begin
  var P: string:= TPath.Combine(TDLTemp.NewTestDir('EngineMode', 'results'), 'results.tsv');
  var W: TDLResultsWriter:= TDLResultsWriter.Create(P, 'run1', 'T.exe');
  try
    W.RunStart(1, 'exe');
    W.TestLine('parity', 'U.TFix.T', doPass, 1, '', SOME_SPAWNS, SOME_INPROC);
  finally
    W.Free;
  end;
  var Lines: TArray<string>:= TFile.ReadAllLines(P);
  Assert.AreEqual(2, Integer(Length(Lines)), 'start + 1');
  Assert.EndsWith('engine=exe', Lines[0].Split([#9])[COL_MSG], 'RUN-START names the mode');
  var C: TArray<string>:= Lines[1].Split([#9]);
  Assert.AreEqual(COLS_WITH_COUNTERS, Integer(Length(C)), Lines[1]);
  Assert.AreEqual(IntToStr(SOME_INPROC), C[COL_INPROC]);
end;

initialization
  TDUnitX.RegisterTestFixture(TParityEngineModeTests);

end.
