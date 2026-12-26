unit uBase;

interface

uses
  uLibBase;

type
  TApi = class abstract(TLibPlainChild)
  protected
    function Name: string; virtual; abstract;
  end;
  TApiOnLib = class(TLibCtorChild)
  end;
  TWithDtor = class
  public
    destructor Destroy; override;
  end;
  TAbstractCtor = class
  public
    constructor Create(pId: Integer); virtual; abstract;
  end;

implementation

destructor TWithDtor.Destroy;
begin
  Writeln('x');
end;

end.