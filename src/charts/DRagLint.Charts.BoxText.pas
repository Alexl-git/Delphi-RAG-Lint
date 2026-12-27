unit DRagLint.Charts.BoxText;

/// <summary>Text and places for charts whose boxes have a fixed size: a label that fits its box, and boxes that do not
/// lie on each other.</summary>
/// <remarks>The font of these charts is Consolas: every character has the same width, so a text can be measured without
/// a device. Pure text and numbers; nothing is read or written.</remarks>

interface

uses
  System.Generics.Collections;

const
  /// <summary>The font size of a box label that needs no shrinking.</summary>
  BOX_FONT = 10;

type
  /// <summary>A label cut to its box.</summary>
  TBoxLabel = record
    /// <summary>The label for a quoted dot string: lines parted by `\n`, escaped; '' when the box holds no text.</summary>
    Text: string;
    /// <summary>The font size in points.</summary>
    FontSize: Integer;
    /// <summary>`, fontsize=8` when the size is not BOX_FONT, else ''.</summary>
    function SizeAttr: string;
  end;

  /// <summary>A place on the drawing, in inches; X and Y are the middle.</summary>
  TBoxPlace = record
    X, Y, W, H: Double;
  end;

  /// <summary>Finds free places for boxes of one height, each as near as possible to the point it belongs to.</summary>
  /// <remarks>The drawing is cut into lanes as high as a box; a lane holds the spans that are taken. The order of the
  /// calls decides, so equal input gives an equal picture. Not thread-safe.</remarks>
  TBoxPlacer = class
  strict private type
    TSpan = record
      Lo, Hi: Double;
    end;
  strict private
    FLanes: TObjectDictionary<Integer, TList<TSpan>>;
    FBoxHeight, FGap: Double;
    function LaneHeight: Double;
    function Lane(pIndex: Integer): TList<TSpan>;
    function NearestFree(pLane: Integer; pX, pWidth: Double): Double;
  public
    /// <summary>A placer for boxes of one height.</summary>
    /// <param name="pBoxHeight">The height of every box.</param>
    /// <param name="pGap">The least distance between two boxes.</param>
    constructor Create(pBoxHeight, pGap: Double);
    destructor Destroy; override;
    /// <summary>Marks a rectangle no box may cover.</summary>
    /// <param name="pPlace">The rectangle.</param>
    procedure Reserve(const pPlace: TBoxPlace);
    /// <summary>The free place nearest to a point; the place is taken afterwards.</summary>
    /// <param name="pX">The point.</param>
    /// <param name="pY">The point.</param>
    /// <param name="pWidth">The width of the box.</param>
    /// <returns>The box.</returns>
    function Place(pX, pY, pWidth: Double): TBoxPlace;
  end;

/// <summary>The width of a Consolas text.</summary>
/// <param name="pText">One line of text.</param>
/// <param name="pFontSize">The font size in points.</param>
/// <returns>Inches.</returns>
function ConsolasWidth(const pText: string; pFontSize: Integer): Double;

/// <summary>Fits a name and a line of numbers into a box: smaller letters first, then the name over several lines, then
/// the numbers over two, then the name alone, then the name cut with `..`.</summary>
/// <param name="pName">The name, a unit as a rule.</param>
/// <param name="pNumbers">The text below it; two blanks part its halves.</param>
/// <param name="pWidth">The width of the box in inches.</param>
/// <param name="pHeight">The height of the box in inches.</param>
/// <returns>The label. A box too small for four letters gets no text: its tooltip has the name.</returns>
function FitBoxLabel(const pName, pNumbers: string; pWidth, pHeight: Double): TBoxLabel;

implementation

uses
  System.SysUtils,
  System.Math,
  DRagLint.Charts.Text;

const
  POINTS_PER_INCH = 72;
  CHAR_WIDTH = 0.55;        // Consolas: the advance width in em
  LINE_HEIGHT = 1.2;        // as Graphviz spaces the lines of a label
  MARGIN = 0.05;            // kept free on every side of the box
  SMALLEST_FONT = 6;
  SHORTEST_NAME = 4;        // letters worth showing
  CUT_MARK = '..';
  HALF = 2;

function TBoxLabel.SizeAttr: string;
begin
  Result:= if (FontSize = BOX_FONT) or (Text = '') then '' else ', fontsize=' + FontSize.ToString;
end;

function ConsolasWidth(const pText: string; pFontSize: Integer): Double;
begin
  Result:= Length(pText) * CHAR_WIDTH * pFontSize / POINTS_PER_INCH;
end;

{ May a line of the name end before pText[pAt]? After a dot or an underscore, and before a capital that starts a word. }
function IsBreak(const pText: string; pAt: Integer): Boolean;
begin
  Result:= CharInSet(pText[pAt - 1], ['.', '_']) or (CharInSet(pText[pAt], ['A'..'Z']) and not CharInSet(pText[pAt - 1], ['A'..'Z']));
end;

{ The name over lines of at most pChars characters; [] when one word is longer than that. }
function WrapName(const pName: string; pChars: Integer): TArray<string>;
begin
  Result:= nil;
  var Rest:= pName;
  while Length(Rest) > pChars do
  begin
    var Cut:= pChars + 1;
    while (Cut > 1) and not IsBreak(Rest, Cut) do
      Dec(Cut);
    if Cut <= 1 then
      Exit(nil);
    Result:= Result + [Copy(Rest, 1, Cut - 1)];
    Rest:= Copy(Rest, Cut, MaxInt);
  end;
  Result:= Result + [Rest];
end;

function Escaped(const pLines: TArray<string>): string;
begin
  Result:= '';
  for var Line in pLines do
    Result:= Result + (if Result <> '' then '\n' else '') + XmlText(Line.Replace('\', '\\'));
end;

function FitBoxLabel(const pName, pNumbers: string; pWidth, pHeight: Double): TBoxLabel;
var
  Box: TBoxLabel;

  function Chars(pFont: Integer): Integer;
  begin
    Result:= Max(0, Floor((pWidth - HALF * MARGIN) * POINTS_PER_INCH / (CHAR_WIDTH * pFont)));
  end;

  function Lines(pFont: Integer): Integer;
  begin
    Result:= Max(0, Floor((pHeight - HALF * MARGIN) * POINTS_PER_INCH / (LINE_HEIGHT * pFont)));
  end;

  function Fits(const pLines: TArray<string>; pFont: Integer): Boolean;
  begin
    Result:= Length(pLines) <= Lines(pFont);
    for var Line in pLines do
      Result:= Result and (Length(Line) <= Chars(pFont));
  end;

  function Take(const pLines: TArray<string>; pFont: Integer): Boolean;
  begin
    Result:= (pLines <> nil) and Fits(pLines, pFont);
    if not Result then
      Exit;
    Box.Text:= Escaped(pLines);
    Box.FontSize:= pFont;
  end;

begin
  Box.Text:= '';
  Box.FontSize:= BOX_FONT;
  var Halves:= pNumbers.Split(['  ']);
  for var Font:= BOX_FONT downto SMALLEST_FONT do
  begin
    var Name:= WrapName(pName, Chars(Font));
    if Name = nil then
      Continue;
    if Take(Name + [pNumbers], Font) or Take(Name + Halves, Font) then
      Exit(Box);
  end;
  for var Font:= BOX_FONT downto SMALLEST_FONT do
    if Take(WrapName(pName, Chars(Font)), Font) then
      Exit(Box);
  var Room:= Chars(SMALLEST_FONT) - Length(CUT_MARK);
  if Room >= SHORTEST_NAME then
    Take([Copy(pName, 1, Room) + CUT_MARK], SMALLEST_FONT);
  Result:= Box;
end;

{ TBoxPlacer }

constructor TBoxPlacer.Create(pBoxHeight, pGap: Double);
begin
  inherited Create;
  FBoxHeight:= pBoxHeight;
  FGap:= pGap;
  FLanes:= TObjectDictionary<Integer, TList<TSpan>>.Create([doOwnsValues]);
end;

destructor TBoxPlacer.Destroy;
begin
  FLanes.Free;
  inherited Destroy;
end;

function TBoxPlacer.LaneHeight: Double;
begin
  Result:= FBoxHeight + FGap;
end;

function TBoxPlacer.Lane(pIndex: Integer): TList<TSpan>;
begin
  if not FLanes.TryGetValue(pIndex, Result) then
  begin
    Result:= TList<TSpan>.Create;
    FLanes.Add(pIndex, Result);
  end;
end;

procedure TBoxPlacer.Reserve(const pPlace: TBoxPlace);
begin
  var Span: TSpan;
  Span.Lo:= pPlace.X - pPlace.W / HALF;
  Span.Hi:= pPlace.X + pPlace.W / HALF;
  for var L:= Ceil((pPlace.Y - (pPlace.H + FBoxHeight) / HALF) / LaneHeight) to Floor((pPlace.Y + (pPlace.H + FBoxHeight) / HALF) / LaneHeight) do
    Lane(L).Add(Span);
end;

{ The middle nearest to pX where pWidth fits into the lane: pX itself, or a place that touches a taken span. }
function TBoxPlacer.NearestFree(pLane: Integer; pX, pWidth: Double): Double;

  function IsFree(pMiddle: Double): Boolean;
  const
    TOUCHES = 1E-6;
  begin
    Result:= True;
    for var S in Lane(pLane) do
      if (pMiddle - pWidth / HALF < S.Hi + FGap - TOUCHES) and (pMiddle + pWidth / HALF > S.Lo - FGap + TOUCHES) then
        Exit(False);
  end;

begin
  Result:= Infinity;
  if IsFree(pX) then
    Exit(pX);
  for var S in Lane(pLane) do
    for var Middle in TArray<Double>.Create(S.Hi + FGap + pWidth / HALF, S.Lo - FGap - pWidth / HALF) do
      if (Abs(Middle - pX) < Abs(Result - pX)) and IsFree(Middle) then
        Result:= Middle;
end;

function TBoxPlacer.Place(pX, pY, pWidth: Double): TBoxPlace;
begin
  var Home:= Round(pY / LaneHeight);
  var Best: Double:= Infinity;
  Result.X:= pX;
  Result.Y:= Home * LaneHeight;
  Result.W:= pWidth;
  Result.H:= FBoxHeight;
  var Hop:= 0;
  while (Hop = 0) or ((Hop - 1) * LaneHeight < Best) do
  begin
    for var L in TArray<Integer>.Create(Home + Hop, Home - Hop) do
    begin
      var X:= NearestFree(L, pX, pWidth);
      var Distance:= Hypot(X - pX, L * LaneHeight - pY);
      if Distance < Best then
      begin
        Best:= Distance;
        Result.X:= X;
        Result.Y:= L * LaneHeight;
      end;
    end;
    Inc(Hop);
  end;
  Reserve(Result);
end;

end.
