unit Ns.AsBase;

interface

type
  TBase = class
  end;

  TSplit = class
  end;

  TOuter = class
  public type
    TInner = class
    end;
    TRenamed = TBase;
  end;

  TOuterImpl = class(TOuter)
  public type
    TInner = TOuter.TInner;
  end;

implementation

type
  THidden = class
  end;

end.