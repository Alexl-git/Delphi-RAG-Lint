unit DRagLint.Charts.Picture;

/// <summary>A chart drawing for a page: the drawing itself is an image, and only the links, tooltips and names lie over it as markup.</summary>
/// <remarks>Owner's safety order of 11 October 2026 (R27): a page shows an SVG file as an image, never as part of the page, because a browser runs no
/// script, follows no link and sends no form in an image, whatever the file holds. The layer over the image is written anew from a short list of
/// elements and attributes, every value encoded again; nothing of the file is copied into the page. Thread-safe: no state.</remarks>

interface

/// <summary>The drawing as an image alone: no link, no tooltip.</summary>
/// <param name="pSvg">The text of an SVG file, also a damaged or a hostile one.</param>
/// <returns>An img element with the drawing inside as base64; '' for an empty text.</returns>
function PlainPicture(const pSvg: string): string;

/// <summary>The drawing as an image with the links, tooltips, names and marks of its nodes over it.</summary>
/// <param name="pSvg">The text of an SVG file that Graphviz drew.</param>
/// <param name="pImageCss">Style rules for inside the image; '' for none.</param>
/// <param name="pLocalPages">True also keeps links to pages beside this one (a site); False keeps draglint: links and anchors only.</param>
/// <returns>One svg element: the image, and a layer that is not seen until the page marks one of its groups with the class unres or the mouse is on a
/// link. PlainPicture when the text has no readable size.</returns>
function LinkedPicture(const pSvg: string; const pImageCss: string = ''; pLocalPages: Boolean = False): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.NetEncoding,
  System.Generics.Collections,
  System.RegularExpressions,
  DRagLint.Charts.Text;

const
  SVG_OPEN = '<svg';
  XMLNS = 'xmlns=';
  XMLNS_SVG = ' xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"';
  DATA_URI = 'data:image/svg+xml;base64,';
  DRAG_LINT_LINK = 'draglint:';
  { an element with its attributes, or a run of text; anything that is not well formed fits neither and is passed over }
  RE_TOKEN = '<(/?)([A-Za-z]+)((?:\s+[A-Za-z_:][\w:.-]*\s*=\s*(?:"[^"<]*"|''[^''<]*''))*)\s*(/?)>|([^<]+)';
  RE_ATTR = '([A-Za-z_:][\w:.-]*)\s*=\s*(?:"([^"]*)"|''([^'']*)'')';
  RE_VIEW_BOX = '^\s*(-?[\d.]+)[\s,]+(-?[\d.]+)[\s,]+([\d.]+)[\s,]+([\d.]+)\s*$';
  RE_SIZE = '^[\d.]+(pt|px)?$';
  RE_SCHEME = '^[A-Za-z][A-Za-z0-9+.-]*:';
  RE_CONTROL = '[\x00-\x1F]';
  G_END = 1;
  G_NAME = 2;
  G_ATTRS = 3;
  G_CLOSED = 4;
  G_TEXT = 5;
  LAYER_ELEMENTS: TArray<string> = ['g', 'title', 'a', 'text', 'polygon', 'polyline', 'path', 'ellipse', 'circle', 'rect', 'line'];
  TEXT_ELEMENTS: TArray<string> = ['title', 'text'];
  LAYER_ATTRS: TArray<string> = ['id', 'class', 'transform', 'points', 'd', 'x', 'y', 'x1', 'y1', 'x2', 'y2', 'cx', 'cy', 'r', 'rx', 'ry', 'width', 'height',
    'fill', 'stroke', 'stroke-width', 'stroke-dasharray', 'text-anchor', 'font-family', 'font-size', 'font-weight', 'font-style', 'xlink:title', 'target'];
  LINK_ATTRS: TArray<string> = ['href', 'xlink:href'];
  { A text is transparent, not hidden: the mark that a browser puts behind a text it has found is seen then.
    The layer is drawn again, not seen, exactly where the image has the same shapes: so a click, a tooltip and a search in the page find their place, and a
    group that the page marks shows its own shapes with the mark. }
  LAYER_CSS =
    '<style>.dl-layer text{fill-opacity:0}.dl-layer polygon,.dl-layer polyline,.dl-layer path,.dl-layer ellipse,.dl-layer circle,.dl-layer rect,.dl-layer line{opacity:0}' +
    '.dl-layer .unres *,.dl-layer .unres-edge *,.dl-layer a:hover text,.dl-layer .edge text:not([fill])' +
    '{opacity:1;fill-opacity:1}</style>';

type
  TPictureAttr = TPair<string, string>;

{ From the root element on, with the namespace an SVG file needs to be an image. }
function ImageText(const pSvg, pImageCss: string): string;
begin
  var At: Integer:= pSvg.IndexOf(SVG_OPEN);
  Result:= if At < 0 then pSvg else pSvg.Substring(At);
  if At < 0 then Exit;
  var TagEnd: Integer:= Result.IndexOf('>');
  if TagEnd < 0 then Exit;
  var Root: string:= Result.Substring(0, TagEnd);
  var Rest: string:= Result.Substring(TagEnd);
  if not Root.Contains(XMLNS) then Root:= SVG_OPEN + XMLNS_SVG + Root.Substring(Length(SVG_OPEN));
  if (pImageCss <> '') and not Root.EndsWith('/') then Rest:= '><style>' + pImageCss + '</style>' + Rest.Substring(1);
  Result:= Root + Rest;
end;

function DataUri(const pText: string): string;
begin
  var Encoder: TBase64Encoding:= TBase64Encoding.Create(0);
  try
    Result:= DATA_URI + Encoder.EncodeBytesToString(TEncoding.UTF8.GetBytes(pText));
  finally
    Encoder.Free;
  end;
end;

function Attributes(const pText: string): TArray<TPictureAttr>;
const
  IN_DOUBLE_QUOTES = 2;
  IN_SINGLE_QUOTES = 3;
begin
  Result:= [];
  for var Found: TMatch in TRegEx.Matches(pText, RE_ATTR) do
  begin
    var Value: string:= if Found.Groups.Count > IN_SINGLE_QUOTES then Found.Groups[IN_SINGLE_QUOTES].Value else Found.Groups[IN_DOUBLE_QUOTES].Value;
    Result:= Result + [TPictureAttr.Create(Found.Groups[1].Value, DecodeXml(Value))];
  end;
end;

function ValueOf(const pAttrs: TArray<TPictureAttr>; const pName: string): string;
begin
  Result:= '';
  for var Item: TPictureAttr in pAttrs do
    if Item.Key = pName then Exit(Item.Value);
end;

{ draglint: opens a source line in the IDE, # stays in the page. A link without a scheme is a page beside this one.
  A browser drops tabs and line ends inside an address, so java<tab>script: is a scheme for it: an address with one is no link. }
function LinkAllowed(const pUrl: string; pLocalPages: Boolean): Boolean;
begin
  if TRegEx.IsMatch(pUrl, RE_CONTROL) then Exit(False);
  if pUrl.StartsWith(DRAG_LINT_LINK) or pUrl.StartsWith('#') then Exit(True);
  Result:= pLocalPages and (pUrl <> '') and not TRegEx.IsMatch(pUrl, RE_SCHEME) and not CharInSet(pUrl.Chars[0], ['/', '\', ' ']);
end;

function StartTag(const pName: string; const pAttrs: TArray<TPictureAttr>; pLocalPages: Boolean): string;
begin
  Result:= '<' + pName;
  for var Item: TPictureAttr in pAttrs do
    if MatchStr(Item.Key, LAYER_ATTRS) or ((pName = 'a') and MatchStr(Item.Key, LINK_ATTRS) and LinkAllowed(Item.Value, pLocalPages)) then
      Result:= Result + ' ' + Item.Key + '="' + XmlText(Item.Value) + '"';
  Result:= Result + '>';
end;

{ The groups, links, shapes and texts below the root. Every element that is opened here is closed here. }
function Layer(const pSvg: string; pLocalPages: Boolean): string;
begin
  var Open_: TStack<string>:= TStack<string>.Create;
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    for var Token: TMatch in TRegEx.Matches(pSvg, RE_TOKEN) do
    begin
      if (Token.Groups.Count > G_TEXT) and (Token.Groups[G_TEXT].Value <> '') then
      begin
        if (Open_.Count > 0) and MatchStr(Open_.Peek, TEXT_ELEMENTS) then Text.Append(XmlText(DecodeXml(Token.Groups[G_TEXT].Value)));
        Continue;
      end;
      var Name: string:= Token.Groups[G_NAME].Value;
      if not MatchStr(Name, LAYER_ELEMENTS) then Continue;
      if Token.Groups[G_END].Value <> '' then
      begin
        if (Open_.Count = 0) or (Open_.Peek <> Name) then Continue;
        Text.Append('</').Append(Open_.Pop).Append('>');
        if Name = 'g' then Text.Append(#10);
        Continue;
      end;
      Text.Append(StartTag(Name, Attributes(Token.Groups[G_ATTRS].Value), pLocalPages));
      if Token.Groups[G_CLOSED].Value <> '' then Text.Append('</').Append(Name).Append('>')
      else Open_.Push(Name);
      if Name = 'g' then Text.Append(#10);
    end;
    while Open_.Count > 0 do Text.Append('</').Append(Open_.Pop).Append('>');
    Result:= Text.ToString;
  finally
    Text.Free;
    Open_.Free;
  end;
end;

function PlainPicture(const pSvg: string): string;
begin
  Result:= if pSvg.Trim = '' then '' else '<img class="dl-picture" alt="chart" src="' + DataUri(ImageText(pSvg, '')) + '">';
end;

function LinkedPicture(const pSvg: string; const pImageCss: string; pLocalPages: Boolean): string;
begin
  var At: Integer:= pSvg.IndexOf(SVG_OPEN);
  if At < 0 then Exit(PlainPicture(pSvg));
  var Body: string:= pSvg.Substring(At);
  var Root: TArray<TPictureAttr>:= Attributes(Body.Substring(0, Body.IndexOf('>') + 1));
  var Box: TMatch:= TRegEx.Match(ValueOf(Root, 'viewBox'), RE_VIEW_BOX);
  if not Box.Success then Exit(PlainPicture(pSvg));
  var Size: string:= '';
  var SizeText: TRegEx:= TRegEx.Create(RE_SIZE);
  for var Side: string in ['width', 'height'] do
    if SizeText.IsMatch(ValueOf(Root, Side)) then Size:= Size + ' ' + Side + '="' + ValueOf(Root, Side) + '"';
  Result:= '<svg class="dl-picture"' + Size + ' viewBox="' + string.Join(' ', [Box.Groups[1].Value, Box.Groups[2].Value, Box.Groups[3].Value, Box.Groups[4].Value]) + '">' + #10 +
    Format('<image x="%s" y="%s" width="%s" height="%s" href="', [Box.Groups[1].Value, Box.Groups[2].Value, Box.Groups[3].Value, Box.Groups[4].Value]) +
    DataUri(ImageText(pSvg, pImageCss)) + '"/>' + #10 + LAYER_CSS + #10 + '<g class="dl-layer">' + #10 + Layer(Body, pLocalPages) + '</g>' + #10 + '</svg>';
end;

end.
