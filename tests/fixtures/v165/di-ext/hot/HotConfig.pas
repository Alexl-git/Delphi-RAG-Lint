unit HotConfig;

{ Fixture v165 D3b: the container configuration. }

interface

procedure RegisterHot;

implementation

uses
  HotIntf;

type
  TFormatterImpl = class(TInterfacedObject, IFormatter)
    procedure Fmt;
  end;

procedure TFormatterImpl.Fmt;
begin
end;

procedure RegisterHot;
begin
  GlobalContainer.RegisterType<TFormatterImpl>.Implements<IFormatter>.AsSingleton;
end;

end.