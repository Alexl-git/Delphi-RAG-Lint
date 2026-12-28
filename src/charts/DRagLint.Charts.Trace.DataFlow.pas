unit DRagLint.Charts.Trace.DataFlow;

(* The round-trip report as a DATA-FLOW diagram (1.69, ARCH-2): `ask round-trip --mode data-flow`. The full chart
  (DRagLint.Charts.Trace.Chart) draws the call structure, every guard and facet; this one draws only where the value
  goes. A PURE function of the same Form A model, so the two pictures and trace.dlgraph are one report.

  A report row lands in exactly one place, and nothing is folded:
    * a row that holds or moves the value (BINDS, SETS, READS, SERIALIZES, CROSSES, RUNS, APPLIES, WRITES, STOPS ...)
      is a numbered row of a node;
    * a row that only passes control (CONTROL_VERBS: CALLS, ROUTES, ATTACHES, OPENS, OMITS) is named, by number, on
      the edge it leads along. A verb this unit does not know is a node row, so a grammar that grows loses nothing.
  ANCHOR, DERIVED and ALSO rows are always node rows. Consecutive rows of one routine share a card; a process boundary
  and a database column are ONE node each, however often the report comes back to them.

  Every node and every arrow has a fixed place (DRagLint.Charts.LaneLayout): the start and the way there (WRITE) above,
  the way back (READ) below, each in its own line style, with a mark where it starts and a legend.

  An edge runs from one report row to the next node row of the same direction; WRITE and READ both start at the
  dataset that ends the ANCHOR's client rows. An ALSO row gets a dotted edge to the place it enters the traced path,
  when the report holds a row with the same target. *)

interface

uses
  System.Generics.Collections, DRagLint.Charts.Trace.FormA;

type
  /// <summary>One node of the data-flow diagram: the report rows that share a place.</summary>
  TFlowNode = class
  private
    FId: string;
    FKind: string;
    FLane: string;
    FTitle: string;
    FRows: TList<TTraceItem>;
    FAside: Boolean;
    FWhen: string;
  public
    /// <summary>Constructor: an empty node.</summary>
    constructor Create;
    /// <summary>Frees the row list, not the rows.</summary>
    destructor Destroy; override;
    /// <summary>The dot id, n1, n2, ...</summary>
    property Id: string read FId;
    /// <summary>anchor, derived, card, event, crossing, column, stops or also.</summary>
    property Kind: string read FKind;
    /// <summary>The lane, a word of the trace's TIERS header in upper case.</summary>
    property Lane: string read FLane;
    /// <summary>The heading: the routine, the column, ...</summary>
    property Title: string read FTitle;
    /// <summary>The report rows drawn here, in report order; owned by the trace.</summary>
    property Rows: TList<TTraceItem> read FRows;
    /// <summary>True for a box of a side branch: its steps run only under a condition, and the way comes back.</summary>
    property Aside: Boolean read FAside;
    /// <summary>The condition a side branch runs under, "only when ..."; '' for a box of the main line.</summary>
    property When: string read FWhen;
  end;

  /// <summary>The direction an arrow belongs to: neither, the way there (WRITE), the way back (READ).</summary>
  TFlowWay = (fwNone, fwSave, fwLoad);

  /// <summary>One edge of the data-flow diagram.</summary>
  TFlowEdge = record
    /// <summary>The report row the edge leaves.</summary>
    FromRow: Integer;
    /// <summary>The report row it leads to; for an ALSO edge the row where the other route enters the path.</summary>
    ToRow: Integer;
    /// <summary>The node that draws FromRow (not owned).</summary>
    FromNode: TFlowNode;
    /// <summary>The node the edge ends at (not owned); it draws ToRow, or is where the edge carrying ToRow ends.</summary>
    ToNode: TFlowNode;
    /// <summary>The control rows between the two, in report order.</summary>
    Via: TArray<TTraceItem>;
    /// <summary>True for an ALSO route.</summary>
    Also: Boolean;
    /// <summary>The direction it belongs to.</summary>
    Way: TFlowWay;
    /// <summary>True for an arrow into, inside or out of a side branch.</summary>
    Aside: Boolean;
    /// <summary>True for the arrow that leads from a side branch back to the main line.</summary>
    Back: Boolean;
  end;

  /// <summary>The data-flow diagram of one trace.</summary>
  /// <remarks>
  /// Reads the trace it was created on, which must outlive it. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Trace.DataFlow.pas) ?, DRagLint.Charts.Q.RoundTrip.TRoundTripRun.DrawnDot (DRagLint.Charts.Q.RoundTrip.pas), DRagLint.Charts.Trace.DataFlow.HeaderTable (DRagLint.Charts.Trace.DataFlow.pas) ?, DRagLint.Charts.Trace.DataFlow.TFlowDrawing.Create (DRagLint.Charts.Trace.DataFlow.pas) ?</para>
  /// <para>Used in units: DRagLint.Charts.Q.RoundTrip, DRagLint.Charts.Trace.DataFlow</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDataFlow = class
  strict private
    FTrace: TTrace;
    FLanes: TArray<string>;
    FNodes: TObjectList<TFlowNode>;
    FEdges: TList<TFlowEdge>;
    FByKey: TDictionary<string, TFlowNode>;
    FLastItem: TTraceItem;
    FLastNode: TFlowNode;
    FPending: TArray<TTraceItem>;
    FWay: TFlowWay;
    FWayOf: TDictionary<Integer, TFlowWay>;
    FAsideOf: TDictionary<Integer, Integer>;
    FAside: Integer;
    FAsideWhen: string;
    FMainItem: TTraceItem;
    FMainNode: TFlowNode;
    FMainPending: TArray<TTraceItem>;
    FReturns: TArray<TFlowEdge>;
    procedure ReadAsides;
    procedure EnterAside(pGroup: Integer);
    procedure LeaveAside;
    procedure CloseReturns(pItem: TTraceItem; pNode: TFlowNode);
    function NodeOf(const pKey, pKind, pLane, pTitle: string): TFlowNode;
    function Place(const pSection: string; pItem: TTraceItem): TFlowNode;
    procedure FlushPending(const pSection: string);
    procedure Walk;
    procedure AddAlsoEdges(pAlso: TFlowNode);
  public
    /// <summary>Builds the diagram of a trace.</summary>
    /// <param name="pTrace">The numbered trace (ReadFormA's model); must not be nil.</param>
    /// <exception cref="EChartsTrace">A row has no number, or its section or actor has no lane.</exception>
    constructor Create(pTrace: TTrace);
    /// <summary>Frees the nodes and edges, not the trace.</summary>
    destructor Destroy; override;
    /// <summary>The diagram as dot text.</summary>
    /// <param name="pAnchorPaths">File leaf -> full path, for the click targets; a leaf it misses is drawn without a link. May be nil.</param>
    /// <returns>CRLF-ended dot text; 7-bit ASCII when the trace is.</returns>
    function Dot(pAnchorPaths: TDictionary<string, string>): string;
    /// <summary>How many report rows are named on edges instead of drawn in nodes.</summary>
    /// <returns>The count of control rows.</returns>
    function RowsOnEdges: Integer;
    /// <summary>The nodes, in the order the report reaches them.</summary>
    property Nodes: TObjectList<TFlowNode> read FNodes;
    /// <summary>The edges, in report order, the ALSO edges last.</summary>
    property Edges: TList<TFlowEdge> read FEdges;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.StrUtils, System.RegularExpressions, System.Generics.Defaults,
  System.Types, System.Math, DRagLint.Charts.Text, DRagLint.Charts.Trace.Chart, DRagLint.Charts.BoxText, DRagLint.Charts.LaneLayout, DRagLint.Charts.Trace.Shim, DRagLint.Charts.Trace.Branches;  // dl:unit DRagLint.Charts.Trace.Chart accepted -- the names of these constants belong to that unit

const
  /// Rows that only pass control: they carry no value, so they go on an edge.
  SEC_ANCHOR = 'ANCHOR';
  SEC_DERIVED = 'DERIVED';
  SEC_WRITE = 'WRITE';
  SEC_READ = 'READ';
  SEC_ALSO = 'ALSO';
  ITEM_CROSSES = 'crosses';
  ITEM_STOPS = 'stops';
  KIND_ANCHOR = 'anchor';
  KIND_DERIVED = 'derived';
  KIND_CARD = 'card';
  KIND_EVENT = 'event';
  KIND_CROSSING = 'crossing';
  KIND_COLUMN = 'column';
  KIND_STOPS = 'stops';
  KIND_ALSO = 'also';
  CHILD_COND = 'cond';
  CHILD_FACET = 'facet';
  FACET_WITH = 'WITH';
  KW_WHEN = 'WHEN';
  ONLY_CHARS = 76;
  TITLE_ASIDE = 'side branch: ';
  RE_ASIDE = '^steps? (\d+)(?: to (\d+))?$';
  FIRES_PREFIX = 'FIRES ';
  SIZE_SMALL = 10;
  SIZE_NORMAL = 11;
  SIZE_HEADER = 12;
  SIZE_TITLE = 13;
  CELL_WIDTH = 44;
  /// The line width of the page header, in characters.
  HEADER_CHARS = 64;
  /// The colours of the start, the way there and the way back.
  INK_START = '#5B6674';
  INK_SAVE = '#C2410C';
  INK_LOAD = '#1D4ED8';
  ALSO_STYLE = 'style=dotted, arrowhead=open, color="#6B7684"';
  MARK_START = 'START';
  MARK_SAVE = 'SAVE starts here';
  MARK_LOAD = 'LOAD starts here';
  MARK_HEIGHT = 15;
  MARK_PAD = 5;
  LINE_HEIGHT = 1.1;    // Graphviz sets the lines of a cell at the font size
  WIDTH_SLACK = 1.03;   // the renderer rounds every letter
  CELL_PAD = 3;
  BORDER = 1;
  HALF = 0.5;
  EDGE_ROOM = 8;
  HEADER_GAP = 40;
  HEAD_LENGTH = 7;
  BEND = 6;
  POINTS_PER_INCH = 72;
  LANE_FONT = 13;
  LEGEND_STEP = 18;
  LEGEND_LINE = 40;
  LEGEND_PAD = 8;
  INK_BORDER = 0;
  INK_FILL = 1;
  INK_HEAD = 2;
  HEADER_FILL = '#1F2933';
  STOPS_FILL = '#FDE8E8';
  /// The dot escape of a line break inside a quoted tooltip.
  DOT_NEWLINE = '\n';

{ TFlowNode }

constructor TFlowNode.Create;
begin
  inherited Create;
  FRows:= TList<TTraceItem>.Create;
end;

destructor TFlowNode.Destroy;
begin
  FRows.Free;
  inherited;
end;

{ helpers }


function NumberOf(pItem: TTraceItem): string;
begin
  Result:= FormatChartNumbers([pItem.Number]);
end;

function NumbersOf(const pItems: TArray<TTraceItem>): string;
begin
  var Nums: TArray<Integer>:= [];
  for var I in pItems do
    Nums:= Nums + [I.Number];
  Result:= FormatChartNumbers(Nums);
end;

// a text inside a quoted dot attribute
function Attr(const pText: string): string;
begin
  Result:= XmlText(pText).Replace('\', '\\');
end;

function CondCount(pItem: TTraceItem): Integer;
begin
  Result:= 0;
  for var C in pItem.Children do
    if C.Kind = CHILD_COND then
      Inc(Result);
end;

{ the condition a step runs under, in short; '' when the report names none }
function OnlyText(pItem: TTraceItem): string;
begin
  Result:= '';
  { the step's own WHEN is the nearest condition }
  for var C in pItem.Children do
    if (C.Kind = CHILD_COND) and (C.Keyword = KW_WHEN) then
      Exit('only when ' + TraceWord(C.Condition, ONLY_CHARS));
  for var C in pItem.Children do
    if (C.Kind = CHILD_FACET) and (C.Head = FACET_ONLY) then
      Exit('only ' + TraceWord(C.Text, ONLY_CHARS));
end;

{ the dot text of one diagram, piece by piece }

{ the click target and the tooltip (the report's own line) of a row cell }
function HrefAttr(pPaths: TDictionary<string, string>; pItem: TTraceItem): string;
begin
  Result:= ' TITLE="' + XmlText(FormatTraceChartTip(pItem, NumberOf(pItem))) + '"';
  var Colon:= LastDelimiter(':', pItem.Anchor);
  var Line:= StrToIntDef(Copy(pItem.Anchor, Colon + 1, MaxInt), 0);
  var Full: string;
  if (pPaths <> nil) and (Line > 0) and pPaths.TryGetValue(Copy(pItem.Anchor, 1, Colon - 1), Full) and (Full <> '') then
    Result:= ' HREF="' + RowHref(Full, Line) + '"' + Result;
end;

type
  { one cell of a box: its text and the room it needs }
  TFlowCell = record
    Html: string;
    Width, Height: Double;
    constructor Create(const pSegs: TArray<TChartSeg>; pChars: Integer);
  end;

  { a box as HTML with the places of its rows }
  TFlowTable = class
  strict private
    FRows: TArray<string>;
    FWidth, FHeight: Double;
    FRowAt: TDictionary<Integer, Double>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const pAttr: string; const pCell: TFlowCell; pNumber: Integer);
    function RowAt(pNumber: Integer): Double;
    function Html(const pInk, pFill: string; pWidth: Double; pDotted: Boolean = False): string;
    property Width: Double read FWidth;
    property Height: Double read FHeight;
  end;

constructor TFlowCell.Create(const pSegs: TArray<TChartSeg>; pChars: Integer);
begin
  Html:= ChartCellHtml(pSegs, pChars);
  Width:= 0;
  Height:= 0;
  var Texts: TArray<string>:= [];
  for var S in pSegs do
    Texts:= Texts + [S.Text];
  var Breaks:= ChartBreaks(string.Join('', Texts), pChars);
  var Line: Double:= 0;
  var Size:= 0;
  var Pos:= 0;
  for var S in pSegs do
    for var C in S.Text do
    begin
      if TArray.Contains<Integer>(Breaks, Pos) then
      begin
        Width:= Max(Width, Line);
        Height:= Height + Size * LINE_HEIGHT;
        Line:= 0;
        Size:= 0;
      end
      else
      begin
        Line:= Line + SegoeWidth(C, S.Size, S.Bold);
        Size:= Max(Size, S.Size);
      end;
      Inc(Pos);
    end;
  Width:= Ceil(Max(Width, Line) * WIDTH_SLACK + CELL_PAD * 2);
  Height:= Ceil(Height + Size * LINE_HEIGHT + CELL_PAD * 2);
end;

constructor TFlowTable.Create;
begin
  inherited Create;
  FRowAt:= TDictionary<Integer, Double>.Create;
  FHeight:= BORDER * 2;
end;

destructor TFlowTable.Destroy;
begin
  FRowAt.Free;
  inherited;
end;

procedure TFlowTable.Add(const pAttr: string; const pCell: TFlowCell; pNumber: Integer);
begin
  FRows:= FRows + [Format('<TR><TD ALIGN="LEFT" BALIGN="LEFT" WIDTH="%%d" HEIGHT="%d"', [Round(pCell.Height)]) + pAttr.Replace('%', '%%') + '>'
    + pCell.Html.Replace('%', '%%') + '</TD></TR>'];
  if pNumber > 0 then
    FRowAt.AddOrSetValue(pNumber, FHeight - BORDER + pCell.Height * HALF);
  FWidth:= Max(FWidth, pCell.Width + BORDER * 2);
  FHeight:= FHeight + pCell.Height;
end;

{ The middle of the row of a report step; of the heading for a step this box only stands for. }
function TFlowTable.RowAt(pNumber: Integer): Double;
begin
  if not FRowAt.TryGetValue(pNumber, Result) then
    Result:= SIZE_HEADER;
end;

function TFlowTable.Html(const pInk, pFill: string; pWidth: Double; pDotted: Boolean): string;
begin
  var Rows: TArray<string>:= [];
  for var R in FRows do
    Rows:= Rows + [Format(R, [Round(pWidth - BORDER * 2)])];
  Result:= '<TABLE' + (if pDotted then ' STYLE="dashed"' else '') + ' BORDER="1" CELLBORDER="0" CELLSPACING="0" CELLPADDING="3" COLOR="' + pInk + '" BGCOLOR="' + pFill + '">' + string.Join('', Rows) + '</TABLE>';
end;

function HeadInk(pNode: TFlowNode): string;
begin
  Result:= if pNode.Kind = KIND_STOPS then INK_FAIL else if pNode.Kind = KIND_ALSO then INK_ALSO else TraceChartLaneInk(pNode.Lane)[INK_HEAD];
end;

function NodeTable(pNode: TFlowNode; pPaths: TDictionary<string, string>): TFlowTable;
begin
  Result:= TFlowTable.Create;
  try
    Result.Add(' BGCOLOR="' + HeadInk(pNode) + '"', TFlowCell.Create([TChartSeg.Make(if pNode.Aside then TITLE_ASIDE + pNode.Title else pNode.Title, '#FFFFFF', SIZE_HEADER, True)], CELL_WIDTH), 0);
    if pNode.When <> '' then
      Result.Add('', TFlowCell.Create([TChartSeg.Make(pNode.When, INK_GUARD, SIZE_SMALL, True)], CELL_WIDTH), 0);
    for var I in pNode.Rows do
    begin
      var Segs:= [TChartSeg.Make(NumberOf(I) + ' ', INK_DIM, SIZE_SMALL, False), TChartSeg.Make(TraceChartItemHead(I), INK_TEXT, SIZE_NORMAL, False),
        TChartSeg.Make(' @' + I.Anchor, INK_DIM, SIZE_SMALL, False)];
      if CondCount(I) > 0 then
        Segs:= Segs + [TChartSeg.Make(Format(' (%d condition(s))', [CondCount(I)]), INK_GUARD, SIZE_SMALL, False)];
      var Only:= OnlyText(I);
      if Only <> '' then
        Segs:= Segs + [TChartSeg.Make(' ' + Only, INK_GUARD, SIZE_SMALL, True)];
      for var C in I.Children do
        if (C.Kind = CHILD_FACET) and (C.Head = FACET_WITH) and (pNode.Kind = KIND_CROSSING) then
          Segs:= Segs + [TChartSeg.Make(' with ' + C.Text, INK_FACET, SIZE_SMALL, False)];
      Result.Add(HrefAttr(pPaths, I), TFlowCell.Create(Segs, CELL_WIDTH), I.Number);
    end;
  except
    Result.Free;
    raise;
  end;
end;

function HeaderTable(pFlow: TDataFlow; pTrace: TTrace): TFlowTable;
begin
  var OnNodes:= 0;
  for var N in pFlow.Nodes do
    Inc(OnNodes, N.Rows.Count);
  Result:= TFlowTable.Create;
  Result.Add('', TFlowCell.Create([TChartSeg.Make('DATA FLOW ' + pTrace.Name, INK_TEXT, SIZE_TITLE, True)], HEADER_CHARS), 0);
  Result.Add('', TFlowCell.Create([TChartSeg.Make(pTrace.Title, INK_TEXT, SIZE_NORMAL, False)], HEADER_CHARS), 0);
  Result.Add('', TFlowCell.Create([TChartSeg.Make(Format('All %d report rows: %d in boxes, %d that only pass control named on the arrows ("via")',
    [OnNodes + pFlow.RowsOnEdges, OnNodes, pFlow.RowsOnEdges]), INK_DIM, SIZE_SMALL, False)], HEADER_CHARS), 0);
  Result.Add('', TFlowCell.Create([TChartSeg.Make('Conditions and contracts are in trace.dlgraph and in the full chart (no --mode)', INK_DIM,
    SIZE_SMALL, False)], HEADER_CHARS), 0);
end;

{ the line of a side branch: dotted, in the colour of its direction }
function AsideStyle(pWay: TFlowWay): string;
begin
  Result:= 'style=dotted, penwidth=1.5, color="' + (if pWay = fwSave then INK_SAVE else if pWay = fwLoad then INK_LOAD else INK_START) + '"';
end;

{ the line style of a direction, the same in the drawing and in the legend }
function WayStyle(pWay: TFlowWay): string;
begin
  Result:= if pWay = fwNone then 'color="' + INK_START + '"' else if pWay = fwSave then 'penwidth=2, color="' + INK_SAVE + '"'
    else 'penwidth=2, style=dashed, color="' + INK_LOAD + '"';
end;

function ViaLabel(const pEdge: TFlowEdge): string;
begin
  Result:= if pEdge.Via = nil then '' else 'via ' + NumbersOf(pEdge.Via);
end;

function FlowEdgeLine(const pEdge: TFlowEdge; const pPlace: string): string;
begin
  var Tips: TArray<string>:= [];
  for var I in pEdge.Via do
    Tips:= Tips + [Attr(FormatTraceChartTip(I, NumberOf(I)))];
  Result:= '  ' + pEdge.FromNode.Id + ' -> ' + pEdge.ToNode.Id + ' [id="' + (if pEdge.Back then 'b' + IntToStr(pEdge.FromRow) else 'e' + IntToStr(pEdge.ToRow)) + '"';
  if pEdge.Via <> nil then
  begin
    var Tip:= string.Join(DOT_NEWLINE, Tips);
    Result:= Result + ', label="' + ViaLabel(pEdge) + '", tooltip="' + Tip + '", labeltooltip="' + Tip + '"';
  end;
  Result:= Result + ', ' + (if pEdge.Aside then AsideStyle(pEdge.Way) else WayStyle(pEdge.Way)) + pPlace + '];';
end;

type
  { the drawing: the diagram's nodes and edges with their places }
  TFlowDrawing = class
  strict private
    FFlow: TDataFlow;
    FTrace: TTrace;
    FLanes: TArray<string>;
    FWayOf: TDictionary<Integer, TFlowWay>;
    FHeader: TFlowTable;
    FLayout: TLaneLayout;
    FTables: TObjectDictionary<TFlowNode, TFlowTable>;
    FBoxOf: TDictionary<TFlowNode, TLaneBox>;
    FMarks: TDictionary<TFlowNode, string>;
    FEdgeLinks: TDictionary<Integer, TLaneLink>;
    FAlsoLinks: TDictionary<Integer, TLaneLink>;
    FHeight: Double;
    FHasSave, FAlsoHigh: Boolean;
    function BandOf(pNode: TFlowNode): Integer;
    function WayOf(pItem: TTraceItem): TFlowWay;
    function AlsoLabel(pToRow: Integer): string;
    function EntryRow(pNode: TFlowNode): Integer;
    function Ordered: TArray<TFlowNode>;
    procedure MarkStarts;
    procedure AddBoxes;
    procedure AddLinks;
    function At(pX, pY: Double): string;
    function PathAttr(const pPath: TArray<TPointF>): string;
    function LinkPlace(pLink: TLaneLink): string;
    function Fixed(const pId: string; pX, pY, pWidth, pHeight: Double): string;
    procedure WriteLegend(pLines: TStrings; pLeft: Double);
    procedure WriteLanes(pLines: TStrings);
    procedure WriteMarks(pLines: TStrings);
  public
    constructor Create(pFlow: TDataFlow; pTrace: TTrace; const pLanes: TArray<string>; pWayOf: TDictionary<Integer, TFlowWay>;
      pPaths: TDictionary<string, string>; pAlsoHigh: Boolean);
    destructor Destroy; override;
    property Height: Double read FHeight;
    procedure Write(pLines: TStrings);
  end;

constructor TFlowDrawing.Create(pFlow: TDataFlow; pTrace: TTrace; const pLanes: TArray<string>; pWayOf: TDictionary<Integer, TFlowWay>;
  pPaths: TDictionary<string, string>; pAlsoHigh: Boolean);
begin
  inherited Create;
  FAlsoHigh:= pAlsoHigh;
  for var Way in pWayOf.Values do
    FHasSave:= FHasSave or (Way = fwSave);
  FFlow:= pFlow;
  FTrace:= pTrace;
  FLanes:= pLanes;
  FWayOf:= pWayOf;
  FHeader:= HeaderTable(pFlow, pTrace);
  FLayout:= TLaneLayout.Create(Length(pLanes), FHeader.Height + HEADER_GAP);
  FTables:= TObjectDictionary<TFlowNode, TFlowTable>.Create([doOwnsValues]);
  FBoxOf:= TDictionary<TFlowNode, TLaneBox>.Create;
  FMarks:= TDictionary<TFlowNode, string>.Create;
  FEdgeLinks:= TDictionary<Integer, TLaneLink>.Create;
  FAlsoLinks:= TDictionary<Integer, TLaneLink>.Create;
  for var N in pFlow.Nodes do
    FTables.Add(N, NodeTable(N, pPaths));
  MarkStarts;
  AddBoxes;
  AddLinks;
  FLayout.Run;
  FHeight:= FLayout.Bottom + EDGE_ROOM;
end;

destructor TFlowDrawing.Destroy;
begin
  FAlsoLinks.Free;
  FEdgeLinks.Free;
  FMarks.Free;
  FBoxOf.Free;
  FTables.Free;
  FLayout.Free;
  FHeader.Free;
  inherited;
end;

function TFlowDrawing.WayOf(pItem: TTraceItem): TFlowWay;
begin
  if not FWayOf.TryGetValue(pItem.Number, Result) then
    Result:= fwNone;
end;

{ The row that decides where a box stands: its first; for a column the last one of the way there, so that it stands
  where the way there ends and the way back begins. }
function TFlowDrawing.EntryRow(pNode: TFlowNode): Integer;
begin
  Result:= pNode.Rows[0].Number;
  if pNode.Kind = KIND_COLUMN then
    for var I in pNode.Rows do
      if WayOf(I) = fwSave then
        Result:= I.Number;
end;

{ 0 = the start and the way there, 1 = the way back. The other routes stand at the end of either. }
function TFlowDrawing.BandOf(pNode: TFlowNode): Integer;
begin
  if pNode.Kind = KIND_ALSO then
    Exit(if FAlsoHigh then 0 else 1);
  var Way:= fwNone;
  FWayOf.TryGetValue(EntryRow(pNode), Way);
  Result:= if FHasSave and (Way = fwLoad) then 1 else 0;
end;

{ The boxes from top to bottom: by band, then as the report reaches them, the other routes last. }
function TFlowDrawing.Ordered: TArray<TFlowNode>;
begin
  Result:= FFlow.Nodes.ToArray;
  TArray.Sort<TFlowNode>(Result, TComparer<TFlowNode>.Construct(
    function(const A, B: TFlowNode): Integer
    begin
      Result:= BandOf(A) - BandOf(B);
      if Result = 0 then
        Result:= Ord(A.Kind = KIND_ALSO) - Ord(B.Kind = KIND_ALSO);
      if Result = 0 then
        Result:= EntryRow(A) - EntryRow(B);
    end));
end;

procedure TFlowDrawing.MarkStarts;
begin
  if FFlow.Nodes.Count = 0 then
    Exit;
  FMarks.Add(FFlow.Nodes[0], MARK_START);
  for var Way in [fwSave, fwLoad] do
    for var E in FFlow.Edges do
      if not E.Also and not E.Aside and (E.Way = Way) then
      begin
        FMarks.TryAdd(E.ToNode, if Way = fwSave then MARK_SAVE else MARK_LOAD);
        Break;
      end;
end;

function MarkWidth(const pMark: string): Double;
begin
  Result:= Ceil(SegoeWidth(pMark, SIZE_SMALL, True)) + MARK_PAD * 2;
end;

procedure TFlowDrawing.AddBoxes;
begin
  for var N in Ordered do
  begin
    var Entry:= EntryRow(N);
    var B:= TLaneBox.Create;
    FLayout.Boxes.Add(B);
    FBoxOf.Add(N, B);
    B.Lane:= IndexText(N.Lane, FLanes);
    B.Band:= BandOf(N);
    B.Width:= FTables[N].Width;
    B.Height:= FTables[N].Height;
    var Mark: string;
    if FMarks.TryGetValue(N, Mark) then
    begin
      B.HeadRoom:= MARK_HEIGHT + MARK_PAD;
      { the arrow from the box above comes in beside the mark }
      B.Width:= Max(B.Width, (MarkWidth(Mark) + MARK_PAD) * 2);
    end;
    for var E in FFlow.Edges do
      if not E.Also and not E.Back and (E.ToNode = N) and (E.ToRow = Entry) then
        FBoxOf.TryGetValue(E.FromNode, B.After);
  end;
end;

function TFlowDrawing.AlsoLabel(pToRow: Integer): string;
begin
  var From: TArray<Integer>:= [];
  for var E in FFlow.Edges do
    if E.Also and (E.ToRow = pToRow) then
      From:= From + [E.FromRow];
  Result:= FormatChartNumbers(From) + ' enter at ' + FormatChartNumbers([pToRow]);
end;

{ one arrow leads to a row; the one that comes back from a side branch is known by the row it leaves }
function LinkKey(const pEdge: TFlowEdge): Integer;
begin
  Result:= if pEdge.Back then -pEdge.FromRow else pEdge.ToRow;
end;

procedure TFlowDrawing.AddLinks;
begin
  for var E in FFlow.Edges do
  begin
    { one dotted line per entry point, however many routes use it }
    if E.Also and FAlsoLinks.ContainsKey(E.ToRow) then
      Continue;
    var L:= TLaneLink.Create;
    FLayout.Links.Add(L);
    L.FromBox:= FBoxOf[E.FromNode];
    L.ToBox:= FBoxOf[E.ToNode];
    L.FromAt:= FTables[E.FromNode].RowAt(E.FromRow);
    L.ToAt:= FTables[E.ToNode].RowAt(E.ToRow);
    L.LabelAtStart:= E.Also;
    var Text:= if E.Also then AlsoLabel(E.ToRow) else ViaLabel(E);
    L.LabelWidth:= Ceil(SegoeWidth(Text, SIZE_SMALL, False));
    if E.Also then
      FAlsoLinks.Add(E.ToRow, L)
    else
      FEdgeLinks.Add(LinkKey(E), L);
  end;
end;

{ ---- the places as dot attributes: Graphviz counts y upwards ---- }

function Num(pValue: Double): string;
begin
  Result:= FormatFloat('0.##', pValue, TFormatSettings.Invariant);
end;

function TFlowDrawing.At(pX, pY: Double): string;
begin
  Result:= Num(pX) + ',' + Num(FHeight - pY);
end;

{ The corners as one curve: straight pieces with a small bend at every corner. }
function TFlowDrawing.PathAttr(const pPath: TArray<TPointF>): string;

  function Toward(const pFrom, pTo: TPointF; pBy: Double): TPointF;
  begin
    var Len:= pFrom.Distance(pTo);
    Result:= if Len = 0 then pFrom else PointF(pFrom.X + (pTo.X - pFrom.X) * pBy / Len, pFrom.Y + (pTo.Y - pFrom.Y) * pBy / Len);
  end;

begin
  var Tip:= pPath[High(pPath)];
  Result:= 'e,' + At(Tip.X, Tip.Y) + ' ' + At(pPath[0].X, pPath[0].Y);
  var From:= pPath[0];
  for var I:= 1 to High(pPath) do
  begin
    var Corner:= pPath[I];
    if I = High(pPath) then
    begin
      var Stop:= Toward(Corner, From, HEAD_LENGTH);
      Result:= Result + ' ' + At(From.X, From.Y) + ' ' + At(Stop.X, Stop.Y) + ' ' + At(Stop.X, Stop.Y);
      Break;
    end;
    var Round_:= Min(BEND, Min(From.Distance(Corner), Corner.Distance(pPath[I + 1]) * HALF));
    var Before:= Toward(Corner, From, Round_);
    var Behind:= Toward(Corner, pPath[I + 1], Round_);
    Result:= Result + ' ' + At(From.X, From.Y) + ' ' + At(Before.X, Before.Y) + ' ' + At(Before.X, Before.Y)
      + ' ' + At(Corner.X, Corner.Y) + ' ' + At(Corner.X, Corner.Y) + ' ' + At(Behind.X, Behind.Y);
    From:= Behind;
  end;
end;

function TFlowDrawing.LinkPlace(pLink: TLaneLink): string;
begin
  Result:= ', pos="' + PathAttr(pLink.Path) + '"';
  if pLink.LabelWidth > 0 then
    Result:= Result + ', lp="' + At(pLink.LabelAt.X, pLink.LabelAt.Y) + '"';
end;

{ The place of a node, as a line of its own: left, top, size in points. }
function TFlowDrawing.Fixed(const pId: string; pX, pY, pWidth, pHeight: Double): string;
begin
  Result:= '  ' + pId + ' [pos="' + At(pX + pWidth * HALF, pY + pHeight * HALF) + '", width=' + Num(pWidth / POINTS_PER_INCH) + ', height='
    + Num(pHeight / POINTS_PER_INCH) + '];';
end;

procedure TFlowDrawing.WriteLegend(pLines: TStrings; pLeft: Double);
begin
  var Y: Double:= EDGE_ROOM + LEGEND_STEP * HALF;
  var Count:= 0;

  var Line:= procedure(const pStyle, pText: string)
  begin
    Inc(Count);
    var Id:= 'lg' + IntToStr(Count);
    pLines.Add(Format('  %sa [label="", shape=point, style=invis, width=0.01, pos="%s"];', [Id, At(pLeft, Y)]));
    pLines.Add(Format('  %sb [label="", shape=point, style=invis, width=0.01, pos="%s"];', [Id, At(pLeft + LEGEND_LINE, Y)]));
    pLines.Add(Format('  %sa -> %sb [%s, pos="%s"];', [Id, Id, pStyle, PathAttr([PointF(pLeft, Y), PointF(pLeft + LEGEND_LINE, Y)])]));
    pLines.Add(Format('  %st [label="%s", fontsize=%d, fontcolor="%s"];', [Id, pText, SIZE_NORMAL, INK_TEXT]));
    pLines.Add(Fixed(Id + 't', pLeft + LEGEND_LINE + LEGEND_PAD, Y - LEGEND_STEP * HALF, SegoeWidth(pText, SIZE_NORMAL, False), LEGEND_STEP));
    Y:= Y + LEGEND_STEP;
  end;

  var Asides:= False;
  var Seen: set of TFlowWay:= [];
  for var E in FFlow.Edges do
    if E.Aside then
      Asides:= True
    else if not E.Also then
      Include(Seen, E.Way);
  if fwSave in Seen then
    Line(WayStyle(fwSave), 'the way there: the value is saved, from the control to the database');
  if fwLoad in Seen then
    Line(WayStyle(fwLoad), 'the way back: the value is loaded, from the database to the control');
  if fwNone in Seen then
    Line(WayStyle(fwNone), 'what the control shows');
  if Asides then
    Line(AsideStyle(fwNone), 'a side branch: it runs only under the condition named, and comes back');
  if FAlsoLinks.Count > 0 then
    Line(ALSO_STYLE, 'where another route enters');
end;

procedure TFlowDrawing.WriteLanes(pLines: TStrings);
begin
  for var I:= 0 to High(FLanes) do
  begin
    var Ink:= TraceChartLaneInk(FLanes[I]);
    var Body: TArray<string>:= [];
    for var N in FFlow.Nodes do
      if SameText(N.Lane, FLanes[I]) then
        Body:= Body + ['    ' + N.Id + ' [label=<' + FTables[N].Html(HeadInk(N), if N.Kind = KIND_STOPS then STOPS_FILL else '#FFFFFF',
          FBoxOf[N].Width, N.Aside) + '>];'];
    if Body = nil then
      Continue;
    var F:= FLayout.Frames[I];
    pLines.Add('  subgraph cluster_lane_' + LowerCase(FLanes[I]) + ' {');
    pLines.Add('    label=<<B>' + FLanes[I] + '</B>>; labeljust=l; fontcolor="' + Ink[INK_HEAD] + '"; style="rounded,filled"; color="'
      + Ink[INK_BORDER] + '"; fillcolor="' + Ink[INK_FILL] + '"; penwidth=1.5; bb="' + At(F.Left, FLayout.Bottom) + ',' + At(F.Left + F.Width, FLayout.Top)
      + '"; lp="' + At(F.Left + MARK_PAD * 2 + SegoeWidth(FLanes[I], LANE_FONT, True) * HALF, FLayout.Top + LANE_FONT) + '";');
    pLines.AddStrings(Body);
    pLines.Add('  }');
  end;
  for var N in FFlow.Nodes do
  begin
    var B:= FBoxOf[N];
    pLines.Add(Fixed(N.Id, B.X, B.Y, B.Width, B.Height));
  end;
end;

procedure TFlowDrawing.WriteMarks(pLines: TStrings);
begin
  for var N in FFlow.Nodes do
  begin
    var Mark: string;
    if not FMarks.TryGetValue(N, Mark) then
      Continue;
    var Ink:= if Mark = MARK_START then HEADER_FILL else if Mark = MARK_SAVE then INK_SAVE else INK_LOAD;
    pLines.Add(Format('  go_%s [label=<<B>%s</B>>, shape=box, style="rounded,filled", margin=0, fixedsize=true, fontsize=%d, fontcolor="#FFFFFF", '
      + 'color="%s", fillcolor="%s"];', [N.Id, Mark, SIZE_SMALL, Ink, Ink]));
    var B:= FBoxOf[N];
    pLines.Add(Fixed('go_' + N.Id, B.X, B.Y - MARK_HEIGHT - BORDER * 2, MarkWidth(Mark), MARK_HEIGHT));
  end;
end;

procedure TFlowDrawing.Write(pLines: TStrings);
begin
  pLines.Add('  hdr [label=<' + FHeader.Html(HEADER_FILL, '#FFFFFF', FHeader.Width) + '>, tooltip="' + Attr('REGENERATE ' + FTrace.Regenerate) + '"];');
  pLines.Add(Fixed('hdr', EDGE_ROOM, EDGE_ROOM, FHeader.Width, FHeader.Height));
  WriteLegend(pLines, EDGE_ROOM + FHeader.Width + LEGEND_PAD * 2);
  WriteLanes(pLines);
  WriteMarks(pLines);
  for var E in FFlow.Edges do
    if not E.Also then
      pLines.Add(FlowEdgeLine(E, LinkPlace(FEdgeLinks[LinkKey(E)])));
  var Done: TArray<Integer>:= [];
  for var E in FFlow.Edges do
  begin
    if not E.Also or TArray.Contains<Integer>(Done, E.ToRow) then
      Continue;
    Done:= Done + [E.ToRow];
    pLines.Add(Format('  %s -> %s [%s, label="%s"', [E.FromNode.Id, E.ToNode.Id, ALSO_STYLE, AlsoLabel(E.ToRow)])
      + LinkPlace(FAlsoLinks[E.ToRow]) + '];');
  end;
end;

{ TDataFlow }

constructor TDataFlow.Create(pTrace: TTrace);
begin
  inherited Create;
  FTrace:= pTrace;
  FNodes:= TObjectList<TFlowNode>.Create(True);
  FEdges:= TList<TFlowEdge>.Create;
  FByKey:= TDictionary<string, TFlowNode>.Create(TIStringComparer.Ordinal);
  FWayOf:= TDictionary<Integer, TFlowWay>.Create;
  FAsideOf:= TDictionary<Integer, Integer>.Create;
  FLanes:= TraceChartLanes(pTrace);
  ReadAsides;
  Walk;
end;

destructor TDataFlow.Destroy;
begin
  FAsideOf.Free;
  FWayOf.Free;
  FByKey.Free;
  FEdges.Free;
  FNodes.Free;
  inherited;
end;

function TDataFlow.NodeOf(const pKey, pKind, pLane, pTitle: string): TFlowNode;
begin
  if FByKey.TryGetValue(pKey, Result) then
    Exit;
  Result:= TFlowNode.Create;
  FNodes.Add(Result);
  Result.FId:= 'n' + IntToStr(FNodes.Count);
  Result.FKind:= pKind;
  Result.FLane:= pLane;
  Result.FTitle:= pTitle;
  FByKey.Add(pKey, Result);
end;

{ the side branches the report names: step -> first step of its branch }
procedure TDataFlow.ReadAsides;
begin
  for var S in FTrace.Sections do
    for var I in S.Items do
      for var C in I.Children do
      begin
        if (C.Kind <> CHILD_FACET) or (C.Head <> FACET_ASIDE) then
          Continue;
        var M:= TRegEx.Match(C.Text, RE_ASIDE);  // dl:ok regex-created-in-loop@6e56 -- once per side branch of one report
        if not M.Success then
          Continue;
        var First:= StrToInt(M.Groups[1].Value);
        var Last:= if M.Groups.Count > 2 then StrToIntDef(M.Groups[2].Value, First) else First;
        for var N:= First to Last do
          FAsideOf.AddOrSetValue(N, First);
      end;
end;

{ the main line waits at its last box while a side branch is drawn }
procedure TDataFlow.EnterAside(pGroup: Integer);
begin
  FAside:= pGroup;
  FMainItem:= FLastItem;
  FMainNode:= FLastNode;
  FMainPending:= FPending;
  FPending:= nil;
end;

{ the side branch ends: its last box waits for the next row of the main line, where the way back leads }
procedure TDataFlow.LeaveAside;
begin
  if FAside = 0 then
    Exit;
  FAside:= 0;
  if (FLastNode <> nil) and FLastNode.Aside then
  begin
    var E:= Default(TFlowEdge);
    E.FromRow:= FLastItem.Number;
    E.FromNode:= FLastNode;
    E.Via:= FPending;
    E.Way:= FWay;
    E.Aside:= True;
    E.Back:= True;
    FReturns:= FReturns + [E];
    FPending:= nil;
  end;
  FLastItem:= FMainItem;
  FLastNode:= FMainNode;
  FPending:= FMainPending + FPending;
  FMainPending:= nil;
end;

procedure TDataFlow.CloseReturns(pItem: TTraceItem; pNode: TFlowNode);
begin
  for var R in FReturns do
  begin
    var E:= R;
    E.ToRow:= pItem.Number;
    E.ToNode:= pNode;
    FEdges.Add(E);
  end;
  FReturns:= nil;
end;

{ Draws pItem on its node and adds the edge from the row before it, with the control rows in between. }
function TDataFlow.Place(const pSection: string; pItem: TTraceItem): TFlowNode;
begin
  var Lane:= TraceChartLane(pSection, pItem, FLanes);
  var Own:= '#' + IntToStr(pItem.Number);
  if pItem.Kind = ITEM_STOPS then
    Result:= NodeOf(Own, KIND_STOPS, Lane, 'the trace stops')
  else if pItem.Kind = ITEM_CROSSES then
    Result:= NodeOf('x|' + pItem.Anchor, KIND_CROSSING, Lane, 'process boundary')
  else if ChartSqlAnchor(pItem.Anchor) then
  begin
    var Subject:= TraceChartSubject(pItem.Text);
    Result:= NodeOf('col|' + pItem.Anchor + '|' + Subject, KIND_COLUMN, Lane, Subject);
  end
  else if pSection = SEC_ANCHOR then
    Result:= NodeOf(KIND_ANCHOR, KIND_ANCHOR, Lane, FTrace.From)
  else if pSection = SEC_DERIVED then
    Result:= NodeOf(KIND_DERIVED, KIND_DERIVED, Lane, 'the fields the calculation reads')
  else if pItem.Text.StartsWith(FIRES_PREFIX) then
    Result:= NodeOf(Own, KIND_EVENT, Lane, 'event')
  else
  begin
    var Title:= if pItem.Routine <> '' then pItem.Routine else '(no routine named)';
    var Joins:= (FPending = nil) and (FLastNode <> nil) and (FLastNode.Kind = KIND_CARD);
    Joins:= Joins and (FLastNode.Aside = (FAside > 0)) and SameText(FLastNode.Lane, Lane) and SameText(FLastNode.Title, Title);
    Result:= if Joins then FLastNode else NodeOf(Own, KIND_CARD, Lane, Title);
  end;
  if (FAside > 0) and (Result.Rows.Count = 0) then
  begin
    Result.FAside:= True;
    Result.FWhen:= FAsideWhen;
  end;
  Result.Rows.Add(pItem);
  FWayOf.AddOrSetValue(pItem.Number, FWay);
  if (FLastNode <> nil) and ((FLastNode <> Result) or (FPending <> nil)) then
  begin
    var E:= Default(TFlowEdge);
    E.FromRow:= FLastItem.Number;
    E.ToRow:= pItem.Number;
    E.FromNode:= FLastNode;
    E.ToNode:= Result;
    E.Via:= FPending;
    E.Way:= FWay;
    E.Aside:= FAside > 0;
    FEdges.Add(E);
  end;
  if FAside = 0 then
    CloseReturns(pItem, Result);
  FPending:= nil;
  FLastItem:= pItem;
  FLastNode:= Result;
end;

{ Control rows a direction ends with lead to no further node row: they are drawn, not lost. }
procedure TDataFlow.FlushPending(const pSection: string);
begin
  LeaveAside;
  { a direction that ends in a side branch: the way back leads to where it left }
  if (FReturns <> nil) and (FPending = nil) and (FLastNode <> nil) then
    CloseReturns(FLastItem, FLastNode);
  var Tail:= FPending;
  FPending:= nil;
  for var I in Tail do
    Place(pSection, I);
end;

procedure TDataFlow.Walk;
begin
  var Start: TTraceItem:= nil;
  var StartNode: TFlowNode:= nil;
  var Section:= '';
  for var Sec in FTrace.Sections do
  begin
    var NewDirection:= (Sec.Name = SEC_WRITE) or (Sec.Name = SEC_READ);
    if NewDirection or (Sec.Name = SEC_ALSO) then
      FlushPending(Section);
    if NewDirection and (Start <> nil) then
    begin
      FLastItem:= Start;
      FLastNode:= StartNode;
    end;
    if NewDirection then
      FWay:= if Sec.Name = SEC_WRITE then fwSave else fwLoad;
    Section:= Sec.Name;
    for var Item in Sec.Items do
    begin
      if Item.Number <= 0 then
        raise EChartsTrace.Create('data-flow view: a report row has no step number');
      var Group: Integer;
      if not FAsideOf.TryGetValue(Item.Number, Group) then
        Group:= 0;
      if Group <> FAside then
      begin
        LeaveAside;
        if Group > 0 then
        begin
          EnterAside(Group);
          FAsideWhen:= OnlyText(Item);
        end;
      end;
      if Sec.Name = SEC_ALSO then
        NodeOf(KIND_ALSO, KIND_ALSO, TraceChartLane(Sec.Name, Item, FLanes), 'other routes to the same data').Rows.Add(Item)
      else if IsControlStep(Item) and (Sec.Name <> SEC_ANCHOR) and (Sec.Name <> SEC_DERIVED) then
        FPending:= FPending + [Item]
      else
      begin
        Place(Sec.Name, Item);
        if FLastNode.Kind = KIND_ANCHOR then
        begin
          Start:= FLastItem;
          StartNode:= FLastNode;
        end;
      end;
    end;
  end;
  FlushPending(Section);
  var Also: TFlowNode;
  if FByKey.TryGetValue(KIND_ALSO, Also) then
    AddAlsoEdges(Also);
end;

procedure TDataFlow.AddAlsoEdges(pAlso: TFlowNode);
begin
  { every target the traced path names, with the row that names it and the node it leads to: first one wins }
  var Entries:= TDictionary<string, TFlowEdge>.Create(TIStringComparer.Ordinal);
  try
    for var N in FNodes do
      if N <> pAlso then
        for var I in N.Rows do
        begin
          var E:= Default(TFlowEdge);
          E.ToRow:= I.Number;
          E.ToNode:= N;
          if TraceChartTarget(I.Text) <> '' then
            Entries.TryAdd(TraceChartTarget(I.Text), E);
        end;
    for var Path in FEdges.ToArray do
      for var I in Path.Via do
      begin
        var E:= Default(TFlowEdge);
        E.ToRow:= I.Number;
        E.ToNode:= Path.ToNode;
        if TraceChartTarget(I.Text) <> '' then
          Entries.TryAdd(TraceChartTarget(I.Text), E);
      end;
    for var I in pAlso.Rows do
    begin
      var E: TFlowEdge;
      if not Entries.TryGetValue(TraceChartTarget(I.Text), E) then
        Continue;
      E.FromRow:= I.Number;
      E.FromNode:= pAlso;
      E.Also:= True;
      FEdges.Add(E);
    end;
  finally
    Entries.Free;
  end;
end;

function TDataFlow.RowsOnEdges: Integer;
begin
  Result:= 0;
  for var E in FEdges do
    Inc(Result, Length(E.Via));
end;

function TDataFlow.Dot(pAnchorPaths: TDictionary<string, string>): string;
begin
  var Lines:= TStringList.Create;
  var Drawing: TFlowDrawing:= nil;
  try
    Lines.LineBreak:= #13#10;
    Lines.Add('digraph dataflow {');
    { nop2: every place is given here, Graphviz only draws }
    Lines.Add('  graph [layout=nop2, fontname="Segoe UI", fontsize=' + IntToStr(LANE_FONT) + ', bgcolor="#FFFFFF", pad=0.1];');
    Lines.Add('  node [shape=plain, fontname="Segoe UI", fontsize=12];');
    Lines.Add('  edge [fontname="Segoe UI", fontsize=10, color="#5B6674", fontcolor="#3D4753", arrowsize=0.7];');
    { the box of the other routes stands where the picture stays lower }
    Drawing:= TFlowDrawing.Create(Self, FTrace, FLanes, FWayOf, pAnchorPaths, True);
    var Other:= TFlowDrawing.Create(Self, FTrace, FLanes, FWayOf, pAnchorPaths, False);
    if Other.Height < Drawing.Height then
    begin
      var Higher:= Drawing;
      Drawing:= Other;
      Other:= Higher;
    end;
    Other.Free;
    Drawing.Write(Lines);
    Lines.Add('}');
    Result:= Lines.Text;
  finally
    Drawing.Free;
    Lines.Free;
  end;
end;

end.
