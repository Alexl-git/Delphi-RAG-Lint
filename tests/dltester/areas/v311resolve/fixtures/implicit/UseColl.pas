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
type
  TToText = procedure(pN: Integer);
  TWords = class
    const Create = 1;
    var FUnit: Integer;
    var ToString: TToText;
    property UnitName: Integer read FUnit;
  end;
  TMoreWords = class(TWords)
  end;
procedure Go(const pValues: TArray<Integer>);
begin
  TArray.Sort<Integer>(pValues);
end;
procedure Own(pWords: TMoreWords);
begin
  Go(pWords.UnitName);
  Go(TWords.Create);
  pWords.ToString(1);
  pWords.Free;
end;
end.
