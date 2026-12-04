unit CtorUnit;

{ v165 EXT-CTOR fixture: an attributed routine keeps its kind (constructor,
  class routine); overloaded implementations bind by parameter list. }

interface

type
  InjectAttribute = class(TCustomAttribute)
  end;

  TPick = class(TObject)
    /// <summary>Picked by the container.</summary>
    [Inject]
    constructor Create(const pA: Integer); overload;
    constructor Create(const pA: Integer; const pB: string); overload;
  end;

  TGreedy = class(TObject)
    constructor Create; overload;
    constructor Create(const pB: string); overload;
  end;

  TPlain = class(TObject)
    constructor Create(const pA: Integer);
    [Inject]
    procedure Setup(const pA: Integer);
    procedure Run(const pA: Integer); overload;
    procedure Run(const pB: string); overload;
    procedure Go; overload;
    procedure Go(const pA: Integer); overload;
  end;

  TSolo = class(TObject)
    [Inject]
    constructor Make(const pA: Integer);
    [Inject]
    class function Build: TSolo;
    [Inject]
    class constructor Boot;
  end;

implementation

constructor TPick.Create(const pA: Integer; const pB: string);
begin
  inherited Create;
end;

constructor TPick.Create(const pA: Integer);
begin
  inherited Create;
end;

constructor TGreedy.Create;
begin
  inherited Create;
end;

constructor TGreedy.Create(const pB: string);
begin
  inherited Create;
end;

constructor TPlain.Create(const pA: Integer);
begin
  inherited Create;
end;

procedure TPlain.Setup(const pA: Integer);
begin
end;

procedure TPlain.Run(const pB: string);
begin
end;

procedure TPlain.Run(const pA: Integer);
begin
end;

constructor TSolo.Make(const pA: Integer);
begin
  inherited Create;
end;

class function TSolo.Build: TSolo;
begin
  Result:= TSolo.Make(0);
end;

class constructor TSolo.Boot;
begin
end;

procedure TPlain.Go;
begin
end;

procedure TPlain.Go(const pA: Integer);
begin
end;

end.
