unit uPanels;

{ Panels of the project: what their classes say about the border. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.ExtCtrls, RzPanel, uNotIndexed;

const
  LOUD_BEVEL = TBevelCut.bvRaised;
  NO_FRAME = TFrameStyleEx.fsNone;

type
  { the clause names a constant, and that a value with its type }
  TNamedPanel = class(TPanel)
  published
    property BevelOuter default LOUD_BEVEL;
  end;

  { raised again; uHeader has a number of that name }
  TLoudPanel = class(TFlatPanel)
  public
    constructor Create(AOwner: TComponent); override;
  published
    property BevelOuter default bvRaised;
  end;

  TNamedFrame = class(TRzPanel)
  published
    property BorderInner default NO_FRAME;
  end;
  { raised like its ancestor }
  TPlainPanel = class(TPanel)
  public
    constructor Create(AOwner: TComponent); override;
  end;

  { another default, in the clause and in the constructor }
  TFlatPanel = class(TPanel)
  public
    constructor Create(AOwner: TComponent); override;
  published
    property BevelOuter default bvNone;
  end;

  { two steps away from the clause }
  TFlatterPanel = class(TFlatPanel)
  end;

  { the constructor disagrees with the clause of the ancestor }
  TSilentPanel = class(TPanel)
  public
    constructor Create(AOwner: TComponent); override;
  end;

  { paints itself }
  TPaintedPanel = class(TPanel)
  protected
    procedure Paint; override;
  end;

  { paints more than its ancestor }
  TFramedPanel = class(TPanel)
  protected
    procedure Paint; override;
  end;

  { its ancestor is in no index }
  TGhostPanel = class(TNotIndexedPanel)
  published
    property BevelOuter default bvRaised;
  end;

  TOwnBevel = class(TBevel)
  end;

implementation

constructor TPlainPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  { BevelOuter := bvNone; }
  Other.BevelOuter := bvNone;
end;

constructor TFlatPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
end;

constructor TLoudPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvRaised;
end;

constructor TSilentPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
end;

procedure TPaintedPanel.Paint;
begin
  Canvas.FillRect(ClientRect);
end;

procedure TFramedPanel.Paint;
begin
  inherited;
  Canvas.TextOut(0, 0, Caption);
end;

end.
