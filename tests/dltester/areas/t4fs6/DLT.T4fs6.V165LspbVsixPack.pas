unit DLT.T4fs6.V165LspbVsixPack;

/// <summary>Twin of run_v165_LSPB_vsix_pack.ps1 (LSP-B, 1.65): the VS Code extension must pack into a .vsix on a box whose extension folder has NO
/// node_modules. The runner copies the extension under a fake repo root with a LICENSE, runs `node scripts\package.js` and checks the vsix. The
/// twin pins what that run depends on, as static text: scripts\package.js and the repo LICENSE exist, package.json carries the semver version the
/// vsix name uses (drag-lint-&lt;version&gt;.vsix), vscode-languageclient is a runtime dependency (it must be inside the vsix) and @vscode/vsce is only a
/// devDependency (it must stay out of it).</summary>
/// <remarks>4 tests. These are NOT the runner's Check lines: PARTIAL, every runner check (package.js exit 0, the vsix exists, its zip holds
/// extension/package.json and node_modules/vscode-languageclient, and not @vscode/vsce) needs node + npm and is EDITOR-ONLY. When a built
/// dist\drag-lint-&lt;version&gt;.vsix is already present the zip content arm would be twinned with TZipFile; none is in the worktree, so none is read.
/// Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_LSPB_vsix_pack.ps1 twin (static preconditions).</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6V165LspbVsixPackTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per static check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V165LspbVsixPackCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.T4fs6.Common;

const
  ID_FILES = 'static: scripts\package.js and the repo LICENSE exist';
  ID_VER = 'static: package.json carries a semver version (the vsix name)';
  ID_DEP = 'static: vscode-languageclient is a runtime dependency (inside the vsix)';
  ID_DEV = 'static: @vscode/vsce is a devDependency only (outside the vsix)';
  EXT = 'editors\vscode\drag-lint\';

procedure TDLT4fs6V165LspbVsixPackTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FRec.Add(ID_FILES, TFile.Exists(TDLPaths.Repo(EXT + 'scripts\package.js')) and TFile.Exists(TDLPaths.Repo('LICENSE')));
  var Pkg: TJSONObject:= TJSONObject.ParseJSONValue(TS6.Repo(EXT + 'package.json')) as TJSONObject;
  try
    var Ver: string:= (if Pkg = nil then '' else Pkg.GetValue<string>('version', ''));
    FRec.Add(ID_VER, TS6.Has(Ver, '^\d+\.\d+\.\d+'), 'version=' + Ver);
    FRec.Add(ID_DEP, (Pkg <> nil) and (Pkg.GetValue<string>('dependencies.vscode-languageclient', '') <> ''));
    FRec.Add(ID_DEV, (Pkg <> nil) and (Pkg.GetValue<string>('devDependencies.@vscode/vsce', '') <> '') and
      (Pkg.GetValue<string>('dependencies.@vscode/vsce', '') = ''));
  finally
    Pkg.Free;
  end;
end;

procedure TDLT4fs6V165LspbVsixPackTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6V165LspbVsixPackTest.T1V165LspbVsixPackCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1V165LspbVsixPackCheck', [ID_FILES, ID_VER, ID_DEP, ID_DEV]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V165LspbVsixPackTest);

end.
