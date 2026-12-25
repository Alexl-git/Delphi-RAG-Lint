unit DLT.V270idefix27.Register;

/// <summary>`register-project` on manifests that hold no section list yet (IDEFIX27, 2.7).</summary>
/// <remarks>2.6.0 refused a drag-lint.json without an "indexes" object ("manifest has no "indexes" object") after the dry run had said
/// that it would register, and the Quick Start sends a new user to this command. In-process, no engine run: DRAGLINT_MANIFEST,
/// DRAGLINT_LAYOUT and APPDATA point into a temp folder for each test, so no real manifest is read or written. Category
/// v270idefix27.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Index.ManifestWrite;

type
  /// <summary>RegisterProjectSection against one manifest text per test.</summary>
  [TestFixture]
  [Category('v270idefix27')]
  TDLV270Idefix27RegisterTest = class
  strict private
    FRoot    : string;
    FProject : string;
    FManifest: string;
    FAppData : string;
    FLayout  : string;
    FExplicit: string;
    function Register(pApply: Boolean): TRegisterResult;
    procedure RefusedUntouched(const pText, pExpect: string);
  public
    /// <summary>A project, a temp folder, and the three variables pointed into it.</summary>
    [Setup] procedure Setup;
    /// <summary>The variables get their values back; the folder is deleted.</summary>
    [TearDown] procedure TearDown;
    /// <summary>No "indexes", an "indexes" without "sections", an empty and a blank file: registered; other keys survive.</summary>
    [Test]
    [TestCase('settings only', '{"isolated":true,"settings":{"studio":"37.0"}}|"studio"', '|')]
    [TestCase('empty object', '{}|"indexes"', '|')]
    [TestCase('no sections', '{"indexes":{"outDir":"ix"}}|"outDir"', '|')]
    [TestCase('empty file', '|"indexes"', '|')]
    [TestCase('blank file', '  |"indexes"', '|')]
    procedure MissingListIsCreated(const pText, pKept: string);
    /// <summary>The dry run writes nothing and the second --apply finds the project registered.</summary>
    [Test] procedure DryRunWritesNothingAndTwiceIsOnce;
    /// <summary>Broken JSON, a root that is no object, a wrong type at "indexes" or "sections": refused with a reason and the
    /// file name, dry run and --apply alike, the file byte for byte the same.</summary>
    [Test] procedure BrokenFileIsRefusedUntouched;
    /// <summary>No manifest: layout v2 creates the roaming one, layout v1 says that none was found and writes nothing.</summary>
    [Test] procedure NoManifestAtAll;
    /// <summary>Layout v2, no manifest of its own, a drag-lint.json in the folder beside the engine's (an older version unpacked there):
    /// the engine never reads that file, so it stays as it is and the roaming manifest is created.</summary>
    [Test] procedure ANeighbourFolderIsLeftAlone;
    /// <summary>A .drag-lint.json above the project with its own "indexes" is what the engine takes the sections from: the section goes
    /// there, once, and the machine's manifest stays as it is. Without "indexes" it changes nothing.</summary>
    [Test] procedure AProjectSideListGetsTheSection;
    /// <summary>The mirror beside the engine's manifest lists the project already: only the engine's own gets the section.</summary>
    [Test] procedure AMirrorGetsNoSecondSection;
    /// <summary>One of two manifest copies cannot take the section: neither is written and the text names the bad one.</summary>
    [Test] procedure OneBadCopyKeepsBoth;
    /// <summary>The engine exe, with and without --json: 1 for a missing project file, for no manifest and for two owners, 2 for a
    /// manifest that is not JSON, 0 for a registration and for a project already registered.</summary>
    [Test] procedure TheExitCodeIsTheSameWithJson;
  end;

implementation

uses
  Winapi.Windows,  { before SysUtils, whose GetEnvironmentVariable is meant }
  System.SysUtils,
  System.IOUtils,
  DRagLint.Index.Manifest,
  DLT.Paths,
  DLT.Process;

const
  APPDATA_ENV = 'APPDATA';
  MANIFEST_NAME = 'drag-lint.json';

function TDLV270Idefix27RegisterTest.Register(pApply: Boolean): TRegisterResult;
begin
  Result:= RegisterProjectSection(TPath.Combine(FRoot, 'engine'), FProject, '', pApply);
end;

procedure TDLV270Idefix27RegisterTest.RefusedUntouched(const pText, pExpect: string);
begin
  TFile.WriteAllText(FManifest, pText, TEncoding.ASCII);
  for var Apply: Boolean:= False to True do
  begin
    var Res: TRegisterResult:= Register(Apply);
    Assert.IsTrue(Res.Outcome in [roManifestUnparsed, roFailed], pText);
    Assert.Contains(Res.Message, pExpect);
    Assert.Contains(Res.Message, FManifest);
    Assert.AreEqual(pText, TFile.ReadAllText(FManifest));
  end;
end;

procedure TDLV270Idefix27RegisterTest.Setup;
begin
  FRoot:= TPath.Combine(TPath.GetTempPath, 'idefix27-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'engine'));
  FProject:= TPath.Combine(FRoot, 'App.dproj');
  TFile.WriteAllText(FProject, '<Project/>', TEncoding.ASCII);
  FManifest:= TPath.Combine(FRoot, MANIFEST_NAME);
  FAppData := GetEnvironmentVariable(APPDATA_ENV);
  FLayout  := GetEnvironmentVariable(TInstalledLayout.LAYOUT_ENV);
  FExplicit:= GetEnvironmentVariable(TInstalledLayout.MANIFEST_ENV);
  SetEnvironmentVariable(PChar(APPDATA_ENV), PChar(TPath.Combine(FRoot, 'roaming')));
  SetEnvironmentVariable(PChar(TInstalledLayout.MANIFEST_ENV), PChar(FManifest));
end;

procedure TDLV270Idefix27RegisterTest.TearDown;

  procedure Restore(const pName, pValue: string);
  begin
    SetEnvironmentVariable(PChar(pName), if pValue = '' then nil else PChar(pValue));
  end;

begin
  Restore(APPDATA_ENV, FAppData);
  Restore(TInstalledLayout.LAYOUT_ENV, FLayout);
  Restore(TInstalledLayout.MANIFEST_ENV, FExplicit);
  TDirectory.Delete(FRoot, True);
end;

procedure TDLV270Idefix27RegisterTest.MissingListIsCreated(const pText, pKept: string);
begin
  TFile.WriteAllText(FManifest, pText, TEncoding.ASCII);
  var Res: TRegisterResult:= Register(True);
  Assert.AreEqual(Ord(roAdded), Ord(Res.Outcome), Res.Message);
  Assert.Contains(TFile.ReadAllText(FManifest), pKept);
  var Db: string;
  var Owners: TArray<string>;
  Assert.AreEqual(Ord(pdmUnique), Ord(ResolveProjectDb(TManifestIO.Load(FRoot, FRoot), FProject, Db, Owners)),
    'the written manifest owns the project');
end;

procedure TDLV270Idefix27RegisterTest.DryRunWritesNothingAndTwiceIsOnce;
const
  TEXT_BEFORE = '{"settings":{}}';
begin
  TFile.WriteAllText(FManifest, TEXT_BEFORE, TEncoding.ASCII);
  Assert.AreEqual(Ord(roAdded), Ord(Register(False).Outcome), 'the dry run says it would');
  Assert.AreEqual(TEXT_BEFORE, TFile.ReadAllText(FManifest));
  Assert.AreEqual(Ord(roAdded), Ord(Register(True).Outcome));
  Assert.AreEqual(Ord(roAlreadyOwned), Ord(Register(True).Outcome));
end;

procedure TDLV270Idefix27RegisterTest.BrokenFileIsRefusedUntouched;
begin
  RefusedUntouched('{"settings":{', 'not valid JSON');
  RefusedUntouched('[]', 'expected object');
  RefusedUntouched('{"indexes":[]}', 'expected object');
  RefusedUntouched('{"indexes":{"sections":{}}}', 'expected array');
end;

procedure TDLV270Idefix27RegisterTest.NoManifestAtAll;
begin
  SetEnvironmentVariable(PChar(TInstalledLayout.MANIFEST_ENV), nil);
  SetEnvironmentVariable(PChar(TInstalledLayout.LAYOUT_ENV), 'v1');
  var Res: TRegisterResult:= Register(True);
  Assert.AreEqual(Ord(roNoManifest), Ord(Res.Outcome), Res.Message);
  Assert.Contains(Res.Message, 'no drag-lint.json found');
  Assert.IsFalse(TDirectory.Exists(TPath.Combine(FRoot, 'roaming')), 'nothing created');
  SetEnvironmentVariable(PChar(TInstalledLayout.LAYOUT_ENV), 'v2');
  Res:= Register(True);
  Assert.AreEqual(Ord(roAdded), Ord(Res.Outcome), Res.Message);
  Assert.Contains(TFile.ReadAllText(TPath.Combine(FRoot, 'roaming\drag-lint\' + MANIFEST_NAME)), 'App.dproj');
end;

procedure TDLV270Idefix27RegisterTest.ANeighbourFolderIsLeftAlone;
const
  OLD_TEXT = '{"indexes":{"sections":[]}}';
begin
  SetEnvironmentVariable(PChar(TInstalledLayout.MANIFEST_ENV), nil);
  SetEnvironmentVariable(PChar(TInstalledLayout.LAYOUT_ENV), 'v2');
  var OldFile: string:= TPath.Combine(FRoot, 'older-version\' + MANIFEST_NAME);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(OldFile));
  TFile.WriteAllText(OldFile, OLD_TEXT, TEncoding.ASCII);
  var Res: TRegisterResult:= Register(True);
  Assert.AreEqual(Ord(roAdded), Ord(Res.Outcome), Res.Message);
  Assert.AreEqual(OLD_TEXT, TFile.ReadAllText(OldFile), 'the neighbour is not written');
  Assert.AreEqual(OldFile, string.Join('|', Res.NotRead), 'the neighbour is named');
  Assert.AreEqual(TInstalledLayout.AppDataManifestFor(TPath.Combine(FRoot, 'roaming')), string.Join('|', Res.Written), 'the file it reads is named');
  Assert.AreEqual(Ord(roAlreadyOwned), Ord(Register(True).Outcome), 'the engine reads what was written');
end;

procedure TDLV270Idefix27RegisterTest.AProjectSideListGetsTheSection;
const
  GLOBAL_TEXT = '{"indexes":{"sections":[]}}';
begin
  var LocalFile: string:= TPath.Combine(FRoot, TManifestIO.LOCAL_CONFIG_NAME);
  TFile.WriteAllText(FManifest, GLOBAL_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(LocalFile, GLOBAL_TEXT, TEncoding.ASCII);
  var Res: TRegisterResult:= Register(True);
  Assert.AreEqual(LocalFile, string.Join('|', Res.Written), Res.Message);
  Assert.AreEqual(GLOBAL_TEXT, TFile.ReadAllText(FManifest), 'not read here, not written');
  Assert.AreEqual(Ord(roAlreadyOwned), Ord(Register(True).Outcome), 'a repeat adds nothing');
  TFile.WriteAllText(LocalFile, '{"settings":{}}', TEncoding.ASCII);
  Assert.AreEqual(FManifest, string.Join('|', Register(True).Written), 'settings only: the machine manifest');
end;

procedure TDLV270Idefix27RegisterTest.AMirrorGetsNoSecondSection;
begin
  SetEnvironmentVariable(PChar(TInstalledLayout.MANIFEST_ENV), nil);
  SetEnvironmentVariable(PChar(TInstalledLayout.LAYOUT_ENV), 'v1');
  var Own: string:= TPath.Combine(FRoot, 'engine\' + MANIFEST_NAME);
  var Mirror: string:= TPath.Combine(FRoot, 'plugin\' + MANIFEST_NAME);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Mirror));
  TFile.WriteAllText(Own, '{}', TEncoding.ASCII);
  TFile.WriteAllText(Mirror, '{}', TEncoding.ASCII);
  Assert.AreEqual(Own + '|' + Mirror, string.Join('|', Register(True).Written));
  var MirrorText: string:= TFile.ReadAllText(Mirror);
  TFile.WriteAllText(Own, '{}', TEncoding.ASCII);
  Assert.AreEqual(Own, string.Join('|', Register(True).Written));
  Assert.AreEqual(MirrorText, TFile.ReadAllText(Mirror));
end;

procedure TDLV270Idefix27RegisterTest.OneBadCopyKeepsBoth;
const
  GOOD = '{"settings":{}}';
  BAD = '{"indexes":[]}';
begin
  SetEnvironmentVariable(PChar(TInstalledLayout.MANIFEST_ENV), nil);
  SetEnvironmentVariable(PChar(TInstalledLayout.LAYOUT_ENV), 'v1');
  var GoodFile: string:= TPath.Combine(FRoot, 'engine\' + MANIFEST_NAME);
  var BadFile: string:= TPath.Combine(FRoot, 'plugin\' + MANIFEST_NAME);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(BadFile));
  TFile.WriteAllText(GoodFile, GOOD, TEncoding.ASCII);
  TFile.WriteAllText(BadFile, BAD, TEncoding.ASCII);
  var Res: TRegisterResult:= Register(True);
  Assert.AreEqual(Ord(roFailed), Ord(Res.Outcome), Res.Message);
  Assert.Contains(Res.Message, BadFile);
  Assert.AreEqual(GOOD, TFile.ReadAllText(GoodFile));
  Assert.AreEqual(BAD, TFile.ReadAllText(BadFile));
end;

procedure TDLV270Idefix27RegisterTest.TheExitCodeIsTheSameWithJson;
const
  EXIT_REFUSED = 1;
  EXIT_UNPARSED = 2;

  procedure Expect(const pCase, pProject: string; pCode: Cardinal);
  begin
    for var Format: string in ['', '--json'] do
    begin
      var Args: TArray<string>:= ['register-project', pProject];
      if Format <> '' then Args:= Args + [Format];
      var Res: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, Args, FRoot);
      Assert.AreEqual(pCode, Cardinal(Res.ExitCode), pCase + ' ' + Format + ': ' + Res.StdOut + Res.StdErr);
    end;
  end;

begin
  Assert.AreEqual(EXIT_REFUSED, RegisterExitCode(roNoManifest), 'no manifest');
  Expect('named manifest missing', FProject, EXIT_UNPARSED);
  TFile.WriteAllText(FManifest, '{', TEncoding.ASCII);
  Expect('not JSON', FProject, EXIT_UNPARSED);
  TFile.WriteAllText(FManifest, '{}', TEncoding.ASCII);
  Expect('no project file', TPath.Combine(FRoot, 'Missing.dproj'), EXIT_REFUSED);
  Expect('would register', FProject, 0);
  Assert.AreEqual(Ord(roAdded), Ord(Register(True).Outcome));
  Expect('already registered', FProject, 0);
  TFile.WriteAllText(FManifest, '{"indexes":{"sections":[{"name":"A","include":["App.dproj"]},{"name":"B","include":["App.dproj"]}]}}',
    TEncoding.ASCII);
  Expect('two owners', FProject, EXIT_REFUSED);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270Idefix27RegisterTest);

end.