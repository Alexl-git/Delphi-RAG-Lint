unit DLT.V300r8.AutoJobs;

/// <summary>2.10 R8: lint-all without --jobs takes several scan processes for a project with many files, and the report stays the one
/// of a single process: also when a scan process fails, when the free memory is short and when the run repairs.</summary>
/// <remarks>One fixture with files for two processes, one with few files. Category v300r8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Runs without --jobs against runs with --jobs 1.</summary>
  [TestFixture]
  [Category('v300r8')]
  TDLTV300r8AutoJobsTest = class
  strict private
    FRec: TC4Rec;
    FFx : TC4Fx;
    procedure MakeIndex(const pName: string; pUnits: Integer);
    function Lint(const pName: string; const pMore: TArray<string>; const pEnv: string = ''; const pValue: string = ''): TDLProcResult;
  public
    /// <summary>Indexes both projects and does all runs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V300r8AutoJobsCheck(const pId: string);
  end;

implementation

uses
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.T3s1.Common;

const
  FILES_FOR_TWO = 90; { one process per 40 files }
  FEW_FILES     = 5;
  MANY          = 'many';
  FEW           = 'few';
  ENV_JOBS      = 'DRAGLINT_LINT_JOBS';
  ENV_FAULT     = 'DRAGLINT_TEST_LINT_SCAN_FAULT';
  ENV_FREE      = 'DRAGLINT_TEST_AVAIL_PHYS_MB';
  TWO           = 'scan processes +2\b';
  ONE           = 'scan processes';
  IDS: TArray<string> = TArray<string>.Create(
    'A many files, no --jobs: two scan processes',
    'A the report is the one of --jobs 1',
    'A few files, no --jobs: this process scans',
    'A DRAGLINT_LINT_JOBS=1: this process scans',
    'A a scan process that does not start: this process does the run, the report is the same and a note says it',
    'A short of memory: this process scans and nothing is said about --jobs',
    'A --fix: this process scans and nothing is said about --jobs');

function UnitText(ANumber: Integer): string;
begin
  Result:= Format('unit uPart%0:d;'#10#10'interface'#10#10'procedure Work%0:d(AValue: Integer);'#10#10'implementation'#10#10'uses System.SysUtils;'#10#10 +
    'procedure Work%0:d(AValue: Integer);'#10'begin'#10'  try'#10'    if AValue < 0 then raise EArgumentException.Create(''below 0'');'#10'  except'#10'  end;'#10'end;'#10#10'end.'#10, [ANumber]);
end;

procedure TDLTV300r8AutoJobsTest.MakeIndex(const pName: string; pUnits: Integer);
begin
  for var I: Integer:= 1 to pUnits do FFx.Put(Format('%s\uPart%d.pas', [pName, I]), UnitText(I));
  var Index: TDLProcResult:= TT3.Go(FFx, ['index', FFx.P(pName), '--db', FFx.P(pName + '.sqlite')], True);
  Assert.AreEqual(0, Index.ExitCode, 'index ' + Index.Both);
end;

function TDLTV300r8AutoJobsTest.Lint(const pName: string; const pMore: TArray<string>; const pEnv, pValue: string): TDLProcResult;
begin
  if pEnv <> '' then SetEnvironmentVariable(PChar(pEnv), PChar(pValue));
  try
    Result:= TT3.Go(FFx, TArray<string>.Create('lint-all', '--db', FFx.P(pName + '.sqlite'), '--library-db', 'none', '--no-stand-down', '--no-reindex', '--timings') + pMore, True);
  finally
    if pEnv <> '' then SetEnvironmentVariable(PChar(pEnv), nil);
  end;
end;

procedure TDLTV300r8AutoJobsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx := TC4Fx.Create('v300r8');
  MakeIndex(MANY, FILES_FOR_TWO);
  MakeIndex(FEW, FEW_FILES);
  { the tester itself may run with the variable set }
  var Before: string:= GetEnvironmentVariable(ENV_JOBS);
  SetEnvironmentVariable(ENV_JOBS, nil);
  try
    var Single: TDLProcResult:= Lint(MANY, ['--json', '--jobs', '1']);
    var Auto  : TDLProcResult:= Lint(MANY, ['--json']);
    FRec.Add(IDS[0], TRegEx.IsMatch(Auto.StdErr, TWO), Auto.StdErr);
    FRec.Add(IDS[1], ContainsText(Single.StdOut, 'empty-except') and (Single.StdOut = Auto.StdOut) and (Single.ExitCode = Auto.ExitCode), Single.StdOut + #10'---'#10 + Auto.StdOut);
    var Run: TDLProcResult:= Lint(FEW, ['--json']);
    FRec.Add(IDS[2], ContainsText(Run.StdOut, 'empty-except') and not ContainsText(Run.StdErr, ONE), Run.Both);
    Run:= Lint(MANY, ['--json'], ENV_JOBS, '1');
    FRec.Add(IDS[3], (Run.StdOut = Single.StdOut) and not ContainsText(Run.StdErr, ONE), Run.Both);
    Run:= Lint(MANY, ['--json'], ENV_FAULT, 'start/1');
    FRec.Add(IDS[4], (Run.StdOut = Single.StdOut) and (Run.ExitCode = Single.ExitCode) and ContainsText(Run.StdErr, 'one process does the whole run'), Run.Both);
    Run:= Lint(MANY, ['--json'], ENV_FREE, '100');
    FRec.Add(IDS[5], (Run.StdOut = Single.StdOut) and not ContainsText(Run.StdErr, ONE) and not ContainsText(Run.StdErr, '--jobs'), Run.Both);
    Run:= Lint(MANY, ['--fix']);
    FRec.Add(IDS[6], not ContainsText(Run.StdErr, ONE) and not ContainsText(Run.StdErr, '--jobs'), Run.Both);
  finally
    if Before <> '' then SetEnvironmentVariable(ENV_JOBS, PChar(Before));
  end;
end;

procedure TDLTV300r8AutoJobsTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLTV300r8AutoJobsTest.V300r8AutoJobsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V300r8AutoJobsCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV300r8AutoJobsTest);

end.
