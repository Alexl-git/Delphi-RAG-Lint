unit UserU;
interface
uses Alias, Plain, Mid;
procedure Go;
implementation
type TMine = class function R: TBox; property P: TBox read R; end;
function TMine.R: TBox; begin end;
procedure Go;
var L: TBox; H: THold; M: TMine; P: PBox; LA: array[0..1] of TBox;
begin
  H:= THold.Create; M:= TMine.Create; P:= @L;
  L.Show('local');
  H.FField.Show('field of mid');
  H.Prop.Show('prop of mid');
  H.Got.Show('got of mid');
  H.GetIt.Show('method of mid');
  H.Idx[1].Show('index prop of mid');
  Func.Show('func of mid');
  GBox.Show('var of mid');
  M.R.Show('own method');
  M.P.Show('own prop');
  P^.Show('pointer');
  TBox(L).Show('cast');
  TBox.Make(1);
  LA[0].Show('local array');
  GArr[0].Show('array of mid');
  SetLength(GDyn, 1); GDyn[0].Show('dyn of mid');
  GRec.B.Show('field of record var of mid');
  GPtr:= @L; GPtr^.Show('pointer of mid'); GPtr.Show('pointer of mid, no hat');
  (GBox).Show('brackets');
  with H.Prop do Show('with prop');
end;
end.
