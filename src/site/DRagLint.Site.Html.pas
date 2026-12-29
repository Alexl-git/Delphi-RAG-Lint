unit DRagLint.Site.Html;

{ drag-lint 1.60 -- lane SITE (G-77 S3): the text half of the API reference site. Pure functions, no I/O:
  HTML escaping that keeps every page 7-bit ASCII, the page-file slug of a qualified name, and the DocInsight
  (XMLDoc) renderer -- the stored doc fields of symbol_docs (summary, remarks, returns, params, exceptions,
  see-also, example, since, deprecated) as one HTML block. The renderer never reads the source: the index is the
  only input, so the same index gives the same bytes (the site's determinism rule). }

interface


type
  /// <summary>Maps a cref (a qualified or short symbol name, as the doc comment wrote it) to the site-root-relative
  /// URL of the page or anchor that documents it.</summary>
  /// <param name="pCref">The cref text, as written.</param>
  /// <returns>The URL relative to the site root (e.g. <c>types/A.TFoo.html#m-Load</c>); '' when no generated page
  /// documents the symbol (the renderer then writes the name as code, never a dead link).</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Html.pas), DRagLint.Site.Generator.ResolverFor (DRagLint.Site.Generator.pas), DRagLint.Site.Html.DocXmlToHtml (DRagLint.Site.Html.pas), DRagLint.Site.Html.RenderDocBlock (DRagLint.Site.Html.pas), DRagLint.Site.Html.TDocWriter.Create (DRagLint.Site.Html.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteLinkResolver = reference to function(const pCref: string): string;

  /// <summary>One named doc item: a param (Name = parameter name) or an exception (Name = exception type).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Html.pas), DRagLint.Site.Model.ParseItems (DRagLint.Site.Model.pas)</para>
  /// <para>Used in units: DRagLint.Site.Html, DRagLint.Site.Model</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteDocItem = record
    /// <summary>The parameter name or the exception type, as written.</summary>
    Name: string;
    /// <summary>The item's XMLDoc text (inner markup allowed).</summary>
    Desc: string;
  end;

  /// <summary>The DocInsight fields of one symbol, as symbol_docs stores them.</summary>
  /// <remarks>
  /// Every text field may hold inner XMLDoc markup (para, c, code, see, paramref, list); the renderer
  /// handles it. An empty field is not rendered.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Site.Generator.ResolverFor (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Model.LoadDocs (DRagLint.Site.Model.pas), DRagLint.Site.Model.SiteDocOf (DRagLint.Site.Model.pas), DRagLint.Site.Model.TSiteLoader.DocOf (DRagLint.Site.Model.pas), DRagLint.Site.Search.SiteSearchFiles (DRagLint.Site.Search.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Site.Generator, DRagLint.Site.Html, DRagLint.Site.Model, DRagLint.Site.Search</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteDoc = record
    /// <summary>The summary text.</summary>
    Summary: string;
    /// <summary>The remarks text.</summary>
    Remarks: string;
    /// <summary>The returns text.</summary>
    Returns: string;
    /// <summary>The example text.</summary>
    Example: string;
    /// <summary>The since text.</summary>
    Since: string;
    /// <summary>True when the doc comment marks the symbol deprecated.</summary>
    Deprecated: Boolean;
    /// <summary>The params, in comment order.</summary>
    Params: TArray<TSiteDocItem>;
    /// <summary>The exceptions (exception cref), in comment order.</summary>
    Exceptions: TArray<TSiteDocItem>;
    /// <summary>The seealso crefs, in comment order.</summary>
    SeeAlso: TArray<string>;
    /// <summary>The qualified name of the base declaration the text comes from; '' for an own comment.</summary>
    InheritedFrom: string;
    /// <summary>True when the index holds a doc comment for the symbol at all.</summary>
    /// <returns>True when any field is set.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Site.Html.RenderDocBlock (DRagLint.Site.Html.pas)</para>
    /// <para>Returns: HasText or HasItems or Deprecated</para>
    /// <para>Reads: Summary, Remarks, Returns, Example, Since, Params, Exceptions, SeeAlso (+1 more)</para>
    /// <para>Effect-free (proven)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasAny: Boolean;
  end;

/// <summary>Escapes text for an HTML element or a double-quoted attribute.</summary>
/// <param name="pText">Any text.</param>
/// <returns>pText with &amp; &lt; &gt; and the double quote escaped, and every character outside printable 7-bit
/// ASCII (tab, CR and LF excepted) written as a numeric reference, so the page stays 7-bit ASCII.</returns>
/// <exception cref="ERangeError"><!-- drag-lint:auto exc -->via System.SysUtils.TStringBuilder.Create</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Explorer.Page.AddGuide (DRagLint.Explorer.Page.pas), DRagLint.Explorer.Page.AddHeader (DRagLint.Explorer.Page.pas), DRagLint.Explorer.Page.AddPlainList (DRagLint.Explorer.Page.pas), DRagLint.Explorer.Page.ExplorerPageHtml (DRagLint.Explorer.Page.pas), DRagLint.Explorer.Page.SummaryText (DRagLint.Explorer.Page.pas) (+118 more)</para>
/// <para>Calls: System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/1, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <para>Complexity: 15 (cyclomatic, outer body), 33 lines (full implementation)</para>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HtmlEscape(const pText: string): string;

/// <summary>The page file name (without extension) of a qualified name.</summary>
/// <param name="pQName">The qualified name.</param>
/// <returns>pQName with every character outside A-Z a-z 0-9 '.' '-' '_' replaced by '_'.</returns>
/// <remarks>
/// Two names that differ only by case, or only by replaced characters, give the same slug; the
/// generator makes them unique (it adds a suffix in its own fixed page order).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Explorer.Wiki.TExplorerWiki.Create (DRagLint.Explorer.Wiki.pas), DRagLint.Site.Guides.TSiteGuides.SetUrls (DRagLint.Site.Guides.pas), DRagLint.Site.Model.TSiteLoader.AssignUrls (DRagLint.Site.Model.pas), DRagLint.Site.Model.TSiteLoader.ReadMembers (DRagLint.Site.Model.pas), DRagLint.Site.Search.TSiteSearchBuilder.AddMember (DRagLint.Site.Search.pas) (+1 more)</para>
/// <para>Returns: TRegEx.Replace(pQName, '[^A-Za-z0-9._-]', '_')</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SiteSlug(const pQName: string): string;

/// <summary>The address of a link on a page.</summary>
/// <param name="pPrefix">What leads from the page to the root of the site.</param>
/// <param name="pUrl">Relative to the root, or an absolute address, which stays as it is.</param>
/// <returns>The address, not escaped.</returns>
function PrefixedUrl(const pPrefix, pUrl: string): string;

/// <summary>A doc text as one short plain line, for a list, a search index or a tooltip.</summary>
/// <param name="pXml">The XMLDoc text as symbol_docs stores it.</param>
/// <param name="pMaxChars">Longest result; a longer text is cut and ends with '...'.</param>
/// <returns>The text without comments and tags, a see / seealso as the name it points to, every run of white space as one
/// blank, the four XML entities decoded. It is plain text: escape it (HtmlEscape) before it goes into a page.</returns>
function PlainSummary(const pXml: string; pMaxChars: Integer): string;

/// <summary>A doc text as one plain line that keeps the names it refers to.</summary>
/// <param name="pXml">The XMLDoc text as symbol_docs stores it.</param>
/// <returns>The words a reader sees on the page: tags dropped, the name of a see, seealso or paramref in its place, entities
/// decoded, white space as one blank. It is plain text: escape it (HtmlEscape) before it goes into a page.</returns>
function PlainDocText(const pXml: string): string;

/// <summary>Renders the whole DocInsight block of one symbol.</summary>
/// <param name="pDoc">The doc fields.</param>
/// <param name="pResolve">Resolves a see / seealso / exception cref to a site-root-relative URL; nil = no links.</param>
/// <param name="pRootPrefix">Prepended to every resolved URL ('' on the hub, '../' on a page one folder down).</param>
/// <returns>'' when pDoc has no field; else one <c>div class="doc"</c> holding, in this order and only when set:
/// deprecated, summary (<c>doc-summary</c>), params (<c>doc-params</c>), returns (<c>doc-returns</c>), exceptions
/// (<c>doc-exc</c>, one row per exception type), remarks (<c>doc-remarks</c>), example (<c>doc-example</c>), since,
/// see also (<c>doc-seealso</c>). Inside each text: para becomes p, c and paramref code, code a code block, list a list,
/// see / seealso a link (or code when the cref has no page); the drag-lint:auto markers are dropped and any other tag
/// is shown as escaped text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Site.Generator.TSiteRun.MemberHtml (DRagLint.Site.Generator.pas), DRagLint.Site.Generator.TSiteRun.PageHtml (DRagLint.Site.Generator.pas)</para>
/// <para>Calls: DRagLint.Site.Html.DocXmlToHtml, DRagLint.Site.Html.HtmlEscape, DRagLint.Site.Html.Section, DRagLint.Site.Html.TSiteDoc.HasAny, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Replace/2</para>
/// <para>Returns: ''; SB.ToString</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 51 lines (full implementation)</para>
/// <seealso cref="DRagLint.Site.Html.DocXmlToHtml"/>
/// <seealso cref="DRagLint.Site.Html.HtmlEscape"/>
/// <seealso cref="DRagLint.Site.Html.Section"/>
/// <seealso cref="DRagLint.Site.Html.TSiteDoc.HasAny"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderDocBlock(const pDoc: TSiteDoc; const pResolve: TSiteLinkResolver; const pRootPrefix: string): string;

implementation

uses
  System.SysUtils,
  System.Character, System.RegularExpressions, System.Generics.Collections, System.StrUtils;

const
  LF = #10;
  FIRST_PRINTABLE = #32;
  LAST_PRINTABLE = #126;
  FIRST_HIGH = #$D800;
  LAST_HIGH = #$DBFF;
  FIRST_LOW = #$DC00;
  LAST_LOW = #$DFFF;
  NO_CHARACTER = '&#65533;';
  { one token: an XML comment, a tag, or a run of text }
  RE_TOKEN = '(?s)<!--.*?-->|<(/?)([A-Za-z][A-Za-z0-9]*)((?:\s+[A-Za-z_:][-A-Za-z0-9_:.]*\s*=\s*(?:"[^"]*"|''[^'']*''))*)\s*(/?)>';
  RE_ATTR = '([A-Za-z_:][-A-Za-z0-9_:.]*)\s*=\s*(?:"([^"]*)"|''([^'']*)'')';
  RE_ENTITY = '&(#[0-9]+|#x[0-9A-Fa-f]+|lt|gt|amp|quot|apos);';
  G_CLOSE = 1;
  G_NAME = 2;
  G_ATTRS = 3;
  G_SELF = 4;
  G_ATTR_NAME = 1;
  G_ATTR_DQ = 2;
  G_ATTR_SQ = 3;
  HEX_PREFIX = '#x';
  DEC_PREFIX = '#';
  MAX_BMP = $FFFF;
  { the escaped text is assumed at most one eighth longer: only the builder's first capacity }
  ESCAPE_SLACK_DIVISOR = 8;

function TSiteDoc.HasAny: Boolean;
begin
  var HasText:= (Summary <> '') or (Remarks <> '') or (Returns <> '') or (Example <> '') or (Since <> '');
  var HasItems:= (Length(Params) > 0) or (Length(Exceptions) > 0) or (Length(SeeAlso) > 0);
  Result:= HasText or HasItems or Deprecated;
end;

function HtmlEscape(const pText: string): string;
begin
  var SB:= TStringBuilder.Create(Length(pText) + Length(pText) div ESCAPE_SLACK_DIVISOR);
  try
    for var I:= 1 to Length(pText) do
    begin
      var C:= pText[I];
      case C of
        '&': SB.Append('&amp;');
        '<': SB.Append('&lt;');
        '>': SB.Append('&gt;');
        '"': SB.Append('&quot;');
        #9, #10, #13: SB.Append(C);
        { a character of two halves has one number; a half alone has none }
        FIRST_HIGH..LAST_HIGH:
          if (I < Length(pText)) and pText[I + 1].IsLowSurrogate then
            SB.Append('&#').Append(Char.ConvertToUtf32(C, pText[I + 1])).Append(';')
          else
            SB.Append(NO_CHARACTER);
        FIRST_LOW..LAST_LOW:
          if (I = 1) or not pText[I - 1].IsHighSurrogate then
            SB.Append(NO_CHARACTER);
      else
        if (C < FIRST_PRINTABLE) or (C > LAST_PRINTABLE) then
          SB.Append('&#').Append(Ord(C)).Append(';')
        else
          SB.Append(C);
      end;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function PrefixedUrl(const pPrefix, pUrl: string): string;
begin
  Result:= if pUrl.Contains('://') then pUrl else pPrefix + pUrl;
end;

function SiteSlug(const pQName: string): string;
begin
  Result:= TRegEx.Replace(pQName, '[^A-Za-z0-9._-]', '_');
end;

function PlainSummary(const pXml: string; pMaxChars: Integer): string;
const
  ELLIPSIS = '...';
begin
  var S:= TRegEx.Replace(pXml, '(?s)<!--.*?-->', '');
  S:= TRegEx.Replace(S, '<(?:see|seealso)\s+cref="([^"]*)"\s*/>', '$1');
  S:= TRegEx.Replace(S, '<[^>]+>', ' ');
  S:= TRegEx.Replace(S, '\s+', ' ').Trim;
  S:= S.Replace('&lt;', '<').Replace('&gt;', '>').Replace('&quot;', '"').Replace('&amp;', '&');
  if Length(S) > pMaxChars then
    S:= S.Substring(0, pMaxChars - Length(ELLIPSIS)).TrimRight + ELLIPSIS;
  Result:= S;
end;

{ the XML entities of a text run decoded: the five named ones and numeric references }
function EntityText(const pEntity, pWhole: string): string;
begin
  if pEntity = 'lt' then
    Exit('<');
  if pEntity = 'gt' then
    Exit('>');
  if pEntity = 'amp' then
    Exit('&');
  if pEntity = 'quot' then
    Exit('"');
  if pEntity = 'apos' then
    Exit('''');
  var Code:= if pEntity.StartsWith(HEX_PREFIX) then StrToIntDef('$' + pEntity.Substring(Length(HEX_PREFIX)), -1)
    else StrToIntDef(pEntity.Substring(Length(DEC_PREFIX)), -1);
  Result:= if (Code > 0) and (Code <= MAX_BMP) then Char(Code) else pWhole;
end;

function DecodeEntities(const pText: string): string;
begin
  if pText.IndexOf('&') < 0 then
    Exit(pText);
  var SB:= TStringBuilder.Create;
  try
    var Pos:= 0;
    for var M in TRegEx.Matches(pText, RE_ENTITY) do
    begin
      SB.Append(pText.Substring(Pos, M.Index - 1 - Pos));
      SB.Append(EntityText(M.Groups[1].Value, M.Value));
      Pos:= M.Index - 1 + M.Length;
    end;
    SB.Append(pText.Substring(Pos));
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function AttrValue(const pAttrs, pName: string): string;
begin
  for var M in TRegEx.Matches(pAttrs, RE_ATTR) do
    if SameText(M.Groups[G_ATTR_NAME].Value, pName) then
      Exit(if M.Groups[G_ATTR_DQ].Success and (M.Groups[G_ATTR_DQ].Length > 0) then M.Groups[G_ATTR_DQ].Value
        else M.Groups[G_ATTR_SQ].Value);
  Result:= '';
end;

type
  { the renderer's state: the output and the stack of HTML elements it opened (their closing tags) }
  TDocWriter = class
  strict private
    FOut: TStringBuilder;
    FOpen: TList<string>;
    FResolve: TSiteLinkResolver;
    FPrefix: string;
    function Href(const pCref: string): string;
  public
    constructor Create(const pResolve: TSiteLinkResolver; const pPrefix: string);
    destructor Destroy; override;
    procedure Text(const pRaw: string);
    procedure Open(const pXmlName, pHtmlOpen, pHtmlClose: string);
    procedure Close(const pXmlName: string);
    procedure Ref(const pCref: string; pSelfClosing: Boolean; const pXmlName: string);
    procedure Code(const pName: string);
    function Finish: string;
  end;

constructor TDocWriter.Create(const pResolve: TSiteLinkResolver; const pPrefix: string);
begin
  inherited Create;
  FOut:= TStringBuilder.Create;
  FOpen:= TList<string>.Create;
  FResolve:= pResolve;
  FPrefix:= pPrefix;
end;

destructor TDocWriter.Destroy;
begin
  FOpen.Free;
  FOut.Free;
  inherited Destroy;
end;

function TDocWriter.Href(const pCref: string): string;
begin
  Result:= if Assigned(FResolve) then FResolve(pCref) else '';
  if Result <> '' then
    Result:= PrefixedUrl(FPrefix, Result);
end;

procedure TDocWriter.Text(const pRaw: string);
begin
  FOut.Append(HtmlEscape(DecodeEntities(pRaw)));
end;

{ FOpen holds 'xmlname|</html>' so a closing XML tag finds its own element }
procedure TDocWriter.Open(const pXmlName, pHtmlOpen, pHtmlClose: string);
begin
  FOut.Append(pHtmlOpen);
  FOpen.Add(LowerCase(pXmlName) + '|' + pHtmlClose);
end;

procedure TDocWriter.Close(const pXmlName: string);
begin
  var Key:= LowerCase(pXmlName) + '|';
  var At:= -1;
  for var I:= FOpen.Count - 1 downto 0 do
    if FOpen[I].StartsWith(Key) then
    begin
      At:= I;
      Break;
    end;
  if At < 0 then
    Exit;  { a stray closing tag: dropped }
  while FOpen.Count > At do
  begin
    var Top:= FOpen.Last;
    FOut.Append(Top.Substring(Top.IndexOf('|') + 1));
    FOpen.Delete(FOpen.Count - 1);
  end;
end;

procedure TDocWriter.Ref(const pCref: string; pSelfClosing: Boolean; const pXmlName: string);
begin
  var Url:= Href(pCref);
  var OpenTag:= if Url <> '' then '<a href="' + HtmlEscape(Url) + '">' else '<code>';
  var CloseTag:= if Url <> '' then '</a>' else '</code>';
  if pSelfClosing then
    FOut.Append(OpenTag).Append(HtmlEscape(pCref)).Append(CloseTag)
  else
    Open(pXmlName, OpenTag, CloseTag);
end;

procedure TDocWriter.Code(const pName: string);
begin
  FOut.Append('<code>').Append(HtmlEscape(pName)).Append('</code>');
end;

function TDocWriter.Finish: string;
begin
  while FOpen.Count > 0 do
    Close(FOpen.Last.Substring(0, FOpen.Last.IndexOf('|')));
  Result:= FOut.ToString.Trim;
end;

{ the XMLDoc elements that map one to one onto an HTML element pair }
function PairedElement(const pName: string; out pOpen, pClose: string): Boolean;
begin
  Result:= True;
  pOpen:= '';
  pClose:= '';
  if (pName = 'para') or (pName = 'p') then
  begin
    pOpen:= '<p>';
    pClose:= '</p>';
  end
  else if pName = 'c' then
  begin
    pOpen:= '<code>';
    pClose:= '</code>';
  end
  else if pName = 'code' then
  begin
    pOpen:= '<pre><code>';
    pClose:= '</code></pre>';
  end
  else if (pName = 'b') or (pName = 'i') or (pName = 'em') or (pName = 'strong') then
  begin
    pOpen:= '<' + pName + '>';
    pClose:= '</' + pName + '>';
  end
  else if pName = 'list' then
  begin
    pOpen:= '<ul>';
    pClose:= '</ul>';
  end
  else if pName = 'item' then
  begin
    pOpen:= '<li>';
    pClose:= '</li>';
  end
  else
    Result:= False;
end;

{ one XMLDoc tag (pM matched RE_TOKEN, not a comment) written through pW }
procedure WriteTag(pW: TDocWriter; const pM: TMatch);
begin
  var IsClose:= pM.Groups[G_CLOSE].Value = '/';
  var Name:= LowerCase(pM.Groups[G_NAME].Value);
  var Attrs:= if pM.Groups[G_ATTRS].Success then pM.Groups[G_ATTRS].Value else '';
  var SelfClosing:= pM.Groups[G_SELF].Value = '/';
  var HtmlOpen, HtmlClose: string;
  if PairedElement(Name, HtmlOpen, HtmlClose) then
  begin
    if IsClose then
      pW.Close(Name)
    else if not SelfClosing then
      pW.Open(Name, HtmlOpen, HtmlClose);
  end
  else if (Name = 'description') or (Name = 'term') or (Name = 'listheader') then
    { list item parts: their text is the item's text }
  else if Name = 'br' then
    pW.Text(' ')
  else if (Name = 'see') or (Name = 'seealso') then
  begin
    if IsClose then
      pW.Close(Name)
    else
    begin
      var Cref:= AttrValue(Attrs, 'cref');
      if Cref = '' then
        Cref:= AttrValue(Attrs, 'langword');
      if Cref = '' then
        Cref:= AttrValue(Attrs, 'href');
      pW.Ref(Cref, SelfClosing, Name);
    end;
  end
  else if (Name = 'paramref') or (Name = 'typeparamref') then
  begin
    if not IsClose then
      pW.Code(AttrValue(Attrs, 'name'));
  end
  else
    pW.Text(pM.Value.Replace('&', '&amp;'));  { an unknown tag stays visible as text }
end;

/// <summary>Renders one XMLDoc text (a doc field with its inner markup) as HTML.</summary>
/// <param name="pXml">The field text as stored: plain text, entities and XMLDoc tags.</param>
/// <param name="pResolve">Resolves a see / seealso cref to a site-root-relative URL; nil = no links.</param>
/// <param name="pRootPrefix">Prepended to every resolved URL ('' on the hub, '../' on a page one folder down).</param>
/// <returns>HTML: para becomes p, c becomes code, code becomes pre, see / seealso a link (or code when the cref
/// has no page), paramref / typeparamref code, list / item ul / li; XML comments (the drag-lint:auto markers) are
/// dropped; any other tag is shown as escaped text. Opened elements are closed, stray closing tags dropped.</returns>
/// <remarks>Pure; thread-safe when pResolve is.</remarks>
function DocXmlToHtml(const pXml: string; const pResolve: TSiteLinkResolver; const pRootPrefix: string): string;
begin
  var W:= TDocWriter.Create(pResolve, pRootPrefix);
  try
    var Pos:= 0;
    for var M in TRegEx.Matches(pXml, RE_TOKEN) do
    begin
      if M.Index - 1 > Pos then
        W.Text(pXml.Substring(Pos, M.Index - 1 - Pos));
      Pos:= M.Index - 1 + M.Length;
      if not M.Value.StartsWith('<!--') then  { the drag-lint:auto markers and any other XML comment are dropped }
        WriteTag(W, M);
    end;
    if Pos < Length(pXml) then
      W.Text(pXml.Substring(Pos));
    Result:= W.Finish;
  finally
    W.Free;
  end;
end;
{ the words an XMLDoc tag leaves in a plain text (pM matched RE_TOKEN, not a comment) }
function TagText(const pM: TMatch): string;
begin
  var Name:= LowerCase(pM.Groups[G_NAME].Value);
  var Attrs:= if pM.Groups[G_ATTRS].Success then pM.Groups[G_ATTRS].Value else '';
  if MatchText(Name, ['c', 'b', 'i', 'em', 'strong']) then
    Exit('');
  if MatchText(Name, ['para', 'p', 'code', 'list', 'item', 'description', 'term', 'listheader', 'br']) then
    Exit(' ');
  if MatchText(Name, ['paramref', 'typeparamref']) then
    Exit(AttrValue(Attrs, 'name'));
  if not MatchText(Name, ['see', 'seealso']) then
    Exit(DecodeEntities(pM.Value));  { an unknown tag stays visible as text }
  Result:= '';
  if pM.Groups[G_SELF].Value = '/' then
    for var Attr in ['cref', 'langword', 'href'] do
      if Result = '' then
        Result:= AttrValue(Attrs, Attr);
end;

function PlainDocText(const pXml: string): string;
begin
  var S:= pXml;
  if S.Contains('<') then
  begin
    var SB:= TStringBuilder.Create;
    try
      var Pos:= 0;
      for var M in TRegEx.Matches(S, RE_TOKEN) do
      begin
        SB.Append(DecodeEntities(S.Substring(Pos, M.Index - 1 - Pos)));
        if not M.Value.StartsWith('<!--') then
          SB.Append(TagText(M));
        Pos:= M.Index - 1 + M.Length;
      end;
      SB.Append(DecodeEntities(S.Substring(Pos)));
      S:= SB.ToString;
    finally
      SB.Free;
    end;
  end
  else
    S:= DecodeEntities(S);
  Result:= TRegEx.Replace(S, '\s+', ' ').Trim;
end;

function Section(const pClass, pLabel, pBody: string): string;
begin
  Result:= '<div class="' + pClass + '"><span class="doc-label">' + pLabel + '</span> ' + pBody + '</div>' + LF;
end;

function RenderDocBlock(const pDoc: TSiteDoc; const pResolve: TSiteLinkResolver; const pRootPrefix: string): string;
begin
  if not pDoc.HasAny then
    Exit('');
  var SB:= TStringBuilder.Create;
  try
    SB.Append('<div class="doc">').Append(LF);
    if pDoc.InheritedFrom <> '' then
      SB.Append('<div class="doc-from">Documentation inherited from ').Append(DocXmlToHtml('<see cref="' +
        pDoc.InheritedFrom.Replace('"', '&quot;') + '"/>', pResolve, pRootPrefix)).Append('</div>').Append(LF);
    if pDoc.Deprecated then
      SB.Append('<div class="doc-deprecated">Deprecated.</div>').Append(LF);
    if pDoc.Summary <> '' then
      SB.Append('<div class="doc-summary">').Append(DocXmlToHtml(pDoc.Summary, pResolve, pRootPrefix)).Append('</div>')
        .Append(LF);
    if Length(pDoc.Params) > 0 then
    begin
      SB.Append('<dl class="doc-params"><dt class="doc-label">Parameters</dt>').Append(LF);
      for var P in pDoc.Params do
        SB.Append('<dd><code>').Append(HtmlEscape(P.Name)).Append('</code> ')
          .Append(DocXmlToHtml(P.Desc, pResolve, pRootPrefix)).Append('</dd>').Append(LF);
      SB.Append('</dl>').Append(LF);
    end;
    if pDoc.Returns <> '' then
      SB.Append(Section('doc-returns', 'Returns', DocXmlToHtml(pDoc.Returns, pResolve, pRootPrefix)));
    if Length(pDoc.Exceptions) > 0 then
    begin
      SB.Append('<dl class="doc-exc"><dt class="doc-label">Exceptions</dt>').Append(LF);
      for var X in pDoc.Exceptions do
        SB.Append('<dd>').Append(DocXmlToHtml('<see cref="' + X.Name.Replace('"', '&quot;') + '"/>', pResolve,
          pRootPrefix)).Append(' ').Append(DocXmlToHtml(X.Desc, pResolve, pRootPrefix)).Append('</dd>').Append(LF);
      SB.Append('</dl>').Append(LF);
    end;
    if pDoc.Remarks <> '' then
      SB.Append(Section('doc-remarks', 'Remarks', DocXmlToHtml(pDoc.Remarks, pResolve, pRootPrefix)));
    if pDoc.Example <> '' then
      SB.Append(Section('doc-example', 'Example', DocXmlToHtml(pDoc.Example, pResolve, pRootPrefix)));
    if pDoc.Since <> '' then
      SB.Append(Section('doc-since', 'Since', DocXmlToHtml(pDoc.Since, pResolve, pRootPrefix)));
    if Length(pDoc.SeeAlso) > 0 then
    begin
      var Links: TArray<string>:= [];
      for var S in pDoc.SeeAlso do
        Links:= Links + [DocXmlToHtml('<see cref="' + S.Replace('"', '&quot;') + '"/>', pResolve, pRootPrefix)];
      SB.Append(Section('doc-seealso', 'See also', string.Join(', ', Links)));
    end;
    SB.Append('</div>').Append(LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

end.
