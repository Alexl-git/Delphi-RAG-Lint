unit DLT.V320engine.Workers;

/// <summary>index --workers: a value that is no number from 1 is refused, and more workers than processors and free memory carry are not started.</summary>
/// <remarks>Category v320engine.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The number of extraction workers.</summary>
  [TestFixture]
  [Category('v320engine')]
  TDLTV320WorkersTest = class
  strict private
    FWork: string;
    function Index(const pDb, pWorkers, pFreeMB: string; out pSaid: string): Integer;
  public
    /// <summary>Makes the work folder with two small units.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A bad value ends the run with exit code 2 and a line that names flag and value; no index is made.</summary>
    /// <param name="pValue">What --workers gets.</param>
    [Test]
    [TestCase('zero', '0')]
    [TestCase('negative', '-3')]
    [TestCase('word', 'many')]
    [TestCase('fraction', '1.5')]
    [TestCase('too long', '99999999999')]
    procedure BadValue_IsRefused(const pValue: string);
    /// <summary>--workers as the last word, without a value.</summary>
    [Test] procedure NoValue_IsRefused;
    /// <summary>The environment variable is checked too, and the line names it.</summary>
    [Test] procedure BadEnvironment_IsRefused;
    /// <summary>A value of the command line wins over a bad one of the environment.</summary>
    [Test] procedure Flag_WinsOverEnvironment;
    /// <summary>999 workers: processors - 2 run, and a line says so.</summary>
    [Test] procedure TooMany_IsSaid;
    /// <summary>With 2400 MB free two workers fit, with 100 MB one; the index is made.</summary>
    /// <param name="pFreeMB">The free memory.</param>
    /// <param name="pWorkers">The workers that run.</param>
    [Test]
    [TestCase('two', '2400,2')]
    [TestCase('one', '100,1')]
    procedure LittleMemory_FewerWorkers(const pFreeMB: string; pWorkers: Integer);
    /// <summary>Control: two workers that fit, without a word.</summary>
    [Test] procedure Fitting_SaysNothing;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Math,
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.WorkDir;

const
  ENV_WORKERS = 'DRAGLINT_INDEX_WORKERS';
  ENV_FREE    = 'DRAGLINT_TEST_AVAIL_PHYS_MB';
  ENV_PROFILE = 'DRAGLINT_PROFILE';
  ENOUGH_MB   = '64000';
  EXIT_USAGE  = 2;
  SAYS        = 'a whole number from 1 is expected';
  RUN_MS      = 180000;
  ASKED       = 999;
  MOST_32     = 8;

procedure TDLTV320WorkersTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v320workers');
  for var Name: string in TArray<string>.Create('One', 'Two') do
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'src\' + Name + '.pas'), 'unit ' + Name + ';'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
end;

procedure TDLTV320WorkersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ pWorkers '' = the flag without a value, '-' = no flag. }
function TDLTV320WorkersTest.Index(const pDb, pWorkers, pFreeMB: string; out pSaid: string): Integer;
begin
  var Words: TArray<string>:= ['index', 'src', '--db', pDb, '--library-db', 'none', '--rule-cache-warm', 'off'];
  if pWorkers <> '-' then Words:= Words + ['--workers'];
  if (pWorkers <> '-') and (pWorkers <> '') then Words:= Words + [pWorkers];
  SetEnvironmentVariable(ENV_FREE, PChar(pFreeMB));
  SetEnvironmentVariable(ENV_PROFILE, '1');
  try
    var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, Words, FWork, RUN_MS);
    pSaid:= Ran.Both;
    Result:= Ran.ExitCode;
  finally
    SetEnvironmentVariable(ENV_FREE, nil);
    SetEnvironmentVariable(ENV_PROFILE, nil);
  end;
end;

procedure TDLTV320WorkersTest.BadValue_IsRefused(const pValue: string);
begin
  var Said: string;
  Assert.AreEqual(EXIT_USAGE, Index('bad.sqlite', pValue, ENOUGH_MB, Said), Said);
  Assert.Contains(Said, '--workers "' + pValue + '": ' + SAYS);
  Assert.IsFalse(TFile.Exists(TPath.Combine(FWork, 'bad.sqlite')), 'nothing was indexed');
end;

procedure TDLTV320WorkersTest.NoValue_IsRefused;
begin
  var Said: string;
  Assert.AreEqual(EXIT_USAGE, Index('bad.sqlite', '', ENOUGH_MB, Said), Said);
  Assert.Contains(Said, '--workers "": ' + SAYS);
end;

procedure TDLTV320WorkersTest.BadEnvironment_IsRefused;
begin
  SetEnvironmentVariable(ENV_WORKERS, 'many');
  try
    var Said: string;
    Assert.AreEqual(EXIT_USAGE, Index('bad.sqlite', '-', ENOUGH_MB, Said), Said);
    Assert.Contains(Said, ENV_WORKERS + ' "many": ' + SAYS);
  finally
    SetEnvironmentVariable(ENV_WORKERS, nil);
  end;
end;

procedure TDLTV320WorkersTest.Flag_WinsOverEnvironment;
begin
  SetEnvironmentVariable(ENV_WORKERS, 'many');
  try
    var Said: string;
    Assert.AreEqual(0, Index('wins.sqlite', '1', ENOUGH_MB, Said), Said);
  finally
    SetEnvironmentVariable(ENV_WORKERS, nil);
  end;
end;

procedure TDLTV320WorkersTest.TooMany_IsSaid;
begin
  var Said: string;
  Assert.AreEqual(0, Index('most.sqlite', ASKED.ToString, ENOUGH_MB, Said), Said);
  var Most: Integer:= Max(1, TThread.ProcessorCount - 2);
  if Said.Contains('32-bit engine') then Most:= Min(Most, MOST_32);
  Assert.Contains(Said, Format('NOTE: index: --workers %d: %d used: ', [ASKED, Most]));
  Assert.Contains(Said, Format('INDEX WORKERS: %d,', [Most]));
end;

procedure TDLTV320WorkersTest.LittleMemory_FewerWorkers(const pFreeMB: string; pWorkers: Integer);
begin
  var Said: string;
  Assert.AreEqual(0, Index('low' + pFreeMB + '.sqlite', '4', pFreeMB, Said), Said);
  Assert.Contains(Said, Format('NOTE: index: --workers 4: %d used: %s MB of memory are free', [pWorkers, pFreeMB]));
  Assert.Contains(Said, Format('INDEX WORKERS: %d,', [pWorkers]));
  Assert.Contains(Said, 'Files: 2,');
end;

procedure TDLTV320WorkersTest.Fitting_SaysNothing;
begin
  var Said: string;
  Assert.AreEqual(0, Index('fit.sqlite', '2', ENOUGH_MB, Said), Said);
  Assert.Contains(Said, 'INDEX WORKERS: 2,');
  Assert.DoesNotContain(Said, 'NOTE: index: --workers');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV320WorkersTest);

end.
