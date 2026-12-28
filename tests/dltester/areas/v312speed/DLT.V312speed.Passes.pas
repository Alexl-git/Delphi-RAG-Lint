unit DLT.V312speed.Passes;

/// <summary>lint-all --jobs hands every long project-wide pass to a scan process (2.12).</summary>
/// <remarks>A real engine process on a small project. The control for each report is the run with one process: the same bytes.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>Some units with a clone, an interface cycle, undocumented routines and a large class.</summary>
  [TestFixture]
  [Category('v312speed')]
  TDLTV312PassesTest = class
  strict private
    FWork: string;
    function Path(const pName: string): string;
    function Lint(const pMore: TArray<string>): TDLRunResult;
    function Same(const pMore: TArray<string>): TDLRunResult;
  public
    /// <summary>Writes the units and indexes them.</summary>
    [SetupFixture] procedure Setup;
    /// <summary>Deletes the work folder.</summary>
    [TearDownFixture] procedure TearDown;
    /// <summary>The timer fact of --jobs 3 names the seven passes, and the report is the one of --jobs 1 byte for byte.</summary>
    [Test]
    procedure ParentPassesComeFromScanProcesses;
    /// <summary>Each of the five passes that moved in 2.12 finds something here, so the comparison is about something.</summary>
    [Test]
    procedure EachMovedPassFindsSomething;
    /// <summary>A pass that raises in the first scan process is done by the run itself: the same report.</summary>
    [Test]
    procedure APassThatFailsIsDoneByTheParent;
    /// <summary>The memory limit of the scan processes counts the passes beside the processes.</summary>
    [Test]
    procedure MemoryLimitCountsThePasses;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.WorkDir;

const
  UNITS   = 6;
  DB      = 'p.sqlite';
  JOBS    = '3';
  FAULT   = 'DRAGLINT_TEST_LINT_SCAN_FAULT';
  LIMIT   = 'DRAGLINT_TEST_LINT_SCAN_MB';
  FREE_MB = 'DRAGLINT_TEST_AVAIL_PHYS_MB'; { fixed for each run here: with little free memory fewer processes would start }
  PASSES  = 'project-rules, v151 project checks, class-metrics, duplicate-code, taint, interface-cycles, missing-doc';
  MOVED: array[0..4] of string = ('missing-doc', 'duplicate-code', 'interface-reference-cycle', 'fan-out', 'unit-used-by-no-unit');

function TDLTV312PassesTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLTV312PassesTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312speed-passes');
  TDirectory.CreateDirectory(Path('src'));
  for var U: Integer:= 1 to UNITS do
  begin
    var Other: Integer:= U mod UNITS + 1;
    var Text: string:= Format('unit uPass%0:d;~interface~type~  IOne%0:d = interface;~  ITwo%0:d = interface~    function One: IOne%0:d;~  end;~' +
      '  IOne%0:d = interface~    function Two: ITwo%0:d;~  end;~  TPass%0:d = class(TInterfacedObject, IOne%0:d)~  public~    FTwo: ITwo%0:d;~' +
      '    function Two: ITwo%0:d;~    procedure OnlyHere;~    procedure Work(A, B: Integer);~  end;~' +
      '  TMate%0:d = class(TInterfacedObject, ITwo%0:d)~  public~    FOne: IOne%0:d;~    function One: IOne%0:d;~  end;~implementation~uses uPass%1:d;~', [U, Other]);
    Text:= Text + Format('function TMate%0:d.One: IOne%0:d;~begin~  Result:= FOne;~end;~', [U]);
    Text:= Text + Format('function TPass%0:d.Two: ITwo%0:d;~begin~  Result:= FTwo;~  OnlyHere;~end;~procedure TPass%0:d.OnlyHere;~begin~  Work(1, 2);~end;~' +
      'procedure TPass%0:d.Work(A, B: Integer);~var~  I, Sum, Most: Integer;~  Next: TPass%1:d;~  Mate: TMate%1:d;~begin~  Mate:= nil;~  Sum:= 0;~  Most:= 0;~  Next:= nil;~', [U, Other]);
    for var L: Integer:= 1 to 12 do
      Text:= Text + '  for I:= A to B do~  begin~    Sum:= Sum + I * A - B;~    if Sum > Most then Most:= Sum else Sum:= Sum - Most;~  end;~';
    TFile.WriteAllText(Path(Format('src\uPass%d.pas', [U])), (Text + '  if Next <> nil then Next.Work(Sum, Most);~  if Mate <> nil then Mate.One;~end;~end.~').Replace('~', #13#10), TEncoding.ASCII);
  end;
  TFile.WriteAllText(Path('src\uAlone.pas'), 'unit uAlone;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(Path('src\pAll.dpr'), 'program pAll;'#13#10'uses'#13#10'  uPass1 in ''uPass1.pas'','#13#10'  uAlone in ''uAlone.pas'';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(Path('lint.json'), '{"thresholds": {"fan-out": 1, "duplicate-code": 60}}', TEncoding.ASCII);
  var R: TDLRunResult:= TDLEngine.Run(['index', Path('src'), '--db', Path(DB), '--library-db', 'none'], FWork);
  Assert.AreEqual(0, R.ExitCode, 'index: ' + R.StdErr);
end;

procedure TDLTV312PassesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV312PassesTest.Lint(const pMore: TArray<string>): TDLRunResult;
begin
  SetEnvironmentVariable(FREE_MB, '64000');
  try
    Result:= TDLEngine.Run(TArray<string>.Create('lint-all', '--db', Path(DB), '--library-db', 'none', '--no-reindex', '--no-stand-down', '--json',
      '--config', Path('lint.json'), '--enable', string.Join(',', MOVED)) + pMore, FWork);
  finally
    SetEnvironmentVariable(FREE_MB, nil);
  end;
  Assert.IsTrue(Result.ExitCode in [0, 1], 'lint-all: ' + Result.StdErr);
end;

{ The run with several processes, after it was compared with the run with one. }
function TDLTV312PassesTest.Same(const pMore: TArray<string>): TDLRunResult;
begin
  var One: TDLRunResult:= Lint(pMore + ['--jobs', '1']);
  Result:= Lint(pMore + ['--jobs', JOBS]);
  Assert.AreEqual(One.ExitCode, Result.ExitCode, 'exit code');
  Assert.IsTrue(One.StdOut = Result.StdOut, 'the report of --jobs 3 is not the one of --jobs 1');
end;

procedure TDLTV312PassesTest.ParentPassesComeFromScanProcesses;
begin
  Assert.Contains(Same(['--timings']).StdErr, 'project-wide passes (' + PASSES + '), done in the scan processes');
end;

procedure TDLTV312PassesTest.EachMovedPassFindsSomething;
begin
  for var Rule: string in MOVED do Assert.Contains(Same(['--rule', Rule]).StdOut, '"' + Rule + '"');
end;

procedure TDLTV312PassesTest.APassThatFailsIsDoneByTheParent;
begin
  SetEnvironmentVariable(FAULT, 'phase/1');
  try
    Same(nil);
  finally
    SetEnvironmentVariable(FAULT, nil);
  end;
end;

procedure TDLTV312PassesTest.MemoryLimitCountsThePasses;
begin
  SetEnvironmentVariable(LIMIT, '1000');
  try
    var M: TMatch:= TRegEx.Match(Lint(['--jobs', JOBS, '--timings']).StdErr, 'limit for the scan processes together, MB\D+(\d+)');
    Assert.IsTrue(M.Success, 'no line about the limit');
    Assert.AreEqual('6000', M.Groups[1].Value, '3 processes, each of which can be in one pass at a time, 1000 MB a share');
  finally
    SetEnvironmentVariable(LIMIT, nil);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312PassesTest);

end.
