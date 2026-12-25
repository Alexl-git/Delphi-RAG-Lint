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
    /// <summary>One of two manifest copies cannot take the section: neither is written and the text names the bad one.</summary>
    [Test] procedure OneBadCopyKeepsBoth;
  end;

implementation

uses
  Winapi.Windows,  { before SysUtils, whose GetEnvironmentVariable is meant }
  System.SysUtils,
  System.IOUtils,
  DRagLint.Index.Manifest;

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

initialization
  TDUnitX.RegisterTestFixture(TDLV270Idefix27RegisterTest);

end.