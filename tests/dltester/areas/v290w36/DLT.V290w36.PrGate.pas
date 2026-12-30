unit DLT.V290w36.PrGate;

/// <summary>2.9 W3-6: pr-report --fail-on sees a new circle of units although the changed lines are elsewhere, when the
/// bundle of the base revision is given; a circle the base already had is not new.</summary>
/// <remarks>Category v290w36. Needs git on the PATH, as pr-report itself does.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v290w36')]
  TDLV290w36PrGateTest = class
  strict private
    FW: TD4Fx;
    FBundle, FLater: string;
    function Bundle(const pProject, pStore: string): string;
    procedure Git(const pArgs: TArray<string>);
    function Engine(const pArgs: TArray<string>): Integer;
    procedure PutY(const pUses: string);
    function Report(const pMore: TArray<string>; out pText: string): Integer;
  public
    /// <summary>A repository with uX -> uY, its index and the bundle of that revision; then uY uses uX too.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>With --previous the circle is a new finding and fails the gate, although circular-uses is off by default (2.13).</summary>
    [Test]
    procedure NewCircleFailsTheGate;
    /// <summary>A circle the bundle of the base holds already is not new: team-export writes the circles whether or not the rule is on.</summary>
    [Test]
    procedure ACircleOfTheBaseIsNotNew;
    /// <summary>Without --previous only changed lines count, as before.</summary>
    [Test]
    procedure WithoutBundleOnlyChangedLines;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Process,
  DLT.WorkDir;

const
  EXIT_FAILED = 1;

procedure TDLV290w36PrGateTest.Git(const pArgs: TArray<string>);
begin
  var Args: TArray<string>:= ['-c', 'user.name=t', '-c', 'user.email=t@example.com', '-c', 'core.autocrlf=false'];
  var Run: TDLProcResult:= TDLProcess.Run('git.exe', Args + pArgs, FW.Dir);
  if Run.ExitCode <> 0 then raise EInvalidOpException.Create('git: ' + Run.Both);
end;

function TDLV290w36PrGateTest.Engine(const pArgs: TArray<string>): Integer;
begin
  Result:= TDLEngine.Run(pArgs, FW.Dir).ExitCode;
end;

procedure TDLV290w36PrGateTest.PutY(const pUses: string);
begin
  TD4.Put(FW, 'uY.pas', ['unit uY;', 'interface', 'procedure Yes;', 'implementation', pUses, 'procedure Yes;', 'begin', if pUses = '' then '  Writeln(1);' else '  Go;', 'end;', 'end.']);
end;

{ Writes the bundle of the present state into a store of its own and returns its path. }
function TDLV290w36PrGateTest.Bundle(const pProject, pStore: string): string;
begin
  var Store: string:= TPath.Combine(FW.Work, pStore);
  Engine(['team-export', '--project', pProject, '--db', FW.Db, '--output', Store]);
  Result:= TDirectory.GetFiles(Store, '*.zip', TSearchOption.soAllDirectories)[0];
end;

procedure TDLV290w36PrGateTest.SetupFixture;
begin
  FW:= TD4.NewFx('w36pr');
  var Project: string:= TPath.Combine(FW.Dir, 'P.dproj');
  TD4.Put(FW, 'P.dproj', ['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>P.dpr</MainSource></PropertyGroup>',
    '<ItemGroup><DCCReference Include="uX.pas"/><DCCReference Include="uY.pas"/></ItemGroup></Project>']);
  TD4.Put(FW, 'P.dpr', ['program P;', 'uses', '  uX in ''uX.pas'',', '  uY in ''uY.pas'';', 'begin', 'end.']);
  TD4.Put(FW, 'uX.pas', ['unit uX;', 'interface', 'procedure Go;', 'implementation', 'uses uY;', 'procedure Go;', 'begin', '  Yes;', 'end;', 'end.']);
  PutY('');
  Git(['init', '-q', '.']);
  Git(['add', '.']);
  Git(['commit', '-q', '-m', 'base']);
  Engine(['index', '--project', Project, '--db', FW.Db]);
  FBundle:= Bundle(Project, 'store');
  PutY('uses uX;');
  Engine(['index', '--project', Project, '--db', FW.Db]);
  FLater:= Bundle(Project, 'later');
end;

procedure TDLV290w36PrGateTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

function TDLV290w36PrGateTest.Report(const pMore: TArray<string>; out pText: string): Integer;
begin
  var Comment: string:= TPath.Combine(FW.Work, 'c.md');
  var Args: TArray<string>:= ['pr-report', '--project', TPath.Combine(FW.Dir, 'P.dproj'), '--db', FW.Db, '--base', 'HEAD', '--output', Comment, '--fail-on', 'warning'];
  Result:= Engine(Args + pMore);
  pText:= TFile.ReadAllText(Comment);
end;

procedure TDLV290w36PrGateTest.NewCircleFailsTheGate;
begin
  var Text: string;
  Assert.AreEqual(EXIT_FAILED, Report(['--previous', FBundle], Text), Text);
  Assert.Contains(Text, 'circular-uses');
end;

procedure TDLV290w36PrGateTest.ACircleOfTheBaseIsNotNew;
begin
  var Text: string;
  Assert.AreEqual(0, Report(['--previous', FLater], Text), Text);
  Assert.DoesNotContain(Text, 'circular-uses');
end;

procedure TDLV290w36PrGateTest.WithoutBundleOnlyChangedLines;
begin
  var Text: string;
  Assert.AreEqual(0, Report([], Text), Text);
  Assert.DoesNotContain(Text, 'circular-uses');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290w36PrGateTest);

end.
