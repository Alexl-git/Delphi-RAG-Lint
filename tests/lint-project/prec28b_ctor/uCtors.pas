unit uCtors;

interface

uses
  uLibBase, uBase, uNowhere;

type
  TAuthApi = class(TApi)
  private
    FId: Integer;
  public
    constructor Create(pId: Integer);
  end;
  TLocalBase = class(TAuthApi)
  end;
  TLocalChild = class(TLocalBase)
  public
    constructor Create;
  end;
  TPlainChild = class(TLibPlain)
  public
    constructor Create;
  end;
  TOnLib = class(TApiOnLib)
  public
    constructor Create;
  end;
  TOnAbstract = class(TAbstractCtor)
  public
    constructor Create(pId: Integer); override;
  end;
  TUnknownBase = class(TNowhere)
  public
    constructor Create;
  end;

implementation

constructor TAuthApi.Create(pId: Integer);
begin
  FId:= pId;
end;

constructor TLocalChild.Create; // HIT
begin
  Writeln('x');
end;

constructor TPlainChild.Create;
begin
  Writeln('x');
end;

constructor TOnLib.Create; // HIT
begin
  Writeln('x');
end;

constructor TOnAbstract.Create(pId: Integer);
begin
  Writeln(pId);
end;

constructor TUnknownBase.Create; // HIT
begin
  Writeln('x');
end;

end.