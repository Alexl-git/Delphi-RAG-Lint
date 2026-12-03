unit CMConfig;

{ Fixture v165 CH1a: the first registering unit. ISvcE is registered only by
  RegisterInstance, a call the index stores as di-unresolved (no binding). }

interface

procedure RegisterCore;

implementation

uses
  CMIntf, CMImpls;

procedure RegisterCore;
begin
  GlobalContainer.RegisterType<TSvcA>.Implements<ISvcA>.AsSingleton;
  GlobalContainer.RegisterType<TSvcB>.Implements<ISvcB>;
  GlobalContainer.RegisterType<TSvcD>.Implements<ISvcD>;
end;

initialization
  GlobalContainer.RegisterInstance<ISvcE>(nil);

end.