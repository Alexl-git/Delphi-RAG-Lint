unit DLT.V317small.Flags;

/// <summary>--seconds of ide-release and --timeout-ms of verify-edit, verify-index and typefacts: a value that is no
/// whole number from 1 is refused; it used to mean the default time.</summary>
/// <remarks>Category v317small. The engine runs with LOCALAPPDATA inside the work folder, so no hold reaches the
/// RAD Studio of the machine.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Time flags of the command line.</summary>
  [TestFixture]
  [Category('v317small')]
  TDLTV317FlagsTest = class
  strict private
    FWork: string;
    FOldAppData: string;
  public
    /// <summary>Makes the work folder and points LOCALAPPDATA into it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Puts LOCALAPPDATA back.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A hold of no seconds is refused and nothing is held.</summary>
    /// <param name="pValue">What --seconds gets.</param>
    [Test]
    [TestCase('zero', '0')]
    [TestCase('negative', '-5')]
    [TestCase('word', 'soon')]
    procedure IdeRelease_Seconds_IsRefused(const pValue: string);
    /// <summary>Control: a whole number of seconds holds.</summary>
    [Test] procedure IdeRelease_Seconds_Holds;
    /// <summary>A time cap of 0 is refused before anything else is looked at.</summary>
    /// <param name="pVerb">The verb.</param>
    [Test]
    [TestCase('verify-edit', 'verify-edit')]
    [TestCase('verify-index', 'verify-index')]
    [TestCase('typefacts', 'typefacts')]
    procedure Timeout_Zero_IsRefused(const pVerb: string);
    /// <summary>sql refuses a time cap that is no whole number from 1 as every other bad argument. Control: a good one reaches the database.</summary>
    /// <param name="pValue">What --timeout-ms gets.</param>
    [Test]
    [TestCase('zero', '0')]
    [TestCase('negative', '-5')]
    [TestCase('word', 'soon')]
    procedure Sql_Timeout_IsRefused(const pValue: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Engine,
  DLT.WorkDir;

const
  APPDATA_VAR = 'LOCALAPPDATA';
  REFUSED_SECONDS = '--seconds must be a whole number of seconds, 1 or more';
  REFUSED_TIMEOUT = '--timeout-ms must be a whole number of milliseconds, 1 or more';
  EXIT_FATAL = 3;
  EXIT_NOT_CHECKED = 2;

procedure TDLTV317FlagsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v317flags');
  FOldAppData:= GetEnvironmentVariable(APPDATA_VAR);
  SetEnvironmentVariable(APPDATA_VAR, PChar(TPath.Combine(FWork, 'appdata')));
end;

procedure TDLTV317FlagsTest.TearDownFixture;
begin
  SetEnvironmentVariable(APPDATA_VAR, PChar(FOldAppData));
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV317FlagsTest.IdeRelease_Seconds_IsRefused(const pValue: string);
begin
  var Held: string:= TPath.Combine(FWork, 'appdata\drag-lint\engine-hold');
  var Run:= TDLEngine.Run(['ide-release', '--seconds', pValue], FWork);
  var WasHeld: Boolean:= TFile.Exists(Held);
  if WasHeld then TDLEngine.Run(['ide-release', '--resume', '--all'], FWork);
  Assert.AreEqual(EXIT_FATAL, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, REFUSED_SECONDS);
  Assert.IsFalse(WasHeld, 'a refused hold must not be written');
end;

procedure TDLTV317FlagsTest.IdeRelease_Seconds_Holds;
begin
  var Run:= TDLEngine.Run(['ide-release', '--seconds', '30'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FWork, 'appdata\drag-lint\engine-hold')), Run.Both);
  TDLEngine.Run(['ide-release', '--resume', '--all'], FWork);
end;

procedure TDLTV317FlagsTest.Timeout_Zero_IsRefused(const pVerb: string);
begin
  var Words: TArray<string>:= [pVerb, '--db', 'none.sqlite', '--project', 'None.dproj'];
  if pVerb = 'verify-edit' then Insert('None.pas', Words, 1);
  var Run:= TDLEngine.Run(Words + ['--timeout-ms', '0'], FWork);
  Assert.AreEqual(EXIT_NOT_CHECKED, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, REFUSED_TIMEOUT);
  Run:= TDLEngine.Run(Words + ['--timeout-ms', '5000'], FWork);
  Assert.DoesNotContain(Run.Both, REFUSED_TIMEOUT, 'control');
end;

procedure TDLTV317FlagsTest.Sql_Timeout_IsRefused(const pValue: string);
const
  WORDS: array[0..5] of string = ('sql', '--query', 'select 1', '--db', 'none.sqlite', '--timeout-ms');
begin
  var Args: TArray<string>:= nil;
  for var W: string in WORDS do Args:= Args + [W];
  var Run:= TDLEngine.Run(Args + [pValue], FWork);
  Assert.AreEqual(EXIT_NOT_CHECKED, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, REFUSED_TIMEOUT);
  Run:= TDLEngine.Run(Args + ['5000'], FWork);
  Assert.DoesNotContain(Run.Both, REFUSED_TIMEOUT, 'control');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV317FlagsTest);

end.
