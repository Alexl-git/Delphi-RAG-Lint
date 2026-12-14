unit RrUse;

interface

uses System.Generics.Collections, Spring.Collections, LibGen, RrDupA, RrDupB, RrTypes;

procedure Probe(pO: TLibOwner);

implementation

procedure Probe(pO: TLibOwner);
var
  L: TList<TItem>;
  SL: IList<TItem>;
  IOL: TItemObjList;
  CO: TColl;
  ML: TMyItemList;
  LL: TLibList<TItem>;
  IL: TItemList;
  DA: array of TDup;
  DQ: array of RrDupA.TDup;
  N: Integer;
  S: string;
begin
  N := L[0].X;
  N := SL[0].X;
  N := IOL[0].X;
  N := CO[0].X;
  N := CO.Items[0].X;
  S := pO.Components[0].Name;
  N := DA[0].X;
  N := DQ[0].X;
  N := L.Items[0].X;
  N := SL.Items[0].X;
  N := ML[0].X;
  N := LL[0].X;
  N := IL[0].X;
  N := L.First.X;
end;

end.
