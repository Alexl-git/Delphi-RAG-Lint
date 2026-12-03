unit DIConfig;

{ Fixture v164 D1: the live container configuration. Every routine here is
  reached: from the program body, from the initialization section, through a
  method pointer, or as a virtual override the framework calls. }

interface

procedure RegisterLive;
procedure RegisterSecond;
procedure ConfigSelfPair;
procedure RegisterImplChecks;

type
  TModuleBase = class
    procedure Configure; virtual;
  end;

  TModule = class(TModuleBase)
    procedure Configure; override;
  end;

var
  GRegistrar: TProc;

implementation

uses
  DIIntf, DIImpls;

procedure RegisterLive;
begin
  GlobalContainer.RegisterType<TAlphaImpl>.Implements<IAlpha>.AsSingleton;
  GlobalContainer.RegisterType<TDupImpl>.Implements<IDup1>;
  GlobalContainer.RegisterType<TDupImpl>.Implements<IDup2>;
  GlobalContainer.RegisterType<TNamedImpl>.Implements<INamedSvc>('first');
  GlobalContainer.RegisterInstance<IByInstance>(nil);
  GlobalContainer.RegisterType<TSelfImpl>;
  GlobalContainer.RegisterType<TGenImpl>.Implements<IGen<TAlphaThing>>;
end;

procedure RegisterSecond;
begin
  GlobalContainer.RegisterType<TDupImpl>.Implements<IDup1>.AsTransient; // FIRE di-duplicate-registration
  GlobalContainer.RegisterType<TDupImpl>.Implements<IDup2>.AsTransient;
  GlobalContainer.RegisterType<TNamedImpl>.Implements<INamedSvc>('second');
  GlobalContainer.RegisterType<TAlphaImpl>.Implements<IAlpha>.AsDefault;
end;

procedure ConfigSelfPair;
begin
  GlobalContainer.RegisterType<TGammaImpl>.Implements<IGamma>;
  GlobalContainer.RegisterType<TGammaImpl>.Implements<IGamma>.AsSingleton; // FIRE di-duplicate-registration
end;

procedure RegisterImplChecks;
begin
  GlobalContainer.RegisterType<TNoBeta>.Implements<IBeta>('n1'); // FIRE di-impl-not-implementing
  GlobalContainer.RegisterType<TNoBetaDerived>.Implements<IBeta>('n2'); // FIRE di-impl-not-implementing
  GlobalContainer.RegisterType<TBetaImpl>.Implements<IBeta>('ok1');
  GlobalContainer.RegisterType<TBetaDerived>.Implements<IBeta>('ok2');
  GlobalContainer.RegisterType<TChildBeta>.Implements<IBeta>('ok3');
  GlobalContainer.RegisterType<TOnLibBase>.Implements<IBeta>('ok4');
  GlobalContainer.RegisterType<TBetaImpl>.Implements<ILibraryService>('ok5');
end;

procedure RegisterFromInit;
begin
  GlobalContainer.RegisterType<TGammaImpl>.Implements<IGamma>('fromInit');
end;

procedure RegisterByPointer;
begin
  GlobalContainer.RegisterType<TGammaImpl>.Implements<IGamma>('byPointer');
end;

procedure TModuleBase.Configure;
begin
end;

procedure TModule.Configure;
begin
  GlobalContainer.RegisterType<TGammaImpl>.Implements<IGamma>('module');
end;

initialization
  GlobalContainer.RegisterType<TBetaImpl>.Implements<IBeta>('init');
  RegisterFromInit;
  GRegistrar := RegisterByPointer;

end.
