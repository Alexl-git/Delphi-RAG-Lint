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
    /// <summary>No program of the tree names a unit twice in its uses clause: such a program does not compile, and most test programs are only built by the test that starts them.</summary>
    [Test] procedure NoUnitTwiceInAProgram;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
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

procedure TDLTesterTreeTest.NoUnitTwiceInAProgram;

  function Doubles(const pText: string): string;
  begin
    Result:= '';
    var Seen: TStringList:= TStringList.Create;
    try
      Seen.CaseSensitive:= False;
      for var M: TMatch in TRegEx.Matches(pText, '^[ \t]*,?[ \t]*([A-Za-z_][\w.]*)[ \t]+in[ \t]+''[^'']+''', [roMultiLine, roIgnoreCase]) do
        if Seen.IndexOf(M.Groups[1].Value) >= 0 then Result:= Result + ' ' + M.Groups[1].Value
        else Seen.Add(M.Groups[1].Value);
    finally
      Seen.Free;
    end;
  end;

begin
  Assert.AreEqual(' uA', Doubles('uses'#13#10'  uA in ''uA.pas'','#13#10'  uB in ''uB.pas'','#13#10'  uA in ''uA.pas'';'), 'control');
  var Found: string:= '';
  var Programs: Integer:= 0;
  for var Folder: string in ['src', 'tests'] do
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(Folder), '*.dpr', TSearchOption.soAllDirectories) do
    begin
      Inc(Programs);
      var Twice: string:= Doubles(TFile.ReadAllText(F, TEncoding.ANSI));
      if Twice <> '' then Found:= Found + sLineBreak + F + ':' + Twice;
    end;
  Assert.IsTrue(Programs > 50, 'programs read');
  Assert.AreEqual('', Found);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTesterTreeTest);

end.
