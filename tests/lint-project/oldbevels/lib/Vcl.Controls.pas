unit Vcl.Controls;

interface

uses
  System.Classes;

type
  TBevelCut = (bvNone, bvLowered, bvRaised, bvSpace);
  TBevelEdge = (beLeft, beTop, beRight, beBottom);
  TBevelEdges = set of TBevelEdge;
  TBevelKind = (bkNone, bkTile, bkSoft, bkFlat);

  TControl = class(TComponent)
  published
    property Left: Integer read FLeft write FLeft;
  end;

  TWinControl = class(TControl)
  protected
    procedure Paint; virtual;
    property BevelEdges: TBevelEdges read FBevelEdges write FBevelEdges default [beLeft, beTop, beRight, beBottom];
    property BevelInner: TBevelCut index 0 read FBevelInner write FBevelInner default bvRaised;
    property BevelOuter: TBevelCut index 1 read FBevelOuter write FBevelOuter default bvLowered;
    property BevelKind: TBevelKind read FBevelKind write FBevelKind default bkNone;
  public
    constructor Create(AOwner: TComponent); override;
  end;

implementation

constructor TWinControl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBevelInner := bvRaised;
  FBevelOuter := bvLowered;
end;

procedure TWinControl.Paint;
begin
end;

end.
