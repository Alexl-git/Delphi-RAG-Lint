unit DLT.T4cs4.PackReleaseWwwDependency;

/// <summary>Twin of run_pack_release_www_dependency.ps1 (1.52.2): build\pack-lint-release.ps1 must refuse up front, naming the path, when WWW\help\dl\index.json is missing; with the file present the run goes on to the next step (the featuregen gate).</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1. The script is copied into an empty fake repo and run with -SkipBuild by a pwsh child, as the runner does; no engine is involved. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pack_release_www_dependency.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4PackReleaseWwwDependencyTest = class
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
    procedure T1PackWwwCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4cs4.Common;

const
  ID_A1 = 'A1 missing index.json: exit 1';
  ID_A2 = 'A2 refuses and names the full path';
  ID_A3 = 'A3 refuses before the featuregen gate';
  ID_B1 = 'B1 control: with index.json the WWW check passes';
  ID_B2 = 'B2 control: the run reaches the next step (featuregen gate)';

procedure TDLT4cs4PackReleaseWwwDependencyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4packwww');
  try
    var Script: string:= Fx.P('repo\build\pack-lint-release.ps1');
    TDirectory.CreateDirectory(ExtractFilePath(Script));
    TFile.Copy(TDLPaths.Repo('build\pack-lint-release.ps1'), Script, True);
    var Idx: string:= Fx.P('repo\WWW\help\dl\index.json');
    var Args: TArray<string>:= ['-Version', '0.0.0-test', '-SkipBuild', '-NoProfileInstall'];
    var R: TDLProcResult:= S4PwshFile(Script, Args, Fx.Work);
    FRec.Add(ID_A1, R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(ID_A2, R.Both.Contains('PACK REFUSED') and R.Both.Contains(Idx), R.Both);
    FRec.Add(ID_A3, not C4Rx(R.Both, 'featuregen-gate'), R.Both);
    TDirectory.CreateDirectory(ExtractFilePath(Idx));
    TFile.WriteAllText(Idx, '[]', TEncoding.ASCII);
    R:= S4PwshFile(Script, Args, Fx.Work);
    FRec.Add(ID_B1, not R.Both.Contains(Idx), R.Both);
    FRec.Add(ID_B2, C4Rx(R.Both, 'featuregen'), R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4PackReleaseWwwDependencyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4PackReleaseWwwDependencyTest.T1PackWwwCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PackWwwCheck', [ID_A1, ID_A2, ID_A3, ID_B1, ID_B2]);
  TDUnitX.RegisterTestFixture(TDLT4cs4PackReleaseWwwDependencyTest);

end.
