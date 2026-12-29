unit uPaint;

interface

uses
  uGeo;

type
  TBox = class(TControlBase)
  public
    procedure PaintTip(ADC: Integer; const APoints: array of TPoint);
  end;

procedure Polygon(ADC: Integer; const APoints: array of TPoint; ACount: Integer);
procedure MoveTo(X, Y: Integer);
procedure Local(const AMedia: IMedia; const APlace: TPoint);

implementation

procedure Polygon(ADC: Integer; const APoints: array of TPoint; ACount: Integer);
begin
end;

procedure MoveTo(X, Y: Integer);
begin
end;

procedure TBox.PaintTip(ADC: Integer; const APoints: array of TPoint);
begin
  Polygon(ADC, APoints, 4); // OK component-fixed-pixels
  MoveTo(24, Height); // HIT component-fixed-pixels
end;

procedure Local(const AMedia: IMedia; const APlace: TPoint);
var
  FPS: Integer; // OK local-field-prefix
  FX1: Integer; // OK local-field-prefix
  FID: Integer; // HIT local-field-prefix
  FName: string; // HIT local-field-prefix
  pMedia: IMedia; // OK local-field-prefix
  pSpot: TPoint; // OK local-field-prefix
  pCount: Integer; // HIT local-field-prefix
begin
  FPS:= 1;
  FX1:= FPS;
  FID:= FX1;
  FName:= 'a';
  pMedia:= AMedia;
  pMedia.Play;
  pSpot:= APlace;
  pCount:= pSpot.X + FID + Length(FName);
  Polygon(pCount, [pSpot], 1);
end;

end.