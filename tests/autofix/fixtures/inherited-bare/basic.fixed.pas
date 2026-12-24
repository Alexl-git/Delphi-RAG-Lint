unit basic;

interface

type
  TBase = class
  public
    constructor Create;
    destructor Destroy; override;
    procedure Run(const A: Integer; var B: string; C: Integer = 3); virtual;
    procedure Pair(X, Y: Integer); virtual;
  end;

  TFoo = class(TBase)
  public
    constructor Create;
    destructor Destroy; override;
    procedure Run(const A: Integer; var B: string; C: Integer = 3); override;
    procedure Pair(X, Y: Integer); override;
  end;

  { the call is reported and fixed in a nested class; TFoo's own bare calls are the normal form and stay }
  TOuter = class
  type
    TInner = class(TBase)
    public
      procedure Run(const A: Integer; var B: string; C: Integer = 3); override;
    end;
  end;

implementation

constructor TBase.Create;
begin
  inherited;
end;

destructor TBase.Destroy;
begin
  inherited;
end;

procedure TBase.Run(const A: Integer; var B: string; C: Integer);
begin
  B := 'x';
end;

procedure TBase.Pair(X, Y: Integer);
begin
  X := Y;
end;

constructor TFoo.Create;
begin
  inherited;
end;

destructor TFoo.Destroy;
begin
  inherited;
end;

procedure TFoo.Run(const A: Integer; var B: string; C: Integer);
begin
  inherited;
end;

procedure TFoo.Pair(X, Y: Integer);
begin
  inherited;
end;

procedure TOuter.TInner.Run(const A: Integer; var B: string; C: Integer);
begin
  inherited Run(A, B, C);
end;

end.
