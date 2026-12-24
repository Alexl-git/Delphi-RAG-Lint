unit DLT.T4e6.ConfigBuild;

/// <summary>Twin of run_config_build.ps1: src\config\drag-lint-config.dproj builds (msbuild Debug Win64), the exe exists and its
/// --version names drag-lint-config.</summary>
/// <remarks>FIXDCC: the build goes through TT4eDcc.MsBuild (gated) on a TT4e6Fx scratch copy of src\config and the four source
/// folders its search path names (index, project, core, preprocess), so nothing is built into the tree. 3 checks -> 3 tests
/// (the runner's three failure exits). Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_config_build.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6ConfigBuildTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds (gated) and runs --version once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per failure exit of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6ConfigBuildCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e6.Common;

const
  BUILD = 'build';
  EXE = 'no exe';
  VERSION = '--version names drag-lint-config';
  IDS: array[0..2] of string = (BUILD, EXE, VERSION);
  LOG_LINES = 12;

procedure TDLT4e6ConfigBuildTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6configbuild');
  try
    for var D: string in ['config', 'index', 'project', 'core', 'preprocess', 'common'] do
      Fx.CopyFixture('src\' + D, 'src\' + D);
    var B: TDLProcResult:= TT4eDcc.MsBuild(Fx.P('src\config\drag-lint-config.dproj'), 'Debug', 'Win64');
    var Ok: Boolean:= B.Both.Contains('BUILD_EXITCODE=0');
    FRec.Add(BUILD, Ok, 'FAIL: build -- ' + TT4e6.Tail(B.Both, LOG_LINES));
    if not Ok then
    begin
      TT4e6.NotReached(FRec, IDS, 1, 'FAIL: build');
      Exit;
    end;
    var Found: TArray<string>:= TDirectory.GetFiles(Fx.P('src\config'), 'drag-lint-config.exe', TSearchOption.soAllDirectories);
    FRec.Add(EXE, Length(Found) > 0, 'FAIL: no exe');
    if Length(Found) = 0 then
    begin
      TT4e6.NotReached(FRec, IDS, 2, 'FAIL: no exe');
      Exit;
    end;
    var V: TDLProcResult:= TDLProcess.Run(Found[0], ['--version'], Fx.Work);
    FRec.Add(VERSION, V.Both.ToLower.Contains('drag-lint-config'), 'FAIL: --version => ' + V.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6ConfigBuildTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6ConfigBuildTest.TT4e6ConfigBuildCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6ConfigBuildCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4e6ConfigBuildTest);

end.
