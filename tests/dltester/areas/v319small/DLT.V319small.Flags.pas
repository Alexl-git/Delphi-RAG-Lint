unit DLT.V319small.Flags;

/// <summary>--build-timeout, --stall-exit-min, --wait-library, --warmup-ms and --budget-s refuse a value that is no time; it used to mean the
/// default without a word.</summary>
/// <remarks>Category v319small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Time flags of five commands.</summary>
  [TestFixture]
  [Category('v319small')]
  TDLTV319FlagsTest = class
  strict private
    FWork: string;
  public
    /// <summary>An index of a program of one unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A bad value ends the run with the flag, what it takes and the value in the message. Control: the good value is taken.</summary>
    /// <param name="pVerb">The command with its own flags, apart by blanks.</param>
    /// <param name="pFlag">The time flag.</param>
    /// <param name="pBad">The value that is refused.</param>
    /// <param name="pGood">The least or the most value that is taken.</param>
    /// <param name="pTakes">What the message says behind the flag.</param>
    /// <param name="pExit">The exit code: 3 from the common reading of the command line, 2 from a command that reads the flag itself.</param>
    [Test]
    [TestCase('stall word', 'index|--stall-exit-min|soon|0|a whole number of minutes, 0 or more|3', '|')]
    [TestCase('stall negative', 'index|--stall-exit-min|-5|1|a whole number of minutes, 0 or more|3', '|')]
    [TestCase('wait word', 'index|--wait-library|soon|0|a whole number of minutes, 0 or more|3', '|')]
    [TestCase('wait negative', 'index|--wait-library|-5|0|a whole number of minutes, 0 or more|3', '|')]
    [TestCase('build word', 'find-unit --name TOne --in P.dpr|--build-timeout|soon|0|a whole number of seconds, 0 to|3', '|')]
    [TestCase('build negative', 'find-unit --name TOne --in P.dpr|--build-timeout|-5|600|a whole number of seconds, 0 to|3', '|')]
    [TestCase('build too long', 'find-unit --name TOne --in P.dpr|--build-timeout|4294967|4294966|a whole number of seconds, 0 to|3', '|')]
    [TestCase('build of a sweep', 'uses-fix|--build-timeout|1.5|60|a whole number of seconds, 0 to|3', '|')]
    [TestCase('warmup word', 'verify-index --dry-run|--warmup-ms|soon|0|a whole number of milliseconds, 0 or more|2', '|')]
    [TestCase('warmup negative', 'verify-index --dry-run|--warmup-ms|-5|10|a whole number of milliseconds, 0 or more|2', '|')]
    [TestCase('budget word', 'typefacts --dry-run|--budget-s|soon|5|a whole number of seconds, 1 or more|2', '|')]
    [TestCase('budget zero', 'typefacts --dry-run|--budget-s|0|1|a whole number of seconds, 1 or more|2', '|')]
    procedure BadTimeIsRefused(const pVerb, pFlag, pBad, pGood, pTakes: string; pExit: Integer);
    /// <summary>The two commands with a refusal of their own keep it, with exit code 2.</summary>
    /// <param name="pVerb">The command with its own flags, apart by blanks.</param>
    /// <param name="pSaid">The message.</param>
    [Test]
    [TestCase('cycles', 'cycles --fix|cycles --fix --build-timeout needs whole seconds', '|')]
    [TestCase('container', 'form-remove-container --form x.dfm --name P --apply|--build-timeout takes seconds', '|')]
    procedure OwnRefusalStays(const pVerb, pSaid: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  PROJECT: TArray<string> = ['--project', 'P.dpr', '--db', 'P.sqlite'];
  EXIT_USAGE = 2;

procedure TDLTV319FlagsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v319flags');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'One.pas'), 'unit One;'#13#10'interface'#13#10'type'#13#10'  TOne = class end;'#13#10'implementation'#13#10'end.'#13#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'P.dpr'), 'program P;'#13#10'uses One in ''One.pas'';'#13#10'begin'#13#10'end.'#13#10);
  var Indexed:= TDLEngine.Run('index'.Split([' ']) + PROJECT, FWork);
  Assert.AreEqual(0, Indexed.ExitCode, Indexed.Both);
end;

procedure TDLTV319FlagsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV319FlagsTest.BadTimeIsRefused(const pVerb, pFlag, pBad, pGood, pTakes: string; pExit: Integer);
begin
  var Words: TArray<string>:= pVerb.Split([' ']) + PROJECT + [pFlag];
  var Run:= TDLEngine.Run(Words + [pBad], FWork);
  Assert.AreEqual(pExit, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, pFlag + ' must be ' + pTakes);
  Assert.Contains(Run.Both, 'got: ' + pBad);
  Run:= TDLEngine.Run(Words + [pGood], FWork);
  Assert.DoesNotContain(Run.Both, 'must be', 'control');
  Assert.AreEqual(0, Run.ExitCode, 'control: ' + Run.Both);
end;

procedure TDLTV319FlagsTest.OwnRefusalStays(const pVerb, pSaid: string);
begin
  var Run:= TDLEngine.Run(pVerb.Split([' ']) + PROJECT + ['--build-timeout', 'soon'], FWork);
  Assert.AreEqual(EXIT_USAGE, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, pSaid);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV319FlagsTest);

end.
