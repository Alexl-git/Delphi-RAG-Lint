unit DLT.V314treerep.Picture;

/// <summary>2.14 TREEREP314, point 2 (owner's safety order of 11 October, R27): a chart page shows the drawing as an image; the links, tooltips and names of the
/// boxes lie over it as markup that is written anew.</summary>
/// <remarks>RED on the engine before: the page holds the shapes of the file themselves, no image. The unit tests read DRagLint.Charts.Picture, the last ones the
/// pages of the engine (they need Graphviz). Category v314treerep.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V300charts.Fixture;

type
  /// <summary>The picture of a drawing.</summary>
  [TestFixture]
  [Category('v314treerep')]
  TDLV314treerepPictureTest = class
  strict private
    FFx: TChartFx;
    class function Image(const pPage: string): string; static;
    class function WithoutImage(const pPage: string): string; static;
  public
    /// <summary>One project with an index.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The whole file is inside the image, with the namespace an image needs.</summary>
    [Test] procedure TheImageHoldsTheDrawing;
    /// <summary>Link, tooltip, text and class of a box are over the image.</summary>
    [Test] procedure TheLayerHasLinksAndTips;
    /// <summary>Nothing that can run, load, restyle or leave the picture comes from the file into the page.</summary>
    /// <param name="pPiece">What the file holds.</param>
    /// <param name="pTrace">What the page must not hold.</param>
    [Test]
    [TestCase('script', '<script>alert(1)</script>|<script', '|')]
    [TestCase('handler', '<text onclick="alert(1)">x</text>|onclick', '|')]
    [TestCase('foreign', '<foreignObject><iframe src="x"/></foreignObject>|iframe', '|')]
    [TestCase('js link', '<a xlink:href="javascript:alert(1)"><text>x</text></a>|javascript', '|')]
    [TestCase('hidden js link', '<a xlink:href="java&#115;cript:alert(1)"><text>x</text></a>|cript:', '|')]
    [TestCase('web link', '<a xlink:href="https://example.invalid/"><text>x</text></a>|example.invalid', '|')]
    [TestCase('page link', '<a xlink:href="other.html"><text>x</text></a>|other.html', '|')]
    [TestCase('style', '<style>body{display:none}</style>|display:none', '|')]
    [TestCase('second root', '<svg><g><text>x</text></g></svg><form action="y">|<form', '|')]
    [TestCase('text as markup', '<text>&lt;script&gt;</text>|<script', '|')]
    [TestCase('attribute as markup', '<text class="a&quot; onclick=&quot;b">x</text>| onclick="', '|')]
    [TestCase('use', '<use xlink:href="#a"/>|<use', '|')]
    procedure NothingElseComesFromTheFile(const pPiece, pTrace: string);
    /// <summary>A file that leaves elements open cannot swallow the rest of the page.</summary>
    [Test] procedure EveryElementIsClosed;
    /// <summary>A site keeps its links to pages beside it, and only those.</summary>
    [Test] procedure ASiteKeepsItsPages;
    /// <summary>The image alone has no link; an empty file gives nothing.</summary>
    [Test] procedure ThePlainPictureIsOneImage;
    /// <summary>The marks of a comparison are inside the image.</summary>
    [Test] procedure TheMarksAreInTheImage;
    /// <summary>The page of a question: an image, as many links as the drawing, no shape outside the layer.</summary>
    [Test] procedure ThePageOfAQuestion;
    /// <summary>The page of --render: the same.</summary>
    [Test] procedure ThePageOfRender;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.NetEncoding,
  System.RegularExpressions,
  DRagLint.Charts.Picture;

const
  HEAD = '<?xml version="1.0"?>' + #10 + '<svg width="100pt" height="50pt" viewBox="0.00 0.00 100.00 50.00" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">' + #10;
  NODE = '<g id="node1" class="node">' + #10 + '<title>uA</title>' + #10 + '<g id="a_node1"><a xlink:href="draglint://open?file=x&amp;line=3" xlink:title="uA &#45;&#45; two">' + #10 +
    '<polygon fill="white" stroke="black" points="1,1 2,2"/>' + #10 + '<text x="3" y="4" font-size="9.00">uA</text>' + #10 + '</a>' + #10 + '</g>' + #10 + '</g>' + #10;
  TAIL = '</svg>' + #10;
  RE_IMAGE = 'data:image/svg\+xml;base64,([A-Za-z0-9+/=]+)"';
  RE_LAYER = '(?s)<g class="dl-layer">.*?</svg>';
  RE_LINK = 'xlink:href="draglint://';

{ The text of the file inside the image. }
class function TDLV314treerepPictureTest.Image(const pPage: string): string;
begin
  var Found: TMatch:= TRegEx.Match(pPage, RE_IMAGE);
  Assert.IsTrue(Found.Success, 'an image: ' + pPage.Substring(0, 300));
  Result:= TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(Found.Groups[1].Value));
end;

class function TDLV314treerepPictureTest.WithoutImage(const pPage: string): string;
begin
  Result:= TRegEx.Replace(pPage, RE_IMAGE, '"');
end;

procedure TDLV314treerepPictureTest.SetupFixture;
begin
  FFx:= TChartFx.Make('v314picture');
end;

procedure TDLV314treerepPictureTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV314treerepPictureTest.TheImageHoldsTheDrawing;
begin
  var Picture: string:= LinkedPicture(HEAD + NODE + TAIL);
  Assert.AreEqual((HEAD + NODE + TAIL).Substring(HEAD.IndexOf('<svg')), Image(Picture));
  Assert.Contains(Picture, 'viewBox="0.00 0.00 100.00 50.00"');
  Assert.Contains(Image(LinkedPicture('<svg viewBox="0 0 1 1"></svg>')), 'xmlns="http://www.w3.org/2000/svg"');
end;

procedure TDLV314treerepPictureTest.TheLayerHasLinksAndTips;
begin
  var Page: string:= WithoutImage(LinkedPicture(HEAD + NODE + TAIL));
  Assert.Contains(Page, '<g id="node1" class="node">');
  Assert.Contains(Page, '<title>uA</title>');
  Assert.Contains(Page, '<a xlink:href="draglint://open?file=x&amp;line=3" xlink:title="uA -- two">');
  Assert.Contains(Page, '<text x="3" y="4" font-size="9.00">uA</text>');
end;

procedure TDLV314treerepPictureTest.NothingElseComesFromTheFile(const pPiece, pTrace: string);
begin
  var Page: string:= LinkedPicture(HEAD + '<g>' + pPiece + '</g>' + NODE + TAIL);
  Assert.Contains(Image(Page), pPiece, 'control: the image is the file');
  Assert.DoesNotContain(WithoutImage(Page), pTrace);
  Assert.Contains(WithoutImage(Page), 'draglint://open?file=x&amp;line=3', 'control: the good box is still there');
end;

procedure TDLV314treerepPictureTest.EveryElementIsClosed;
begin
  var Page: string:= WithoutImage(LinkedPicture(HEAD + '<g><a><text>x</b></g><title>y'));
  for var Name: string in ['g', 'a', 'text', 'title', 'svg'] do
    Assert.AreEqual<Integer>(TRegEx.Matches(Page, '<' + Name + '\b').Count, TRegEx.Matches(Page, '</' + Name + '>').Count, Name + ': ' + Page);
  Assert.IsTrue(Page.EndsWith('</g>' + #10 + '</svg>'), Page);
end;

procedure TDLV314treerepPictureTest.ASiteKeepsItsPages;
const
  LINKS = '<a xlink:href="../units/uA.html"><text>a</text></a><a xlink:href="//evil/x"><text>b</text></a><a xlink:href="http://evil/y"><text>c</text></a>' +
    '<a xlink:href="java&#9;script:evil()"><text>d</text></a><a xlink:href="java&#x0A;script:evil()"><text>e</text></a><a xlink:href="&#1;javascript:evil()"><text>f</text></a>';
begin
  var Page: string:= WithoutImage(LinkedPicture(HEAD + LINKS + TAIL, '', True));
  Assert.Contains(Page, 'xlink:href="../units/uA.html"');
  Assert.DoesNotContain(Page, 'evil');
end;

procedure TDLV314treerepPictureTest.ThePlainPictureIsOneImage;
begin
  Assert.AreEqual('', PlainPicture(''));
  var Page: string:= WithoutImage(PlainPicture(HEAD + NODE + TAIL));
  Assert.IsTrue(Page.StartsWith('<img ') and (Page.LastIndexOf('<') = 0), Page);
end;

procedure TDLV314treerepPictureTest.TheMarksAreInTheImage;
begin
  Assert.Contains(Image(LinkedPicture(HEAD + NODE + TAIL, '.dl-added{stroke:green}')), '><style>.dl-added{stroke:green}</style>');
end;

procedure TDLV314treerepPictureTest.ThePageOfAQuestion;
begin
  FFx.Ask('deps', 'uRingB');
  var Page: string:= FFx.FileOf('deps', 'index.html');
  var Links: Integer:= TRegEx.Matches(FFx.FileOf('deps', 'graph.svg'), RE_LINK).Count;
  Assert.IsTrue(Links > 0, 'control: the drawing has links');
  Assert.Contains(Image(Page), '<polygon');
  Assert.AreEqual<Integer>(Links, TRegEx.Matches(TRegEx.Match(Page, RE_LAYER).Value, RE_LINK).Count);
  Assert.DoesNotContain(TRegEx.Replace(Page, RE_LAYER, ''), '<polygon');
end;

procedure TDLV314treerepPictureTest.ThePageOfRender;
begin
  var Folder: string:= TPath.Combine(FFx.Fx.Work, 'render');
  FFx.Run(['graph', '--render', Folder]);
  var Page: string:= TFile.ReadAllText(TPath.Combine(Folder, 'index.html'));
  Assert.Contains(Image(Page), '<polygon');
  Assert.DoesNotContain(TRegEx.Replace(Page, RE_LAYER, ''), '<polygon');
  Assert.Contains(Page, 'form-action ''none''');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314treerepPictureTest);

end.
