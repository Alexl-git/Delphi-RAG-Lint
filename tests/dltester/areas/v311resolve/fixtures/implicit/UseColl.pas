unit UseColl;
interface
uses Coll;
type
  TOwn = class(TObject)
    FList: TArray<Integer>;
    FGuid: TGUID;
    FProbe: TProbe;
    FIndexed: TIndexed<TOwn, Integer>;
    FBare: TIndexed;
    FComparer: TComparer<Integer {one, two}>;
    FPair: TPair<Integer, TObject>;
    FMissing: TNowhere;
    FFar: TFarType;
  end;
implementation
procedure Go(const pValues: TArray<Integer>);
begin
  TArray.Sort<Integer>(pValues);
end;
end.
