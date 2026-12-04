unit TMConfig;

interface

procedure Configure;

implementation

uses
  Spring.Container, TMShared, TMImpl;

procedure Configure;
begin
  GlobalContainer.RegisterType<TCache>.Implements<ICache>.AsSingleton;
  GlobalContainer.RegisterType<TLog>.Implements<ILog>.AsSingletonPerThread;
end;

end.
