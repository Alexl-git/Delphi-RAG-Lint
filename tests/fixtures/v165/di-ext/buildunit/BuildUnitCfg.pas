unit BuildUnitCfg;

{ Fixture v165 D3b: registrations and the Build that completes them. }

interface

procedure ConfigureAll;

implementation

procedure ConfigureAll;
begin
  GlobalContainer.RegisterType<TAlphaImpl>.Implements<IAlpha>;
  GlobalContainer.Build;
end;

end.