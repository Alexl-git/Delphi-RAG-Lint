unit DLT.T4fs19.ReviewmarkerYadfMirror;

/// <summary>Twin of run_reviewmarker_yadf_mirror.ps1 (INBOX-yadf-share-review-marker-hash): YADF's vendored copy of the review-marker unit (C:\Projects\YADF\vendor\drag-lint\DRagLint.Lint.ReviewMarker.pas) must stay byte-identical to this repo's src\lint\DRagLint.Lint.ReviewMarker.pas; a missing mirror is a LOUD skip (YADF is a separate repo), a missing or stub source is a failure, and the mirror must still export HashWindow and NormalizedIsLoneKeyword and stay pure (SysUtils + Hash only).</summary>
/// <remarks>Twin of run_reviewmarker_yadf_mirror.ps1, check for check (6 checks: source exists; source non-trivial; mirror byte-identical (SHA-256); HashWindow; NormalizedIsLoneKeyword; pure uses). Reads both files read-only, no engine and no database. The mirror arm runs only when the mirror file exists (otherwise the runner's SKIP arm: no mirror check is recorded). KNOWN-RED on the 1.67 seed run when the YADF mirror has drifted: the identity check then fails here exactly as in the runner. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reviewmarker_yadf_mirror.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19ReviewmarkerYadfMirrorTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19MirrorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.Paths;

const
  MirrorPath = 'C:\Projects\YADF\vendor\drag-lint\DRagLint.Lint.ReviewMarker.pas';  // dl:ok hardcoded-absolute-path@37f2 -- REVIEWED 2026-12-09 DTEST4F: the runner checks this exact YADF vendor path; the twin must read the same real file, read-only
  MinSourceBytes = 10000;
  HashShown = 12;
  SkipId = 'SKIP YADF mirror not present on this machine (YADF is a separate repo; nothing to compare, NOT a pass of the drift check)';

/// <summary>SHA-256 of a file as upper-case hex (Get-FileHash).</summary>
function FileSha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath, THashSHA2.TSHA2Version.SHA256).ToUpper;
end;

procedure TDLT4fs19ReviewmarkerYadfMirrorTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Src: string:= TDLPaths.Repo('src\lint\DRagLint.Lint.ReviewMarker.pas');
  // POSITIVE CONTROL: the source side is always present, so its absence is a real failure.
  FRec.Add('source unit exists', TFile.Exists(Src), Src);
  if TFile.Exists(Src) then
  begin
    var Size: Int64:= TFile.GetSize(Src);
    FRec.Add('source unit is non-trivial (not an empty/stub file)', Size > MinSourceBytes, IntToStr(Size) + ' bytes');
  end;
  if not TFile.Exists(MirrorPath) then
  begin
    // the runner prints a loud [SKIP] naming the path (not a pass of the drift check); no mirror check runs
    FRec.Add(SkipId, True, 'looked for: ' + MirrorPath);
    Exit;
  end;
  if TFile.Exists(Src) then
  begin
    var HSrc: string:= FileSha(Src);
    var HMir: string:= FileSha(MirrorPath);
    FRec.Add('YADF mirror is byte-identical to src\lint\DRagLint.Lint.ReviewMarker.pas', HSrc = HMir,
      'src=' + HSrc.Substring(0, HashShown) + ' mirror=' + HMir.Substring(0, HashShown) + ' -- re-copy the file; do not hand-merge');
    var Txt: string:= TFile.ReadAllText(MirrorPath);
    FRec.Add('mirror exports HashWindow', TRegEx.IsMatch(Txt, 'class function HashWindow', [roIgnoreCase]));
    FRec.Add('mirror exports NormalizedIsLoneKeyword', TRegEx.IsMatch(Txt, 'NormalizedIsLoneKeyword', [roIgnoreCase]));
    FRec.Add('mirror stayed pure (SysUtils + Hash only)', TRegEx.IsMatch(Txt, 'interface\s*uses\s*System\.SysUtils,\s*System\.Hash;', [roIgnoreCase, roSingleLine]));
  end;
end;

procedure TDLT4fs19ReviewmarkerYadfMirrorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19ReviewmarkerYadfMirrorTest.T1S19MirrorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= ['source unit exists', 'source unit is non-trivial (not an empty/stub file)'];
  var Tail: TArray<string>:= [SkipId];
  if TFile.Exists(MirrorPath) then
    Tail:= ['YADF mirror is byte-identical to src\lint\DRagLint.Lint.ReviewMarker.pas', 'mirror exports HashWindow', 'mirror exports NormalizedIsLoneKeyword',
      'mirror stayed pure (SysUtils + Hash only)'];
  Ids:= Ids + Tail;
  TC4Registry.Add('T1S19MirrorCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4fs19ReviewmarkerYadfMirrorTest);

end.
