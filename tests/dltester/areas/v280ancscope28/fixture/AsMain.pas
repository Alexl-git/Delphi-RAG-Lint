unit AsMain;

interface

uses
  Vcl.Forms, Vcl.StdCtrls, AsBase, AsAlias;

type
  TMainForm = class(TForm)
  end;

  TButton = class(Vcl.StdCtrls.TButton)
  end;

  TFlatButton = class(TButton)
  end;

  TShortName = class(TBase)
  end;

  TQualified = class(Ns.AsBase.TBase)
  end;

  TWrongUnit = class(Vcl.Forms.TBase)
  end;

  TNestedUse = class(TOuter.TInner)
  end;

  TByAlias = class(TWidget)
  end;

  TOneOfTwo = class(TSplit)
  end;

  THiddenUse = class(THidden)
  end;

  TTooEarly = class(TNear)
  end;

  TOwnBase = class
  end;

  TOwn = class(TOwnBase)
  end;

  TAdapter = class
  public type
    TInner = class(TOuter.TInner)
    end;
  end;

  TOtherAdapter = class
  public type
    TInner = class
    end;
    TRenamed = class
    end;
  end;

  TThirdAdapter = class
  public type
    TRenamedToo = class(TOuter.TRenamed)
    end;
    TInner = class(TOuterImpl.TInner)
    end;
  end;

  TOneLine = class end;

  TFromOneLine = class(TOneLine)
  end;

implementation

uses
  AsStrange;

type
  TLateEnough = class(TNear)
  end;

end.