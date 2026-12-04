unit ThrConfig;

{ Fixture v166 R4: the container configuration. }

interface

procedure RegisterThr;

implementation

uses
  ThrIntf;

type
  TWorkerImpl = class(TInterfacedObject, IWorker)
    procedure Work;
  end;

  TSessionImpl = class(TInterfacedObject, ISession)
    procedure Touch;
  end;

  TConfigImpl = class(TInterfacedObject, IConfig)
    procedure Load;
  end;

procedure TWorkerImpl.Work;
begin
end;

procedure TSessionImpl.Touch;
begin
end;

procedure TConfigImpl.Load;
begin
end;

procedure RegisterThr;
begin
  GlobalContainer.RegisterType<TWorkerImpl>.Implements<IWorker>.AsSingletonPerThread;
  GlobalContainer.RegisterType<TSessionImpl>.Implements<ISession>;
  GlobalContainer.RegisterType<TConfigImpl>.Implements<IConfig>.AsSingleton;
end;

end.