unit CapImpls;

{ Fixture v165 D3a: the implementing classes and their constructor / [Inject]
  dependencies. Which registrations are singletons is decided in CapConfig. }

interface

uses
  CapIntf;

type
  TLoggerImpl = class(TInterfacedObject, ILogger)
  end;

  TDbConnImpl = class(TInterfacedObject, IDbConn)
  end;

  TAuditImpl = class(TInterfacedObject, IAudit)
  end;

  TClockImpl = class(TInterfacedObject, IClock)
  end;

  TPooledBufImpl = class(TInterfacedObject, IPooledBuf)
  end;

  TMixedImpl = class(TInterfacedObject, IMixed)
  end;

  { singleton, constructor takes a transient: captive }
  TCacheSvc = class(TInterfacedObject, ICacheSvc)
    constructor Create(const ALog: ILogger);
  end;

  { singleton, constructor takes a singleton-per-thread: captured across threads }
  THub = class(TInterfacedObject, IHub)
    constructor Create(const AConn: IDbConn; const AClock: IClock);
  end;

  { singleton, an [Inject] field of a transient: captive }
  TAuditSvc = class(TInterfacedObject, IAuditSvc)
  private
    [Inject]
    FAudit: IAudit;
  end;

  { singleton, no constructor of its own: the inherited one takes a transient }
  TDerivedBase = class(TInterfacedObject)
    constructor Create(ALog: ILogger);
  end;

  TDerivedSvc = class(TDerivedBase, IDerivedSvc)
  end;

  { singleton depending on a singleton only: same lifetime, silent }
  TClockUser = class(TInterfacedObject, IClockUser)
    constructor Create(const AClock: IClock);
  end;

  { singleton taking factories / lazy wrappers of a transient: silent }
  TFactoryUser = class(TInterfacedObject, IFactoryUser)
    constructor Create(const AMake: TFunc<ILogger>; const ALazy: Lazy<ILogger>; const AL2: ILazy<ILogger>; const AUnreg: IUnreg);
  end;

  { singleton whose [Inject] constructor takes the singleton only: Spring4D never calls the greedier one }
  TPickSvc = class(TInterfacedObject, IPickSvc)
    [Inject]
    constructor Create(const AClock: IClock); overload;
    constructor Create(const AClock: IClock; const ALog: ILogger); overload;
  end;

  { singleton with two constructors, no [Inject]: Spring4D takes the greediest, which captures }
  TGreedySvc = class(TInterfacedObject, IGreedySvc)
    constructor Create; overload;
    constructor Create(const ALog: ILogger); overload;
  end;

  { singleton with a transient-typed field that is NOT injected: silent }
  TPlainField = class(TInterfacedObject, IPlainField)
  private
    FLog: ILogger;
  end;

  { singleton over a pooled and a mixed-lifetime interface: out of scope, silent }
  TPoolUser = class(TInterfacedObject, IPoolUser)
    constructor Create(const ABuf: IPooledBuf);
  end;

  TMixedUser = class(TInterfacedObject, IMixedUser)
    constructor Create(const AMixed: IMixed);
  end;

  { transient and per-thread captors: never captive under this rule }
  TWorker = class(TInterfacedObject, IWorker)
    constructor Create(const ALog: ILogger; const AConn: IDbConn);
  end;

  TPerThreadUser = class(TInterfacedObject, IPerThreadUser)
    constructor Create(const ALog: ILogger);
  end;

implementation

constructor TCacheSvc.Create(const ALog: ILogger);
begin
  inherited Create;
end;

constructor THub.Create(const AConn: IDbConn; const AClock: IClock);
begin
  inherited Create;
end;

constructor TDerivedBase.Create(ALog: ILogger);
begin
  inherited Create;
end;

constructor TClockUser.Create(const AClock: IClock);
begin
  inherited Create;
end;

constructor TFactoryUser.Create(const AMake: TFunc<ILogger>; const ALazy: Lazy<ILogger>; const AL2: ILazy<ILogger>; const AUnreg: IUnreg);
begin
  inherited Create;
end;

constructor TPickSvc.Create(const AClock: IClock);
begin
  inherited Create;
end;

constructor TPickSvc.Create(const AClock: IClock; const ALog: ILogger);
begin
  inherited Create;
end;

constructor TGreedySvc.Create;
begin
  inherited Create;
end;

constructor TGreedySvc.Create(const ALog: ILogger);
begin
  inherited Create;
end;

constructor TPoolUser.Create(const ABuf: IPooledBuf);
begin
  inherited Create;
end;

constructor TMixedUser.Create(const AMixed: IMixed);
begin
  inherited Create;
end;

constructor TWorker.Create(const ALog: ILogger; const AConn: IDbConn);
begin
  inherited Create;
end;

constructor TPerThreadUser.Create(const ALog: ILogger);
begin
  inherited Create;
end;

end.