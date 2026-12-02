unit uT6Use;

interface

uses
  uT6Types;

procedure UseElems(L: TGList<TFoo>; M: TGList<TBar>; V: Variant; i: Integer);

implementation

procedure UseElems(L: TGList<TFoo>; M: TGList<TBar>; V: Variant; i: Integer);
var
  F: TFoo;
  n: Integer;
begin
  n := L[i].X;
  n := M[i].X;
  n := V[i].X;
  F := L[i];
  n := F.X;
end;

end.