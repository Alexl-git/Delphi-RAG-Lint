unit uContainerConfig;

interface

procedure RegisterAll;

implementation

uses
  Spring.Container,
  uImc;

procedure RegisterAll;
begin
  GlobalContainer.RegisterType<TImcX>.Implements<IImcX>.AsTransient;
  GlobalContainer.RegisterType<TImcY>.Implements<IImcY>.AsSingleton;
  GlobalContainer.RegisterType<TImcY>.Implements<IImcY>.AsSingleton;
  GlobalContainer.RegisterType<TImcZ>.Implements<IImcZ>.AsTransient;
end;

end.