unit DLT.V290Guide29.Text;

/// <summary>Markdown of a guide as HTML: what is read, what stays text, and that nothing of it is markup of the page.</summary>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Site.GuideText;

type
  /// <summary>RenderGuide, without files or an index.</summary>
  [TestFixture]
  [Category('v290guide29')]
  TDLGuideTextTest = class
  strict private
    function Html(const pText: string): string;
    function Hooks: TGuideHooks;
  public
    /// <summary>Headings, lists in lists, quotes, tables, rules, code and line breaks.</summary>
    [Test] procedure Blocks;
    /// <summary>Bold, italic, struck out, code, escapes and entities; signs inside words and code stay.</summary>
    [Test] procedure Inlines;
    /// <summary>[[name]], [[name|text]] and [text](address) ask for an answer with the right line; in code they are text.</summary>
    [Test] procedure LinksKnowTheirLine;
    /// <summary>A name without an answer keeps its text and gets no link.</summary>
    [Test] procedure NoAnswerNoLink;
    /// <summary>The first heading can be the title of the page; equal headings get different ids.</summary>
    [Test] procedure Headings;
    /// <summary>Front matter and comments are dropped, a comment without an end is text.</summary>
    [Test] procedure WhatIsLeftOut;
    /// <summary>Scripts, tags, attributes, pictures and addresses of every kind: the page holds only the elements of the reader.</summary>
    [Test] procedure HostileTextStaysText;
    /// <summary>Deep nesting and long runs of opening signs end, and soon.</summary>
    [Test] procedure HostileShapesEnd;
    /// <summary>A letter outside ASCII is one number, a picture character too.</summary>
    [Test] procedure OtherLetters;
  end;

/// <summary>Fails when HTML holds an element, attribute or address a guide page does not write itself.</summary>
/// <param name="pHtml">The article of a guide page.</param>
/// <param name="pWhat">Names the case in the message.</param>
procedure AssertOnlyOwnMarkup(const pHtml, pWhat: string);

/// <summary>The first element or address in HTML that a guide page does not write itself.</summary>
/// <param name="pHtml">The article of a guide page.</param>
/// <returns>The tag or attribute; '' when there is none.</returns>
function ForeignMarkup(const pHtml: string): string;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.RegularExpressions;

const
  SOON_MS = 20000;  { the machine may be busy; without a limit in the reader these take minutes }

function ForeignMarkup(const pHtml: string): string;
const
  OWN_TAG = '^</?(?:article|h[2-6]|p|br|hr|pre|code|strong|em|del|ul|ol|li|blockquote|table|tr|th|td|a|figure|figcaption)' +
    '(?: (?:id|class|href|rel|start)="[^"<>]*")*>$';
  OWN_ADDRESS = '^(?:https?://|mailto:|draglint://open\?|\.\./(?:units|types|guides)/[^:]*$|#g-|[A-Za-z0-9._-]+\.html(?:#g-.*)?$)';
begin
  for var Tag in TRegEx.Matches(pHtml, '<[^>]*>?') do
    if not TRegEx.IsMatch(Tag.Value, OWN_TAG) then
      Exit(Tag.Value);
  for var Href in TRegEx.Matches(pHtml, 'href="([^"]*)"') do
    if not TRegEx.IsMatch(Href.Groups[1].Value, OWN_ADDRESS, [roIgnoreCase]) then
      Exit(Href.Value);
  Result:= '';
end;

procedure AssertOnlyOwnMarkup(const pHtml, pWhat: string);
begin
  Assert.AreEqual('', ForeignMarkup(pHtml), pWhat);
end;

{ answers every name and web address, and writes the line into the link }
function TDLGuideTextTest.Hooks: TGuideHooks;
begin
  Result:= Default(TGuideHooks);
  Result.NameLink:= function(const pTarget: string; pLine: Integer): TGuideLink
    begin
      Result:= Default(TGuideLink);
      if pTarget = 'Gone' then
        Exit;
      Result.Href:= 'n.html#g-' + IntToStr(pLine);
      Result.Caption:= pTarget;
      Result.IsCode:= True;
    end;
  Result.AddressLink:= function(const pTarget: string; pLine: Integer): TGuideLink
    begin
      Result:= Default(TGuideLink);
      if pTarget.StartsWith('https://') then
        Result.Href:= pTarget + '?' + IntToStr(pLine);
    end;
end;

function TDLGuideTextTest.Html(const pText: string): string;
begin
  Result:= RenderGuide(pText, Hooks, False).Html.Replace(#10, '');
end;

procedure TDLGuideTextTest.Blocks;
begin
  Assert.AreEqual('<h2 id="g-one">One</h2><p>text' + 'more</p>', Html('# One'#13#10'text'#13#10'more'));
  Assert.AreEqual('<h2 id="g-one">One</h2><h2 id="g-two">Two</h2>', Html('One'#10'==='#10'Two'#10'---'));
  Assert.AreEqual('<ul><li>a<ul><li>b</li></ul></li><li>c</li></ul>', Html('- a'#10'  - b'#10'- c'));
  Assert.AreEqual('<ol start="3"><li>a</li><li>b</li></ol><p>end</p>', Html('3. a'#10'4. b'#10#10'end'));
  Assert.AreEqual('<ul><li><p>a</p></li><li><p>b</p></li></ul>', Html('* a'#10#10'* b'));
  Assert.AreEqual('<ul><li>a<pre class="code">x  y</pre></li></ul>', Html('- a'#10'  ```'#10'  x'#10'    y'#10'  ```'));
  Assert.AreEqual('<blockquote><p>a</p></blockquote><p>b</p>', Html('> a'#10#10'b'));
  Assert.AreEqual('<table><tr><th>a</th><th>b</th></tr><tr><td>1|2</td><td><code>x</code></td></tr></table>',
    Html('| a | b |'#10'|---|:-:|'#10'| 1\|2 | `x` |'));
  Assert.AreEqual('<p>a | b</p>', Html('a | b'), 'no line of dashes, no table');
  Assert.AreEqual('<p>a</p><hr><p>b</p>', Html('a'#10#10'* * *'#10'b'));
  Assert.AreEqual('<pre class="code">if a &lt; b then</pre>', Html('    if a < b then'));
  Assert.AreEqual('<pre class="code">**x** [[y]]</pre>', Html('~~~pascal'#10'**x** [[y]]'#10'~~~'));
  Assert.AreEqual('<pre class="code">open</pre>', Html('```'#10'open'), 'a fence without an end goes to the end of the file');
  Assert.AreEqual('<p>a<br>b<br>c</p>', Html('a  '#10'b\'#10'c').Replace('  <br>', '<br>'));
  Assert.AreEqual('<p>in 1997. year</p>', Html('in 1997. year'));
end;

procedure TDLGuideTextTest.Inlines;
begin
  Assert.AreEqual('<p><strong>a</strong> <em>b</em> <strong>c</strong> <em>d</em> <del>e</del></p>', Html('**a** *b* __c__ _d_ ~~e~~'));
  Assert.AreEqual('<p><strong><em>a</em></strong> <em>b <strong>c</strong> d</em></p>', Html('***a*** *b **c** d*'));
  Assert.AreEqual('<p>snake_case_name 2 * 3 * 4 ** x</p>', Html('snake_case_name 2 * 3 * 4 ** x'));
  Assert.AreEqual('<p><code>a*b*c</code> <code>x `y` z</code></p>', Html('`a*b*c` `` x `y` z ``'));
  Assert.AreEqual('<p><em>a <code>*</code> b</em></p>', Html('*a `*` b*'));
  Assert.AreEqual('<p>`` open ` text</p>', Html('`` open ` text'));
  Assert.AreEqual('<p>*a* [[b]] \x</p>', Html('\*a\* \[[b]] \x'));
  Assert.AreEqual('<p>TList&lt;T&gt; &amp; &quot; &amp;copy;</p>', Html('TList&lt;T&gt; &amp; " &copy;'));
end;

procedure TDLGuideTextTest.LinksKnowTheirLine;
begin
  Assert.AreEqual('<p>a <a href="n.html#g-2"><code>U.T</code></a></p>', Html(#10'a [[U.T]]'));
  Assert.AreEqual('<p>ab <a href="n.html#g-2">the type</a>c <a href="n.html#g-3"><code>V</code></a></p>', Html('a'#10'b [[U.T|the type]]'#10'c [[V]]'));
  Assert.AreEqual('<ul><li>x</li><li>y<strong>z<a href="n.html#g-3"><code>V</code></a></strong></li></ul>', Html('- x'#10'- y**z'#10'  [[V]]**'));
  Assert.AreEqual('<p><a href="https://a.b/(c)?1">see <strong>it</strong></a></p>', Html('[see **it**](https://a.b/(c) "title")'));
  Assert.AreEqual('<p><a href="https://a.b?1">https://a.b</a></p>', Html('<https://a.b>'));
  Assert.AreEqual('<p><code>[[U.T]]</code></p>', Html('`[[U.T]]`'));
  Assert.AreEqual('<table><tr><th>a</th><th>b</th></tr><tr><td><a href="n.html#g-3">t</a></td></tr></table>',
    Html('a|b'#10'-|-'#10'[[U\|t]]|'#10), 'a short row stays short');
end;

procedure TDLGuideTextTest.NoAnswerNoLink;
begin
  Assert.AreEqual('<p>Gone and the words and this</p>', Html('[[Gone]] and [[Gone|the words]] and [this](javascript:alert(1))'));
  Assert.AreEqual('<p>U.T</p>', RenderGuide('[[U.T]]', Default(TGuideHooks), False).Html.Trim);
end;

procedure TDLGuideTextTest.Headings;
begin
  var Page:= RenderGuide('# The *title*'#10#10'## Part one!'#10'## Part one!'#10'## Part one-1'#10'# Top', Hooks, True);
  Assert.AreEqual('<h2 id="g-part-one">Part one!</h2>'#10'<h2 id="g-part-one-1">Part one!</h2>'#10'<h2 id="g-part-one-1-1">Part one-1</h2>'#10 +
    '<h2 id="g-top">Top</h2>', Page.Html.Trim);
  Assert.AreEqual('g-the-title', Page.TitleAnchor);
  Assert.AreEqual<Integer>(5, Length(Page.Anchors));
  Assert.Contains(Page.Plain, 'The title');
  Assert.AreEqual('', RenderGuide('text'#10'# Later', Hooks, True).TitleAnchor);
end;

procedure TDLGuideTextTest.WhatIsLeftOut;
begin
  Assert.AreEqual('<p>a</p>', Html('---'#10'title: x'#10'---'#10'a'));
  Assert.AreEqual('<p>a</p><p>b</p>', Html('a'#10'<!-- [[Gone]]'#10'more -->'#10'b'));
  Assert.AreEqual('<p>&lt;!-- open</p>', Html('<!-- open'));
  Assert.AreEqual('<pre class="code">&lt;!-- x --&gt;</pre>', Html('```'#10'<!-- x -->'#10'```'));
end;

procedure TDLGuideTextTest.HostileTextStaysText;
const
  TEXTS: array[0..25] of string = (
    '<script>alert(1)</script>',
    '<img src=x onerror=alert(1)>',
    '<iframe src="https://evil.example"></iframe>',
    '![x](https://evil.example/track.png)',
    '![x" onload="alert(1)](javascript:alert(1))',
    '[x](javascript:alert(1))',
    '[x](JaVaScRiPt:alert(1))',
    '[x](java'#9'script:alert(1))',
    '[x](javascript&#58;alert(1))',
    '[x](data:text/html;base64,PHNjcmlwdD4=)',
    '[x](vbscript:msgbox)',
    '[x](//evil.example/a)',
    '[x](\\evil.example\share)',
    '[x](file:///c:/windows/win.ini)',
    '[x](https://ok.example/" onclick="alert(1))',
    '[x](https://ok.example/"><script>alert(1)</script>)',
    '<https://ok.example/"onmouseover="alert(1)>',
    '[[U.T" onclick="alert(1)]]',
    '[[U|<script>alert(1)</script>]]',
    '# <svg onload=alert(1)>',
    '# x" onclick="alert(1)',
    '```"><script>alert(1)</script>'#10'</pre><script>alert(1)</script>'#10'```',
    '`</code><script>alert(1)</script>`',
    '| <b>a</b> | b |'#10'|---|---|'#10'| </td><script>x</script> | c |',
    '1. <style>@import "https://evil.example"</style>',
    '&lt;script&gt;alert(1)&lt;/script&gt;');
begin
  for var S in TEXTS do
    AssertOnlyOwnMarkup(Html(S), S);
  { the check itself sees what it looks for }
  Assert.AreEqual('<p onclick="x">', ForeignMarkup('<p onclick="x">'));
  Assert.AreEqual('href="javascript:x"', ForeignMarkup('<a href="javascript:x">'));
  Assert.AreEqual('<script>', ForeignMarkup('<p>a</p><script>'));
  Assert.AreEqual('<p>[image: a plan]</p>', Html('![a plan](https://evil.example/track.png)'));
end;

procedure TDLGuideTextTest.HostileShapesEnd;

  function Many(const pPart: string; pCount: Integer): string;
  begin
    Result:= '';
    var SB:= TStringBuilder.Create;
    try
      for var I:= 1 to pCount do
        SB.Append(pPart);
      Result:= SB.ToString;
    finally
      SB.Free;
    end;
  end;

begin
  var Watch:= TStopwatch.StartNew;
  for var Part in TArray<string>.Create('> ', '- ', '[', '[[', '![', '*a ', '**a ', '_a ', '`a', '``` ', '<', '&', '\', '|', '*_', '# ', '<!--'#10, '-', '~~a ', '(', '1. ') do
  begin
    AssertOnlyOwnMarkup(Html(Many(Part, 20000)), Part);
    AssertOnlyOwnMarkup(Html(Many(Part, 200) + 'x' + Many(#10 + Part, 2000)), Part + ' lines');
  end;
  Assert.IsTrue(Watch.ElapsedMilliseconds < SOON_MS, Format('%d ms', [Watch.ElapsedMilliseconds]));
end;

procedure TDLGuideTextTest.OtherLetters;
begin
  Assert.AreEqual('<h2 id="g-gr&#252;&#223;e">Gr&#252;&#223;e &#128640;</h2>', Html('# Gr'#$00FC#$00DF'e '#$D83D#$DE80).Replace('e-"', 'e"'));
  Assert.AreEqual('<p>&#65533;x</p>', Html(#$D83D'x'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLGuideTextTest);

end.
