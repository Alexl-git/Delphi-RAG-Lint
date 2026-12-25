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
  TLibHook = class
  public
    procedure BeforeDestruction; override;
  end;

implementation

constructor TLibWithCtor.Create;
begin
  inherited Create;
  Writeln('ready');
end;

end.