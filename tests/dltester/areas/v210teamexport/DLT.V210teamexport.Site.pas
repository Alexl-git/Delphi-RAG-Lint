unit DLT.V210teamexport.Site;

/// <summary>team-site: the pages of three revisions, what breaks a trend, and what the verb refuses to touch.</summary>

interface

uses
  DUnitX.TestFramework, DLT.V210teamexport.Common;

type
  /// <summary>The static pages of a store. Category v210teamexport.</summary>
  [TestFixture]
  [Category('v210teamexport')]
  TDLTeamSiteTest = class
  strict private
    FLab: TTeamLab;
    function Page(const pSite: string): string;
    function RowOf(const pSite, pRevision: string): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Three points: open, new, fixed and accepted of each revision; an accepted finding is not a fixed one.</summary>
    [Test] procedure ThreePointsInTime;
    /// <summary>Points exported in another order, by two checkouts in turn, give the same pages byte for byte.</summary>
    [Test] procedure SameBundlesSamePages;
    /// <summary>A second run over an unchanged store writes no file.</summary>
    [Test] procedure SecondRunWritesNothing;
    /// <summary>Another engine version breaks the trend, is named, and nothing counts as new or fixed.</summary>
    [Test] procedure EngineVersionBreaksTheTrend;
    /// <summary>A changed lint configuration breaks the trend; one that only moves white space does not.</summary>
    [Test] procedure ConfigurationBreaksTheTrend;
    /// <summary>Markup in a bundle shows as text.</summary>
    [Test] procedure MarkupShowsAsText;
    /// <summary>Two branches are two pages, never one trend.</summary>
    [Test] procedure BranchesAreApart;
    /// <summary>A broken bundle is named and the others are shown; a store with nothing readable fails.</summary>
    [Test] procedure BrokenBundleIsNamed;
    /// <summary>A folder with other files, and the store itself, are refused and left as they are.</summary>
    [Test] procedure ForeignFolderIsNotTouched;
    /// <summary>The page of a project that left the store is removed.</summary>
    [Test] procedure GonePageIsRemoved;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine;

const
  ONE = 'one';
  TWO = 'deeper\down\two';
  USAGE = 2;
  DASH = '&ndash;';
  BREAK_LINE = 'class="brk"';
  { cells of a revision: time, revision, errors, warnings, info, hints, open, new, fixed, accepted, lines, engine }
  CELL_OPEN = 6;
  CELL_NEW = 7;
  CELL_FIXED = 8;
  CELL_ACCEPTED = 9;

procedure TDLTeamSiteTest.Setup;
begin
  FLab:= TTeamLab.New;
end;

procedure TDLTeamSiteTest.TearDown;
begin
  TDLWorkDir.Drop(FLab.Dir);
end;

function TDLTeamSiteTest.Page(const pSite: string): string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(pSite, 'projects\App.html'), TEncoding.UTF8);
end;

{ the cells of one revision in the table of all revisions, as 'a|b|c' }
function TDLTeamSiteTest.RowOf(const pSite, pRevision: string): string;
begin
  Result:= '';
  var Text:= Page(pSite);
  for var Line in Text.Substring(Text.IndexOf('<h2>Revisions</h2>')).Split([#10]) do
    if Line.Contains('>' + pRevision + '</code>') then
      for var Cell in Line.Split(['</td>']) do
        Result:= Result + Cell.Substring(Cell.LastIndexOf('>') + 1) + '|';
  Assert.IsTrue(Result <> '', 'no row for ' + pRevision);
end;

procedure TDLTeamSiteTest.ThreePointsInTime;
begin
  FLab.ExportAll(ONE);
  var Site:= FLab.Site('html');
  var First:= RowOf(Site, 'r1').Split(['|']);
  var Second:= RowOf(Site, 'r2').Split(['|']);
  var Third:= RowOf(Site, 'r3').Split(['|']);
  Assert.AreEqual('2026-03-01 10:00', First[0]);
  Assert.AreEqual(DASH, First[CELL_NEW], 'the first has nothing before it');
  Assert.IsTrue(StrToInt(Second[CELL_NEW]) > 0, 'r2 has new findings');
  Assert.AreEqual('0', Second[CELL_FIXED], 'r2 fixes nothing');
  Assert.AreEqual(StrToInt(First[CELL_OPEN]) + StrToInt(Second[CELL_NEW]), StrToInt(Second[CELL_OPEN]), 'r2 adds up');
  Assert.AreEqual('0', Second[CELL_ACCEPTED]);
  Assert.AreEqual('1', Third[CELL_ACCEPTED], 'r3 accepts one');
  Assert.IsTrue(StrToInt(Third[CELL_FIXED]) > 0, 'r3 fixes findings');
  Assert.AreEqual(StrToInt(Second[CELL_OPEN]) + StrToInt(Third[CELL_NEW]) - StrToInt(Third[CELL_FIXED]) - 1, StrToInt(Third[CELL_OPEN]),
    'the accepted one is neither open nor fixed');
  Assert.Contains(Page(Site), '1 finding of the previous revision is now accepted');
  Assert.DoesNotContain(Page(Site), BREAK_LINE, 'three comparable runs');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Site, 'index.html')), '<a href="projects/App.html">App</a>');
end;

procedure TDLTeamSiteTest.SameBundlesSamePages;
begin
  FLab.ExportAll(ONE);
  var First:= FLab.Site('html1');
  TDirectory.Delete(FLab.Store, True);
  for var Point in [3, 1, 2] do
  begin
    var Checkout:= if Point = 1 then ONE else TWO;
    FLab.SetPoint(Checkout, Point);
    Assert.AreEqual(0, FLab.Export(Checkout, Point), 'team-export');
  end;
  var Second:= FLab.Site('html2');
  var Count:= 0;
  for var FileName in TDirectory.GetFiles(First, '*', TSearchOption.soAllDirectories) do
  begin
    Inc(Count);
    Assert.AreEqual(TFile.ReadAllText(FileName), TFile.ReadAllText(Second + FileName.Substring(Length(First))), FileName);
  end;
  Assert.AreEqual(4, Count, 'control: marker, style sheet, list and project page');
end;

procedure TDLTeamSiteTest.SecondRunWritesNothing;
begin
  FLab.ExportAll(ONE);
  var Site:= FLab.Site('html');
  Assert.Contains(TDLEngine.Run(['team-site', '--store', FLab.Store, '--output', Site], FLab.Dir).StdOut, '(0 file(s) written, 0 removed)');
end;

procedure TDLTeamSiteTest.EngineVersionBreaksTheTrend;
begin
  FLab.ExportAll(ONE);
  PatchZip(FLab.BundleFile(1), 'bundle.json', '"engine_version":"', '"engine_version":"0.');
  var Site:= FLab.Site('html');
  Assert.Contains(Page(Site), BREAK_LINE);
  Assert.Contains(Page(Site), 'engine version 0.');
  Assert.Contains(RowOf(Site, 'r2'), '|' + DASH + '|' + DASH + '|', 'r2 is not compared');
  Assert.DoesNotContain(RowOf(Site, 'r3'), DASH, 'r3 is: r2 and r3 ran alike');
  PatchZip(FLab.BundleFile(2), 'bundle.json', '"engine_version":"', '"engine_version":"0.');
  Assert.Contains(Page(FLab.Site('html')), 'Not compared with the previous revision', 'the latest revision is after the break');
end;

procedure TDLTeamSiteTest.ConfigurationBreaksTheTrend;
begin
  FLab.SetPoint(ONE, 1);
  var Config:= TPath.Combine(FLab.ProjectDir(ONE), 'drag-lint-lint.json');
  TFile.WriteAllText(Config, '{"disabled":["todo-comment"]}');
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'team-export');
  TFile.WriteAllText(Config, '{'#13#10'  "disabled": [ "todo-comment" ]'#13#10'}');
  Assert.AreEqual(0, FLab.Export(ONE, 2), 'team-export');
  Assert.DoesNotContain(Page(FLab.Site('html')), BREAK_LINE, 'white space');
  TFile.WriteAllText(Config, '{"disabled":["todo-comment"],"thresholds":{"too-long-method":500}}');
  Assert.AreEqual(0, FLab.Export(ONE, 3), 'team-export');
  var Text:= Page(FLab.Site('html'));
  Assert.Contains(Text, BREAK_LINE);
  Assert.Contains(Text, 'another lint configuration');
end;

procedure TDLTeamSiteTest.MarkupShowsAsText;
begin
  FLab.ExportAll(ONE);
  { the fixed findings of r3 are shown with the messages of r2 }
  PatchZip(FLab.BundleFile(2), 'findings.jsonl', '"message":"', '"message":"<script>alert(1)</script>');
  PatchZip(FLab.BundleFile(3), 'bundle.json', '"branch":""', '"branch":"","author":"<img src=x onerror=1>"');
  PatchZip(FLab.BundleFile(3), 'bundle.json', '"revision":"r3"', '"revision":"r\"><b>33333"');
  var Text:= Page(FLab.Site('html'));
  Assert.Contains(Text, '&lt;script&gt;alert(1)', 'control: the message is on the page');
  Assert.Contains(Text, '&lt;img src=x', 'control: the author is on the page');
  Assert.DoesNotContain(Text, '<script');
  Assert.DoesNotContain(Text, '<img');
  Assert.DoesNotContain(Text, '<b>33333');
end;

procedure TDLTeamSiteTest.BranchesAreApart;
begin
  FLab.SetPoint(ONE, 1);
  Assert.AreEqual(0, FLab.Export(ONE, 1, ['--branch', 'main']), 'main');
  Assert.AreEqual(0, FLab.Export(ONE, 1, ['--branch', 'feature/x']), 'feature/x');
  var Site:= FLab.Site('html');
  Assert.AreEqual(2, Integer(Length(TDirectory.GetFiles(TPath.Combine(Site, 'projects')))), 'two pages');
  Assert.IsTrue(TFile.Exists(TPath.Combine(Site, 'projects\App~main.html')));
end;

procedure TDLTeamSiteTest.BrokenBundleIsNamed;
begin
  FLab.ExportAll(ONE);
  TFile.WriteAllText(FLab.BundleFile(2), 'no zip');
  var Site:= TPath.Combine(FLab.Dir, 'html');
  var Run:= TDLEngine.Run(['team-site', '--store', FLab.Store, '--output', Site], FLab.Dir);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'r2.zip');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Site, 'index.html')), 'r2.zip');
  Assert.Contains(RowOf(Site, 'r3'), '2026-03-03');
  TFile.Delete(FLab.BundleFile(1));
  TFile.Delete(FLab.BundleFile(3));
  Assert.AreEqual(1, TDLEngine.Run(['team-site', '--store', FLab.Store, '--output', Site + '2'], FLab.Dir).ExitCode);
  Assert.IsFalse(TDirectory.Exists(Site + '2'), 'nothing is written');
end;

procedure TDLTeamSiteTest.ForeignFolderIsNotTouched;
begin
  FLab.SetPoint(ONE, 1);
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'team-export');
  var Other:= TPath.Combine(FLab.Dir, 'other');
  TDirectory.CreateDirectory(Other);
  TFile.WriteAllText(TPath.Combine(Other, 'index.html'), 'mine');
  Assert.AreEqual(USAGE, TDLEngine.Run(['team-site', '--store', FLab.Store, '--output', Other], FLab.Dir).ExitCode);
  Assert.AreEqual('mine', TFile.ReadAllText(TPath.Combine(Other, 'index.html')));
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFileSystemEntries(Other))));
  Assert.AreEqual(USAGE, TDLEngine.Run(['team-site', '--store', FLab.Store, '--output', FLab.Store], FLab.Dir).ExitCode, 'the store');
  Assert.AreEqual(USAGE, TDLEngine.Run(['team-site', '--store', FLab.Store], FLab.Dir).ExitCode, 'no --output');
end;

procedure TDLTeamSiteTest.GonePageIsRemoved;
begin
  FLab.SetPoint(ONE, 1);
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'App');
  Assert.AreEqual(0, FLab.Export(ONE, 1, ['--name', 'Other']), 'Other');
  var Site:= FLab.Site('html');
  Assert.IsTrue(TFile.Exists(TPath.Combine(Site, 'projects\Other.html')), 'control');
  TDirectory.Delete(TPath.Combine(FLab.Store, 'Other'), True);
  FLab.Site('html');
  Assert.IsFalse(TFile.Exists(TPath.Combine(Site, 'projects\Other.html')));
  Assert.IsTrue(TFile.Exists(TPath.Combine(Site, 'projects\App.html')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTeamSiteTest);

end.
