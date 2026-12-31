unit DRagLint.Refactor.RemoveContainerPlace;

{ drag-lint 2.16: where the VCL puts controls with Align and Anchors, calculated without a form. The rules are those of TWinControl.AlignControls and
  ArrangeControl of Delphi 13: alTop, alBottom, alLeft, alRight, alClient, each time in the order of the places, then what is left with its anchors.
  Numbers only; no form file, no class and no code is known here. }

interface

uses
  System.Types,
  DRagLint.Visual.Model;

type
  /// <summary>A side of the room that a control is docked at, in the order in which the VCL docks.</summary>
  TPlaceAlign = (paTop, paBottom, paLeft, paRight, paClient, paNone);

  /// <summary>One control in its parent, as the form file has it.</summary>
  TPlacedControl = record
    /// <summary>Its Align.</summary>
    Align: TPlaceAlign;
    /// <summary>The sides it is tied to; used for paNone only.</summary>
    Anchors: TVisualAnchors;
    /// <summary>Its place in the client area of the parent.</summary>
    Place: TRect;
    /// <summary>Its margins, each side as a number; zero unless AlignWithMargins is set.</summary>
    Margins: TRect;
    /// <summary>A control.</summary>
    /// <param name="pAlign">Its Align.</param>
    /// <param name="pAnchors">Its anchors.</param>
    /// <param name="pPlace">Its place.</param>
    /// <returns>The control, without margins.</returns>
    class function Make(pAlign: TPlaceAlign; pAnchors: TVisualAnchors; const pPlace: TRect): TPlacedControl; static;
    /// <summary>The sides it follows, by its Align or by its anchors.</summary>
    /// <returns>The sides.</returns>
    function Ties: TVisualAnchors;
  end;

const
  /// <summary>The Align of a control that is not docked.</summary>
  ALIGN_NONE = 'alNone';
  /// <summary>The anchors of a control whose file names none.</summary>
  STILL_ANCHORS = [anLeft, anTop];
  /// <summary>Tied to every side.</summary>
  ALL_ANCHORS = [anLeft, anTop, anRight, anBottom];
  /// <summary>The anchors that move an undocked control the way each Align does, as long as the controls docked before it keep their size.</summary>
  ANCHORS_OF_ALIGN: array[TPlaceAlign] of TVisualAnchors = ([anLeft, anTop, anRight], [anLeft, anRight, anBottom], [anLeft, anTop, anBottom],
    [anTop, anRight, anBottom], ALL_ANCHORS, STILL_ANCHORS);

type
  /// <summary>The parent of a container with everything in it.</summary>
  TContainerRoom = record
    /// <summary>The visible controls beside the container in file order.</summary>
    Beside: TArray<TPlacedControl>;
    /// <summary>How many of them stand before the container.</summary>
    BoxAt: Integer;
    /// <summary>The container.</summary>
    Box: TPlacedControl;
    /// <summary>The controls in it; their places are those in its client area.</summary>
    Inside: TArray<TPlacedControl>;
    /// <summary>The client area of the parent in the form file.</summary>
    Size: TPoint;
    /// <summary>How far the room for docked controls lies inside the client area of the parent, and inside the container.</summary>
    Inset, BoxInset: TRect;
    /// <summary>Compares the stored places with those Delphi calculates.</summary>
    /// <param name="pControl">Number of the first control that Delphi moves: in Beside, in Inside, or -1 for the container.</param>
    /// <param name="pIsInside">Is pControl a number in Inside?</param>
    /// <returns>True when every control stands where the file says.</returns>
    function IsAsStored(out pControl: Integer; out pIsInside: Boolean): Boolean;
    /// <summary>Finds the values with which the controls stand at the same pixels without the container, at every size of the parent.</summary>
    /// <param name="pNew">The controls of Inside as they have to be in the parent; nil when the result is False.</param>
    /// <param name="pIsSteady">Do they also follow when the program hides a docked control or changes its size?</param>
    /// <returns>False when no such values exist.</returns>
    function TryWithout(out pNew: TArray<TPlacedControl>; out pIsSteady: Boolean): Boolean;
  strict private
    function PlacesWith(const pSize: TPoint): TArray<TRect>;
    function PlacesWithout(const pNew: TArray<TPlacedControl>; const pSize: TPoint): TArray<TRect>;
    function IsSame(const pNew: TArray<TPlacedControl>): Boolean;
    function IsSteady(const pNew: TArray<TPlacedControl>): Boolean;
    function Moved: TArray<TPlacedControl>;
    function Anchored: TArray<TPlacedControl>;
  end;

/// <summary>Reads a value of Align.</summary>
/// <param name="pText">alTop, alNone ..</param>
/// <param name="pAlign">The value; paNone when the result is False.</param>
/// <returns>False for alCustom and for anything else that is not known.</returns>
function TryPlaceAlign(const pText: string; out pAlign: TPlaceAlign): Boolean;

/// <summary>A value of Align as Delphi writes it.</summary>
/// <param name="pAlign">The value.</param>
/// <returns>alTop, alNone ..</returns>
function AlignText(pAlign: TPlaceAlign): string;

/// <summary>A set of anchors as Delphi writes it into a form file.</summary>
/// <param name="pAnchors">The sides.</param>
/// <returns>[akLeft, akTop], [] ..</returns>
function AnchorsText(pAnchors: TVisualAnchors): string;

/// <summary>The places of the controls of one parent when its client area has another size than in the form file.</summary>
/// <param name="pControls">The visible controls in creation order.</param>
/// <param name="pDesign">The client area in the form file.</param>
/// <param name="pSize">The client area asked for.</param>
/// <param name="pInset">How far the room for docked controls lies inside the client area, each side as a number.</param>
/// <returns>One place for each control.</returns>
function PlacesAt(const pControls: TArray<TPlacedControl>; const pDesign, pSize: TPoint; const pInset: TRect): TArray<TRect>;

/// <summary>The anchors a control needs in the parent of its container.</summary>
/// <param name="pInner">Its anchors in the container.</param>
/// <param name="pOuter">The anchors of the container, or those of its Align.</param>
/// <param name="pResult">The anchors that keep it where it is, whatever size the parent takes.</param>
/// <returns>False when none do: it hangs in the middle of a container that changes its size, or the container itself hangs in the middle.</returns>
function TryCompose(pInner, pOuter: TVisualAnchors; out pResult: TVisualAnchors): Boolean;

implementation

uses
  Winapi.Windows,
  System.StrUtils,
  System.SysUtils;

const
  ALIGN_NAMES: array[TPlaceAlign] of string = ('alTop', 'alBottom', 'alLeft', 'alRight', 'alClient', ALIGN_NONE);
  ANCHOR_NAMES: array[TVisualAnchor] of string = ('akLeft', 'akTop', 'akRight', 'akBottom');

class function TPlacedControl.Make(pAlign: TPlaceAlign; pAnchors: TVisualAnchors; const pPlace: TRect): TPlacedControl;
begin
  Result:= Default(TPlacedControl);
  Result.Align:= pAlign;
  Result.Anchors:= pAnchors;
  Result.Place:= pPlace;
end;

function TPlacedControl.Ties: TVisualAnchors;
begin
  Result:= Anchors;
  if Align <> paNone then
    Result:= ANCHORS_OF_ALIGN[Align];
end;

function TryPlaceAlign(const pText: string; out pAlign: TPlaceAlign): Boolean;
begin
  var At:= IndexText(pText, ALIGN_NAMES);
  Result:= At >= 0;
  pAlign:= if Result then TPlaceAlign(At) else paNone;
end;

function AlignText(pAlign: TPlaceAlign): string;
begin
  Result:= ALIGN_NAMES[pAlign];
end;

function AnchorsText(pAnchors: TVisualAnchors): string;
begin
  var Names: TArray<string>:= nil;
  for var Side in pAnchors do
    Names:= Names + [ANCHOR_NAMES[Side]];
  Result:= '[' + string.Join(', ', Names) + ']';
end;

{ With its margins. }
function OuterPlace(const pControl: TPlacedControl): TRect;
begin
  Result:= pControl.Place;
  Result.TopLeft:= Result.TopLeft - pControl.Margins.TopLeft;
  Result.BottomRight:= Result.BottomRight + pControl.Margins.BottomRight;
end;

{ Is the first one docked before the second one, which stands before it in the creation order? }
function DocksFirst(pAlign: TPlaceAlign; const pFirst, pSecond: TRect): Boolean;
begin
  case pAlign of
    paTop: Result:= pFirst.Top < pSecond.Top;
    paBottom: Result:= pFirst.Bottom >= pSecond.Bottom;
    paLeft: Result:= pFirst.Left < pSecond.Left;
    paRight: Result:= pFirst.Right >= pSecond.Right;
  else
    Result:= False;
  end;
end;

function DockOrder(const pControls: TArray<TPlacedControl>; pAlign: TPlaceAlign): TArray<Integer>;
begin
  Result:= nil;
  for var I:= 0 to High(pControls) do
    if pControls[I].Align = pAlign then
    begin
      var At:= 0;
      while (At < Length(Result)) and not DocksFirst(pAlign, OuterPlace(pControls[I]), OuterPlace(pControls[Result[At]])) do
        Inc(At);
      Insert(I, Result, At);
    end;
end;

{ Takes the place of one docked control out of the room. }
function Dock(const pControl: TPlacedControl; var pRoom: TRect): TRect;
begin
  Result:= pRoom;
  var Outer:= OuterPlace(pControl);
  case pControl.Align of
    paTop: Result.Height:= Outer.Height;
    paBottom: Result.Top:= Result.Bottom - Outer.Height;
    paLeft: Result.Width:= Outer.Width;
    paRight: Result.Left:= Result.Right - Outer.Width;
  end;
  case pControl.Align of
    paTop: pRoom.Top:= Result.Bottom;
    paBottom: pRoom.Bottom:= Result.Top;
    paLeft: pRoom.Left:= Result.Right;
    paRight: pRoom.Right:= Result.Left;
  end;
  Result.TopLeft:= Result.TopLeft + pControl.Margins.TopLeft;
  Result.BottomRight:= Result.BottomRight - pControl.Margins.BottomRight;
end;

{ One direction of an undocked control. }
procedure Hang(pNear, pFar: Boolean; pDesign, pSize: Integer; var pFrom, pTo: Integer);
begin
  var Length: Integer:= pTo - pFrom;
  if pFar then
  begin
    if not pNear then
      Inc(pFrom, pSize - pDesign);
    Inc(pTo, pSize - pDesign);
  end
  else if not pNear and (pDesign <> 0) then
  begin
    pFrom:= MulDiv(pFrom + Length div 2, pSize, pDesign) - Length div 2;
    pTo:= pFrom + Length;
  end;
end;

function PlacesAt(const pControls: TArray<TPlacedControl>; const pDesign, pSize: TPoint; const pInset: TRect): TArray<TRect>;
begin
  SetLength(Result, Length(pControls));
  var Room:= Rect(pInset.Left, pInset.Top, pSize.X - pInset.Right, pSize.Y - pInset.Bottom);
  for var Align:= paTop to paClient do
    for var I in DockOrder(pControls, Align) do
      Result[I]:= Dock(pControls[I], Room);
  for var I:= 0 to High(pControls) do
    if pControls[I].Align = paNone then
    begin
      Result[I]:= pControls[I].Place;
      Hang(anLeft in pControls[I].Anchors, anRight in pControls[I].Anchors, pDesign.X, pSize.X, Result[I].Left, Result[I].Right);
      Hang(anTop in pControls[I].Anchors, anBottom in pControls[I].Anchors, pDesign.Y, pSize.Y, Result[I].Top, Result[I].Bottom);
    end;
end;

{ One direction. Each edge of the control follows an edge of the container, and that one a side of the parent. }
function ComposeSides(pInner, pOuter: TVisualAnchors; pNear, pFar: TVisualAnchor; var pResult: TVisualAnchors): Boolean;
begin
  Result:= pOuter * [pNear, pFar] <> [];
  if not Result then
    Exit;
  if pOuter * [pNear, pFar] <> [pNear, pFar] then { a container of a fixed size: all of it follows one side }
  begin
    pResult:= pResult + pOuter * [pNear, pFar];
    Exit;
  end;
  Result:= pInner * [pNear, pFar] <> [];
  pResult:= pResult + pInner * [pNear, pFar];
end;

function TryCompose(pInner, pOuter: TVisualAnchors; out pResult: TVisualAnchors): Boolean;
begin
  pResult:= [];
  Result:= ComposeSides(pInner, pOuter, anLeft, anRight, pResult) and ComposeSides(pInner, pOuter, anTop, anBottom, pResult);
end;

{ ---------- the container and its parent ---------- }

const
  { sizes of the parent at which two layouts are compared: both directions, one at a time and together, with an odd number for the middle }
  STEPS: array[0..3] of TPoint = ((X: 0; Y: 0), (X: 101; Y: 0), (X: 0; Y: 57), (X: 230; Y: 164));
  GROWTH = 9;

function TContainerRoom.PlacesWith(const pSize: TPoint): TArray<TRect>;
begin
  var Outer:= PlacesAt(Copy(Beside, 0, BoxAt) + [Box] + Copy(Beside, BoxAt, Length(Beside)), Size, pSize, Inset);
  var Room:= Outer[BoxAt];
  Delete(Outer, BoxAt, 1);
  var Inner:= PlacesAt(Inside, TPoint(Box.Place.Size), TPoint(Room.Size), BoxInset);
  for var I:= 0 to High(Inner) do
    Inner[I].Offset(Room.TopLeft);
  Result:= Outer + Inner;
end;

function TContainerRoom.PlacesWithout(const pNew: TArray<TPlacedControl>; const pSize: TPoint): TArray<TRect>;
begin
  var All:= PlacesAt(Copy(Beside, 0, BoxAt) + pNew + Copy(Beside, BoxAt, Length(Beside)), Size, pSize, Inset);
  Result:= Copy(All, 0, BoxAt) + Copy(All, BoxAt + Length(pNew), Length(All)) + Copy(All, BoxAt, Length(pNew));
end;

function TContainerRoom.IsAsStored(out pControl: Integer; out pIsInside: Boolean): Boolean;
begin
  pIsInside:= False;
  pControl:= -1;
  var Outer:= PlacesAt(Copy(Beside, 0, BoxAt) + [Box] + Copy(Beside, BoxAt, Length(Beside)), Size, Size, Inset);
  if Outer[BoxAt] <> Box.Place then
    Exit(False);
  var Places:= PlacesWith(Size);
  for var I:= 0 to High(Places) do
  begin
    pIsInside:= I >= Length(Beside);
    pControl:= if pIsInside then I - Length(Beside) else I;
    if Places[I] <> (if pIsInside then TRect.Create(Inside[pControl].Place.TopLeft + Box.Place.TopLeft, Inside[pControl].Place.Width, Inside[pControl].Place.Height)
      else Beside[I].Place) then
      Exit(False);
  end;
  Result:= True;
end;

function TContainerRoom.IsSame(const pNew: TArray<TPlacedControl>): Boolean;
begin
  for var Step in STEPS do
  begin
    var Old:= PlacesWith(Size + Step);
    var New:= PlacesWithout(pNew, Size + Step);
    for var I:= 0 to High(Old) do
      if Old[I] <> New[I] then
        Exit(False);
  end;
  Result:= True;
end;

{ A docked control that the program made larger. }
procedure Grow(var pControl: TPlacedControl);
begin
  case pControl.Align of
    paTop: Inc(pControl.Place.Bottom, GROWTH);
    paBottom: Dec(pControl.Place.Top, GROWTH);
    paLeft: Inc(pControl.Place.Right, GROWTH);
    paRight: Dec(pControl.Place.Left, GROWTH);
  end;
end;

{ A docked control that comes back finds its place by the numbers it had before, so two controls at the same side of the parent, one from the container and
  one from beside it, could change places. }
function TContainerRoom.IsSteady(const pNew: TArray<TPlacedControl>): Boolean;
begin
  for var New in pNew do
    for var Other in Beside do
      if (New.Align = Other.Align) and (New.Align <> paNone) then
        Exit(False);
  for var IsGone:= False to True do
  begin
    for var I:= 0 to High(Beside) do
      if Beside[I].Align <> paNone then
      begin
        var Room:= Self;
        Room.Beside:= Copy(Beside);
        if IsGone then
        begin
          Delete(Room.Beside, I, 1);
          Room.BoxAt:= BoxAt - Ord(I < BoxAt);
        end
        else
          Grow(Room.Beside[I]);
        if not Room.IsSame(pNew) then
          Exit(False);
      end;
    for var I:= 0 to High(Inside) do
      if Inside[I].Align <> paNone then
      begin
        var Room:= Self;
        Room.Inside:= Copy(Inside);
        var New:= Copy(pNew);
        if IsGone then
        begin
          Delete(Room.Inside, I, 1);
          Delete(New, I, 1);
        end
        else
        begin
          Grow(Room.Inside[I]);
          Grow(New[I]);
        end;
        if not Room.IsSame(New) then
          Exit(False);
      end;
  end;
  Result:= True;
end;

{ The controls with the values they have, in the parent. }
function TContainerRoom.Moved: TArray<TPlacedControl>;
begin
  Result:= Copy(Inside);
  for var I:= 0 to High(Result) do
    Result[I].Place.Offset(Box.Place.TopLeft);
end;

{ The controls without Align; nil when one of them hangs in the middle of something that changes its size. }
function TContainerRoom.Anchored: TArray<TPlacedControl>;
begin
  Result:= Moved();
  for var I:= 0 to High(Result) do
  begin
    var Anchors: TVisualAnchors;
    if not TryCompose(Result[I].Ties, Box.Ties, Anchors) then
      Exit(nil);
    Result[I].Align:= paNone;
    Result[I].Anchors:= Anchors;
  end;
end;

function TContainerRoom.TryWithout(out pNew: TArray<TPlacedControl>; out pIsSteady: Boolean): Boolean;
begin
  var Ways: TArray<TArray<TPlacedControl>>:= [Moved()];
  if Length(Inside) = 1 then { a control that fills the container can take over its Align }
  begin
    var Heir:= Moved();
    Heir[0].Align:= Box.Align;
    Heir[0].Anchors:= Box.Anchors;
    Ways:= Ways + [Heir];
  end;
  var Tied:= Anchored();
  if (Tied <> nil) or (Inside = nil) then
    Ways:= Ways + [Tied];
  Result:= False;
  pIsSteady:= False;
  pNew:= nil;
  for var Way in Ways do
    if not pIsSteady and IsSame(Way) then
    begin
      var Steady:= IsSteady(Way);
      if Steady or not Result then
        pNew:= Way;
      Result:= True;
      pIsSteady:= Steady;
    end;
end;

end.
