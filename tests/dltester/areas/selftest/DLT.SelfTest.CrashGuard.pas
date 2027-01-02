unit DLT.SelfTest.CrashGuard;

/// <summary>Pins TDLCrashGuard (FATALGUARD25): a lint / lint-all / query run whose engine crashed (stderr
/// 'FATAL:', or --json output that is not JSON) FAILS the running test instead of reading as "no findings".</summary>
/// <remarks>Lesson TAINTGUARD26: an engine that died in lint-all (FATAL, exit 3, 0 findings) made every
/// "finding must be ABSENT" check pass vacuously. The stub engine here is a copy of cmd.exe named
/// drag-lint-stub.exe that prints FATAL on stderr and exits 3, so the guard runs on the real TDLProcess path.
/// Category selftest.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The crash guard's verdicts, pure and through a spawned stub engine.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLCrashGuardCases = class
  public
    /// <summary>CrashReason flags FATAL stderr and non-JSON --json output, and nothing healthy (positive controls included).</summary>
    [Test] procedure ReasonClassifiesRuns;
    /// <summary>With --output FILE the file is judged, not the empty stdout: JSON in it is healthy; a missing, empty or non-JSON file is a crash.</summary>
    [Test] procedure OutputFileIsJudged;
    /// <summary>A --fix run without --output prints its JSON to stdout: that is judged, and an empty one is a crash. With --output the file is.</summary>
    [Test] procedure FixRunIsJudgedOnStdOut;
    /// <summary>--help wins over --json: help text is healthy, a FATAL beside it is still a crash.</summary>
    [Test] procedure HelpTextIsNotACrash;
    /// <summary>A stub engine printing FATAL and exiting 3 fails an absence check; pAllowCrash opts out; a healthy stub passes.</summary>
    [Test] procedure StubCrashFailsTheTest;
    /// <summary>Exit code 0 without a character of output is no result, for every verb; any text, another exit code, a written --output file or a server is.</summary>
    [Test] procedure SilentRunIsNoResult;
    /// <summary>A stub engine that ends that way fails the test, waited for or started beside it; its text says what is wrong.</summary>
    [Test] procedure SilentStubFailsTheTest;
    /// <summary>An engine that runs beside the test and whose job other code closes is no clean end either.</summary>
    [Test] procedure LostJobOfAnAsyncRunIsNoCleanEnd;
    /// <summary>An engine that ends with 0xC0000005 leaves its command line, both outputs and its work folder in the store, and the run names the place; exit 3 and another program leave nothing.</summary>
    [Test] procedure AccessViolationIsKept;
    /// <summary>The same for an engine started with TDLAsyncProcess, also when nobody asks for its result.</summary>
    [Test] procedure AccessViolationIsKeptOfAnAsyncRun;
    /// <summary>A work file whose path is longer than 260 characters is kept too: lanes work in deep folders, and the nested run of a test is deeper still.</summary>
    [Test] procedure LongPathIsKept;
    /// <summary>The store holds at most its number of cases (the oldest goes), at most its share of one process, and no work file over the size limit; what was left out is named.</summary>
    [Test] procedure StoreIsLimited;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DUnitX.Exceptions,
  DLT.CrashKeep,
  DLT.Process,
  DLT.SelfTest.Harness,
  DLT.Temp,
  DLT.WorkDir;

procedure TDLCrashGuardCases.ReasonClassifiesRuns;
begin
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint-all', '--json'], 3, '', 'FATAL: ERegularExpressionError: bad'), 'FATAL on lint-all');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint', 'x.pas'], 3, '', 'note'#13#10'FATAL: EAccessViolation'), 'FATAL on a later stderr line');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['query', '--json'], 0, 'oops not json', ''), 'non-JSON --json output');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint', '--json'], 0, '', ''), 'empty --json output');
  { positive controls: the guard must not fire on healthy or out-of-scope runs }
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--json'], 1, '[]', ''), 'empty finding array is healthy');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--json'], 1, '[{"rule":"x"}]', ''), 'findings are healthy');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--bogus'], 3, '', 'FATAL: Unknown argument: --bogus'), 'usage error is not a crash');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--bogus'], 3, '', 'FATAL: EArgumentException: Unknown argument: --bogus'), 'usage error as the engine prints it');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--shared-db', 'x'], 3, '', 'FATAL: Exception: Unknown argument: --shared-db (lint-all only)'), 'option of another verb');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint', 'x.pas'], 3, '', 'FATAL: EAccessViolation: read of Unknown argument'), 'a crash that only mentions the words');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['index', 'x'], 3, '', 'FATAL: EFoo'), 'verb outside lint/lint-all/query');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', 'x.pas'], 0, 'text report', ''), 'text mode is not JSON-checked');
end;

procedure TDLCrashGuardCases.OutputFileIsJudged;
begin
  var Dir: string:= TPath.Combine(TDLWorkDir.Root, 'crashguard-' + TDLWorkDir.UniqueTag);
  TDirectory.CreateDirectory(Dir);
  try
    var Args: TArray<string>:= ['lint-all', '--json', '--output', 'out.json'];
    Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 1, '', '', Dir), 'no file written');
    TFile.WriteAllText(TPath.Combine(Dir, 'out.json'), '');
    Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 1, '', '', Dir), 'empty file');
    TFile.WriteAllText(TPath.Combine(Dir, 'out.json'), 'half a rep');
    Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 1, '', '', Dir), 'non-JSON file');
    TFile.WriteAllText(TPath.Combine(Dir, 'out.json'), '[]');
    Assert.AreEqual('', TDLCrashGuard.CrashReason(Args, 1, '', '', Dir), 'JSON in the file is healthy');
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

procedure TDLCrashGuardCases.FixRunIsJudgedOnStdOut;
begin
  var Args: TArray<string>:= ['lint-all', '--fix', '--json'];
  Assert.AreEqual('', TDLCrashGuard.CrashReason(Args, 0, '[]', '', TDLWorkDir.Root), 'JSON on stdout is healthy');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args + ['--output', 'never-written.txt'], 0, '[]', '', TDLWorkDir.Root), 'with --output the file counts (2.8)');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 0, '', '', TDLWorkDir.Root), 'empty stdout is a crash');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 0, 'half a rep', '', TDLWorkDir.Root), 'non-JSON stdout is a crash');
end;

procedure TDLCrashGuardCases.HelpTextIsNotACrash;
begin
  var Args: TArray<string>:= ['lint', '--json', '--help'];
  Assert.AreEqual('', TDLCrashGuard.CrashReason(Args, 0, 'drag-lint - usage', '', TDLWorkDir.Root), 'help text is healthy');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 3, '', 'FATAL: EAccessViolation', TDLWorkDir.Root), 'a FATAL is a crash with --help too');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint', '--json'], 0, 'drag-lint - usage', '', TDLWorkDir.Root), 'control: the same text without --help');
end;

procedure TDLCrashGuardCases.StubCrashFailsTheTest;
begin
  var Dir: string:= TPath.Combine(TDLWorkDir.Root, 'crashguard-' + TDLWorkDir.UniqueTag);
  TDirectory.CreateDirectory(Dir);
  try
    var Stub: string:= TPath.Combine(Dir, 'drag-lint-stub.exe');
    TFile.Copy(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\cmd.exe'), Stub);
    { cmd runs: /c lint & echo FATAL: ERegularExpressionError 1>&2 & exit 3 }
    var Crash: TArray<string>:= ['/c', 'lint', '&', 'echo', 'FATAL:', 'ERegularExpressionError', '1>&2', '&', 'exit', '3'];
    { the vacuous-absence scenario: without the guard this "no finding" check would pass }
    Assert.WillRaise(
      procedure
      begin
        var R: TDLProcResult:= TDLProcess.Run(Stub, Crash, Dir, 60000);
        Assert.AreEqual(0, Pos('rule-x', R.StdOut), 'finding rule-x must be ABSENT');
      end, ETestFailure, 'the crashed stub must fail the test');
    { opt-in: a test whose subject is the crash sees the raw result }
    var Raw: TDLProcResult:= TDLProcess.Run(Stub, Crash, Dir, 60000, True);
    Assert.AreEqual(3, Raw.ExitCode, 'allowed crash: exit 3 comes back');
    Assert.IsTrue(Raw.StdErr.Contains('FATAL:'), 'allowed crash: stderr comes back');
    { positive control: a healthy stub run passes the guard }
    var Ok: TDLProcResult:= TDLProcess.Run(Stub, ['/c', 'lint', '&', 'echo', '[]', '&', 'exit', '0'], Dir, 60000);
    Assert.AreEqual(0, Ok.ExitCode, 'healthy stub exit 0');
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

procedure TDLCrashGuardCases.SilentRunIsNoResult;
begin
  var Dir: string:= TDLWorkDir.New('silent');
  for var Verb: string in ['index', 'lint', 'lint-all', 'query', 'sql'] do
    Assert.Contains(TDLCrashGuard.CrashReason([Verb, '--quiet'], 0, '', ' '#13#10, Dir), 'ended from outside', Verb);
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['index', 'x'], 0, '', 'files=1', Dir), 'a message is enough');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['index', 'x'], 0, 'done', '', Dir), 'control: output');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['index', 'x'], 1, '', '', Dir), 'another exit code speaks for itself');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lsp', '--db', 'x'], 0, '', '', Dir), 'a server answers on request');
  for var Rows: string in ['dump-call-edges', 'resolve-dbs', 'doc-drift', 'menu-tree', 'migrate-dbs', 'usages'] do
    Assert.AreEqual('', TDLCrashGuard.CrashReason([Rows, '--db', 'x'], 0, '', '', Dir), 'nothing to list is no fault: ' + Rows);
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint', '--output', 'o.txt'], 0, '', '', Dir), 'the file was not written');
  TFile.WriteAllText(TPath.Combine(Dir, 'o.txt'), 'x');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--output', 'o.txt'], 0, '', '', Dir), 'the file was written');
end;

{ A folder of the run with a stub engine, a file in it and a store of its own. }
function StubFolder: string;
begin
  Result:= TDLWorkDir.New('crashkeep');
  TFile.Copy(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\cmd.exe'), TPath.Combine(Result, 'drag-lint-stub.exe'));
  TFile.WriteAllText(TPath.Combine(Result, 'input.pas'), 'unit input;');
  SetEnvironmentVariable('DL_CRASH_KEEP', PChar(Result + '-store'));
end;

{ Ends the use of StubFolder; pSaved = the variable as it was. }
procedure DropStub(const pDir, pSaved: string);
begin
  SetEnvironmentVariable('DL_CRASH_KEEP', if pSaved = '' then nil else PChar(pSaved));
  TDLWorkDir.Drop(pDir);
  TDLWorkDir.Drop(pDir + '-store');
end;

function CasesIn(const pStore: string): TArray<string>;
begin
  Result:= if TDirectory.Exists(pStore) then TDirectory.GetDirectories(pStore) else nil;
end;

const
  AV_EXIT = '-1073741819';

procedure CheckKept(const pDir: string);
begin
  var Cases: TArray<string>:= CasesIn(pDir + '-store');
  Assert.AreEqual(1, Integer(Length(Cases)), 'one case kept');
  var Info: string:= TFile.ReadAllText(TPath.Combine(Cases[0], 'run.txt'));
  Assert.Contains(Info, 'marker-of-this-run', 'the command line');
  Assert.Contains(Info, '0xC0000005', 'the exit code');
  Assert.Contains(Info, 'TDLCrashGuardCases', 'the test');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Cases[0], 'stdout.txt')), 'marker-of-this-run', 'stdout');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Cases[0], 'stderr.txt')), 'second-marker', 'stderr');
  Assert.AreEqual('unit input;', TFile.ReadAllText(TDLTemp.LongPath(TPath.Combine(Cases[0], 'work\' + ExtractFileName(pDir) + '\input.pas'))), 'the work folder');
end;

procedure TDLCrashGuardCases.AccessViolationIsKept;
begin
  var Saved: string:= GetEnvironmentVariable('DL_CRASH_KEEP');
  var Dir: string:= StubFolder;
  try
    var Stub: string:= TPath.Combine(Dir, 'drag-lint-stub.exe');
    var R: TDLProcResult:= TDLProcess.Run(Stub, ['/c', 'exit', '3'], Dir);
    Assert.AreEqual(3, R.ExitCode, 'control: another code comes back');
    Assert.AreEqual('', R.StdErr, 'control: nothing is said about it');
    TFile.Copy(Stub, TPath.Combine(Dir, 'other.exe'));
    R:= TDLProcess.Run(TPath.Combine(Dir, 'other.exe'), ['/c', 'exit', AV_EXIT], Dir);
    Assert.AreEqual(StrToInt(AV_EXIT), R.ExitCode, 'control: another program with that code');
    Assert.AreEqual(0, Integer(Length(CasesIn(Dir + '-store'))), 'neither is kept');
    R:= TDLProcess.Run(Stub, ['/c', 'echo', 'marker-of-this-run', '&', 'echo', 'second-marker', '1>&2', '&', 'exit', AV_EXIT], Dir);
    Assert.AreEqual(StrToInt(AV_EXIT), R.ExitCode, 'the exit code is not changed');
    Assert.Contains(R.StdErr, Dir + '-store', 'the run names the place');
    CheckKept(Dir);
  finally
    DropStub(Dir, Saved);
  end;
end;

procedure TDLCrashGuardCases.LongPathIsKept;
const
  PART = 50;
  DEEP_TEXT = 'unit deep;';
begin
  var Saved: string:= GetEnvironmentVariable('DL_CRASH_KEEP');
  var Dir: string:= StubFolder;
  try
    var Below: string:= '\' + StringOfChar('a', PART) + '\' + StringOfChar('b', PART) + '\' + StringOfChar('c', PART) + '\' + StringOfChar('d', PART) + '\' + StringOfChar('e', PART);
    Win32Check(ForceDirectories(TDLTemp.LongPath(Dir + Below)));
    TFile.WriteAllText(TDLTemp.LongPath(Dir + Below + '\deep.pas'), DEEP_TEXT);
    Assert.IsTrue(Length(Dir + Below) > MAX_PATH, 'premise: a long path');
    TDLProcess.Run(TPath.Combine(Dir, 'drag-lint-stub.exe'), ['/c', 'echo', 'marker-of-this-run', '&', 'echo', 'second-marker', '1>&2', '&', 'exit', AV_EXIT], Dir);
    CheckKept(Dir);
    var Kept: string:= TDLTemp.LongPath(CasesIn(Dir + '-store')[0] + '\work\' + ExtractFileName(Dir) + Below + '\deep.pas');
    Assert.IsTrue(FileExists(Kept), 'the deep file is kept: ' + Kept);
    Assert.AreEqual(DEEP_TEXT, TFile.ReadAllText(Kept));
  finally
    DropStub(Dir, Saved);
  end;
end;

procedure TDLCrashGuardCases.SilentStubFailsTheTest;
const
  SILENT: array[0..3] of string = ('lint-all', '/c', 'exit', '0');
begin
  var Saved: string:= GetEnvironmentVariable('DL_CRASH_KEEP');
  var Dir: string:= StubFolder;
  try
    var Stub: string:= TPath.Combine(Dir, 'drag-lint-stub.exe');
    Assert.WillRaiseWithMessageRegex(
      procedure
      begin
        TDLProcess.Run(Stub, SILENT, Dir);
      end, ETestFailure, 'WITHOUT OUTPUT.*exit code 0 but not one character');
    var P: TDLAsyncProcess:= TDLAsyncProcess.Start(Stub, SILENT, Dir);
    try
      Assert.IsTrue(P.WaitFor(60000), 'the stub ends');
      Assert.WillRaiseWithMessageRegex(
        procedure
        begin
          P.Outcome;
        end, EDLLostChild, 'exit code 0 but not one character');
    finally
      P.Free;
    end;
    Assert.AreEqual(0, TDLProcess.Run(Stub, ['lint-all', '/c', 'echo', 'done'], Dir).ExitCode, 'control: one word of output');
    Assert.AreEqual(0, TDLProcess.Run(Stub, ['migrate-dbs', '/c', 'exit', '0'], Dir).ExitCode, 'control: a verb that prints rows only');
  finally
    DropStub(Dir, Saved);
  end;
end;

procedure TDLCrashGuardCases.LostJobOfAnAsyncRunIsNoCleanEnd;
begin
  var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', 'echo x & ping -n 30 127.0.0.1 >NUL']);
  try
    Assert.IsTrue(P.Running, 'control: it runs');
    TDLHarnessSelfTest.CloseTheJob;
    Assert.IsTrue(P.WaitFor(20000), 'Windows ended it');
    Assert.WillRaiseWithMessageRegex(
      procedure
      begin
        P.Outcome;
      end, EDLLostChild, 'was closed during the run');
  finally
    P.Free;
  end;
end;

procedure TDLCrashGuardCases.AccessViolationIsKeptOfAnAsyncRun;
begin
  var Saved: string:= GetEnvironmentVariable('DL_CRASH_KEEP');
  var Dir: string:= StubFolder;
  try
    var P: TDLAsyncProcess:= TDLAsyncProcess.Start(TPath.Combine(Dir, 'drag-lint-stub.exe'),
      ['/c', 'echo', 'marker-of-this-run', '&', 'echo', 'second-marker', '1>&2', '&', 'exit', AV_EXIT], Dir);
    try
      Assert.IsTrue(P.WaitFor(60000), 'the stub ends');
    finally
      P.Free;
    end;
    CheckKept(Dir);
  finally
    DropStub(Dir, Saved);
  end;
end;

procedure TDLCrashGuardCases.StoreIsLimited;
const
  OLD_CASE = 'av-20000101-000000-000-p0-00000000';
begin
  var Dir: string:= TDLWorkDir.New('crashkeep');
  var Store: string:= Dir + '-store';
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'small.txt'), 'small');
    TFile.WriteAllText(TPath.Combine(Dir, 'large.txt'), StringOfChar('x', 5000));
    TDirectory.CreateDirectory(TPath.Combine(Store, OLD_CASE));
    TDirectory.CreateDirectory(TPath.Combine(Store, 'not-a-case'));
    var Limits: TDLCrashLimits;
    Limits.Cases:= 2;
    Limits.PerRun:= 3;
    Limits.Bytes:= 1000;
    var One: TDLCrashCase:= Default(TDLCrashCase);
    One.Exe:= 'drag-lint.exe';
    One.WorkDir:= Dir;
    var First: string:= TDLCrashKeep.SaveTo(Store, One, Limits);
    Assert.IsTrue(TDirectory.Exists(TPath.Combine(Store, OLD_CASE)), 'two cases fit');
    var Work: string:= TPath.Combine(TPath.Combine(First, 'work'), ExtractFileName(Dir));
    Assert.IsTrue(TFile.Exists(TPath.Combine(Work, 'small.txt')), 'a small file is kept');
    Assert.IsFalse(TFile.Exists(TPath.Combine(Work, 'large.txt')), 'a file over the limit is not');
    Assert.Contains(TFile.ReadAllText(TPath.Combine(First, 'run.txt')), 'large.txt (5000 bytes)', 'and it is named');
    Sleep(2); { the name holds milliseconds }
    var Second: string:= TDLCrashKeep.SaveTo(Store, One, Limits);
    Assert.IsFalse(TDirectory.Exists(TPath.Combine(Store, OLD_CASE)), 'the oldest case makes room');
    Assert.IsTrue(TDirectory.Exists(First) and TDirectory.Exists(Second), 'the two newest stay');
    Assert.IsTrue(TDirectory.Exists(TPath.Combine(Store, 'not-a-case')), 'another folder is never deleted');
    Limits.PerRun:= 2;
    Assert.AreEqual('', TDLCrashKeep.SaveTo(Store, One, Limits), 'the share of one process');
    Assert.IsTrue(TDirectory.Exists(First), 'and nothing was pushed out for it');
  finally
    TDLWorkDir.Drop(Dir);
    TDLWorkDir.Drop(Store);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrashGuardCases);

end.
