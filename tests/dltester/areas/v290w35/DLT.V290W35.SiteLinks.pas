unit DLT.V290W35.SiteLinks;

/// <summary>site --link, site --rtl-help and the inherited members of a class page, on two small projects and a small library.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The folder tests\fixtures\sitelinks: the project common, the project app that uses a unit of it, and a library.</summary>
  [TestFixture]
  [Category('v290w35')]
  TDLSiteLinksTest = class
  strict private
    FFx: TT4e7Fx;
    function Site(const pDb, pDir: string; const pMore: TArray<string>): TC4Res;
    procedure Write(const pDb, pDir: string; const pMore: TArray<string>);
    function Page(const pName: string): string;
    function Heritage(const pName: string): string;
    function LocalLinks: TArray<string>;
    function LibraryArgs: TArray<string>;
    function Inherited_(const pName: string): string;
    function Tree(const pDir: string): string;
  public
    /// <summary>Indexes both projects and the library.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A base class, a used unit and a cref lead to the entry in the site of the other project; a name it does not hold stays code.</summary>
    [Test] procedure LinksToTheOtherSite;
    /// <summary>Every link that leaves the site for a folder ends at a file with the named anchor.</summary>
    [Test] procedure NoDeadLink;
    /// <summary>With an address the links lead there, percent-encoded, and the list of names is still read from the folder.</summary>
    [Test] procedure PublishedAddress;
    /// <summary>--rtl-help links the types and units of RAD Studio, the generic list and the plain one to their own unit.</summary>
    [Test] procedure RtlHelp;
    /// <summary>A name the compiler finds somewhere else gets no link: own class of the same name, a class of a vendor, the shared TStrings.</summary>
    [Test] procedure TheNearestDeclarationWins;
    /// <summary>Without a library a name after a unit nobody knows gets no link and is counted.</summary>
    [Test] procedure UnknownUnitIsCounted;
    /// <summary>Without the new flags a site holds no foreign address.</summary>
    [Test] procedure PlainSiteHasNone;
    /// <summary>A second run writes nothing; a fresh folder gets the same bytes.</summary>
    [Test] procedure SecondRunWritesNothing;
    /// <summary>Wrong use: exit 2 with the reason, nothing written.</summary>
    [Test] procedure Refusals;
    /// <summary>A class page lists what it inherits by base, nearest first, without what it declares again and without private members.</summary>
    [Test] procedure InheritedMembers;
    /// <summary>A base outside the project is named; its members are not listed.</summary>
    [Test] procedure InheritedFromOutside;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions;

const
  NO_DOT = 'SKIP: no Graphviz on this machine';
  HELP = 'https://docwiki.embarcadero.com/Libraries/en/Special:Search/';

procedure TDLSiteLinksTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v290w35');
  FFx.CopyFixture('tests\fixtures\sitelinks');
  var Res:= FFx.IndexProj(FFx.P('common\Shared.dproj'), FFx.P('c.sqlite'), []);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Res:= FFx.IndexProj(FFx.P('app\Shop.dproj'), FFx.P('a.sqlite'), []);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Res:= FFx.Run(['index', FFx.P('library'), '--db', FFx.P('l.sqlite')]);
  Assert.AreEqual(0, Res.Code, Res.Out);
end;

procedure TDLSiteLinksTest.TearDown;
begin
  FFx.Free;
end;

function TDLSiteLinksTest.Site(const pDb, pDir: string; const pMore: TArray<string>): TC4Res;
begin
  Result:= FFx.Run(TArray<string>.Create('site', '--db', FFx.P(pDb), '--output', FFx.P(pDir)) + pMore);
  if (Result.Code = 1) and Result.Out.Contains('Graphviz') then
    Assert.Pass(NO_DOT);
end;

procedure TDLSiteLinksTest.Write(const pDb, pDir: string; const pMore: TArray<string>);
begin
  var Res:= Site(pDb, pDir, pMore);
  Assert.AreEqual(0, Res.Code, Res.Out);
end;

function TDLSiteLinksTest.Page(const pName: string): string;
begin
  Result:= FFx.Text('s\types\Shop.Main.' + pName + '.html');
end;

{ the line with the base classes }
function TDLSiteLinksTest.Heritage(const pName: string): string;
begin
  Result:= TRegEx.Match(Page(pName), '<p class="rel"><span class="doc-label">inherits from / implements</span> (.*)</p>').Groups[1].Value;
end;

function TDLSiteLinksTest.LocalLinks: TArray<string>;
begin
  Result:= ['--link', 'common=' + FFx.P('common site')];
end;

function TDLSiteLinksTest.LibraryArgs: TArray<string>;
begin
  Result:= ['--library-db', FFx.P('l.sqlite')];
end;

function TDLSiteLinksTest.Inherited_(const pName: string): string;
begin
  var M:= TRegEx.Match(Page(pName), '(?s)<h2>Inherited members</h2>\n(.*?)<(?:h2|section|/body)');
  Result:= if M.Success then M.Groups[1].Value else '';
end;

{ name and bytes of every file }
function TDLSiteLinksTest.Tree(const pDir: string): string;
begin
  var Lines:= TStringList.Create;
  try
    for var F in TDirectory.GetFiles(FFx.P(pDir), '*', TSearchOption.soAllDirectories) do
      Lines.Add(F.Substring(Length(FFx.P(pDir))) + '=' + TFile.ReadAllText(F));
    Lines.Sort;
    Result:= Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TDLSiteLinksTest.LinksToTheOtherSite;
const
  BASE = '../../common%20site/';
begin
  Write('c.sqlite', 'common site', []);
  Write('a.sqlite', 's', LocalLinks + LibraryArgs);
  Assert.AreEqual('<a href="' + BASE + 'types/Shared.Base.TNamed.html" rel="noopener noreferrer">TNamed</a>', Heritage('TShop'));
  Assert.Contains(FFx.Text('s\units\Shop.Main.html'), '<a href="' + BASE + 'units/Shared.Base.html" rel="noopener noreferrer">Shared.Base</a>');
  var Shop:= Page('TShop');
  Assert.Contains(Shop, '<a href="' + BASE + 'units/Shared.Base.html#m-TPoint3">TPoint3</a>');
  Assert.Contains(Shop, '<a href="' + BASE + 'types/Shared.Base.TNamed.html#m-Save">Shared.Base.TNamed.Save</a>');
  Assert.Contains(Shop, '<code>Shared.Base.TGone</code>');
  Assert.Contains(Shop, '<code>TStringList</code>', 'no --rtl-help');
  Assert.IsTrue(TRegEx.IsMatch(Shop, '<svg(?s:.*?)xlink:href="' + BASE + 'types/Shared\.Base\.TNamed\.html"'), 'the node of the chart');
end;

procedure TDLSiteLinksTest.NoDeadLink;
begin
  Write('c.sqlite', 'common site', []);
  { the list of names still holds the class, its page is gone }
  TFile.Delete(FFx.P('common site\types\Shared.Base.TStrings.html'));
  Write('a.sqlite', 's', TArray<string>.Create('--rtl-help') + LocalLinks + LibraryArgs);
  Assert.AreEqual('<code>TStrings</code>', Heritage('TLines'), 'and not the RTL class of that name');
  var Count:= 0;
  for var F in TDirectory.GetFiles(FFx.P('s'), '*.html', TSearchOption.soAllDirectories) do
    for var M in TRegEx.Matches(TFile.ReadAllText(F), 'href="(\.\./\.\./common%20site/[^"#]*)(?:#([^"]*))?"') do
    begin
      Inc(Count);
      var Target:= TPath.GetFullPath(TPath.Combine(ExtractFileDir(F), M.Groups[1].Value.Replace('%20', ' ').Replace('/', '\')));
      Assert.IsTrue(FileExists(Target), M.Value);
      if M.Groups.Count > 2 then
        Assert.Contains(TFile.ReadAllText(Target), ' id="' + M.Groups[2].Value + '"', M.Value);
    end;
  Assert.IsTrue(Count > 4, Count.ToString);
end;

procedure TDLSiteLinksTest.PublishedAddress;
begin
  Write('c.sqlite', 'common site', []);
  { the list of names is enough }
  FFx.Put('names\search-index.json', FFx.Text('common site\search-index.json'));
  Write('a.sqlite', 's', TArray<string>.Create('--link', 'common=' + FFx.P('names') + '=https://docs.example/a b') + LibraryArgs);
  Assert.AreEqual('<a href="https://docs.example/a%20b/types/Shared.Base.TNamed.html" rel="noopener noreferrer">TNamed</a>', Heritage('TShop'));
  Assert.Contains(Page('TShop'), '<a href="https://docs.example/a%20b/units/Shared.Base.html#m-TPoint3">TPoint3</a>');
end;

procedure TDLSiteLinksTest.RtlHelp;
begin
  Write('c.sqlite', 'common site', []);
  { without the other site its unit is in no index, and a name after it is not certain }
  Write('a.sqlite', 's', TArray<string>.Create('--rtl-help') + LibraryArgs);
  Assert.AreEqual('<code>TStringList</code>', Heritage('TNames'));
  Write('a.sqlite', 's', TArray<string>.Create('--rtl-help') + LocalLinks + LibraryArgs);
  Assert.AreEqual('<a href="' + HELP + 'System.Classes.TStringList" rel="noopener noreferrer">TStringList</a>', Heritage('TNames'));
  Assert.AreEqual('<a href="' + HELP + 'System.Classes.TList" rel="noopener noreferrer">TList</a>', Heritage('TPlainItems'));
  Assert.AreEqual('<a href="' + HELP + 'System.Generics.Collections.TList" rel="noopener noreferrer">TList</a>', Heritage('TItems'));
  Assert.Contains(FFx.Text('s\units\Shop.Main.html'), '<a href="' + HELP + 'System.Classes" rel="noopener noreferrer">System.Classes</a>');
  Assert.Contains(Page('TShop'), '<a href="' + HELP + 'System.Classes.TStringList.Add">System.Classes.TStringList.Add</a>');
  Assert.Contains(Page('TShop'), '<code>TStringList.Gone</code>');
end;

procedure TDLSiteLinksTest.TheNearestDeclarationWins;
begin
  Write('c.sqlite', 'common site', []);
  Write('a.sqlite', 's', TArray<string>.Create('--rtl-help') + LocalLinks + LibraryArgs);
  Assert.Contains(Heritage('TLines'), 'common%20site/types/Shared.Base.TStrings.html', 'Shared.Base stands after System.Classes');
  Assert.AreEqual('<code>TVendorList</code>', Heritage('TVendorGrid'), 'no page of RAD Studio');
  Assert.DoesNotContain(FFx.Text('s\units\Shop.Main.html'), 'Vendor.Lists</a>');
  Assert.DoesNotContain(Page('TOwnReader'), 'Classes.TReader', 'the unit declares one of that name');
end;

procedure TDLSiteLinksTest.UnknownUnitIsCounted;
begin
  Write('c.sqlite', 'common site', []);
  FFx.Put('app\Shop.Main.pas', FFx.Text('app\Shop.Main.pas').Replace('Vendor.Lists, Shared.Base;', 'Shared.Base, Vendor.Lists;'));
  Assert.AreEqual(0, FFx.IndexProj(FFx.P('app\Shop.dproj'), FFx.P('a.sqlite'), []).Code);
  var Res:= Site('a.sqlite', 's', LocalLinks + ['--library-db', 'none']);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.AreEqual('<code>TNamed</code>', Heritage('TShop'));
  Assert.Contains(Page('TShop'), 'Shared.Base.TNamed.html#m-Save">', 'a full name needs no search');
  Assert.IsTrue(TRegEx.IsMatch(Res.Out, 'site: \d+ name\(s\) without a link: .*Vendor\.Lists'), Res.Out);
  Write('a.sqlite', 's', LocalLinks + LibraryArgs);
  Assert.Contains(Heritage('TShop'), 'common%20site/types/Shared.Base.TNamed.html');
end;

procedure TDLSiteLinksTest.PlainSiteHasNone;
begin
  Write('a.sqlite', 's', []);
  Assert.AreEqual('<code>TNamed</code>', Heritage('TShop'));
  for var F in TDirectory.GetFiles(FFx.P('s'), '*.html', TSearchOption.soAllDirectories) do
    Assert.IsFalse(TRegEx.IsMatch(TFile.ReadAllText(F), 'href="(https?|file):'), F);
end;

procedure TDLSiteLinksTest.SecondRunWritesNothing;
begin
  Write('c.sqlite', 'common site', []);
  var All:= TArray<string>.Create('--rtl-help') + LocalLinks + LibraryArgs;
  Write('a.sqlite', 's', All);
  var Res:= Site('a.sqlite', 's', All);
  Assert.Contains(Res.Out, 'site: 0 page(s) written');
  Write('a.sqlite', 't', All);
  Assert.AreEqual(Tree('s'), Tree('t'));
end;

procedure TDLSiteLinksTest.Refusals;
begin
  for var Bad in TArray<string>.Create('common', 'common=', '=' + FFx.P('app'), 'common=' + FFx.P('nowhere'), 'common=' + FFx.P('app'), 'common=https://docs.example/', 'common=' + FFx.P('s')) do
  begin
    var Res:= Site('a.sqlite', 's', ['--link', Bad]);
    Assert.AreEqual(2, Res.Code, Bad + ': ' + Res.Out);
    Assert.Contains(Res.Out, '--link', Bad);
  end;
  Assert.Contains(Site('a.sqlite', 's', ['--link', 'common=https://docs.example/']).Out, 'no network');
  Assert.AreEqual(2, Site('a.sqlite', 's', ['--rtl-help', '--library-db', 'none']).Code, 'without a library no name is known');
  Assert.AreEqual(2, Site('a.sqlite', 's', ['--rtl-help', '--library-db', FFx.P('nowhere.sqlite')]).Code);
  FFx.Put('broken\search-index.json', '[{"q":');
  Assert.AreEqual(2, Site('a.sqlite', 's', ['--link', 'common=' + FFx.P('broken')]).Code, 'no JSON');
  Assert.IsFalse(DirectoryExists(FFx.P('s')));
end;

procedure TDLSiteLinksTest.InheritedMembers;
begin
  Write('a.sqlite', 's', []);
  var Mall:= Inherited_('TMall');
  Assert.IsTrue(TRegEx.IsMatch(Mall, '(?s)TBigShop\.html">Shop\.Main\.TBigShop</a>.*TShop\.html">Shop\.Main\.TShop</a>'), 'nearest first: ' + Mall);
  Assert.Contains(Mall, '<a href="../types/Shop.Main.TBigShop.html#m-Open">Open</a>');
  Assert.DoesNotContain(Mall, 'TShop.html#m-Open"', 'overridden in between');
  Assert.Contains(Mall, '<a href="../types/Shop.Main.TShop.html#m-Close">Close</a>');
  Assert.AreEqual<Integer>(1, TRegEx.Matches(Mall, '>Close<').Count, 'two overloads, one link');
  Assert.Contains(Mall, '#m-Secret">Secret</a>');
  Assert.DoesNotContain(Mall, 'FSecret');
  Assert.DoesNotContain(Mall, 'Hidden');
  Assert.Contains(Inherited_('ITwo'), '<a href="../types/Shop.Main.IOne.html#m-First">First</a>');
  Assert.AreEqual('', Inherited_('IOne'));
  { a base whose page was left out has no members to list and no dead link }
  Write('a.sqlite', 'cut', ['--max-pages', '4']);
  for var F in TDirectory.GetFiles(FFx.P('cut\types')) do
    for var M in TRegEx.Matches(TFile.ReadAllText(F), 'href="\.\./(types/[^"#]*)') do
      Assert.IsTrue(FileExists(FFx.P('cut\' + M.Groups[1].Value.Replace('/', '\'))), M.Value);
end;

procedure TDLSiteLinksTest.InheritedFromOutside;
begin
  Write('c.sqlite', 'common site', []);
  Write('a.sqlite', 's', []);
  Assert.Contains(Inherited_('TMall'), 'The members of <code>TNamed</code> are not listed: it is outside the project.');
  Write('a.sqlite', 's', LocalLinks + LibraryArgs);
  Assert.IsTrue(TRegEx.IsMatch(Inherited_('TMall'), 'The members of <a [^>]*Shared\.Base\.TNamed\.html"[^>]*>TNamed</a> are not listed'), Inherited_('TMall'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLSiteLinksTest);

end.