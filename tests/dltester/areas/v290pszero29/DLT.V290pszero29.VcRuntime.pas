unit DLT.V290pszero29.VcRuntime;

/// <summary>The release carries the Microsoft C runtime and exactly the tested engine: build\PeImports.ps1 reads the imports of the
/// parser DLLs, build\VcRuntime.ps1 adds a signed runtime of the right bitness and fails loudly without one, the pack script
/// refuses an engine whose hash is wrong or missing before any other work, and pack, Build-Installer and drag-lint.iss use them.</summary>
/// <remarks>Twin of tests\autotest\run_pack_vcruntime_guard.ps1: 29 checks = 29 tests, the same labels. Sections B and C need the
/// Visual Studio redist folder, as the pack does; without it they fail. Category v290pszero29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pack_vcruntime_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v290pszero29')]
  TDLPz29VcRuntimeTest = class
  strict private
    FRec: TC4Rec;
    FWork: string;
    procedure CheckRuntime;
    procedure CheckPack;
    procedure CheckTexts;
  public
    /// <summary>Runs the four sections once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">The runner's label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Pz29VcRuntimeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.WorkDir,
  DLT.V290pszero29.Common;

type
  { one product script that must hold a line }
  TTextRule = record
    Title: string;
    Script: string;
    Pattern: string;
  end;

const
  PWSH = 'pwsh.exe';
  RUNTIME = 'vcruntime140.dll';
  PARSERS: array[0..2] of string = ('tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll');
  ARCHS: array[0..1] of string = ('x64', 'x86');
  DLL_DIRS: array[0..1] of string = ('third_party\dll-win64', 'third_party\dll-win32');
  PACK = 'build\pack-lint-release.ps1';
  INSTALLER = 'installer\Build-Installer.ps1';
  ID_A_TEXT = 'A control: a text file is refused as a PE image';
  ID_C_FOLDER = 'C missing redist folder: throws';
  ID_C_UNSIGNED = 'C unsigned runtime: throws';
  ID_C_BITNESS = 'C wrong bitness: throws';
  ID_C_NOTHING = 'C nothing was copied by the failed runs';
  ID_D_WRONG = 'D wrong hash: exit 1, both hashes named';
  ID_D_MISSING = 'D hash missing: exit 1';
  ID_D_RIGHT = 'D control: right hash gets past the check (stops at the WWW check)';
  ID_E_GIT = 'E the runtime is not taken from git';
  SHA256_CHARS = 64;
  TEXTS: array[0..6] of TTextRule = (
    (Title: 'pack stages the runtime'; Script: PACK; Pattern: 'Add-VcRuntime -Stage \$stg -Arch \$arch'),
    (Title: 'pack verifies vcruntime140.dll in the finished win64 zip'; Script: PACK; Pattern: 'foreach \(\$need in .*''vcruntime140\.dll'''),
    (Title: 'pack re-checks the packed engine'; Script: PACK; Pattern: 'Assert-EngineHash \(Join-Path \$stg'),
    (Title: 'setup ships it in bin\'; Script: 'installer\drag-lint.iss';
      Pattern: '^Source: "\{#VcRedistDir\}\\vcruntime140\.dll";\s+DestDir: "\{app\}\\bin";.*Components: core'),
    (Title: 'Build-Installer checks signature and bitness'; Script: INSTALLER; Pattern: 'Assert-VcRuntimeFile .*''x64'''),
    (Title: 'Build-Installer checks nothing else is missing'; Script: INSTALLER; Pattern: 'Get-VcRuntimeNeeded \$binPe'),
    (Title: 'Build-Installer can pin the engine'; Script: INSTALLER; Pattern: 'if \(\$h -ne \$EngineSha256\) \{ throw'));

function ImportId(const pDll: string): string;
begin
  Result:= 'A ' + pDll + ' (x64) imports vcruntime140.dll';
end;

function StageIds(const pArch: string): TArray<string>;
begin
  Result:= ['B ' + pArch + ' control: before, vcruntime140.dll is reported missing', 'B ' + pArch + ' vcruntime140.dll added',
    'B ' + pArch + ' it is signed by Microsoft and ' + pArch, 'B ' + pArch + ' nothing is missing afterwards', 'B ' + pArch + ' a second run adds nothing'];
end;

function AllIds: TArray<string>;
begin
  Result:= nil;
  for var D: string in PARSERS do
    Result:= Result + [ImportId(D)];
  Result:= Result + [ID_A_TEXT];
  for var A: string in ARCHS do
    Result:= Result + StageIds(A);
  Result:= Result + [ID_C_FOLDER, ID_C_UNSIGNED, ID_C_BITNESS, ID_C_NOTHING, ID_D_WRONG, ID_D_MISSING, ID_D_RIGHT];
  for var T: TTextRule in TEXTS do
    Result:= Result + ['E ' + T.Title];
  Result:= Result + [ID_E_GIT];
end;

procedure TDLPz29VcRuntimeTest.CheckRuntime;
const
  CALLS_PER_DLL = 2;
begin
  var Dll64: string:= TDLPaths.Repo(DLL_DIRS[0]);
  var Calls: TArray<string>:= nil;
  for var D: string in PARSERS do
  begin
    var Q: string:= TPsSubject.Quote(TPath.Combine(Dll64, D));
    Calls:= Calls + ['Get-PeMachine ' + Q, 'Get-PeImports ' + Q];
  end;
  var TextFile: string:= TPath.Combine(FWork, 'text.txt');
  TFile.WriteAllText(TextFile, 'a text, not an image', TEncoding.ASCII);
  Calls:= Calls + ['Get-PeImports ' + TPsSubject.Quote(TextFile)];
  var StageAt: Integer:= Length(Calls);
  for var I: Integer:= 0 to High(ARCHS) do
  begin
    var Stage: string:= TPath.Combine(FWork, 'stage-' + ARCHS[I]);
    TDirectory.CreateDirectory(Stage);
    for var D: string in PARSERS do
      TFile.Copy(TPath.Combine(TDLPaths.Repo(DLL_DIRS[I]), D), TPath.Combine(Stage, D), True);
    var Need: string:= 'Get-VcRuntimeNeeded @(Get-ChildItem ' + TPsSubject.Quote(Stage) + ' -File | ForEach-Object FullName)';
    var Add: string:= 'Add-VcRuntime -Stage ' + TPsSubject.Quote(Stage) + ' -Arch ' + ARCHS[I];
    Calls:= Calls + [Need, Add, 'Assert-VcRuntimeFile ' + TPsSubject.Quote(TPath.Combine(Stage, RUNTIME)) + ' ' + ARCHS[I], Need, Add];
  end;
  var Bare: string:= TPath.Combine(FWork, 'bare');
  var Fake: string:= TPath.Combine(FWork, 'fakeredist');
  TDirectory.CreateDirectory(Bare);
  TDirectory.CreateDirectory(Fake);
  TFile.Copy(TPath.Combine(Dll64, PARSERS[0]), TPath.Combine(Bare, PARSERS[0]), True);
  TFile.Copy(TPath.Combine(Dll64, PARSERS[0]), TPath.Combine(Fake, RUNTIME), True);
  var AddBare: string:= 'Add-VcRuntime -Stage ' + TPsSubject.Quote(Bare) + ' -Arch x64 -RedistDir ';
  var FailAt: Integer:= Length(Calls);
  Calls:= Calls + [AddBare + TPsSubject.Quote(TPath.Combine(FWork, 'nope')), AddBare + TPsSubject.Quote(Fake),
    'Assert-VcRuntimeFile ' + TPsSubject.Quote(TPath.Combine(FWork, 'stage-x86\' + RUNTIME)) + ' x64'];

  var A: TArray<TPsAnswer>:= TPsSubject.Ask(PWSH, FWork, TDLPaths.Repo('build\VcRuntime.ps1'), Calls);
  for var I: Integer:= 0 to High(PARSERS) do
  begin
    var Machine: TPsAnswer:= A[I * CALLS_PER_DLL];
    var Imports: TPsAnswer:= A[I * CALLS_PER_DLL + 1];
    FRec.Add(ImportId(PARSERS[I]), SameText(Machine.Item(0), 'x64') and Imports.Has(RUNTIME), Machine.Text + ' ' + Imports.Text);
  end;
  FRec.Add(ID_A_TEXT, A[StageAt - 1].Threw('not a PE image'), A[StageAt - 1].Text);
  for var Arch: string in ARCHS do
  begin
    var Ids: TArray<string>:= StageIds(Arch);
    FRec.Add(Ids[0], A[StageAt].Has(RUNTIME), A[StageAt].Text);
    FRec.Add(Ids[1], A[StageAt + 1].Has(RUNTIME), A[StageAt + 1].Text);
    FRec.Add(Ids[2], A[StageAt + 2].Error = '', A[StageAt + 2].Text);
    FRec.Add(Ids[3], (A[StageAt + 3].Values = nil) and (A[StageAt + 3].Error = ''), A[StageAt + 3].Text);
    FRec.Add(Ids[4], (A[StageAt + 4].Values = nil) and (A[StageAt + 4].Error = ''), A[StageAt + 4].Text);
    Inc(StageAt, Length(Ids));
  end;
  FRec.Add(ID_C_FOLDER, A[FailAt].Threw('no vcruntime140\.dll'), A[FailAt].Text);
  FRec.Add(ID_C_UNSIGNED, A[FailAt + 1].Threw('not validly signed'), A[FailAt + 1].Text);
  FRec.Add(ID_C_BITNESS, A[FailAt + 2].Threw('is x86, expected x64'), A[FailAt + 2].Text);
  FRec.Add(ID_C_NOTHING, not TFile.Exists(TPath.Combine(Bare, RUNTIME)));
end;

{ A folder that holds only the pack script: the engine check comes first. }
procedure TDLPz29VcRuntimeTest.CheckPack;
begin
  var Script: string:= TPath.Combine(FWork, 'repo\' + PACK);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Script));
  TFile.Copy(TDLPaths.Repo(PACK), Script, True);
  var Engine: string:= TPath.Combine(FWork, 'engine.exe');
  TFile.WriteAllText(Engine, 'not really an engine', TEncoding.ASCII);
  var Hash: string:= TTwinKit.HashOf(Engine).ToUpper;
  var Base: TArray<string>:= ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', Script, '-Version', '0.0.0-test', '-SkipBuild', '-NoProfileInstall', '-EngineExe', Engine];
  var R: TDLProcResult:= TDLProcess.Run(PWSH, Base + ['-EngineSha256', string.Create('0', SHA256_CHARS)], FWork);
  FRec.Add(ID_D_WRONG, (R.ExitCode = 1) and R.Both.Contains(Hash) and TPsSubject.Match(R.Both, 'PACK REFUSED'), R.Both);
  R:= TDLProcess.Run(PWSH, Base, FWork);
  FRec.Add(ID_D_MISSING, (R.ExitCode = 1) and TPsSubject.Match(R.Both, 'go together'), R.Both);
  R:= TDLProcess.Run(PWSH, Base + ['-EngineSha256', Hash], FWork);
  FRec.Add(ID_D_RIGHT, TPsSubject.Match(R.Both, 'index\.json is missing') and not TPsSubject.Match(R.Both, 'expected'), R.Both);
end;

procedure TDLPz29VcRuntimeTest.CheckTexts;
begin
  for var T: TTextRule in TEXTS do
  begin
    var Found: Boolean:= False;
    for var L: string in TFile.ReadAllLines(TDLPaths.Repo(T.Script)) do
      Found:= Found or TPsSubject.Match(L, T.Pattern);
    FRec.Add('E ' + T.Title, Found, 'no line matches ' + T.Pattern);
  end;
  var Git: TDLProcResult:= TDLProcess.Run('git.exe', ['-C', TDLPaths.RepoRoot, 'ls-files', 'third_party/dll-win64/' + RUNTIME], FWork);
  FRec.Add(ID_E_GIT, (Git.ExitCode = 0) and (Git.StdOut.Trim = ''), Git.Both);
end;

procedure TDLPz29VcRuntimeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FWork:= TDLWorkDir.New('pz29vcrt');
  try
    CheckRuntime;
    CheckPack;
    CheckTexts;
  finally
    TDLWorkDir.Drop(FWork);
  end;
end;

procedure TDLPz29VcRuntimeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPz29VcRuntimeTest.Pz29VcRuntimeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Pz29VcRuntimeCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLPz29VcRuntimeTest);

end.
