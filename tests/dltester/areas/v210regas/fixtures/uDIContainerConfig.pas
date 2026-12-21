unit uDIContainerConfig;

interface

procedure RegisterMore;

implementation

uses
  Spring.Container,
  uImc;

procedure RegisterMore;
begin
  GlobalContainer.RegisterType<TImcX>.Implements<IImcX>.AsTransient;
end;

end.