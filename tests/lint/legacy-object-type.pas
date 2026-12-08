unit LegacyObjectType;

interface

type
  TOld = object  // HIT
    X: Integer;
  end;

  TNew = record  // MISS
    X: Integer;
  end;

  TNotify = procedure(Sender: TObject) of object;  // MISS
  TFunc = function: Integer of object;  // MISS

implementation

end.