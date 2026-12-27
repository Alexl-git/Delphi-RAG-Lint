unit UseGrid;
interface
uses
  Lib.Grid, Vals;
type
  TBase = class(TLibGrid)
  end;
  TGrid = class(TBase)
  public
    procedure Go(AFont: TLibFont);
    property Font;
  end;
  TPlain = class
  public
    procedure Go;
  end;
implementation
procedure TGrid.Go(AFont: TLibFont);
begin
  ColCount:= 7;
  if ColCount > 1 then
    if Loose = 3 then
      Refresh;
end;
procedure TPlain.Go;
begin
  if ColCount > 1 then
    Refresh;
end;
procedure Run(A: TGrid; F: TLibFont);
begin
  A.Font.Assign(F);
end;
end.
