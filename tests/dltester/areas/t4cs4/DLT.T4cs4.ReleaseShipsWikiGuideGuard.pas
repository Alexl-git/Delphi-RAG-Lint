unit DLT.T4cs4.ReleaseShipsWikiGuideGuard;

/// <summary>Twin of run_release_ships_wiki_guide_guard.ps1: docs\wiki\Wiki-Blocks-Authoring.md must be copied into the release zip by build\pack-lint-release.ps1 and shipped by installer\drag-lint.iss. STATIC: the source file exists, one line of the pack script matches `Copy-Item.*Wiki-Blocks-Authoring\.md.*$stg` and one line of the installer script matches the `Source: ... DestDir: "{app}\docs"` entry; each assertion is also re-run on the script text with the matching lines removed and must find nothing (the runner's "control").</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1. No engine and no child process: pure file reads. The controls are as in the runner: the pattern is run over the lines that do NOT match it, so they are true by construction (a note for the lane controller). Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_release_ships_wiki_guide_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4ReleaseShipsWikiGuideGuardTest = class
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
    procedure T1WikiGuideCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths;

const
  ID_SRC = 'source docs\wiki\Wiki-Blocks-Authoring.md exists';
  ID_PACK = 'pack copies the guide into the zip';
  ID_PACK_CTL = 'control: pack copies the guide into the zip fails when the line is removed';
  ID_ISS = 'installer ships the guide';
  ID_ISS_CTL = 'control: installer ships the guide fails when the line is removed';
  RX_PACK = 'Copy-Item.*Wiki-Blocks-Authoring\.md.*\$stg';
  RX_ISS = '^\s*Source:.*Wiki-Blocks-Authoring\.md.*DestDir:\s*"\{app\}[\\]docs"';

/// <summary>The runner's pair of checks for one file: the pattern is found, and is NOT found in the lines that do not match it.</summary>
procedure CheckFile(pRec: TC4Rec; const pId, pCtlId, pRelPath, pRx: string);
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(pRelPath));
  var Hits: Integer:= 0;
  var Kept: TArray<string>:= nil;
  for var L: string in Lines do
    if C4Rx(L, pRx) then
      Inc(Hits)
    else
      Kept:= Kept + [L];
  var Left: Integer:= 0;
  for var K: string in Kept do
    if C4Rx(K, pRx) then
      Inc(Left);
  pRec.Add(pId, Hits >= 1, 'no line matches ' + pRx);
  pRec.Add(pCtlId, Left = 0, 'still passes with the line removed');
end;

procedure TDLT4cs4ReleaseShipsWikiGuideGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FRec.Add(ID_SRC, TFile.Exists(TDLPaths.Repo('docs\wiki\Wiki-Blocks-Authoring.md')), 'source missing');
  CheckFile(FRec, ID_PACK, ID_PACK_CTL, 'build\pack-lint-release.ps1', RX_PACK);
  CheckFile(FRec, ID_ISS, ID_ISS_CTL, 'installer\drag-lint.iss', RX_ISS);
end;

procedure TDLT4cs4ReleaseShipsWikiGuideGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4ReleaseShipsWikiGuideGuardTest.T1WikiGuideCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WikiGuideCheck', [ID_SRC, ID_PACK, ID_PACK_CTL, ID_ISS, ID_ISS_CTL]);
  TDUnitX.RegisterTestFixture(TDLT4cs4ReleaseShipsWikiGuideGuardTest);

end.
