unit DLT.V210explsite.Wiki;

/// <summary>explorer --wiki: the pages, the links between map, areas, units and classes, runs over an earlier folder, exit codes.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The wiki folder that Project Explorer writes with the site generator.</summary>
  [TestFixture]
  [Category('v210explsite')]
  TDLExplorerWikiTest = class
  strict private
    FFx: TT4e7Fx;
    function Write(const pVerb, pFlag, pDir: string): string;
    function Files(const pDir: string): TArray<string>;
    procedure SameFolders(const pLeft, pRight: string);
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The overview shows the README, its file name and each area; every area has a page that names its units.</summary>
    [Test] procedure OverviewAndAreaPages;
    /// <summary>Each link between two files of the folder leads to a file that is there, and each link into the map to a unit,
    /// class, area or step the map has.</summary>
    [Test] procedure EveryLinkLeadsSomewhere;
    /// <summary>A unit page and a class page name their area and link to their place on the map; the map knows both pages.</summary>
    [Test] procedure MapAndPagesLinkBothWays;
    /// <summary>The number beside an area is the sum of the uses entries in the JSON.</summary>
    [Test] procedure NumbersAreMeasured;
    /// <summary>A unit without its own DocInsight summary shows the header comment, with its source.</summary>
    [Test] procedure UnitPageShowsHeaderComment;
    /// <summary>A second run writes no page; after a change it writes some, and the folder equals a fresh one.</summary>
    [Test] procedure SecondRunWritesChangedFilesOnly;
    /// <summary>site over a wiki folder leaves exactly a plain site; explorer --wiki over that gives the wiki again.</summary>
    [Test] procedure PlainSiteAndWikiTakeTurns;
    /// <summary>A folder named areas that somebody put into a plain site is never replaced: exit 2, the file stays.</summary>
    [Test] procedure ForeignAreasFolderIsKept;
    /// <summary>Exit 2 for --wiki with a flag of the single page, without a value and for a folder with other files.</summary>
    [Test] procedure ExitCodes;
    /// <summary>Markup in comments and README is text, and a unit without a page is a name without a link.</summary>
    [Test] procedure TextsAreEscaped;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  DLT.T2c4.Common,
  DLT.Explframe.Fixture,
  DRagLint.Site.Model,
  DRagLint.Site.Wiki,
  DRagLint.Explorer.Wiki;

const
  NO_DOT = 'SKIP: no Graphviz on this machine';
  WIKI = '--wiki';

procedure TDLExplorerWikiTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210explsite');
  TExplorerFixture.IndexShop(FFx, FFx.P('db\Shop.sqlite'));
end;

procedure TDLExplorerWikiTest.TearDown;
begin
  FFx.Free;
end;

{ runs explorer --wiki or site --output into a folder of the scratch folder and returns what it printed }
function TDLExplorerWikiTest.Write(const pVerb, pFlag, pDir: string): string;
begin
  var Res:= FFx.Run([pVerb, '--db', FFx.P('db\Shop.sqlite'), pFlag, FFx.P(pDir)]);
  if (Res.Code = 1) and Res.Out.Contains('Graphviz') then
    Assert.Pass(NO_DOT);
  Assert.AreEqual(0, Res.Code, pVerb + ': ' + Res.Out);
  Result:= Res.Out;
end;

{ the files of a folder, relative, sorted }
function TDLExplorerWikiTest.Files(const pDir: string): TArray<string>;
begin
  var Names:= TStringList.Create;
  try
    for var F in TDirectory.GetFiles(FFx.P(pDir), '*', TSearchOption.soAllDirectories) do
      Names.Add(F.Substring(FFx.P(pDir).Length + 1));
    Names.Sort;
    Result:= Names.ToStringArray;
  finally
    Names.Free;
  end;
end;

procedure TDLExplorerWikiTest.SameFolders(const pLeft, pRight: string);
begin
  Assert.AreEqual(string.Join(#10, Files(pLeft)), string.Join(#10, Files(pRight)), 'the file names');
  for var F in Files(pLeft) do
    Assert.IsTrue(FFx.Text(pLeft + '\' + F) = FFx.Text(pRight + '\' + F), 'the bytes of ' + F);
end;

procedure TDLExplorerWikiTest.OverviewAndAreaPages;
begin
  Write('explorer', WIKI, 'w');
  var Index:= FFx.Text('w\index.html');
  Assert.Contains(Index, 'Corner Shop');
  Assert.Contains(Index, 'Keeps the stock and the orders of a small shop.');
  Assert.Contains(Index, 'README.md');
  Assert.Contains(Index, 'href="map.html#tour=1"');
  Assert.Contains(Index, 'href="reference.html"');
  Assert.IsTrue(TRegEx.IsMatch(Index, '(?m)^<li>STOCK: .*<a href="units/[^"]+">[^<]+</a>\.</li>$'), 'a table leads to the units that use it');
  var Doc:= FFx.Run(['explorer', '--db', FFx.P('db\Shop.sqlite'), '--json', '--output', FFx.P('m.json')]);
  Assert.AreEqual(0, Doc.Code);
  var Model:= TJSONObject.ParseJSONValue(FFx.Text('m.json'));
  try
    var Areas:= Model.GetValue<TJSONArray>('areas');
    Assert.AreEqual<Integer>(Areas.Count, Length(TDirectory.GetFiles(FFx.P('w\areas'))), 'one page for each area');
    for var Area in Areas do
    begin
      var Found:= TRegEx.Match(Index, '<a href="(areas/[^"]+)">' + TRegEx.Escape(Area.GetValue<string>('name')) + '</a>');
      Assert.IsTrue(Found.Success, 'the overview links ' + Area.GetValue<string>('name'));
      var Page:= FFx.Text('w\' + Found.Groups[1].Value.Replace('/', '\'));
      for var U in Area.GetValue<TJSONArray>('units') do
        Assert.Contains(Page, '>' + Model.GetValue<string>('units[' + U.Value + '].name') + '</a>');
    end;
  finally
    Model.Free;
  end;
end;

procedure TDLExplorerWikiTest.EveryLinkLeadsSomewhere;
begin
  Write('explorer', WIKI, 'w');
  var MapText:= FFx.Text('w\map.html');
  var Seen:= 0;
  var IntoMap:= 0;
  for var F in Files('w') do
    if F.EndsWith('.html') then
      for var M in TRegEx.Matches(FFx.Text('w\' + F), '(?:xlink:)?href="([^"#:]*\.html)(?:#([^"]*))?"') do
      begin
        var Target:= TPath.GetFullPath(TPath.Combine(ExtractFileDir(FFx.P('w\' + F)), M.Groups[1].Value.Replace('/', '\')));
        Assert.IsTrue(FileExists(Target), F + ' links ' + M.Groups[1].Value);
        Inc(Seen);
        if (M.Groups.Count > 2) and (M.Groups[2].Value <> '') and SameText(ExtractFileName(Target), 'map.html') then
        begin
          Inc(IntoMap);
          var Hash:= M.Groups[2].Value;
          if Hash.StartsWith('tour=') then
            Assert.Contains(MapText, 'id="step-' + Hash.Substring(Length('tour=')) + '"')
          else
            Assert.Contains(MapText, '"' + Hash.Replace('&amp;', '&') + '":"', F);
        end;
      end;
  Assert.IsTrue(Seen > 50, 'control: links were found: ' + IntToStr(Seen));
  Assert.IsTrue(IntoMap > 10, 'control: links into the map were found: ' + IntToStr(IntoMap));
end;

procedure TDLExplorerWikiTest.MapAndPagesLinkBothWays;
begin
  Write('explorer', WIKI, 'w');
  var UnitPage:= FFx.Text('w\units\Shop.Orders.html');
  Assert.IsTrue(TRegEx.IsMatch(UnitPage, '<a href="\.\./index\.html">overview</a> / <a href="\.\./areas/[^"]+">'), 'the way down to the unit');
  Assert.Contains(UnitPage, 'href="../map.html#unit=core/Shop.Orders.pas"');
  Assert.Contains(FFx.Text('w\types\Shop.Orders.TOrderBook.html'), 'href="../map.html#unit=core/Shop.Orders.pas&amp;class=TOrderBook"');
  var MapText:= FFx.Text('w\map.html');
  Assert.AreEqual(1, TRegEx.Matches(MapText, '<a id="wiki" href="index\.html"').Count, 'the link in the header');
  Assert.Contains(MapText, '"unit=core/Shop.Orders.pas":"units/Shop.Orders.html"');
  Assert.Contains(MapText, '"unit=core/Shop.Orders.pas&class=TOrderBook":"types/Shop.Orders.TOrderBook.html"');
  Assert.IsTrue(TRegEx.IsMatch(MapText, '<a class="read" href="areas/[^"]+">read</a>'), 'the tour leads to an area page');
  Assert.IsTrue(TRegEx.IsMatch(MapText, '<a class="read" href="units/[^"]+">read</a>'), 'the tour leads to a unit page');
  Write('explorer', '--output', 'one.html');
  Assert.DoesNotContain(FFx.Text('one.html'), 'id="wiki"', 'the single page has no wiki');
end;

procedure TDLExplorerWikiTest.NumbersAreMeasured;
begin
  { two folders of at least three units: A uses B with exactly four entries, B does not use A }
  var Lines:= 'program Two;'#10'uses'#10;
  for var I:= 1 to 3 do
  begin
    FFx.Put(Format('two\alpha\Alpha%d.pas', [I]), Format('unit Alpha%d;'#10'interface'#10'uses Beta1%s;'#10'implementation'#10'end.'#10, [I,
      if I = 1 then ', Beta2' else '']));
    FFx.Put(Format('two\beta\Beta%d.pas', [I]), Format('unit Beta%d;'#10'interface'#10'implementation'#10'end.'#10, [I]));
    Lines:= Lines + Format('  Alpha%0:d in ''alpha\Alpha%0:d.pas'', Beta%0:d in ''beta\Beta%0:d.pas''%1:s'#10, [I, if I < 3 then ',' else ';']);
  end;
  FFx.Put('two\Two.dpr', Lines + 'begin'#10'end.'#10);
  Assert.AreEqual(0, FFx.IndexProj(FFx.P('two\Two.dpr'), FFx.P('db\Shop.sqlite'), ['--library-db', 'none', '--rebuild']).Code);
  Write('explorer', WIKI, 'w');
  Assert.Contains(FFx.Text('w\areas\alpha.html'), '<a href="../areas/beta.html">beta</a> (4)');
  Assert.Contains(FFx.Text('w\areas\beta.html'), '<a href="../areas/alpha.html">alpha</a> (4)');
  Assert.IsFalse(TRegEx.IsMatch(FFx.Text('w\areas\beta.html'), '<span class="doc-label">uses</span>'), 'beta uses nothing');
end;

procedure TDLExplorerWikiTest.UnitPageShowsHeaderComment;
begin
  FFx.Put('src\Shop.Types.pas', 'unit Shop.Types;'#10#10'{ Number types of the shop. }'#10#10'interface'#10'type'#10'  TPieces = type Integer;'#10 +
    'implementation'#10'end.'#10);
  TExplorerFixture.Reindex(FFx, FFx.P('db\Shop.sqlite'));
  Write('explorer', WIKI, 'w');
  Assert.Contains(FFx.Text('w\units\Shop.Types.html'), '<p class="lead">Number types of the shop. <span class="mk">(header comment)</span></p>');
  Write('site', '--output', 's');
  Assert.DoesNotContain(FFx.Text('s\units\Shop.Types.html'), 'Number types', 'the plain site shows DocInsight only');
end;

procedure TDLExplorerWikiTest.SecondRunWritesChangedFilesOnly;
begin
  Write('explorer', WIKI, 'w');
  var Old:= TFile.GetLastWriteTimeUtc(FFx.P('w\areas\core.html'));
  Assert.Contains(Write('explorer', WIKI, 'w'), ' 0 pages written, ');
  Assert.AreEqual(Old, TFile.GetLastWriteTimeUtc(FFx.P('w\areas\core.html')), 'an unchanged page is not touched');
  Write('explorer', WIKI, 'fresh1');
  SameFolders('fresh1', 'w');
  FFx.Put('src\Shop.Types.pas', 'unit Shop.Types;'#10'interface'#10'type'#10'  TPieces = type Integer;'#10'implementation'#10'uses Shop.Tables;'#10'end.'#10);
  TExplorerFixture.Reindex(FFx, FFx.P('db\Shop.sqlite'));
  var Again:= Write('explorer', WIKI, 'w');
  Assert.DoesNotContain(Again, ' 0 pages written, ', 'a change is written');
  Assert.DoesNotContain(Again, ' 0 unchanged', 'and not every page');
  Write('explorer', WIKI, 'fresh2');
  SameFolders('fresh2', 'w');
end;

procedure TDLExplorerWikiTest.PlainSiteAndWikiTakeTurns;
begin
  Write('explorer', WIKI, 'w');
  Write('explorer', WIKI, 'turn');
  Write('site', '--output', 'plain');
  Write('site', '--output', 'turn');
  SameFolders('plain', 'turn');
  Assert.IsFalse(TDirectory.Exists(FFx.P('turn\areas')), 'the empty folder is gone too');
  Write('explorer', WIKI, 'turn');
  SameFolders('w', 'turn');
end;

procedure TDLExplorerWikiTest.ForeignAreasFolderIsKept;
begin
  Write('site', '--output', 's');
  FFx.Put('s\areas\mine.txt', 'keep me');
  var Res:= FFx.Run(['explorer', '--db', FFx.P('db\Shop.sqlite'), WIKI, FFx.P('s')]);
  Assert.AreEqual(2, Res.Code, Res.Out);
  Assert.Contains(Res.Out, 'areas');
  Assert.IsFalse(FileExists(FFx.P('s\map.html')), 'nothing is written');
  Write('site', '--output', 's');
  Assert.AreEqual('keep me', FFx.Text('s\areas\mine.txt').Trim);
end;

procedure TDLExplorerWikiTest.ExitCodes;
begin
  var Db:= FFx.P('db\Shop.sqlite');
  Assert.AreEqual(2, FFx.Run(['explorer', '--db', Db, WIKI]).Code, 'no folder');
  Assert.AreEqual(2, FFx.Run(['explorer', '--db', Db, WIKI, FFx.P('w'), '--json']).Code, '--json');
  Assert.AreEqual(2, FFx.Run(['explorer', '--db', Db, WIKI, FFx.P('w'), '--output', FFx.P('x.html')]).Code, '--output');
  Assert.AreEqual(2, FFx.Run(['explorer', '--db', Db, WIKI, FFx.P('w'), '--no-source-links']).Code, '--no-source-links');
  Assert.IsFalse(TDirectory.Exists(FFx.P('w')), 'nothing is written after exit 2');
  FFx.Put('other\notes.txt', 'mine');
  Write('explorer', WIKI, 'w');
  Assert.AreEqual(2, FFx.Run(['explorer', '--db', Db, WIKI, FFx.P('other')]).Code, 'a folder with other files');
  Assert.AreEqual<Integer>(1, Length(Files('other')));
end;

procedure TDLExplorerWikiTest.TextsAreEscaped;
begin
  var Site:= TSiteModel.Create;
  var Wiki:= TExplorerWiki.Create(TExplorerFixture.SampleModel);
  try
    Wiki.Prepare(Site);  { a site without pages }
    var Seen:= False;
    for var P in Wiki.Pages do
      if P.Document = '' then
      begin
        var Html:= P.Header + P.Intro + P.Body;
        Assert.DoesNotContain(Html, '<script>');
        Assert.DoesNotContain(Html, '<b>markup');
        Assert.DoesNotContain(Html, 'units/', 'no link to a page that does not exist');
        Seen:= Seen or Html.Contains('Keeps &lt;script&gt;alert(1)&lt;/script&gt; orders &amp; more.');
      end;
    Assert.IsTrue(Seen, 'control: the text is there');
  finally
    Wiki.Free;
    Site.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerWikiTest);

end.
