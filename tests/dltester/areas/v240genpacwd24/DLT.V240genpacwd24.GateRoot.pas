unit DLT.V240genpacwd24.GateRoot;

/// <summary>2.4 lane GENPACWD24: the compile gate's baseline-cache walk up from the project folder to its repository root
/// (RootOf) used TPath.Combine('C:', '.git'), which is the drive-RELATIVE path 'C:.git': with the current folder on the
/// same drive a repository root as the current folder made 'C:' look like a repository, the root became the whole drive,
/// and gen-param-array --apply refused "baseline build could not run: ... [C:\Documents and Settings]".</summary>
/// <remarks>White box over the cache unit; the current folder is set to a scratch folder holding a .git marker and always
/// restored. Category v240genpacwd24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The repository root of a project does not depend on where the process runs.</summary>
  [TestFixture]
  [Category('v240genpacwd24')]
  TDLV240genpacwd24GateRootTest = class
  strict private
    FFx: TC4Fx;
    FOldCwd: string;
  public
    /// <summary>Makes the scratch owner and remembers the current folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the current folder and drops the scratch.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A project in a folder tree with no repository above it, run from a folder that HAS a .git marker on the
    /// same drive: the root is the project folder, not the drive (RED before the fix).</summary>
    [Test] procedure RootIgnoresACurrentFolderWithAGitMarker;
    /// <summary>Control: the same project with a .git folder above it, from the same current folder: that folder is the root.</summary>
    [Test] procedure RootIsTheRepositoryAboveTheProject;
    /// <summary>Control: no marker anywhere and a neutral current folder: the project folder (the unchanged behaviour).</summary>
    [Test] procedure RootIsTheProjectFolderWithoutAnyRepository;
    /// <summary>MigrateDbs.FindHgRoot: no .hg above the folder is '' from a current folder holding a .hg (RED before the fix);
    /// control: a .hg above the folder is found.</summary>
    [Test] procedure FindHgRootIgnoresTheCurrentFolder;
    /// <summary>SharedScope.RepoRootOf: same contract for .git / .hg; control: a .git above the folder is found.</summary>
    [Test] procedure RepoRootOfIgnoresTheCurrentFolder;
    /// <summary>LSP IsRepositoryRoot on a bare drive 'C:' is False from a current folder holding a .git (RED before the fix);
    /// control: a folder with a .git is a root.</summary>
    [Test] procedure IsRepositoryRootIgnoresTheCurrentFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Refactor.GateBaselineCache,
  DRagLint.CLI.MigrateDbs,
  DRagLint.Lint.SharedScope,
  DRagLint.LSP.Server;

procedure TDLV240genpacwd24GateRootTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v240genpacwd24');
  FOldCwd:= GetCurrentDir;
end;

procedure TDLV240genpacwd24GateRootTest.TearDownFixture;
begin
  SetCurrentDir(FOldCwd); // dl:ok ignored-must-use-result@3cdd -- restoring the folder in cleanup; a failure has no recovery
  FreeAndNil(FFx);
end;

procedure TDLV240genpacwd24GateRootTest.RootIgnoresACurrentFolderWithAGitMarker;
begin
  FFx.Put('cwdrepo\.git', 'gitdir: nowhere');
  FFx.Put('plain\proj\P.dproj', '<Project/>');
  Assert.IsFalse(TDirectory.Exists(TPath.Combine(ExtractFileDrive(FFx.Work) + '\', '.git')), 'precondition: the drive root is no repository');
  Assert.IsTrue(SetCurrentDir(FFx.P('cwdrepo')), 'cwd set');
  try
    Assert.AreEqual(IncludeTrailingPathDelimiter(FFx.P('plain\proj')), RootOf(FFx.P('plain\proj\P.dproj')));
  finally
    SetCurrentDir(FOldCwd); // dl:ok ignored-must-use-result@3cdd -- restoring the folder in cleanup; a failure has no recovery
  end;
end;

procedure TDLV240genpacwd24GateRootTest.RootIsTheRepositoryAboveTheProject;
begin
  FFx.Put('cwdrepo\.git', 'gitdir: nowhere');
  FFx.Put('repo\.git\HEAD', 'ref: x');
  FFx.Put('repo\sub\proj\P.dproj', '<Project/>');
  Assert.IsTrue(SetCurrentDir(FFx.P('cwdrepo')), 'cwd set');
  try
    Assert.AreEqual(IncludeTrailingPathDelimiter(FFx.P('repo')), RootOf(FFx.P('repo\sub\proj\P.dproj')));
  finally
    SetCurrentDir(FOldCwd); // dl:ok ignored-must-use-result@3cdd -- restoring the folder in cleanup; a failure has no recovery
  end;
end;

procedure TDLV240genpacwd24GateRootTest.RootIsTheProjectFolderWithoutAnyRepository;
begin
  FFx.Put('neutral\x.txt', 'x');
  FFx.Put('plain2\proj\P.dproj', '<Project/>');
  Assert.IsTrue(SetCurrentDir(FFx.P('neutral')), 'cwd set');
  try
    Assert.AreEqual(IncludeTrailingPathDelimiter(FFx.P('plain2\proj')), RootOf(FFx.P('plain2\proj\P.dproj')));
  finally
    SetCurrentDir(FOldCwd); // dl:ok ignored-must-use-result@3cdd -- restoring the folder in cleanup; a failure has no recovery
  end;
end;

procedure TDLV240genpacwd24GateRootTest.FindHgRootIgnoresTheCurrentFolder;
begin
  FFx.Put('cwdhg\.hg\x', 'x');
  FFx.Put('hgplain\proj\P.dproj', '<Project/>');
  FFx.Put('hgrepo\.hg\x', 'x');
  FFx.Put('hgrepo\sub\P.dproj', '<Project/>');
  Assert.IsTrue(SetCurrentDir(FFx.P('cwdhg')), 'cwd set');
  try
    Assert.AreEqual('', FindHgRoot(FFx.P('hgplain\proj')));
    Assert.AreEqual('', FindHgRoot(ExtractFileDrive(FFx.Work) + '\'), 'the drive root itself');
    Assert.AreEqual(FFx.P('hgrepo'), FindHgRoot(FFx.P('hgrepo\sub')));
  finally
    SetCurrentDir(FOldCwd); // dl:ok ignored-must-use-result@3cdd -- restoring the folder in cleanup; a failure has no recovery
  end;
end;

procedure TDLV240genpacwd24GateRootTest.RepoRootOfIgnoresTheCurrentFolder;
begin
  FFx.Put('cwdgit\.git', 'gitdir: nowhere');
  FFx.Put('rrplain\proj\P.dproj', '<Project/>');
  FFx.Put('rrrepo\.git\HEAD', 'ref: x');
  FFx.Put('rrrepo\sub\P.dproj', '<Project/>');
  Assert.IsTrue(SetCurrentDir(FFx.P('cwdgit')), 'cwd set');
  try
    Assert.AreEqual('', RepoRootOf(FFx.P('rrplain\proj')));
    Assert.AreEqual('', RepoRootOf(ExtractFileDrive(FFx.Work) + '\'), 'the drive root itself');
    Assert.AreEqual(FFx.P('rrrepo'), RepoRootOf(FFx.P('rrrepo\sub')));
  finally
    SetCurrentDir(FOldCwd); // dl:ok ignored-must-use-result@3cdd -- restoring the folder in cleanup; a failure has no recovery
  end;
end;

procedure TDLV240genpacwd24GateRootTest.IsRepositoryRootIgnoresTheCurrentFolder;
begin
  FFx.Put('cwdlsp\.git', 'gitdir: nowhere');
  FFx.Put('lsprepo\.git\HEAD', 'ref: x');
  Assert.IsTrue(SetCurrentDir(FFx.P('cwdlsp')), 'cwd set');
  try
    Assert.IsFalse(IsRepositoryRoot(ExtractFileDrive(FFx.Work)), 'a bare drive is no repository root');
    Assert.IsTrue(IsRepositoryRoot(FFx.P('lsprepo')), 'control: a folder holding .git is a root');
  finally
    SetCurrentDir(FOldCwd); // dl:ok ignored-must-use-result@3cdd -- restoring the folder in cleanup; a failure has no recovery
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240genpacwd24GateRootTest);

end.
