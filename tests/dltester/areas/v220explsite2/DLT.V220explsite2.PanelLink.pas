unit DLT.V220explsite2.PanelLink;

/// <summary>explorer page: the wiki links reach the details panel, and the page script still parses.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>ExplorerPageHtml with and without the map of wiki links.</summary>
  [TestFixture]
  [Category('v220explsite2')]
  TDLExplorerPanelLinkTest = class
  public
    /// <summary>With a link map the page carries it as data and the panel script reads it; without one neither is there.</summary>
    [Test] procedure PanelCarriesTheLinkMap;
    /// <summary>The link map is data: a closing script tag inside it cannot end the data element.</summary>
    [Test] procedure LinkMapCannotCloseItsElement;
    /// <summary>The script of a page with a link map passes node --check. Skipped where node is not installed.</summary>
    [Test] procedure ScriptParses;
  end;

implementation

uses
  DLT.Temp,
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Explframe.Fixture,
  DRagLint.Explorer.TourHtml,
  DRagLint.Explorer.Page;

const
  LINKS = '{"unit=core/Book.pas":"units/book.html","area=core":"areas/core.html"}';
  DATA_TAG = '<script type="application/json" id="wiki-links">';
  PANEL_TEXT = 'Read in the wiki';

function PageWith(const pLinks: string): string;
begin
  var Model:= TExplorerFixture.SampleModel;
  Result:= ExplorerPageHtml(Model, TourHtml(Model), pLinks);
end;

procedure TDLExplorerPanelLinkTest.PanelCarriesTheLinkMap;
begin
  var Page:= PageWith(LINKS);
  Assert.Contains(Page, DATA_TAG + LINKS + '</script>', 'the link map is in the page');
  Assert.Contains(Page, PANEL_TEXT, 'the panel script names the link');
  Assert.IsTrue(Page.IndexOf(DATA_TAG) < Page.IndexOf(PANEL_TEXT), 'the data stands before the script that reads it');
  var Plain:= PageWith('');
  Assert.DoesNotContain(Plain, 'id="wiki-links"', 'control: no link map, no data element');
end;

procedure TDLExplorerPanelLinkTest.LinkMapCannotCloseItsElement;
begin
  var Page:= PageWith('{"unit=a":"</script><b>"}');
  Assert.DoesNotContain(Page, '"</script><b>"', 'the closing tag is written as text');
  Assert.Contains(Page, '\u003c/script>');
end;

procedure TDLExplorerPanelLinkTest.ScriptParses;
begin
  var Node:= 'C:\Program Files\nodejs\node.exe';  // dl:ok hardcoded-absolute-path@090d -- REVIEWED 2026-12-21 LZ22-7: fixture value
  if not FileExists(Node) then
    Assert.Pass('SKIP: node is not installed');
  var Page:= PageWith(LINKS);
  var Scripts:= TRegEx.Matches(Page, '<script>(.*?)</script>', [roSingleLine]);
  Assert.IsTrue(Scripts.Count > 0, 'control: the page has script');
  var File_:= TPath.Combine(TDLTemp.NewTestDir('v220explsite2', 'panellink'), 'v220explsite2-' + IntToStr(GetCurrentProcessId) + '.js');
  try
    TFile.WriteAllText(File_, Scripts[Scripts.Count - 1].Groups[1].Value, TEncoding.UTF8);
    var Res:= TDLProcess.Run(Node, ['--check', File_], TDLTemp.NewTestDir('v220explsite2', 'panellink'), 30000);  // dl:ok large-magic-number@4cc9 -- REVIEWED 2026-12-21 LZ22-7: fixture value
    Assert.AreEqual(0, Res.ExitCode, Res.Both);
  finally
    TFile.Delete(File_);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerPanelLinkTest);

end.
