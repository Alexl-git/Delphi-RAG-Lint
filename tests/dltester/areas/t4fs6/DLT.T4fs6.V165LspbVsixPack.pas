unit DLT.T4fs6.V165LspbVsixPack;

/// <summary>Twin of run_v165_LSPB_vsix_pack.ps1 (LSP-B, 1.65): the VS Code extension must pack into a .vsix on a box whose extension folder has NO
/// node_modules (1.64 shipped without a .vsix for exactly that). The twin copies editors\vscode\drag-lint (minus node_modules) under a scratch fake
/// repo root with the LICENSE, runs the real `node scripts\package.js` (which runs npm ci; the npm cache or registry is needed), and checks the
/// vsix: exit 0, dist\drag-lint-&lt;version&gt;.vsix exists, its zip holds extension/package.json and extension/node_modules/vscode-languageclient,
/// and not extension/node_modules/@vscode/vsce.</summary>
/// <remarks>Check for check with the runner (fixture has no node_modules, a, b, c1, c2, d, no exception). Spawns the real node.exe and, through
/// it, npm (owner ruling 2026-12-09). The scratch root comes from TDLWorkDir and is dropped after the run. Category t4fs6 (the runner is weekly-tier: package.js takes about a minute).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_LSPB_vsix_pack.ps1 twin.</summary>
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
    /// <summary>One test per Check of the runner.</summary>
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
  System.Zip,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T4fs6.Common;

const
  ID_NOMOD = 'fixture has no node_modules';
  ID_A = '(a) package.js exits 0';
  ID_B = '(b) vsix produced';
  ID_C1 = '(c1) vsix holds extension/package.json';
  ID_C2 = '(c2) vsix holds vscode-languageclient';
  ID_D = '(d) vsix does not hold @vscode/vsce';
  ID_EXC = 'no exception';
  EXT = 'editors\vscode\drag-lint';
  PACK_MS = 1_800_000; { only against a hang: npm installs from its cache here, which took 560 s on a full machine }

function Entries(const pVsix: string): TArray<string>;
begin
  Result:= nil;
  var Z: TZipFile:= TZipFile.Create;
  try
    Z.Open(pVsix, zmRead);
    Result:= Z.FileNames;
    Z.Close;
  finally
    Z.Free;
  end;
end;

function CountPrefix(const pNames: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= 0;
  for var N: string in pNames do
    if N.StartsWith(pPrefix, True) then
      Inc(Result);
end;

/// <summary>Copies pFrom into pTo (created) recursively, skipping a top-level folder named node_modules at every level.</summary>
procedure CopyTree(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
    TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  for var D: string in TDirectory.GetDirectories(pFrom) do
    if not SameText(TPath.GetFileName(D), 'node_modules') then
      CopyTree(D, TPath.Combine(pTo, TPath.GetFileName(D)));
end;

procedure TDLT4fs6V165LspbVsixPackTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: string:= TDLWorkDir.New('vsixpack');
  try
    try
      var ExtDir: string:= TPath.Combine(Root, EXT);
      TDirectory.CreateDirectory(ExtDir);
      TFile.Copy(TDLPaths.Repo('LICENSE'), TPath.Combine(Root, 'LICENSE'));
      CopyTree(TDLPaths.Repo(EXT), ExtDir);
      FRec.Add(ID_NOMOD, not TDirectory.Exists(TPath.Combine(ExtDir, 'node_modules')));
      var R: TDLProcResult:= TS6.NodeRun([TPath.Combine(ExtDir, 'scripts\package.js')], ExtDir, PACK_MS);
      FRec.Add(ID_A, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' files=' + IntToStr(Length(TDirectory.GetFiles(ExtDir, '*', TSearchOption.soAllDirectories))) + ' src=' + TDLPaths.Repo(EXT) + ' ' + Trim(R.Both));
      var Pkg: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(ExtDir, 'package.json'), TEncoding.UTF8)) as TJSONObject;
      var Ver: string:= (if Pkg = nil then '' else Pkg.GetValue<string>('version', ''));
      Pkg.Free;
      var Vsix: string:= TPath.Combine(Root, 'dist\drag-lint-' + Ver + '.vsix');
      FRec.Add(ID_B, TFile.Exists(Vsix), Vsix);
      if TFile.Exists(Vsix) then
      begin
        var Names: TArray<string>:= Entries(Vsix);
        var Json: Integer:= CountPrefix(Names, 'extension/package.json');
        FRec.Add(ID_C1, Json > 0);
        FRec.Add(ID_C2, CountPrefix(Names, 'extension/node_modules/vscode-languageclient/') > 0);
        FRec.Add(ID_D, CountPrefix(Names, 'extension/node_modules/@vscode/vsce/') = 0);
      end;
      FRec.Add(ID_EXC, True);
    except
      on E: Exception do
        FRec.Add(ID_EXC, False, E.Message);
    end;
  finally
    TDLWorkDir.Drop(Root);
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
  TC4Registry.Add('T1V165LspbVsixPackCheck', [ID_NOMOD, ID_A, ID_B, ID_C1, ID_C2, ID_D, ID_EXC]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V165LspbVsixPackTest);

end.
