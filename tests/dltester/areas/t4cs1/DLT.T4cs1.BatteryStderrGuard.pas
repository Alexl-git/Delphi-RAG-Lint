unit DLT.T4cs1.BatteryStderrGuard;

/// <summary>Twin of run_battery_stderr_guard.ps1: the battery runner must not EXECUTE GARBAGE. A `-List` probe of tests\run_battery.ps1 must exit 0 and write NOTHING to stderr (in particular no CommandNotFoundException, the signature of the 2026-09-09 backslash collapse) and must have executed the rules-sync region ("rule catalogue" in its output); the positive control is a really corrupt script run the same way: it dirties stderr, still exits 0 and runs the lines after it, and a PARSE check would not have caught it (valid PowerShell).</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner's Check names). Probes run in pwsh children with $ErrorView = NormalView; stdout and stderr are the two captured streams of TDLProcess; the parse check runs in a pwsh child using the PowerShell parser. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_battery_stderr_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatteryStderrGuardTest = class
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
    procedure T1StderrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4cs1.Common;

const
  ID_EXISTS = 'the battery runner exists';
  ID_EXIT0 = 'the -List probe exits 0';
  ID_NO_STDERR = 'the -List probe writes NOTHING to stderr';
  ID_NO_UNREC = '  ...and in particular executes no unrecognized command';
  ID_EXECUTED = 'the probe actually EXECUTED the region that was corrupt';
  ID_CORRUPT_DIRTY = 'the corrupt probe DOES dirty stderr';
  ID_CORRUPT_EXIT0 = '  ...while still EXITING 0 and running the lines after it';
  ID_PARSE = 'a PARSE check would NOT have caught it';
  NOT_RECOGNIZED = 'CommandNotFoundException';
  EXCERPT_LEN = 200;

/// <summary>Runs a script in a pwsh child exactly as the runner does: $ErrorView = NormalView, & script, exit $LASTEXITCODE.</summary>
function Probe(pFx: TC4Fx; const pScript, pArgs, pCwd: string): TDLProcResult;
begin
  var Cmd: string:= '$ErrorView = ''NormalView''; & ''' + pScript + '''' + pArgs + '; exit $LASTEXITCODE';
  Result:= TT4cs1.Pwsh(pFx, ['-Command', Cmd], pCwd);
end;

procedure TDLT4cs1BatteryStderrGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1stderr');
  try
    var Battery: string:= TDLPaths.Repo('tests\run_battery.ps1');
    FRec.Add(ID_EXISTS, TFile.Exists(Battery), Battery);
    if not TFile.Exists(Battery) then
      Exit;  // the runner stops here: every later check never ran
    var L: TDLProcResult:= Probe(Fx, Battery, ' -List', TDLPaths.RepoRoot);
    FRec.Add(ID_EXIT0, L.ExitCode = 0, 'exit=' + IntToStr(L.ExitCode));
    FRec.Add(ID_NO_STDERR, L.StdErr = '', 'stderr=' + IntToStr(Length(L.StdErr)) + ' char(s) ' + Copy(L.StdErr, 1, EXCERPT_LEN));
    FRec.Add(ID_NO_UNREC, not L.StdErr.Contains(NOT_RECOGNIZED), 'the exact signature the 2026-09-09 collapse produced');
    FRec.Add(ID_EXECUTED, TT4cs1.Rx(L.StdOut, 'rule catalogue'), 'the collapse sat in the rules-sync block that -List still executes');
    var Corrupt: string:= Fx.P('corrupt_probe.ps1');
    TFile.WriteAllText(Corrupt, 'Write-Host ''before the corrupt line'''#13#10
      + '# The next line is the 2026-09-09 collapse, reproduced verbatim: a comment'#13#10
      + '# whose backslashes were eaten, leaving a command invocation behind.'#13#10
      + 'ules and srccliWin64Release'#13#10
      + 'Write-Host ''after the corrupt line'''#13#10, TEncoding.ASCII);
    var C: TDLProcResult:= Probe(Fx, Corrupt, '', Fx.Work);
    FRec.Add(ID_CORRUPT_DIRTY, (C.StdErr <> '') and C.StdErr.Contains(NOT_RECOGNIZED), 'the capture or the pattern is broken');
    FRec.Add(ID_CORRUPT_EXIT0, (C.ExitCode = 0) and C.StdOut.Contains('after the corrupt line'), 'exit=' + IntToStr(C.ExitCode));
    var PCmd: string:= '$t = $null; $e = $null; [void][System.Management.Automation.Language.Parser]::ParseFile(''' + Corrupt
      + ''', [ref]$t, [ref]$e); ''PARSEERRORS='' + @($e).Count';
    var P: string:= TT4cs1.Pwsh(Fx, ['-Command', PCmd]).StdOut;
    FRec.Add(ID_PARSE, TT4cs1.Rx(P, 'PARSEERRORS=0\s*$'), 'valid PowerShell, so static parsing cannot replace running it: ' + Trim(P));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1BatteryStderrGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatteryStderrGuardTest.T1StderrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StderrCheck', [ID_EXISTS, ID_EXIT0, ID_NO_STDERR, ID_NO_UNREC, ID_EXECUTED, ID_CORRUPT_DIRTY, ID_CORRUPT_EXIT0, ID_PARSE]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryStderrGuardTest);

end.
