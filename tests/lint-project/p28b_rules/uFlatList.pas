unit uFlatList;

interface

type
  TBox = record
    Left, Top, Right, Bottom, Color, Kind: Integer;
  end;

function SameBox(const pA, pB: TBox): Boolean;
function MixedTest(const pA: TBox; pOn: Boolean): Boolean;

implementation

function SameBox(const pA, pB: TBox): Boolean;
begin
  Result := (pA.Left = pB.Left) and (pA.Top = pB.Top) and (pA.Right = pB.Right) and (pA.Bottom = pB.Bottom)
    and (pA.Color = pB.Color) and (pA.Kind = pB.Kind);
end;

function MixedTest(const pA: TBox; pOn: Boolean): Boolean;
begin
  Result := (pA.Left = 1) and pOn or (pA.Top > 2) and (pA.Right < 7) or not pOn and (pA.Kind <> 9); // HIT
end;

end.
