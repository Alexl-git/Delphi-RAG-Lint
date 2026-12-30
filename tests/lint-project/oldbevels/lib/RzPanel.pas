unit RzPanel;

interface

uses
  System.Classes, Vcl.Controls, Vcl.ExtCtrls;

type
  TFrameStyleEx = (fsNone, fsFlat, fsGroove, fsRaised);

  TRzCustomPanel = class(TCustomPanel)
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    property BorderInner: TFrameStyleEx read FBorderInner write FBorderInner default fsNone;
    property BorderOuter: TFrameStyleEx read FBorderOuter write FBorderOuter default fsRaised;
  end;

  TRzPanel = class(TRzCustomPanel)
  published
    property BorderInner;
    property BorderOuter;
  end;

implementation

constructor TRzCustomPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBorderOuter := fsRaised;
end;

procedure TRzCustomPanel.Paint;
begin
  DrawBorder;
end;

end.
