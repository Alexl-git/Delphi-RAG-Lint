unit NvUse;

{ Fixture v166 R4: consumers. }

interface

procedure UseNv;

implementation

uses
  NvIntf;

type
  TConsumer = class
  public
    constructor Create(const AInjected: IInjected; const ALazy: Lazy<ILazyInjected>);
  end;

constructor TConsumer.Create(const AInjected: IInjected; const ALazy: Lazy<ILazyInjected>);
begin
  inherited Create;
end;

procedure UseNv;
begin
  GlobalContainer.Resolve<IResolved>.A;
end;

end.