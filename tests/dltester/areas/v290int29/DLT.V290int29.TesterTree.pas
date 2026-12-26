unit DLT.V290int29.TesterTree;

/// <summary>A tester that is told to use an incomplete tree says which file is missing and runs nothing.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Starts the running tester once more with DLTESTER_REPO set.</summary>
  [TestFixture]
  [Category('v290int29')]
  TDLTesterTreeTest = class
  strict private
    FDir: string;
    procedure Child(const pRepo: string; pExit: Integer; const pSays: string);
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A folder without the parts of a tree: a crash code and the name of the missing file. Up to 2.8 the tester ran on the tree above its exe and could be green for the wrong one.</summary>
    [Test] procedure IncompleteTreeIsAnError;
    /// <summary>Control: with the real tree the same child runs its tests.</summary>
    [Test] procedure RealTreeRuns;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  ENV_REPO = 'DLTESTER_REPO';
  CHILD_MS = 180000;
  CHILD_TEST = '--include:v240ppunset24';
  EXIT_CRASH = 3;

procedure TDLTesterTreeTest.Setup;
begin
  FDir:= TDLWorkDir.New('v290int29t');
end;

procedure TDLTesterTreeTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLTesterTreeTest.Child(const pRepo: string; pExit: Integer; const pSays: string);
begin
  var Before: string:= System.SysUtils.GetEnvironmentVariable(ENV_REPO);
  SetEnvironmentVariable(ENV_REPO, PChar(pRepo));
  try
    var R: TDLProcResult:= TDLProcess.Run(ParamStr(0), [CHILD_TEST], FDir, CHILD_MS);
    Assert.AreEqual(pExit, R.ExitCode, R.Both);
    Assert.Contains(R.Both, pSays);
  finally
    SetEnvironmentVariable(ENV_REPO, if Before = '' then nil else PChar(Before));
  end;
end;

procedure TDLTesterTreeTest.IncompleteTreeIsAnError;
begin
  Child(FDir, EXIT_CRASH, 'DLTESTER_REPO names ' + FDir + ', but ' + TPath.Combine(FDir, 'rules') + ' is missing');
  TDirectory.CreateDirectory(TPath.Combine(FDir, 'rules'));
  Child(FDir, EXIT_CRASH, 'DLTESTER_REPO names ' + FDir + ', but ' + TPath.Combine(FDir, 'src\cli\drag-lint.dpr') + ' is missing');
end;

procedure TDLTesterTreeTest.RealTreeRuns;
begin
  Child(TDLPaths.RepoRoot, 0, 'ExplicitlySet_Wins');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTesterTreeTest);

end.
