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
  end;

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
  end;

  /// <summary>The data-flow diagram of one trace.</summary>
  /// <remarks>
  /// Reads the trace it was created on, which must outlive it. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Q.RoundTrip.TRoundTripRun.DrawnDot (DRagLint.Charts.Q.RoundTrip.pas), DRagLint.Charts.Trace.DataFlow.HeaderHtml (DRagLint.Charts.Trace.DataFlow.pas) ?</para>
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
  System.SysUtils, System.Classes, System.StrUtils, System.Generics.Defaults,
  DRagLint.Charts.Text, DRagLint.Charts.Trace.Chart;

const
  /// Rows that only pass control: they carry no value, so they go on an edge.
  CONTROL_VERBS: array[0..4] of string = ('CALLS', 'ROUTES', 'ATTACHES', 'OPENS', 'OMITS');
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
  FIRES_PREFIX = 'FIRES ';
  SIZE_SMALL = 10;
  SIZE_NORMAL = 11;
  SIZE_HEADER = 12;
  SIZE_TITLE = 13;
  CELL_WIDTH = 52;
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

function IsControl(pItem: TTraceItem): Boolean;
begin
  Result:= (pItem.Kind <> ITEM_CROSSES) and (pItem.Kind <> ITEM_STOPS) and MatchStr(pItem.Text.Split([' '])[0], CONTROL_VERBS);
end;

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

function NodeHtml(pNode: TFlowNode; pPaths: TDictionary<string, string>): string;
begin
  var Ink:= TraceChartLaneInk(pNode.Lane);
  var Head:= if pNode.Kind = KIND_STOPS then INK_FAIL else if pNode.Kind = KIND_ALSO then INK_ALSO else Ink[INK_HEAD];
  var Fill:= if pNode.Kind = KIND_STOPS then STOPS_FILL else '#FFFFFF';
  var Sb:= TStringBuilder.Create;
  try
    Sb.Append('<TABLE BORDER="1" CELLBORDER="0" CELLSPACING="0" CELLPADDING="3" COLOR="' + Head + '" BGCOLOR="' + Fill + '">');
    Sb.Append('<TR><TD ALIGN="LEFT" BALIGN="LEFT" BGCOLOR="' + Head + '">'
      + ChartCellHtml([TChartSeg.Make(pNode.Title, '#FFFFFF', SIZE_HEADER, True)], CELL_WIDTH) + '</TD></TR>');
    for var I in pNode.Rows do
    begin
      var Words:= TraceChartItemHead(I);
      var Segs:= [TChartSeg.Make(NumberOf(I) + ' ', INK_DIM, SIZE_SMALL, False), TChartSeg.Make(Words, INK_TEXT, SIZE_NORMAL, False),
        TChartSeg.Make(' @' + I.Anchor, INK_DIM, SIZE_SMALL, False)];
      if CondCount(I) > 0 then
        Segs:= Segs + [TChartSeg.Make(Format(' (%d condition(s))', [CondCount(I)]), INK_GUARD, SIZE_SMALL, False)];
      for var C in I.Children do
        if (C.Kind = CHILD_FACET) and (C.Head = FACET_WITH) and (pNode.Kind = KIND_CROSSING) then
          Segs:= Segs + [TChartSeg.Make(' with ' + C.Text, INK_FACET, SIZE_SMALL, False)];
      Sb.Append('<TR><TD ALIGN="LEFT" BALIGN="LEFT"' + HrefAttr(pPaths, I) + '>' + ChartCellHtml(Segs, CELL_WIDTH) + '</TD></TR>');
    end;
    Sb.Append('</TABLE>');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function HeaderHtml(pFlow: TDataFlow; pTrace: TTrace): string;

  function Row(const pText, pInk: string; pSize: Integer; pBold: Boolean): string;
  begin
    Result:= '<TR><TD ALIGN="LEFT" BALIGN="LEFT">' + ChartCellHtml([TChartSeg.Make(pText, pInk, pSize, pBold)]) + '</TD></TR>';
  end;

begin
  var OnNodes:= 0;
  for var N in pFlow.Nodes do
    Inc(OnNodes, N.Rows.Count);
  Result:= '<TABLE BORDER="1" CELLBORDER="0" CELLSPACING="0" CELLPADDING="3" COLOR="' + HEADER_FILL + '" BGCOLOR="#FFFFFF">'
    + Row('DATA FLOW ' + pTrace.Name, INK_TEXT, SIZE_TITLE, True)
    + Row(pTrace.Title, INK_TEXT, SIZE_NORMAL, False)
    + Row(Format('All %d report rows: %d in boxes, %d that only pass control named on the arrows ("via")', [OnNodes + pFlow.RowsOnEdges,
        OnNodes, pFlow.RowsOnEdges]), INK_DIM, SIZE_SMALL, False)
    + Row('Conditions and contracts are in trace.dlgraph and in the full chart (no --mode)', INK_DIM, SIZE_SMALL, False)
    + '</TABLE>';
end;

function FlowEdgeLine(const pEdge: TFlowEdge; const pLanes: TArray<string>): string;
begin
  var Tips: TArray<string>:= [];
  for var I in pEdge.Via do
    Tips:= Tips + [Attr(FormatTraceChartTip(I, NumberOf(I)))];
  Result:= '  ' + pEdge.FromNode.Id + ' -> ' + pEdge.ToNode.Id + ' [id="e' + IntToStr(pEdge.ToRow) + '"';
  if pEdge.Via <> nil then
  begin
    var Tip:= string.Join(DOT_NEWLINE, Tips);
    Result:= Result + ', label="via ' + NumbersOf(pEdge.Via) + '", tooltip="' + Tip + '", labeltooltip="' + Tip + '"';
  end;
  if (pEdge.FromNode.Kind = KIND_CROSSING) or (pEdge.ToNode.Kind = KIND_CROSSING) then
    Result:= Result + ', penwidth=2.2, color="' + LANE_INK_PIPE[INK_BORDER] + '"';
  if IndexText(pEdge.ToNode.Lane, pLanes) < IndexText(pEdge.FromNode.Lane, pLanes) then
    Result:= Result + ', constraint=false';
  Result:= Result + '];';
end;

{ one dotted line per entry point, however many routes use it }
function AlsoEdgeLines(pEdges: TList<TFlowEdge>): TArray<string>;
begin
  Result:= [];
  var Done:= TDictionary<Integer, Boolean>.Create;
  try
    for var E in pEdges do
    begin
      if not E.Also or not Done.TryAdd(E.ToRow, True) then
        Continue;
      var From: TArray<Integer>:= [];
      for var Other in pEdges do
        if Other.Also and (Other.ToRow = E.ToRow) then
          From:= From + [Other.FromRow];
      Result:= Result + [Format('  %s -> %s [style=dotted, arrowhead=open, color="%s", constraint=false, label="%s enter at %s"];',
        [E.FromNode.Id, E.ToNode.Id, INK_ALSO, FormatChartNumbers(From), FormatChartNumbers([E.ToRow])])];
    end;
  finally
    Done.Free;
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
  FLanes:= TraceChartLanes(pTrace);
  Walk;
end;

destructor TDataFlow.Destroy;
begin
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
    var Joins:= (FPending = nil) and (FLastNode <> nil) and (FLastNode.Kind = KIND_CARD) and SameText(FLastNode.Lane, Lane)
      and SameText(FLastNode.Title, Title);
    Result:= if Joins then FLastNode else NodeOf(Own, KIND_CARD, Lane, Title);
  end;
  Result.Rows.Add(pItem);
  if (FLastNode <> nil) and ((FLastNode <> Result) or (FPending <> nil)) then
  begin
    var E:= Default(TFlowEdge);
    E.FromRow:= FLastItem.Number;
    E.ToRow:= pItem.Number;
    E.FromNode:= FLastNode;
    E.ToNode:= Result;
    E.Via:= FPending;
    FEdges.Add(E);
  end;
  FPending:= nil;
  FLastItem:= pItem;
  FLastNode:= Result;
end;

{ Control rows a direction ends with lead to no further node row: they are drawn, not lost. }
procedure TDataFlow.FlushPending(const pSection: string);
begin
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
    Section:= Sec.Name;
    for var Item in Sec.Items do
    begin
      if Item.Number <= 0 then
        raise EChartsTrace.Create('data-flow view: a report row has no step number');
      if Sec.Name = SEC_ALSO then
        NodeOf(KIND_ALSO, KIND_ALSO, TraceChartLane(Sec.Name, Item, FLanes), 'other routes to the same data').Rows.Add(Item)
      else if IsControl(Item) and (Sec.Name <> SEC_ANCHOR) and (Sec.Name <> SEC_DERIVED) then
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
  try
    Lines.LineBreak:= #13#10;
    Lines.Add('digraph dataflow {');
    Lines.Add('  graph [rankdir=TB, fontname="Segoe UI", bgcolor="#FFFFFF", nodesep=0.35, ranksep=0.4, newrank=true, pad=0.3];');
    Lines.Add('  node [shape=plain, fontname="Segoe UI", fontsize=12];');
    Lines.Add('  edge [fontname="Segoe UI", fontsize=10, color="#5B6674", fontcolor="#5B6674", arrowsize=0.7];');
    Lines.Add('  hdr [label=<' + HeaderHtml(Self, FTrace) + '>, tooltip="' + Attr('REGENERATE ' + FTrace.Regenerate) + '"];');
    for var Lane in FLanes do
    begin
      var Ink:= TraceChartLaneInk(Lane);
      var Body: TArray<string>:= [];
      for var N in FNodes do
        if SameText(N.Lane, Lane) then
          Body:= Body + ['    ' + N.Id + ' [label=<' + NodeHtml(N, pAnchorPaths) + '>];'];
      if Body = nil then
        Continue;
      Lines.Add('  subgraph cluster_lane_' + LowerCase(Lane) + ' {');
      Lines.Add('    label=<<B>' + Lane + '</B>>; labeljust=l; fontcolor="' + Ink[INK_HEAD] + '"; style="rounded,filled"; color="'
        + Ink[INK_BORDER] + '"; fillcolor="' + Ink[INK_FILL] + '"; penwidth=1.5; margin=12;');
      Lines.AddStrings(Body);
      Lines.Add('  }');
    end;
    for var E in FEdges do
      if not E.Also then
        Lines.Add(FlowEdgeLine(E, FLanes));
    Lines.AddStrings(AlsoEdgeLines(FEdges));
    if FNodes.Count > 0 then
      Lines.Add('  hdr -> ' + FNodes[0].Id + ' [style=invis];');
    Lines.Add('}');
    Result:= Lines.Text;
  finally
    Lines.Free;
  end;
end;

end.