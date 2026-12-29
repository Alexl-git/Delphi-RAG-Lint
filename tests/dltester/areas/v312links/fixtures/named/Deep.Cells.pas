unit Deep.Cells;

interface

type
  TCell = record
    procedure Show(AWide: Boolean = False);
    function Copied: TCell;
  end;

implementation

procedure TCell.Show(AWide: Boolean);
begin
end;

function TCell.Copied: TCell;
begin
  Result.Show;
end;

end.
