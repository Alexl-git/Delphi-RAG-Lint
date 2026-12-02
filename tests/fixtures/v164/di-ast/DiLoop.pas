unit DiLoop;

{ B5 di-resolve-in-loop. A registration sits in this unit so that di-service-locator stays silent here. }

interface

procedure RegisterAll;
procedure PerRow(const AList: TStrings);
procedure HoistedOk(const AList: TStrings);
procedure Bounds(const AList: TStrings);
procedure Closure(const AList: TStrings);

implementation

procedure RegisterAll;
begin
  GlobalContainer.RegisterType<TFoo>.Implements<IFoo>.AsSingleton;
end;

procedure PerRow(const AList: TStrings);
var
  I: Integer;
  S: string;
begin
  for I := 0 to AList.Count - 1 do
    GlobalContainer.Resolve<IFoo>.Run(I);  // FIRE di-resolve-in-loop
  while I > 0 do
  begin
    Dec(I);
    GlobalContainer.Resolve<IFoo>('named').Run(I);  // FIRE di-resolve-in-loop
  end;
  repeat
    Inc(I);
    Resolve<IBar>.Run;  // FIRE di-resolve-in-loop
  until I > 10;
  for S in AList do
    Use(GlobalContainer.TryResolve<IFoo>);  // FIRE di-resolve-in-loop
  while GlobalContainer.Resolve<IFoo>.More do  // FIRE di-resolve-in-loop
    Dec(I);
end;

procedure HoistedOk(const AList: TStrings);
var
  I: Integer;
  LFoo: IFoo;
begin
  LFoo := GlobalContainer.Resolve<IFoo>;
  for I := 0 to AList.Count - 1 do
    LFoo.Run(I);
  GlobalContainer.Resolve<IFoo>.Run(0);
end;

procedure Bounds(const AList: TStrings);
var
  I: Integer;
  S: string;
begin
  for I := 0 to GlobalContainer.Resolve<IFoo>.Count do
    Dec(I);
  for S in GlobalContainer.Resolve<IFoo>.Names do
    Dec(I);
end;

procedure Closure(const AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
    Defer(procedure
      begin
        GlobalContainer.Resolve<IFoo>.Run(0);
      end);
end;

end.
