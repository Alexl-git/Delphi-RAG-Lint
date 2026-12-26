unit DRagLint.CodeMap.Render;

{ drag-lint 2.9 -- a code map as text, JSON, Graphviz dot and one HTML page. Pure: the picture in, one text out. Same picture,
  same bytes: no clock, no random start, no full path. The page needs no Graphviz and no network. }

interface

uses
  DRagLint.CodeMap.Index;  // dl:ok uses-global-census@fdf5 -- constant word tables of the enumerations, read only

/// <summary>The map as lines to read.</summary>
/// <param name="pPicture">The map with its links.</param>
/// <returns>The nodes, then the links; each line ends with a line break.</returns>
function CodeMapText(const pPicture: TCodeMapPicture): string;

/// <summary>The map as JSON, schema codemap-show/1.</summary>
/// <param name="pPicture">The map with its links.</param>
/// <returns>One document of 7-bit text: name, note, nodes (name, kind, state, group, note, file, line, places, instead, x, y) and links
/// (from, to, relation, count, certain). `instead` is there for a node that is not found or not clear.</returns>
function CodeMapJson(const pPicture: TCodeMapPicture): string;

/// <summary>The answer of `codemap check` as JSON, schema codemap-check/1.</summary>
/// <param name="pPicture">The map with its states.</param>
/// <returns>One document of 7-bit text: name, nodes, broken, and per broken node its name, state and `instead`.</returns>
function CodeMapCheckJson(const pPicture: TCodeMapPicture): string;

/// <summary>The map for Graphviz: a frame per group, a dashed line for a link that is not certain.</summary>
/// <param name="pPicture">The map with its links.</param>
/// <returns>The dot text, 7-bit.</returns>
function CodeMapDot(const pPicture: TCodeMapPicture): string;

/// <summary>The map as one page: a drawing and two tables, light and dark; the JSON of CodeMapJson is in the element
/// `codemap-data`.</summary>
/// <param name="pPicture">The map with its links.</param>
/// <returns>The whole document, 7-bit. It has no script and fetches nothing.</returns>
/// <remarks>A node with a stored position is drawn there; the others are laid out in rows below, users above what they use. No two
/// labels of links cover each other or a node: one without a free place is left out, counted below the drawing, and shown when the
/// mouse is on its line.</remarks>
function CodeMapHtml(const pPicture: TCodeMapPicture): string;

type
  /// <summary>What a page has beside the map; every part is HTML of this program, not of the map.</summary>
  TCodeMapPageParts = record
    /// <summary>The sources the page may run and load, as the policy in its head says them.</summary>
    Policy: string;
    /// <summary>More style rules.</summary>
    Style: string;
    /// <summary>What stands between the heading and the drawing.</summary>
    Top: string;
    /// <summary>What stands at the end of the body.</summary>
    Bottom: string;
  end;

const
  /// <summary>The policy of a page without a script.</summary>
  CODE_MAP_POLICY = 'default-src ''none''; style-src ''unsafe-inline''';
  /// <summary>The style rules of every page about maps.</summary>
  CODE_MAP_CSS = ':root{--bg:#f6f7f9;--panel:#fff;--ink:#131820;--muted:#5b6674;--line:#8a96a5;--rule:#dde2e8;--bad:#b42318}' + #10 +
    '@media (prefers-color-scheme:dark){:root{--bg:#0e1319;--panel:#1b242e;--ink:#e6ebf1;--muted:#96a2b1;--line:#75859a;--rule:#293441;--bad:#ff8a7a}}' + #10 +
    'body{margin:0;padding:20px;background:var(--bg);color:var(--ink);font:15px/1.5 "Segoe UI",system-ui,sans-serif}' + #10 +
    '.map{overflow:auto;border:1px solid var(--rule);background:var(--panel)}svg{display:block}' + #10 +
    'svg text{fill:var(--ink);font:13px Consolas,monospace;text-anchor:middle}svg .k,svg .l{fill:var(--muted);font-size:11px}svg .l{paint-order:stroke;stroke:var(--panel);stroke-width:4px}' + #10 +
    'svg rect{fill:var(--panel);stroke:var(--line);stroke-width:1.5}svg .bad rect{stroke:var(--bad);stroke-dasharray:5 4}' + #10 +
    'svg path{fill:none;stroke:var(--line);stroke-width:1.5}svg path.maybe{stroke-dasharray:5 4}svg marker path{fill:var(--line);stroke:none}' + #10 +
    'svg .g0 rect{stroke:#2f7ed8}svg .g1 rect{stroke:#d9822b}svg .g2 rect{stroke:#2a9d6f}svg .g3 rect{stroke:#a05fc4}' + #10 +
    'svg .g4 rect{stroke:#c2485f}svg .g5 rect{stroke:#1f97a6}svg .g6 rect{stroke:#8d8a2c}svg .g7 rect{stroke:#7a6be0}' + #10 +
    'table{border-collapse:collapse;margin:8px 0 20px}th,td{text-align:left;padding:3px 14px 3px 0;border-bottom:1px solid var(--rule);vertical-align:top}' + #10 +
    'td:first-child{font-family:Consolas,monospace}.bad{color:var(--bad)}.muted{color:var(--muted)}' + #10;

/// <summary>The page of CodeMapHtml with parts of another unit.</summary>
/// <param name="pPicture">The map with its links.</param>
/// <param name="pParts">The parts.</param>
/// <returns>The whole document, 7-bit.</returns>
function CodeMapPage(const pPicture: TCodeMapPicture; const pParts: TCodeMapPageParts): string;

/// <summary>Text for HTML, SVG and dot labels.</summary>
/// <param name="pText">Any text.</param>
/// <returns>7-bit text in which no character opens an element, an attribute or an escape.</returns>
function Escaped(const pText: string): string;

/// <summary>A JSON document inside a page.</summary>
/// <param name="pId">The id of its element.</param>
/// <param name="pJson">The document.</param>
/// <returns>The element; the data cannot end it.</returns>
function JsonElement(const pId, pJson: string): string;

/// <summary>JSON text without a character above 126: each one is written as an escape.</summary>
/// <param name="pJson">A JSON document.</param>
/// <returns>The same document in 7-bit text.</returns>
function AsciiJson(const pJson: string): string;

implementation

uses
  System.Character,
  System.SysUtils,
  System.Math,
  System.Types,
  System.JSON,
  System.Generics.Collections,
  DRagLint.Core.JsonFile,
  DRagLint.CodeMap.Model;

const
  HEX_DIGITS = 4;
  LAST_ASCII = 126;
  FIRST_PRINTABLE = 32;
  LF = #10;
  { the page, in its own units }
  BOX_HEIGHT = 44;
  BOX_MIN_WIDTH = 100;
  LETTER_WIDTH = 8;
  BOX_PAD = 24;
  GAP_X = 36;
  GAP_Y = 96;
  MARGIN = 24;
  ROW_NODES = 6;
  CAPTION_LINE = 19;
  KIND_LINE = 35;
  PALETTE = 8;
  { the first row stands lower: a line between two nodes of it goes above them }
  TOP_ROW = 64;
  { rows with many lines between them stand further apart, so that the labels find room }
  GAP_LINES = 6;
  GAP_PER_LINE = 6;
  GAP_Y_MAX = 240;
  { a label is tried in the middle of its line first, then in steps to both sides }
  LABEL_MIDDLE = 0.5;
  LABEL_STEP = 0.04;
  LABEL_STEPS = 10;
  LABEL_LETTER = 7;
  LABEL_PAD = 6;
  LABEL_UP = 11;
  LABEL_DOWN = 3;
type
  TBox = record
    X, Y, Width: Integer;
  end;

  { All links of one pair of nodes: a curve with two ends and two handles, and its label. }
  TLine = record
    Words: string;
    Certain, Labelled: Boolean;
    X1, Y1, X2, Y2, Handle1, Handle2: Integer;
    Place: TRect;
  end;

function AsciiJson(const pJson: string): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create(pJson.Length);
  try
    for var C: Char in pJson do
      if Ord(C) > LAST_ASCII then Text.Append('\u').Append(IntToHex(Ord(C), HEX_DIGITS).ToLower) else Text.Append(C);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function Escaped(const pText: string): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create(pText.Length);
  try
    var I: Integer:= 1;
    while I <= pText.Length do
    begin
      var C: Char:= pText[I];
      if C.IsHighSurrogate and (I < pText.Length) and pText[I + 1].IsLowSurrogate then
      begin
        Text.AppendFormat('&#%d;', [Char.ConvertToUtf32(C, pText[I + 1])]);
        Inc(I);
      end
      else if CharInSet(C, ['&', '<', '>', '"', '''', '\']) or (Ord(C) > LAST_ASCII) then Text.AppendFormat('&#%d;', [Ord(C)])
      else if Ord(C) < FIRST_PRINTABLE then Text.Append(' ')
      else Text.Append(C);
      Inc(I);
    end;
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

{ Class.Method of Unit.Class.Method(Integer); a unit keeps its whole name. }
function Caption(const pSpot: TCodeMapSpot): string;
begin
  Result:= pSpot.Node.Name;
  if (pSpot.Node.Kind = 'unit') or (pSpot.Node.Kind = 'program') then Exit;
  var Name: string:= Result.Split(['('])[0];
  var Parts: TArray<string>:= Name.Split(['.']);
  if Length(Parts) < 2 then Exit;
  var First: string:= if (Length(Parts) > 2) and Parts[High(Parts) - 1].StartsWith('T') then Parts[High(Parts) - 1] + '.' else '';
  Result:= First + Parts[High(Parts)] + Result.Substring(Name.Length);
end;

function KindOf(const pSpot: TCodeMapSpot): string;
begin
  Result:= if pSpot.State = cmsOk then pSpot.Target.Kind else pSpot.Node.Kind;
end;

function PlaceOf(const pSpot: TCodeMapSpot): string;
begin
  Result:= if pSpot.State <> cmsOk then '' else Format('%s:%d', [pSpot.Target.FilePath, pSpot.Target.Line]);
end;

function StateText(const pSpot: TCodeMapSpot): string;
begin
  case pSpot.State of
    cmsMissing: Result:= 'not in the index' + (if pSpot.Instead = nil then '' else '; nearest: ' + string.Join('; ', pSpot.Instead));
    cmsAmbiguous: Result:= 'means more than one symbol now: ' + string.Join('; ', pSpot.Instead);
  else
    Result:= if pSpot.Target.Places > 1 then Format('%d declarations', [pSpot.Target.Places]) else '';
  end;
end;

function LinkText(const pLink: TCodeMapLink): string;
begin
  Result:= CODE_MAP_RELATIONS[pLink.Relation];
  if pLink.Count > 1 then Result:= Format('%s (%d)', [Result, pLink.Count]);
  if not pLink.Certain then Result:= Result + ' ?';
end;

{ ---------- text ---------- }

function CodeMapText(const pPicture: TCodeMapPicture): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.AppendFormat('map %s: %d nodes, %d links', [pPicture.Name, Length(pPicture.Spots), Length(pPicture.Links)]).AppendLine;
    if pPicture.Note <> '' then Text.AppendLine('note: ' + pPicture.Note);
    for var Spot: TCodeMapSpot in pPicture.Spots do
    begin
      Text.AppendFormat('  %-11s %s', [KindOf(Spot), Spot.Node.Name]);
      if Spot.State = cmsOk then Text.Append('  ').Append(PlaceOf(Spot));
      if Spot.Node.Group <> '' then Text.AppendFormat('  [%s]', [Spot.Node.Group]);
      if StateText(Spot) <> '' then Text.AppendFormat('  (%s)', [StateText(Spot)]);
      Text.AppendLine;
      if Spot.Node.Note <> '' then Text.AppendLine('              note: ' + Spot.Node.Note);
    end;
    if pPicture.Links <> nil then Text.AppendLine('links (read from the index now):');
    for var Link: TCodeMapLink in pPicture.Links do
      Text.AppendFormat('  %s  %s  %s', [pPicture.Spots[Link.FromSpot].Node.Name, LinkText(Link), pPicture.Spots[Link.ToSpot].Node.Name]).AppendLine;
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

{ ---------- JSON ---------- }

function TextList(const pTexts: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Text: string in pTexts do Result.Add(Text);
end;

function SpotJson(const pSpot: TCodeMapSpot): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('name', pSpot.Node.Name).AddPair('kind', KindOf(pSpot)).AddPair('state', CODE_MAP_STATES[pSpot.State]);
  Result.AddPair('group', pSpot.Node.Group).AddPair('note', pSpot.Node.Note);
  if pSpot.State = cmsOk then
    Result.AddPair('file', pSpot.Target.FilePath).AddPair('line', TJSONNumber.Create(pSpot.Target.Line)).AddPair('places', TJSONNumber.Create(pSpot.Target.Places))
  else
    Result.AddPair('instead', TextList(pSpot.Instead));
  if pSpot.Node.Placed then Result.AddPair('x', TJSONNumber.Create(pSpot.Node.X)).AddPair('y', TJSONNumber.Create(pSpot.Node.Y));
end;

function CodeMapJson(const pPicture: TCodeMapPicture): string;
begin
  var Root: TJSONObject:= TJSONObject.Create;
  try
    Root.AddPair('schema', 'codemap-show/1').AddPair('name', pPicture.Name).AddPair('note', pPicture.Note);
    var Nodes: TJSONArray:= TJSONArray.Create;
    Root.AddPair('nodes', Nodes);
    for var Spot: TCodeMapSpot in pPicture.Spots do Nodes.AddElement(SpotJson(Spot));
    var Links: TJSONArray:= TJSONArray.Create;
    Root.AddPair('links', Links);
    for var Link: TCodeMapLink in pPicture.Links do
      Links.AddElement(TJSONObject.Create.AddPair('from', pPicture.Spots[Link.FromSpot].Node.Name).AddPair('to', pPicture.Spots[Link.ToSpot].Node.Name)
        .AddPair('relation', CODE_MAP_RELATIONS[Link.Relation]).AddPair('count', TJSONNumber.Create(Link.Count))
        .AddPair('certain', TJSONBool.Create(Link.Certain)));
    Result:= AsciiJson(JsonDocText(Root));
  finally
    Root.Free;
  end;
end;

function CodeMapCheckJson(const pPicture: TCodeMapPicture): string;
begin
  var Root: TJSONObject:= TJSONObject.Create;
  try
    Root.AddPair('schema', 'codemap-check/1').AddPair('name', pPicture.Name).AddPair('nodes', TJSONNumber.Create(Length(pPicture.Spots)));
    var Broken: TJSONArray:= TJSONArray.Create;
    Root.AddPair('broken', Broken);
    for var Spot: TCodeMapSpot in pPicture.Spots do
      if Spot.State <> cmsOk then
        Broken.AddElement(TJSONObject.Create.AddPair('name', Spot.Node.Name).AddPair('state', CODE_MAP_STATES[Spot.State])
          .AddPair('instead', TextList(Spot.Instead)));
    Result:= AsciiJson(JsonDocText(Root));
  finally
    Root.Free;
  end;
end;

{ ---------- dot ---------- }

function GroupsOf(const pPicture: TCodeMapPicture): TArray<string>;
begin
  var Map: TCodeMap:= TCodeMap.Create;
  try
    for var Spot: TCodeMapSpot in pPicture.Spots do Map.Add(Spot.Node);
    Result:= Map.Groups;
  finally
    Map.Free;
  end;
end;

function CodeMapDot(const pPicture: TCodeMapPicture): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.Append('digraph codemap {' + LF + '  rankdir=TB;' + LF + '  node [shape=box, fontname="Segoe UI"];' + LF + '  edge [fontname="Segoe UI", fontsize=10];' + LF);
    Text.AppendFormat('  label="%s";' + LF, [Escaped(pPicture.Name + (if pPicture.Note = '' then '' else ': ' + pPicture.Note))]);
    var Groups: TArray<string>:= [''] + GroupsOf(pPicture);
    for var G: Integer:= 0 to High(Groups) do
    begin
      if G > 0 then Text.AppendFormat('  subgraph cluster_%d {' + LF + '    label="%s";' + LF, [G, Escaped(Groups[G])]);
      for var I: Integer:= 0 to High(pPicture.Spots) do
      begin
        var Spot: TCodeMapSpot:= pPicture.Spots[I];
        if Spot.Node.Group <> Groups[G] then Continue;
        Text.AppendFormat('    n%d [label="%s\n%s", tooltip="%s"%s];' + LF, [I, Escaped(Caption(Spot)), Escaped(KindOf(Spot)),
          Escaped(Spot.Node.Name + (if Spot.Node.Note = '' then '' else ': ' + Spot.Node.Note)), if Spot.State = cmsOk then '' else ', style=dashed, color=red']);
      end;
      if G > 0 then Text.Append('  }' + LF);
    end;
    for var Link: TCodeMapLink in pPicture.Links do
      Text.AppendFormat('  n%d -> n%d [label="%s"%s];' + LF, [Link.FromSpot, Link.ToSpot, LinkText(Link), if Link.Certain then '' else ', style=dashed']);
    Text.Append('}' + LF);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

{ ---------- the page ---------- }

{ The row of each node: below every node that links to it. A link that closes a circle is left out. }
function RowsOf(const pPicture: TCodeMapPicture): TArray<Integer>;
var
  Rows: TArray<Integer>;
  Open: TArray<Boolean>;

  function RowOf(pSpot: Integer): Integer;
  begin
    if Rows[pSpot] >= 0 then Exit(Rows[pSpot]);
    Open[pSpot]:= True;
    Result:= 0;
    for var Link: TCodeMapLink in pPicture.Links do
      if (Link.ToSpot = pSpot) and not Open[Link.FromSpot] then Result:= Max(Result, RowOf(Link.FromSpot) + 1);
    Open[pSpot]:= False;
    Rows[pSpot]:= Result;
  end;

begin
  SetLength(Rows, Length(pPicture.Spots));
  SetLength(Open, Length(pPicture.Spots));
  for var I: Integer:= 0 to High(Rows) do Rows[I]:= -1;
  for var I: Integer:= 0 to High(Rows) do RowOf(I);
  Result:= Rows;
end;

{ The room between two rows. }
function RowGap(const pPicture: TCodeMapPicture): Integer;
begin
  Result:= EnsureRange(GAP_Y + GAP_PER_LINE * (Length(pPicture.Links) - GAP_LINES), GAP_Y, GAP_Y_MAX);
end;

function LayOut(const pPicture: TCodeMapPicture): TArray<TBox>;
begin
  var Gap: Integer:= RowGap(pPicture);
  SetLength(Result, Length(pPicture.Spots));
  var Top: Integer:= TOP_ROW;
  for var I: Integer:= 0 to High(Result) do
  begin
    var Node: TCodeMapNode:= pPicture.Spots[I].Node;
    Result[I].Width:= Max(BOX_MIN_WIDTH, Caption(pPicture.Spots[I]).Length * LETTER_WIDTH + BOX_PAD);
    if not Node.Placed then Continue;
    Result[I].X:= Max(0, Node.X);
    Result[I].Y:= Max(0, Node.Y);
    Top:= Max(Top, Result[I].Y + BOX_HEIGHT + Gap);
  end;
  var Rows: TArray<Integer>:= RowsOf(pPicture);
  for var Row: Integer:= 0 to MaxIntValue(Rows + [0]) do
  begin
    var InRow: Integer:= 0;
    var Left: Integer:= MARGIN;
    for var I: Integer:= 0 to High(Result) do
    begin
      if (Rows[I] <> Row) or pPicture.Spots[I].Node.Placed then Continue;
      if InRow = ROW_NODES then
      begin
        InRow:= 0;
        Left:= MARGIN;
        Inc(Top, BOX_HEIGHT + Gap);
      end;
      Result[I].X:= Left;
      Result[I].Y:= Top;
      Inc(Left, Result[I].Width + GAP_X);
      Inc(InRow);
    end;
    if InRow > 0 then Inc(Top, BOX_HEIGHT + Gap);
  end;
end;

{ One coordinate of the point at pT of a curve with two ends and two handles, as SVG draws it. }
function OnCurve(pStart, pHandle1, pHandle2, pEnd: Integer; pT: Double): Integer;

  function Between(pA, pB: Double): Double;
  begin
    Result:= pA + (pB - pA) * pT;
  end;

begin
  var Middle: Double:= Between(pHandle1, pHandle2);
  Result:= Round(Between(Between(Between(pStart, pHandle1), Middle), Between(Middle, Between(pHandle2, pEnd))));
end;

{ One line per pair of nodes; its label holds every relation of the pair. }
function LinesOf(const pPicture: TCodeMapPicture; const pBoxes: TArray<TBox>): TArray<TLine>;
begin
  Result:= nil;
  var I: Integer:= 0;
  while I <= High(pPicture.Links) do
  begin
    var Link: TCodeMapLink:= pPicture.Links[I];
    var Line: TLine:= Default(TLine);
    var Words: TArray<string>:= nil;
    while (I <= High(pPicture.Links)) and (pPicture.Links[I].FromSpot = Link.FromSpot) and (pPicture.Links[I].ToSpot = Link.ToSpot) do
    begin
      Words:= Words + [LinkText(pPicture.Links[I])];
      Line.Certain:= Line.Certain or pPicture.Links[I].Certain;
      Inc(I);
    end;
    Line.Words:= string.Join(', ', Words);
    var A: TBox:= pBoxes[Link.FromSpot];
    var B: TBox:= pBoxes[Link.ToSpot];
    var Down: Boolean:= A.Y < B.Y;
    { in one row, and upwards, the line leaves at the top }
    Line.X1:= A.X + A.Width div 2 + (if Down then 0 else BOX_PAD div 2);
    Line.X2:= B.X + B.Width div 2 + (if Down then 0 else BOX_PAD div 2);
    Line.Y1:= if Down then A.Y + BOX_HEIGHT else A.Y;
    Line.Y2:= if Down or (A.Y = B.Y) then B.Y else B.Y + BOX_HEIGHT;
    var Bend: Integer:= if A.Y = B.Y then -GAP_Y div 2 else (Line.Y2 - Line.Y1) div 2;
    Line.Handle1:= Line.Y1 + Bend;
    Line.Handle2:= Line.Y2 + (if A.Y = B.Y then Bend else -Bend);
    Result:= Result + [Line];
  end;
end;

{ The label of a line with its middle at pT of the curve. }
function LabelAt(const pLine: TLine; pT: Double): TRect;
begin
  var Width: Integer:= pLine.Words.Length * LABEL_LETTER + LABEL_PAD;
  var AtX: Integer:= OnCurve(pLine.X1, pLine.X1, pLine.X2, pLine.X2, pT);
  var AtY: Integer:= OnCurve(pLine.Y1, pLine.Handle1, pLine.Handle2, pLine.Y2, pT);
  Result:= Rect(AtX - Width div 2, AtY - LABEL_UP, AtX - Width div 2 + Width, AtY + LABEL_DOWN);
end;

{ Each label in the order of the lines gets the free place that is nearest to the middle of its line. }
procedure PlaceLabels(var pLines: TArray<TLine>; const pBoxes: TArray<TBox>);
begin
  var Taken: TList<TRect>:= TList<TRect>.Create;
  try
    for var Box: TBox in pBoxes do Taken.Add(Rect(Box.X, Box.Y, Box.X + Box.Width, Box.Y + BOX_HEIGHT));
    for var I: Integer:= 0 to High(pLines) do
      for var Step: Integer:= 1 to LABEL_STEPS * 2 + 1 do
      begin
        { 0, 1, -1, 2, -2 ... steps from the middle }
        var Place: TRect:= LabelAt(pLines[I], LABEL_MIDDLE + LABEL_STEP * (if Odd(Step) then -(Step div 2) else Step div 2));
        var Free: Boolean:= (Place.Left >= 0) and (Place.Top >= 0);
        for var Other: TRect in Taken do Free:= Free and not Place.IntersectsWith(Other);
        if not Free then Continue;
        pLines[I].Place:= Place;
        pLines[I].Labelled:= True;
        Taken.Add(Place);
        Break;
      end;
  finally
    Taken.Free;
  end;
end;

procedure AppendDrawing(const pText: TStringBuilder; const pPicture: TCodeMapPicture);
begin
  var Boxes: TArray<TBox>:= LayOut(pPicture);
  var Groups: TArray<string>:= GroupsOf(pPicture);
  var Lines: TArray<TLine>:= LinesOf(pPicture, Boxes);
  PlaceLabels(Lines, Boxes);
  var Width: Integer:= 0;
  var Height: Integer:= 0;
  for var Box: TBox in Boxes do
  begin
    Width:= Max(Width, Box.X + Box.Width + MARGIN);
    Height:= Max(Height, Box.Y + BOX_HEIGHT + MARGIN);
  end;
  var Unlabelled: Integer:= 0;
  for var Line: TLine in Lines do
    if Line.Labelled then Width:= Max(Width, Line.Place.Right) else Inc(Unlabelled);
  pText.AppendFormat('<div class="map"><svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" role="img">' + LF, [Width, Height]);
  pText.Append('<defs><marker id="end" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" orient="auto"><path d="M0 0L10 5L0 10z"/></marker></defs>' + LF);
  for var Line: TLine in Lines do
    pText.AppendFormat('<path%s marker-end="url(#end)" d="M%d %dC%d %d %d %d %d %d"><title>%s</title></path>' + LF, [if Line.Certain then '' else ' class="maybe"',
      Line.X1, Line.Y1, Line.X1, Line.Handle1, Line.X2, Line.Handle2, Line.X2, Line.Y2, Line.Words]);
  { after all lines: a line must not strike through the words of another one }
  for var Line: TLine in Lines do
    if Line.Labelled then
      pText.AppendFormat('<text class="l" x="%d" y="%d">%s</text>' + LF, [Line.Place.CenterPoint.X, Line.Place.Bottom - LABEL_DOWN, Line.Words]);
  for var I: Integer:= 0 to High(Boxes) do
  begin
    var Spot: TCodeMapSpot:= pPicture.Spots[I];
    var Style: string:= 'node';
    var Group: Integer:= TArray.IndexOf<string>(Groups, Spot.Node.Group);
    if Group >= 0 then Style:= Format('node g%d', [Group mod PALETTE]);
    if Spot.State <> cmsOk then Style:= Style + ' bad';
    pText.AppendFormat('<g class="%s" data-n="%d"><title>%s</title><rect x="%d" y="%d" width="%d" height="%d" rx="6"/>', [Style, I, Escaped(Spot.Node.Name), Boxes[I].X,
      Boxes[I].Y, Boxes[I].Width, BOX_HEIGHT]);
    pText.AppendFormat('<text x="%d" y="%d">%s</text>', [Boxes[I].X + Boxes[I].Width div 2, Boxes[I].Y + CAPTION_LINE, Escaped(Caption(Spot))]);
    pText.AppendFormat('<text class="k" x="%d" y="%d">%s</text></g>' + LF, [Boxes[I].X + Boxes[I].Width div 2, Boxes[I].Y + KIND_LINE,
      Escaped(KindOf(Spot) + (if Spot.Node.Group = '' then '' else ', ' + Spot.Node.Group))]);
  end;
  pText.Append('</svg></div>' + LF);
  if Unlabelled > 0 then
    pText.AppendFormat('<p class="muted">%d lines have no words for lack of room: hold the mouse on the line, or see the table of links.</p>' + LF, [Unlabelled]);
end;

procedure AppendTables(const pText: TStringBuilder; const pPicture: TCodeMapPicture);
begin
  pText.Append('<h2>Nodes</h2><table><tr><th>Name</th><th>Kind</th><th>Group</th><th>Declared at</th><th>Note</th></tr>' + LF);
  for var Spot: TCodeMapSpot in pPicture.Spots do
    pText.AppendFormat('<tr><td>%s</td><td>%s</td><td>%s</td><td>%s%s</td><td>%s</td></tr>' + LF, [Escaped(Spot.Node.Name), Escaped(KindOf(Spot)), Escaped(Spot.Node.Group),
      Escaped(PlaceOf(Spot)), if StateText(Spot) = '' then '' else Format(' <span class="%s">%s</span>', [if Spot.State = cmsOk then 'muted' else 'bad',
      Escaped(StateText(Spot))]), Escaped(Spot.Node.Note)]);
  pText.Append('</table>' + LF + '<h2>Links</h2><table><tr><th>From</th><th>Link</th><th>To</th></tr>' + LF);
  for var Link: TCodeMapLink in pPicture.Links do
    pText.AppendFormat('<tr><td>%s</td><td>%s</td><td>%s</td></tr>' + LF, [Escaped(pPicture.Spots[Link.FromSpot].Node.Name), LinkText(Link),
      Escaped(pPicture.Spots[Link.ToSpot].Node.Name)]);
  pText.Append('</table>' + LF);
end;

function JsonElement(const pId, pJson: string): string;
begin
  { a "<" in the data cannot end the element }
  Result:= '<script type="application/json" id="' + pId + '">' + LF + pJson.Replace('<', '\u003c').Replace(#13#10, LF) + LF + '</script>' + LF;
end;

function CodeMapPage(const pPicture: TCodeMapPicture; const pParts: TCodeMapPageParts): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="color-scheme" content="light dark">' + LF);
    Text.Append('<meta http-equiv="Content-Security-Policy" content="').Append(pParts.Policy).Append('">' + LF);
    Text.AppendFormat('<title>Map %s</title>' + LF, [Escaped(pPicture.Name)]).Append('<style>' + LF).Append(CODE_MAP_CSS).Append(pParts.Style)
      .Append('</style></head><body>' + LF);
    Text.AppendFormat('<h1>Map %s</h1>' + LF, [Escaped(pPicture.Name)]);
    if pPicture.Note <> '' then Text.AppendFormat('<p>%s</p>' + LF, [Escaped(pPicture.Note)]);
    Text.Append(pParts.Top);
    Text.AppendFormat('<p class="muted">%d nodes, %d links. The links come from the index at the moment this page was written. A dashed line, or a "?", is not certain.</p>' + LF,
      [Length(pPicture.Spots), Length(pPicture.Links)]);
    if pPicture.Broken > 0 then Text.AppendFormat('<p class="bad">%d of the nodes are not found or not clear; see the table.</p>' + LF, [pPicture.Broken]);
    AppendDrawing(Text, pPicture);
    AppendTables(Text, pPicture);
    Text.Append(JsonElement('codemap-data', CodeMapJson(pPicture))).Append(pParts.Bottom).Append('</body></html>' + LF);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function CodeMapHtml(const pPicture: TCodeMapPicture): string;
begin
  var Parts: TCodeMapPageParts:= Default(TCodeMapPageParts);
  Parts.Policy:= CODE_MAP_POLICY;
  Parts.Top:= '<p class="muted" id="readonly">This page is read only. To change the map, open it in the DL Console (Charts, "Project: Maps") or in RAD Studio ' +
    '(drag-lint &gt; Reports &gt; Maps of the project).</p>' + LF;
  Result:= CodeMapPage(pPicture, Parts);
end;

end.