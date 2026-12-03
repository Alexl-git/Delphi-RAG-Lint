unit BuildCfg;

{ Fixture v165 D3b: registrations before and after Build, on the same and on
  another container, in one routine and across routines. }

interface

procedure ConfigureLate;
procedure ConfigureInOrder;
procedure TwoContainers;
procedure AcrossRoutines;
procedure BranchOnly(AFlag: Boolean);
procedure LocalContainer;
procedure LateAndInOrderMix;

implementation

procedure ConfigureLate;
begin
  GlobalContainer.RegisterType<TAlphaImpl>.Implements<IAlpha>;
  GlobalContainer.Build;
  GlobalContainer.RegisterType<TBetaImpl>.Implements<IBeta>;  // FIRE di-register-after-build
end;

procedure ConfigureInOrder;
begin
  GlobalContainer.RegisterType<TAlphaImpl>.Implements<IAlpha>;
  GlobalContainer.RegisterType<TBetaImpl>.Implements<IBeta>;
  GlobalContainer.Build;
end;

procedure TwoContainers;
begin
  Main.Build;
  Other.RegisterType<TBetaImpl>.Implements<IBeta>;
end;

procedure AcrossRoutines;
begin
  Rebuild;
  GlobalContainer.RegisterType<TAlphaImpl>.Implements<IAlpha>;
end;

procedure Rebuild;
begin
  GlobalContainer.Build;
end;

procedure BranchOnly(AFlag: Boolean);
begin
  if AFlag then
    GlobalContainer.Build
  else
    GlobalContainer.RegisterType<TBetaImpl>.Implements<IBeta>;
end;

procedure LocalContainer;
var
  C: TContainer;
begin
  C := TContainer.Create;
  try
    C.RegisterType<TAlphaImpl>.Implements<IAlpha>;
    C.Build;
    C.RegisterType<TBetaImpl>.Implements<IBeta>;  // FIRE di-register-after-build
    C.RegisterInstance<IAlpha>(nil);  // FIRE di-register-after-build
  finally
    C.Free;
  end;
end;

procedure LateAndInOrderMix;
begin
  GlobalContainer.Build();
  GlobalContainer.RegisterFactory<IAlpha>(nil);  // FIRE di-register-after-build
  GlobalContainer.Resolve<IAlpha>;
end;

end.