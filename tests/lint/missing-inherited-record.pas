unit MissingInheritedRecord;

interface

type
  TPt = record
    X: Integer;
    constructor Create(AX: Integer);
  end;
  TBox<T> = record
    V: T;
    constructor Create(const AV: T);
  end;
  TOuter = class(TPersistent)
  type
    TInner = record
      A: Integer;
      constructor Create(AA: Integer);
    end;
  public
    constructor Create;
  end;
  TPtHelper = record helper for TPt
    constructor CreateZero(Dummy: Integer);
  end;

implementation

constructor TPt.Create(AX: Integer);
begin
  X:= AX;
end;

constructor TBox<T>.Create(const AV: T);
begin
  V:= AV;
end;

constructor TOuter.TInner.Create(AA: Integer);
begin
  A:= AA;
end;

constructor TPtHelper.CreateZero(Dummy: Integer);
begin
  Self.X:= Dummy;
end;

constructor TOuter.Create;
begin
  WriteLn('no inherited');
end;

end.