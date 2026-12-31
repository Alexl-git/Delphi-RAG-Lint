unit DLT.V318small.Flags;

/// <summary>--timeout-ms of rename and of lint --verify-edits: a value that is no whole number from 1 is refused; it
/// used to mean the default time.</summary>
/// <remarks>Category v318small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Time flag of the two verbs that write through verify-edits.</summary>
  [TestFixture]
  [Category('v318small')]
  TDLTV318FlagsTest = class
  strict private
    FWork: string;
    procedure CheckRefusal(const pWords: TArray<string>);
  public
    /// <summary>Makes the work folder with one small unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>rename refuses the value.</summary>
    /// <param name="pValue">What --timeout-ms gets.</param>
    [Test]
    [TestCase('zero', '0')]
    [TestCase('negative', '-5')]
    [TestCase('word', 'soon')]
    procedure Rename_Timeout_IsRefused(const pValue: string);
    /// <summary>lint --fix --apply --verify-edits and --verify-strict refuse 0.</summary>
    /// <param name="pFlag">The verify flag.</param>
    [Test]
    [TestCase('edits', '--verify-edits')]
    [TestCase('strict', '--verify-strict')]
    procedure Lint_Timeout_IsRefused(const pFlag: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  REFUSED = '--timeout-ms must be a whole number of milliseconds, 1 or more';
  EXIT_USAGE = 2;

procedure TDLTV318FlagsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v318flags');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'One.pas'), 'unit One;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  var Indexed:= TDLEngine.Run(['index', FWork, '--db', TPath.Combine(FWork, 'one.sqlite')], FWork);
  Assert.AreEqual(0, Indexed.ExitCode, Indexed.Both);
end;

procedure TDLTV318FlagsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV318FlagsTest.CheckRefusal(const pWords: TArray<string>);
begin
  var Run:= TDLEngine.Run(pWords, FWork);
  Assert.AreEqual(EXIT_USAGE, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, REFUSED);
end;

procedure TDLTV318FlagsTest.Rename_Timeout_IsRefused(const pValue: string);
begin
  var Words: TArray<string>:= ['rename', '--qname', 'One.TNone', '--to', 'TOther', '--db', 'one.sqlite'];
  CheckRefusal(Words + ['--timeout-ms', pValue]);
  Assert.DoesNotContain(TDLEngine.Run(Words + ['--timeout-ms', '5000'], FWork).Both, REFUSED, 'control');
end;

procedure TDLTV318FlagsTest.Lint_Timeout_IsRefused(const pFlag: string);
begin
  var Words: TArray<string>:= ['lint', 'One.pas', '--fix', '--apply', '--no-backup', pFlag];
  CheckRefusal(Words + ['--timeout-ms', '0']);
  Assert.DoesNotContain(TDLEngine.Run(Words + ['--timeout-ms', '5000'], FWork).Both, REFUSED, 'control');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318FlagsTest);

end.
