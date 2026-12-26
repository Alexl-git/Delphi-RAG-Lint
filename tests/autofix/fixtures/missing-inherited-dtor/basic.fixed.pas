unit basic;

interface

type
  TBase = class
  private
    FOpen: Boolean;
  public
    destructor Destroy; override;
  end;

  TFoo = class(TBase)
  private
    FCount: Integer;
  public
    destructor Destroy; override;
  end;

implementation

destructor TBase.Destroy;
begin
  FOpen := False;
  inherited Destroy;
end;

destructor TFoo.Destroy;
begin
  FCount := 0;
  inherited;
end;

end.
