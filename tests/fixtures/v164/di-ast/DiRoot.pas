unit DiRoot;

{ Control: a composition root registers and may resolve -- no di-service-locator here. }

interface

procedure Compose;

implementation

procedure Compose;
begin
  GlobalContainer.RegisterType<TOrderRepo>.Implements<IOrderRepo>.AsSingleton;
  GlobalContainer.Build;
  GlobalContainer.Resolve<IOrderRepo>.Warm;
end;

end.
