unit uGauge;

interface

uses
  System.Classes, Vcl.Controls, Vcl.ExtCtrls, Vcl.Graphics, Winapi.Messages;

type
  TGauge = class(TGraphicControl)
  private
    FValue: Integer;
    procedure SetValue(AValue: Integer);
  protected
    procedure Paint; override;
  public
    property Value: Integer read FValue write SetValue;
  end;

  TWideGauge = class(TGauge)
  protected
    procedure Paint; override;
  end;

  TWinGauge = class(TWinControl)
  private
    procedure WMPaint(var AMsg: TWMPaint); message WM_PAINT;
  public
    procedure Mark;
  end;

  TLazyGauge = class(TGraphicControl)
  protected
    procedure Paint; override;
  public
    procedure Invalidate; override;
    procedure Mark;
  end;

  TDial = class(TGraphicControl)
  end;

  TNeedle = class(TDial)
  protected
    procedure Paint; override;
  end;

  TPlate = class(TPaintBox)
  public
    procedure Mark;
  end;

  { no control: Update and Paint are its own words }
  TLedger = class(TObject)
  public
    procedure Paint;
    procedure Mark;
  end;

implementation

procedure TGauge.SetValue(AValue: Integer);
begin
  FValue:= AValue;
  Invalidate;
end;

procedure TGauge.Paint;
begin
  Canvas.Rectangle(0, 0, FValue, Height);
end;

procedure TWideGauge.Paint;
begin
  inherited;
end;

procedure TWinGauge.WMPaint(var AMsg: TWMPaint);
begin
end;

procedure TWinGauge.Mark;
begin
  Invalidate;
end;

procedure TLazyGauge.Paint;
begin
end;

procedure TLazyGauge.Invalidate;
begin
  if Visible then inherited;
end;

procedure TLazyGauge.Mark;
begin
  Invalidate;
end;

procedure TNeedle.Paint;
begin
end;

procedure TPlate.Mark;
begin
  Invalidate;
end;

procedure TLedger.Paint;
begin
end;

procedure TLedger.Mark;
begin
  Refresh;
end;

end.
