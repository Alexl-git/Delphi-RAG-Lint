unit NvConfig;

{ Fixture v166 R4: five registrations; only IUnused is dead. }

interface

procedure RegisterNv;

implementation

uses
  NvIntf;

type
  TResolvedImpl = class(TInterfacedObject, IResolved)
    procedure A;
  end;

  TInjectedImpl = class(TInterfacedObject, IInjected)
    procedure B;
  end;

  TLazyImpl = class(TInterfacedObject, ILazyInjected)
    procedure C;
  end;

  TUnusedImpl = class(TInterfacedObject, IUnused)
    procedure D;
  end;

procedure TResolvedImpl.A;
begin
end;

procedure TInjectedImpl.B;
begin
end;

procedure TLazyImpl.C;
begin
end;

procedure TUnusedImpl.D;
begin
end;

procedure RegisterNv;
var
  LInst: IInstanceReg;
begin
  GlobalContainer.RegisterType<TResolvedImpl>.Implements<IResolved>;
  GlobalContainer.RegisterType<TInjectedImpl>.Implements<IInjected>;
  GlobalContainer.RegisterType<TLazyImpl>.Implements<ILazyInjected>;
  GlobalContainer.RegisterType<TUnusedImpl>.Implements<IUnused>;  // FIRE di-registered-never-resolved
  GlobalContainer.RegisterInstance<IInstanceReg>(LInst);
end;

end.