unit uR22CUse;

interface

procedure R22Run(pH: TObject; const pV: Variant);

implementation

uses
  uR22CTypes;

procedure R22Run(pH: TObject; const pV: Variant);
var
  H: TR22Holder;
  R: TR22Rec;
  S: string;
  N: Integer;
begin
  H:= TR22Holder(pH);
  H.Mid.Leaf.Touch;
  R.Mid.Leaf.Touch;
  H.MidAt.Leaf.Touch;
  H.MakeMid(1).Leaf.Touch;
  H.Mid.GetLeaf.Touch;
  H.Mid.GetLeaf().Touch;
  R22MakeHolder.Mid.Leaf.Touch;
  R22MakeHolder().Mid.Leaf.Touch;
  N:= S.Trimmed.Upper.Len;
  N:= R22Text(2).Upper.Len;
  N:= S.Part(1).Trimmed.Len;
  for var L in R22Leaves do
    L.Touch;
  var M:= H.Mid;
  M.Leaf.Touch;
  var T:= R22Text(1);
  N:= T.Len;
  var U:= S.Trimmed.Upper;
  N:= U.Len;
  var V:= S.Part(2).Trimmed;
  N:= V.Len;
  var W:= H.MakeMid(3).GetLeaf;
  W.Touch;
  S:= R22_LIMIT.Text;
  S:= N.Text;
  TR22Leaf.Create.Touch;
  var X:= R22MakeHolder.Mid;
  X.GetLeaf.Touch;
  if N > 0 then
    S:= S + R.Mid.Leaf.Name;
  H.Mid.Step(1).Step('a').Leaf.Touch;
  var C:= uR22CTypes.R22MakeHolder;
  C.Mid.Leaf.Touch;
  N:= Low(TR22Mode).Code;
  N:= High(TR22Mode).Code + N;
  N:= Copy(S, 1, 2).Trimmed.Len + N;
  var Y:= string(pV).Trimmed;
  N:= Y.Len + N;
  S:= H.Mid.Mixed(pV).Name + T + U + V;
  N:= Low(TR22Mode).Missing + N;
end;

end.
