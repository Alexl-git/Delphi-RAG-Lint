unit uPaintPixels;

interface

uses
  Winapi.Windows, Vcl.Graphics, Vcl.Controls;

type
  TBar = class(TCustomControl)
  private
    FCanvas: TCanvas;
  protected
    procedure Paint; virtual;
  end;

implementation

procedure TBar.Paint;
begin
  FCanvas.LineTo(Width - 2, Height - 1);
  FCanvas.LineTo(Width - 24, Height - 1); // HIT
end;

end.
