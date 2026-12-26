program TProg;
{$APPTYPE CONSOLE}
uses GTwin, GTwinSub, EHeapX, EAlias, EUse, EWrapUse;
begin
  TBox.Create.Put;
  TBox<Integer>.Create.Put;
  TBox<Integer, TObject>.Create.Put;
  TOut.TIn.Create.Go;
  TOut<Integer>.TIn.Create.Go;
  TSub.Create.Put2;
  TSub<Integer>.Create.Put2;
  Run;
  RunWrap;
end.
