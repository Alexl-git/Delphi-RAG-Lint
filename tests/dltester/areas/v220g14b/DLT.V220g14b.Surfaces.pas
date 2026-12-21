unit DLT.V220g14b.Surfaces;

/// <summary>The 2.2 follow-up of the graph surfaces: the IDE shows the pages in the Chart window (browser as fallback), the
/// explorer map can be coloured by community, VS Code lists the communities.</summary>
/// <remarks>The IDE window needs RAD Studio and a hand check; the source wiring, the page and the VS Code flow are checked here.
/// Category v220g14b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The three follow-up items.</summary>
  [TestFixture]
  [Category('v220g14b')]
  TDLV220G14BTest = class
  strict private
    FFx: TT4e7Fx;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Both IDE items show their page in the Chart window; only without it the default browser opens.</summary>
    [Test] procedure IdeUsesTheChartWindow;
    /// <summary>The explorer page has the Communities toggle; the page stays 7-bit and has no second page of its own.</summary>
    [Test] procedure ExplorerMapHasCommunitiesToggle;
    /// <summary>The VS Code flow: communities.test.js passes.</summary>
    [Test] procedure VsCodeCommunities;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Explframe.Fixture,
  DLT.T4fs6.Common;

const
  ASCII_LIMIT = 128;

procedure TDLV220G14BTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v220g14b');
end;

procedure TDLV220G14BTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLV220G14BTest.IdeUsesTheChartWindow;
begin
  var Source:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Editor.pas'), TEncoding.ANSI);
  var Show:= TRegEx.Match(Source, '(?ms)^procedure ShowGraphPage\(.*?^end;').Value;
  Assert.IsTrue(Show <> '', 'ShowGraphPage exists');
  Assert.IsTrue(Show.IndexOf('ChartPanelAvailable') < Show.IndexOf('ShowChartBundle'), 'chart window first');
  Assert.IsTrue(Show.IndexOf('ShowChartBundle') < Show.IndexOf('ShellExecute(0'), 'browser is the fallback');
  Assert.IsFalse(TRegEx.IsMatch(Source, '(?m)^procedure ShowPageInBrowser\('), 'the browser-only helper is gone');
  for var Name in ['InvokeInteractiveGraph', 'InvokeCommunities'] do
  begin
    var Body:= TRegEx.Match(Source, '(?ms)^procedure ' + Name + '\(.*?^end;').Value;
    Assert.Contains(Body, 'ShowGraphPage(', Name);
    Assert.DoesNotContain(Body, 'ShowPageInBrowser', Name);
  end;
end;

procedure TDLV220G14BTest.ExplorerMapHasCommunitiesToggle;
begin
  TExplorerFixture.IndexShop(FFx, FFx.Db);
  var Page:= FFx.P('shop.explorer.html');
  var Res:= FFx.Run(['explorer', '--db', FFx.Db, '--output', Page]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  var Html:= TFile.ReadAllText(Page, TEncoding.ANSI);
  Assert.Contains(Html, 'id="colour"', 'positive control: the colour choice is still there');
  Assert.Contains(Html, '<input type="checkbox" id="comm">', 'the toggle');
  Assert.Contains(Html, 'comm.checked', 'the script reads it');
  Assert.Contains(Html, '.box.c0 rect', 'the community colours');
  for var C in Html do
    Assert.IsTrue(Ord(C) < ASCII_LIMIT, 'page is 7-bit');
end;

procedure TDLV220G14BTest.VsCodeCommunities;
begin
  var Res:= TS6.NodeRun([TDLPaths.Repo('editors\vscode\drag-lint\test\communities.test.js')]);
  Assert.AreEqual<Integer>(0, Res.ExitCode, Res.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220G14BTest);

end.
