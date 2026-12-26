unit DLT.V290W35.FeatureGenRules;

/// <summary>featuregen build with an engine that has no rule files: an error that names the folder, and no page is touched.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The wiki pages go to a scratch folder; the registry is the one of this checkout.</summary>
  [TestFixture]
  [Category('v290w35')]
  TDLFeatureGenRulesTest = class
  public
    /// <summary>Without the folder rules, and with an empty one: exit 1, the folder named, every file as before; with the files the same call works.</summary>
    [Test] procedure NoRulesNoPages;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T4e.FeatureGen;

const
  LIMIT_MS = 600000;

{ name and bytes of every file }
function Tree(const pDir: string): string;
begin
  var Lines:= TStringList.Create;
  try
    for var F in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
      Lines.Add(F + '=' + TEncoding.ANSI.GetString(TFile.ReadAllBytes(F)));
    Lines.Sort;
    Result:= Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TDLFeatureGenRulesTest.NoRulesNoPages;
begin
  var Work:= TDLWorkDir.New('v290w35-fg');
  var Pages:= TPath.Combine(Work, 'pages');
  var Bare:= TPath.Combine(Work, 'engine');
  var Rules:= TPath.Combine(Bare, 'rules');
  TDirectory.CreateDirectory(Bare);
  var Source:= ExtractFileDir(TDLPaths.EngineExe);
  for var F in TDirectory.GetFiles(Source, '*.dll') + [TDLPaths.EngineExe] do
    TFile.Copy(F, TPath.Combine(Bare, ExtractFileName(F)));
  var Build: TFunc<string, TDLProcResult>:=
    function(pEngine: string): TDLProcResult
    begin
      Result:= TDLProcess.Run(FeatureGenExe, ['build', '--repo', TDLPaths.RepoRoot, '--out', Pages, '--engine', pEngine], '', LIMIT_MS);
    end;
  var Engine:= TPath.Combine(Bare, ExtractFileName(TDLPaths.EngineExe));

  var Res:= Build(TDLPaths.EngineExe);
  Assert.AreEqual<Integer>(0, Res.ExitCode, Res.StdOut);
  var Before:= Tree(Pages);
  Assert.Contains(Before, 'Rule-Examples');

  Res:= Build(Engine);
  Assert.AreEqual<Integer>(1, Res.ExitCode, Res.StdOut);
  Assert.Contains(Res.StdOut + Res.StdErr, Rules);
  Assert.IsTrue(Before = Tree(Pages), 'no folder: a page was changed');

  TDirectory.CreateDirectory(Rules);
  Res:= Build(Engine);
  Assert.AreEqual<Integer>(1, Res.ExitCode, Res.StdOut);
  Assert.Contains(Res.StdOut + Res.StdErr, Rules);
  Assert.IsTrue(Before = Tree(Pages), 'an empty folder: a page was changed');

  { the same engine with its files: nothing to change }
  TDirectory.Delete(Rules);
  TDirectory.Copy(TPath.Combine(Source, 'rules'), Rules);
  Res:= Build(Engine);
  Assert.AreEqual<Integer>(0, Res.ExitCode, Res.StdOut);
  Assert.IsTrue(Before = Tree(Pages), 'the control');
  TDLWorkDir.Drop(Work);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFeatureGenRulesTest);

end.
