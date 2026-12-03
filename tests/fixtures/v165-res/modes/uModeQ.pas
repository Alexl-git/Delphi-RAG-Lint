unit uModeQ;

interface

type
  TBox = class
  private
    function GetCell(I: Integer): Integer;
    procedure SetCell(I: Integer; V: Integer);
  public
    Count: Integer;
    Slots: array [0 .. 3] of Integer;
    property Cells[I: Integer]: Integer read GetCell write SetCell;
  end;

procedure UseQ(B: TBox);

implementation

function TBox.GetCell(I: Integer): Integer;
begin
  Result := I;
end;

procedure TBox.SetCell(I: Integer; V: Integer);
begin
end;

procedure UseQ(B: TBox);
var
  P: PInteger;
begin
  B.Slots[0] := 1;
  P := @B.Count;
  B.Cells[1] := 2;
  if B.Count > 0 then
    B.Count := 0;
  P := @B.Slots;
  if B.Slots[1] > 0 then
    Writeln(P^);
end;

end.