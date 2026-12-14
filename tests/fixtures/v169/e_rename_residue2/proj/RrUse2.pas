unit RrUse2;

interface

uses System.Generics.Collections, LibBox, RrTypes2;

procedure Probe;

implementation

procedure Probe;
var
  L: TList<TItem>;
  P: TPair<string, TItem>;
  PL: TList<TPair<string, TItem>>;
  D: TDictionary<string, TItem>;
  FL: TFooList;
  BX: TBoxItem;
  LB: TLibBox<TItem>;
  MB: TMyBox<Integer>;
  It: TItem;
  S: string;
  N: Integer;
begin
  N := L.ToArray[0].X;
  N := L.List[0].X;
  N := P.Value.X;
  for var E in L do N := E.X;
  for var Q in PL do N := Q.Value.X;
  for var Q2 in D do N := Q2.Value.X;
  N := FL.Items[0].X;
  N := FL.First.X;
  N := FL[0].X;
  N := BX.Get.X;
  N := LB.Get(1).X;
  N := LB.Pick.X;
  N := LB.Peek(1).X;
  N := LB.Peek(S).X;
  N := LB.Find<TItem>.X;
  N := MB.Cast<TItem>.X;
  N := MB.Make(It).X;
  N := LB.Echo(It).X;
  N := LB.Peek(It).X;
end;

end.
