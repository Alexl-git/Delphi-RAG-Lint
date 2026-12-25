unit DLT.V270docsite27.SourcePages;

/// <summary>`site --source`: a page with the highlighted text of each unit.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V270docsite27.Fixture;

type
  /// <summary>The pages, their links, and the folder they live in.</summary>
  [TestFixture]
  [Category('v270docsite27')]
  TDLSiteSourcePagesTest = class
  strict private
    FFx: TDocSiteFx;
    function Line(const pPage: string; pNumber: Integer): string;
  public
    /// <summary>Writes and indexes the project.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without the flag there is no source folder and no link to one.</summary>
    [Test] procedure NothingWithoutTheFlag;
    /// <summary>One anchor per line; a type and a method link to their entries, a routine of the implementation section to its
    /// line; a parameter is not linked.</summary>
    [Test] procedure NamesAreLinked;
    /// <summary>A comment over two lines stays a comment, is escaped and holds no link; reserved words are marked.</summary>
    [Test] procedure TextIsHighlighted;
    /// <summary>The entry of a member links to its line.</summary>
    [Test] procedure MemberLinksToItsLine;
    /// <summary>A second run writes nothing; a run without the flag removes the folder.</summary>
    [Test] procedure SecondRunAndRemoval;
    /// <summary>A folder source that the site did not make is refused with exit 2 and stays as it is.</summary>
    [Test] procedure ForeignFolderIsRefused;
    /// <summary>A unit that changed after it was indexed has no page and is counted.</summary>
    [Test] procedure ChangedUnitHasNoPage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2c4.Common;

const
  SOURCE = '--source';
  SHOP = 'source/uShop.html';
  EXIT_REFUSED = 2;
  { lines of uShop.pas }
  LINE_SELL = 5;
  LINE_COMMENT = 8;
  LINE_HALF = 10;
  LINE_POST = 17;

procedure TDLSiteSourcePagesTest.Setup;
begin
  FFx:= TDocSiteFx.Create('v270sourcepages');
end;

procedure TDLSiteSourcePagesTest.TearDown;
begin
  FFx.Free;
end;

function TDLSiteSourcePagesTest.Line(const pPage: string; pNumber: Integer): string;
begin
  Result:= TRegEx.Match(FFx.Page(pPage), '(?m)^(?:.*<pre class="text">)?<span id="L' + IntToStr(pNumber) + '">(.*)</span>$').Groups[1].Value;
end;

procedure TDLSiteSourcePagesTest.NothingWithoutTheFlag;
begin
  var Res:= FFx.Site([]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.IsFalse(TDirectory.Exists(FFx.P('site\source')));
  Assert.DoesNotContain(FFx.Page('types/uBase.TOrder.html'), '>source</a>');
end;

procedure TDLSiteSourcePagesTest.NamesAreLinked;
begin
  var Res:= FFx.Site([SOURCE]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(Res.Out, '4 source page(s)');
  Assert.Contains(Line(SHOP, LINE_SELL), '<a href="../types/uBase.TOrder.html">TOrder</a>');
  Assert.Contains(Line(SHOP, LINE_SELL), '<a href="../units/uShop.html#m-Sell">Sell</a>', 'a declaration');
  Assert.Contains(Line(SHOP, LINE_POST), '<a href="../types/uBase.TOrder.html#m-Post">Post</a>');
  Assert.DoesNotContain(Line(SHOP, LINE_POST), 'AOrder</a>');
  Assert.Contains(Line(SHOP, LINE_POST + 1), '<a href="../source/uShop.html#L' + IntToStr(LINE_HALF) + '">Half</a>');
end;

procedure TDLSiteSourcePagesTest.TextIsHighlighted;
begin
  var Res:= FFx.Site([SOURCE]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.AreEqual('<span class="c">{ a comment with TOrder</span>', Line(SHOP, LINE_COMMENT));
  Assert.AreEqual('<span class="c">  over two lines &lt;b&gt; }</span>', Line(SHOP, LINE_COMMENT + 1));
  Assert.Contains(Line(SHOP, LINE_HALF), '<span class="k">function</span>');
end;

procedure TDLSiteSourcePagesTest.MemberLinksToItsLine;
begin
  var Res:= FFx.Site([SOURCE]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  var M:= TRegEx.Match(FFx.Member('types/uBase.TOrder.html', 'm-Drop'), '<a class="src" href="../source/uBase.html#L(\d+)">source</a>');
  Assert.IsTrue(M.Success, 'the link');
  Assert.Contains(Line('source/uBase.html', M.Groups[1].Value.ToInteger), 'Drop');
end;

procedure TDLSiteSourcePagesTest.SecondRunAndRemoval;
begin
  var Res:= FFx.Site([SOURCE]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Res:= FFx.Site([SOURCE]);
  Assert.Contains(Res.Out, ' 0 page(s) written');
  Res:= FFx.Site([]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.IsFalse(TDirectory.Exists(FFx.P('site\source')), 'removed');
end;

procedure TDLSiteSourcePagesTest.ForeignFolderIsRefused;
begin
  var Res:= FFx.Site([]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  var Mine:= FFx.P('site\source\mine.txt');
  ForceDirectories(ExtractFileDir(Mine));
  TFile.WriteAllText(Mine, 'mine');
  Res:= FFx.Site([SOURCE]);
  Assert.AreEqual(EXIT_REFUSED, Res.Code, Res.Out);
  Res:= FFx.Site([]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.IsTrue(TFile.Exists(Mine), 'kept');
end;

procedure TDLSiteSourcePagesTest.ChangedUnitHasNoPage;
begin
  var Path:= FFx.P('src\uDesk.pas');
  TFile.WriteAllText(Path, '{ new first line }'#13#10 + TFile.ReadAllText(Path));
  var Res:= FFx.Site([SOURCE]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(Res.Out, '3 source page(s); 1 unit(s) without one');
  Assert.IsFalse(TFile.Exists(FFx.P('site\source\uDesk.html')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLSiteSourcePagesTest);

end.