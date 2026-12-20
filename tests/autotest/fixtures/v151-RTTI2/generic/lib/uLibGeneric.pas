unit uLibGeneric;

{ Stand-in library unit of DLTester DLT.T4e9.Rtti2Generic: generic types only the library index knows. }

interface

type
  TLibPair<K, V> = record
    Key  : K;
    Value: V;
  end;

  TLibBag<T> = class(TObject)
  private
    FItem: T;
  public
    property Item: T read FItem write FItem;
  end;

implementation

end.
