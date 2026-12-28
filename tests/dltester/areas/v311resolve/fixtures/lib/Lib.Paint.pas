unit Lib.Paint;
interface
type
  TLibBrush = class
  private
    FWide: Integer;
  public
    procedure Mark(pAt: Integer);
    property Wide: Integer read FWide write FWide;
  end;
  TLibPaint = class
  private
    FBrush: TLibBrush;
  protected
    property Brush: TLibBrush read FBrush;
  end;
implementation
procedure TLibBrush.Mark(pAt: Integer);
begin
end;
end.
