unit Vcl.ExtCtrls;

interface

uses
  Vcl.Controls;

type
  TCustomPanel = class(TCustomControl)
  protected
    property BevelInner: TBevelCut read FInner write FInner default bvNone;
    property BevelOuter: TBevelCut read FOuter write FOuter default bvRaised;
    property BevelWidth: Integer read FBevel write FBevel default 1;
    property BorderWidth: Integer read FBorder write FBorder default 0;
    property BorderStyle: TBorderStyle read FStyle write FStyle default bsNone;
  end;
  TPanel = class(TCustomPanel)
  published
    property BevelInner;
    property BevelOuter;
    property BevelWidth;
    property BorderWidth;
    property BorderStyle;
    property Caption;
    property Font;
  end;
  TCustomFlowPanel = class(TCustomPanel)
  end;
  TFlowPanel = class(TCustomFlowPanel)
  published
    property BevelInner;
    property BevelOuter;
    property BevelWidth;
    property BorderWidth;
    property BorderStyle;
    property Font;
  end;

implementation

end.
