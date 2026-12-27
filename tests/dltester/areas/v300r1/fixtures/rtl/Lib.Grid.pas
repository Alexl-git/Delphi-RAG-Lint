unit Lib.Grid;
interface
type
  TLibFont = class
  public
    procedure Assign(ASource: TLibFont);
  end;
  TLibGrid = class
  private
    FCount: Integer;
    FFont: TLibFont;
  protected
    procedure Refresh;
    property ColCount: Integer read FCount write FCount;
    property Loose: Integer read FCount write FCount;
    property Font: TLibFont read FFont write FFont;
  end;
implementation
procedure TLibFont.Assign(ASource: TLibFont);
begin
end;
procedure TLibGrid.Refresh;
begin
end;
end.
