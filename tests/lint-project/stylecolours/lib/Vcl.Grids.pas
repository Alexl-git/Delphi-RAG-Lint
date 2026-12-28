unit Vcl.Grids;

interface

uses
  Vcl.Controls;

type
  TGridDrawingStyle = (gdsClassic, gdsThemed, gdsGradient);
  TStringGrid = class(TCustomControl)
  published
    property Color;
    property DrawingStyle: TGridDrawingStyle read FDrawingStyle write FDrawingStyle default gdsThemed;
    property Font;
  end;

implementation

end.
