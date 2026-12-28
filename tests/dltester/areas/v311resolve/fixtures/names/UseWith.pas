unit UseWith;
interface
uses Lib.Paint;
type
  TArrow = class(TLibPaint)
  public
    procedure Paint(pWide: Integer);
    procedure Hide(Brush: TObject);
  end;
implementation
procedure TArrow.Paint(pWide: Integer);
var
  At: Integer;
begin
  At:= 1;
  with Brush do
  begin
    Wide:= pWide;
    Mark(At);
    Paint(Wide);
  end;
end;
procedure TArrow.Hide(Brush: TObject);
var
  Wide: Integer;
begin
  Wide:= 1;
  with Brush do
    Paint(Wide);
end;
end.
