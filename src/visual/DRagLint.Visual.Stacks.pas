unit DRagLint.Visual.Stacks;

{ drag-lint 2.16: the controls that one parent docks at the same side, one after the other, and the room they need together. The VCL gives each the size it has
  and puts the next one behind it, also when the parent ends before; the stored places are those of the designer and are used for the order only.
  Every number is the least that is sure: a frame or caption line of the parent that is not known counts as nothing. Behind a member whose size is not known
  the stored place of the next one counts. }

interface

uses
  DRagLint.Visual.Model;

type
  /// <summary>The side the controls are docked at.</summary>
  TStackSide = (ssTop, ssBottom, ssLeft, ssRight);

  /// <summary>One control of a stack.</summary>
  TStackMember = record
    /// <summary>The control.</summary>
    Obj: TVisualObject;
    /// <summary>Where it begins and ends, in pixels from the side of the parent the stack is docked at, without its margins.</summary>
    First, Last: Integer;
  end;

  /// <summary>The visible controls of one parent with the same Align, from the side they are docked at to the last one.</summary>
  TVisualStack = record
    /// <summary>The side.</summary>
    Side: TStackSide;
    /// <summary>The controls whose size is known; empty when no control is docked there.</summary>
    Members: TArray<TStackMember>;
    /// <summary>The pixels from the side of the parent to the end of the last control.</summary>
    Need: Integer;
    /// <summary>Can the need be larger: the size of a member or the frame of the parent is not known?</summary>
    AtLeast: Boolean;
    /// <summary>The pixels up to the end of the last control with its margin, for a repair. Behind a frame or a member whose size is not known the place counts that the
    /// form file stores for the next member, because the form designer put it there.</summary>
    Whole: Integer;
    /// <summary>Is Whole right? False when the last member has no known size, or when a place stored behind an unknown one is not that of the stack.</summary>
    Sure: Boolean;
    /// <summary>The stack at one side of a parent.</summary>
    /// <param name="pParent">The parent, with its layout calculated.</param>
    /// <param name="pSide">The side.</param>
    /// <returns>The stack.</returns>
    class function At(const pParent: TVisualObject; pSide: TStackSide): TVisualStack; static;
    /// <summary>Is something to be seen in the pixels a member loses?</summary>
    /// <param name="pAt">Number of the member.</param>
    /// <param name="pLost">The pixels that are cut off at the end away from the side of the stack.</param>
    /// <returns>False for a panel that has only empty room there; True for every other control.</returns>
    function LosesContent(pAt, pLost: Integer): Boolean;
  end;

const
  /// <summary>Align of the controls of each stack.</summary>
  STACK_ALIGNS: array[TStackSide] of string = ('alTop', 'alBottom', 'alLeft', 'alRight');
  /// <summary>The stacks that need height; the others need width.</summary>
  STACKS_DOWN = [ssTop, ssBottom];

implementation

uses
  System.SysUtils,
  System.Types,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults;

const
  VCL_MARGIN = 3;
  OPPOSITE: array[TStackSide] of TStackSide = (ssBottom, ssTop, ssRight, ssLeft);
  { the margin before and behind a member }
  MARGIN_BEFORE: array[TStackSide] of string = ('Margins.Top', 'Margins.Bottom', 'Margins.Left', 'Margins.Right');
  MARGIN_BEHIND: array[TStackSide] of string = ('Margins.Bottom', 'Margins.Top', 'Margins.Right', 'Margins.Left');

{ The distance of a control from a side of its parent, whose area ends at pEnd. }
function DistanceOf(const pPlace: TRect; pSide: TStackSide; const pEnd: TPoint): Integer;
begin
  case pSide of
    ssTop: Result:= pPlace.Top;
    ssBottom: Result:= pEnd.Y - pPlace.Bottom;
    ssLeft: Result:= pPlace.Left;
  else
    Result:= pEnd.X - pPlace.Right;
  end;
end;

function MarginOf(const pObj: TVisualObject; const pName: string): Integer;
begin
  Result:= 0;
  if pObj.Flag('AlignWithMargins') <> vaYes then
    Exit;
  var Written:= pObj.Number(pName);
  Result:= if Written.Known then Written.Value else VCL_MARGIN;
end;

{ The frame and padding of the parent before the first member. }
function InsetOf(const pParent: TVisualObject; pSide: TStackSide; out pSure: Boolean): Integer;
begin
  pSure:= pParent.Client.Known and pParent.Inner.Known;
  Result:= if pSure then Max(0, DistanceOf(pParent.Inner.Rect, pSide, pParent.Client.Rect.BottomRight)) else 0;
end;

class function TVisualStack.At(const pParent: TVisualObject; pSide: TStackSide): TVisualStack;
begin
  Result:= Default(TVisualStack);
  Result.Side:= pSide;
  var Docked:= TList<TVisualObject>.Create;
  try
    for var Child in pParent.Children do
      if (Child.Shown = vsShown) and SameText(Child.Align, STACK_ALIGNS[pSide]) then
        Docked.Add(Child);
    if Docked.Count = 0 then
      Exit;
    Docked.Sort(TComparer<TVisualObject>.Construct(
      function(const pLeft, pRight: TVisualObject): Integer
      begin
        Result:= DistanceOf(pLeft.Bounds.Rect, pSide, TPoint.Zero) - DistanceOf(pRight.Bounds.Rect, pSide, TPoint.Zero);
        if Result = 0 then
          Result:= pLeft.Index - pRight.Index;
      end));
    var Area:= if pParent.Client.Known then pParent.Client.Rect.BottomRight else Point(pParent.Bounds.Rect.Width, pParent.Bounds.Rect.Height);
    var Sure: Boolean;
    var Place:= InsetOf(pParent, pSide, Sure);
    Result.AtLeast:= not Sure;
    Result.Sure:= True;
    Result.Whole:= Place;
    var Reached:= Sure; { is Whole the place of the next member? }
    var Gap:= False;
    for var Obj in Docked do
    begin
      var Size:= if pSide in STACKS_DOWN then Obj.Height else Obj.Width;
      if not (Size.Known and Obj.Bounds.Known) then
      begin
        Result.AtLeast:= True;
        Gap:= True;
        Reached:= False;
        Continue;
      end;
      var Member: TStackMember;
      Member.Obj:= Obj;
      Member.First:= Place + MarginOf(Obj, MARGIN_BEFORE[pSide]);
      var Stored:= DistanceOf(Obj.Bounds.Rect, pSide, Area);
      if Gap then
        Member.First:= Max(Member.First, Stored);
      Gap:= False;
      var Start:= if Reached then Result.Whole + MarginOf(Obj, MARGIN_BEFORE[pSide]) else Stored;
      Result.Sure:= Result.Sure and (not Result.AtLeast or (Start = Stored));
      Result.Whole:= Start + Size.Value + MarginOf(Obj, MARGIN_BEHIND[pSide]);
      Reached:= True;
      Member.Last:= Member.First + Size.Value;
      Place:= Member.Last + MarginOf(Obj, MARGIN_BEHIND[pSide]);
      Result.Members:= Result.Members + [Member];
      Result.Need:= Member.Last;
    end;
    Result.Sure:= Result.Sure and Reached;
  finally
    Docked.Free;
  end;
end;

{ Does a panel show something in the last pLost pixels, seen from the side of the stack? }
function ShowsAtEnd(const pPanel: TVisualObject; pSide: TStackSide; pLost: Integer): Boolean;
begin
  if pPanel.Facts.Role <> vrPanel then
    Exit(True);
  if not pPanel.Bounds.Known then
    Exit(False);
  Result:= False;
  var Size:= Point(pPanel.Width.Value, pPanel.Height.Value);
  for var Child in pPanel.Children do
  begin
    if (Child.Shown <> vsShown) or not Child.Bounds.Known or Child.Bounds.Rect.IsEmpty then
      Continue;
    var Behind:= DistanceOf(Child.Bounds.Rect, OPPOSITE[pSide], Size);
    if (Behind < pLost) and ShowsAtEnd(Child, pSide, pLost - Behind) then
      Exit(True);
  end;
end;

function TVisualStack.LosesContent(pAt, pLost: Integer): Boolean;
begin
  Result:= ShowsAtEnd(Members[pAt].Obj, Side, pLost);
end;

end.
