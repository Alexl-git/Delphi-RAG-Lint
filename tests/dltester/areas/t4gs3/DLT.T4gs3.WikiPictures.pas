unit DLT.T4gs3.WikiPictures;

/// <summary>Guard: every picture link of docs\wiki resolves on a case-sensitive host.</summary>
/// <remarks>The wiki is read in three places: the repo view on GitHub, the GitHub wiki (tools\publish-wiki.ps1 copies
/// only the *.md files there) and the built website (which takes the file from docs\Images). Only the absolute
/// raw.githubusercontent.com form serves all three, so a relative picture link is a finding, and the path behind the
/// URL must exist in the tree with exactly that case. Links to other hosts are not checked. Category t4gs3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Picture links of docs\wiki.</summary>
  [TestFixture]
  [Category('t4gs3')]
  TDLT4gs3WikiPicturesTest = class
  public
    /// <summary>Positive control: a relative link, a wrong-case link and a missing file are each reported; a good
    /// link, another host and a link inside code are not.</summary>
    [Test] procedure ControlPlantedLinks;
    /// <summary>Every picture link of every docs\wiki page resolves; at least one link was looked at.</summary>
    [Test] procedure EveryWikiPictureResolves;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  OWN_PICTURE_RX = '^https://raw\.githubusercontent\.com/(?i:Alexl-git/Delphi-RAG-Lint)/main/([^?#]+)';
  { inside code first, so a picture link quoted as text is consumed there and never reaches the two link groups }
  PICTURE_RX = '(?ms)^[ \t]*```.*?^[ \t]*```|`[^`\r\n]*`|!\[[^\]\r\n]*\]\(\s*([^)\s]+)[^)\r\n]*\)|<img\b[^>]*?\bsrc\s*=\s*["'']([^"'']+)["'']';
  GROUP_MARKDOWN = 1;
  GROUP_HTML = 2;

/// <summary>True when pRelative (with /) names a file below pRoot with exactly this case in every segment.</summary>
function ExistsExactCase(const pRoot, pRelative: string): Boolean;
var
  Folder: string;
  Segment: string;
  Entry: string;
  Found: Boolean;
begin
  Folder := pRoot;
  for Segment in pRelative.Split(['/']) do
  begin
    Found := False;
    if TDirectory.Exists(Folder) then
      for Entry in TDirectory.GetFileSystemEntries(Folder) do
        if string.Equals(TPath.GetFileName(Entry), Segment) then  // exact case on purpose: the host that serves the picture is case-sensitive
          Found := True;
    if not Found then
      Exit(False);
    Folder := TPath.Combine(Folder, Segment);
  end;
  Result := TFile.Exists(Folder);
end;

/// <summary>The findings of one page, one line each; pSeen counts the picture links looked at.</summary>
function PageFindings(const pPage, pText, pRoot: string; var pSeen: Integer): string;  // dl:ok primitive-obsession@b3a7 -- REVIEWED 2026-12-24 a test helper with one caller shape; a record for one page would only rename the arguments
var
  Match: TMatch;
  Own: TMatch;
  Target: string;
  GroupNo: Integer;
  OwnPicture: TRegEx;
  Findings: TArray<string>;
begin
  Findings := [];
  OwnPicture := TRegEx.Create(OWN_PICTURE_RX);
  for Match in TRegEx.Matches(pText, PICTURE_RX) do
  begin
    Target := '';
    for GroupNo := GROUP_MARKDOWN to GROUP_HTML do
      if (GroupNo < Match.Groups.Count) and Match.Groups[GroupNo].Success then
        Target := Match.Groups[GroupNo].Value;
    if Target = '' then
      Continue;
    Inc(pSeen);
    Own := OwnPicture.Match(Target);
    if Own.Success then
    begin
      if not ExistsExactCase(pRoot, Own.Groups[1].Value) then
        Findings := Findings + [pPage + ': no file with this exact path: ' + Own.Groups[1].Value + sLineBreak];
    end
    else if not Target.Contains('://') then
      Findings := Findings + [pPage + ': relative picture link (the GitHub wiki has no picture files): ' + Target + sLineBreak];
  end;
  Result := string.Join('', Findings);
end;

procedure TDLT4gs3WikiPicturesTest.ControlPlantedLinks;
const
  RAW = 'https://raw.githubusercontent.com/Alexl-git/Delphi-RAG-Lint/main/';
  GOOD = 'docs/Images/quick-start/02-ide-menu.png';
var
  Seen: Integer;
  Found: string;
begin
  Seen := 0;
  Found := PageFindings('P.md',
    '![a](' + RAW + GOOD + ')' + sLineBreak +
    '![b](https://img.shields.io/badge/x.svg)' + sLineBreak +
    '`![c](images/in-code.png)`' + sLineBreak +
    '![d](images/quick-start/02-ide-menu.png)' + sLineBreak +
    '![e](' + RAW + 'docs/images/quick-start/02-ide-menu.png)' + sLineBreak +
    '<img src="' + RAW + 'docs/Images/quick-start/none.png">', TDLPaths.RepoRoot, Seen);
  Assert.AreEqual(5, Seen, 'links looked at: ' + Found);
  Assert.AreEqual(3, Integer(Length(Found.Trim.Split([sLineBreak]))), Found);
  Assert.Contains(Found, 'relative picture link (the GitHub wiki has no picture files): images/quick-start');
  Assert.Contains(Found, 'no file with this exact path: docs/images/');
  Assert.Contains(Found, 'none.png');
end;

procedure TDLT4gs3WikiPicturesTest.EveryWikiPictureResolves;
var
  Page: string;
  Found: TArray<string>;
  All: string;
  Seen: Integer;
begin
  Seen := 0;
  Found := [];
  for Page in TDirectory.GetFiles(TDLPaths.Repo('docs\wiki'), '*.md') do
    Found := Found + [PageFindings(TPath.GetFileName(Page), TFile.ReadAllText(Page), TDLPaths.RepoRoot, Seen)];
  All := string.Join('', Found);
  Assert.IsTrue(Seen > 0, 'no picture link found in docs\wiki: the pattern is broken');
  Assert.AreEqual('', All, sLineBreak + All);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT4gs3WikiPicturesTest);

end.
