unit Cover;

interface

uses
  Cells;

type
  TCell = Cells.TCell;
  TCellHelper = record helper for TCell
    procedure Show;
  end;

procedure Draw(const ACell: TCell);

implementation

procedure TCellHelper.Show;
begin
end;

procedure Draw(const ACell: TCell);
begin
  ACell.Show;
end;

end.
