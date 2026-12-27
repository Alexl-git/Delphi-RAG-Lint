unit DRagLint.Charts.LaneLayout;

/// <summary>A drawing in columns with a place for everything: boxes stacked in lanes, arrows on right-angled paths that run
/// between the lanes and through the gaps between the boxes, never across a box, and labels in room kept for them.</summary>
/// <remarks>
/// The rule, no hand placement: a lane is a column, the boxes of a band stand one under another in it, the next band
/// starts below the lowest box of the band before. A box never starts above the box its first arrow comes from. Between
/// two lanes runs a gutter with one track for every arrow that turns there. An arrow that passes a whole lane does so in
/// a gap between two of its boxes. Lengths are points, y runs downwards. Pure: no file, no Graphviz, no font.
/// </remarks>

interface

uses
  System.Types, System.Generics.Collections;

type
  /// <summary>One box. The caller fills in all but the place.</summary>
  TLaneBox = class
  public
    /// <summary>The column, from 0.</summary>
    Lane: Integer;
    /// <summary>The band, from 0: all boxes of a band stand above those of the next.</summary>
    Band: Integer;
    /// <summary>The size. The width of every box becomes the largest of its lane.</summary>
    Width, Height: Double;
    /// <summary>Free room above the box, for a mark the caller draws there.</summary>
    HeadRoom: Double;
    /// <summary>The box the first arrow comes from; nil for none. Not owned.</summary>
    After: TLaneBox;
    /// <summary>The place: left and top.</summary>
    X, Y: Double;
  end;

  /// <summary>One arrow. The caller fills in all but the path.</summary>
  TLaneLink = class
  public
    /// <summary>The boxes it joins. Not owned.</summary>
    FromBox, ToBox: TLaneBox;
    /// <summary>Where it leaves and enters, below the top of the box.</summary>
    FromAt, ToAt: Double;
    /// <summary>The width of its label; 0 for none.</summary>
    LabelWidth: Double;
    /// <summary>True: the label stands above the box the arrow leaves, not beside the one it enters.</summary>
    LabelAtStart: Boolean;
    /// <summary>The corners of the path, the arrow head at the last.</summary>
    Path: TArray<TPointF>;
    /// <summary>The middle of the label.</summary>
    LabelAt: TPointF;
  private
    type
      TLeg = record
        Gutter, Track: Integer;
        X, FromY, ToY: Double;
      end;
  private
    FStraight: Boolean;
    FStartLine: Integer;
    FLegs: TArray<TLeg>;
  end;

  /// <summary>The place of one lane.</summary>
  TLaneFrame = record
    Left, Width: Double;
  end;

  /// <summary>Places boxes and arrows. Owns both.</summary>
  TLaneLayout = class
  strict private
    type
      TFree = record
        Lo, Hi: Double;
      end;
    var
      FBoxes: TObjectList<TLaneBox>;
      FLinks: TObjectList<TLaneLink>;
      FFrames: TArray<TLaneFrame>;
      FGapLines: TDictionary<TLaneBox, Integer>;
      FUsed: TObjectDictionary<Integer, TList<Double>>;
      FPassed: TObjectDictionary<Integer, TList<Double>>;
      FTracks: TArray<Integer>;
      FTop, FBottom, FRight: Double;
    function LaneBoxes(pLane: Integer): TArray<TLaneBox>;
    function HeadOf(pBox: TLaneBox): Double;
    function StartLines(pBox: TLaneBox): Integer;
    procedure MarkStraight;
    procedure StackBoxes;
    function FreeRoom(pLane: Integer): TArray<TFree>;
    function PassAt(pLane: Integer; pFrom, pTo: Double): Double;
    function PortAt(pGutter: Integer; pWanted: Double): Double;
    procedure CountGapLines;
    procedure MakeLegs(pLink: TLaneLink);
    procedure AssignTracks;
    procedure SetColumns;
    procedure DrawPath(pLink: TLaneLink);
    class procedure DrawStraight(pLink: TLaneLink); static;
  public
    /// <summary>An empty drawing.</summary>
    /// <param name="pLanes">The number of lanes.</param>
    /// <param name="pTop">Where the lanes begin: the room above them is the caller's.</param>
    constructor Create(pLanes: Integer; pTop: Double);
    /// <summary>Frees the boxes and the arrows.</summary>
    destructor Destroy; override;
    /// <summary>Gives every box its place and every arrow its path.</summary>
    /// <remarks>Call once, when all boxes and arrows are in. The order of Boxes is the order from top to bottom.</remarks>
    procedure Run;
    /// <summary>The boxes, in the order they are stacked.</summary>
    property Boxes: TObjectList<TLaneBox> read FBoxes;
    /// <summary>The arrows.</summary>
    property Links: TObjectList<TLaneLink> read FLinks;
    /// <summary>The lanes, after Run.</summary>
    property Frames: TArray<TLaneFrame> read FFrames;
    /// <summary>Where the lanes begin.</summary>
    property Top: Double read FTop;
    /// <summary>Where the lanes end, after Run.</summary>
    property Bottom: Double read FBottom;
    /// <summary>The right edge of the drawing, after Run.</summary>
    property Right: Double read FRight;
  end;

const
  /// <summary>The height of a label line.</summary>
  LANE_LABEL_HEIGHT = 14;

implementation

uses
  System.Math, System.Generics.Defaults;

const
  LANE_PAD = 10;      // from the frame of a lane to its boxes
  TITLE_ROOM = 24;    // the name of the lane
  GAP = 18;           // between two boxes of a lane
  BAND_GAP = 16;      // more, between two bands
  LINE_STEP = 9;      // between two arrows side by side
  LINE_CLEAR = 7;     // between an arrow that passes a lane and the boxes of the lane
  PORT_STEP = 6;      // between two arrows at one row
  SNAP = 10;          // a step smaller than this is drawn as no step
  GUTTER_PAD = 11;    // the straight end of an arrow, for its head
  LABEL_PAD = 4;
  EDGE_PAD = 8;       // around the drawing
  HALF = 0.5;
  FAR_DOWN = 1E6;
  LABEL_LIFT = 8;     // the middle of a label above its line

constructor TLaneLayout.Create(pLanes: Integer; pTop: Double);
begin
  inherited Create;
  FTop:= pTop;
  SetLength(FFrames, pLanes);
  SetLength(FTracks, pLanes + 1);
  FBoxes:= TObjectList<TLaneBox>.Create(True);
  FLinks:= TObjectList<TLaneLink>.Create(True);
  FGapLines:= TDictionary<TLaneBox, Integer>.Create;
  FUsed:= TObjectDictionary<Integer, TList<Double>>.Create([doOwnsValues]);
  FPassed:= TObjectDictionary<Integer, TList<Double>>.Create([doOwnsValues]);
  for var I:= 0 to pLanes do
  begin
    FUsed.Add(I, TList<Double>.Create);
    FPassed.Add(I, TList<Double>.Create);
  end;
end;

destructor TLaneLayout.Destroy;
begin
  FPassed.Free;
  FUsed.Free;
  FGapLines.Free;
  FLinks.Free;
  FBoxes.Free;
  inherited;
end;

function TLaneLayout.LaneBoxes(pLane: Integer): TArray<TLaneBox>;
begin
  Result:= nil;
  for var B in FBoxes do
    if B.Lane = pLane then
      Result:= Result + [B];
end;

{ The number of labels that stand above pBox because their arrows leave it. }
function TLaneLayout.StartLines(pBox: TLaneBox): Integer;
begin
  Result:= 0;
  for var L in FLinks do
    if L.LabelAtStart and (L.FromBox = pBox) then
      Inc(Result);
end;

{ The room above pBox that no passing arrow may use: the caller's mark or the label of a straight arrow, and the start labels. }
function TLaneLayout.HeadOf(pBox: TLaneBox): Double;
begin
  Result:= pBox.HeadRoom;
  for var L in FLinks do
    if L.FStraight and (L.LabelWidth > 0) and ((L.ToBox = pBox) or (L.FromBox = pBox)) then
    begin
      { the label stands above the lower box of the two }
      var Upper:= if L.ToBox = pBox then L.FromBox else L.ToBox;
      if FBoxes.IndexOf(Upper) < FBoxes.IndexOf(pBox) then
        Result:= Max(Result, LANE_LABEL_HEIGHT);
    end;
  Result:= Result + StartLines(pBox) * LANE_LABEL_HEIGHT;
end;

{ An arrow between two neighbours of one lane needs no gutter; one per pair. }
procedure TLaneLayout.MarkStraight;
begin
  for var Lane:= 0 to High(FFrames) do
  begin
    var Stack:= LaneBoxes(Lane);
    for var I:= 1 to High(Stack) do
      for var L in FLinks do
        if not L.LabelAtStart and (((L.FromBox = Stack[I - 1]) and (L.ToBox = Stack[I])) or ((L.FromBox = Stack[I]) and (L.ToBox = Stack[I - 1]))) then
        begin
          L.FStraight:= True;
          Break;
        end;
  end;
end;

procedure TLaneLayout.StackBoxes;
begin
  var Floors: TArray<Double>;
  SetLength(Floors, Length(FFrames));
  var BandTop:= FTop + TITLE_ROOM - GAP + LINE_CLEAR;
  var Lowest:= BandTop;
  var Band:= 0;
  for var I:= 0 to High(Floors) do
    Floors[I]:= BandTop;
  for var B in FBoxes do
  begin
    if B.Band <> Band then
    begin
      Band:= B.Band;
      for var I:= 0 to High(Floors) do
        Floors[I]:= Lowest + BAND_GAP;
    end;
    var Lines:= 0;
    FGapLines.TryGetValue(B, Lines);
    B.Y:= Floors[B.Lane] + GAP + Lines * LINE_STEP + HeadOf(B);
    if (B.After <> nil) and (B.After.Band = B.Band) and (B.After.Lane <> B.Lane) then
      B.Y:= Max(B.Y, B.After.Y);
    Floors[B.Lane]:= B.Y + B.Height;
    Lowest:= Max(Lowest, Floors[B.Lane]);
  end;
  FBottom:= Lowest;
end;

{ Where an arrow may pass pLane: above its first box, between two, below its last. }
function TLaneLayout.FreeRoom(pLane: Integer): TArray<TFree>;
begin
  Result:= nil;
  var R: TFree;
  R.Lo:= FTop + TITLE_ROOM;
  for var B in LaneBoxes(pLane) do
  begin
    R.Hi:= B.Y - HeadOf(B) - LINE_CLEAR;
    if R.Hi >= R.Lo then
      Result:= Result + [R];
    R.Lo:= B.Y + B.Height + LINE_CLEAR;
  end;
  R.Hi:= FAR_DOWN;
  Result:= Result + [R];
end;

{ The height at which an arrow from pFrom to pTo passes pLane with the least way up and down. }
function TLaneLayout.PassAt(pLane: Integer; pFrom, pTo: Double): Double;

  function IsFree(pY: Double): Boolean;
  begin
    Result:= True;
    for var Y in FPassed[pLane] do
      if Abs(Y - pY) < LINE_STEP then
        Exit(False);
  end;

begin
  Result:= pFrom;
  var Best:= MaxDouble;
  for var R in FreeRoom(pLane) do
    for var Wanted in [pFrom, pTo] do
      for var Step in [LINE_STEP, -LINE_STEP] do
      begin
        var Y:= EnsureRange(Wanted, R.Lo, R.Hi);
        while InRange(Y, R.Lo, R.Hi) and not IsFree(Y) do
          Y:= Y + Step; // dl:ok concat-in-loop@65d1 -- a number, no text
        if (Y < R.Lo) or (Y > R.Hi) then
          Continue;
        var Way:= Abs(Y - pFrom) + Abs(Y - pTo);
        if Way < Best then
        begin
          Best:= Way;
          Result:= Y;
        end;
      end;
  FPassed[pLane].Add(Result);
end;

{ A height near pWanted at which no other arrow leaves or enters a box beside pGutter. }
function TLaneLayout.PortAt(pGutter: Integer; pWanted: Double): Double;
begin
  Result:= pWanted;
  var Taken:= True;
  while Taken do
  begin
    Taken:= False;
    for var Y in FUsed[pGutter] do
      if Abs(Y - Result) < PORT_STEP then
      begin
        Taken:= True;
        Result:= Y + PORT_STEP;
      end;
  end;
  FUsed[pGutter].Add(Result);
end;

{ The arrows that pass each gap are counted on a first stacking, so that the second leaves room for all of them. }
procedure TLaneLayout.CountGapLines;
begin
  for var L in FLinks do
  begin
    var Dir:= Sign(L.ToBox.Lane - L.FromBox.Lane);
    var Lane:= L.FromBox.Lane + Dir;
    while (Dir <> 0) and (Lane <> L.ToBox.Lane) do
    begin
      var Y:= PassAt(Lane, L.FromBox.Y + L.FromAt, L.ToBox.Y + L.ToAt);
      for var B in LaneBoxes(Lane) do
        if B.Y > Y then
        begin
          var N:= 0;
          FGapLines.TryGetValue(B, N);
          FGapLines.AddOrSetValue(B, N + 1);
          Break;
        end;
      Inc(Lane, Dir);
    end;
  end;
  for var P in FPassed.Values do
    P.Clear;
end;

{ The heights of a link: one leg for every gutter it goes through. }
procedure TLaneLayout.MakeLegs(pLink: TLaneLink);
begin
  if pLink.FStraight then
    Exit;
  var Dir:= Sign(pLink.ToBox.Lane - pLink.FromBox.Lane);
  var Gutter:= pLink.FromBox.Lane + (if Dir > 0 then 1 else 0);
  var Last:= if Dir > 0 then pLink.ToBox.Lane else if Dir < 0 then pLink.ToBox.Lane + 1 else Gutter;
  var Goal:= pLink.ToBox.Y + pLink.ToAt;
  var Y: Double:= if pLink.LabelAtStart then pLink.FromBox.Y - LABEL_LIFT - pLink.FStartLine * LANE_LABEL_HEIGHT
    else PortAt(Gutter, pLink.FromBox.Y + pLink.FromAt);
  while True do
  begin
    var Leg:= Default(TLaneLink.TLeg);
    Leg.Gutter:= Gutter;
    Leg.FromY:= Y;
    if Gutter = Last then
    begin
      Leg.ToY:= if (Dir <> 0) and (Abs(Goal - Y) < SNAP) then Y else PortAt(Gutter, Goal);
      pLink.FLegs:= pLink.FLegs + [Leg];
      Break;
    end;
    Leg.ToY:= PassAt(if Dir > 0 then Gutter else Gutter - 1, Y, Goal);
    pLink.FLegs:= pLink.FLegs + [Leg];
    Y:= Leg.ToY;
    Inc(Gutter, Dir);
  end;
end;

{ Two arrows share a track of a gutter only when they turn at different heights. }
procedure TLaneLayout.AssignTracks;
type
  TRef = record
    Link: TLaneLink;
    Leg: Integer;
    Lo, Hi: Double;
  end;
begin
  for var G:= 0 to High(FTracks) do
  begin
    var Refs: TArray<TRef>:= nil;
    for var L in FLinks do
      for var I:= 0 to High(L.FLegs) do
        if (L.FLegs[I].Gutter = G) and (L.FLegs[I].FromY <> L.FLegs[I].ToY) then
        begin
          var R: TRef;
          R.Link:= L;
          R.Leg:= I;
          R.Lo:= Min(L.FLegs[I].FromY, L.FLegs[I].ToY);
          R.Hi:= Max(L.FLegs[I].FromY, L.FLegs[I].ToY);
          Refs:= Refs + [R];
        end;
    TArray.Sort<TRef>(Refs, TComparer<TRef>.Construct(
      function(const A, B: TRef): Integer
      begin
        Result:= CompareValue(A.Hi - A.Lo, B.Hi - B.Lo);
        if Result = 0 then
          Result:= CompareValue(A.Lo, B.Lo);
      end));
    for var I:= 0 to High(Refs) do
    begin
      var Track:= 0;
      var Taken:= True;
      while Taken do
      begin
        Taken:= False;
        for var K:= 0 to I - 1 do
          if (Refs[K].Link.FLegs[Refs[K].Leg].Track = Track) and (Refs[K].Lo < Refs[I].Hi + PORT_STEP) and (Refs[I].Lo < Refs[K].Hi + PORT_STEP) then
          begin
            Taken:= True;
            Inc(Track);
            Break;
          end;
      end;
      Refs[I].Link.FLegs[Refs[I].Leg].Track:= Track;
      FTracks[G]:= Max(FTracks[G], Track + 1);
    end;
  end;
end;

{ The label room at the two sides of every gutter, then the columns from left to right. }
procedure TLaneLayout.SetColumns;
begin
  var AtLeft, AtRight: TArray<Double>;
  SetLength(AtLeft, Length(FTracks));
  SetLength(AtRight, Length(FTracks));
  for var L in FLinks do
  begin
    if L.FStraight or L.LabelAtStart or (L.LabelWidth <= 0) then
      Continue;
    var G:= L.FLegs[High(L.FLegs)].Gutter;
    if L.ToBox.Lane < L.FromBox.Lane then
      AtLeft[G]:= Max(AtLeft[G], L.LabelWidth + LABEL_PAD * 2)
    else
      AtRight[G]:= Max(AtRight[G], L.LabelWidth + LABEL_PAD * 2);
  end;
  for var B in FBoxes do
    FFrames[B.Lane].Width:= Max(FFrames[B.Lane].Width, B.Width + LANE_PAD * 2);
  var X: Double:= EDGE_PAD;
  for var G:= 0 to High(FTracks) do
  begin
    var Room:= if (FTracks[G] = 0) and (AtLeft[G] + AtRight[G] = 0) then 0.0
      else Max(AtLeft[G], GUTTER_PAD) + Max(FTracks[G] - 1, 0) * LINE_STEP + Max(AtRight[G], GUTTER_PAD);
    if (G > 0) and (G < High(FTracks)) then
      Room:= Max(Room, GUTTER_PAD * 2);
    for var L in FLinks do
      for var I:= 0 to High(L.FLegs) do
        if L.FLegs[I].Gutter = G then
          L.FLegs[I].X:= X + Max(AtLeft[G], GUTTER_PAD) + L.FLegs[I].Track * LINE_STEP;
    X:= X + Room;
    if G <= High(FFrames) then
    begin
      FFrames[G].Left:= X;
      X:= X + FFrames[G].Width;
    end;
  end;
  FRight:= X + EDGE_PAD;
  for var B in FBoxes do
  begin
    B.X:= FFrames[B.Lane].Left + LANE_PAD;
    B.Width:= FFrames[B.Lane].Width - LANE_PAD * 2;
  end;
end;

class procedure TLaneLayout.DrawStraight(pLink: TLaneLink);
begin
  var Down:= pLink.ToBox.Y > pLink.FromBox.Y;
  var X:= pLink.FromBox.X + pLink.FromBox.Width * HALF;
  var Lower:= if Down then pLink.ToBox else pLink.FromBox;
  if Down then
    pLink.Path:= [PointF(X, pLink.FromBox.Y + pLink.FromBox.Height), PointF(X, pLink.ToBox.Y)]
  else
    pLink.Path:= [PointF(X, pLink.FromBox.Y), PointF(X, pLink.ToBox.Y + pLink.ToBox.Height)];
  pLink.LabelAt:= PointF(X + LABEL_PAD * 2 + pLink.LabelWidth * HALF, Lower.Y - LANE_LABEL_HEIGHT * HALF - 1);
end;

procedure TLaneLayout.DrawPath(pLink: TLaneLink);
begin
  if pLink.FStraight then
  begin
    DrawStraight(pLink);
    Exit;
  end;
  var ToRight:= pLink.ToBox.Lane > pLink.FromBox.Lane;
  var ToLeft:= pLink.ToBox.Lane < pLink.FromBox.Lane;
  var B:= pLink.FromBox;
  var Points: TArray<TPointF>;
  if pLink.LabelAtStart then
  begin
    var Inset:= (pLink.FStartLine + 1) * LINE_STEP;
    var X:= if ToRight then B.X + B.Width - Inset else B.X + Inset;
    Points:= [PointF(X, B.Y), PointF(X, pLink.FLegs[0].FromY)];
    var Aside:= (StartLines(B) - pLink.FStartLine) * LINE_STEP + LABEL_PAD + pLink.LabelWidth * HALF;
    pLink.LabelAt:= PointF(if ToRight then X - Aside else X + Aside, pLink.FLegs[0].FromY);
  end
  else
    Points:= [PointF(if ToRight then B.X + B.Width else B.X, pLink.FLegs[0].FromY)];
  for var Leg in pLink.FLegs do
    if Leg.FromY <> Leg.ToY then // dl:ok float-equality-comparison@0abe -- a level arrow gets the same value copied
      Points:= Points + [PointF(Leg.X, Leg.FromY), PointF(Leg.X, Leg.ToY)];
  var Goal:= pLink.ToBox;
  var Y:= pLink.FLegs[High(pLink.FLegs)].ToY;
  Points:= Points + [PointF(if ToLeft then Goal.X + Goal.Width else Goal.X, Y)];
  pLink.Path:= Points;
  if pLink.LabelAtStart then
    Exit;
  var Beside:= LANE_PAD + LABEL_PAD + pLink.LabelWidth * HALF;
  pLink.LabelAt:= PointF(if ToLeft then Goal.X + Goal.Width + Beside else Goal.X - Beside, Y - LABEL_LIFT);
end;

procedure TLaneLayout.Run;
begin
  MarkStraight;
  for var B in FBoxes do
  begin
    var N:= 0;
    for var L in FLinks do
      if L.LabelAtStart and (L.FromBox = B) then
      begin
        L.FStartLine:= N;
        Inc(N);
      end;
  end;
  StackBoxes;
  CountGapLines;
  StackBoxes;
  for var L in FLinks do
    MakeLegs(L);
  AssignTracks;
  SetColumns;
  for var L in FLinks do
  begin
    DrawPath(L);
    for var P in L.Path do
      FBottom:= Max(FBottom, P.Y);
  end;
  FBottom:= FBottom + LANE_PAD;
end;

end.
