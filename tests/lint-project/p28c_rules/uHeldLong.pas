unit uHeldLong;

interface

uses
  System.SysUtils, System.Classes;

type
  IPainter = interface
    procedure Paint;
  end;
  TView = class
    FPainter: IPainter;
    procedure Show(pOwner: TComponent);
    procedure Attach(pOwner: TComponent);
  end;

implementation

procedure TView.Show(pOwner: TComponent);
var
  Painter: IPainter;
begin
  if Supports(pOwner, IPainter, Painter) then
    Painter.Paint;
end;

procedure TView.Attach(pOwner: TComponent);
begin
  Supports(pOwner, IPainter, FPainter); // HIT
end;

end.
