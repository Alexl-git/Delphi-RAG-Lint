unit DLT.V300charts.Flow;

/// <summary>The places in the data-flow picture of `ask round-trip`: no arrow crosses a box, no label touches a box, a line or
/// another label, everything lies inside the picture, and the reader sees where to start and which way is which.</summary>
/// <remarks>White-box: the dot text holds every place. That no report row is lost is checked in v169chartstail (F1).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v300charts')]
  TDLV300chartsFlowTest = class
  public
    /// <summary>The geometry, for every recorded trace.</summary>
    /// <param name="pLeaf">The recorded trace.</param>
    /// <param name="pMinBoxes">The least boxes and pMinLabels labels to find: the control that something was checked.</param>
    /// <param name="pMinLabels">See pMinBoxes.</param>
    [Test]
    [TestCase('Grid', 'frmBlueprint4_dxDBGrid1OperationVName,15,8')]
    [TestCase('GridNum', 'frmBlueprint4_dxDBGrid1FtrsVNum,15,8')]
    [TestCase('GridText', 'frmBlueprint4_dxDBGrid1FtrsVFtrName,3,0')]
    [TestCase('Calculated', 'Blueprint4_ViewModel_TBlueprint_ViewModel_FfFtrs_USLLSLName,1,0')]
    [TestCase('Column', 'OPERAT_NAME,1,0')]
    procedure NothingTouches(const pLeaf: string; pMinBoxes, pMinLabels: Integer);
    /// <summary>Counter example: a label moved onto a box, an arrow drawn through a box and one outside are found.</summary>
    [Test] procedure TheCheckSeesAFault;
    /// <summary>START, SAVE and LOAD are marked once; the two ways differ in colour and in line, and the legend shows both.</summary>
    [Test] procedure StartAndBothWaysAreMarked;
    /// <summary>A trace without a way has no mark for one.</summary>
    [Test] procedure NoWayNoMark;
    /// <summary>The picture is not wider than a page shows with readable text.</summary>
    [Test] procedure ThePictureFitsAPage;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.Math,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.Charts.Trace.FormA,
  DRagLint.Charts.Trace.DataFlow,
  DRagLint.Charts.BoxText,
  DLT.Paths;

const
  GRID = 'frmBlueprint4_dxDBGrid1OperationVName';
  INCH = 72;
  LABEL_SIZE = 10;
  LABEL_HIGH = 10;
  PAGE_WIDTH = 1400;

type
  TPlaced = record
    Name: string;
    Box: TRectF;
  end;

  TWay = record
    Name, FromBox, ToBox: string;
    Points: TArray<TPointF>;
  end;

  TPicture = record
    Boxes, Labels: TArray<TPlaced>;
    Ways: TArray<TWay>;
    Frame: TRectF;
    class function Read(const pDot: string): TPicture; static;
    function Faults: string;
  end;

function FloatOf(const pText: string): Single;
begin
  Result:= StrToFloat(pText, TFormatSettings.Invariant);
end;

function DotOf(const pLeaf: string): string;
begin
  var T: TTrace:= ReadFormA(TFile.ReadAllText(TDLPaths.Repo('tests\charts\fixtures\roundtrip\' + pLeaf + '.dlgraph'), TEncoding.ASCII));
  try
    var F: TDataFlow:= TDataFlow.Create(T);
    try
      Result:= F.Dot(nil).Replace(#13, '');
    finally
      F.Free;
    end;
  finally
    T.Free;
  end;
end;

function Around(const pName: string; pX, pY, pWidth, pHeight: Single): TPlaced;
begin
  Result.Name:= pName;
  Result.Box:= RectF(pX - pWidth / 2, pY - pHeight / 2, pX + pWidth / 2, pY + pHeight / 2);
end;

class function TPicture.Read(const pDot: string): TPicture;
begin
  Result:= Default(TPicture);
  for var M: TMatch in TRegEx.Matches(pDot, '(?m)^  ((?:n|go_n)\d+) \[pos="([\d.-]+),([\d.-]+)", width=([\d.]+), height=([\d.]+)\];$') do
    Result.Boxes:= Result.Boxes + [Around(M.Groups[1].Value, FloatOf(M.Groups[2].Value), FloatOf(M.Groups[3].Value), FloatOf(M.Groups[4].Value) * INCH,
      FloatOf(M.Groups[5].Value) * INCH)];
  for var M: TMatch in TRegEx.Matches(pDot, '(?m)^  (n\d+) -> (n\d+) \[(.*)\];$') do
  begin
    var W: TWay;
    W.FromBox:= M.Groups[1].Value;
    W.ToBox:= M.Groups[2].Value;
    W.Name:= W.FromBox + ' to ' + W.ToBox;
    W.Points:= nil;
    var Pos: TMatch:= TRegEx.Match(M.Groups[3].Value, '\bpos="e,([\d.-]+),([\d.-]+) ([^"]*)"'); // dl:ok regex-created-in-loop@8d83 -- a test, few passes
    if not Pos.Success then
      Continue;
    { every third point lies on the line; the control points of a straight piece lie on it too }
    for var P: string in Pos.Groups[3].Value.Split([' ']) do
      W.Points:= W.Points + [PointF(FloatOf(P.Split([','])[0]), FloatOf(P.Split([','])[1]))];
    W.Points:= W.Points + [PointF(FloatOf(Pos.Groups[1].Value), FloatOf(Pos.Groups[2].Value))];
    Result.Ways:= Result.Ways + [W];
    var Text: TMatch:= TRegEx.Match(M.Groups[3].Value, '\blabel="([^"]*)"'); // dl:ok regex-created-in-loop@a75f -- a test, few passes
    var At: TMatch:= TRegEx.Match(M.Groups[3].Value, '\blp="([\d.-]+),([\d.-]+)"'); // dl:ok regex-created-in-loop@5b2d -- a test, few passes
    if Text.Success then
      Result.Labels:= Result.Labels + [Around(Text.Groups[1].Value, FloatOf(At.Groups[1].Value), FloatOf(At.Groups[2].Value),
        SegoeWidth(Text.Groups[1].Value, LABEL_SIZE, False), LABEL_HIGH)];
  end;
  for var M: TMatch in TRegEx.Matches(pDot, '\bbb="([\d.-]+),([\d.-]+),([\d.-]+),([\d.-]+)"') do
  begin
    var Lane: TRectF:= RectF(FloatOf(M.Groups[1].Value), FloatOf(M.Groups[2].Value), FloatOf(M.Groups[3].Value), FloatOf(M.Groups[4].Value));
    Result.Frame:= if Result.Frame.IsEmpty then Lane else TRectF.Union(Result.Frame, Lane);
  end;
end;

{ Does the straight piece from pA to pB run through the inside of pBox? The pieces are horizontal or vertical but for the bends. }
function Crosses(const pA, pB: TPointF; const pBox: TRectF): Boolean;
begin
  var Piece: TRectF:= RectF(Min(pA.X, pB.X), Min(pA.Y, pB.Y), Max(pA.X, pB.X), Max(pA.Y, pB.Y));
  Result:= (Piece.Left < pBox.Right - 1) and (Piece.Right > pBox.Left + 1) and (Piece.Top < pBox.Bottom - 1) and (Piece.Bottom > pBox.Top + 1);
end;

function TPicture.Faults: string;
const
  OUTSIDE = 60; // the gutter left of the first lane
begin
  Result:= '';
  for var I: Integer:= 0 to High(Boxes) do
    for var K: Integer:= I + 1 to High(Boxes) do
      if Boxes[I].Box.IntersectsWith(Boxes[K].Box) then
        Result:= Result + Format('box %s covers box %s; ', [Boxes[I].Name, Boxes[K].Name]);
  for var L: TPlaced in Labels do
  begin
    for var B: TPlaced in Boxes do
      if L.Box.IntersectsWith(B.Box) then
        Result:= Result + Format('label %s touches box %s; ', [L.Name, B.Name]);
    for var Other: TPlaced in Labels do
      if (Other.Name <> L.Name) and L.Box.IntersectsWith(Other.Box) then
        Result:= Result + Format('label %s touches label %s; ', [L.Name, Other.Name]);
    for var W: TWay in Ways do
      for var P: Integer:= 1 to High(W.Points) do
        if Crosses(W.Points[P - 1], W.Points[P], L.Box) then
          Result:= Result + Format('arrow %s runs through label %s; ', [W.Name, L.Name]);
  end;
  for var W: TWay in Ways do
    for var P: Integer:= 1 to High(W.Points) do
    begin
      for var B: TPlaced in Boxes do
        if Crosses(W.Points[P - 1], W.Points[P], B.Box) then
          Result:= Result + Format('arrow %s runs through box %s; ', [W.Name, B.Name]);
      if (W.Points[P].X < Frame.Left - OUTSIDE) or (W.Points[P].X > Frame.Right) or (W.Points[P].Y < Frame.Top) or (W.Points[P].Y > Frame.Bottom) then
        Result:= Result + Format('arrow %s leaves the picture; ', [W.Name]);
    end;
end;

procedure TDLV300chartsFlowTest.NothingTouches(const pLeaf: string; pMinBoxes, pMinLabels: Integer);
begin
  var P: TPicture:= TPicture.Read(DotOf(pLeaf));
  Assert.IsTrue(Length(P.Boxes) >= pMinBoxes, Format('%d boxes with a place', [Length(P.Boxes)]));
  Assert.IsTrue(Length(P.Labels) >= pMinLabels, Format('%d labels with a place', [Length(P.Labels)]));
  Assert.AreEqual('', P.Faults, pLeaf);
end;

procedure TDLV300chartsFlowTest.TheCheckSeesAFault;
begin
  var P: TPicture:= TPicture.Read(DotOf(GRID));
  var Bad: TPicture:= P;
  Bad.Labels:= [Around('moved', P.Boxes[0].Box.Left, P.Boxes[0].Box.CenterPoint.Y, INCH, LABEL_HIGH)];
  Assert.Contains(Bad.Faults, 'label moved touches box');
  var W: TWay:= Default(TWay);
  W.Name:= 'drawn';
  W.Points:= [P.Boxes[0].Box.TopLeft, P.Boxes[0].Box.BottomRight, PointF(P.Frame.Right + INCH, P.Frame.Top)];
  Bad:= P;
  Bad.Ways:= [W];
  Assert.Contains(Bad.Faults, 'arrow drawn runs through box ' + P.Boxes[0].Name);
  Assert.Contains(Bad.Faults, 'arrow drawn leaves the picture');
end;

procedure TDLV300chartsFlowTest.StartAndBothWaysAreMarked;
begin
  var Dot: string:= DotOf(GRID);
  for var Mark: string in ['START', 'SAVE starts here', 'LOAD starts here'] do
    Assert.AreEqual(1, TRegEx.Matches(Dot, '<B>' + Mark + '</B>').Count, Mark);
  Assert.IsTrue(TRegEx.IsMatch(Dot, '(?m)^  n\d+ -> n\d+ \[id="e10", penwidth=2, color="#C2410C"'), 'the first step of the way there is solid');
  Assert.IsTrue(TRegEx.IsMatch(Dot, '(?m)^  n\d+ -> n\d+ \[id="e44", penwidth=2, style=dashed, color="#1D4ED8"'), 'the first step of the way back is dashed');
  Assert.Contains(Dot, 'the way there: the value is saved');
  Assert.Contains(Dot, 'the way back: the value is loaded');
end;

procedure TDLV300chartsFlowTest.NoWayNoMark;
begin
  var Dot: string:= DotOf('frmBlueprint4_dxDBGrid1FtrsVFtrName');
  Assert.Contains(Dot, '<B>START</B>');
  Assert.DoesNotContain(Dot, 'starts here');
  Assert.DoesNotContain(Dot, 'the way there');
end;

procedure TDLV300chartsFlowTest.ThePictureFitsAPage;
begin
  var P: TPicture:= TPicture.Read(DotOf(GRID));
  Assert.IsTrue(P.Frame.Width > 0, 'control: the lanes have a place');
  Assert.IsTrue(P.Frame.Width < PAGE_WIDTH, Format('%.0f points wide', [P.Frame.Width]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300chartsFlowTest);

end.
