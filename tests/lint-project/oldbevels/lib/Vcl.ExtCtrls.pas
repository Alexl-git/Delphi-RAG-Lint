unit Vcl.ExtCtrls;

interface

uses
  System.Classes, Vcl.Controls;

type
  TPanelBevel = TBevelCut;
  TBevelShape = (bsBox, bsFrame, bsTopLine, bsSpacer);

  TBevel = class(TControl)
  published
    property Shape: TBevelShape read FShape write FShape default bsBox;
  end;

  TCustomPanel = class(TWinControl)
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    property BevelInner: TPanelBevel read FBevelInner write FBevelInner default bvNone;
    property BevelOuter: TPanelBevel read FBevelOuter write FBevelOuter default bvRaised;
  end;

  TPanel = class(TCustomPanel)
  published
    property BevelEdges;
    property BevelInner;
    property BevelKind;
    property BevelOuter;
  end;

  TControlBar = class(TWinControl)
  public
    constructor Create(AOwner: TComponent); override;
  published
    property BevelEdges;
    property BevelInner;
    property BevelOuter;
    property BevelKind default bkTile;
  end;

  TMemo = class(TWinControl)
  published
    property BevelEdges;
    property BevelInner;
    property BevelKind;
    property BevelOuter;
  end;

implementation

constructor TCustomPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvRaised;
end;

procedure TCustomPanel.Paint;
begin
  Frame3D(Canvas, BevelOuter);
end;

constructor TControlBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelKind := bkTile;
end;

end.
