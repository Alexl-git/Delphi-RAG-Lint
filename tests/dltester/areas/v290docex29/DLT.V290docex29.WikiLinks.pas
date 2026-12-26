unit DLT.V290docex29.WikiLinks;

/// <summary>explorer --wiki --link and --rtl-help: the class pages of the wiki link outside as those of site do.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The folder tests\fixtures\sitelinks.</summary>
  [TestFixture]
  [Category('v290docex29')]
  TDLWikiLinksTest = class
  strict private
    FFx: TT4e7Fx;
    function Explorer(const pMore: TArray<string>): TC4Res;
  public
    /// <summary>Indexes the projects and the library.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A base class leads to the site of the other project, a class of the RTL to its help.</summary>
    [Test] procedure LinksOutside;
    /// <summary>The flags go with --wiki, and a folder without a site is refused.</summary>
    [Test] procedure Refusals;
    /// <summary>The help of index names the real defaults.</summary>
    [Test] procedure HelpOfIndex;
  end;

implementation

uses
  System.SysUtils;

const
  NO_DOT = 'SKIP: no Graphviz on this machine';

procedure TDLWikiLinksTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v290docex29w');
  FFx.CopyFixture('tests\fixtures\sitelinks');
  Assert.AreEqual(0, FFx.IndexProj(FFx.P('common\Shared.dproj'), FFx.P('c.sqlite'), []).Code);
  Assert.AreEqual(0, FFx.IndexProj(FFx.P('app\Shop.dproj'), FFx.P('a.sqlite'), []).Code);
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('library'), '--db', FFx.P('l.sqlite')]).Code);
end;

procedure TDLWikiLinksTest.TearDown;
begin
  FFx.Free;
end;

function TDLWikiLinksTest.Explorer(const pMore: TArray<string>): TC4Res;
begin
  Result:= FFx.Run(TArray<string>.Create('explorer', '--db', FFx.P('a.sqlite')) + pMore);
end;

procedure TDLWikiLinksTest.LinksOutside;
begin
  var Res:= FFx.Run(['site', '--db', FFx.P('c.sqlite'), '--output', FFx.P('common site')]);
  if (Res.Code = 1) and Res.Out.Contains('Graphviz') then
    Assert.Pass(NO_DOT);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Res:= Explorer(['--wiki', FFx.P('w'), '--link', 'common=' + FFx.P('common site'), '--rtl-help', '--library-db', FFx.P('l.sqlite')]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(FFx.Text('w\types\Shop.Main.TShop.html'), '<a href="../../common%20site/types/Shared.Base.TNamed.html" rel="noopener noreferrer">TNamed</a>');
  Assert.Contains(FFx.Text('w\types\Shop.Main.TNames.html'), 'Special:Search/System.Classes.TStringList"');
end;

procedure TDLWikiLinksTest.Refusals;
begin
  for var Flag in TArray<string>.Create('--link', '--rtl-help', '--library-db') do
  begin
    var Args: TArray<string>:= [Flag];
    if Flag <> '--rtl-help' then
      Args:= Args + ['x=' + FFx.P('app')];
    var Res:= Explorer(Args);
    Assert.AreEqual(2, Res.Code, Flag + ': ' + Res.Out);
    Assert.Contains(Res.Out, 'with --wiki', Flag);
  end;
  Assert.AreEqual(2, Explorer(['--wiki', FFx.P('w'), '--link', 'common=' + FFx.P('app')]).Code, 'no site there');
  Assert.AreEqual(2, Explorer(['--wiki', FFx.P('w'), '--link', 'common']).Code, 'no folder');
  Assert.AreEqual(2, Explorer(['--wiki', FFx.P('w'), '--rtl-help', '--library-db', 'none']).Code, 'no library');
  Assert.IsFalse(DirectoryExists(FFx.P('w')));
end;

procedure TDLWikiLinksTest.HelpOfIndex;
begin
  var Help:= FFx.Run(['index', '--help']).Out;
  Assert.DoesNotContain(Help, '--shallow is the default');
  Assert.Contains(Help, 'a folder or project walk is deep by default');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLWikiLinksTest);

end.