unit CapConfig;

{ Fixture v165 D3a: the container configuration, called from the program body. }

interface

procedure RegisterCaptive;

implementation

uses
  CapIntf, CapImpls;

procedure RegisterCaptive;
begin
  GlobalContainer.RegisterType<TLoggerImpl>.Implements<ILogger>;
  GlobalContainer.RegisterType<TDbConnImpl>.Implements<IDbConn>.AsSingletonPerThread;
  GlobalContainer.RegisterType<TAuditImpl>.Implements<IAudit>.AsTransient;
  GlobalContainer.RegisterType<TClockImpl>.Implements<IClock>.AsSingleton;
  GlobalContainer.RegisterType<TPooledBufImpl>.Implements<IPooledBuf>.AsPooled(2, 4);
  GlobalContainer.RegisterType<TMixedImpl>.Implements<IMixed>;
  GlobalContainer.RegisterType<TMixedImpl>.Implements<IMixed>('shared').AsSingleton;

  GlobalContainer.RegisterType<TCacheSvc>.Implements<ICacheSvc>.AsSingleton;  // FIRE di-captive-dependency
  GlobalContainer.RegisterType<THub>.Implements<IHub>.AsSingleton;  // FIRE di-captive-dependency
  GlobalContainer.RegisterType<TAuditSvc>.Implements<IAuditSvc>.AsSingleton;  // FIRE di-captive-dependency
  GlobalContainer.RegisterType<TDerivedSvc>.Implements<IDerivedSvc>.AsSingleton;  // FIRE di-captive-dependency
  GlobalContainer.RegisterType<TGreedySvc>.Implements<IGreedySvc>.AsSingleton;  // FIRE di-captive-dependency

  GlobalContainer.RegisterType<TClockUser>.Implements<IClockUser>.AsSingleton;
  GlobalContainer.RegisterType<TFactoryUser>.Implements<IFactoryUser>.AsSingleton;
  GlobalContainer.RegisterType<TPickSvc>.Implements<IPickSvc>.AsSingleton;
  GlobalContainer.RegisterType<TPlainField>.Implements<IPlainField>.AsSingleton;
  GlobalContainer.RegisterType<TPoolUser>.Implements<IPoolUser>.AsSingleton;
  GlobalContainer.RegisterType<TMixedUser>.Implements<IMixedUser>.AsSingleton;
  GlobalContainer.RegisterType<TWorker>.Implements<IWorker>;
  GlobalContainer.RegisterType<TPerThreadUser>.Implements<IPerThreadUser>.AsSingletonPerThread;
end;

end.