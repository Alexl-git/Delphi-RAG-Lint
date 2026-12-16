unit DLT.V169chartstail.DataFlow;

/// <summary>1.69 CHARTS-TAIL row 2 (ARCH-2): the data-flow diagram of the round-trip report has exactly the report's
/// rows and the report's order as its nodes and edges.</summary>
/// <remarks>White-box: the dot text of DRagLint.Charts.Trace.DataFlow is compared with the report TEXT, read here with
/// regular expressions and not with the diagram's own model. Reports: the six recorded traces under
/// tests\charts\fixtures\roundtrip (a full round trip over two process boundaries, one with ALSO routes, a calculated
/// field, a one-step trace) and one written here. Category v169chartstail.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Diagram = report, per recorded trace.</summary>
  [TestFixture]
  [Category('v169chartstail')]
  TDLTV169ChartsTailDataFlowTest = class
  public
    /// <summary>Every report row is drawn once (a box row or on an arrow), every arrow is a step of the report, none is missing.</summary>
    /// <param name="pLeaf">The recorded trace, without extension.</param>
    /// <param name="pMinArrows">The least arrows it must draw: the control that the comparison is not empty.</param>
    [Test]
    [TestCase('Grid', 'frmBlueprint4_dxDBGrid1OperationVName,15')]
    [TestCase('GridNum', 'frmBlueprint4_dxDBGrid1FtrsVNum,15')]
    [TestCase('GridText', 'frmBlueprint4_dxDBGrid1FtrsVFtrName,1')]
    [TestCase('Calculated', 'Blueprint4_ViewModel_TBlueprint_ViewModel_FfFtrs_USLLSLName,0')]
    [TestCase('Column', 'OPERAT_NAME,0')]
    [TestCase('OneStep', 'frmBlueprint4_cxGroupBox16,0')]
    procedure F1_DiagramEqualsReport(const pLeaf: string; pMinArrows: Integer);
    /// <summary>Control: the comparison sees a missing arrow, a missing row and a wrong arrow.</summary>
    [Test] procedure F2_ComparisonSeesADifference;
    /// <summary>A process boundary crossed twice (request, response) is one box with both rows.</summary>
    [Test] procedure F3_OneBoxPerProcessBoundary;
    /// <summary>Control rows that end a direction are drawn as rows, not lost.</summary>
    [Test] procedure F4_TrailingControlRowsAreDrawn;
    /// <summary>An ALSO route to the traced sender gets a dotted arrow naming the row where it enters.</summary>
    [Test] procedure F5_AlsoRouteEntersAtItsTarget;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DRagLint.Charts.Trace.FormA,
  DRagLint.Charts.Trace.DataFlow,
  DLT.Paths;

const
  GRID = 'frmBlueprint4_dxDBGrid1OperationVName';
  RX_OPTS = [roMultiLine];
  RX_REPORT = '^(?:(ANCHOR|DERIVED|WRITE|SERVER|DATABASE|RESPONSE|READ|ALSO)\b.*|\[(\d+)\] (?:(?:USER|CLIENT|SERVER|DATABASE) )?([A-Z]+) .*)$';
  SEC_ANCHOR = 'ANCHOR';
  SEC_WRITE = 'WRITE';
  SEC_READ = 'READ';
  SEC_ALSO = 'ALSO';
  /// The group of the arrow pattern that holds the control rows.
  GRP_VIA = 4;

type
  // one expected arrow: the report rows it joins and the control rows between
  TStep = record
    FromRow: string;
    ToRow: string;
    Via: string;
  end;

// the trace as the diagram's dot text
function DotOf(const pText: string): string;
begin
  var T: TTrace:= ReadFormA(pText);
  try
    var F: TDataFlow:= TDataFlow.Create(T);
    try
      Result:= F.Dot(nil);
    finally
      F.Free;
    end;
  finally
    T.Free;
  end;
end;

function Report(const pLeaf: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\charts\fixtures\roundtrip\' + pLeaf + '.dlgraph'), TEncoding.ASCII);
end;

// '[10], [12]-[14]' -> '10,12,13,14,'
function Unfolded(const pRanges: string): string;
begin
  Result:= '';
  for var M: TMatch in TRegEx.Matches(pRanges, '\[(\d+)\](?:-\[(\d+)\])?') do
  begin
    var Lo: Integer:= StrToInt(M.Groups[1].Value);
    var Hi: Integer:= if M.Groups.Count > 2 then StrToInt(M.Groups[2].Value) else Lo;
    for var N: Integer:= Lo to Hi do
      Result:= Result + IntToStr(N) + ',';
  end;
end;

// the report's arrows, from its text: pBoxes receives the rows that must be box rows, pAll every row number
function StepsOf(const pText: string; out pBoxes, pAll: TArray<string>): TArray<TStep>;
var
  Section, Last, Anchor, Pending: string;
  Boxes: TArray<string>;

  // control rows a direction ends with: each is a box row reached from the row before
  procedure EndDirection(var pSteps: TArray<TStep>);
  begin
    for var P: string in Pending.Split([','], TStringSplitOptions.ExcludeEmpty) do
    begin
      var S: TStep:= Default(TStep);
      S.FromRow:= Last;
      S.ToRow:= P;
      pSteps:= pSteps + [S];
      Boxes:= Boxes + [P];
      Last:= P;
    end;
    Pending:= '';
  end;

begin
  Result:= nil;
  Boxes:= nil;
  pAll:= nil;
  Section:= '';
  Last:= '';
  Anchor:= '';
  Pending:= '';
  for var M: TMatch in TRegEx.Matches(pText.Replace(#13, ''), RX_REPORT, RX_OPTS) do
  begin
    if M.Groups[1].Value <> '' then
    begin
      Section:= M.Groups[1].Value;
      if MatchStr(Section, [SEC_WRITE, SEC_READ, SEC_ALSO]) then
        EndDirection(Result);
      if MatchStr(Section, [SEC_WRITE, SEC_READ]) and (Anchor <> '') then
        Last:= Anchor;
      Continue;
    end;
    var Row: string:= IntToStr(StrToInt(M.Groups[2].Value));
    pAll:= pAll + [Row];
    if Section = SEC_ALSO then
      Boxes:= Boxes + [Row]
    else if MatchStr(M.Groups[3].Value, ['CALLS', 'ROUTES', 'ATTACHES', 'OPENS', 'OMITS']) and not MatchStr(Section, [SEC_ANCHOR, 'DERIVED']) then
      Pending:= Pending + Row + ','
    else
    begin
      var S: TStep;
      S.FromRow:= Last;
      S.ToRow:= Row;
      S.Via:= Pending;
      if Last <> '' then
        Result:= Result + [S];
      Boxes:= Boxes + [Row];
      Pending:= '';
      Last:= Row;
      if (Section = SEC_ANCHOR) and not TRegEx.IsMatch(M.Value, '@\S+\.sql:\d+', [roIgnoreCase]) then
        Anchor:= Row;
    end;
  end;
  EndDirection(Result);
  pBoxes:= Boxes;
end;

// what the diagram has that the report has not, and the reverse; '' = equal. pArrows = the arrows drawn
function Difference(const pText, pDot: string; out pArrows: Integer): string;
var
  Boxes, All, Found: TArray<string>;
begin
  Found:= nil;
  var Steps: TArray<TStep>:= StepsOf(pText, Boxes, All);
  var BoxOf: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Arrows: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    for var N: TMatch in TRegEx.Matches(pDot, '^    (n\d+) \[label=<(.*)>\];\r?$', RX_OPTS) do
      for var R: TMatch in TRegEx.Matches(N.Groups[2].Value, 'TITLE="\[(\d+)\] ') do
        if not BoxOf.TryAdd(IntToStr(StrToInt(R.Groups[1].Value)), N.Groups[1].Value) then
          Found:= Found + ['row ' + R.Groups[1].Value + ' drawn twice; '];
    for var A: TMatch in TRegEx.Matches(pDot, '^  (n\d+) -> (n\d+) \[id="e(\d+)"(?:, label="via ([^"]*)")?', RX_OPTS) do
    begin
      var Via: string:= if A.Groups.Count > GRP_VIA then Unfolded(A.Groups[GRP_VIA].Value) else '';
      if not Arrows.TryAdd(A.Groups[3].Value, A.Groups[1].Value + '>' + A.Groups[2].Value + ' via ' + Via) then
        Found:= Found + ['arrow to ' + A.Groups[3].Value + ' drawn twice; '];
    end;
    pArrows:= Arrows.Count;
    for var B: string in Boxes do
      if not BoxOf.ContainsKey(B) then
        Found:= Found + ['row ' + B + ' not drawn; '];
    if BoxOf.Count <> Length(Boxes) then
      Found:= Found + [Format('%d box rows, the report has %d; ', [BoxOf.Count, Length(Boxes)])];
    var InBoxOnly: Integer:= 0;
    var OnArrows: Integer:= 0;
    for var S: TStep in Steps do
    begin
      var FromBox, ToBox, Drawn: string;
      if not BoxOf.TryGetValue(S.FromRow, FromBox) or not BoxOf.TryGetValue(S.ToRow, ToBox) then
        Continue;  // reported above as a row not drawn
      Inc(OnArrows, Length(S.Via.Split([','], TStringSplitOptions.ExcludeEmpty)));
      var HasArrow: Boolean:= Arrows.TryGetValue(S.ToRow, Drawn);
      if not HasArrow and (S.Via = '') and (FromBox = ToBox) then
        Inc(InBoxOnly)
      else if not HasArrow then
        Found:= Found + [Format('step %s to %s has no arrow; ', [S.FromRow, S.ToRow])]
      else if Drawn <> FromBox + '>' + ToBox + ' via ' + S.Via then
        Found:= Found + [Format('step %s to %s drawn as %s; ', [S.FromRow, S.ToRow, Drawn])];
    end;
    if Arrows.Count <> Length(Steps) - InBoxOnly then
      Found:= Found + [Format('%d arrows, the report has %d; ', [Arrows.Count, Length(Steps) - InBoxOnly])];
    if Length(Boxes) + OnArrows <> Length(All) then
      Found:= Found + [Format('%d box rows + %d on arrows, the report has %d rows; ', [Length(Boxes), OnArrows, Length(All)])];
    Result:= string.Join('', Found);
  finally
    Arrows.Free;
    BoxOf.Free;
  end;
end;

procedure TDLTV169ChartsTailDataFlowTest.F1_DiagramEqualsReport(const pLeaf: string; pMinArrows: Integer);
var
  Arrows: Integer;
begin
  var Text: string:= Report(pLeaf);
  Assert.AreEqual('', Difference(Text, DotOf(Text), Arrows), pLeaf);
  Assert.IsTrue(Arrows >= pMinArrows, Format('%s: %d arrows drawn, at least %d expected', [pLeaf, Arrows, pMinArrows]));
  Assert.IsTrue(TRegEx.IsMatch(Text, '^\[0*1\] ', RX_OPTS), 'control: the report has rows');
end;

procedure TDLTV169ChartsTailDataFlowTest.F2_ComparisonSeesADifference;
var
  Arrows: Integer;
begin
  var Text: string:= Report(GRID);
  var Dot: string:= DotOf(Text).Replace(#13, '');
  var Line: TRegEx:= TRegEx.Create('^  n\d+ -> n\d+ \[id="e\d+".*$\n', RX_OPTS);
  Assert.Contains(Difference(Text, Line.Replace(Dot, '', 1), Arrows), 'has no arrow');
  Assert.Contains(Difference(Text, TRegEx.Create('TITLE="\[\d+\] ').Replace(Dot, 'TITLE="', 1), Arrows), 'not drawn');
  Assert.Contains(Difference(Text, TRegEx.Create('^  n\d+ -> (n\d+ \[id="e)', RX_OPTS).Replace(Dot, '  n99 -> $1', 1), Arrows), 'drawn as n99');
end;

procedure TDLTV169ChartsTailDataFlowTest.F3_OneBoxPerProcessBoundary;
begin
  var Text: string:= Report(GRID);
  var Crossings: Integer:= TRegEx.Matches(Text, '^\[\d+\] CROSSES ', RX_OPTS).Count;
  var Boxes: Integer:= 0;
  for var N: TMatch in TRegEx.Matches(DotOf(Text), '^    n\d+ \[label=<.*process boundary.*$', RX_OPTS) do
  begin
    Inc(Boxes);
    Assert.AreEqual(2, TRegEx.Matches(N.Value, 'TITLE="\[\d+\] CROSSES ').Count, 'request and response in one box');
  end;
  Assert.IsTrue(Boxes > 0, 'control: the report crosses a process boundary');
  Assert.AreEqual(Crossings, Boxes * 2, 'every crossing is drawn');
end;

// a trace that ends its WRITE direction on two CALLS rows
function TailReport(const pAlso: Boolean): string;
begin
  var T: TTrace:= NewTrace('T.F', 'Where T.F goes', 'fm.ed', 'a + b + c', '2026-01-01', 'drag-lint ask round-trip',
    'client -> pipe -> server -> database');
  try
    AddTraceSection(T, SEC_ANCHOR).Items.Add(NewTraceStep('step', 'BINDS ds : TDataSet', 'u.pas:1'));
    var W: TTraceSection:= AddTraceSection(T, SEC_WRITE);
    W.Items.Add(NewTraceStep('step', 'FIRES ds.AfterPost -> Save', 'u.pas:2'));
    W.Items.Add(NewTraceStep('step', 'CALLS TVm.Send', 'u.pas:3'));
    W.Items.Add(NewTraceStep('step', 'CALLS TVm.Log', 'u.pas:4'));
    if pAlso then
    begin
      var A: TTraceSection:= AddTraceSection(T, SEC_ALSO);
      A.Items.Add(NewTraceStep('step', 'CALLS TVm.Send', 'u.pas:9'));
      A.Items.Add(NewTraceStep('step', 'CALLS TVm.Other', 'u.pas:10'));
    end;
    Result:= WriteFormA(T);
  finally
    T.Free;
  end;
end;

procedure TDLTV169ChartsTailDataFlowTest.F4_TrailingControlRowsAreDrawn;
var
  Arrows: Integer;
begin
  var Text: string:= TailReport(False);
  var Dot: string:= DotOf(Text);
  Assert.AreEqual('', Difference(Text, Dot, Arrows), Dot);
  Assert.Contains(Dot, 'TITLE="[04] CALLS TVm.Log');
end;

procedure TDLTV169ChartsTailDataFlowTest.F5_AlsoRouteEntersAtItsTarget;
begin
  var Dot: string:= DotOf(TailReport(True));
  Assert.Contains(Dot, 'label="[05] enter at [03]"');
  Assert.IsFalse(Dot.Contains('[06] enter'), 'a route to a routine the report does not reach has no arrow: ' + Dot);
  Assert.IsTrue(TRegEx.IsMatch(DotOf(Report(GRID)), 'style=dotted[^\n]* enter at \['), 'the recorded report has ALSO routes to its sender');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169ChartsTailDataFlowTest);

end.