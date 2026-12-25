unit uLibBase;

interface

type
  TLibPlain = class(TObject)
  public
    procedure Run; virtual; abstract;
  end;
  TLibPlainChild = class(TLibPlain)
  end;
  TLibWithCtor = class
  public
    constructor Create;
  end;
  TLibCtorChild = class(TLibWithCtor)
  end;

implementation

constructor TLibWithCtor.Create;
begin
  inherited Create;
end;

end.